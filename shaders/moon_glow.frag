#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// A soft glow around the Moon, drawn BEHIND the disc (the Moon is opaque and
// painted on top, so only the part outside the limb shows).
//
// It hugs the sunlit limb: a point on the limb glows if the surface just inside
// it is lit, so a full moon glows all round, a quarter on its lit half and a
// crescent along its lit arc only. The dark limb stays dark.
//
// View frame: x right, y up, z towards the viewer.

uniform vec2 uSize;        // floats 0-1:  drawing area in pixels (bigger than the disc)
uniform vec3 uSun;         // floats 2-4:  unit vector Moon -> Sun, view frame
uniform vec3 uTint;        // floats 5-7:  glow colour, 0-1 per channel
uniform float uIntensity;  // float 8:     peak opacity at the limb (strength * phase gain)
uniform float uReach;      // float 9:     how far the glow extends, in Moon radii
uniform float uRadius;     // float 10:    Moon radius in pixels
uniform float uAmbient;    // float 11:    thin rim kept on the unlit limb (0 = none, 1 = as bright as lit)

out vec4 fragColor;

float hash(vec2 q) {
  return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uRadius;
  p.y = -p.y;

  float r = length(p);
  // Distance outside the limb, in Moon radii. Under the disc it is 0, so the
  // glow runs a little beneath the antialiased edge and leaves no dark hairline.
  float x = max(r - 1.0, 0.0);

  // Is the surface just inside this part of the limb lit? (~20 degrees in.)
  vec2 n = r > 1e-4 ? p / r : vec2(0.0, 1.0);
  float side = 0.937 * dot(n, uSun.xy) + 0.35 * uSun.z;
  float lit = smoothstep(-0.15, 0.25, side);

  // A bright core at the limb plus a wide soft skirt, fading to exactly zero at
  // uReach so nothing is cut off at the edge of the drawing area. The unlit
  // limb keeps a thin rim (the core only, scaled by uAmbient); the skirt is
  // lit-side only, so the dark side does not bloom.
  float core = exp(-x / 0.045);
  float skirt = exp(-x / 0.24);
  float prof = 0.4 * core * max(lit, uAmbient) + 0.6 * skirt * lit;
  float fade = 1.0 - smoothstep(0.25 * uReach, uReach, x);

  float a = uIntensity * prof * fade;
  if (a < 0.0005) {
    fragColor = vec4(0.0);
    return;
  }
  // Under one 8-bit step of noise: stops visible banding on the black sky.
  a = clamp(a + (hash(frag) - 0.5) / 255.0, 0.0, 1.0);

  // Premultiplied alpha.
  fragColor = vec4(uTint * a, a);
}
