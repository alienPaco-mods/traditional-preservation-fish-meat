#!/usr/bin/env python3
"""Paints the Potted Meat Portion icon (Item_PottedMeatPortion.png) into 42/media/textures: a small scoop of potted
meat, shredded red-brown fibres flecked with set fat, no container. Painted from nothing (no vanilla icon fits); the
look was picked from WIP/TPCore/art/potted_portion_icon_mock.png (A, more fat).

Usage: python3 tools/paint_portion_icon.py
Needs Pillow.
"""
import math
import random
from pathlib import Path

from PIL import Image

TEXTURES = Path(__file__).resolve().parents[1] / "42/media/textures"
OUTLINE = (52, 26, 20, 255)
MEAT = [(70, 36, 32), (88, 46, 40), (106, 60, 50), (124, 76, 62), (144, 96, 80)]  # dark to light, muted
FAT = [(196, 184, 156), (222, 212, 186), (240, 234, 214)]


def blob(size, seed, rx, ry, cx, cy, wobble):
    """The scoop's outline: a squat lump, flatter underneath, its edge broken a little."""
    rnd = random.Random(seed)
    bumps = [(rnd.uniform(0.6, 1.4), rnd.uniform(0, math.tau)) for _ in range(4)]
    inside = set()
    for y in range(size):
        for x in range(size):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dy > 0:
                dy *= 1.35  # flatter bottom: it sits on a surface
            a = math.atan2(dy, dx)
            r = 1 + sum(wobble * math.sin(k * (i + 2) * a + p) / (i + 2) for i, (k, p) in enumerate(bumps))
            if math.hypot(dx, dy) <= r:
                inside.add((x, y))
    return inside


def paint(seed, fibres=26, flecks=11, lean=0.55, rx=12.5, ry=9.5):
    size = 32
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    rnd = random.Random(seed)
    cx, cy = 16, 17
    shape = blob(size, seed, rx, ry, cx, cy, 0.12)
    # Base: light from the top left, darker to the bottom right.
    for (x, y) in shape:
        t = ((x - cx) / rx * 0.5 + (y - cy) / ry * 0.8 + 1) / 2
        i = min(4, max(0, int(4 - t * 4 + rnd.uniform(-0.6, 0.6))))
        px[x, y] = MEAT[i] + (255,)
    # Fibres: short strokes along a lean, a shade lighter on top, darker in the cracks.
    for _ in range(fibres):
        x0, y0 = rnd.uniform(cx - rx, cx + rx), rnd.uniform(cy - ry, cy + ry)
        ang = lean + rnd.uniform(-0.5, 0.5)
        length = rnd.uniform(3, 7)
        light = rnd.random() < 0.55
        for s in range(int(length * 2)):
            x = int(x0 + math.cos(ang) * s / 2)
            y = int(y0 + math.sin(ang) * s / 2)
            if (x, y) in shape:
                c = px[x, y]
                k = 1.25 if light else 0.72
                px[x, y] = tuple(min(255, int(v * k)) for v in c[:3]) + (255,)
                below = (x, y + 1)
                if light and below in shape:
                    c = px[below]
                    px[below] = tuple(int(v * 0.8) for v in c[:3]) + (255,)
    # Fat: small ivory flecks, one or two pixels, more on top where the fat set.
    for _ in range(flecks):
        while True:
            x, y = rnd.randint(int(cx - rx), int(cx + rx)), rnd.randint(int(cy - ry), int(cy + ry * 0.6))
            if (x, y) in shape:
                break
        px[x, y] = rnd.choice(FAT) + (255,)
        if rnd.random() < 0.6 and (x + 1, y) in shape:
            px[x + 1, y] = FAT[0] + (255,)
        if rnd.random() < 0.3 and (x, y + 1) in shape:
            px[x, y + 1] = FAT[0] + (255,)
    # Outline round the shape, and a soft shadow under it.
    for (x, y) in list(shape):
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in shape and 0 <= nx < size and 0 <= ny < size and px[nx, ny][3] == 0:
                px[nx, ny] = OUTLINE
    return img



if __name__ == "__main__":
    paint(seed=7, fibres=40, flecks=17).save(TEXTURES / "Item_PottedMeatPortion.png")
