#!/usr/bin/env python3
"""Build the moon normal map (and an 8-bit height map) from NASA's CGI Moon Kit.

Input : ldem_4.tiff  - LOLA displacement map, 4 px/deg, float km relative to
        a 1737.4 km radius, centred on 0 deg longitude.
        https://svs.gsfc.nasa.gov/4720
Output: moon_normal.png (RGB, OpenGL-style, +Y = north) and moon_height.png
        (8-bit grey), both resized to 2048x1024 to match moon_color.jpg.

Usage : python tool/make_moon_normal.py path/to/ldem_4.tiff [--out assets/moon] [--strength 12]
Needs : numpy, pillow
"""
import argparse
import os

import numpy as np
from PIL import Image

R_KM = 1737.4


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ldem", help="path to ldem_4.tiff")
    ap.add_argument("--out", default="assets/moon", help="output folder")
    ap.add_argument("--strength", type=float, default=12.0,
                    help="visual exaggeration of relief (real slopes are very gentle)")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    h = np.array(Image.open(args.ldem), dtype=np.float32)  # km
    H, W = h.shape
    print("height km: min %.3f max %.3f mean %.3f" % (h.min(), h.max(), h.mean()))

    # km per pixel on the sphere; east-west spacing shrinks with latitude
    lat = np.deg2rad(90 - (np.arange(H) + 0.5) * 180.0 / H)
    dy_km = np.pi * R_KM / H
    dx_km = (2 * np.pi * R_KM / W) * np.maximum(np.cos(lat), 0.05)[:, None]

    # central differences; wrap horizontally at the 0/360 seam, clamp at the poles
    dhdx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) / (2 * dx_km)
    hp = np.pad(h, ((1, 1), (0, 0)), mode="edge")
    dhdy = (hp[:-2] - hp[2:]) / (2 * dy_km)  # row 0 is north, so "up" = north

    nx, ny, nz = -dhdx * args.strength, -dhdy * args.strength, np.ones_like(h)
    n = np.sqrt(nx**2 + ny**2 + nz**2)
    rgb = np.stack([nx / n, ny / n, nz / n], axis=-1)
    img = Image.fromarray(((rgb * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB")
    img = img.resize((2048, 1024), Image.BICUBIC)
    img.save(os.path.join(args.out, "moon_normal.png"), optimize=True)

    g = (h - h.min()) / (h.max() - h.min())
    Image.fromarray((g * 255 + 0.5).astype(np.uint8), "L").resize(
        (2048, 1024), Image.BICUBIC
    ).save(os.path.join(args.out, "moon_height.png"), optimize=True)
    print("ok", img.size)


if __name__ == "__main__":
    main()
