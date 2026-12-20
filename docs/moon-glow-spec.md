# MoonGazer Lunar Glow Specification

**Scope:** outer lunar glow only. The existing Moon surface renderer, textures, crater detail, terminator shading, and surface lighting are out of scope and must remain unchanged.

**Reference:** the supplied waxing-gibbous Moon image (approximately 70.9% illuminated). The target is a broad silver-blue corona on the sunlit limb, a narrower cool-blue rim on the dark limb, and no glow painted over the Moon's visible surface.

## Rendering architecture

Use the existing Flutter fragment-shader pipeline. Render the glow behind the opaque Moon disc. Do not replace or modify `moon_sphere.frag`.

The glow is a single fragment shader with a mathematical dual-layer profile (tight core + soft haze). This is the agreed architecture; it does not require a second independently rendered mesh.

## Shared tunable parameters

| Name | Default | Units / meaning |
|---|---:|---|
| `sunDirection` | Actual Moon-to-Sun direction in the shader's view frame | Normalized 3D vector; drives which limb is sunlit |
| `glowColorSunlit` | `#DCE8FF` | Linearized/renderer-consistent colour for the bright limb |
| `glowColorDark` | `#6E8EC4` | Colour for the faint dark-side rim |
| `glowIntensity` | `2.4` | Relative sunlit glow strength; final output must be clamped/tone-mapped consistently |
| `darkSideIntensity` | `0.45` | Relative dark-side rim strength |
| `atmosphereWidth` | `1.24` | Outer shell radius as a multiple of Moon radius |
| `phaseWrapStart` | `-0.35` | Lower edge of the sun-alignment transition |
| `phaseWrapEnd` | `0.50` | Upper edge of the sun-alignment transition |

The phase transition is computed as:

```glsl
float sunAlignment = dot(normalize(surfaceNormal), normalize(uSunDirection));
float phaseFactor = smoothstep(phaseWrapStart, phaseWrapEnd, sunAlignment);
```

## Fixed shader profile constants

These are implementation constants, not user-facing controls. Both implementations must use the same values.

| Name | Default | Meaning |
|---|---:|---|
| `coreFalloff` | `5.5` | Concentrated inner rim |
| `hazeFalloffSunlit` | `2.2` | Broad sunlit haze |
| `hazeFalloffDark` | `4.2` | Narrower dark-side rim |
| `coreWeight` | `0.60` | Core contribution |
| `hazeWeight` | `0.40` | Haze contribution |

The dual-layer profile is:

```glsl
float coreGlow = pow(fresnel, coreFalloff) * coreWeight;
float hazeExponent = mix(hazeFalloffDark, hazeFalloffSunlit, phaseFactor);
float hazeGlow = pow(fresnel, hazeExponent) * hazeWeight;
float limbGlow = coreGlow + hazeGlow;
```

Blend the two sides:

```glsl
float intensity = mix(darkSideIntensity, glowIntensity, phaseFactor);
vec3 glowColor = mix(glowColorDark, glowColorSunlit, phaseFactor);
vec3 glow = glowColor * limbGlow * intensity;
```

The implementation must define the Fresnel convention from the actual glow-shell normal and view direction, and document it. Do not silently change the normal orientation or sign convention between implementations.

## Rendering requirements

- Draw behind the opaque Moon; preserve the existing Moon surface shader unchanged.
- Glow must not brighten or wash over the visible front surface.
- Use a transparent glow pass with depth testing enabled and depth writes disabled where supported by the renderer.
- Use additive blending only with a documented colour-space / tone-mapping setup. If the Flutter renderer does not expose equivalent blend controls, use a premultiplied-alpha compositing approach and document the difference.
- Fade the glow to zero at the defined outer boundary; avoid hard clipping.
- Keep the same viewport, Moon size, phase, Sun direction, colour space, and exposure for visual comparisons.

## Acceptance checks

1. At the reference waxing-gibbous phase, the sunlit right limb has a broad silver-blue corona and the dark left limb has a narrower, dimmer blue rim.
2. Crescent: broad glow follows only the illuminated arc; dark-side rim remains narrow and faint.
3. Full: glow is continuous around the limb, without an abrupt seam.
4. New: sunlit contribution approaches zero; any remaining dark rim follows the agreed dark-side intensity policy.
5. The visible Moon surface is not altered by this glow shader.
6. Both independent implementations use the exact defaults, equations, and rendering conditions in this document.

## Important note

This document standardizes a visual shader effect, not a physically accurate lunar atmosphere. The Moon has no substantial atmosphere; the corona/rim is an artistic rendering treatment. The numeric values are starting values for matching the supplied reference and must be validated by rendering comparisons on the same display and pipeline.
