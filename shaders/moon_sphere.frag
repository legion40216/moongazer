#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

// The Moon and its exterior radiance share one expanded drawing region.
// The sphere radius is supplied separately so expanding the rectangle never
// changes the Moon's projected size.
//
// Frames: "view" = x right, y up, z towards the viewer. "body" = the Moon's
// own frame: x east, y north, z the point under the viewer in the sky view.
// uCol0..2 are the columns of the body->view rotation.

uniform vec2 uSize;        // floats 0-1: expanded drawing area in pixels
uniform vec3 uSun;         // floats 2-4: unit vector Moon -> Sun, view frame
uniform vec3 uCol0;        // floats 5-7
uniform vec3 uCol1;        // floats 8-10
uniform vec3 uCol2;        // floats 11-13
uniform float uEarthshine; // float 14: brightness of the unlit side, ~0.04
uniform float uRelief;     // float 15: 0 = smooth ball, 1 = full crater relief
uniform float uSoftness;   // float 16: terminator softness (dot-product units)
uniform float uMoonRadius; // float 17: original sphere radius in pixels

// Independent radiance controls. Radii are fractions of the Moon radius.
uniform float uInnerIntensity; // 18
uniform float uInnerRadius;    // 19
uniform float uInnerFalloff;   // 20
uniform float uMidIntensity;   // 21
uniform float uMidRadius;      // 22
uniform float uMidFalloff;     // 23
uniform float uOuterIntensity; // 24
uniform float uOuterRadius;    // 25
uniform float uOuterFalloff;   // 26
uniform float uAmbientIntensity; // 27
uniform float uAmbientRadius;    // 28
uniform float uAmbientFalloff;   // 29
uniform float uMasterStrength;   // 30
uniform vec3 uInnerColor;        // floats 31-33
uniform vec3 uMidColor;          // floats 34-36
uniform vec3 uOuterColor;        // floats 37-39
uniform vec3 uAmbientColor;      // floats 40-42

uniform sampler2D uColor;  // sampler 0: equirectangular colour map
uniform sampler2D uNormal; // sampler 1: tangent-space normal map (x east, y north)

out vec4 fragColor;

const float PI = 3.14159265359;

float radialFalloff(float distanceFromLimb, float radius, float exponent) {
  float x = max(distanceFromLimb, 0.0) / max(radius, 0.0001);
  return exp(-pow(x, max(exponent, 0.5)));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag - 0.5 * uSize) / uMoonRadius;
  p.y = -p.y;

  float r = length(p);
  if (r >= 1.0) {
    // Exterior radiance path. It never samples or modifies the lunar surface.
    if (r > 1.30 || uMasterStrength <= 0.0) {
      fragColor = vec4(0.0);
      return;
    }

    float distanceFromLimb = r - 1.0;
    vec2 silhouettePoint = p / max(r, 0.0001);

    // At the visible silhouette the surface normal is perpendicular to the
    // camera direction. Its dot product with the real Sun vector identifies
    // the genuinely sun-facing part of the projected lunar limb.
    vec3 cameraDirection = vec3(0.0, 0.0, 1.0);
    vec3 limbNormal = normalize(vec3(silhouettePoint, 0.0));
    float cameraFacing = max(dot(limbNormal, cameraDirection), 0.0);
    float sunFacing = dot(limbNormal, uSun);

    float illumination = clamp((1.0 + uSun.z) * 0.5, 0.0, 1.0);
    float phaseVisibility = smoothstep(0.005, 0.16, illumination);
    float gibbousBlend = smoothstep(0.55, 0.98, illumination);

    // Crescents retain a concentrated sun-facing limb. As the visible disc
    // approaches Full Moon, directional contrast softens toward symmetry.
    float directional = smoothstep(-0.18, 0.24, sunFacing);
    directional = mix(directional, 0.78, gibbousBlend);
    directional = mix(0.06, directional, phaseVisibility);
    directional *= 1.0 - 0.12 * cameraFacing;

    float radiusScale = mix(0.78, 1.12, smoothstep(0.08, 0.90, illumination));
    float phaseStrength = mix(0.55, 1.0, smoothstep(0.04, 0.82, illumination));

    float inner = radialFalloff(distanceFromLimb,
        uInnerRadius * radiusScale, uInnerFalloff)
        * uInnerIntensity * phaseVisibility * directional;

    float mid = radialFalloff(distanceFromLimb,
        uMidRadius * radiusScale, uMidFalloff)
        * uMidIntensity * phaseVisibility * directional * phaseStrength;

    float outer = radialFalloff(distanceFromLimb,
        uOuterRadius * radiusScale, uOuterFalloff)
        * uOuterIntensity * phaseVisibility * directional * phaseStrength;

    // Ambient bloom is deliberately independent of the limb direction.
    // It grows with illuminated fraction and becomes most visible near Full.
    float ambient = radialFalloff(distanceFromLimb,
        uAmbientRadius, uAmbientFalloff)
        * uAmbientIntensity * smoothstep(0.02, 0.88, illumination);

    vec3 radiance =
        uInnerColor * inner +
        uMidColor * mid +
        uOuterColor * outer +
        uAmbientColor * ambient;
    radiance *= uMasterStrength;

    // Keep the exterior contribution faint and premultiplied so stars remain
    // visible through the glow instead of being covered by an opaque disc.
    float alpha = clamp(max(max(radiance.r, radiance.g), radiance.b), 0.0, 0.55);
    radiance = min(radiance, vec3(alpha));
    fragColor = vec4(radiance, alpha);
    return;
  }

  // Existing lunar surface path: intentionally unchanged.
  float cover = clamp((1.0 - r) * uMoonRadius, 0.0, 1.0);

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
  vec3 nb = normalize(east * (t.x * uRelief) + north * (t.y * uRelief) + b * t.z);
  vec3 nview = uCol0 * nb.x + uCol1 * nb.y + uCol2 * nb.z;

  float d = dot(nview, uSun);
  float lit = smoothstep(0.0, uSoftness, d);
  float shade = 0.7 + 0.3 * clamp(d, 0.0, 1.0);

  vec3 day = albedo * shade * lit;
  vec3 night = albedo * uEarthshine * vec3(0.6, 0.75, 1.0) * (1.0 - lit);
  vec3 col = day + night;

  // Premultiplied alpha.
  fragColor = vec4(col * cover, cover);
}
