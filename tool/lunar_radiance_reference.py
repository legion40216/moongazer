#!/usr/bin/env python3
"""Reference render of the Lunar Radiance (the light around the Moon, in three layers).

Same maths as shaders/lunar_radiance.frag and lib/ui/widgets/lunar_radiance.dart,
in numpy, so the look can be tuned and checked on any phase without a phone.

Usage : python tool/lunar_radiance_reference.py [--out phases.png]
Output: one row of seven moons (8% / 25% crescent, quarter, 71% / 90% / 97.6% gibbous,
        full) with the radiance drawn over a plain lit disc, and a sprinkle of stars
        that the glow dims.
Needs : numpy, pillow
"""
import argparse
import math

import numpy as np
from PIL import Image

DEG = math.pi / 180.0
P = dict(rimAmp=.381, rimScale=.065,
         rimBleedAmp=.42, rimBleedDepth=.10,
         coronaAmp=.167, coronaEdgeStart=.244, coronaEdgeEnd=.515, coronaDecay=.352,
         hazeAmp=.271, hazeScale=.859, hazeFadeStart=.472, reach=1.044, intensity=1.157, starDim=1.1,
         darkNear=.13, darkFar=.0, darkSpan=.15, darkRefIllum=.71,
         # Lit arc of each layer at the reference phase (half-angle round the limb
         # from the Sun, and how soft its edge is), and how it grows with the phase.
         rimArc=(92 * DEG, 28 * DEG), coronaArc=(101 * DEG, 26 * DEG), hazeArc=(90 * DEG, 17 * DEG),
         refPhase=.709, growPow=1.5, shrinkPow=.8, gainEnd=.12,
         tintRim=(1.0, 1.0, 1.0), tintCorona=(1.0, 1.0, .984), tintHaze=(.62, .76, 1.0),
         # Dark-limb accent: faint blue sky colour outside the unlit limb (never on the disc).
         darkAccentAmp=.28, darkAccentScale=.24, tintDarkAccent=(.30, .45, .85))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def arc_lit(delta, arc, k, q):
    """1 on the lit arc of the limb, 0 beyond it. delta: angle from the Sun (radians).
    The arc widens as more of the Moon is lit (k, 0..1) and is the whole limb at full."""
    alpha_ref, soft = arc
    k = min(max(k, 0.0), 1.0)
    grow = min(max((k - q["refPhase"]) / (1 - q["refPhase"]), 0.0), 1.0) ** q["growPow"]
    if k >= q["refPhase"]:
        alpha = alpha_ref + (math.pi - alpha_ref) * grow
    else:
        alpha = alpha_ref * (k / q["refPhase"]) ** q["shrinkPow"]
    centre = alpha + soft * grow
    return 1.0 - smoothstep(centre - soft, centre + soft, delta)


def radiance(p, sun, q=P):
    """p: (..., 2) in Moon radii (y up). sun: unit (x, y, z). Returns RGB 0..1."""
    r = np.hypot(p[..., 0], p[..., 1])
    d = r - 1.0
    dirv = p / np.maximum(r, 1e-6)[..., None]
    k = (1 + sun[2]) / 2
    gain = float(smoothstep(0.0, q["gainEnd"], k))
    sxy = math.hypot(sun[0], sun[1])
    cos_d = np.clip((dirv[..., 0] * sun[0] + dirv[..., 1] * sun[1]) / max(sxy, 1e-4), -1, 1)
    delta = np.arccos(cos_d)
    lit_rim = arc_lit(delta, q["rimArc"], k, q) * gain
    lit_c = arc_lit(delta, q["coronaArc"], k, q) * gain * q["intensity"]
    lit_h = arc_lit(delta, q["hazeArc"], k, q) * gain * q["intensity"]
    outer = np.maximum(d, 0.0)
    rim = np.where(d > 0, q["rimAmp"] * np.exp(-outer / q["rimScale"]),
                   q["rimBleedAmp"] * np.exp(np.minimum(d, 0.0) / q["rimBleedDepth"]))
    corona = (q["coronaAmp"] * (1 - smoothstep(q["coronaEdgeStart"], q["coronaEdgeEnd"], outer))
              * np.exp(-outer / q["coronaDecay"]))
    haze = (q["hazeAmp"] * np.exp(-outer / q["hazeScale"])
            * (1 - smoothstep(q["hazeFadeStart"], q["reach"], outer)))
    corona = np.where(d > 0, corona, 0.0)
    haze = np.where(d > 0, haze, 0.0)
    dark = q["darkNear"] + (q["darkFar"] - q["darkNear"]) * smoothstep(0, q["darkSpan"], outer)
    dark = dark * min(max(k / q["darkRefIllum"], 0), 1)
    mask = (dark + (1 - dark) * lit_rim)[..., None] * q["intensity"]     # the rim keeps a dark-limb share
    # Dark-limb accent: outside the limb only, on the arc the haze does not light.
    lit_a = arc_lit(delta, q["hazeArc"], k, q) * gain
    dark_scale = min(max(k / q["darkRefIllum"], 0), 1)
    accent = np.where(d > 0, q["darkAccentAmp"] * np.exp(-outer / q["darkAccentScale"])
                      * (1 - smoothstep(q["hazeFadeStart"], q["reach"], outer))
                      * (1 - lit_a) * dark_scale * q["intensity"], 0.0)
    layers = (rim[..., None] * np.array(q["tintRim"]) * mask
              + corona[..., None] * np.array(q["tintCorona"]) * lit_c[..., None]
              + haze[..., None] * np.array(q["tintHaze"]) * lit_h[..., None]
              + accent[..., None] * np.array(q["tintDarkAccent"]))
    out = layers
    out[(d >= q["reach"]) | (d <= -6.0 * q["rimBleedDepth"])] = 0
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="phases.png")
    args = ap.parse_args()
    size, rad = 300, 95
    tiles = []
    for illum in (.08, .25, .5, .709, .90, .976, 1.0):
        c = 2 * illum - 1
        sun = (math.sqrt(max(0.0, 1 - c * c)), 0.0, c)
        yy, xx = np.mgrid[0:size, 0:size]
        p = np.stack([(xx - size / 2) / rad, -(yy - size / 2) / rad], -1)
        glow = radiance(p, sun) * 255
        r = np.hypot(p[..., 0], p[..., 1])
        # Synthetic stars (same in every tile), dimmed by the glow in front of them.
        sky = np.zeros((size, size, 3))
        rs = np.random.default_rng(4)
        for sx, sy in rs.integers(2, size - 2, size=(140, 2)):
            sky[sy:sy + 2, sx:sx + 2] = 235.0
        peak = glow.max(axis=-1) / 255.0
        alpha = np.minimum(1.0, np.maximum(peak, peak * P["starDim"]))
        alpha[r <= 1] = 0.0                      # the Moon itself is not dimmed
        img = sky * (1 - alpha)[..., None] + glow
        nz = np.sqrt(np.clip(1 - r ** 2, 0, 1))
        lam = np.clip(p[..., 0] * sun[0] + p[..., 1] * sun[1] + nz * sun[2], 0, 1)
        disc = r <= 1
        img[disc] = lam[disc, None] * 170 + 4 + glow[disc]   # glow is drawn over the disc
        tiles.append(np.clip(img, 0, 255).astype(np.uint8))
    Image.fromarray(np.concatenate(tiles, 1)).save(args.out)
    print("wrote", args.out)


if __name__ == "__main__":
    main()
