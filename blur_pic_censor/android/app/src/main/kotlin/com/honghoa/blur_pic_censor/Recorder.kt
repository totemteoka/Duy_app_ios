package com.honghoa.blur_pic_censor

import android.content.Context
import android.media.MediaRecorder
import android.os.Build
import android.util.Log
import android.view.Surface
import java.io.File

/** Quay video từ một Surface kèm tiếng micro (nếu [sound]). [turn]: số độ phải xoay để hình đứng thẳng. */
class Recorder(context: Context, private val path: String, width: Int, height: Int, turn: Int, sound: Boolean) {
    @Suppress("DEPRECATION")
    private val tape = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(context) else MediaRecorder()
    val surface: Surface

    init {
        try {
            if (sound) tape.setAudioSource(MediaRecorder.AudioSource.CAMCORDER)
            tape.setVideoSource(MediaRecorder.VideoSource.SURFACE)
            tape.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            tape.setVideoEncoder(MediaRecorder.VideoEncoder.H264)
            tape.setVideoSize(width, height)
            tape.setVideoFrameRate(30)
            tape.setVideoEncodingBitRate(width * height * 6)
            if (sound) {
                tape.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                tape.setAudioSamplingRate(44100)
                tape.setAudioEncodingBitRate(128_000)
            }
            tape.setOrientationHint(turn)
            tape.setOutputFile(path)
            tape.prepare()
            surface = tape.surface
            tape.start()
        } catch (e: Throwable) {
            tape.release()
            File(path).delete()
            throw e
        }
    }

    /** Trả về false nếu chưa kịp có hình nào; khi đó file bị xóa. */
    fun stop(): Boolean = try {
        tape.stop()
        true
    } catch (e: RuntimeException) {
        Log.w("Recorder", "stop", e)
        File(path).delete()
        false
    } finally {
        tape.release()
    }
}
