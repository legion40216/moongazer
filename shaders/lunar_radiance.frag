#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// Lunar Radiance: the soft light that blooms around the Moon's limb.
//
// Drawn in a square canvas behind the opaque Moon disc, added to the sky
// (BlendMode.plus). View frame: x right, y up, z towards the viewer. Every
// number comes from Dart: lib/ui/widgets/lunar_radiance.dart is the one place
// to tune it, and it repeats this maths so it can be unit-tested.
//
// Model, at a limb-relative point (angle around the Moon, distance d beyond
// the limb in Moon radii):
//   radiance = radial(d) * mix(darkSide(d), 1, lit) * tint(d)
//   radial   two exponentials (tight core + wide bloom), faded to 0 at reach
//   lit      is the surface just inside this part of the limb sunlit?
//            Soft window on dot(surface normal, sun), scaled by the phase so a
//            full moon is lit all round and a new moon not at all.
//   darkSide the faint glow that stays on the unlit limb (never a hole)

uniform vec2 uSize;        // floats 0-1:   canvas size in pixels
uniform vec3 uSun;         // floats 2-4:   Moon-to-Sun unit vector
uniform float uRadius;     // float 5:      Moon radius in pixels
uniform vec4 uProfile;     // floats 6-9:   nearAmp, farAmp, nearScale, farScale
uniform vec3 uFade;        // floats 10-12: fadeStart, reach, intensity
uniform vec4 uDark;        // floats 13-16: darkNear, darkFar, darkSpan, refIllumination
uniform vec3 uTerm;        // floats 17-19: windowLo, windowHi, cosPhi
uniform vec3 uTintNear;    // floats 20-22: colour at the limb
uniform vec3 uTintFar;     // floats 23-25: colour far from the limb
uniform float uTintSpan;   // float 26:     distance over which tint changes

out vec4 fragColor;

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uRadius;
  p.y = -p.y;

  float r = length(p);
  float d = r - 1.0;
  if (d <= 0.0 || d >= uFade.y) {
    fragColor = vec4(0.0);
    return;
  }
  vec2 dir = p / r;

  // Surface normal just inside the limb: mostly sideways, a little towards
  // the viewer (cosPhi). Its angle to the Sun says whether this limb is lit.
  float cosPhi = uTerm.z;
  float sinPhi = sqrt(1.0 - cosPhi * cosPhi);
  float s = sinPhi * dot(dir, uSun.xy) + cosPhi * uSun.z;

  // The brightest limb point for this phase sets what "fully lit" means.
  float sMax = sinPhi * length(uSun.xy) + cosPhi * uSun.z;
  float winMax = smoothstep(uTerm.x, uTerm.y, sMax);
  float gain = smoothstep(uTerm.x, cosPhi, sMax);
  float lit = clamp(smoothstep(uTerm.x, uTerm.y, s) / max(winMax, 1e-4), 0.0, 1.0) * gain;

  float radial = uProfile.x * exp(-d / uProfile.z) + uProfile.y * exp(-d / uProfile.w);
  radial *= 1.0 - smoothstep(uFade.x, uFade.y, d);

  // The dark limb's light is scattered from the lit part, so it scales with how
  // much of the Moon is lit (1 at the reference phase and fuller, 0 at new).
  float darkScale = clamp(((1.0 + uSun.z) * 0.5) / uDark.w, 0.0, 1.0);
  float dark = mix(uDark.x, uDark.y, smoothstep(0.0, uDark.z, d)) * darkScale;
  float level = radial * mix(dark, 1.0, lit) * uFade.z;

  vec3 tint = mix(uTintNear, uTintFar, smoothstep(0.0, uTintSpan, d));

  // Under one 8-bit step of noise stops banding in the dark, soft falloff.
  float noise = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453);
  vec3 radiance = tint * level * (1.0 + (noise - 0.5) / 255.0);

  // Alpha 0 with BlendMode.plus adds the RGB to the sky and leaves alpha alone.
  fragColor = vec4(radiance, 0.0);
}
