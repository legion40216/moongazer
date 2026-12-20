#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// MoonGazer Lunar Glow v1.0.
// Rendered in a screen-space quad behind the opaque Moon disc.
// View frame: x right, y up, z towards the viewer.

uniform vec2 uSize;             // floats 0-1: glow canvas size in pixels
uniform vec3 uSun;              // floats 2-4: Moon-to-Sun unit vector
uniform vec3 uColorSunlit;      // floats 5-7: #DCE8FF
uniform vec3 uColorDark;        // floats 8-10: #6E8EC4
uniform float uGlowIntensity;   // float 11: 2.4
uniform float uDarkIntensity;   // float 12: 0.45
uniform float uAtmosphereScale; // float 13: 1.24, outer radius / Moon radius
uniform float uHazeFalloffLit;  // float 14: 2.2
uniform float uRadius;          // float 15: Moon radius in pixels

out vec4 fragColor;

const float CORE_FALLOFF = 5.5;
const float HAZE_FALLOFF_DARK = 4.2;
const float CORE_MIX = 0.6;
const float PHASE_BIAS = 0.075;
const float PHASE_WRAP = 0.425;

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uRadius;
  p.y = -p.y;

  float r = length(p);

  // Normalized distance through the annulus [Moon limb, outer glow radius].
  // edgeProximity is 1 at the lunar limb and 0 at the outer boundary.
  float shellThickness = max(uAtmosphereScale - 1.0, 1e-4);
  float h = (r - 1.0) / shellThickness;
  float edgeProximity = clamp(1.0 - h, 0.0, 1.0);
  if (r < 1.0 || edgeProximity <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }

  // Projected limb direction. Only the Sun component in the image plane
  // belongs in the local silhouette alignment; adding uSun.z at full strength
  // biases every point on the limb and makes the dark side glow too brightly.
  vec2 rimDirection = p / max(r, 1e-6);
  float sunAlignment = dot(rimDirection, uSun.xy);
  float phaseFactor = smoothstep(
    PHASE_BIAS - PHASE_WRAP,
    PHASE_BIAS + PHASE_WRAP,
    sunAlignment
  );

  // A concentrated core plus a broad, phase-responsive haze.
  float hazeExponent = mix(HAZE_FALLOFF_DARK, uHazeFalloffLit, phaseFactor);
  float coreGlow = pow(edgeProximity, CORE_FALLOFF);
  float hazeGlow = pow(edgeProximity, hazeExponent);
  float limbGlow = CORE_MIX * coreGlow + (1.0 - CORE_MIX) * hazeGlow;

  // Separate tint and intensity for the illuminated and shadowed limb.
  float intensity = mix(uDarkIntensity, uGlowIntensity, phaseFactor);
  vec3 color = mix(uColorDark, uColorSunlit, phaseFactor);
  vec3 emittedRadiance = color * limbGlow * intensity;

  // Tiny deterministic dither helps avoid visible banding on dark displays.
  float noise = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453);
  emittedRadiance *= 1.0 + (noise - 0.5) / 255.0;

  // BlendMode.plus adds RGB radiance directly. Alpha is zero so the glow does
  // not alter destination alpha or multiply the emitted RGB a second time.
  fragColor = vec4(emittedRadiance, 0.0);
}
