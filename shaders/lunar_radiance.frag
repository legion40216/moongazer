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
//   radiance = rim * mix(darkSide, 1, litRim) + corona * litCorona + haze * litHaze
//   rim      a soft, near-white edge hugging the limb; it bleeds a little onto
//            the Moon too
//   corona   a pale blue-white glow, dimmer than the rim, with a long, gentle
//            shoulder out to ~0.8 radii
//   haze     a faint, deeper-blue glow, the widest layer, thinning out smoothly
//            to exactly zero at the reach (~0.97) so it has no visible edge
//   The layers overlap and hand over to each other; colour (white -> blue)
//   tells them apart, not hard edges.
//   lit*     how much of the limb the layer lights. Each layer lights an arc of
//            the limb centred on the Sun's side; the arc widens as more of the
//            Moon is lit (a crescent: a short arc, a quarter: a half circle,
//            97%: nearly the whole ring, full: all of it), with a soft edge.
//   darkSide the faint glow that stays on the unlit limb (never a hole)
//   accent   a faint blue sky accent just outside the unlit limb (+ accent * tintAccent).
//            Outside the Moon only: the disc's shading is not touched.
//   stars    the glow also dims the sky behind it in proportion to its strength

const float PI = 3.14159265;

uniform vec2 uSize;        // floats 0-1:   canvas size in pixels
uniform vec3 uSun;         // floats 2-4:   Moon-to-Sun unit vector
uniform float uRadius;     // float 5:      Moon radius in pixels
uniform vec2 uRim;         // floats 6-7:   amp, scale
uniform vec4 uCorona;      // floats 8-11:  amp, edgeStart, edgeEnd, decay
uniform vec2 uHaze;        // floats 12-13: amp, scale
uniform vec3 uFade;        // floats 14-16: hazeFadeStart, reach, intensity
uniform vec4 uDark;        // floats 17-20: darkNear, darkFar, darkSpan, refIllumination
uniform vec3 uTintRim;     // floats 21-23
uniform vec3 uTintCorona;  // floats 24-26
uniform vec3 uTintHaze;    // floats 27-29
uniform vec2 uBleed;       // floats 30-31: rim bleed inwards: amp, depth
uniform vec2 uArcRim;      // floats 32-33: lit arc at the reference phase: half-angle, edge softness (radians)
uniform vec2 uArcCorona;   // floats 34-35: the same for the corona
uniform vec2 uArcHaze;     // floats 36-37: the same for the haze
uniform vec3 uPhase;       // floats 38-40: refPhase, growPow, shrinkPow
uniform float uGainEnd;    // float 41:     illuminated fraction at which the glow is at full strength
uniform float uStarDim;    // float 42:     how strongly the glare dims what is behind it (stars)
uniform vec2 uAccent;      // floats 43-44: dark-limb accent: amp, scale
uniform vec3 uTintAccent;  // floats 45-47: dark-limb accent colour

out vec4 fragColor;

// 1 on the lit arc of the limb, 0 beyond it. `delta` is the angle round the
// limb from the Sun's side, `arc` the layer's (half-angle, softness) at the
// reference phase, `k` the lit fraction of the Moon and `grow` how far past the
// reference phase it is (0..1).
float arcLit(float delta, vec2 arc, float k, float grow) {
  float alpha = (k >= uPhase.x)
      ? arc.x + (PI - arc.x) * grow
      : arc.x * pow(k / uPhase.x, uPhase.z);
  // Shift the edge outwards by its softness as the phase fills, so a full moon
  // is lit all the way round (delta never exceeds PI).
  float centre = alpha + arc.y * grow;
  return 1.0 - smoothstep(centre - arc.y, centre + arc.y, delta);
}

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

  // How lit the Moon is (0 new .. 1 full), and how far past the reference
  // phase: the lit arcs grow from here towards the whole ring.
  float k = clamp((1.0 + uSun.z) * 0.5, 0.0, 1.0);
  float grow = pow(clamp((k - uPhase.x) / (1.0 - uPhase.x), 0.0, 1.0), uPhase.y);
  float gain = smoothstep(0.0, uGainEnd, k);

  // Angle round the limb from the Sun's side. Near full and new moon the Sun
  // points at or away from the viewer and this is meaningless, but then the
  // arcs are the whole ring or `gain` is 0, so it does not matter.
  float sxy = length(uSun.xy);
  float delta = acos(clamp(dot(dir, uSun.xy) / max(sxy, 1e-4), -1.0, 1.0));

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
  float darkScale = clamp(k / uDark.w, 0.0, 1.0);
  float dark = mix(uDark.x, uDark.y, smoothstep(0.0, uDark.z, outer)) * darkScale;
  // The rim keeps a faint share on the dark limb ...
  float litRim = arcLit(delta, uArcRim, k, grow) * gain;
  float mask = mix(dark, 1.0, litRim) * uFade.z;

  // ... while the corona and haze follow the lit arc only, the corona a little
  // further over the terminator than the haze.
  float litC = arcLit(delta, uArcCorona, k, grow) * gain * uFade.z;
  float litH = arcLit(delta, uArcHaze, k, grow) * gain * uFade.z;

  // Dark-limb accent: a faint blue sky colour on the unlit arc of the limb. It
  // is only ever outside the limb (d > 0), so it never touches the Moon's own
  // shading (relief, shadows, earthshine). It takes the arc the haze does, from
  // the other side: strongest where the haze is not, so the two hand over.
  float litA = arcLit(delta, uArcHaze, k, grow) * gain;
  float accent = (d > 0.0)
      ? uAccent.x * exp(-outer / uAccent.y) *
        (1.0 - smoothstep(uFade.x, uFade.y, outer)) *
        (1.0 - litA) * darkScale * uFade.z
      : 0.0;

  vec3 layers = rim * uTintRim * mask +
                corona * uTintCorona * litC +
                haze * uTintHaze * litH +
                accent * uTintAccent;

  // Under one 8-bit step of noise stops banding in the dark, soft falloff.
  float noise = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453);
  vec3 radiance = layers * (1.0 + (noise - 0.5) / 255.0);

  // Glare washes out what is behind it: the stars next to the lit limb are
  // dimmed by the glow's own strength, and not at all where there is no glow.
  // Only outside the Moon (the disc itself is not dimmed). The colour is
  // premultiplied by this alpha (rgb <= alpha), so it still adds its light:
  // result = glow + sky * (1 - alpha).
  float glow = max(radiance.r, max(radiance.g, radiance.b));
  float dim = (d > 0.0) ? min(1.0, max(glow, glow * uStarDim)) : 0.0;
  fragColor = vec4(radiance, dim);
}
