#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Chỉnh da, mắt, răng của một khuôn mặt.
uniform vec2 uSize;
uniform vec2 uCenter;
uniform float uUnit;  // bề ngang mặt (px)
uniform vec3 uSkin;   // màu da trung bình
uniform float uSmooth;
uniform float uSpots;
uniform float uBright;
uniform float uTone;   // âm: hồng, dương: ấm
uniform float uTan;
uniform float uMatte;
uniform float uGlow;
uniform float uCircles;
uniform float uTeeth;
uniform float uEyes;
uniform sampler2D uImg;
uniform sampler2D uLow;    // ảnh thu nhỏ
uniform sampler2D uSoft;   // ảnh thu nhỏ đã làm mịn
uniform sampler2D uMask;   // R da, G miệng, B quầng mắt
uniform sampler2D uMask2;  // R mắt, G người
uniform sampler2D uClean;  // ảnh thu nhỏ đã xóa mụn
uniform sampler2D uFull;   // ảnh thu nhỏ đã lấp mọi đốm nhỏ, để đo màu da
out vec4 o;

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = p / uSize;
  vec3 c = texture(uImg, uv).rgb;
  vec3 low = texture(uLow, uv).rgb;
  vec3 soft = texture(uSoft, uv).rgb;
  vec3 m = texture(uMask, uv).rgb;
  vec3 m2 = texture(uMask2, uv).rgb;
  vec3 clean = texture(uClean, uv).rgb;
  vec3 flat_ = texture(uFull, uv).rgb;
  float avg = lum(uSkin);

  // Giống màu da tới đâu: bỏ qua tóc lòa xòa, gọng kính, tay áo.
  vec3 hue = flat_ / (flat_.r + flat_.g + flat_.b + 0.02);
  vec3 ref = uSkin / (uSkin.r + uSkin.g + uSkin.b + 0.02);
  float far = distance(hue, ref);
  float lit = smoothstep(0.22, 0.42, lum(flat_) / max(avg, 0.05));
  float face = m.r * (1.0 - smoothstep(0.10, 0.18, far)) * lit;
  float near = 1.0 - smoothstep(2.2, 4.0, distance(p, uCenter) / uUnit);
  float body = m2.g * (1.0 - smoothstep(0.035, 0.08, far)) * smoothstep(0.35, 0.6, lum(flat_) / max(avg, 0.05)) * near;
  float skin = max(face, body);

  // Tách ba lớp: nền sáng tối, vết loang, và lỗ chân lông. Chỉ giảm lớp giữa nên da vẫn thật.
  vec3 mid = clean - soft;
  vec3 fine = c - low;
  mid = max(mid, vec3(-mix(1.0, 0.03, uSpots)));
  fine = max(fine, vec3(-mix(1.0, 0.06, uSpots)));
  fine *= 1.0 - 0.6 * smoothstep(0.02, 0.10, distance(clean, low));
  vec3 r = mix(c, soft + mid * (1.0 - uSmooth * 0.9) + fine * (1.0 - uSmooth * 0.45), face);

  // Quầng mắt: kéo phần tối về gần màu da, giữ chi tiết.
  vec3 lift = max(uSkin * 1.02 - soft, vec3(0.0));
  r += lift * m.b * uCircles * 0.75;

  float over = smoothstep(avg + 0.08, avg + 0.4, lum(soft));
  r = mix(r, r * (1.0 - 0.28 * over) + uSkin * 0.06 * over, face * uMatte);
  r += vec3(1.0, 0.95, 0.88) * smoothstep(avg - 0.02, avg + 0.28, lum(soft)) * face * uGlow * 0.16;

  r = clamp(r, 0.0, 1.0);
  // Da càng sẫm càng làm sáng nhẹ, và giữ sắc da để không bị tái xám.
  float ease = mix(0.35, 1.0, smoothstep(0.25, 0.58, avg));
  vec3 raised = pow(r, vec3(1.0 - uBright * 0.38 * ease * skin));
  vec3 t = mix(raised, r * lum(raised) / max(lum(r), 0.02), 0.6);
  t *= mix(vec3(1.0), uTone > 0.0 ? vec3(1.035, 1.0, 0.90) : vec3(1.03, 0.965, 1.02), abs(uTone) * skin);
  t = mix(t, pow(t, vec3(1.22, 1.38, 1.55)), uTan * skin);
  r = t;

  // Răng: chỉ điểm sáng, ít đỏ trong miệng.
  float l = lum(r);
  float redness = (r.r - r.g) / max(r.r, 0.05);
  float teeth = m.g * smoothstep(0.28, 0.5, l) * (1.0 - smoothstep(0.16, 0.32, redness)) * uTeeth;
  r = mix(r, pow(mix(r, vec3(l) * vec3(1.0, 1.0, 1.02), 0.75), vec3(0.8)), teeth);

  // Mắt: lòng trắng sạch hơn, tròng mắt trong và rõ hơn.
  float white = smoothstep(0.35, 0.6, l) * (1.0 - smoothstep(0.12, 0.35, redness));
  vec3 e = r + (c - low) * 0.9;
  e = mix(e * 1.12, mix(e, vec3(l), 0.6) * 1.12, white);
  r = mix(r, e, m2.r * uEyes);
  o = vec4(clamp(r, 0.0, 1.0), 1.0);
}
