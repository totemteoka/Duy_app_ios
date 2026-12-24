@file:OptIn(UnstableApi::class)

package com.honghoa.blur_pic_censor

import android.content.Context
import android.graphics.Bitmap
import android.opengl.GLES20
import androidx.annotation.OptIn
import androidx.media3.common.VideoFrameProcessingException
import androidx.media3.common.util.GlProgram
import androidx.media3.common.util.GlUtil
import androidx.media3.common.util.Size
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BaseGlShaderProgram
import androidx.media3.effect.GlEffect
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Đưa từng khung hình sang phía Dart để làm đẹp rồi nhận lại, nằm giữa bước giải mã và nén của Media3.
 *
 * [ask] gửi khung đi và gọi hàm trả lời đúng một lần, với: mảng byte RGBA cùng cỡ (thay khung hình), null (giữ nguyên),
 * hoặc một số ms (giữ nguyên, và bỏ qua mọi khung trước thời điểm đó: xem thử trên máy yếu).
 */
class RetouchEffect(
    private val faces: Boolean, private val ask: (Map<String, Any>, (Any?) -> Unit) -> Unit,
) : GlEffect {
    @Volatile private var closed = false
    @Volatile private var waiting: CountDownLatch? = null

    /** Gọi trước khi hủy Transformer, vì luồng vẽ có thể đang chờ phía Dart. */
    fun close() {
        closed = true
        waiting?.countDown()
    }

    override fun toGlShaderProgram(context: Context, useHdr: Boolean) = Program(useHdr)

    inner class Program(useHdr: Boolean) : BaseGlShaderProgram(useHdr, 1) {
        private val gl = GlProgram(VERTEX, COPY).apply {
            setBufferAttribute("aPos", GlUtil.getNormalizedCoordinateBounds(), GlUtil.HOMOGENEOUS_COORDINATE_VECTOR_SIZE)
        }
        private var width = 0
        private var height = 0
        private var made = 0
        private lateinit var raw: ByteBuffer
        private val dot = ByteBuffer.allocateDirect(4)
        private var skip = -1L

        override fun configure(inputWidth: Int, inputHeight: Int): Size {
            width = inputWidth
            height = inputHeight
            raw = ByteBuffer.allocateDirect(width * height * 4)
            free()
            made = GlUtil.createTexture(width, height, false)
            return Size(width, height)
        }

        private fun free() {
            if (made != 0) GlUtil.deleteTexture(made)
            made = 0
        }

        override fun drawFrame(inputTexId: Int, presentationTimeUs: Long) {
            val ms = presentationTimeUs / 1000
            val changed = !closed && ms >= skip && retouch(inputTexId, ms)
            gl.use()
            gl.setSamplerTexIdUniform("uTex", if (changed) made else inputTexId, 0)
            gl.bindAttributesAndUniforms()
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
            // Đọc lại một điểm: chắc chắn vẽ xong rồi mới giao khung cho bộ nén.
            GLES20.glReadPixels(0, 0, 1, 1, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, dot)
            GlUtil.checkGlError()
        }

        private fun retouch(input: Int, ms: Long): Boolean {
            val pixels = read(input)
            val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val found = try {
                bmp.copyPixelsFromBuffer(ByteBuffer.wrap(pixels))
                if (faces) Detector.follow(bmp) else emptyList()
            } finally {
                bmp.recycle()
            }
            val latch = CountDownLatch(1)
            var answer: Any? = null
            waiting = latch
            if (closed) return false
            ask(mapOf("bytes" to pixels, "width" to width, "height" to height, "t" to ms.toInt(), "faces" to found)) {
                answer = it
                latch.countDown()
            }
            // Không trả lời thì báo lỗi, chứ không để lọt một khung chưa làm đẹp.
            if (!latch.await(30, TimeUnit.SECONDS)) throw VideoFrameProcessingException("no answer from Dart")
            if (closed) return false
            (answer as? Number)?.let { skip = it.toLong() }
            val out = answer as? ByteArray ?: return false
            check(out.size == pixels.size) { "frame size" }
            raw.clear()
            for (y in height - 1 downTo 0) raw.put(out, y * width * 4, width * 4)
            raw.flip()
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, made)
            GLES20.glTexSubImage2D(GLES20.GL_TEXTURE_2D, 0, 0, 0, width, height, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, raw)
            // Có máy chép dữ liệu lên GPU sau khi hàm đã trả về; không đợi thì khung bị rách.
            GLES20.glFinish()
            GlUtil.checkGlError()
            return true
        }

        /** Điểm ảnh từ trên xuống; OpenGL đưa ra từ dưới lên. */
        private fun read(texture: Int): ByteArray {
            val old = IntArray(1)
            GLES20.glGetIntegerv(GLES20.GL_FRAMEBUFFER_BINDING, old, 0)
            val fbo = GlUtil.createFboForTexture(texture)
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, fbo)
            raw.clear()
            GLES20.glFinish()
            GLES20.glReadPixels(0, 0, width, height, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, raw)
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, old[0])
            GlUtil.deleteFbo(fbo)
            GlUtil.checkGlError()
            val out = ByteArray(width * height * 4)
            for (y in 0 until height) {
                raw.position((height - 1 - y) * width * 4)
                raw.get(out, y * width * 4, width * 4)
            }
            return out
        }

        override fun release() {
            super.release()
            free()
            gl.delete()
        }
    }

    private companion object {
        const val VERTEX = """
attribute vec4 aPos;
varying vec2 vUv;
void main() { gl_Position = aPos; vUv = aPos.xy * 0.5 + 0.5; }
"""
        const val COPY = """
precision highp float;
uniform sampler2D uTex;
varying vec2 vUv;
void main() { gl_FragColor = vec4(texture2D(uTex, vUv).rgb, 1.0); }
"""
    }
}
