#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Làm mịn giữ cạnh, một chiều mỗi lượt (ngang rồi dọc).
uniform vec2 uSize;
uniform vec2 uDir;    // bước lấy mẫu, theo điểm ảnh
uniform float uRange; // chênh màu lớn hơn mức này thì coi là cạnh
uniform sampler2D uImg;
out vec4 o;

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec3 c = texture(uImg, p / uSize).rgb;
  vec3 sum = c;
  float w = 1.0;
  for (int i = 1; i <= 7; i++) {
    float f = float(i);
    float g = exp(-f * f / 24.0);
    vec3 a = texture(uImg, (p + uDir * f) / uSize).rgb;
    vec3 b = texture(uImg, (p - uDir * f) / uSize).rgb;
    vec3 da = (a - c) / uRange;
    vec3 db = (b - c) / uRange;
    float wa = g * exp(-dot(da, da));
    float wb = g * exp(-dot(db, db));
    sum += a * wa + b * wb;
    w += wa + wb;
  }
  o = vec4(sum / w, 1.0);
}
