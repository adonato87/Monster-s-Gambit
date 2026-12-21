#!/usr/bin/env python3
"""Card Vault deck variant generator (§16, P-08).

Makes a cosmetic deck from the base art: every card face (Assets/Playing Cards/card-*.png) and
Monster card (Assets/Monsters/cards/monster-*.png) is gradient-mapped to the deck's palette, so
the pixel shading survives, then the deck's border decoration is drawn on top. Card backs are drawn
from scratch in the base back's frame. Rank, suit and layout never change.

Usage:
  python3 tools/deck_variants.py preview [deck ...]   # review sheets -> qa_out/vault/<deck>_preview.png
  python3 tools/deck_variants.py build   [deck ...]   # full decks -> Assets/Vault/<deck>/
Decks: frostbite, ember, spectral (default: all).
"""
import colorsys, math, pathlib, random, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
CARDS = ROOT / "Assets/Playing Cards"
MONSTERS = ROOT / "Assets/Monsters/cards"
SUITS = ["hearts", "diamonds", "clubs", "spades"]
W, H = 96, 144


def hexc(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def ramp(stops, t):
    """stops: list of hex colours from dark (t=0) to light (t=1)."""
    cs = [hexc(s) for s in stops]
    t = min(max(t, 0.0), 1.0) * (len(cs) - 1)
    i = min(int(t), len(cs) - 2)
    f = t - i
    return tuple(round(cs[i][k] + (cs[i + 1][k] - cs[i][k]) * f) for k in range(3))


# Each deck: a ramp for the paper/Monster browns, one for red-suit ink, one for dark-suit ink.
DECKS = {
    "frostbite": {
        "name": "Frostbite",
        "neutral": ["#0f1e33", "#2d4a6e", "#5f86ad", "#a9cbe6", "#e3f1fb", "#f7fcff"],
        "red": ["#4a0820", "#b0123e", "#ec3a62", "#ffb3c4"],
        "dark": ["#06112a", "#123a78", "#2f6fc2", "#7fb5ef"],
        "back": ["#0c1c36", "#1f4f8a", "#5c9fe0", "#cfe9fb"],
    },
    "ember": {
        "name": "Ember",
        "invert": True,
        "neutral": ["#120c0a", "#241713", "#4a2414", "#a8400f", "#ff7a1f", "#ffd27a"],
        "red": ["#7a1a04", "#ff4d0d", "#ff8a2a", "#ffd27a"],
        "dark": ["#6a5a4a", "#e0d2b8", "#fff3d6", "#ffffff"],
        "back": ["#120a07", "#4a1606", "#c2410c", "#ffb347"],
        # Monster figure: kept solid (not inverted), dark-to-light in the deck's colours
        "figure": ["#2a0e06", "#6e2208", "#c4470d", "#ff8a2a", "#ffc46e", "#fff0c8"],
        "rim": "#ffb347",
        "edge": "#ffb347",
    },
    "spectral": {
        "name": "Spectral",
        "invert": True,
        "neutral": ["#0b0920", "#161338", "#2a2a66", "#4f6fb0", "#8fd6e0", "#e6fffb"],
        "red": ["#5a2a9a", "#b57cff", "#dcbcff", "#ffffff"],
        "dark": ["#157a80", "#5fe0d4", "#b9fff6", "#ffffff"],
        "back": ["#07051a", "#241a5a", "#5f4fc4", "#b9f5ee"],
        "figure": ["#1c1848", "#3a3f8f", "#5f82c8", "#94d4ea", "#d4f8ff", "#ffffff"],
        "rim": "#7ff0e4",
        "edge": "#9ff5ec",
    },
}


def classify(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    hd = h * 360
    if s > 0.35 and (hd < 14 or hd > 330) and l < 0.75:
        return "red", l
    if s > 0.25 and 200 <= hd <= 280:
        return "dark", l
    return "neutral", l


def remap(img, deck, monster=False):
    out = img.copy()
    px = out.load()
    d = DECKS[deck]
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            kind, l = classify(r, g, b)
            t = l
            if kind == "neutral":
                t = (l - 0.12) / 0.80  # base paper/browns span roughly 0.12..0.92
                if d.get("invert"):
                    t = 1.0 - t  # dark decks: paper goes dark, line work glows
            nr, ng, nb = ramp(d[kind], t)
            px[x, y] = (nr, ng, nb, a)
    if monster and "figure" in d:
        solid_figure(out, img, d)
    if "edge" in d:
        edge(out, hexc(d["edge"]))
    return out


ART = (20, 20, 75, 123)  # inside the Monster window's frame line (x 19..76, y 19..124)


def _paper(c):
    """Base paper colours inside the window (cream top, tan floor, and their dither)."""
    r, g, b = c[:3]
    return r > 200 and g > 170 and b > 130 and r - b < 90


def figure_mask(base):
    """Flood-fill the paper from the window's edges; whatever it can't reach is the Monster."""
    x0, y0, x1, y1 = ART
    bp = base.load()
    bg = set()
    stack = [(x, y) for x in range(x0, x1 + 1) for y in (y0, y1)] + \
            [(x, y) for y in range(y0, y1 + 1) for x in (x0, x1)]
    while stack:
        x, y = stack.pop()
        if (x, y) in bg or not (x0 <= x <= x1 and y0 <= y <= y1) or not _paper(bp[x, y]):
            continue
        bg.add((x, y))
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    fig = set()
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x, y) not in bg and classify(*bp[x, y][:3])[0] == "neutral":
                fig.add((x, y))
    return fig, bg


def solid_figure(out, base, d):
    """Dark decks: repaint the Monster un-inverted so it reads solid, plus a 1px glow rim."""
    fig, bg = figure_mask(base)
    # ignore specks: the window's own ink pips and stray dither are not the figure
    fig = {p for p in fig if sum((p[0] + dx, p[1] + dy) in fig for dx in (-1, 0, 1) for dy in (-1, 0, 1)) >= 3}
    px, bp = out.load(), base.load()
    for (x, y) in fig:
        _, l, _ = colorsys.rgb_to_hls(*(c / 255 for c in bp[x, y][:3]))
        px[x, y] = ramp(d["figure"], (l - 0.1) / 0.8) + (255,)
    rim = hexc(d["rim"])
    for (x, y) in bg:
        if any((x + dx, y + dy) in fig for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            put(px, x, y, rim, 200)


def edge(out, c):
    """A bright 1px line on the card's outer edge so it separates from dark backgrounds."""
    px = out.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0:
                continue
            if x in (0, W - 1) or y in (0, H - 1) or any(
                    px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                    if 0 <= x + dx < W and 0 <= y + dy < H):
                put(px, x, y, c, 255)


# ---- border decorations -------------------------------------------------------------------

def put(px, x, y, c, a=255):
    if 0 <= x < W and 0 <= y < H and px[x, y][3] > 0:
        r, g, b, oa = px[x, y]
        k = a / 255
        px[x, y] = (round(r + (c[0] - r) * k), round(g + (c[1] - g) * k), round(b + (c[2] - b) * k), oa)


def deco_frost(img, rnd):
    px = img.load()
    white, ice = hexc("#5f9fe0"), hexc("#2f6fc2")
    # cold blue rim around the card
    for x in range(W):
        for y in (1, 2, H - 2, H - 3):
            put(px, x, y, hexc("#7fb5ef"), 140)
    for y in range(H):
        for x in (1, 2, W - 2, W - 3):
            put(px, x, y, hexc("#7fb5ef"), 140)
    # icicles hanging from the top edge
    for x in range(4, W - 4, 5):
        ln = rnd.choice([2, 3, 4, 5, 3])
        for i in range(ln):
            put(px, x, 2 + i, white if i < ln - 1 else ice, 230 - i * 30)
    # frost crystals in the corners
    for cx, cy in [(4, 4), (W - 5, 4), (4, H - 5), (W - 5, H - 5)]:
        for d in range(-3, 4):
            put(px, cx + d, cy, white, 200)
            put(px, cx, cy + d, white, 200)
            if abs(d) < 3:
                put(px, cx + d, cy + d, ice, 170)
                put(px, cx + d, cy - d, ice, 170)
    # rime speckle along the sides
    for _ in range(40):
        x = rnd.choice([rnd.randint(1, 4), rnd.randint(W - 5, W - 2)])
        put(px, x, rnd.randint(8, H - 9), white, 150)


def deco_ember(img, rnd):
    px = img.load()
    lava, hot = hexc("#ff5a12"), hexc("#ffd27a")
    # cracked-lava line running along the inner border, with branches
    for side in range(4):
        pos = rnd.randint(10, 30)
        while pos < (W if side % 2 == 0 else H) - 10:
            ln = rnd.randint(4, 9)
            for i in range(ln):
                p = pos + i
                off = 2 + (1 if rnd.random() < 0.3 else 0)
                x, y = [(p, off), (W - 1 - off, p), (p, H - 1 - off), (off, p)][side]
                put(px, x, y, hot if i % 3 == 1 else lava, 235)
            pos += ln + rnd.randint(5, 14)
    # rising sparks
    for _ in range(10):
        x, y = rnd.randint(3, W - 4), rnd.randint(H - 30, H - 4)
        put(px, x, y, hot, 220)


def deco_spectral(img, rnd):
    px = img.load()
    mist, pale = hexc("#b9f5ee"), hexc("#d59bff")
    # wisps curling up the left and right edges
    for edge in (0, 1):
        ph = rnd.random() * 6
        for y in range(6, H - 6):
            x = 3 + round(1.6 * math.sin(y / 7 + ph))
            if edge:
                x = W - 1 - x
            if (y // 3) % 3:
                put(px, x, y, mist if (y // 9) % 2 else pale, 150)
    # faint stars
    for _ in range(14):
        put(px, rnd.randint(4, W - 5), rnd.randint(4, H - 5), mist, 110)


DECO = {"frostbite": deco_frost, "ember": deco_ember, "spectral": deco_spectral}


def make_face(deck, path, monster=False):
    base = Image.open(path).convert("RGBA")
    out = remap(base, deck, monster)
    DECO[deck](out, random.Random(path.name + deck))
    return out


# ---- card backs ----------------------------------------------------------------------------

def make_back(deck):
    frame = Image.open(CARDS / "card-blank.png").convert("RGBA")
    out = remap(frame, deck)
    px = out.load()
    c = DECKS[deck]["back"]
    rnd = random.Random(deck)
    x0, y0, x1, y1 = 6, 6, W - 7, H - 7
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            u, v = x - W / 2, y - H / 2
            if deck == "frostbite":   # snowflake lattice
                t = 0.35 + 0.25 * math.cos(u / 3) * math.cos(v / 3) + 0.2 * ((x + y) % 8 == 0) + 0.2 * ((x - y) % 8 == 0)
            elif deck == "ember":     # molten cracks on rock
                n = math.sin(u * 0.55 + math.sin(v * 0.21) * 3) + math.sin(v * 0.37 + math.cos(u * 0.3) * 2)
                t = 0.15 + (0.75 if abs(n) < 0.18 else 0.0) + 0.1 * rnd.random()
            else:                    # spiral mist
                r = math.hypot(u, v * 0.7)
                a = math.atan2(v, u)
                t = 0.25 + 0.35 * (math.sin(r / 4 - a * 2) > 0.6) + 0.15 * math.sin(r / 9)
            px[x, y] = ramp(c, t) + (255,)
    # frame line + centre emblem
    for x in range(x0, x1 + 1):
        px[x, y0] = px[x, y1] = ramp(c, 1) + (255,)
    for y in range(y0, y1 + 1):
        px[x0, y] = px[x1, y] = ramp(c, 1) + (255,)
    DECO[deck](out, random.Random("back" + deck))
    return out


# ---- outputs -------------------------------------------------------------------------------

def preview(deck):
    ranks = [1, 7, 12, 13]
    cols = len(ranks) * 2 + 1
    pad = 6
    sheet = Image.new("RGBA", (cols * (W + pad) + pad, 2 * 4 * (H + pad) + pad + 10), (34, 34, 40, 255))
    y = pad
    for si, suit in enumerate(SUITS):
        for row, (folder, prefix) in enumerate([(CARDS, "card"), (MONSTERS, "monster")]):
            x = pad
            for rk in ranks:
                p = folder / f"{prefix}-{suit}-{rk}.png"
                sheet.alpha_composite(Image.open(p).convert("RGBA"), (x, y))
                sheet.alpha_composite(make_face(deck, p, prefix == "monster"), (x + W + pad, y))
                x += 2 * (W + pad)
            if si == 0 and row == 0:
                sheet.alpha_composite(make_back(deck), (x, y))
            y += H + pad
    out = ROOT / "qa_out/vault" / f"{deck}_preview.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(out)
    return out


def build(deck):
    dest = ROOT / "Assets/Vault" / deck
    dest.mkdir(parents=True, exist_ok=True)
    for suit in SUITS:
        for rk in range(1, 14):
            make_face(deck, CARDS / f"card-{suit}-{rk}.png").save(dest / f"card-{suit}-{rk}.png")
            make_face(deck, MONSTERS / f"monster-{suit}-{rk}.png", True).save(dest / f"monster-{suit}-{rk}.png")
    make_back(deck).save(dest / "card-back.png")
    return dest


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "preview"
    decks = sys.argv[2:] or list(DECKS)
    for dk in decks:
        print((preview if cmd == "preview" else build)(dk))
