#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// Lunar Radiance: the soft light that blooms around the Moon's limb.
//
// Drawn in a square canvas over the Moon disc, added to what is below
// (BlendMode.plus): outside the Moon that is the sky; just inside its edge the
// rim bleeds a little onto the Moon. View frame: x right, y up, z towards the viewer. Every
// number comes from Dart: lib/ui/widgets/lunar_radiance.dart is the one place
// to tune it, and it repeats this maths so it can be unit-tested.
//
// Model, at a limb-relative point (angle around the Moon, distance d beyond
// the limb in Moon radii):
//   radiance = rim * mix(darkSide, 1, lit) + corona * litC + haze * litH
//   rim      a thin, bright, near-white edge hugging the limb
//   corona   a white-blue glow that fades out by ~0.3 radii
//   haze     a fainter, deeper-blue glow that fades out by ~0.5
//   The layers overlap and hand over to each other; colour (white -> blue)
//   tells them apart, not hard edges.
//   lit      is the surface just inside this part of the limb sunlit?
//            Soft window on dot(surface normal, sun), scaled by the phase so a
//            full moon is lit all round and a new moon not at all.
//   darkSide the faint glow that stays on the unlit limb (never a hole)

uniform vec2 uSize;        // floats 0-1:   canvas size in pixels
uniform vec3 uSun;         // floats 2-4:   Moon-to-Sun unit vector
uniform float uRadius;     // float 5:      Moon radius in pixels
uniform vec2 uRim;         // floats 6-7:   amp, scale
uniform vec4 uCorona;      // floats 8-11:  amp, edgeStart, edgeEnd, decay
uniform vec2 uHaze;        // floats 12-13: amp, scale
uniform vec3 uFade;        // floats 14-16: hazeFadeStart, reach, intensity
uniform vec4 uDark;        // floats 17-20: darkNear, darkFar, darkSpan, refIllumination
uniform vec3 uTerm;        // floats 21-23: windowLo, windowHi, cosPhi
uniform vec3 uTintRim;     // floats 24-26
uniform vec3 uTintCorona;  // floats 27-29
uniform vec3 uTintHaze;    // floats 30-32
uniform vec2 uBleed;       // floats 33-34: rim bleed inwards: amp, depth
uniform vec4 uEdge;        // floats 35-38: corona limb window lo, hi; haze limb window lo, hi

out vec4 fragColor;

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uRadius;
  p.y = -p.y;

  float r = length(p);
  float d = r - 1.0;
  // Outside the reach, or deep inside the disc: nothing to add.
  if (d >= uFade.y || d <= -6.0 * uBleed.y) {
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

  // Three layers outside the limb, each its own shape and colour so they stay
  // readable. Just inside the limb only the rim continues, fading inwards.
  float outer = max(d, 0.0);
  float rim = (d > 0.0) ? uRim.x * exp(-outer / uRim.y)
                        : uBleed.x * exp(d / uBleed.y);
  float corona = uCorona.x * (1.0 - smoothstep(uCorona.y, uCorona.z, outer)) * exp(-outer / uCorona.w);
  float haze = uHaze.x * exp(-outer / uHaze.y) * (1.0 - smoothstep(uFade.x, uFade.y, outer));
  if (d <= 0.0) {
    corona = 0.0;
    haze = 0.0;
  }

  // The dark limb's light is scattered from the lit part, so it scales with how
  // much of the Moon is lit (1 at the reference phase and fuller, 0 at new).
  float darkScale = clamp(((1.0 + uSun.z) * 0.5) / uDark.w, 0.0, 1.0);
  float dark = mix(uDark.x, uDark.y, smoothstep(0.0, uDark.z, outer)) * darkScale;
  // The rim keeps a faint share on the dark limb ...
  float mask = mix(dark, 1.0, lit) * uFade.z;

  // ... while the corona and haze follow the sunlit limb and trail off over the
  // terminator (the corona further than the haze). Near full moon the Sun
  // points at the viewer, so the whole limb counts as lit; at new moon `gain`
  // is 0.
  float sxy = length(uSun.xy);
  float cosD = dot(dir, uSun.xy) / max(sxy, 1e-4);
  float spread = smoothstep(0.0, 0.5, sxy);
  float litC = mix(1.0, smoothstep(uEdge.x, uEdge.y, cosD), spread) * gain * uFade.z;
  float litH = mix(1.0, smoothstep(uEdge.z, uEdge.w, cosD), spread) * gain * uFade.z;

  vec3 layers = rim * uTintRim * mask +
                corona * uTintCorona * litC +
                haze * uTintHaze * litH;

  // Under one 8-bit step of noise stops banding in the dark, soft falloff.
  float noise = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453);
  vec3 radiance = layers * (1.0 + (noise - 0.5) / 255.0);

  // Alpha 0 with BlendMode.plus adds the RGB to the sky and leaves alpha alone.
  fragColor = vec4(radiance, 0.0);
}
