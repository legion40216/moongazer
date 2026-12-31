#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// The Moon as a lit sphere. Draws a disc that fills the whole drawing area.
//
// Frames: "view" = x right, y up, z towards the viewer. "body" = the Moon's
// own frame: x east, y north, z the point under the viewer in the sky view.
// uCol0..2 are the columns of the body->view rotation.

uniform vec2 uSize;        // floats 0-1:   drawing area in pixels
uniform vec3 uSun;         // floats 2-4:   unit vector Moon -> Sun, view frame
uniform vec3 uCol0;        // floats 5-7
uniform vec3 uCol1;        // floats 8-10
uniform vec3 uCol2;        // floats 11-13
uniform float uEarthshine; // float 14: brightness of the unlit side, ~0.04
uniform float uRelief;     // float 15: 0 = smooth ball, 1 = full crater relief
uniform float uSoftness;   // float 16: terminator softness (dot-product units)
uniform sampler2D uColor;  // sampler 0: equirectangular colour map
uniform sampler2D uNormal; // sampler 1: tangent-space normal map (x east, y north)

out vec4 fragColor;

const float PI = 3.14159265359;

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float rad = 0.5 * min(uSize.x, uSize.y);
  vec2 p = (frag - 0.5 * uSize) / rad;
  p.y = -p.y;

  float r = length(p);
  if (r >= 1.0) {
    fragColor = vec4(0.0);
    return;
  }
  // About one pixel of anti-aliasing at the edge.
  float cover = clamp((1.0 - r) * rad, 0.0, 1.0);

  // Point on the sphere under this pixel, in the view frame, and in the body frame.
  vec3 nv = vec3(p, sqrt(max(1.0 - r * r, 0.0)));
  vec3 b = vec3(dot(uCol0, nv), dot(uCol1, nv), dot(uCol2, nv));

  float lon = atan(b.x, b.z);
  float lat = asin(clamp(b.y, -1.0, 1.0));
  vec2 uv = vec2(lon / (2.0 * PI) + 0.5, 0.5 - lat / PI);

  vec3 albedo = texture(uColor, uv).rgb;
  vec3 t = texture(uNormal, uv).rgb * 2.0 - 1.0;

  // Local east/north at this point, then the relief-perturbed normal.
  float cl = cos(lon);
  float sl = sin(lon);
  float cp = cos(lat);
  float sp = sin(lat);
  vec3 east = vec3(cl, 0.0, -sl);
  vec3 north = vec3(-sp * sl, cp, -sp * cl);
  // Relief fades out towards full moon: with the Sun behind the viewer the
  // real Moon looks flat, and exaggerated slopes would add fake shading.
  float k = uRelief * (1.0 - 0.7 * max(uSun.z, 0.0));
  vec3 nb = normalize(east * (t.x * k) + north * (t.y * k) + b * t.z);
  vec3 nview = uCol0 * nb.x + uCol1 * nb.y + uCol2 * nb.z;

  float d = dot(nview, uSun);
  // Mountains may catch light a little past the smooth-sphere terminator,
  // but not deep into the dark side.
  float geo = dot(nv, uSun);
  float lit = smoothstep(0.0, uSoftness, d) * smoothstep(-0.06, 0.03, geo);
  float shade = 0.7 + 0.3 * clamp(d, 0.0, 1.0);

  vec3 day = albedo * shade * lit;
  vec3 night = albedo * uEarthshine * vec3(0.6, 0.75, 1.0) * (1.0 - lit);
  vec3 col = day + night;

  // Premultiplied alpha.
  fragColor = vec4(col * cover, cover);
}
