package com.honghoa.tidysafe

import android.Manifest
import android.app.AlertDialog
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.ExifInterface
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.core.content.ContextCompat
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Callable
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** Đọc, so sánh, xóa và xuất ảnh trong thư viện của máy. Mã của mỗi mục là địa chỉ content://. */
class PhotoTools(private val activity: MainActivity, private val asker: Asker) {
    private val context = activity.applicationContext
    private val resolver = context.contentResolver

    /** Mỗi dòng: id, video?, ảnh chụp màn hình?, yêu thích?, ngày chụp, ngày sửa, rộng, cao, thời lượng (ms), thư mục. */
    fun list(): List<List<Any>> =
        (read(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, false) + read(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, true))
            .sortedByDescending { it[4] as Long }

    private fun read(from: Uri, video: Boolean): List<List<Any>> {
        val cols = mutableListOf("_id", "bucket_display_name", "datetaken", "date_added", "date_modified", "width", "height")
        if (video) cols += "duration"
        // Đường dẫn thư mục, để biết ảnh do app chat nào lưu.
        val path = if (Build.VERSION.SDK_INT >= 29) "relative_path" else "_data"
        cols += path
        if (Build.VERSION.SDK_INT >= 29 || !video) cols += "orientation"
        if (Build.VERSION.SDK_INT >= 30) cols += "is_favorite"
        val out = ArrayList<List<Any>>()
        resolver.query(from, cols.toTypedArray(), null, null, null)?.use { c ->
            fun long(name: String): Long = c.getColumnIndex(name).let { if (it < 0) 0 else c.getLong(it) }
            while (c.moveToNext()) {
                val folder = c.getString(1) ?: ""
                val taken = long("datetaken").takeIf { it > 0 } ?: (long("date_added") * 1000)
                val w = long("width").toInt()
                val h = long("height").toInt()
                val turned = long("orientation") % 180 != 0L
                out += listOf(
                    ContentUris.withAppendedId(from, c.getLong(0)).toString(), video,
                    !video && folder.replace(" ", "").contains("screenshot", true), long("is_favorite") == 1L,
                    taken, long("date_modified") * 1000, if (turned) h else w, if (turned) w else h, long("duration").toInt(),
                    (c.getString(c.getColumnIndexOrThrow(path)) ?: "").substringBeforeLast('/', ""),
                )
            }
        }
        return out
    }

    /** id -> [dung lượng, dấu vân tay ảnh, độ nét, màu trung bình, quay màn hình?]. */
    fun analyze(ids: List<String>): Map<String, List<Any>> {
        val pool = Executors.newFixedThreadPool(4)
        try {
            return pool.invokeAll(ids.map { id -> Callable { id to one(id) } }).associate { it.get() }
        } finally {
            pool.shutdown()
        }
    }

    private fun one(id: String): List<Any> {
        val uri = Uri.parse(id)
        var bytes = 0L
        var where = ""
        try {
            resolver.query(uri, arrayOf("_size", "bucket_display_name", "_display_name"), null, null, null)?.use {
                if (it.moveToFirst()) {
                    bytes = it.getLong(0)
                    where = ((it.getString(1) ?: "") + "/" + (it.getString(2) ?: "")).lowercase().replace(Regex("[ _-]"), "")
                }
            }
            if (id.contains("/video/")) return listOf(bytes, "", -1.0, 0, where.contains("screenrec"))
            val look = Pictures.media(resolver, context, uri, 384)?.let(::Look)
            if (look != null) return listOf(bytes, look.hash, look.sharpness, look.color, false)
        } catch (e: Throwable) {
            // Ảnh hỏng hoặc vừa bị xóa: bỏ qua phần so sánh, không làm hỏng cả lượt quét.
            android.util.Log.w("TidySafe", "analyze $id", e)
        }
        return listOf(bytes, "", -1.0, 0, false)
    }

    fun thumb(id: String, size: Int): ByteArray? = try {
        Pictures.media(resolver, context, Uri.parse(id), size)?.let(Pictures::jpeg)
    } catch (e: Exception) {
        null
    }

    /** Từ Android 11, mục đã xóa nằm trong thùng rác 30 ngày. Trước đó là xóa hẳn, nên app tự hỏi. */
    fun delete(ids: List<String>, reply: Reply, worker: ExecutorService) {
        val list = ids.map(Uri::parse)
        if (list.isEmpty()) return reply.ok(true)
        if (Build.VERSION.SDK_INT >= 30) {
            if (list.size > 2000) return reply.fail(Problem("Please pick up to 2,000 items at a time."))
            return asker.confirm(MediaStore.createTrashRequest(resolver, list, true)) { reply.ok(it) }
        }
        var yes = false
        AlertDialog.Builder(activity, android.R.style.Theme_DeviceDefault_Light_Dialog_Alert)
            .setTitle(if (list.size == 1) "Delete this item?" else "Delete ${list.size} items?")
            .setMessage("This phone has no trash for photos, so this cannot be undone.")
            .setNegativeButton("Cancel", null)
            .setPositiveButton("Delete") { _, _ -> yes = true }
            .setOnDismissListener {
                if (!yes) reply.ok(false)
                else worker.execute {
                    reply.run {
                        var gone = 0
                        var trouble: Exception? = null
                        for (u in list) try {
                            resolver.delete(u, null, null)
                            gone++
                        } catch (e: Exception) {
                            trouble = e
                        }
                        if (gone == 0 && trouble != null) throw trouble
                        if (gone < list.size) throw Problem("Some items could not be deleted. Please scan again.")
                        true
                    }
                }
            }
            .show()
    }

    /** Chép bản gốc, còn nguyên vị trí chụp, vào thư mục [dir]. */
    fun export(id: String, dir: String, name: String): Map<String, Any> {
        var uri = Uri.parse(id)
        var ext = ""
        var expected = 0L
        resolver.query(uri, arrayOf("_display_name", "_size"), null, null, null)?.use {
            if (it.moveToFirst()) {
                ext = (it.getString(0) ?: "").substringAfterLast('.', "").lowercase()
                expected = it.getLong(1)
            }
        }
        if (ext.isEmpty()) ext = if (id.contains("/video/")) "mp4" else "jpg"
        if (Build.VERSION.SDK_INT >= 29 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_MEDIA_LOCATION) == PackageManager.PERMISSION_GRANTED
        ) uri = MediaStore.setRequireOriginal(uri)
        val file = File(dir, "$name.$ext")
        try {
            val input = resolver.openInputStream(uri) ?: throw Problem("This item is no longer on the phone.")
            input.use { i -> file.outputStream().use { o -> i.copyTo(o); o.fd.sync() } }
            // Bản gốc sắp bị xóa, nên bản chép thiếu dù một phần cũng phải coi là lỗi.
            if (file.length() == 0L || file.length() < expected) throw Problem("This item could not be copied.")
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        return mapOf("file" to file.name, "bytes" to file.length())
    }

    fun takenAt(id: String): Long {
        resolver.query(Uri.parse(id), arrayOf("datetaken", "date_added"), null, null, null)?.use {
            if (it.moveToFirst()) return it.getLong(0).takeIf { t -> t > 0 } ?: (it.getLong(1) * 1000)
        }
        return 0
    }

    /**
     * Lưu một bản JPEG nhỏ hơn vào cùng thư mục với ảnh gốc. Trả về null nếu không đáng nén
     * hoặc nén sẽ làm mất thứ khác: ảnh động, ảnh trong suốt, định dạng lạ.
     */
    fun shrink(id: String, small: Boolean): Map<String, Any>? {
        val uri = Uri.parse(id)
        val where = if (Build.VERSION.SDK_INT >= 29) "relative_path" else "_data"
        var name = ""
        var mime = ""
        var bytes = 0L
        var folder = ""
        resolver.query(uri, arrayOf("_display_name", "mime_type", "_size", where), null, null, null)?.use {
            if (it.moveToFirst()) {
                name = it.getString(0) ?: ""
                mime = it.getString(1) ?: ""
                bytes = it.getLong(2)
                folder = (it.getString(3) ?: "").substringBeforeLast('/', "")
            }
        }
        if (bytes == 0L) throw Problem("This item is no longer on the phone.")
        if (mime !in setOf("image/jpeg", "image/jpg", "image/heic", "image/heif") || moving(uri)) return null
        val temp = File.createTempFile("shrink", ".jpg", context.cacheDir)
        try {
            val b = Pictures.media(resolver, context, uri, if (small) 2048 else 3072, whole = true) ?: return null
            temp.outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, if (small) 78 else 86, it) }
            val taken = takenAt(id)
            copyExif(uri, temp, taken)
            if (temp.length() == 0L || temp.length() > bytes * 0.8) return null
            val saved = save(temp.path, false, taken, folder, name.substringBeforeLast('.').ifEmpty { "photo" } + "_small")
            // Bản gốc sắp bị xóa nên phải chắc bản mới đã nằm đủ trên máy.
            val size = resolver.openFileDescriptor(saved, "r")?.use { it.statSize } ?: 0
            if (size != temp.length()) {
                discard(listOf(saved.toString()))
                throw Problem("The smaller copy could not be saved.")
            }
            return mapOf("id" to saved.toString(), "bytes" to size)
        } finally {
            temp.delete()
        }
    }

    /** Ảnh động của Google và Samsung có đoạn video đi kèm; nén lại sẽ mất đoạn đó. */
    private fun moving(uri: Uri): Boolean {
        val head = ByteArray(1 shl 18)
        var n = 0
        resolver.openInputStream(uri)?.use {
            while (n < head.size) {
                val k = it.read(head, n, head.size - n)
                if (k < 0) break
                n += k
            }
        }
        val text = String(head, 0, n, Charsets.ISO_8859_1)
        return text.contains("MotionPhoto") || text.contains("MicroVideo")
    }

    private fun copyExif(from: Uri, to: File, taken: Long) {
        val source = if (Build.VERSION.SDK_INT >= 29 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_MEDIA_LOCATION) == PackageManager.PERMISSION_GRANTED
        ) MediaStore.setRequireOriginal(from) else from
        val new = ExifInterface(to.path)
        val old = runCatching { resolver.openInputStream(source)!!.use { ExifInterface(it) } }.getOrNull()
        if (old != null) for (t in exifTags) old.getAttribute(t)?.let { new.setAttribute(t, it) }
        // Không có ngày chụp thì ảnh mới sẽ nhảy lên đầu thư viện.
        if (new.getAttribute("DateTimeOriginal") == null && taken > 0) {
            new.setAttribute("DateTimeOriginal", SimpleDateFormat("yyyy:MM:dd HH:mm:ss", Locale.US).format(Date(taken)))
        }
        new.setAttribute("Orientation", "1") // điểm ảnh đã được xoay sẵn
        new.saveAttributes()
    }

    private val exifTags = listOf(
        "DateTime", "DateTimeOriginal", "DateTimeDigitized", "OffsetTime", "OffsetTimeOriginal", "OffsetTimeDigitized",
        "SubSecTime", "SubSecTimeOriginal", "SubSecTimeDigitized", "Make", "Model", "Software", "Artist", "Copyright",
        "ImageDescription", "UserComment", "ExposureTime", "FNumber", "PhotographicSensitivity", "ISOSpeedRatings",
        "FocalLength", "FocalLengthIn35mmFilm", "Flash", "WhiteBalance", "ExposureBiasValue", "MeteringMode",
        "LensMake", "LensModel", "GPSLatitude", "GPSLatitudeRef", "GPSLongitude", "GPSLongitudeRef",
        "GPSAltitude", "GPSAltitudeRef", "GPSTimeStamp", "GPSDateStamp", "GPSProcessingMethod",
    )

    /** Bỏ những bản do chính app vừa lưu; hệ thống không hỏi lại với file của app. */
    fun discard(ids: List<String>) = ids.forEach { id ->
        runCatching { resolver.delete(Uri.parse(id), null, null) }.onFailure { android.util.Log.w("TidySafe", "discard", it) }
    }

    /** Đưa một file vào thư viện ảnh, trong [folder] nếu ghi được, không thì DCIM/TidySafe. */
    fun save(path: String, video: Boolean, taken: Long, folder: String = "", title: String? = null): Uri {
        val file = File(path)
        val ext = file.extension.lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: if (video) "video/mp4" else "image/jpeg"
        val at = if (taken > 0) taken else System.currentTimeMillis()
        val name = "${title ?: "TidySafe_${at}_${System.nanoTime() % 1000000}"}.$ext"
        if (Build.VERSION.SDK_INT < 29) {
            @Suppress("DEPRECATION")
            val dir = File(folder).takeIf { folder.isNotEmpty() && it.canWrite() }
                ?: File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DCIM), "TidySafe")
            dir.mkdirs()
            var to = File(dir, name)
            // Không bao giờ ghi đè lên ảnh đang có.
            var n = 1
            while (to.exists()) to = File(dir, "${name.substringBeforeLast('.')}_${n++}.$ext")
            try {
                file.inputStream().use { i -> to.outputStream().use { o -> i.copyTo(o); o.fd.sync() } }
            } catch (e: Exception) {
                to.delete()
                throw e
            }
            to.setLastModified(at)
            val done = java.util.concurrent.CountDownLatch(1)
            var found: Uri? = null
            MediaScannerConnection.scanFile(context, arrayOf(to.path), arrayOf(mime)) { _, u -> found = u; done.countDown() }
            done.await(20, java.util.concurrent.TimeUnit.SECONDS)
            return found ?: Uri.fromFile(to)
        }
        val into = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val uri = resolver.insert(into, ContentValues().apply {
            put("_display_name", name)
            put("mime_type", mime)
            // Ảnh chỉ được phép nằm trong hai thư mục gốc này.
            put("relative_path", folder.takeIf { it.startsWith("DCIM/") || it.startsWith("Pictures/") } ?: "DCIM/TidySafe")
            put("datetaken", at)
            put("is_pending", 1)
        }) ?: throw Problem("This item could not be saved.")
        try {
            resolver.openOutputStream(uri)!!.use { o -> file.inputStream().use { it.copyTo(o) } }
            resolver.update(uri, ContentValues().apply { put("is_pending", 0) }, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        return uri
    }
}
