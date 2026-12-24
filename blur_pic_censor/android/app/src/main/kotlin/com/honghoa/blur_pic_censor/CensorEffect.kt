@file:OptIn(UnstableApi::class)

package com.honghoa.blur_pic_censor

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.opengl.GLES20
import androidx.annotation.OptIn
import androidx.media3.common.VideoFrameProcessingException
import androidx.media3.common.util.GlProgram
import androidx.media3.common.util.GlUtil
import androidx.media3.common.util.Size
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BaseGlShaderProgram
import androidx.media3.effect.GlEffect

/** Đường đi của một vùng che: các mốc [ms, x, y, w, h] nối tiếp, tọa độ 0..1 tính từ góc trên-trái. */
class Track(val oval: Boolean, val solid: Boolean, private val k: FloatArray) {
    /** Khung tại thời điểm [ms] vào [out] (tâm x, tâm y, nửa rộng, nửa cao), false nếu chưa/đã hết xuất hiện. */
    fun at(ms: Float, out: FloatArray, o: Int): Boolean {
        val n = k.size / 5
        if (n == 0 || ms < k[0] || ms > k[(n - 1) * 5]) return false
        var i = 0
        while (i < n - 2 && k[(i + 1) * 5] < ms) i++
        val a = i * 5
        val b = minOf(i + 1, n - 1) * 5
        val span = k[b] - k[a]
        val f = if (span <= 0f) 0f else ((ms - k[a]) / span).coerceIn(0f, 1f)
        fun v(j: Int) = k[a + j] + (k[b + j] - k[a + j]) * f
        out[o] = v(1) + v(3) / 2
        out[o + 1] = 1f - (v(2) + v(4) / 2) // OpenGL tính từ dưới lên
        out[o + 2] = v(3) / 2
        out[o + 3] = v(4) / 2
        return true
    }
}

class CensorEffect(
    val kind: String, val strength: Float, val color: Int, val emoji: Bitmap?, val tracks: List<Track>,
) : GlEffect {
    override fun toGlShaderProgram(context: Context, useHdr: Boolean) = CensorProgram(this, useHdr)
}

private const val MAX = 64

private const val VERTEX = """
attribute vec4 aPos;
varying vec2 vUv;
void main() { gl_Position = aPos; vUv = aPos.xy * 0.5 + 0.5; }
"""

/** Thu nhỏ khung hình bằng trung bình cộng, để bước làm mờ lấy ít điểm mà không bị vân. */
private const val SHRINK = """
precision highp float;
uniform sampler2D uTex;
uniform vec2 uStep;
varying vec2 vUv;
void main() {
  vec3 sum = vec3(0.0);
  for (int i = 0; i < 8; i++) {
    for (int j = 0; j < 8; j++) {
      sum += texture2D(uTex, vUv + (vec2(float(i), float(j)) - 3.5) / 8.0 * uStep).rgb;
    }
  }
  gl_FragColor = vec4(sum / 64.0, 1.0);
}
"""

private const val FRAGMENT = """
precision highp float;
uniform sampler2D uTex;
uniform sampler2D uSmall;
uniform sampler2D uEmoji;
uniform vec2 uSize;
uniform int uKind;
uniform float uStrength;
uniform vec4 uColor;
uniform int uCount;
uniform vec4 uBox[$MAX];
uniform float uOval[$MAX];
varying vec2 vUv;

vec3 blurred(vec2 uv, float r) {
  vec3 sum = vec3(0.0);
  float total = 0.0;
  for (int i = -7; i <= 7; i++) {
    for (int j = -7; j <= 7; j++) {
      vec2 d = vec2(float(i), float(j)) / 7.0;
      float w = exp(-2.5 * dot(d, d));
      sum += texture2D(uSmall, clamp(uv + d * r / uSize, 0.0, 1.0)).rgb * w;
      total += w;
    }
  }
  return sum / total;
}

void main() {
  vec4 src = texture2D(uTex, vUv);
  float cover = 0.0;
  int kind = uKind;
  float radius = 0.0;
  vec2 local = vec2(0.0);
  for (int i = 0; i < $MAX; i++) {
    if (i >= uCount) break;
    vec2 d = (vUv - uBox[i].xy) / uBox[i].zw;
    bool oval = uOval[i] > 0.5 && uOval[i] < 1.5; // 0 chữ nhật, 1 bầu dục, 2 chữ nhật luôn tô đặc
    float dist = oval ? length(d) : max(abs(d.x), abs(d.y));
    float c = oval ? 1.0 - smoothstep(0.92, 1.05, dist) : step(dist, 1.0);
    if (uKind == 3 && uOval[i] < 1.5) c = max(abs(d.x), abs(d.y)) <= 1.0 ? 1.0 : 0.0;
    if (c > cover) {
      cover = c;
      local = d;
      kind = uOval[i] > 1.5 ? 2 : uKind;
      radius = min(uBox[i].z * uSize.x, uBox[i].w * uSize.y);
    }
  }
  if (cover <= 0.0) { gl_FragColor = src; return; }
  vec3 hide;
  if (kind == 0) {
    hide = blurred(vUv, radius * uStrength * 1.5);
  } else if (kind == 1) {
    float cell = max(4.0, radius * uStrength * 0.6);
    vec2 uv = (floor(vUv * uSize / cell) + 0.5) * cell / uSize;
    hide = blurred(uv, cell * 0.5);
  } else if (kind == 2) {
    hide = uColor.rgb;
  } else {
    vec4 e = texture2D(uEmoji, vec2(local.x * 0.5 + 0.5, 0.5 - local.y * 0.5));
    cover = e.a;
    hide = e.rgb / max(e.a, 0.001);
  }
  gl_FragColor = vec4(mix(src.rgb, hide, cover), src.a);
}
"""

class CensorProgram(private val fx: CensorEffect, useHdr: Boolean) : BaseGlShaderProgram(useHdr, 1) {
    private val gl = GlProgram(VERTEX, FRAGMENT)
    private val shrink = GlProgram(VERTEX, SHRINK)
    private var small = 0
    private var smallFbo = 0
    private var smallSize = Size(1, 1)
    private val emoji = GlUtil.createTexture(
        fx.emoji ?: Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888))
    private var size = floatArrayOf(1f, 1f)

    init {
        for (p in listOf(gl, shrink)) {
            p.setBufferAttribute(
                "aPos", GlUtil.getNormalizedCoordinateBounds(), GlUtil.HOMOGENEOUS_COORDINATE_VECTOR_SIZE)
        }
    }

    override fun configure(inputWidth: Int, inputHeight: Int): Size {
        size = floatArrayOf(inputWidth.toFloat(), inputHeight.toFloat())
        val k = maxOf(4, minOf(inputWidth, inputHeight) / 54)
        smallSize = Size(maxOf(1, inputWidth / k), maxOf(1, inputHeight / k))
        freeSmall()
        small = GlUtil.createTexture(smallSize.width, smallSize.height, false)
        smallFbo = GlUtil.createFboForTexture(small)
        return Size(inputWidth, inputHeight)
    }

    private fun freeSmall() {
        if (small == 0) return
        GlUtil.deleteFbo(smallFbo)
        GlUtil.deleteTexture(small)
        small = 0
    }

    private fun drawSmall(input: Int) {
        val fbo = IntArray(1)
        val view = IntArray(4)
        GLES20.glGetIntegerv(GLES20.GL_FRAMEBUFFER_BINDING, fbo, 0)
        GLES20.glGetIntegerv(GLES20.GL_VIEWPORT, view, 0)
        GlUtil.focusFramebufferUsingCurrentContext(smallFbo, smallSize.width, smallSize.height)
        shrink.use()
        shrink.setSamplerTexIdUniform("uTex", input, 0)
        shrink.setFloatsUniform("uStep", floatArrayOf(1f / smallSize.width, 1f / smallSize.height))
        shrink.bindAttributesAndUniforms()
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, fbo[0])
        GLES20.glViewport(view[0], view[1], view[2], view[3])
    }

    /** Quá nhiều vùng trong một khung hình: gộp phần thừa thành một khung lớn, thà che rộng còn hơn để lộ. */
    private fun join(b: FloatArray, o: Int, x: FloatArray) {
        for (i in 0..1) {
            val lo = minOf(b[o + i] - b[o + i + 2], x[i] - x[i + 2])
            val hi = maxOf(b[o + i] + b[o + i + 2], x[i] + x[i + 2])
            b[o + i] = (lo + hi) / 2
            b[o + i + 2] = (hi - lo) / 2
        }
    }

    override fun drawFrame(inputTexId: Int, presentationTimeUs: Long) {
        try {
            val boxes = FloatArray(MAX * 4)
            val ovals = FloatArray(MAX)
            var n = 0
            val one = FloatArray(4)
            for (t in fx.tracks) {
                if (!t.at(presentationTimeUs / 1000f, one, 0)) continue
                if (n < MAX) {
                    one.copyInto(boxes, n * 4)
                    ovals[n++] = if (t.solid) 2f else if (t.oval) 1f else 0f
                } else {
                    join(boxes, (MAX - 1) * 4, one)
                    ovals[MAX - 1] = if (t.solid) 2f else 0f
                }
            }
            if (fx.kind == "emoji") {
                // Emoji phải giữ tỉ lệ vuông và phủ hết mặt.
                for (i in 0 until n) {
                    if (ovals[i] == 2f) continue
                    val half = maxOf(boxes[i * 4 + 2] * size[0], boxes[i * 4 + 3] * size[1]) * 1.08f
                    boxes[i * 4 + 2] = half / size[0]
                    boxes[i * 4 + 3] = half / size[1]
                }
            }
            if (n > 0) drawSmall(inputTexId)
            gl.use()
            gl.setSamplerTexIdUniform("uSmall", small, 2)
            gl.setSamplerTexIdUniform("uTex", inputTexId, 0)
            gl.setSamplerTexIdUniform("uEmoji", emoji, 1)
            gl.setFloatsUniform("uSize", size)
            gl.setIntUniform("uKind", when (fx.kind) { "blur" -> 0; "pixel" -> 1; "solid" -> 2; else -> 3 })
            gl.setFloatUniform("uStrength", fx.strength)
            gl.setFloatsUniform("uColor", floatArrayOf(
                Color.red(fx.color) / 255f, Color.green(fx.color) / 255f, Color.blue(fx.color) / 255f, 1f))
            gl.setIntUniform("uCount", n)
            gl.bindAttributesAndUniforms()
            // GlProgram không nhận uniform dạng mảng nên đặt trực tiếp, sau khi nó đã ghi các uniform khác.
            GLES20.glUniform4fv(gl.getUniformLocation("uBox"), MAX, boxes, 0)
            GLES20.glUniform1fv(gl.getUniformLocation("uOval"), MAX, ovals, 0)
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
            GlUtil.checkGlError()
        } catch (e: GlUtil.GlException) {
            throw VideoFrameProcessingException(e, presentationTimeUs)
        }
    }

    override fun release() {
        super.release()
        gl.delete()
        shrink.delete()
        freeSmall()
        GlUtil.deleteTexture(emoji)
    }
}
