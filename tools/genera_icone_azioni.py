#!/usr/bin/env python3
"""Icone a pixel (32x32) per la coda delle azioni, i desideri, le paure e le abilità,
   nello stile delle icone degli oggetti (contorno scuro, colori pieni, come The Sims 1).
   python3 tools/genera_icone_azioni.py  ->  assets/icone/az_*.png, des_*.png, pau_*.png, abil_*.png"""
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icone")
N = 32
INK = (24, 30, 52, 255)
WHITE = (246, 244, 236, 255)
GREY = (150, 150, 160, 255)
DARK = (70, 72, 86, 255)
RED = (206, 60, 52, 255)
GREEN = (80, 170, 80, 255)
BLUE = (70, 120, 210, 255)
SKY = (150, 206, 236, 255)
YEL = (244, 200, 60, 255)
BROWN = (140, 90, 50, 255)
SKIN = (232, 186, 140, 255)
PURPLE = (150, 90, 200, 255)


def new():
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    im.save(os.path.join(OUT, name + ".png"))


def person(d, x, y, col=BLUE, run=False):
    d.ellipse([x - 3, y, x + 3, y + 6], fill=SKIN, outline=INK)
    d.rectangle([x - 3, y + 7, x + 3, y + 15], fill=col, outline=INK)
    if run:
        d.line([x - 1, y + 15, x - 6, y + 21], fill=INK, width=2)
        d.line([x + 1, y + 15, x + 5, y + 20], fill=INK, width=2)
        d.line([x - 3, y + 9, x - 8, y + 6], fill=INK, width=2)
        d.line([x + 3, y + 9, x + 8, y + 13], fill=INK, width=2)
    else:
        d.line([x - 2, y + 15, x - 2, y + 22], fill=INK, width=2)
        d.line([x + 2, y + 15, x + 2, y + 22], fill=INK, width=2)


def bag(d, x0, y0, x1, y1, col):
    d.rectangle([x0, y0, x1, y1], fill=col, outline=INK)
    d.arc([x0 + 3, y0 - 6, x1 - 3, y0 + 4], 180, 360, fill=INK, width=2)


def briefcase(d, x0=6, y0=11, x1=26, y1=25):
    d.rectangle([x0 + 6, y0 - 4, x1 - 6, y0], outline=INK, width=2)
    d.rectangle([x0, y0, x1, y1], fill=BROWN, outline=INK)
    d.line([x0, y0 + 5, x1, y0 + 5], fill=INK)
    d.rectangle([(x0 + x1) // 2 - 2, y0 + 4, (x0 + x1) // 2 + 2, y0 + 7], fill=YEL, outline=INK)


def plate(d, cx, cy, r=10, food=None):
    d.ellipse([cx - r, cy - r // 2 - 2, cx + r, cy + r // 2 + 2], fill=WHITE, outline=INK)
    d.ellipse([cx - r + 4, cy - r // 2 + 1, cx + r - 4, cy + r // 2 - 1], outline=GREY)
    if food:
        d.ellipse([cx - 4, cy - 3, cx + 4, cy + 2], fill=food, outline=INK)


def main():
    os.makedirs(OUT, exist_ok=True)
    # --- azioni senza oggetto ---
    im, d = new()   # cammina qui: impronte
    for (x, y) in [(9, 22), (15, 15), (19, 8)]:
        d.ellipse([x, y, x + 5, y + 7], fill=WHITE, outline=INK)
        for t in range(3):
            d.point([x + 1 + t * 2, y - 2], fill=WHITE)
    d.ellipse([22, 20, 27, 27], fill=WHITE, outline=INK)
    save(im, "az_cammina")

    im, d = new()   # scale
    for i in range(4):
        d.rectangle([4 + i * 6, 24 - i * 5, 28, 28 - i * 5], fill=(190, 160, 120, 255), outline=INK)
    d.line([6, 12, 14, 4], fill=GREEN, width=3)
    d.polygon([(14, 2), (16, 9), (10, 7)], fill=GREEN)
    save(im, "az_scale")

    im, d = new()   # lava il piatto
    plate(d, 14, 20, 11)
    d.rectangle([18, 6, 27, 12], fill=YEL, outline=INK)
    d.rectangle([18, 12, 27, 14], fill=GREEN, outline=INK)
    for (x, y, r) in [(8, 7, 3), (12, 3, 2), (24, 18, 2), (5, 13, 2)]:
        d.ellipse([x - r, y - r, x + r, y + r], outline=SKY)
    save(im, "az_lava")

    im, d = new()   # mocio
    d.line([20, 2, 12, 22], fill=BLUE, width=3)
    d.polygon([(6, 22), (18, 22), (20, 28), (4, 28)], fill=WHITE, outline=INK)
    d.ellipse([20, 20, 30, 27], fill=SKY, outline=(60, 120, 170, 255))
    save(im, "az_mocio")

    im, d = new()   # giornale
    d.polygon([(4, 8), (26, 6), (28, 26), (6, 28)], fill=WHITE, outline=INK)
    d.rectangle([8, 10, 23, 13], fill=DARK)
    for y in (16, 19, 22):
        d.line([8, y, 15, y], fill=GREY)
        d.line([17, y, 24, y - 1], fill=GREY)
    save(im, "az_giornale")

    im, d = new()   # butta nel cestino
    d.polygon([(8, 12), (24, 12), (22, 29), (10, 29)], fill=GREY, outline=INK)
    d.rectangle([6, 9, 26, 12], fill=DARK, outline=INK)
    for x in (12, 16, 20):
        d.line([x, 15, x - 1 if x < 16 else x + 1 if x > 16 else x, 26], fill=DARK)
    d.polygon([(13, 2), (21, 3), (19, 8), (12, 7)], fill=WHITE, outline=INK)
    save(im, "az_butta")

    im, d = new()   # sacco della spazzatura
    d.ellipse([5, 9, 27, 30], fill=(40, 40, 46, 255), outline=INK)
    d.polygon([(13, 10), (19, 10), (21, 4), (11, 4)], fill=(40, 40, 46, 255), outline=INK)
    d.line([12, 6, 20, 6], fill=YEL, width=2)
    d.arc([9, 14, 19, 24], 200, 300, fill=(110, 110, 120, 255))
    save(im, "az_sacco")

    im, d = new()   # al lavoro
    briefcase(d)
    save(im, "az_lavoro")

    im, d = new()   # spesa
    bag(d, 6, 12, 26, 29, (210, 180, 120, 255))
    d.ellipse([9, 6, 15, 12], fill=RED, outline=INK)
    d.rectangle([16, 4, 20, 12], fill=GREEN, outline=INK)
    save(im, "az_spesa")

    im, d = new()   # mangia
    plate(d, 15, 20, 12, (200, 120, 60, 255))
    d.line([26, 4, 26, 16], fill=GREY, width=2)
    for x in (24, 26, 28):
        d.line([x, 4, x, 8], fill=GREY)
    save(im, "az_mangia")

    im, d = new()   # scappa
    person(d, 14, 6, RED, run=True)
    d.rectangle([25, 4, 28, 14], fill=YEL, outline=INK)
    d.rectangle([25, 17, 28, 20], fill=YEL, outline=INK)
    save(im, "az_scappa")

    im, d = new()   # svenuto: stelline
    d.ellipse([9, 12, 23, 26], fill=SKIN, outline=INK)
    d.line([12, 17, 15, 20], fill=INK); d.line([15, 17, 12, 20], fill=INK)
    d.line([17, 17, 20, 20], fill=INK); d.line([20, 17, 17, 20], fill=INK)
    for (x, y) in [(6, 6), (16, 3), (26, 7)]:
        d.polygon([(x, y - 3), (x + 1, y - 1), (x + 3, y), (x + 1, y + 1), (x, y + 3), (x - 1, y + 1), (x - 3, y), (x - 1, y - 1)], fill=YEL)
    save(im, "az_svenuto")

    im, d = new()   # paralizzato: occhio spalancato
    d.ellipse([3, 9, 29, 24], fill=WHITE, outline=INK)
    d.ellipse([11, 11, 21, 22], fill=(120, 60, 50, 255), outline=INK)
    d.ellipse([14, 14, 18, 18], fill=INK)
    for x in (6, 11, 16, 21, 26):
        d.line([x, 9, x - 1, 5], fill=INK)
    save(im, "az_fissa")

    im, d = new()   # parla (sociale senza ritratto)
    d.rounded_rectangle([3, 4, 22, 18], 5, fill=WHITE, outline=INK)
    d.polygon([(7, 17), (10, 17), (6, 22)], fill=WHITE, outline=INK)
    d.rounded_rectangle([13, 13, 29, 25], 5, fill=SKY, outline=INK)
    d.polygon([(24, 24), (21, 24), (26, 29)], fill=SKY, outline=INK)
    save(im, "az_parla")

    im, d = new()   # generica: fumetto con i puntini
    d.ellipse([3, 5, 29, 25], fill=WHITE, outline=INK)
    d.polygon([(9, 22), (14, 23), (6, 29)], fill=WHITE, outline=INK)
    for x in (10, 16, 22):
        d.ellipse([x - 2, 13, x + 2, 17], fill=INK)
    save(im, "az_generica")

    im, d = new()   # telefono (sottomenù)
    d.rounded_rectangle([4, 16, 28, 28], 3, fill=RED, outline=INK)
    d.rounded_rectangle([3, 6, 29, 12], 3, fill=RED, outline=INK)
    d.ellipse([12, 18, 20, 26], fill=WHITE, outline=INK)
    save(im, "az_telefono")

    # --- abilità ---
    im, d = new()   # cucina: cappello da chef
    d.ellipse([4, 4, 14, 14], fill=WHITE, outline=INK)
    d.ellipse([11, 2, 21, 12], fill=WHITE, outline=INK)
    d.ellipse([18, 4, 28, 14], fill=WHITE, outline=INK)
    d.rectangle([8, 10, 24, 26], fill=WHITE, outline=INK)
    d.line([9, 22, 23, 22], fill=GREY)
    save(im, "abil_cucina")
    im, d = new()   # manualità: chiave inglese
    d.line([8, 24, 21, 11], fill=GREY, width=5)
    d.ellipse([17, 3, 29, 15], fill=GREY, outline=INK)
    d.rectangle([22, 3, 26, 9], fill=(0, 0, 0, 0))
    d.ellipse([4, 21, 11, 28], fill=GREY, outline=INK)
    save(im, "abil_manualita")
    im, d = new()   # carisma: bocca sorridente e fumetto
    d.ellipse([3, 5, 29, 27], fill=YEL, outline=INK)
    d.ellipse([10, 11, 13, 14], fill=INK); d.ellipse([19, 11, 22, 14], fill=INK)
    d.chord([9, 12, 23, 23], 0, 180, fill=WHITE, outline=INK)
    save(im, "abil_carisma")
    im, d = new()   # fisico: manubrio
    d.rectangle([9, 14, 23, 17], fill=GREY, outline=INK)
    for x in (3, 8, 21, 26):
        d.rectangle([x, 9, x + 3, 22], fill=DARK, outline=INK)
    save(im, "abil_fisico")
    im, d = new()   # logica: pedone degli scacchi
    d.ellipse([11, 3, 21, 13], fill=WHITE, outline=INK)
    d.polygon([(12, 13), (20, 13), (23, 25), (9, 25)], fill=WHITE, outline=INK)
    d.rectangle([7, 25, 25, 29], fill=WHITE, outline=INK)
    save(im, "abil_logica")
    im, d = new()   # creatività: tavolozza
    d.ellipse([3, 6, 29, 27], fill=(214, 176, 120, 255), outline=INK)
    d.ellipse([18, 17, 24, 23], fill=(0, 0, 0, 0), outline=INK)
    for (x, y, c) in [(9, 11, RED), (15, 9, BLUE), (21, 11, GREEN), (8, 18, YEL)]:
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=c, outline=INK)
    save(im, "abil_creativita")
    im, d = new()   # pulizia: spruzzino
    d.rectangle([10, 13, 22, 29], fill=SKY, outline=INK)
    d.polygon([(12, 6), (22, 6), (22, 13), (12, 13)], fill=WHITE, outline=INK)
    d.line([12, 8, 5, 8], fill=INK, width=2)
    for (x, y) in [(3, 5), (2, 9), (4, 12)]:
        d.point([x, y], fill=SKY)
    save(im, "abil_pulizia")
    im, d = new()   # giardinaggio: annaffiatoio
    d.rectangle([7, 13, 22, 26], fill=GREEN, outline=INK)
    d.line([22, 16, 29, 9], fill=GREEN, width=3)
    d.arc([3, 8, 13, 20], 90, 270, fill=INK, width=2)
    for (x, y) in [(29, 13), (27, 16), (30, 17)]:
        d.point([x, y], fill=SKY)
    save(im, "abil_giardinaggio")

    # --- desideri ---
    im, d = new()   # comprare
    bag(d, 6, 12, 26, 29, (90, 160, 220, 255))
    d.text((12, 15), "+", fill=WHITE)
    save(im, "des_compra")
    im, d = new()   # soldi
    for i, (x, y) in enumerate([(5, 18), (12, 14), (19, 10)]):
        d.ellipse([x, y, x + 10, y + 10], fill=YEL, outline=INK)
        d.text((x + 3, y), "§", fill=BROWN)
    save(im, "des_soldi")
    im, d = new()   # lavoro
    briefcase(d)
    save(im, "des_lavoro")
    im, d = new()   # promozione
    briefcase(d, 3, 14, 21, 27)
    d.polygon([(25, 3), (31, 11), (27, 11), (27, 20), (23, 20), (23, 11), (19, 11)], fill=GREEN, outline=INK)
    save(im, "des_promozione")
    im, d = new()   # amicizia
    d.polygon([(16, 28), (4, 15), (4, 8), (9, 4), (16, 9), (23, 4), (28, 8), (28, 15)], fill=RED, outline=INK)
    d.line([8, 9, 10, 7], fill=(255, 170, 160, 255), width=2)
    save(im, "des_amico")
    im, d = new()   # orto
    d.rectangle([3, 22, 29, 29], fill=BROWN, outline=INK)
    for x in (8, 16, 24):
        d.line([x, 22, x, 13], fill=GREEN, width=2)
        d.ellipse([x - 4, 9, x, 14], fill=GREEN, outline=INK)
        d.ellipse([x, 11, x + 4, 16], fill=RED if x == 16 else GREEN, outline=INK)
    save(im, "des_orto")
    im, d = new()   # bagno rilassante
    d.rounded_rectangle([3, 15, 29, 26], 4, fill=WHITE, outline=INK)
    d.rectangle([5, 15, 27, 18], fill=SKY)
    for (x, y, r) in [(9, 10, 3), (16, 7, 4), (23, 10, 3)]:
        d.ellipse([x - r, y - r, x + r, y + r], fill=WHITE, outline=SKY)
    d.line([7, 26, 6, 29], fill=INK, width=2); d.line([25, 26, 26, 29], fill=INK, width=2)
    save(im, "des_bagno")
    im, d = new()   # ballare: nota musicale
    d.ellipse([5, 19, 13, 26], fill=PURPLE, outline=INK)
    d.ellipse([19, 16, 27, 23], fill=PURPLE, outline=INK)
    d.line([12, 22, 12, 5], fill=INK, width=2); d.line([26, 19, 26, 3], fill=INK, width=2)
    d.polygon([(12, 5), (26, 3), (26, 8), (12, 10)], fill=INK)
    save(im, "des_balla")

    # --- paure ---
    im, d = new()   # fantasma
    d.pieslice([6, 3, 26, 23], 180, 360, fill=WHITE, outline=INK)
    d.rectangle([6, 13, 26, 25], fill=WHITE)
    d.line([6, 13, 6, 25], fill=INK); d.line([26, 13, 26, 25], fill=INK)
    d.polygon([(6, 25), (10, 29), (13, 25), (16, 29), (19, 25), (22, 29), (26, 25)], fill=WHITE, outline=INK)
    d.ellipse([11, 10, 14, 15], fill=INK); d.ellipse([18, 10, 21, 15], fill=INK)
    save(im, "pau_fantasma")
    im, d = new()   # ombra là fuori
    d.rectangle([3, 3, 29, 29], fill=(30, 36, 70, 255), outline=INK)
    d.line([16, 3, 16, 29], fill=INK); d.line([3, 16, 29, 16], fill=INK)
    d.ellipse([18, 7, 24, 13], fill=(10, 10, 16, 255))
    d.rectangle([17, 13, 25, 16], fill=(10, 10, 16, 255))
    d.point([20, 10], fill=(255, 60, 60, 255)); d.point([22, 10], fill=(255, 60, 60, 255))
    save(im, "pau_ombra")
    im, d = new()   # alieni
    d.ellipse([3, 12, 29, 21], fill=GREY, outline=INK)
    d.pieslice([10, 6, 22, 18], 180, 360, fill=SKY, outline=INK)
    d.polygon([(12, 21), (20, 21), (26, 30), (6, 30)], fill=(200, 255, 160, 120))
    for x in (8, 16, 24):
        d.point([x, 17], fill=YEL)
    save(im, "pau_alieno")
    im, d = new()   # licenziato
    briefcase(d)
    d.line([4, 4, 28, 28], fill=RED, width=3); d.line([28, 4, 4, 28], fill=RED, width=3)
    save(im, "pau_licenziato")
    im, d = new()   # casa sporca: mosche e spazzatura
    d.polygon([(6, 18), (26, 18), (24, 29), (8, 29)], fill=(110, 140, 70, 255), outline=INK)
    d.ellipse([9, 12, 22, 20], fill=(90, 110, 50, 255), outline=INK)
    for (x, y) in [(6, 6), (14, 3), (24, 7)]:
        d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=INK)
        d.point([x - 2, y - 2], fill=WHITE); d.point([x + 2, y - 2], fill=WHITE)
    save(im, "pau_sporco")
    im, d = new()   # morte: teschio
    d.ellipse([6, 3, 26, 22], fill=WHITE, outline=INK)
    d.rectangle([11, 20, 21, 27], fill=WHITE, outline=INK)
    d.ellipse([9, 10, 15, 16], fill=INK); d.ellipse([17, 10, 23, 16], fill=INK)
    d.polygon([(16, 17), (14, 20), (18, 20)], fill=INK)
    for x in (13, 16, 19):
        d.line([x, 23, x, 27], fill=INK)
    save(im, "pau_morte")
    im, d = new()   # solitudine
    person(d, 16, 6, GREY)
    d.arc([4, 2, 28, 30], 200, 340, fill=SKY)
    d.ellipse([20, 9, 22, 12], fill=SKY)
    save(im, "pau_solo")
    im, d = new()   # bollette
    d.rectangle([5, 4, 25, 28], fill=WHITE, outline=INK)
    for y in (9, 13, 17):
        d.line([8, y, 22, y], fill=GREY)
    d.text((9, 18), "§§", fill=RED)
    d.polygon([(25, 4), (25, 10), (20, 4)], fill=GREY)
    save(im, "pau_bollette")
    im, d = new()   # bussano di notte
    d.rectangle([8, 3, 24, 30], fill=BROWN, outline=INK)
    d.rectangle([11, 6, 21, 15], outline=(110, 68, 34, 255))
    d.point([21, 18], fill=YEL)
    for (x, y) in [(3, 10), (2, 15), (28, 11), (29, 16)]:
        d.line([x, y, x + 2 if x < 16 else x - 2, y + 1], fill=YEL, width=1)
    d.ellipse([26, 2, 31, 7], fill=YEL)
    save(im, "pau_bussa")

    # --- linguetta Statistiche: grafico a barre ---
    im, d = new()
    d.line([4, 4, 4, 28], fill=INK, width=2); d.line([4, 28, 28, 28], fill=INK, width=2)
    for i, (h, c) in enumerate([(8, GREEN), (14, YEL), (19, BLUE), (12, RED)]):
        x = 7 + i * 5
        d.rectangle([x, 27 - h, x + 3, 27], fill=c, outline=INK)
    save(im, "scheda_statistiche")


if __name__ == "__main__":
    main()
