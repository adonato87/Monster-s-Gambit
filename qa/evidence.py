#!/usr/bin/env python3
"""Visual QA evidence: a screenshot with a red box around the problem, and a close-up crop.

    python3 qa/evidence.py SHOT.png "x,y,w,h" OUT_PREFIX [--pad 40] [--zoom 2]

The rect is in the game's 1280x720 design space (as findings.json logs it); it is mapped to the
screenshot's pixels (canvas_items stretch, aspect keep: uniform scale plus letterbox bars).
Writes OUT_PREFIX-full.png (scaled to 1280 wide) and OUT_PREFIX-closeup.png.
"""
import sys

from PIL import Image, ImageDraw


def to_pixels(rect, size):
    w, h = size
    s = min(w / 1280, h / 720)
    ox, oy = (w - 1280 * s) / 2, (h - 720 * s) / 2
    x, y, rw, rh = rect
    return (ox + x * s, oy + y * s, ox + (x + rw) * s, oy + (y + rh) * s), s


def main():
    shot, rect, out = sys.argv[1], [float(v) for v in sys.argv[2].split(",")], sys.argv[3]
    pad = int(sys.argv[sys.argv.index("--pad") + 1]) if "--pad" in sys.argv else 40
    zoom = float(sys.argv[sys.argv.index("--zoom") + 1]) if "--zoom" in sys.argv else 2
    im = Image.open(shot).convert("RGB")
    (x0, y0, x1, y1), s = to_pixels(rect, im.size)
    line = max(2, round(3 * s))
    full = im.copy()
    ImageDraw.Draw(full).rectangle([x0 - 4 * s, y0 - 4 * s, x1 + 4 * s, y1 + 4 * s], outline=(255, 0, 0), width=line)
    full.thumbnail((1280, 1280))
    full.save(out + "-full.png")
    p = pad * s
    box = (max(0, int(x0 - p)), max(0, int(y0 - p)), min(im.width, int(x1 + p)), min(im.height, int(y1 + p)))
    crop = im.crop(box)
    d = ImageDraw.Draw(crop)
    d.rectangle([x0 - box[0] - 4 * s, y0 - box[1] - 4 * s, x1 - box[0] + 4 * s, y1 - box[1] + 4 * s], outline=(255, 0, 0), width=line)
    k = zoom / s
    crop = crop.resize((int(crop.width * k), int(crop.height * k)), Image.NEAREST)
    crop.save(out + "-closeup.png")


if __name__ == "__main__":
    main()
