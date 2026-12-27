#version 460 core
#include <flutter/runtime_effect.glsl>

// Shows highlights, shadows, vibrance, sharpness and the colour mix. PhotoTone.kt does the
// same when saving; test/fixtures/tone_cases.csv is checked against both.
precision highp float;

uniform vec2 uSize;
uniform vec4 uTone; // highlights, shadows, vibrance, sharpness
uniform vec4 uMix0; // hue, saturation and light of red, then the other colours
uniform vec4 uMix1;
uniform vec4 uMix2;
uniform vec4 uMix3;
uniform vec4 uMix4;
uniform vec4 uMix5;
uniform vec4 uMix6;
uniform vec4 uMix7;
uniform sampler2D uPhoto;

out vec4 fragColor;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 at(vec2 p) {
  return texture(uPhoto, clamp(p, vec2(0.5), uSize - vec2(0.5)) / uSize).rgb;
}

vec3 band(float h, float from, float to, vec4 a, vec4 b) {
  return h >= from && h < to ? mix(a.xyz, b.xyz, (h - from) / (to - from)) : vec3(0.0);
}

float hsv(float n, float h, float s, float v) {
  float k = mod(n + h / 60.0, 6.0);
  return v - v * s * clamp(min(k, 4.0 - k), 0.0, 1.0);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec4 pixel = texture(uPhoto, p / uSize);
  vec3 c = pixel.rgb;

  if (uTone.w != 0.0) {
    float d = max(1.0, max(uSize.x, uSize.y) / 1600.0);
    vec3 around = (at(p + vec2(d, 0.0)) + at(p - vec2(d, 0.0)) + at(p + vec2(0.0, d)) +
                   at(p - vec2(0.0, d)) + at(p + vec2(d, d)) + at(p - vec2(d, d)) +
                   at(p + vec2(d, -d)) + at(p - vec2(d, -d))) / 8.0;
    c = clamp(c + (uTone.w > 0.0 ? 1.6 : 1.0) * uTone.w * (c - around), 0.0, 1.0);
  }

  float l = luma(c);
  float r = 1.0 - l;
  float gain = 1.0 + uTone.y * (uTone.y > 0.0 ? 1.8 : 0.9) * r * r * r +
               uTone.x * (uTone.x < 0.0 ? 1.8 : 0.9) * r * l * l;
  c = clamp(c * gain, 0.0, 1.0);

  float top = max(c.r, max(c.g, c.b));
  float chroma = top - min(c.r, min(c.g, c.b));
  l = luma(c);
  c = clamp(vec3(l) + (c - vec3(l)) * (1.0 + uTone.z * (1.0 - chroma)), 0.0, 1.0);

  top = max(c.r, max(c.g, c.b));
  chroma = top - min(c.r, min(c.g, c.b));
  if (chroma > 0.001) {
    float h;
    if (top == c.r) {
      h = mod((c.g - c.b) / chroma, 6.0) * 60.0;
    } else if (top == c.g) {
      h = ((c.b - c.r) / chroma + 2.0) * 60.0;
    } else {
      h = ((c.r - c.g) / chroma + 4.0) * 60.0;
    }
    vec3 m = band(h, 0.0, 30.0, uMix0, uMix1) + band(h, 30.0, 60.0, uMix1, uMix2) +
             band(h, 60.0, 120.0, uMix2, uMix3) + band(h, 120.0, 180.0, uMix3, uMix4) +
             band(h, 180.0, 225.0, uMix4, uMix5) + band(h, 225.0, 275.0, uMix5, uMix6) +
             band(h, 275.0, 320.0, uMix6, uMix7) + band(h, 320.0, 360.001, uMix7, uMix0);
    float s = chroma / top;
    float turned = h + 30.0 * m.x + 360.0;
    c = vec3(hsv(5.0, turned, s, top), hsv(3.0, turned, s, top), hsv(1.0, turned, s, top));
    l = luma(c);
    c = clamp((vec3(l) + (c - vec3(l)) * (1.0 + m.y)) * (1.0 + 0.6 * m.z * s), 0.0, 1.0);
  }
  fragColor = vec4(c * pixel.a, pixel.a);
}
