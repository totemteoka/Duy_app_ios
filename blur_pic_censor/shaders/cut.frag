#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Tách người khỏi nền: mép gọn lại và bỏ màu nền cũ còn dính ở tóc, vai.
uniform vec2 uSize;
uniform float uEdge;    // âm: ăn vào trong, dương: nới ra
uniform sampler2D uImg;
uniform sampler2D uMask;
uniform sampler2D uNear; // màu người loang ra ngoài mép (đã nhân alpha)
out vec4 o;

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  float m = texture(uMask, uv).a;
  float mid = 0.5 - uEdge * 0.35;
  float a = smoothstep(mid - 0.30, mid + 0.30, m);
  if (a <= 0.003) { o = vec4(0.0); return; }
  vec3 c = texture(uImg, uv).rgb;
  vec4 n = texture(uNear, uv);
  vec3 inner = n.a > 0.02 ? n.rgb / n.a : c;
  c = mix(inner, c, smoothstep(0.55, 0.98, a));
  o = vec4(c * a, a);
}
