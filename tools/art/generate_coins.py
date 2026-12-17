#!/usr/bin/env python3
"""Lucky Coin sprites (KAN-102): heads, tails and an edge-on frame for the flip animation.

Drawn at 16x16 in the style of the dice (Assets/dice/faces_16px: near-black outline, light rim
top-left, dark rim bottom-right, yellow face) and scaled 8x with nearest-neighbour to 128 px like
Assets/dice/faces_128px. Deterministic. Usage: python3 tools/art/generate_coins.py
Needs Pillow.
"""
import os
from PIL import Image

N = 16
SCALE = 8
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "Assets", "coin")

# The yellow die's palette (sampled from Assets/dice/faces_16px/yellow_5.png).
INK = (14, 14, 14)
HI = (253, 248, 177)     # rim highlight
HI2 = (254, 243, 127)
FACE = (255, 232, 27)
MID = (255, 209, 21)
SHADE = (255, 165, 10)   # rim shadow
DEEP = (255, 132, 2)
EMBOSS = (232, 112, 0)   # emblem body: darker than the face so it reads at a glance
EMBOSS_HI = (255, 160, 20)
EMBOSS_SH = (138, 62, 0)

# Emblems, 8x8, centred on the face (columns 4-11, rows 4-11). X = raised metal.
CROWN = [  # heads: a crown
    "........",
    "X..XX..X",
    "XX.XX.XX",
    "XXXXXXXX",
    "XXXXXXXX",
    "X.XXXX.X",
    "XXXXXXXX",
    "........",
]
MOON = [  # tails: a crescent moon
    "..XXXX..",
    ".XXX....",
    "XXX.....",
    "XXX.....",
    "XXX.....",
    "XXX.....",
    ".XXX....",
    "..XXXX..",
]


def disc():
    """Pixels inside the coin and their ring depth (0 = outline, 1 = rim, 2+ = face)."""
    inside = {(x, y) for y in range(N) for x in range(N)
              if (x - 7.5) ** 2 + (y - 7.5) ** 2 <= 7.25 ** 2}
    depth = {}
    layer = set(inside)
    d = 0
    while layer:
        edge = {(x, y) for (x, y) in layer
                if any((x + dx, y + dy) not in layer for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
        for p in edge:
            depth[p] = d
        layer -= edge
        d += 1
    return depth


def coin(emblem):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for (x, y), d in disc().items():
        lit = (x + y) < 15  # top-left half catches the light
        if d == 0:
            c = INK
        elif d == 1:
            c = HI if lit else SHADE
        elif d == 2:
            c = HI2 if lit else MID
        else:
            c = FACE
        px[x, y] = c + (255,)
    for row, line in enumerate(emblem):
        for col, ch in enumerate(line):
            if ch != "X":
                continue
            x, y = 4 + col, 4 + row
            px[x, y] = EMBOSS + (255,)
            # Raised: a dark drop shadow below-right, a light edge above-left.
            def at(dx, dy):
                return 0 <= col + dx < 8 and 0 <= row + dy < 8 and emblem[row + dy][col + dx] == "X"
            if not at(0, 1) and px[x, y + 1][:3] == FACE:
                px[x, y + 1] = EMBOSS_SH + (255,)
            if not at(-1, 0) or not at(0, -1):
                px[x, y] = EMBOSS_HI + (255,)
    return img


def edge():
    """The coin seen edge-on: a short reeded bar (the flip passes through it)."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for y in range(6, 10):
        for x in range(1, 15):
            if y in (6, 9) or x in (1, 14):
                c = INK
            elif y == 7:
                c = HI if x % 2 else HI2
            else:
                c = SHADE if x % 2 else MID
            px[x, y] = c + (255,)
    for y in (6, 9):  # rounded ends
        px[1, y] = (0, 0, 0, 0)
        px[14, y] = (0, 0, 0, 0)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, img in (("coin_heads", coin(CROWN)), ("coin_tails", coin(MOON)), ("coin_edge", edge())):
        img.resize((N * SCALE, N * SCALE), Image.NEAREST).save(os.path.join(OUT, name + ".png"))
    print("wrote 3 coin sprites to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
