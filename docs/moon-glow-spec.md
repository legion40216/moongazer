# MoonGazer Lunar Glow v1.0

**Scope:** the outer lunar glow only. The Moon surface shader, colour texture, normal map, crater relief, terminator shading, and surface lighting remain unchanged.

**Reference target:** approximately 70.9% illuminated waxing gibbous, with a broad silver-white/blue corona on the sunlit limb and a narrower, dimmer blue-grey rim on the dark limb.

## Adjustable controls

| Parameter | Default | Range | Meaning |
|---|---:|---:|---|
| `glowIntensity` | 2.4 | 0–5 | Peak radiance on the sunlit limb |
| `atmosphereScale` | 1.24× | 1.05–1.50× | Outer glow radius relative to Moon radius |
| `darkSideIntensity` | 0.45 | 0–1.5 | Residual radiance on the unilluminated limb |
| `hazeFalloffLit` | 2.2 | 1–6 | Exponent of the broad sunlit haze; lower is wider |

## Fixed shader constants

| Constant | Value |
|---|---:|
| Sunlit colour | `#DCE8FF` |
| Dark-side colour | `#6E8EC4` |
| `CORE_FALLOFF` | 5.5 |
| `HAZE_FALLOFF_DARK` | 4.2 |
| `CORE_MIX` | 0.60 |
| `PHASE_BIAS` | 0.075 |
| `PHASE_WRAP` | 0.425 |

The haze contribution is `1 - CORE_MIX` (0.40), so the two layer weights always sum to one.

## Screen-space shader equations

Let `r` be the fragment's distance from the Moon centre in Moon radii, and `S = atmosphereScale`.

Normalize the radial distance across the glow annulus:

```glsl
float h = (r - 1.0) / (S - 1.0);
float edgeProximity = clamp(1.0 - h, 0.0, 1.0);
```

Thus edgeProximity is 1 at the lunar limb and 0 at the outer glow boundary. Fragments inside the opaque disc are zeroed; the Moon is painted over the glow.

For phase response, let `rimDirection` be the normalized 2D direction from the Moon centre to the fragment and `uSun` the Moon-to-Sun unit vector in the app's existing view frame:

```glsl
float sunAlignment = dot(rimDirection, uSun.xy) + uSun.z;
float phaseFactor = smoothstep(-0.35, 0.50, sunAlignment);
```

This is an artistic screen-space mapping for the existing view-frame convention. It produces a continuous bright-side response at full Moon, a narrow bright arc at crescent, and a dark response at new Moon.

The two radial layers are:

```glsl
float hazeExponent = mix(4.2, hazeFalloffLit, phaseFactor);
float coreGlow = pow(edgeProximity, 5.5);
float hazeGlow = pow(edgeProximity, hazeExponent);
float limbGlow = 0.60 * coreGlow + 0.40 * hazeGlow;
```

Blend tint and radiance between the dark and sunlit limb. The Dart painter supplies the two hex colours as normalized RGB values:

```glsl
float intensity = mix(darkSideIntensity, glowIntensity, phaseFactor);
vec3 color = mix(colorDark, colorSunlit, phaseFactor);
vec3 emittedRadiance = color * limbGlow * intensity;
```

Flutter uses `BlendMode.plus`. The shader emits additive RGB radiance with zero alpha, avoiding a second alpha multiplication.

## Rendering

- Use the existing Flutter fragment shader and screen-space glow quad.
- Draw the glow behind the opaque Moon.
- Keep `shaders/moon_sphere.frag` unchanged.
- The glow canvas diameter is `Moon diameter × atmosphereScale`.
- Use `BlendMode.plus` with emitted RGB radiance and zero output alpha.
- The glow follows the actual Sun direction already used by the Moon shader.

## Acceptance checks

1. At the reference gibbous phase, the sunlit limb has a wider and brighter haze than the dark limb.
2. The dark side uses the cool blue-grey tint and remains visibly dimmer.
3. Full Moon produces a continuous corona; crescent glow follows the illuminated arc; new Moon has only the configured residual dark rim.
4. The glow fades to zero at the atmosphere boundary.
5. The visible lunar surface and crater contrast are unchanged.
6. The four controls above are the only adjustable parameters.

This is a stylized optical glow, not a physically accurate lunar atmosphere. The Moon has no substantial atmosphere; the halo is an artistic rendering treatment.
