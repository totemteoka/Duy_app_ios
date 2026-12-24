package com.honghoa.tidysafe

import android.app.usage.StorageStatsManager
import android.content.ContentResolver
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.os.storage.StorageManager
import androidx.annotation.RequiresApi
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.InputStream
import kotlin.math.max

object Files {
    fun disk(context: Context): Map<String, Long> {
        val fs = StatFs(Environment.getDataDirectory().path)
        var total = fs.totalBytes
        if (Build.VERSION.SDK_INT >= 26) {
            // Tính cả phần hệ điều hành chiếm, giống con số trong Cài đặt.
            runCatching {
                total = context.getSystemService(StorageStatsManager::class.java).getTotalBytes(StorageManager.UUID_DEFAULT)
            }
        }
        return mapOf("total" to total, "free" to fs.availableBytes)
    }
}

/** Đọc ảnh và khung hình video ở cỡ nhỏ, đã xoay đúng chiều. */
object Pictures {
    fun jpeg(b: Bitmap): ByteArray = ByteArrayOutputStream().also { b.compress(Bitmap.CompressFormat.JPEG, 85, it) }.toByteArray()

    fun file(path: String, side: Int, video: Boolean): Bitmap? =
        if (path.endsWith(".pdf")) Pdf.page(path, 0, side)
        else if (video) frame(side) { it.setDataSource(path) }
        else if (Build.VERSION.SDK_INT >= 28) turned(side, false, { ImageDecoder.createSource(File(path)) }) { FileInputStream(path) }
        else old(side) { FileInputStream(path) }

    fun media(resolver: ContentResolver, context: Context, uri: Uri, side: Int, whole: Boolean = false): Bitmap? =
        if (uri.toString().contains("/video/")) frame(side) { it.setDataSource(context, uri) }
        else if (Build.VERSION.SDK_INT >= 28) turned(side, whole, { ImageDecoder.createSource(resolver, uri) }) { resolver.openInputStream(uri)!! }
        else old(side) { resolver.openInputStream(uri)!! }

    /**
     * Android 9 báo "invalid scale" khi vừa thu nhỏ vừa xoay ảnh lớn, tức là mọi ảnh chụp dọc.
     * Khi đó đọc bằng cách cũ; nếu cần chắc ảnh nguyên vẹn thì đọc cả cỡ gốc rồi mới thu nhỏ.
     */
    @RequiresApi(28)
    private fun turned(side: Int, whole: Boolean, source: () -> ImageDecoder.Source, open: () -> InputStream): Bitmap? =
        try {
            decode(source(), side, whole)
        } catch (e: java.io.IOException) {
            if (whole) decode(source(), Int.MAX_VALUE, true)?.let { shrink(it, side) } else old(side, open)
        }

    private fun shrink(b: Bitmap, side: Int): Bitmap {
        val k = side.toDouble() / max(b.width, b.height)
        return if (k >= 1) b
        else Bitmap.createScaledBitmap(b, max(1, (b.width * k).toInt()), max(1, (b.height * k).toInt()), true)
    }

    /** [whole]: ảnh hỏng một phần thì báo lỗi thay vì trả về phần đọc được. */
    private fun decode(source: ImageDecoder.Source, side: Int, whole: Boolean = false): Bitmap? =
        if (Build.VERSION.SDK_INT < 28) null
        else ImageDecoder.decodeBitmap(source) { d, info, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            if (!whole) d.setOnPartialImageListener { true }
            val k = side.toDouble() / max(info.size.width, info.size.height)
            if (k < 1) d.setTargetSize(max(1, (info.size.width * k).toInt()), max(1, (info.size.height * k).toInt()))
        }

    /** Android 7 và 8. */
    private fun old(side: Int, open: () -> InputStream): Bitmap? {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open().use { BitmapFactory.decodeStream(it, null, o) }
        val longest = max(o.outWidth, o.outHeight)
        if (longest <= 0) return null
        o.inJustDecodeBounds = false
        o.inSampleSize = max(1, longest / side)
        val b = open().use { BitmapFactory.decodeStream(it, null, o) } ?: return null
        val turn = runCatching { open().use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1) } }.getOrDefault(1)
        val angle = when (turn) { 3 -> 180f; 6 -> 90f; 8 -> 270f; else -> 0f }
        val k = minOf(1f, side.toFloat() / max(b.width, b.height))
        if (angle == 0f && k == 1f) return b
        return Bitmap.createBitmap(b, 0, 0, b.width, b.height, Matrix().apply { postScale(k, k); postRotate(angle) }, true)
    }

    private fun frame(side: Int, open: (MediaMetadataRetriever) -> Unit): Bitmap? {
        val r = MediaMetadataRetriever()
        try {
            open(r)
            val b = r.getFrameAtTime(0) ?: return null
            return shrink(b, side)
        } finally {
            r.release()
        }
    }
}

/** Vài con số tóm tắt một tấm ảnh. Cách tính giống PhotoTools.swift để dùng chung ngưỡng. */
class Look(b: Bitmap) {
    val hash: String
    val sharpness: Double
    val color: Int

    init {
        val w = b.width
        val h = b.height
        val px = IntArray(w * h)
        b.getPixels(px, 0, w, 0, 0, w, h)
        var r = 0L
        var g = 0L
        var bl = 0L
        val gray = IntArray(w * h) { i ->
            val p = px[i]
            val pr = p shr 16 and 255
            val pg = p shr 8 and 255
            val pb = p and 255
            r += pr
            g += pg
            bl += pb
            (pr * 299 + pg * 587 + pb * 114) / 1000
        }
        val n = px.size.toLong()
        color = ((r / n).toInt() shl 16) or ((g / n).toInt() shl 8) or (bl / n).toInt()

        // Vân tay 256 bit: mỗi điểm sáng hơn hay tối hơn điểm bên phải nó.
        val small = shrink(gray, w, h, 17, 16)
        hash = buildString {
            for (y in 0 until 16) {
                var bits = 0
                for (x in 0 until 16) bits = bits shl 1 or (if (small[y * 17 + x] > small[y * 17 + x + 1] + 2) 1 else 0)
                append(bits.toString(16).padStart(4, '0'))
            }
        }
        sharpness = if (max(w, h) >= 200) sharpest(gray, w, h) else -1.0
    }

    private fun shrink(src: IntArray, w: Int, h: Int, tw: Int, th: Int) = IntArray(tw * th) { i ->
        val x0 = (i % tw) * w / tw
        val x1 = max(x0 + 1, (i % tw + 1) * w / tw)
        val y0 = (i / tw) * h / th
        val y1 = max(y0 + 1, (i / tw + 1) * h / th)
        var sum = 0
        for (y in y0 until y1) for (x in x0 until x1) sum += src[y * w + x]
        sum / ((x1 - x0) * (y1 - y0))
    }

    /** Độ nét của ô nét nhất trong 16 ô, để ảnh xóa phông không bị coi là ảnh mờ. */
    private fun sharpest(p: IntArray, w: Int, h: Int): Double {
        var best = 0.0
        for (ty in 0 until 4) for (tx in 0 until 4) {
            var n = 0
            var sum = 0.0
            var squares = 0.0
            for (y in max(1, ty * h / 4) until minOf(h - 1, (ty + 1) * h / 4))
                for (x in max(1, tx * w / 4) until minOf(w - 1, (tx + 1) * w / 4)) {
                    val i = y * w + x
                    val v = (4 * p[i] - p[i - 1] - p[i + 1] - p[i - w] - p[i + w]).toDouble()
                    n++
                    sum += v
                    squares += v * v
                }
            if (n > 0) best = max(best, squares / n - (sum / n) * (sum / n))
        }
        return best
    }
}
