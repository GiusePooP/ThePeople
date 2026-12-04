#!/usr/bin/env python3
"""Icone a pixel (32x32) per gli strumenti di Costruisci e le varianti.
   python3 tools/genera_icone.py  ->  assets/icone/*.png"""
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icone")
N = 32
INK = (24, 30, 52, 255)
WALL = (214, 204, 184, 255)
WALL2 = (170, 158, 136, 255)
WOOD = (150, 96, 52, 255)
WOOD2 = (110, 68, 34, 255)
GLASS = (150, 206, 236, 255)
GOLD = (240, 200, 80, 255)


def new():
    return Image.new("RGBA", (N, N), (0, 0, 0, 0))


def save(im, name):
    im.save(os.path.join(OUT, name + ".png"))


def bricks(d, x0, y0, x1, y1):
    d.rectangle([x0, y0, x1, y1], fill=WALL, outline=INK)
    for i, y in enumerate(range(y0 + 4, y1, 4)):
        d.line([x0 + 1, y, x1 - 1, y], fill=WALL2)
        off = 0 if i % 2 else 4
        for x in range(x0 + off + 4, x1, 8):
            d.line([x, y - 3, x, y - 1], fill=WALL2)


def door(d, x0, y0, x1, y1, kind):
    d.rectangle([x0 - 1, y0 - 1, x1 + 1, y1], fill=WOOD2)
    if kind == "doppia":
        mid = (x0 + x1) // 2
        d.rectangle([x0, y0, mid, y1], fill=WOOD, outline=INK)
        d.rectangle([mid + 1, y0, x1, y1], fill=WOOD, outline=INK)
        d.point([mid - 2, (y0 + y1) // 2], fill=GOLD)
        d.point([mid + 3, (y0 + y1) // 2], fill=GOLD)
        return
    d.rectangle([x0, y0, x1, y1], fill=WOOD, outline=INK)
    if kind == "vetri":
        for gy in (y0 + 2, y0 + 7):
            d.rectangle([x0 + 2, gy, x1 - 2, gy + 3], fill=GLASS)
    elif kind == "rustica":
        for x in range(x0 + 2, x1, 3):
            d.line([x, y0 + 1, x, y1 - 1], fill=WOOD2)
        d.line([x0 + 1, y0 + 4, x1 - 1, y0 + 4], fill=INK)
        d.line([x0 + 1, y1 - 4, x1 - 1, y1 - 4], fill=INK)
    else:
        d.rectangle([x0 + 2, y0 + 2, x1 - 2, (y0 + y1) // 2 - 1], outline=WOOD2)
        d.rectangle([x0 + 2, (y0 + y1) // 2 + 1, x1 - 2, y1 - 2], outline=WOOD2)
    d.point([x1 - 2, (y0 + y1) // 2], fill=GOLD)


def window(d, x0, y0, x1, y1, kind):
    d.rectangle([x0, y0, x1, y1], fill=GLASS, outline=INK)
    d.line([(x0 + x1) // 2, y0, (x0 + x1) // 2, y1], fill=INK)
    d.line([x0, (y0 + y1) // 2, x1, (y0 + y1) // 2], fill=INK)
    d.rectangle([x0 - 1, y1 + 1, x1 + 1, y1 + 2], fill=WALL2)
    if kind == "persiane":
        w = (x1 - x0) // 2
        for sx in (x0 - w - 1, x1 + 2):
            d.rectangle([sx, y0, sx + w - 1, y1], fill=(70, 120, 80, 255), outline=INK)
            for y in range(y0 + 2, y1, 2):
                d.line([sx + 1, y, sx + w - 2, y], fill=(50, 90, 60, 255))


def main():
    os.makedirs(OUT, exist_ok=True)
    # strumenti
    im = new(); d = ImageDraw.Draw(im); bricks(d, 3, 6, 28, 27); save(im, "muro")
    im = new(); d = ImageDraw.Draw(im); bricks(d, 2, 4, 29, 29); door(d, 10, 9, 21, 29, "legno"); save(im, "porta")
    im = new(); d = ImageDraw.Draw(im); bricks(d, 2, 4, 29, 29); window(d, 9, 9, 22, 20, ""); save(im, "finestra")
    im = new(); d = ImageDraw.Draw(im)
    for i in range(4):
        for j in range(4):
            c = (196, 150, 96, 255) if (i + j) % 2 == 0 else (160, 116, 70, 255)
            d.polygon([(16 + (i - j) * 4, 8 + (i + j) * 3), (20 + (i - j) * 4, 11 + (i + j) * 3), (16 + (i - j) * 4, 14 + (i + j) * 3), (12 + (i - j) * 4, 11 + (i + j) * 3)], fill=c)
    save(im, "pavimento")
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([6, 4, 24, 12], fill=(220, 90, 70, 255), outline=INK)
    d.rectangle([14, 12, 17, 16], fill=(180, 180, 180, 255), outline=INK)
    d.rectangle([14, 16, 17, 28], fill=WOOD, outline=INK)
    d.rectangle([7, 12, 12, 15], fill=(220, 90, 70, 255))
    save(im, "pittura")
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([9, 20, 22, 28], fill=(170, 90, 50, 255), outline=INK)
    d.ellipse([7, 4, 24, 20], fill=(80, 160, 70, 255), outline=INK)
    d.line([16, 12, 16, 20], fill=(60, 110, 40, 255))
    save(im, "giardino")
    for name, kind in (("tetto_due", 0), ("tetto_padiglione", 1), ("tetto_piano", 2)):
        im = new(); d = ImageDraw.Draw(im)
        d.rectangle([6, 17, 25, 28], fill=WALL, outline=INK)
        if kind == 0:
            d.polygon([(3, 18), (16, 5), (28, 18)], fill=(170, 60, 50, 255), outline=INK)
        elif kind == 1:
            d.polygon([(3, 18), (11, 7), (21, 7), (28, 18)], fill=(170, 60, 50, 255), outline=INK)
        else:
            d.rectangle([4, 13, 27, 17], fill=(120, 120, 120, 255), outline=INK)
        save(im, name)
    im = new(); d = ImageDraw.Draw(im)
    for k in range(5):
        d.rectangle([5 + k * 5, 24 - k * 4, 27, 27 - k * 4], fill=WOOD if k % 2 else WOOD2, outline=INK)
    save(im, "scale")
    for name, up in (("piano_su", True), ("piano_giu", False)):
        im = new(); d = ImageDraw.Draw(im)
        for k in range(3):
            y = 8 + k * 7
            d.polygon([(4, y + 3), (16, y - 2), (28, y + 3), (16, y + 8)], fill=(200, 200, 210, 255) if (k == 0) == up else (110, 110, 130, 255), outline=INK)
        d.polygon([(26, 4 if up else 28), (21, 10 if up else 22), (31, 10 if up else 22)], fill=GOLD, outline=INK)
        save(im, name)
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([4, 4, 27, 27], fill=(60, 50, 40, 255), outline=INK)
    d.rectangle([4, 4, 27, 10], fill=(90, 160, 70, 255))
    d.line([10, 14, 10, 24], fill=WOOD); d.line([22, 14, 22, 24], fill=WOOD)
    save(im, "scantinato")
    # varianti di porte e finestre
    for i, k in enumerate(["legno", "vetri", "doppia", "rustica"]):
        im = new(); d = ImageDraw.Draw(im); bricks(d, 2, 3, 29, 29); door(d, 9 if k != "doppia" else 7, 7, 22 if k != "doppia" else 24, 29, k); save(im, "porta_%d" % i)
    for i, (k, box) in enumerate([("piccola", (11, 10, 20, 19)), ("grande", (6, 8, 25, 21)), ("alta", (12, 5, 19, 25)), ("persiane", (12, 9, 19, 19))]):
        im = new(); d = ImageDraw.Draw(im); bricks(d, 2, 3, 29, 29); window(d, *box, k); save(im, "finestra_%d" % i)
    print("icone:", len(os.listdir(OUT)))


if __name__ == "__main__":
    main()
