"""Rebuild the TeamSpark PNG brand assets from the source artwork.

The current mark is a raster render (gallery-assets/teamspark-source.jpg), so the
pipeline is: background removal for the emblem, luminance-based alpha for the
3D wordmark, then a dark-ink recolour for the light-background variant.

Run from the repo root:  python tools/make_teamspark_logo.py
Requires: pillow, numpy, opencv-python, rembg.
"""
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "gallery-assets"
SOURCE = ASSETS / "teamspark-source.jpg"

CIRCLE = (979, 570, 392)                 # emblem centre x, centre y, radius (source pixels)
WORDMARK_T0, WORDMARK_T1 = 95.0, 165.0   # luminance ramp for the silver wordmark
INK = (18, 44, 46)                       # light-background wordmark colour
LOCKUP_HEIGHT = 1000                     # exported lockup height in pixels
MARK_SIZE = 512


def _alpha(rgb, height, width):
    """Emblem alpha from rembg, wordmark alpha from luminance."""
    from rembg import remove

    removed = np.array(remove(Image.open(SOURCE).convert("RGB")).split()[-1]).astype(np.float32)

    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    cx, cy, radius = CIRCLE
    yy, xx = np.mgrid[0:height, 0:width]
    disc = ((xx - cx) ** 2 + (yy - cy) ** 2) <= (radius * 1.02) ** 2

    alpha = np.zeros((height, width), np.float32)
    alpha[disc] = removed[disc]

    letters = np.clip((lum - WORDMARK_T0) / (WORDMARK_T1 - WORDMARK_T0), 0, 1) * 255.0
    letters[disc] = 0
    keep = np.zeros_like(letters)
    count, labels, stats, _ = cv2.connectedComponentsWithStats((letters > 60).astype(np.uint8), 8)
    for index in range(1, count):
        if stats[index, cv2.CC_STAT_AREA] >= 200:
            keep[labels == index] = 1
    letters *= keep
    return np.maximum(alpha, letters), lum


def _export(rgb, alpha, path, height=LOCKUP_HEIGHT):
    image = Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA")
    rows, cols = np.where(alpha > 8)
    image = image.crop((cols.min(), rows.min(), cols.max() + 1, rows.max() + 1))
    width, height_px = image.size
    image = image.resize((int(width * height / height_px), height), Image.LANCZOS)
    image.save(path)
    return image.size


def _mark(rgb, alpha, height, width):
    cx, cy, radius = CIRCLE
    yy, xx = np.mgrid[0:height, 0:width]
    disc = ((xx - cx) ** 2 + (yy - cy) ** 2) <= (radius * 1.02) ** 2
    emblem = alpha * disc
    rows, cols = np.where(emblem > 8)
    crop = (slice(rows.min(), rows.max() + 1), slice(cols.min(), cols.max() + 1))
    return rgb[crop], emblem[crop]


def main():
    rgb = np.array(Image.open(SOURCE).convert("RGB")).astype(np.float32)
    height, width = rgb.shape[:2]
    alpha, lum = _alpha(rgb, height, width)

    _export(rgb.astype(np.uint8), alpha, ASSETS / "teamspark-logo.png")

    ink = np.array(INK, np.float32)
    shade = np.clip((lum - 150.0) / 100.0, 0, 1) * 0.20
    recoloured = rgb.copy()
    cx, cy, radius = CIRCLE
    yy, xx = np.mgrid[0:height, 0:width]
    disc = ((xx - cx) ** 2 + (yy - cy) ** 2) <= (radius * 1.02) ** 2
    wordmark = (alpha > 0) & ~disc
    painted = ink[None, None, :] * (1 - shade[..., None]) + 200.0 * shade[..., None]
    recoloured[wordmark] = painted[wordmark].astype(rgb.dtype)
    _export(recoloured.astype(np.uint8), alpha, ASSETS / "teamspark-logo-light-bg.png")

    emblem_rgb, emblem_alpha = _mark(rgb, alpha, height, width)
    mark = Image.fromarray(np.dstack([emblem_rgb, emblem_alpha]).astype(np.uint8), "RGBA")
    mark = mark.resize((MARK_SIZE, MARK_SIZE), Image.LANCZOS)
    mark.save(ASSETS / "teamspark-mark.png")
    print("assets written")


if __name__ == "__main__":
    main()
