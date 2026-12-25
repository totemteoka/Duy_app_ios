package com.honghoa.sunnyreel

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.DefaultVideoFrameProcessor
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.RgbMatrix
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel.Result
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread

/** Tráng phim: cắt khung 4:3, phủ màu, ghép các đoạn. Phía Dart: lib/film.dart. */
@OptIn(UnstableApi::class)
class Film(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())

    fun handle(call: MethodCall, result: Result) {
        when (call.method) {
            "render" -> render(call, result)
            "length" -> length(call.argument<String>("input")!!, result)
            "thumb" -> thumb(call.argument<String>("input")!!, result)
            else -> result.notImplemented()
        }
    }

    private fun render(call: MethodCall, result: Result) {
        val output = File(call.argument<String>("output")!!)
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        // Phim từ album giữ trọn khung hình, phim quay thì cắt giữa như trên màn hình lật.
        val layout = if (call.argument<Boolean>("fit") == true) Presentation.LAYOUT_SCALE_TO_FIT else Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP
        val effects = mutableListOf<Effect>(
            Presentation.createForWidthAndHeight(width, height, layout))
        call.argument<List<Double>>("matrix")?.let { effects += matrix(it) }
        call.argument<String>("overlay")?.let {
            effects += OverlayEffect(listOf(BitmapOverlay.createStaticBitmapOverlay(BitmapFactory.decodeFile(it))))
        }
        val clips = call.argument<List<String>>("inputs")!!.map {
            val item = MediaItem.Builder().setUri(Uri.fromFile(File(it)))
            val still = !it.endsWith(".mp4") && call.hasArgument("still")
            // Ảnh và tấm tiêu đề đứng yên một lúc như một đoạn phim.
            if (still) item.setImageDurationMs(call.argument<Int>("still")!!.toLong())
            EditedMediaItem.Builder(item.build()).setEffects(Effects(emptyList(), effects)).apply { if (still) setFrameRate(30) }.build()
        }
        val tracks = mutableListOf(EditedMediaItemSequence.withAudioAndVideoFrom(clips))
        call.argument<String>("music")?.let {
            tracks += EditedMediaItemSequence.withAudioFrom(listOf(EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(File(it)))).build()))
        }
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            // Tính màu thẳng trên giá trị điểm ảnh, để video giống hệt hình xem trước.
            .setVideoFrameProcessorFactory(DefaultVideoFrameProcessor.Factory.Builder()
                .setSdrWorkingColorSpace(DefaultVideoFrameProcessor.WORKING_COLOR_SPACE_ORIGINAL).build())
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) = result.success(true)
                override fun onError(composition: Composition, exportResult: ExportResult, e: ExportException) {
                    output.delete()
                    result.error("film", e.message, e.errorCodeName)
                }
            }).build()
        try {
            transformer.start(Composition.Builder(tracks).build(), output.path)
        } catch (e: Exception) {
            result.error("film", e.message, null)
        }
    }

    /** Ma trận 4x5 theo hàng của Flutter (phần cộng tính theo 0-255) sang 4x4 theo cột của OpenGL. */
    private fun matrix(m: List<Double>): RgbMatrix {
        val out = FloatArray(16)
        for (row in 0..3) for (col in 0..3) out[col * 4 + row] = m[row * 5 + col].toFloat()
        for (row in 0..2) out[12 + row] = (m[row * 5 + 4] / 255).toFloat()
        return RgbMatrix { _, _ -> out }
    }

    private fun length(path: String, result: Result) = thread {
        val ms = try {
            val r = MediaMetadataRetriever()
            r.setDataSource(path)
            r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toInt().also { r.release() }
        } catch (e: Exception) {
            null
        }
        main.post { result.success(ms ?: 0) }
    }

    private fun thumb(path: String, result: Result) = thread {
        val bytes = try {
            val r = MediaMetadataRetriever()
            r.setDataSource(path)
            val frame = r.getFrameAtTime(0)
            r.release()
            frame?.let { f ->
                val small = Bitmap.createScaledBitmap(f, 480, 480 * f.height / f.width, true)
                ByteArrayOutputStream().also { small.compress(Bitmap.CompressFormat.JPEG, 85, it) }.toByteArray()
            }
        } catch (e: Exception) {
            null
        }
        main.post { result.success(bytes) }
    }
}
