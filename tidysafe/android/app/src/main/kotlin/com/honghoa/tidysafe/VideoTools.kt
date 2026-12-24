package com.honghoa.tidysafe

import android.app.Dialog
import android.graphics.Color
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.view.Gravity
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.MediaController
import android.widget.VideoView
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import java.io.File
import java.io.RandomAccessFile
import kotlin.math.min

/** Nén video bằng bộ mã hóa của máy và phát video ngay trong app. */
@OptIn(UnstableApi::class)
class VideoTools(private val activity: MainActivity, private val progress: (Double) -> Unit) {
    private var job: Transformer? = null
    private var current: Reply? = null
    private var output: File? = null
    private var player: Dialog? = null

    private class Info(val w: Int, val h: Int, val ms: Long, val bitrate: Int, val taken: Long)

    private fun info(uri: Uri): Info {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(activity, uri)
            fun num(key: Int) = r.extractMetadata(key)?.toLongOrNull() ?: 0
            val w = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH).toInt()
            val h = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT).toInt()
            val turned = num(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) % 180 != 0L
            val taken = activity.contentResolver.query(uri, arrayOf("datetaken"), null, null, null)
                ?.use { if (it.moveToFirst()) it.getLong(0) else 0L } ?: 0L
            return Info(
                if (turned) h else w, if (turned) w else h, num(MediaMetadataRetriever.METADATA_KEY_DURATION),
                num(MediaMetadataRetriever.METADATA_KEY_BITRATE).toInt(), taken,
            )
        } finally {
            r.release()
        }
    }

    /** Cạnh ngắn và bitrate hình của từng mức. Không bao giờ cao hơn bản gốc. */
    private fun target(i: Info, quality: String): Pair<Int, Int> {
        val (side, rate) = when (quality) {
            "high" -> 1080 to 6_000_000
            "small" -> 540 to 1_300_000
            else -> 720 to 2_800_000
        }
        val short = min(i.w, i.h)
        return min(side, short) to (if (i.bitrate > 0) min(rate, i.bitrate) else rate)
    }

    fun estimate(uri: Uri, quality: String): Long {
        val i = info(uri)
        return (target(i, quality).second + 128_000L) * i.ms / 8000
    }

    fun compress(uri: Uri, quality: String, path: String, reply: Reply) {
        if (job != null) return reply.fail(Problem("Another video is still being compressed."))
        val i = try { info(uri) } catch (e: Exception) { null }
        if (i == null || i.w <= 0 || i.h <= 0) return reply.fail(Problem("This video could not be opened."))
        val (short, rate) = target(i, quality)
        // Bộ mã hóa chỉ nhận kích thước chẵn.
        val height = (if (i.w >= i.h) short else (short.toLong() * i.h / i.w).toInt()) / 2 * 2
        val file = File(path)
        val item = EditedMediaItem.Builder(MediaItem.fromUri(uri))
            .setEffects(Effects(listOf(), listOf(Presentation.createForHeight(height))))
            .build()
        val t = Transformer.Builder(activity.applicationContext)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(
                DefaultEncoderFactory.Builder(activity.applicationContext)
                    .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(rate).build())
                    .build()
            )
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, result: ExportResult) {
                    finish()
                    // Nhãn ngày sai thì video nhảy lên đầu thư viện như vừa quay hôm nay.
                    runCatching { if (i.taken > 0) stampDate(file, i.taken) }
                    reply.ok(file.length())
                }

                override fun onError(composition: Composition, result: ExportResult, e: ExportException) {
                    finish()
                    file.delete()
                    android.util.Log.w("TidySafe", e)
                    reply.fail(Problem("This phone could not compress this video."))
                }
            })
            .build()
        job = t
        current = reply
        output = file
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        t.start(
            Composition.Builder(EditedMediaItemSequence.Builder(item).build())
                .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
                .build(),
            path,
        )
        val holder = ProgressHolder()
        Reply.main.post(object : Runnable {
            override fun run() {
                if (job !== t) return
                if (t.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) progress(holder.progress / 100.0)
                Reply.main.postDelayed(this, 250)
            }
        })
    }

    private fun finish() {
        job = null
        current = null
        output = null
        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    fun cancel() {
        val t = job ?: return
        val reply = current
        val file = output
        finish()
        t.cancel()
        file?.delete()
        reply?.ok(null)
    }

    fun close() {
        cancel()
        closePlayer()
    }

    /** Ghi lại ngày quay trong các hộp mvhd, tkhd, mdhd của file MP4. */
    private fun stampDate(file: File, ms: Long) {
        val seconds = ms / 1000 + 2_082_844_800L // MP4 đếm từ năm 1904
        RandomAccessFile(file, "rw").use { f ->
            fun walk(start: Long, end: Long) {
                var at = start
                while (at + 8 <= end) {
                    f.seek(at)
                    var size = f.readInt().toLong() and 0xffffffffL
                    val type = ByteArray(4).also(f::readFully).toString(Charsets.US_ASCII)
                    var head = 8L
                    if (size == 1L) { size = f.readLong(); head = 16 }
                    if (size == 0L) size = end - at
                    if (size < head) return
                    when (type) {
                        "moov", "trak", "mdia" -> walk(at + head, at + size)
                        "mvhd", "tkhd", "mdhd" -> {
                            f.seek(at + head)
                            val long = f.readInt() ushr 24 == 1
                            repeat(2) { if (long) f.writeLong(seconds) else f.writeInt(seconds.toInt()) }
                        }
                    }
                    at += size
                }
            }
            walk(0, f.length())
        }
    }

    /** Phát trong một lớp phủ của chính app, để két không bị khóa giữa chừng vì app bị coi là đã ẩn. */
    fun play(uri: Uri, private: Boolean, reply: Reply) {
        closePlayer()
        val view = VideoView(activity)
        val box = FrameLayout(activity).apply {
            setBackgroundColor(Color.BLACK)
            addView(view, FrameLayout.LayoutParams(-1, -1, Gravity.CENTER))
        }
        val screen = Dialog(activity, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
        screen.setContentView(box)
        if (private && !BuildConfig.DEBUG) screen.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        screen.window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        view.setMediaController(MediaController(activity).apply { setAnchorView(box) })
        view.setOnPreparedListener { view.start(); reply.ok() }
        view.setOnErrorListener { _, _, _ ->
            reply.fail(Problem("This video could not be opened."))
            screen.dismiss()
            true
        }
        screen.setOnDismissListener {
            view.stopPlayback()
            if (player === screen) player = null
            reply.ok()
        }
        player = screen
        screen.show()
        if (uri.scheme == "file") view.setVideoPath(uri.toString().removePrefix("file://")) else view.setVideoURI(uri)
    }

    fun closePlayer() {
        player?.dismiss()
        player = null
    }
}
