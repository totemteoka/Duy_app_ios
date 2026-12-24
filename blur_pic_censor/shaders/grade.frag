#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Nước ảnh: ánh sáng, màu và chất ảnh cho cả tấm.
uniform vec2 uSize;
uniform float uLight;
uniform float uContrast;
uniform float uHigh;
uniform float uShadow;
uniform float uWarm;
uniform float uTint;
uniform float uSat;
uniform float uVib;
uniform float uClear;
uniform float uSharp;
uniform float uDream;
uniform float uFade;
uniform float uGrain;
uniform float uVig;
uniform float uBack;   // mờ phông
uniform float uSpot;   // ánh sáng rọi vào mặt
uniform vec2 uFace;    // tâm mặt
uniform float uUnit;
uniform vec3 uDark;    // màu ngả vùng tối
uniform vec3 uHot;     // màu ngả vùng sáng
uniform float uGrid;   // cỡ hạt
uniform sampler2D uImg;
uniform sampler2D uNear;   // làm mờ ít, cỡ chi tiết khuôn mặt
uniform sampler2D uWide;   // làm mờ nhiều
uniform sampler2D uPhone;  // phông đã làm mờ, độ đục = mức thuộc về nền
out vec4 o;

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float rnd(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = p / uSize;
  vec2 px = 1.0 / uSize;
  vec4 src = texture(uImg, uv);
  vec3 c = src.rgb;
  vec3 near = texture(uNear, uv).rgb;
  vec3 wide = texture(uWide, uv).rgb;

  vec3 around = (texture(uImg, uv + vec2(px.x, 0.0)).rgb + texture(uImg, uv - vec2(px.x, 0.0)).rgb +
                 texture(uImg, uv + vec2(0.0, px.y)).rgb + texture(uImg, uv - vec2(0.0, px.y)).rgb) * 0.25;
  c += (c - around) * uSharp * 1.4;
  c += (vec3(lum(near)) - vec3(lum(wide))) * uClear * 0.26 + (src.rgb - near) * uClear * 0.45;

  vec4 b = texture(uPhone, uv);
  c = mix(c, b.rgb / max(b.a, 0.004), b.a * uBack);

  float w = lum(mix(near, wide, 0.35));
  c *= 1.0 + uShadow * 0.75 * (1.0 - smoothstep(0.0, 0.55, w));
  float hi = smoothstep(0.45, 0.95, w);
  c = uHigh < 0.0 ? c * (1.0 + uHigh * 0.38 * hi) : c + (1.0 - c) * uHigh * 0.45 * hi;

  float spot = exp(-pow(distance(p, uFace) / max(uUnit, 1.0) / 1.25, 2.0));
  c = c * (1.0 + uSpot * (0.38 * spot - 0.16));

  c = clamp(c, 0.0, 1.0);
  c = pow(c, vec3(exp2(-uLight * 0.75)));
  vec3 s = c * c * (3.0 - 2.0 * c);
  c = uContrast > 0.0 ? mix(c, s, uContrast * 0.85) : mix(c, 0.5 + (c - 0.5) * 0.6, -uContrast);

  c *= vec3(1.0 + uWarm * 0.11, 1.0 + uWarm * 0.015, 1.0 - uWarm * 0.13);
  c *= vec3(1.0 + uTint * 0.05, 1.0 - uTint * 0.06, 1.0 + uTint * 0.05);

  float l = lum(c);
  float have = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
  // "Tươi màu" đẩy màu nhạt nhiều hơn, và chừa da để mặt không bị cam.
  float isSkin = smoothstep(0.02, 0.12, c.r - c.g) * smoothstep(0.0, 0.08, c.g - c.b);
  c = mix(vec3(l), c, 1.0 + uSat + uVib * (1.0 - have) * (1.0 - 0.7 * isSkin));

  c += uDark * (1.0 - smoothstep(0.0, 0.6, l)) + uHot * smoothstep(0.4, 1.0, l);
  c = mix(c, c * 0.80 + 0.11, uFade);
  c = 1.0 - (1.0 - c) * (1.0 - wide * wide * uDream * 0.55);
  float d = distance(uv, vec2(0.5)) * 1.414;
  c *= 1.0 - uVig * 0.75 * smoothstep(0.45, 1.05, d);
  c += (rnd(floor(p / max(uGrid, 1.0))) - 0.5) * uGrain * 0.22 * (1.0 - 0.6 * l);
  o = vec4(clamp(c, 0.0, 1.0), 1.0);
}
