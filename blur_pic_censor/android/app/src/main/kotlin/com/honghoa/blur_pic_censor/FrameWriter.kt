package com.honghoa.blur_pic_censor

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/** Ghi các khung RGBA thành file MP4 (H.264). Rộng và cao phải là số chẵn. */
class FrameWriter(private val path: String, private val w: Int, private val h: Int, private val fps: Int) {
    private val codec = MediaCodec.createEncoderByType("video/avc")
    private val muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private val info = MediaCodec.BufferInfo()
    private var format: MediaFormat? = null

    /** Các khung đã nén, giữ lại để nối lặp mà không phải nén lần nữa. */
    private val parts = mutableListOf<Triple<ByteArray, Long, Int>>()
    private var count = 0L

    init {
        val f = MediaFormat.createVideoFormat("video/avc", w, h)
        f.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
        f.setInteger(MediaFormat.KEY_BIT_RATE, w * h * fps / 4)
        f.setInteger(MediaFormat.KEY_FRAME_RATE, fps)
        f.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        f.setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
        f.setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
        f.setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
        codec.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
    }

    private fun input(): Int {
        while (true) {
            val i = codec.dequeueInputBuffer(10_000)
            if (i >= 0) return i
            drain(false)
        }
    }

    fun add(rgba: ByteArray) {
        val i = input()
        val image = codec.getInputImage(i)!!
        val (yp, up, vp) = image.planes
        val yb = yp.buffer
        val ub = up.buffer
        val vb = vp.buffer
        val line = ByteArray(w)
        // BT.709 dải hẹp, khớp với nhãn màu khai ở trên.
        for (y in 0 until h) {
            var s = y * w * 4
            val odd = y and 1 == 1
            for (x in 0 until w) {
                val r = rgba[s].toInt() and 255
                val g = rgba[s + 1].toInt() and 255
                val b = rgba[s + 2].toInt() and 255
                line[x] = (((47 * r + 157 * g + 16 * b + 128) shr 8) + 16).toByte()
                if (!odd && x and 1 == 0) {
                    val c = x / 2
                    ub.put(y / 2 * up.rowStride + c * up.pixelStride,
                        (((-26 * r - 86 * g + 112 * b + 128) shr 8) + 128).toByte())
                    vb.put(y / 2 * vp.rowStride + c * vp.pixelStride,
                        (((112 * r - 102 * g - 10 * b + 128) shr 8) + 128).toByte())
                }
                s += 4
            }
            yb.position(y * yp.rowStride)
            yb.put(line)
        }
        codec.queueInputBuffer(i, 0, w * h * 3 / 2, count++ * 1_000_000L / fps, 0)
        drain(false)
    }

    private fun drain(end: Boolean) {
        while (true) {
            val i = codec.dequeueOutputBuffer(info, if (end) 10_000 else 0)
            if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                format = codec.outputFormat
            } else if (i >= 0) {
                if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0) {
                    val b = codec.getOutputBuffer(i)!!
                    b.position(info.offset)
                    val bytes = ByteArray(info.size)
                    b.get(bytes)
                    parts += Triple(bytes, info.presentationTimeUs, info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME)
                }
                codec.releaseOutputBuffer(i, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            } else if (!end) {
                return
            }
        }
    }

    fun finish(loops: Int) {
        codec.queueInputBuffer(input(), 0, 0, count * 1_000_000L / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        drain(true)
        codec.stop()
        codec.release()
        val track = muxer.addTrack(format!!)
        muxer.start()
        val length = count * 1_000_000L / fps
        for (n in 0 until loops) for ((bytes, at, flags) in parts) {
            info.set(0, bytes.size, n * length + at, flags)
            muxer.writeSampleData(track, ByteBuffer.wrap(bytes), info)
        }
        muxer.stop()
        muxer.release()
    }

    fun abort() {
        try { codec.release() } catch (_: Exception) {}
        try { muxer.release() } catch (_: Exception) {}
        File(path).delete()
    }
}
