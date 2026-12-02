#!/usr/bin/env python3
"""Derive the iOS 18+ dark and tinted app icon variants from the light icon.

The artwork (heart and arrows) is white over a pink-to-violet gradient; the
ECG line inside the heart is pink. Whiteness (the smallest RGB channel)
separates the artwork from everything else, anti-aliased edges included.

- dark: the artwork filled with a pink-to-violet gradient close to the
  icon's own, over transparency (iOS composes it on its dark background);
- tinted: the artwork in white (grayscale) over transparency (iOS applies
  the tint).

The ECG line stays a cut-out in both.

Usage: python3 make-icon-variants.py <icon_1024.png> <output directory>
Requires Pillow only.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops

# Smallest channel: ~150 on the lightest background pixel, ~245 on the artwork.
LOW, HIGH = 175, 240
STOPS = [(0.0, (0xF7, 0x8F, 0x9A)), (0.5, (0xF6, 0x5A, 0x8E)), (1.0, (0xB2, 0x78, 0xE6))]


def gradient_colour(t: float) -> tuple:
    for (t0, c0), (t1, c1) in zip(STOPS, STOPS[1:]):
        if t <= t1:
            f = (t - t0) / (t1 - t0)
            return tuple(round(a + (b - a) * f) for a, b in zip(c0, c1))
    return STOPS[-1][1]


def main(source: str, out_dir: str) -> None:
    image = Image.open(source).convert("RGB")
    r, g, b = image.split()
    whiteness = ImageChops.darker(ImageChops.darker(r, g), b)
    alpha = whiteness.point(lambda v: max(0, min(255, round((v - LOW) * 255 / (HIGH - LOW)))))

    size = image.size[0]
    # Diagonal gradient, top-left to bottom-right, built from a 1-D ramp.
    ramp = Image.new("RGB", (2 * size, 1))
    ramp.putdata([gradient_colour(x / (2 * size - 1)) for x in range(2 * size)])
    gradient = Image.new("RGB", (size, size))
    for y in range(size):
        gradient.paste(ramp.crop((y, 0, y + size, 1)), (0, y))

    out = Path(out_dir)
    dark = gradient.copy()
    dark.putalpha(alpha)
    dark.save(out / "icon_1024_dark.png")

    tinted = Image.new("RGB", image.size, (255, 255, 255))
    tinted.putalpha(alpha)
    tinted.save(out / "icon_1024_tinted.png")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
