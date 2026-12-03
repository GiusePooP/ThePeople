#!/usr/bin/env python3
"""Texture a pixel (stile PS1) per i materiali del magazzino del sogno.
   python3 tools/genera_texture_sogno.py
Scrive assets/sogno/tex/<tipo>.png (64x64, ripetibili) e assets/sogno/materiali.json
(nome materiale -> tipo, scala in metri, emissione)."""
import json, os, random
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sogno")
TEX = os.path.join(OUT, "tex")
N = 64


def noise_img(base, var, seed, grain=1):
    rnd = random.Random(seed)
    im = Image.new("RGB", (N, N))
    px = im.load()
    for y in range(0, N, grain):
        for x in range(0, N, grain):
            d = rnd.uniform(-var, var)
            c = tuple(max(0, min(255, int(v + d))) for v in base)
            for yy in range(grain):
                for xx in range(grain):
                    px[(x + xx) % N, (y + yy) % N] = c
    return im


def blotches(im, color, n, rmax, seed, alpha=0.5):
    rnd = random.Random(seed)
    px = im.load()
    for _ in range(n):
        cx, cy, r = rnd.randrange(N), rnd.randrange(N), rnd.randint(2, rmax)
        for y in range(-r, r + 1):
            for x in range(-r, r + 1):
                if x * x + y * y <= r * r and rnd.random() < 0.8:
                    p = ((cx + x) % N, (cy + y) % N)
                    o = px[p]
                    px[p] = tuple(int(o[i] * (1 - alpha) + color[i] * alpha) for i in range(3))
    return im


def cracks(im, color, n, seed):
    rnd = random.Random(seed)
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = rnd.randrange(N), rnd.randrange(N)
        for _ in range(rnd.randint(6, 18)):
            nx, ny = x + rnd.randint(-2, 2), y + rnd.randint(-2, 2)
            d.line([(x, y), (nx, ny)], fill=color)
            x, y = nx % N, ny % N
    return im


def concrete(seed=1, base=(128, 126, 120)):
    im = noise_img(base, 14, seed, 2)
    blotches(im, (95, 92, 86), 10, 7, seed + 1, 0.35)
    cracks(im, (70, 68, 64), 3, seed + 2)
    d = ImageDraw.Draw(im)
    d.line([(0, 0), (N - 1, 0)], fill=(92, 90, 86))   # giunti delle lastre
    d.line([(0, 0), (0, N - 1)], fill=(92, 90, 86))
    return im


def plaster(base, seed, dirt=(90, 84, 70)):
    im = noise_img(base, 8, seed, 2)
    blotches(im, dirt, 7, 9, seed + 3, 0.25)
    # colature dall'alto
    rnd = random.Random(seed + 4)
    px = im.load()
    for _ in range(5):
        x = rnd.randrange(N)
        for y in range(rnd.randint(8, 40)):
            o = px[x, y]
            px[x, y] = tuple(int(v * 0.86) for v in o)
    return im


def metal(base=(120, 126, 132), seed=5, rust=0.0):
    im = noise_img(base, 7, seed, 1)
    d = ImageDraw.Draw(im)
    for y in range(0, N, 16):
        d.line([(0, y), (N - 1, y)], fill=tuple(int(v * 0.7) for v in base))
        for x in range(4, N, 16):
            d.point((x, y + 3), fill=tuple(min(255, int(v * 1.3)) for v in base))
    if rust > 0:
        blotches(im, (128, 62, 30), int(14 * rust), 8, seed + 7, 0.6)
    return im


def bricks(seed=9):
    im = Image.new("RGB", (N, N), (120, 112, 104))
    rnd = random.Random(seed)
    d = ImageDraw.Draw(im)
    for row in range(8):
        off = 8 if row % 2 else 0
        for col in range(-1, 4):
            x0 = col * 16 + off
            c = (rnd.randint(120, 150), rnd.randint(60, 74), rnd.randint(46, 58))
            d.rectangle([x0 + 1, row * 8 + 1, x0 + 15, row * 8 + 7], fill=c)
    return im


def grass(seed=11):
    im = noise_img((72, 98, 50), 18, seed, 1)
    blotches(im, (96, 86, 58), 8, 6, seed + 1, 0.45)
    return im


def glass(seed=13):
    im = Image.new("RGB", (N, N), (44, 58, 70))
    d = ImageDraw.Draw(im)
    for i in range(0, N, 8):
        d.line([(i, 0), (i + 20, N)], fill=(70, 86, 98))
    blotches(im, (90, 92, 84), 6, 6, seed, 0.3)
    return im


def stripes(c1, c2, w=8, seed=15):
    im = Image.new("RGB", (N, N), c1)
    d = ImageDraw.Draw(im)
    for x in range(0, N, w * 2):
        d.rectangle([x, 0, x + w - 1, N], fill=c2)
    blotches(im, (80, 76, 60), 6, 6, seed, 0.25)
    return im


def grille(seed=17):
    im = noise_img((196, 198, 192), 6, seed, 1)
    d = ImageDraw.Draw(im)
    for y in range(4, N, 6):
        d.line([(4, y), (N - 5, y)], fill=(120, 122, 118))
    blotches(im, (110, 100, 80), 5, 5, seed, 0.3)
    return im


def wood(seed=19):
    im = noise_img((122, 88, 54), 10, seed, 1)
    d = ImageDraw.Draw(im)
    rnd = random.Random(seed)
    for y in range(0, N, 3):
        if rnd.random() < 0.5:
            d.line([(0, y), (N, y)], fill=(100, 70, 42))
    return im


def flat(c, seed=21):
    return noise_img(c, 6, seed, 2)


TYPES = {
    "cemento": (lambda: concrete(1), 2.0),
    "cemento_bagnato": (lambda: concrete(3, (86, 88, 90)), 2.0),
    "pavimento": (lambda: concrete(5, (150, 146, 136)), 1.5),
    "intonaco_chiaro": (lambda: plaster((196, 192, 178), 31), 2.5),
    "intonaco_verde": (lambda: plaster((126, 150, 128), 33), 2.5),
    "intonaco_esterno": (lambda: plaster((176, 168, 146), 35), 3.0),
    "intonaco_giallo": (lambda: plaster((190, 170, 110), 37), 3.0),
    "intonaco_rosso": (lambda: plaster((150, 58, 46), 39), 3.0),
    "metallo": (lambda: metal(), 1.0),
    "metallo_scuro": (lambda: metal((70, 76, 84), 41), 1.0),
    "ruggine": (lambda: metal((112, 92, 80), 43, 1.0), 1.5),
    "scaffale_blu": (lambda: metal((52, 82, 150), 45, 0.2), 0.8),
    "scaffale_arancio": (lambda: metal((200, 110, 40), 47, 0.15), 0.8),
    "mattoni": (lambda: bricks(), 2.0),
    "erba": (lambda: grass(), 3.0),
    "vetro": (lambda: glass(), 2.0),
    "tenda": (lambda: stripes((210, 206, 196), (180, 176, 166)), 1.5),
    "plastica": (lambda: stripes((60, 110, 150), (46, 90, 126), 6, 51), 1.5),
    "plastica_trasp": (lambda: flat((150, 170, 176), 53), 1.5),
    "condizionatore": (lambda: grille(), 1.0),
    "legno": (lambda: wood(), 1.0),
    "insegna_rossa": (lambda: flat((200, 40, 36), 55), 1.0),
    "insegna_bianca": (lambda: flat((236, 232, 220), 57), 1.0),
    "lampada": (lambda: flat((250, 246, 220), 59), 1.0),
    "recinto": (lambda: metal((108, 114, 104), 61, 0.6), 1.0),
}

# nome del materiale (in minuscolo) -> (tipo, emissione)
RULES = [
    ("wetconcrete", "cemento_bagnato", 0), ("cemento", "cemento", 0), ("pavimento", "pavimento", 0),
    ("building_floor", "cemento", 0), ("scivolo", "cemento", 0), ("terreno", "cemento_bagnato", 0),
    ("erba", "erba", 0), ("tenda", "tenda", 0), ("vetro", "vetro", 0), ("windows", "vetro", 0),
    ("lampada_vetro", "lampada", 1.2), ("lampada", "metallo_scuro", 0), ("emissive", "lampada", 1.2),
    ("insegna_rosso", "insegna_rossa", 0.4), ("insegna_bianco", "insegna_bianca", 0.6), ("insegna", "metallo_scuro", 0),
    ("arrugin", "ruggine", 0), ("condizionatore_2", "metallo", 0), ("metallo_base_condiz", "metallo_scuro", 0),
    ("metallo_condiz", "metallo", 0), ("condizionatore", "condizionatore", 0),
    ("scaffalatura", "scaffale_arancio", 0), ("blueup", "scaffale_blu", 0), ("betoes", "scaffale_arancio", 0),
    ("basket", "metallo", 0), ("travi", "metallo_scuro", 0), ("metal", "metallo", 0),
    ("parapioggia_trasp", "plastica_trasp", 0), ("parapioggia", "plastica", 0),
    ("rossa_mercatino", "intonaco_rosso", 0), ("mercatino", "intonaco_giallo", 0),
    ("cornici", "legno", 0), ("interno_colonne", "intonaco_verde", 0), ("trave", "intonaco_verde", 0),
    ("travette", "metallo_scuro", 0), ("interno", "intonaco_chiaro", 0), ("interna", "intonaco_chiaro", 0),
    ("esterno", "intonaco_esterno", 0), ("esterna", "intonaco_esterno", 0), ("piccinni", "intonaco_giallo", 0),
    ("building_", "mattoni", 0), ("standardsurface", "recinto", 0),
]


def main():
    os.makedirs(TEX, exist_ok=True)
    for name, (fn, _) in TYPES.items():
        fn().save(os.path.join(TEX, name + ".png"))
    data = {"tipi": {k: {"scala": v[1]} for k, v in TYPES.items()}, "regole": RULES, "predefinito": "intonaco_esterno"}
    with open(os.path.join(OUT, "materiali.json"), "w") as f:
        json.dump(data, f, indent=1)
    print(len(TYPES), "texture")


if __name__ == "__main__":
    main()
