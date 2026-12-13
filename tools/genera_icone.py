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
    # terreno: quadranti di prato, terra, ghiaia e sabbia, con un pennello
    im = new(); d = ImageDraw.Draw(im)
    cols = [(80, 160, 70, 255), (120, 84, 48, 255), (150, 148, 140, 255), (214, 190, 128, 255)]
    for i in range(4):
        for j in range(4):
            c = cols[(i * 3 + j * 2 + (i * j) % 3) % 4]
            d.polygon([(16 + (i - j) * 4, 10 + (i + j) * 3), (20 + (i - j) * 4, 13 + (i + j) * 3), (16 + (i - j) * 4, 16 + (i + j) * 3), (12 + (i - j) * 4, 13 + (i + j) * 3)], fill=c)
    d.line([20, 10, 27, 2], fill=WOOD2, width=2)
    d.polygon([(17, 10), (21, 8), (22, 12), (18, 14)], fill=(120, 84, 48, 255), outline=INK)
    save(im, "terreno")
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
    ui_icons()
    print("icone:", len(os.listdir(OUT)))


WHITE = (236, 242, 255, 255)
GREEN = (80, 200, 100, 255)
RED = (220, 80, 70, 255)
SKIN = (232, 190, 150, 255)
BLUE = (90, 140, 230, 255)


def arc_arrow(d, left):
    """Freccia curva per ruotare la visuale."""
    d.arc([5, 6, 27, 28], 200 if left else 220, 340 if left else 360, fill=WHITE, width=3)
    if left:
        d.polygon([(3, 12), (11, 12), (6, 19)], fill=WHITE, outline=INK)
    else:
        d.polygon([(29, 12), (21, 12), (26, 19)], fill=WHITE, outline=INK)


def ui_icons():
    """Icone del pannello di gioco (modalità, telecamera, schede)."""
    # modalità
    # la casetta (per "Continua" sul quartiere)
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(4, 15), (16, 4), (28, 15)], fill=(200, 70, 60, 255), outline=INK)
    d.rectangle([7, 15, 25, 28], fill=WALL, outline=INK)
    d.rectangle([13, 19, 19, 28], fill=WOOD, outline=INK)
    save(im, "casa")
    # Vivi: l'avatar generico, come un profilo senza foto
    im = new(); d = ImageDraw.Draw(im)
    d.ellipse([2, 2, 29, 29], fill=(205, 214, 228, 255), outline=INK)
    d.ellipse([11, 7, 21, 17], fill=(120, 132, 152, 255))
    d.chord([6, 17, 26, 37], 180, 360, fill=(120, 132, 152, 255))
    d.ellipse([2, 2, 29, 29], outline=INK)
    save(im, "modo_vivi")
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([6, 11, 26, 28], fill=(90, 170, 90, 255), outline=INK)
    d.arc([10, 3, 22, 17], 180, 360, fill=INK, width=2)
    d.text((12, 14), "$", fill=GOLD)
    save(im, "modo_compra")
    # Costruisci: una casetta con la gru che le cala sopra il tetto
    im = new(); d = ImageDraw.Draw(im)
    YEL = (244, 188, 40, 255)
    YEL2 = (196, 140, 20, 255)
    d.rectangle([22, 5, 25, 29], fill=YEL, outline=INK)                 # torre
    for y in range(8, 29, 4):
        d.line([23, y, 24, y + 3], fill=YEL2)
    d.rectangle([3, 3, 30, 6], fill=YEL, outline=INK)                   # braccio
    for x in range(6, 22, 4):
        d.line([x, 4, x + 2, 5], fill=YEL2)
    d.rectangle([26, 7, 30, 10], fill=(110, 110, 120, 255), outline=INK)  # contrappeso
    d.line([23, 1, 23, 3], fill=INK); d.line([18, 1, 28, 1], fill=INK)  # tiranti
    d.line([8, 7, 8, 12], fill=INK)                                     # cavo e gancio
    d.rectangle([6, 12, 10, 14], fill=(170, 60, 50, 255), outline=INK)
    d.rectangle([3, 21, 18, 29], fill=WALL, outline=INK)                # casetta
    d.polygon([(1, 22), (10, 15), (20, 22)], fill=(200, 70, 60, 255), outline=INK)
    d.rectangle([9, 24, 12, 29], fill=WOOD, outline=INK)
    d.rectangle([14, 23, 16, 25], fill=GLASS)
    save(im, "modo_costruisci")
    im = new(); d = ImageDraw.Draw(im)
    for y in (8, 15, 22):
        d.rectangle([6, y, 26, y + 3], fill=WHITE, outline=INK)
    save(im, "menu")
    # telecamera
    for name, plus in (("zoom_piu", True), ("zoom_meno", False)):
        im = new(); d = ImageDraw.Draw(im)
        d.ellipse([4, 4, 22, 22], fill=GLASS, outline=INK, width=2)
        d.line([20, 20, 28, 28], fill=INK, width=4)
        d.line([8, 13, 18, 13], fill=INK, width=2)
        if plus:
            d.line([13, 8, 13, 18], fill=INK, width=2)
        save(im, name)
    for name, left in (("ruota_sx", True), ("ruota_dx", False)):
        im = new(); d = ImageDraw.Draw(im); arc_arrow(d, left); save(im, name)
    im = new(); d = ImageDraw.Draw(im)
    bricks(d, 3, 6, 28, 27)
    d.rectangle([3, 6, 28, 15], fill=(0, 0, 0, 0))
    d.line([3, 15, 28, 15], fill=INK)
    d.line([3, 6, 28, 6], fill=WALL2)
    save(im, "muri")
    # schede del Sim
    im = new(); d = ImageDraw.Draw(im)
    d.ellipse([4, 4, 28, 28], fill=(250, 210, 80, 255), outline=INK, width=2)
    d.rectangle([11, 11, 13, 14], fill=INK); d.rectangle([19, 11, 21, 14], fill=INK)
    d.arc([10, 12, 22, 23], 20, 160, fill=INK, width=2)
    save(im, "scheda_bisogni")
    im = new(); d = ImageDraw.Draw(im)
    pts = [(16, 3), (19, 12), (29, 12), (21, 18), (24, 28), (16, 22), (8, 28), (11, 18), (3, 12), (13, 12)]
    d.polygon(pts, fill=GOLD, outline=INK)
    save(im, "scheda_abilita")
    im = new(); d = ImageDraw.Draw(im)
    d.polygon([(16, 28), (4, 15), (4, 9), (9, 5), (16, 10), (23, 5), (28, 9), (28, 15)], fill=RED, outline=INK)
    save(im, "scheda_desideri")
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([5, 5, 26, 27], fill=(120, 80, 160, 255), outline=INK)
    d.rectangle([8, 7, 24, 25], fill=(240, 232, 210, 255))
    for y in (11, 15, 19):
        d.line([10, y, 22, y], fill=WALL2)
    save(im, "scheda_ricordi")
    im = new(); d = ImageDraw.Draw(im)
    for cx, col in ((11, BLUE), (21, (220, 120, 160, 255))):
        d.ellipse([cx - 5, 5, cx + 5, 15], fill=SKIN, outline=INK)
        d.rectangle([cx - 6, 17, cx + 6, 28], fill=col, outline=INK)
    save(im, "scheda_relazioni")
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([4, 11, 28, 27], fill=WOOD, outline=INK)
    d.rectangle([12, 6, 20, 11], outline=INK, width=2)
    d.line([4, 18, 28, 18], fill=WOOD2)
    d.rectangle([14, 16, 18, 20], fill=GOLD, outline=INK)
    save(im, "scheda_lavoro")


if __name__ == "__main__":
    main()
