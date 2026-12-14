#!/usr/bin/env python3
"""Pixel-art generator for Monster's Gambit monster cards, bosses, trait icons and overlays.

Everything is drawn with the existing deck's palette and layout so it matches Assets/Playing Cards.
See docs/ART_ASSETS.md. Deterministic: same code → same pixels.

    python3 tools/art/generate_art.py [--preview] [--only bosses|traits|overlays|cards]
"""
from __future__ import annotations

import argparse
import math
import pathlib
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
CARDS = ROOT / "Assets" / "Playing Cards"
OUT = ROOT / "Assets" / "Monsters"
FONT = ROOT / "Assets" / "fonts" / "Jersey10-Regular.ttf"


def hexc(h: str) -> tuple:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


# ---- Palette (only colours already used by the deck) -------------------------------------------
CREAM, TAN, OCHRE, UMBER, BROWN, DARK = map(hexc, ["#f6dcaf", "#e4c19c", "#c08b4c", "#95714b", "#724930", "#5a2314"])
INDIGO, NAVY = hexc("#3f3b93"), hexc("#190657")
ORANGE, RED = hexc("#e43b00"), hexc("#bf1929")
CLEAR = (0, 0, 0, 0)

SUITS = ["spades", "clubs", "hearts", "diamonds"]
SUIT_ACCENT = {  # dark → light
    "spades": [NAVY, INDIGO], "clubs": [NAVY, INDIGO],
    "hearts": [RED, ORANGE], "diamonds": [RED, ORANGE],
}

# Material ramps, dark → light. Index 0 of each material is its shadow tone.
def materials(suit: str) -> dict:
    acc = SUIT_ACCENT[suit]
    return {
        "body": [BROWN, UMBER, OCHRE, TAN],
        "pale": [UMBER, OCHRE, TAN, CREAM],
        "deep": [DARK, BROWN, UMBER, OCHRE],
        "accent": [acc[0], acc[0], acc[1], acc[1]],
        "gold": [UMBER, OCHRE, TAN, CREAM],
        "eye": [CREAM, CREAM, CREAM, CREAM],
        "pupil": [NAVY if suit in ("spades", "clubs") else DARK] * 4,
        "ink": [DARK] * 4,
        "shadow": [TAN] * 4,
        "other": [ORANGE, ORANGE, RED, RED] if suit in ("spades", "clubs") else [NAVY, NAVY, INDIGO, INDIGO],
    }


BAYER = np.array([[0, 2], [3, 1]]) / 4.0 - 0.375
LIGHT = np.array([-0.55, -0.65, 0.52])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def shift(a: np.ndarray, dy: int, dx: int, fill=0) -> np.ndarray:
    """Shift without wrap-around (a roll would leak edge pixels to the opposite side)."""
    out = np.full_like(a, fill)
    h, w = a.shape
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


class Sprite:
    """Layered pixel canvas. Shapes write material, a light value and a layer id per pixel."""

    def __init__(self, w: int, h: int, suit: str):
        self.w, self.h, self.suit = w, h, suit
        self.mat = np.full((h, w), "", dtype=object)
        self.light = np.zeros((h, w))
        self.layer = np.zeros((h, w), dtype=int)
        self.outline = np.zeros((h, w), dtype=bool)
        self.n = 0
        self.mats = materials(suit)
        self.ground = h - 4
        # Anisotropic stretch about (w/2, ground): lets creatures use the tall portrait frame.
        self.sx = 1.0
        self.sy = 1.0

    def T(self, x, y):
        cx = self.w / 2
        return cx + (x - cx) * self.sx, self.ground + (y - self.ground) * self.sy

    def _grid(self):
        ys, xs = np.mgrid[0:self.h, 0:self.w]
        return xs + 0.5, ys + 0.5

    def _put(self, mask, mat, light, outline=True):
        self.n += 1
        self.mat[mask] = mat
        self.light[mask] = light[mask] if isinstance(light, np.ndarray) else light
        self.layer[mask] = self.n
        self.outline[mask] = outline

    def ellipse(self, cx, cy, rx, ry, mat="body", outline=True, flat=None):
        cx, cy = self.T(cx, cy)
        rx, ry = rx * self.sx, ry * self.sy
        xs, ys = self._grid()
        nx, ny = (xs - cx) / max(rx, 0.5), (ys - cy) / max(ry, 0.5)
        d = nx * nx + ny * ny
        mask = d <= 1.0
        if flat is not None:
            light = np.full(d.shape, flat)
        else:
            nz = np.sqrt(np.clip(1 - d, 0, 1))
            light = np.clip(nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2], 0, 1)
        self._put(mask, mat, light, outline)

    def poly(self, pts, mat="body", tone=0.6, outline=True, shade=True):
        """Filled polygon. With shade=True, light falls off from the polygon's top-left."""
        pts = [self.T(x, y) for x, y in pts]
        img = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(img).polygon([(round(x), round(y)) for x, y in pts], fill=255)
        mask = np.array(img) > 0
        if shade and mask.any():
            xs, ys = self._grid()
            x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts)
            y0, y1 = min(p[1] for p in pts), max(p[1] for p in pts)
            g = ((xs - x0) / max(x1 - x0, 1) + (ys - y0) / max(y1 - y0, 1)) / 2
            light = np.clip(tone + 0.35 - g * 0.6, 0, 1)
        else:
            light = np.full((self.h, self.w), tone)
        self._put(mask, mat, light, outline)

    def rect(self, x0, y0, x1, y1, mat="body", tone=0.6, outline=True):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mat, tone, outline)

    def line(self, pts, width=1, mat="ink", tone=0.5, outline=False):
        pts = [self.T(x, y) for x, y in pts]
        if width > 1:
            width = max(1, round(width * (self.sx + self.sy) / 2))
        img = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(img).line([(round(x), round(y)) for x, y in pts], fill=255, width=width)
        self._put(np.array(img) > 0, mat, tone, outline)

    def pixel(self, x, y, mat="ink", tone=0.5):
        x, y = self.T(x, y)
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            m = np.zeros((self.h, self.w), dtype=bool)
            m[y, x] = True
            self._put(m, mat, tone, False)

    # -- small reusable glyphs -------------------------------------------------------------
    def suit_mark(self, cx, cy, size=2, mat="accent"):
        """Tiny suit symbol (size 1 → 3 px, 2 → 5 px wide)."""
        cx, cy = self.T(cx, cy)
        cx, cy = round(cx), round(cy)
        s = self.suit
        if size <= 1:
            pat = {"spades": [".#.", "###", ".#."], "clubs": [".#.", "###", ".#."],
                   "hearts": ["#.#", "###", ".#."], "diamonds": [".#.", "###", ".#."]}[s]
        else:
            pat = {
                "spades": ["..#..", ".###.", "#####", "..#.."],
                "clubs": [".###.", "#####", ".###.", "..#.."],
                "hearts": [".#.#.", "#####", ".###.", "..#.."],
                "diamonds": ["..#..", ".###.", "#####", ".###.", "..#.."],
            }[s]
        h, w = len(pat), len(pat[0])
        m = np.zeros((self.h, self.w), dtype=bool)
        for j, row in enumerate(pat):
            for i, ch in enumerate(row):
                x, y = cx - w // 2 + i, cy - h // 2 + j
                if ch == "#" and 0 <= x < self.w and 0 <= y < self.h:
                    m[y, x] = True
        light = np.full((self.h, self.w), 0.9)
        self._put(m, mat, light, outline=False)

    def eyes(self, cx, cy, gap, r=1.6, angry=False):
        for sx in (-1, 1):
            ex = cx + sx * gap
            self.ellipse(ex, cy, r + 0.4, r, "eye", outline=True, flat=1.0)
            self.pixel(ex + (0 if r < 1.5 else -0.5), cy + 0.3, "pupil")
            if angry:
                self.line([(ex - sx * 2.2, cy - r - 1.2), (ex + sx * 1.6, cy - r - 0.2)], 1, "ink")

    # -- render ---------------------------------------------------------------------------
    def render(self) -> Image.Image:
        out = np.zeros((self.h, self.w, 4), dtype=np.uint8)
        filled = self.mat != ""
        for y in range(self.h):
            for x in range(self.w):
                m = self.mat[y, x]
                if not m:
                    continue
                ramp = self.mats[m]
                v = self.light[y, x] + BAYER[y % 2, x % 2] * 0.22
                idx = int(np.clip(v * len(ramp), 0, len(ramp) - 1))
                out[y, x] = ramp[idx]
        # Outer outline: empty pixels touching an outlined shape.
        ol = np.zeros((self.h, self.w), dtype=bool)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sh = shift(filled & self.outline, dy, dx, False)
            ol |= sh
        ol &= ~filled
        # Inner outline: a pixel whose neighbour belongs to a higher, different, outlined layer.
        inner = np.zeros((self.h, self.w), dtype=bool)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            nl = shift(self.layer, dy, dx, 0)
            nm = shift(self.mat, dy, dx, "")
            no = shift(self.outline, dy, dx, False)
            inner |= filled & no & (nl > self.layer) & (nm != self.mat) & (nm != "")
        out[ol] = DARK
        out[inner & self.outline] = DARK
        return Image.fromarray(out, "RGBA")


# ---- Card frame -------------------------------------------------------------------------------
PORTRAIT = (19, 19, 79, 124)  # frame box used by J/Q/K portraits (inclusive)


def card_base(suit: str, rank: int) -> Image.Image:
    """Face-card frame of the suit with the portrait cleared and the corner indices of `rank`."""
    face = Image.open(CARDS / f"card-{suit}-11.png").convert("RGBA")
    blank = Image.open(CARDS / "card-blank.png").convert("RGBA")
    rankc = Image.open(CARDS / f"card-{suit}-{rank}.png").convert("RGBA")
    img = face.copy()
    fa, bl, rk = np.array(face), np.array(blank), np.array(rankc)
    arr = np.array(img)
    x0, y0, x1, y1 = PORTRAIT
    # Find the suit-pattern border columns inside the frame and clear everything between them.
    acc = np.array(SUIT_ACCENT[suit][1][:3])
    acc2 = np.array(SUIT_ACCENT[suit][0][:3])
    cols = [x for x in range(x0 + 1, x1) if sum(
        (np.all(fa[y, x, :3] == acc) or np.all(fa[y, x, :3] == acc2)) for y in range(y0 + 1, y1)) > 40]
    left = max(c for c in cols if c < 48) + 2
    right = min(c for c in cols if c > 48) - 2
    # Rebuild the interior: clear it, then re-tile both suit-pattern strips from a clean run of rows
    # (the J portrait overlaps the strips lower down).
    strips = [(x0 + 1, left), (right + 1, x1)]
    clean = fa[y0 + 3:y0 + 39].copy()
    period = min(range(3, 10), key=lambda p: sum(
        int((clean[i, a:b] != clean[i + p, a:b]).any()) for i in range(len(clean) - p) for a, b in strips))
    arr[y0 + 1:y1, x0 + 1:x1] = CREAM
    for y in range(y0 + 1, y1):
        src = clean[(y - (y0 + 1)) % period]
        for a, b in strips:
            arr[y, a:b] = src[a:b]
    # Replace J corner indices with the rank's.
    for (xa, xb, ya, yb) in ((0, 19, 0, 42), (77, 96, 102, 144)):
        region = (slice(ya, yb), slice(xa, xb))
        arr[region] = np.where((fa[region] != bl[region]).any(-1, keepdims=True), bl[region], arr[region])
        arr[region] = np.where((rk[region] != bl[region]).any(-1, keepdims=True), rk[region], arr[region])
    card_base.inner = (left, y0 + 1, right, y1 - 1)
    return Image.fromarray(arr, "RGBA")


def paste_sprite(card: Image.Image, spr: Image.Image, box) -> Image.Image:
    x0, y0, x1, y1 = box
    w, h = x1 - x0 + 1, y1 - y0 + 1
    ox = x0 + (w - spr.width) // 2
    oy = y0 + (h - spr.height)
    card.alpha_composite(spr, (ox, oy))
    return card


# ---- Creature families ---------------------------------------------------------------------------
def regalia(s: Sprite, cx, top, rank, width):
    """J = feathered cap, Q = tiara, K = crown."""
    if rank == 11:
        s.poly([(cx - width, top + 3), (cx + width, top + 3), (cx + width * 0.6, top - 3), (cx - width * 0.7, top - 2)], "accent", 0.6)
        s.line([(cx + width * 0.4, top - 3), (cx + width + 3, top - 9)], 2, "pale")
        s.pixel(cx - width * 0.2, top, "gold", 1)
    elif rank == 12:
        s.poly([(cx - width, top + 3), (cx - width * 0.5, top - 2), (cx, top - 5), (cx + width * 0.5, top - 2), (cx + width, top + 3)], "gold", 0.8)
        s.suit_mark(cx, top - 1, 1, "accent")
    elif rank == 13:
        w = width + 1
        s.poly([(cx - w, top + 3), (cx - w, top - 4), (cx - w / 2, top - 1), (cx, top - 6), (cx + w / 2, top - 1), (cx + w, top - 4), (cx + w, top + 3)], "gold", 0.8)
        for gx in (-w / 2, 0, w / 2):
            s.pixel(cx + gx, top + 1, "accent", 0.9)


def marks(s: Sprite, anchors, n, size=1):
    for (x, y) in anchors[:n]:
        s.suit_mark(x, y, size)


def prowler(s: Sprite, rank: int, f: float, rng: random.Random):
    """♠ Fierce: sitting fanged predator."""
    W, H = s.w, s.h
    cx, ground = W / 2, s.ground
    s.ellipse(cx, ground, 15 * f + 4, 2.5, "shadow", outline=False, flat=0.5)
    hr = 18 * f  # haunch
    s.ellipse(cx + 3 * f, ground - hr * 0.8, hr * 0.9, hr * 0.8, "body")
    tail = [(cx + hr * 0.7, ground - 4), (cx + hr + 3, ground - hr * 0.8), (cx + hr + 1, ground - hr * 1.6)]
    s.line(tail, max(2, int(4 * f)), "body", 0.6, outline=True)
    ch_y = ground - hr * 1.55
    s.ellipse(cx - 2 * f, ch_y, 11 * f, 14 * f, "body")
    s.ellipse(cx - 3 * f, ch_y + 3 * f, 6 * f, 9 * f, "pale")  # chest fur
    for lx in (-7 * f, 3 * f):  # front legs
        s.rect(cx + lx - 2.5 * f, ch_y + 6 * f, cx + lx + 2.5 * f, ground, "body", 0.5)
        s.ellipse(cx + lx, ground - 1, 3.5 * f + 0.5, 2, "pale", flat=0.7)
    hy = ch_y - 14 * f
    ear = 7 * f + (2 if rank >= 5 else 0)
    for ex in (-6 * f, 5 * f):
        s.poly([(cx + ex - 4 * f, hy - 4 * f), (cx + ex + 1 * f, hy - 4 * f - ear), (cx + ex + 4 * f, hy - 3 * f)], "body", 0.7)
    s.ellipse(cx, hy, 10 * f, 8.5 * f, "body")
    s.ellipse(cx - 1, hy + 5 * f, 6 * f, 4 * f, "pale")  # snout
    s.ellipse(cx - 1, hy + 2.5 * f, 1.8, 1.2, "ink", outline=False, flat=0.2)  # nose
    s.eyes(cx, hy - 1.5 * f, 4.5 * f, 1.4 + f * 0.4, angry=True)
    fang_y = hy + 8 * f
    for fx in (-2.5 * f, 1.5 * f):
        s.poly([(cx + fx - 1, fang_y - 1), (cx + fx + 1, fang_y - 1), (cx + fx, fang_y + 2 + (1 if rank >= 8 else 0))], "eye", 1.0, outline=True, shade=False)
    if rank >= 8 or rank == 14:  # horns
        for sx in (-1, 1):
            s.line([(cx + sx * 6 * f, hy - 6 * f), (cx + sx * 11 * f, hy - 12 * f), (cx + sx * 9 * f, hy - 16 * f)], 2, "pale", 0.8, outline=True)
    # back spikes (= rank marks) along haunch and neck
    anchors = []
    for i in range(10):
        t = i / 9
        ang = math.pi * (1.15 + 0.75 * t)
        anchors.append((cx + 3 * f + math.cos(ang) * hr * 0.95 + 4 * f, ground - hr * 0.8 + math.sin(ang) * hr * 0.85))
    if rank <= 10:
        rng.shuffle(anchors)
        for (x, y) in anchors[:rank]:
            s.poly([(x - 1.5, y + 1), (x + 1.5, y + 1), (x + 0.5, y - 3)], "accent", 0.8, outline=False, shade=False)
    if rank == 14:
        for sx in (-1, 1):  # wings
            s.poly([(cx + sx * 6 * f, ch_y - 6 * f), (cx + sx * 24 * f, ch_y - 20 * f), (cx + sx * 20 * f, ch_y + 3 * f)], "accent", 0.7)
        s.suit_mark(cx - 3 * f, ch_y + 3 * f, 2)
    if 11 <= rank <= 13:
        s.suit_mark(cx - 3 * f, ch_y + 4 * f, 2)
        regalia(s, cx, hy - 8 * f, rank, 7 * f)
    return hy - 8 * f


def shellback(s: Sprite, rank: int, f: float, rng: random.Random):
    """♣ Armored: domed tortoise/beetle, front view."""
    W, H = s.w, s.h
    cx, ground = W / 2, s.ground
    s.ellipse(cx, ground, 18 * f + 3, 2.5, "shadow", outline=False, flat=0.5)
    rw, rh = 19 * f + 2, 17 * f
    for lx in (-rw * 0.7, rw * 0.7):  # legs
        s.ellipse(cx + lx, ground - 3, 4 * f + 1, 4 * f, "body")
    sy = ground - rh * 0.9
    s.ellipse(cx, sy, rw, rh, "deep")  # shell dome
    s.rect(cx - rw, sy + rh * 0.35, cx + rw, sy + rh * 0.55, "gold", 0.6)  # rim
    # plate seams
    for k in (-1, 0, 1):
        s.line([(cx + k * rw * 0.45, sy - rh * 0.85), (cx + k * rw * 0.5, sy + rh * 0.35)], 1, "ink", outline=False)
    s.line([(cx - rw * 0.9, sy - rh * 0.2), (cx + rw * 0.9, sy - rh * 0.2)], 1, "ink", outline=False)
    if rank >= 6 or rank == 14:
        for k in range(-2, 3):
            x = cx + k * rw * 0.4
            y = sy - math.sqrt(max(0, 1 - (k * 0.4) ** 2)) * rh
            s.poly([(x - 2, y + 2), (x + 2, y + 2), (x, y - 3 - (2 if rank >= 9 else 0))], "pale", 0.8)
    hy = sy + rh * 0.55
    s.ellipse(cx, hy, 7 * f + 1, 6 * f, "body")  # head peeking out under the rim
    s.eyes(cx, hy - 0.5, 3.3 * f, 1.2 + 0.3 * f)
    s.line([(cx - 2 * f, hy + 3 * f), (cx + 2 * f, hy + 3 * f)], 1, "ink")
    # studs (= rank marks) on the shell
    anchors = []
    for row, cnt in ((-0.55, 3), (-0.05, 4), (-0.8, 1), (0.2, 2)):
        for i in range(cnt):
            x = cx + (i - (cnt - 1) / 2) * rw * 0.42
            anchors.append((x + (rw * 0.2 if row == 0.2 and i == 1 else 0) - (rw * 0.2 if row == 0.2 and i == 0 else 0), sy + row * rh))
    if rank <= 10:
        marks(s, anchors, rank, 1)
    elif rank == 14:
        s.suit_mark(cx, sy - rh * 0.3, 2)
        for sx in (-1, 1):  # horn
            s.line([(cx + sx * 3, hy - 4), (cx + sx * 8, hy - 9)], 2, "pale", 0.9, outline=True)
    else:
        s.suit_mark(cx, sy - rh * 0.3, 2)
        regalia(s, cx, sy - rh - 1, rank, 6)
    return sy - rh


def bloomslime(s: Sprite, rank: int, f: float, rng: random.Random):
    """♥ Regenerate: leafy slime with a heart core."""
    W, H = s.w, s.h
    cx, ground = W / 2, s.ground
    s.ellipse(cx, ground, 17 * f + 3, 2.5, "shadow", outline=False, flat=0.5)
    rw, rh = 17 * f + 2, 15 * f + 1
    by = ground - rh
    s.ellipse(cx, by, rw, rh, "pale")
    s.rect(cx - rw * 0.95, by, cx + rw * 0.95, ground - 1, "pale", 0.45)  # flat bottom
    for dx in (-0.6, 0.1, 0.55):  # drips
        if rng.random() < 0.8:
            s.ellipse(cx + dx * rw, ground - 1, 2.2, 3, "pale", flat=0.5)
    s.ellipse(cx - rw * 0.4, by - rh * 0.45, 3 * f, 2.5 * f, "eye", outline=False, flat=1)  # shine
    s.eyes(cx, by - rh * 0.1, 5 * f, 1.5 + 0.4 * f)
    s.line([(cx - 3 * f, by + rh * 0.3), (cx, by + rh * 0.4), (cx + 3 * f, by + rh * 0.3)], 1, "ink")
    # sprout
    top = by - rh
    leaves = 1 + (rank >= 5) + (rank >= 8) + (rank >= 11)
    s.line([(cx, top + 2), (cx + 1, top - 5 * f)], 1, "deep", 0.4, outline=False)
    for i in range(leaves):
        sx = -1 if i % 2 == 0 else 1
        ly = top - 2 - i * 3 * f
        s.poly([(cx, ly), (cx + sx * (7 * f + 2), ly - 4 * f), (cx + sx * (3 * f + 1), ly - 7 * f)], "deep", 0.75)
    # heart bubbles (= rank marks) floating inside the slime
    anchors = [(cx + math.cos(a) * rw * r, by + math.sin(a) * rh * r * 0.9 + rh * 0.25)
               for r, n in ((0.55, 6), (0.25, 4)) for a in np.linspace(0.3, 2 * math.pi + 0.3, n, endpoint=False)]
    rng.shuffle(anchors)
    if rank <= 10:
        marks(s, anchors, rank, 1)
    else:
        s.suit_mark(cx, by + rh * 0.55, 2)
        if rank == 14:
            for sx in (-1, 1):
                s.ellipse(cx + sx * (rw + 2), ground - 4, 5, 4, "pale")
                s.pixel(cx + sx * (rw + 2), ground - 5, "accent", 0.9)
        else:
            regalia(s, cx, top - 6 * f, rank, 6 * f)
    return top - 7 * f


def gemling(s: Sprite, rank: int, f: float, rng: random.Random):
    """♦ Treasure: faceted crystal creature carrying gems."""
    W, H = s.w, s.h
    cx, ground = W / 2, s.ground
    s.ellipse(cx, ground, 14 * f + 3, 2.5, "shadow", outline=False, flat=0.5)
    bw, bh = 13 * f + 2, 26 * f + 2
    by = ground - bh * 0.5 - 3
    for lx in (-5 * f, 5 * f):  # legs
        s.rect(cx + lx - 2, ground - 7 * f, cx + lx + 2, ground, "deep", 0.5)
    for sx in (-1, 1):  # crystal arms
        s.poly([(cx + sx * bw * 0.8, by - bh * 0.1), (cx + sx * (bw + 6 * f), by + bh * 0.15), (cx + sx * bw * 0.8, by + bh * 0.25)], "gold", 0.7)
    top, mid, bot = (cx, by - bh * 0.5), by - bh * 0.1, (cx, by + bh * 0.5)
    s.poly([top, (cx - bw, mid), (cx, mid + 2)], "pale", 0.95, shade=False)          # facets
    s.poly([top, (cx + bw, mid), (cx, mid + 2)], "pale", 0.7, shade=False)
    s.poly([(cx - bw, mid), bot, (cx, mid + 2)], "gold", 0.55, shade=False)
    s.poly([(cx + bw, mid), bot, (cx, mid + 2)], "gold", 0.3, shade=False)
    s.eyes(cx, mid - 1, 4 * f, 1.3 + 0.3 * f)
    if rank >= 6 or rank == 14:  # shards on the head
        for sx, h in ((-1, 6), (1, 8), (0, 10)):
            x = cx + sx * bw * 0.45
            y = by - bh * 0.5 + abs(sx) * bh * 0.18
            s.poly([(x - 2, y + 3), (x + 2, y + 3), (x, y - h * f)], "pale", 0.9)
    anchors = [(cx + dx * bw, mid + dy * bh) for dx, dy in
               ((-0.45, 0.12), (0.45, 0.12), (0, 0.22), (-0.25, 0.3), (0.25, 0.3), (0, 0.4),
                (-0.5, -0.12), (0.5, -0.12), (-0.25, -0.25), (0.25, -0.25))]
    if rank <= 10:
        marks(s, anchors, rank, 1)
    else:
        s.suit_mark(cx, mid + bh * 0.25, 2)
        if rank == 14:
            for sx in (-1, 1):
                s.ellipse(cx + sx * (bw + 7), ground - 3, 3, 2.5, "gold")  # coin piles
                s.ellipse(cx + sx * (bw + 7), ground - 6, 3, 2.5, "gold")
        else:
            regalia(s, cx, by - bh * 0.5 - 2, rank, 6 * f)
    return by - bh * 0.5


FAMILY = {"spades": prowler, "clubs": shellback, "hearts": bloomslime, "diamonds": gemling}


GROUND_FRAC = 0.8  # ground line position inside the portrait
_FIT: dict = {}


def _draw(suit, rank, f, w, h, sx=1.0, sy=1.0, ground=None):
    s = Sprite(w, h, suit)
    s.ground = round(h * GROUND_FRAC) if ground is None else ground
    s.sx, s.sy = sx, sy
    FAMILY[suit](s, rank, f, random.Random(f"{suit}-{rank}"))
    return s


MAX_STRETCH = 1.3  # vertical stretch allowed relative to horizontal


def fit(suit: str, rank: int, w: int, h: int) -> tuple:
    """(sx, sy) that make this card's creature fill the frame (2 px margin, shadow ignored)."""
    g = round(h * GROUND_FRAC)
    s = _draw(suit, rank, 1.0, w * 3, g + h, ground=g + h // 2)  # roomy canvas, same scale
    body = (s.mat != "") & (s.mat != "shadow")
    cols = np.where(body.any(0))[0]
    rows = np.where(body.any(1))[0]
    bw = cols.max() - cols.min() + 3
    bh = s.ground - rows.min() + 2
    kx = (w - 4) / bw
    ky = min((g - 3) / bh, kx * MAX_STRETCH)
    return kx, ky


def size_for(rank: int) -> float:
    """Fraction of the frame a card's creature fills: number cards grow with rank."""
    if rank >= 10:
        return 1.0
    return 0.72 + 0.035 * (rank - 2)


def monster_card(suit: str, rank: int) -> Image.Image:
    card_rank = 1 if rank == 14 else rank
    card = card_base(suit, card_rank)
    x0, y0, x1, y1 = card_base.inner
    w, h = x1 - x0 + 1, y1 - y0 + 1
    # dithered ground band below the horizon
    a = np.array(card)
    gy = y0 + round(h * GROUND_FRAC)
    for y in range(gy - 1, y1 + 1):
        for x in range(x0, x1 + 1):
            if y == gy - 1 or (x + y) % 2 == 0 or y > gy + 8:
                a[y, x] = TAN
    card = Image.fromarray(a, "RGBA")
    kx, ky = fit(suit, rank, w, h)
    k = size_for(rank)
    s = _draw(suit, rank, 1.0, w, h, kx * k, ky * k)
    return paste_sprite(card, s.render(), card_base.inner)


# ---- Bosses ---------------------------------------------------------------------------------------
def boss_frame(suit: str, label: str, corner_rank: int | None) -> tuple[Image.Image, tuple]:
    blank = Image.open(CARDS / "card-blank.png").convert("RGBA")
    arr = np.array(blank)
    acc = SUIT_ACCENT[suit]
    x0, y0, x1, y1 = 6, 7, 89, 122
    arr[y0:y1 + 1, x0:x1 + 1] = OCHRE
    arr[y0 + 1:y1, x0 + 1:x1] = acc[0]
    arr[y0 + 2:y1 - 1, x0 + 2:x1 - 1] = OCHRE
    arr[y0 + 3:y1 - 2, x0 + 3:x1 - 2] = CREAM
    # dithered backdrop glow
    for y in range(y0 + 3, y1 - 2):
        for x in range(x0 + 3, x1 - 2):
            if (y - y0) > 60 and (x + y) % 2 == 0 and (y - y0) > 60 + (abs(x - 48) // 2):
                arr[y, x] = TAN
    card = Image.fromarray(arr, "RGBA")
    # name banner
    d = ImageDraw.Draw(card)
    font = ImageFont.truetype(str(FONT), 10)
    bx0, by0, bx1, by1 = 4, 124, 91, 137
    d.rectangle([bx0, by0, bx1, by1], fill=DARK)
    d.rectangle([bx0 + 1, by0 + 1, bx1 - 1, by1 - 1], fill=acc[0])
    txt = Image.new("L", card.size, 0)
    ImageDraw.Draw(txt).text((48, by0 + 7), label, font=font, fill=255, anchor="mm")
    t = np.array(txt) > 110
    a = np.array(card)
    a[t] = CREAM
    card = Image.fromarray(a, "RGBA")
    if corner_rank:
        rk = np.array(Image.open(CARDS / f"card-{suit}-{corner_rank}.png").convert("RGBA"))
        bl = np.array(blank)
        a = np.array(card)
        region = (slice(7, 42), slice(0, 19))
        mask = (rk[region] != bl[region]).any(-1)
        sub = a[region]
        sub[mask] = rk[region][mask]
        card = Image.fromarray(a, "RGBA")
    return card, (x0 + 3, y0 + 3, x1 - 3, y1 - 3)


def boss_king(card_box) -> Image.Image:
    x0, y0, x1, y1 = card_box
    s = Sprite(x1 - x0 + 1, y1 - y0 + 1, "spades")
    cx, f = s.w / 2 + 4, 1.45
    s.ellipse(cx - 2, s.h - 14, 26, 9, "shadow", outline=False, flat=0.5)
    # mane ring behind the head
    hy = s.h * 0.4
    for a in np.linspace(0, 2 * math.pi, 14, endpoint=False):
        s.ellipse(cx - 2 + math.cos(a) * 15, hy + math.sin(a) * 14, 7, 7, "deep")
    top = prowler(s, 13, f, random.Random("king"))
    for i in range(6):  # spikes
        a = math.pi * (1.1 + 0.8 * i / 5)
        x, y = cx - 2 + math.cos(a) * 21, hy + math.sin(a) * 20
        s.poly([(x - 2, y + 2), (x + 2, y + 2), (x + math.cos(a) * 5, y + math.sin(a) * 5)], "accent", 0.8, outline=False)
    return s.render()


def boss_witch(card_box) -> Image.Image:
    x0, y0, x1, y1 = card_box
    s = Sprite(x1 - x0 + 1, y1 - y0 + 1, "hearts")
    cx, ground = s.w / 2, s.h - 6
    s.ellipse(cx, ground, 26, 3, "shadow", outline=False, flat=0.5)
    s.poly([(cx - 22, ground), (cx - 8, 46), (cx + 8, 46), (cx + 22, ground)], "deep", 0.55)  # robe
    s.poly([(cx - 6, 48), (cx + 6, 48), (cx + 3, ground - 2), (cx - 3, ground - 2)], "accent", 0.6)  # sash
    for i in range(4):
        s.suit_mark(cx, 54 + i * 9, 1, "pale")
    s.ellipse(cx, 50, 11, 5, "deep")  # shoulders / collar
    s.poly([(cx - 13, 38), (cx - 3, 48), (cx - 14, 50)], "pale", 0.8)  # collar spikes
    s.poly([(cx + 13, 38), (cx + 3, 48), (cx + 14, 50)], "pale", 0.6)
    s.ellipse(cx, 34, 10, 7, "deep")  # hair
    s.ellipse(cx, 36, 7, 8, "pale")  # face
    s.eyes(cx, 35, 3.2, 1.3, angry=True)
    s.line([(cx - 2, 41), (cx + 2, 41)], 1, "accent")
    s.ellipse(cx - 9, 42, 3, 9, "deep")
    s.ellipse(cx + 9, 42, 3, 9, "deep")
    s.poly([(cx - 17, 28), (cx + 17, 28), (cx + 10, 24), (cx - 10, 24)], "deep", 0.5)  # hat brim
    s.poly([(cx - 9, 25), (cx + 8, 25), (cx + 7, 10), (cx + 14, 1)], "deep", 0.55)  # hat cone
    s.rect(cx - 9, 21, cx + 8, 24, "accent", 0.6)
    regalia(s, cx - 1, 20, 12, 6)
    # staff with heart orb
    sx = cx + 20
    s.line([(sx, ground - 2), (sx - 2, 30)], 2, "gold", 0.6, outline=True)
    s.ellipse(sx - 2, 26, 5, 5, "accent")
    s.suit_mark(sx - 2, 26, 2, "pale")
    for k in range(3):  # sparkles
        s.pixel(sx - 9 + k * 6, 16 + (k % 2) * 4, "accent", 0.9)
    return s.render()


def boss_joker(card_box) -> Image.Image:
    x0, y0, x1, y1 = card_box
    s = Sprite(x1 - x0 + 1, y1 - y0 + 1, "spades")
    cx, ground = s.w / 2, s.h - 6
    s.ellipse(cx, ground, 24, 3, "shadow", outline=False, flat=0.5)
    s.poly([(cx - 16, ground), (cx - 9, 58), (cx + 9, 58), (cx + 16, ground)], "accent", 0.6)  # body
    s.poly([(cx, 58), (cx + 9, 58), (cx + 16, ground), (cx, ground)], "other", 0.6)  # harlequin split
    for i in range(3):
        s.suit_mark(cx - 6, 66 + i * 9, 1, "pale")
    # ruff collar
    for a in np.linspace(0, math.pi, 8):
        s.ellipse(cx + math.cos(a) * 15, 56 + math.sin(a) * 2, 4, 3.5, "pale")
    s.ellipse(cx, 42, 13, 13, "pale")  # head
    s.eyes(cx, 39, 5, 1.8, angry=True)
    s.poly([(cx - 9, 46), (cx + 9, 46), (cx + 5, 51), (cx - 5, 51)], "ink", 0.2, outline=False)  # grin
    for tx in range(-7, 8, 3):
        s.rect(cx + tx, 46, cx + tx + 1, 47, "eye", 1.0, outline=False)
    s.ellipse(cx - 8, 44, 2, 1.5, "other", outline=False, flat=0.9)  # cheek
    s.ellipse(cx + 8, 44, 2, 1.5, "accent", outline=False, flat=0.9)
    # three-pronged jester hat
    base_y = 31
    s.poly([(cx - 13, base_y), (cx + 13, base_y), (cx + 10, base_y - 5), (cx - 10, base_y - 5)], "gold", 0.6)
    prongs = [(-1, "accent", (-26, 12)), (0, "other", (2, 0)), (1, "accent", (26, 12))]
    for k, mat, (tx, ty) in prongs:
        s.poly([(cx + k * 9 - 6, base_y - 4), (cx + k * 9 + 6, base_y - 4), (cx + tx, ty + 4)], mat, 0.65)
        s.ellipse(cx + tx, ty + 3, 3, 3, "gold")
    return s.render()


def make_bosses():
    out = OUT / "bosses"
    out.mkdir(parents=True, exist_ok=True)
    for name, suit, label, rank, fn in (
        ("boss-king-of-beasts", "spades", "KING OF BEASTS", 13, boss_king),
        ("boss-witch-queen", "hearts", "WITCH QUEEN", 12, boss_witch),
        ("boss-joker", "spades", "THE JOKER", None, boss_joker),
    ):
        card, box = boss_frame(suit, label, rank)
        spr = fn(box)
        card.alpha_composite(spr, (box[0], box[1]))
        card.save(out / f"{name}.png")
        yield out / f"{name}.png"


# ---- Trait icons (16×16, hand-drawn) ------------------------------------------------------------
TRAIT_ICONS = {
    # . clear  d DARK  b BROWN  o OCHRE  t TAN  c CREAM  n NAVY  i INDIGO  r RED  e ORANGE
    "fierce": [
        "................",
        "..d......d......",
        ".dcd....dcd.....",
        ".dcd...dccd..d..",
        "..dcd..dcd..dcd.",
        "..dcd.dccd..dcd.",
        "...dcddcd..dccd.",
        "...dccdcd..dcd..",
        "....dcdcd.dccd..",
        "....dccdd.dcd...",
        ".....dcdd.dcd...",
        ".....dccddccd...",
        "......dccdcd....",
        "......ddddd.....",
        "................",
        "................",
    ],
    "armored": [
        "................",
        "...dddddddddd...",
        "..dttttottoood..",
        "..dtcciiiiitod..",
        "..dtcinnnnniod..",
        "..dtcinnnnniod..",
        "..dtoinnnnniod..",
        "..dtoinnnnniod..",
        "...dtoinnnnod...",
        "...dtooiinood...",
        "....dtooonod....",
        ".....dtoood.....",
        "......dtod......",
        ".......dd.......",
        "................",
        "................",
    ],
    "regenerate": [
        "................",
        "......dd........",
        ".....dbbd.dd....",
        "....dbtbddod....",
        "....dbbbdood....",
        "..dd.dbd.dd.dd..",
        ".deedddddddrrd..",
        "deeeeedddrrrrrd.",
        "deeeeeeerrrrrrd.",
        "deeceeeerrrrrrd.",
        ".deeeeerrrrrrd..",
        "..deeeerrrrrd...",
        "...deeerrrrd....",
        "....deerrrd.....",
        ".....dddd.......",
        "................",
    ],
    "treasure": [
        "................",
        ".....dddddd.....",
        "...ddttttttdd...",
        "..dtcttooootod..",
        "..dcttddddtood..",
        ".dtctdoooodtood.",
        ".dtttdoddddtood.",
        ".dtotddoooddtod.",
        ".dtotdddddotood.",
        ".dtootdooootood.",
        "..dootddddtood..",
        "..doootttttood..",
        "...ddoooooodd...",
        ".....dddddd.....",
        "................",
        "................",
    ],
}
ICON_COLORS = {".": CLEAR, "d": DARK, "b": BROWN, "o": OCHRE, "t": TAN, "c": CREAM,
               "n": NAVY, "i": INDIGO, "r": RED, "e": ORANGE}


def make_traits():
    out = OUT / "traits"
    out.mkdir(parents=True, exist_ok=True)
    for name, rows in TRAIT_ICONS.items():
        assert len(rows) == 16 and all(len(r) == 16 for r in rows), name
        img = Image.new("RGBA", (16, 16))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                img.putpixel((x, y), ICON_COLORS[ch])
        img.save(out / f"trait-{name}.png")
        yield out / f"trait-{name}.png"


# ---- Overlays ---------------------------------------------------------------------------------------
def card_mask() -> np.ndarray:
    return np.array(Image.open(CARDS / "card-blank.png").convert("RGBA"))[..., 3] > 0


def make_overlays():
    out = OUT / "overlays"
    out.mkdir(parents=True, exist_ok=True)
    W, H = 96, 144
    # Armor broken: jagged cracks across the portrait + a split shield badge.
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    rng = random.Random("cracks")
    for start in ((30, 22), (70, 40), (24, 96)):
        x, y = start
        pts = [(x, y)]
        for _ in range(7):
            x += rng.randint(-5, 6)
            y += rng.randint(5, 9)
            pts.append((x, y))
        d.line(pts, fill=DARK, width=1)
        d.line([(p[0] + 1, p[1]) for p in pts], fill=CREAM, width=1)
    shield = TRAIT_ICONS["armored"]
    for yy, row in enumerate(shield):
        for xx, ch in enumerate(row):
            if ch != "." and not (7 <= xx <= 8 and ch != "d"):
                img.putpixel((76 + xx - (1 if xx < 8 else -1), 4 + yy), ICON_COLORS[ch])
    for yy in range(4, 18):  # crack through the badge
        img.putpixel((84 + (yy % 3) - 1, 4 + yy - 3 if yy > 6 else yy), DARK)
    img.save(out / "overlay-armor-broken.png")
    yield out / "overlay-armor-broken.png"

    # Cursed: dithered dark veil inside the card, chain links across, a skull-like mark.
    img = Image.new("RGBA", (W, H))
    a = np.array(img)
    m = card_mask()
    ys, xs = np.mgrid[0:H, 0:W]
    veil = m & (((xs + ys) % 2 == 0) | ((ys % 4 == 0) & (xs % 4 == 0)))
    a[veil] = (NAVY[0], NAVY[1], NAVY[2], 150)
    img = Image.fromarray(a, "RGBA")
    d = ImageDraw.Draw(img)
    for i in range(-1, 9):
        cx, cy = 8 + i * 11, 30 + i * 11
        d.ellipse([cx - 5, cy - 3, cx + 5, cy + 3], outline=DARK, width=2)
        d.ellipse([cx - 4, cy - 2, cx + 4, cy + 2], outline=UMBER, width=1)
    d.ellipse([40, 60, 56, 74], fill=CREAM, outline=DARK)
    d.rectangle([44, 72, 52, 78], fill=CREAM, outline=DARK)
    d.rectangle([43, 64, 46, 67], fill=DARK)
    d.rectangle([50, 64, 53, 67], fill=DARK)
    d.line([(46, 76), (50, 76)], fill=DARK)
    img.save(out / "overlay-cursed.png")
    yield out / "overlay-cursed.png"

    # Elite: gold double frame with corner gems, inside the card edge.
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, W - 3, H - 3], outline=DARK)
    d.rectangle([3, 3, W - 4, H - 4], outline=OCHRE)
    d.rectangle([4, 4, W - 5, H - 5], outline=TAN)
    d.rectangle([5, 5, W - 6, H - 6], outline=DARK)
    for (gx, gy) in ((5, 5), (W - 6, 5), (5, H - 6), (W - 6, H - 6), (W // 2, 4), (W // 2, H - 5)):
        d.polygon([(gx, gy - 4), (gx + 4, gy), (gx, gy + 4), (gx - 4, gy)], fill=RED, outline=DARK)
        d.point((gx - 1, gy - 1), fill=ORANGE)
    a = np.array(img)
    a[~card_mask()] = CLEAR
    Image.fromarray(a, "RGBA").save(out / "overlay-elite.png")
    yield out / "overlay-elite.png"


def make_cards():
    out = OUT / "cards"
    out.mkdir(parents=True, exist_ok=True)
    for suit in SUITS:
        for rank in list(range(2, 14)) + [14]:
            fname = out / f"monster-{suit}-{1 if rank == 14 else rank}.png"
            monster_card(suit, rank).save(fname)
            yield fname


def preview(paths, dest, cols=13, scale=2):
    imgs = [Image.open(p).convert("RGBA") for p in paths]
    cw = max(i.width for i in imgs) + 4
    ch = max(i.height for i in imgs) + 4
    rows = math.ceil(len(imgs) / cols)
    sheet = Image.new("RGBA", (cw * min(cols, len(imgs)), ch * rows), (52, 70, 58, 255))
    for k, im in enumerate(imgs):
        sheet.alpha_composite(im, ((k % cols) * cw + 2, (k // cols) * ch + 2))
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST)
    dest.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(dest)
    return dest


# ---- Rule cards (KAN-032) ------------------------------------------------------------------------
RULE_W, RULE_H = 144, 216  # 1.5x a playing card; text is drawn on top in-game with the pixel font
RULE_TITLE_BOX = (8, 8, 135, 25)  # banner the game writes the title into
RULE_TEXT_BOX = (10, 30, 133, 186)  # area the game writes the rules into


def stretch_card(w: int, h: int) -> np.ndarray:
    """9-slice the real blank card so edges, stripes and the shaded foot match the deck exactly."""
    b = np.array(Image.open(CARDS / "card-blank.png").convert("RGBA"))
    top, bottom, side = 12, 44, 6
    rows = list(range(top)) + [60] * (h - top - bottom) + list(range(144 - bottom, 144))
    cols = list(range(side)) + [48] * (w - 2 * side) + list(range(96 - side, 96))
    return b[np.ix_(rows, cols)]


def rule_card(suit: str) -> Image.Image:
    arr = stretch_card(RULE_W, RULE_H)
    acc = SUIT_ACCENT[suit]
    # title banner, same construction as the boss name plates
    x0, y0, x1, y1 = RULE_TITLE_BOX
    arr[y0:y1 + 1, x0:x1 + 1] = DARK
    arr[y0 + 1:y1, x0 + 1:x1] = acc[0]
    arr[y1 - 1, x0 + 1:x1] = acc[1]
    # thin ochre rule under the banner and above the foot
    arr[y1 + 3, x0 + 6:x1 - 5] = OCHRE
    arr[RULE_TEXT_BOX[3] + 2, x0 + 6:x1 - 5] = OCHRE
    # corner pips cut from the Ace of the suit (bottom-right one rotated, like the deck)
    ace = np.array(Image.open(CARDS / f"card-{suit}-1.png").convert("RGBA"))
    blank = np.array(Image.open(CARDS / "card-blank.png").convert("RGBA"))
    region = (slice(21, 37), slice(1, 17))  # rows 8-19 are the "A", 21-36 the pip
    pip = ace[region]
    mask = (ace[region] != blank[region]).any(-1)
    py, px = RULE_H - 24, RULE_W - 20
    sub = arr[py:py + 16, px:px + 16]
    sub[np.flipud(np.fliplr(mask))] = np.flipud(np.fliplr(pip))[np.flipud(np.fliplr(mask))]
    sub = arr[RULE_H - 24:RULE_H - 8, 4:20]
    sub[mask] = pip[mask]
    return Image.fromarray(arr, "RGBA")


def make_rules():
    out = ROOT / "Assets" / "Rules"
    out.mkdir(parents=True, exist_ok=True)
    paths = []
    for suit in SUITS:
        p = out / f"rule-card-{suit}.png"
        rule_card(suit).save(p)
        paths.append(p)
    return paths


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--only", choices=["bosses", "traits", "overlays", "cards", "rules"])
    ap.add_argument("--preview-dir", default=str(ROOT / "build"))
    args = ap.parse_args()
    groups = {"bosses": make_bosses, "traits": make_traits, "overlays": make_overlays, "cards": make_cards,
              "rules": make_rules}
    for name, fn in groups.items():
        if args.only and args.only != name:
            continue
        paths = list(fn())
        print(f"{name}: {len(paths)} files")
        if args.preview:
            scale = 6 if name == "traits" else 2
            print("  preview:", preview(paths, pathlib.Path(args.preview_dir) / f"preview_{name}.png", scale=scale))


if __name__ == "__main__":
    main()
