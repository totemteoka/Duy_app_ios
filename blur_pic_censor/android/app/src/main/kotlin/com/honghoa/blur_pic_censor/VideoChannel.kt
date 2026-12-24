@file:OptIn(UnstableApi::class)

package com.honghoa.blur_pic_censor

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.effect.ScaleAndRotateTransformation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** Đọc, tìm mặt và xuất video. Cùng giao thức với ios/Runner/VideoChannel.swift. */
class VideoChannel(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "blur_pic_censor/video")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var cancelled = false

    /** Dừng file đang xuất và trả lời ngay phía Dart. Chỉ dùng trên luồng chính. */
    private var stop: (() -> Unit)? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "cancel" -> {
                    cancel()
                    result.success(null)
                }
                "export" -> export(call, result)
                "retouch" -> retouch(call, result)
                else -> {
                    cancelled = false
                    worker.execute {
                        try {
                            val out = read(call)
                            main.post { result.success(out) }
                        } catch (e: Throwable) {
                            main.post { result.error("video", e.message, null) }
                        }
                    }
                }
            }
        }
    }

    fun cancel() {
        cancelled = true
        stop?.invoke()
    }

    private fun progress(v: Double) = main.post { channel.invokeMethod("progress", v) }

    private fun read(call: MethodCall): Any? {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(call.argument<String>("path")!!)
            fun num(key: Int) = r.extractMetadata(key)?.toIntOrNull() ?: 0
            val duration = num(MediaMetadataRetriever.METADATA_KEY_DURATION)
            val turned = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) % 180 != 0
            val a = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val b = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            return when (call.method) {
                "info" -> mapOf(
                    "width" to if (turned) b else a, "height" to if (turned) a else b, "durationMs" to duration)
                "frame" -> {
                    val f = frame(r, call.argument<Int>("t")!!, call.argument<Int>("maxSide")!!)
                        ?: throw IllegalStateException("no frame")
                    val buf = ByteBuffer.allocate(f.byteCount)
                    f.copyPixelsToBuffer(buf)
                    mapOf("width" to f.width, "height" to f.height, "bytes" to buf.array())
                }
                "scan" -> scan(r, duration, call.argument<Int>("stepMs")!!, call.argument<Boolean>("text") == true)
                else -> throw IllegalArgumentException(call.method)
            }
        } finally {
            r.release()
        }
    }

    private fun frame(r: MediaMetadataRetriever, ms: Int, maxSide: Int): Bitmap? {
        val closest = MediaMetadataRetriever.OPTION_CLOSEST
        // Android 8.1 trở lên thu nhỏ ngay lúc giải mã, nhanh và đỡ tốn bộ nhớ với video 4K.
        val f = (if (Build.VERSION.SDK_INT >= 30) r.getScaledFrameAtTime(ms * 1000L, closest, maxSide, maxSide,
            // Không nói rõ thì máy trả ảnh 16 bit, vùng màu phẳng bị lấm tấm.
            MediaMetadataRetriever.BitmapParams().apply { preferredConfig = Bitmap.Config.ARGB_8888 })
        else if (Build.VERSION.SDK_INT >= 27) r.getScaledFrameAtTime(ms * 1000L, closest, maxSide, maxSide)
        else r.getFrameAtTime(ms * 1000L, closest)) ?: return null
        val k = minOf(1.0, maxSide.toDouble() / maxOf(f.width, f.height))
        val scaled = if (k == 1.0) f else Bitmap.createScaledBitmap(
            f, maxOf(1, (f.width * k).toInt()), maxOf(1, (f.height * k).toInt()), true)
        return if (scaled.config == Bitmap.Config.ARGB_8888) scaled
        else scaled.copy(Bitmap.Config.ARGB_8888, false)
    }

    private fun scan(r: MediaMetadataRetriever, duration: Int, step: Int, text: Boolean): List<Map<String, Any>> {
        val out = mutableListOf<Map<String, Any>>()
        var t = 0
        while (t < duration && !cancelled) {
            frame(r, t, 1280)?.let { f ->
                val image = InputImage.fromBitmap(f, 0)
                val found = if (text) {
                    Tasks.await(Detector.text.process(image)).textBlocks.flatMap { it.lines }
                        .mapNotNull { line -> line.boundingBox?.let { it to line.text } }
                } else {
                    Tasks.await(Detector.fastFaces.process(image)).map { it.boundingBox to "" }
                }
                val boxes = found.flatMap { (b, _) ->
                    listOf(
                        b.left.toDouble() / f.width, b.top.toDouble() / f.height,
                        b.width().toDouble() / f.width, b.height().toDouble() / f.height)
                }
                out += mapOf("t" to t, "faces" to boxes, "texts" to found.map { it.second })
                f.recycle()
            }
            t += step
            progress(minOf(1.0, t.toDouble() / duration))
        }
        return out
    }

    private fun export(call: MethodCall, result: MethodChannel.Result) {
        val emoji = call.argument<ByteArray>("emoji")
            ?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        val effect = CensorEffect(
            kind = call.argument<String>("effect")!!,
            strength = call.argument<Double>("strength")!!.toFloat(),
            color = (call.argument<Number>("color")!!.toLong() and 0xFFFFFFFF).toInt(),
            emoji = emoji,
            tracks = call.argument<List<Map<String, Any>>>("tracks")!!.map {
                Track(it["oval"] as Boolean, it["solid"] as Boolean, (it["keys"] as List<*>).map { v -> (v as Number).toFloat() }.toFloatArray())
            })
        run(call, listOf(effect), result) {}
    }

    /** Đưa từng khung hình qua phía Dart. Không có [out] thì chỉ để xem thử, file tạm bị xóa ngay. */
    private fun retouch(call: MethodCall, result: MethodChannel.Result) {
        val effect = RetouchEffect(call.argument<Boolean>("faces")!!) { frame, answer ->
            main.post {
                channel.invokeMethod("frame", frame, object : MethodChannel.Result {
                    override fun success(r: Any?) = answer(r)
                    override fun error(code: String, message: String?, details: Any?) = answer(null)
                    override fun notImplemented() = answer(null)
                })
            }
        }
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val effects = mutableListOf<Effect>(
            Presentation.createForWidthAndHeight(width, height, Presentation.LAYOUT_STRETCH_TO_FIT))
        if (call.argument<Boolean>("mirror") == true) {
            effects += ScaleAndRotateTransformation.Builder().setScale(-1f, 1f).build()
        }
        run(call, effects + effect, result) { effect.close() }
    }

    /** [close] được gọi trước khi hủy. */
    private fun run(call: MethodCall, effects: List<Effect>, result: MethodChannel.Result, close: () -> Unit) {
        val keep = call.argument<String>("out")
        val out = keep ?: File(context.cacheDir, "preview.mp4").path
        val media = MediaItem.Builder()
            .setUri(Uri.fromFile(File(call.argument<String>("path")!!)))
            .setClippingConfiguration(MediaItem.ClippingConfiguration.Builder()
                .setStartPositionMs(call.argument<Number>("from")!!.toLong())
                .setEndPositionMs(call.argument<Number>("to")!!.toLong())
                .build())
            .build()
        val item = EditedMediaItem.Builder(media)
            .setRemoveAudio(call.argument<Boolean>("mute")!!)
            .setEffects(Effects(emptyList(), effects))
            .build()
        // Video HDR được đưa về màu thường để mọi máy xem giống nhau.
        val film = Composition.Builder(EditedMediaItemSequence.Builder(item).build())
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL).build()
        var answered = false
        fun finish(block: () -> Unit) {
            if (answered) return
            answered = true
            stop = null
            if (keep == null) File(out).delete()
            block()
        }
        val t = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) =
                    finish { result.success(true) }

                override fun onError(composition: Composition, r: ExportResult, e: ExportException) =
                    finish {
                        android.util.Log.e("VideoChannel", "export", e)
                        result.error("video", "${e.errorCodeName}: ${e.cause}", null)
                    }
            })
            .build()
        stop?.invoke()
        stop = {
            close()
            t.cancel()
            finish { result.success(false) }
        }
        t.start(film, out)
        val holder = ProgressHolder()
        main.post(object : Runnable {
            override fun run() {
                if (answered) return
                if (t.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                    channel.invokeMethod("progress", holder.progress / 100.0)
                }
                main.postDelayed(this, 200)
            }
        })
    }
}
