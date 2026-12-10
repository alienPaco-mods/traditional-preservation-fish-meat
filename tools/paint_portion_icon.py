#!/usr/bin/env python3
"""Paints the Potted Meat Portion icon (Item_PottedMeatPortion.png) into 42/media/textures: a low heap of pulled meat,
warm red-brown strands lit on top and dark in the cracks, a few ivory lumps of set fat, ragged edges. Painted from
nothing (no vanilla icon fits), after the user's reference; picked from WIP/TPCore/art/potted_portion_heap_mock.png (B).

Usage: python3 tools/paint_portion_icon.py
Needs Pillow.
"""
import math
import random
from pathlib import Path

from PIL import Image

TEXTURES = Path(__file__).resolve().parents[1] / "42/media/textures"
DARK = (66, 30, 22)
MID = (112, 52, 38)
WARM = (138, 70, 48)
LIGHT = (176, 104, 72)
FAT = [(222, 204, 168), (240, 226, 196)]
OUTLINE = (48, 22, 16, 255)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def paint(seed, width=13.0, height=8.0, strands=70, fat=4, ragged=7):
    size = 32
    rnd = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx, base = 16, 23
    # The heap: a low mound, its top broken into lumps, the bottom nearly flat.
    bumps = [(rnd.uniform(0.5, 1.5), rnd.uniform(0, math.tau), rnd.uniform(0.6, 1.4)) for _ in range(5)]
    shape = {}
    for x in range(size):
        dx = (x + 0.5 - cx) / width
        if abs(dx) > 1:
            continue
        top = base - height * (1 - dx * dx) ** 0.7
        top += sum(a * math.sin((k + 2) * dx * 3 + p) for a, p, k in bumps) * 0.6
        bottom = base + 1.5 * (1 - dx * dx) ** 0.5
        for y in range(size):
            if top <= y + 0.5 <= bottom:
                shape[(x, y)] = (y + 0.5 - top) / max(1, bottom - top)   # 0 at the top, 1 underneath
    # Ragged strands sticking out of the sides and top.
    for _ in range(ragged):
        side = rnd.choice((-1, 1))
        x0 = cx + side * rnd.uniform(width * 0.6, width * 0.95)
        y0 = base - rnd.uniform(0, height * 0.6)
        ang = (0 if side > 0 else math.pi) + rnd.uniform(-0.6, 0.4)
        for s in range(rnd.randint(3, 5)):
            p = (int(x0 + math.cos(ang) * s), int(y0 + math.sin(ang) * s * 0.5))
            if 0 <= p[0] < size and 0 <= p[1] < size:
                shape[p] = 0.5
    for (x, y), depth in shape.items():
        px[x, y] = shade(MID if depth < 0.6 else DARK, 1.05 - depth * 0.35 + rnd.uniform(-0.06, 0.06)) + (255,)
    # Strands: short curves along the heap, a lit edge on top, a dark crack below.
    for _ in range(strands):
        x0, y0 = rnd.uniform(cx - width, cx + width), rnd.uniform(base - height, base)
        ang = rnd.uniform(-0.5, 0.5) + (math.pi if rnd.random() < 0.5 else 0)
        bend = rnd.uniform(-0.15, 0.15)
        lit = rnd.random() < 0.45
        for s in range(rnd.randint(3, 8)):
            ang += bend
            p = (int(x0 + math.cos(ang) * s), int(y0 + math.sin(ang) * s))
            if p in shape:
                depth = shape[p]
                if lit and depth < 0.7:
                    px[p] = (LIGHT if depth < 0.35 and rnd.random() < 0.6 else WARM) + (255,)
                else:
                    px[p] = shade(px[p][:3], 0.72) + (255,)
    # Set fat: a few small ivory lumps, on the upper half.
    upper = [p for p, d in shape.items() if d < 0.5]
    for _ in range(fat):
        x, y = rnd.choice(upper)
        for q in ((x, y), (x + 1, y), (x, y + 1) if rnd.random() < 0.6 else (x, y)):
            if q in shape:
                px[q] = rnd.choice(FAT) + (255,)
        if (x - 1, y + 1) in shape:
            px[x - 1, y + 1] = shade(FAT[0], 0.8) + (255,)
    for (x, y) in list(shape):
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if q not in shape and 0 <= q[0] < size and 0 <= q[1] < size and px[q][3] == 0:
                px[q] = OUTLINE
    return img



if __name__ == "__main__":
    paint(seed=5, height=9.5, fat=5).save(TEXTURES / "Item_PottedMeatPortion.png")
