#!/usr/bin/env python3
"""Reference render of the Lunar Radiance (the light around the Moon, in three layers).

Same maths as shaders/lunar_radiance.frag and lib/ui/widgets/lunar_radiance.dart,
in numpy, so the look can be tuned and checked on any phase without a phone.

Usage : python tool/lunar_radiance_reference.py [--out phases.png]
Output: one row of six moons (8% / 25% crescent, quarter, 71% and 89% gibbous, full)
        with the radiance drawn over a plain lit disc.
Needs : numpy, pillow
"""
import argparse
import math

import numpy as np
from PIL import Image

P = dict(rimAmp=.55, rimScale=.020,
         rimBleedAmp=.60, rimBleedDepth=.060,
         coronaAmp=.38, coronaEdgeStart=.0, coronaEdgeEnd=.30, coronaDecay=.08,
         hazeAmp=.24, hazeScale=.24, hazeFadeStart=.28, reach=.50,
         coronaLimbLo=-.60, coronaLimbHi=.25, hazeLimbLo=-.30, hazeLimbHi=.30, intensity=1.0,
         darkNear=.30, darkFar=.19, darkSpan=.35, darkRefIllum=.71,
         windowLo=-.33, windowHi=.90, cosPhi=.40,
         tintRim=(1.0, 1.0, 1.0), tintCorona=(.90, .95, 1.0), tintHaze=(.50, .70, 1.0))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def radiance(p, sun, q=P):
    """p: (..., 2) in Moon radii (y up). sun: unit (x, y, z). Returns RGB 0..1."""
    r = np.hypot(p[..., 0], p[..., 1])
    d = r - 1.0
    dirv = p / np.maximum(r, 1e-6)[..., None]
    sin_phi = math.sqrt(1 - q["cosPhi"] ** 2)
    s = sin_phi * (dirv[..., 0] * sun[0] + dirv[..., 1] * sun[1]) + q["cosPhi"] * sun[2]
    s_max = sin_phi * math.hypot(sun[0], sun[1]) + q["cosPhi"] * sun[2]
    win_max = float(smoothstep(q["windowLo"], q["windowHi"], s_max))
    gain = float(smoothstep(q["windowLo"], q["cosPhi"], s_max))
    lit = np.clip(smoothstep(q["windowLo"], q["windowHi"], s) / max(win_max, 1e-4), 0, 1) * gain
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
    dark = dark * min(max(((1 + sun[2]) / 2) / q["darkRefIllum"], 0), 1)
    mask = (dark + (1 - dark) * lit)[..., None] * q["intensity"]          # rim: keeps a dark share
    # Corona and haze follow the sunlit limb and trail off over the terminator,
    # the corona further than the haze; the rim keeps its own dark share above.
    sxy = math.hypot(sun[0], sun[1])
    cos_d = (dirv[..., 0] * sun[0] + dirv[..., 1] * sun[1]) / max(sxy, 1e-6)
    spread = float(smoothstep(0.0, 0.5, sxy))
    lit_c = ((1 - spread) + spread * smoothstep(q["coronaLimbLo"], q["coronaLimbHi"], cos_d)) * gain * q["intensity"]
    lit_h = ((1 - spread) + spread * smoothstep(q["hazeLimbLo"], q["hazeLimbHi"], cos_d)) * gain * q["intensity"]
    layers = (rim[..., None] * np.array(q["tintRim"]) * mask
              + corona[..., None] * np.array(q["tintCorona"]) * lit_c[..., None]
              + haze[..., None] * np.array(q["tintHaze"]) * lit_h[..., None])
    out = layers
    out[(d >= q["reach"]) | (d <= -6.0 * q["rimBleedDepth"])] = 0
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="phases.png")
    args = ap.parse_args()
    size, rad = 300, 95
    tiles = []
    for illum in (.08, .25, .5, .709, .89, 1.0):
        c = 2 * illum - 1
        sun = (math.sqrt(max(0.0, 1 - c * c)), 0.0, c)
        yy, xx = np.mgrid[0:size, 0:size]
        p = np.stack([(xx - size / 2) / rad, -(yy - size / 2) / rad], -1)
        glow = radiance(p, sun) * 255
        img = glow.copy()
        r = np.hypot(p[..., 0], p[..., 1])
        nz = np.sqrt(np.clip(1 - r ** 2, 0, 1))
        lam = np.clip(p[..., 0] * sun[0] + p[..., 1] * sun[1] + nz * sun[2], 0, 1)
        disc = r <= 1
        img[disc] = lam[disc, None] * 170 + 4 + glow[disc]   # glow is drawn over the disc
        tiles.append(np.clip(img, 0, 255).astype(np.uint8))
    Image.fromarray(np.concatenate(tiles, 1)).save(args.out)
    print("wrote", args.out)


if __name__ == "__main__":
    main()
