#!/usr/bin/env python3
"""Reference render of the Lunar Radiance (the light around the Moon, in three layers).

Same maths as shaders/lunar_radiance.frag and lib/ui/widgets/lunar_radiance.dart,
in numpy, so the look can be tuned and checked on any phase without a phone.

Usage : python tool/lunar_radiance_reference.py [--out phases.png]
Output: one row of six moons (new, 8% / 25% crescent, quarter, gibbous, full)
        with the radiance drawn around a plain lit disc.
Needs : numpy, pillow
"""
import argparse
import math

import numpy as np
from PIL import Image

P = dict(rimAmp=.60, rimScale=.008,
         coronaAmp=.40, coronaEdgeStart=.04, coronaEdgeEnd=.15, coronaDecay=1.0,
         hazeAmp=.20, hazeScale=.18, hazeFadeStart=.30, reach=.55, intensity=1.0,
         darkNear=.30, darkFar=.19, darkSpan=.35, darkRefIllum=.71,
         windowLo=-.33, windowHi=.90, cosPhi=.40,
         tintRim=(1.0, 1.0, 1.0), tintCorona=(.62, .80, 1.0), tintHaze=(.35, .52, 1.0))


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
    rim = q["rimAmp"] * np.exp(-d / q["rimScale"])
    corona = (q["coronaAmp"] * (1 - smoothstep(q["coronaEdgeStart"], q["coronaEdgeEnd"], d))
              * np.exp(-d / q["coronaDecay"]))
    haze = (q["hazeAmp"] * np.exp(-d / q["hazeScale"])
            * (1 - smoothstep(q["hazeFadeStart"], q["reach"], d)))
    dark = q["darkNear"] + (q["darkFar"] - q["darkNear"]) * smoothstep(0, q["darkSpan"], d)
    dark = dark * min(max(((1 + sun[2]) / 2) / q["darkRefIllum"], 0), 1)
    mask = (dark + (1 - dark) * lit)[..., None] * q["intensity"]
    layers = (rim[..., None] * np.array(q["tintRim"]) + corona[..., None] * np.array(q["tintCorona"])
              + haze[..., None] * np.array(q["tintHaze"]))
    out = layers * mask
    out[(d <= 0) | (d >= q["reach"])] = 0
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="phases.png")
    args = ap.parse_args()
    size, rad = 300, 95
    tiles = []
    for illum in (0.0, .08, .25, .5, .709, 1.0):
        c = 2 * illum - 1
        sun = (math.sqrt(max(0.0, 1 - c * c)), 0.0, c)
        yy, xx = np.mgrid[0:size, 0:size]
        p = np.stack([(xx - size / 2) / rad, -(yy - size / 2) / rad], -1)
        img = radiance(p, sun) * 255
        r = np.hypot(p[..., 0], p[..., 1])
        nz = np.sqrt(np.clip(1 - r ** 2, 0, 1))
        lam = np.clip(p[..., 0] * sun[0] + p[..., 1] * sun[1] + nz * sun[2], 0, 1)
        disc = r <= 1
        img[disc] = lam[disc, None] * 170 + 4
        tiles.append(np.clip(img, 0, 255).astype(np.uint8))
    Image.fromarray(np.concatenate(tiles, 1)).save(args.out)
    print("wrote", args.out)


if __name__ == "__main__":
    main()
