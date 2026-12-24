#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Tìm và lấp các đốm nhỏ sẫm màu.
//   uMode 0: lấy sáng nhất quanh điểm, 1: lấy tối nhất. Chạy 0 rồi 1 thì đốm nhỏ hơn bán kính biến mất.
//   uMode 2: trộn bản đã lấp (uB) vào ảnh (uA) ở đúng những chỗ là mụn.
uniform vec2 uSize;
uniform vec2 uDir;
uniform float uMode;
uniform float uAmount;
uniform sampler2D uA;
uniform sampler2D uB;
out vec4 o;

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec3 c = texture(uA, p / uSize).rgb;
  if (uMode > 1.5) {
    vec3 d = texture(uB, p / uSize).rgb - c;
    // Mụn mất nhiều xanh lá hơn đỏ; bóng đổ và nếp mặt thì tối đều nên được giữ lại.
    float red = d.g - 0.8 * d.r;
    float dark = smoothstep(0.10, 0.22, d.g) * 0.5;
    float k = max(smoothstep(0.015, 0.06, red), dark);
    o = vec4(c + d * k * uAmount, 1.0);
    return;
  }
  for (int i = 1; i <= 8; i++) {
    vec3 a = texture(uA, (p + uDir * float(i)) / uSize).rgb;
    vec3 b = texture(uA, (p - uDir * float(i)) / uSize).rgb;
    c = uMode < 0.5 ? max(c, max(a, b)) : min(c, min(a, b));
  }
  o = vec4(c, 1.0);
}
