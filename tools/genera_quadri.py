#!/usr/bin/env python3
"""Genera i quadri che i Sim dipingono sul cavalletto: 10 immagini inquietanti,
dipinte "a mano" in modo procedurale (forme + pennellate + grana) e ridotte a
bassa risoluzione con pochi colori, nello stile PS1 del gioco.

    python3 tools/genera_quadri.py

Scrive assets/quadri/quadro_01.png ... quadro_10.png (320x240): ogni
immagine viene ridipinta a pennellate con le setole visibili, poi le si dà il
rilievo della pittura a olio e la trama della tela.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "quadri")
W, H = 640, 480          # si disegna in grande e poi si riduce
FW, FH = 320, 240       # abbastanza per vedere le pennellate
R = random.Random(1313)


def canvas(top, bottom):
    """Sfondo a gradiente verticale."""
    a = np.zeros((H, W, 3), np.float32)
    for y in range(H):
        t = y / (H - 1)
        a[y] = np.array(top) * (1 - t) + np.array(bottom) * t
    return Image.fromarray(a.astype(np.uint8))


def _bristle_stroke(d, pts, color, width):
    """Una pennellata: tante setole parallele, ognuna di un tono leggermente diverso."""
    n = max(3, width // 2)
    for b in range(n):
        off = (b - (n - 1) / 2) * (width / n)
        shade = R.uniform(-22, 22)
        c = tuple(int(max(0, min(255, v + shade))) for v in color)
        bw = max(1, int(width / n) + 1)
        line = []
        for k, (x, y, nx, ny) in enumerate(pts):
            # le setole si consumano verso la fine della pennellata
            if k > 1 and R.random() < 0.08 * k / len(pts):
                break
            line.append((x + nx * off, y + ny * off))
        if len(line) >= 2:
            d.line(line, fill=c, width=bw, joint="curve")


def painterly(ref_img):
    """Ridipinge l'immagine a pennellate (alla Hertzmann): prima pennelli grandi,
    poi sempre più piccoli solo dove serve dettaglio. Le pennellate seguono i
    contorni (perpendicolari al gradiente) e hanno le setole visibili."""
    # prima di dipingere: macchie di colore e luce da sinistra in alto, come un
    # fondo preparato a mano (così le zone piatte non sembrano clipart)
    base = np.array(ref_img).astype(np.float32)
    rng = np.random.default_rng(R.randint(0, 9999))
    blot = Image.fromarray((rng.random((H // 40, W // 40, 3)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    bl = np.array(blot).astype(np.float32) - 128
    base += (bl.mean(axis=2, keepdims=True) * 0.12 + bl * 0.04)
    yy, xx = np.mgrid[0:H, 0:W]
    base *= (1.1 - 0.25 * (xx / W * 0.4 + yy / H * 0.6))[..., None]
    ref_img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8))
    flow = np.array(Image.fromarray((rng.random((H // 90 + 2, W // 90 + 2)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(np.float32) / 255.0 * math.tau
    ref_full = np.array(ref_img).astype(np.float32)
    out = Image.new("RGB", (W, H), tuple(int(v) for v in ref_full.mean((0, 1)) * 0.8))
    d = ImageDraw.Draw(out)
    for radius in (22, 12, 6, 3):
        ref = np.array(ref_img.filter(ImageFilter.GaussianBlur(radius * 0.6))).astype(np.float32)
        lum = ref.mean(axis=2)
        gy, gx = np.gradient(lum)
        cur = np.array(out).astype(np.float32)
        diff = np.abs(cur - ref).sum(axis=2)
        grid = max(2, radius)
        cells = [(x, y) for y in range(0, H, grid) for x in range(0, W, grid)]
        R.shuffle(cells)
        thresh = 45 if radius > 6 else 30
        for (x0, y0) in cells:
            x1, y1 = min(W, x0 + grid), min(H, y0 + grid)
            area = diff[y0:y1, x0:x1]
            if area.mean() < thresh and radius != 22:
                continue
            iy, ix = np.unravel_index(np.argmax(area), area.shape)
            x, y = x0 + ix, y0 + iy
            color = ref[y, x] + np.array([R.uniform(-10, 10) for _ in range(3)])
            pts = []
            cx, cy = float(x), float(y)
            ldx, ldy = 0.0, 0.0
            for step in range(R.randint(4, 10)):
                ix_, iy_ = int(min(W - 1, max(0, cx))), int(min(H - 1, max(0, cy)))
                g = np.array([gx[iy_, ix_], gy[iy_, ix_]])
                if np.hypot(*g) < 0.5:
                    a0 = flow[iy_, ix_]
                    dx, dy = (ldx, ldy) if (ldx or ldy) else (math.cos(a0), math.sin(a0))
                else:
                    dx, dy = -g[1], g[0]
                    nrm = math.hypot(dx, dy)
                    dx, dy = dx / nrm, dy / nrm
                    if ldx * dx + ldy * dy < 0:
                        dx, dy = -dx, -dy
                if step > 2 and np.abs(ref[iy_, ix_] - color).sum() > 80:
                    break
                pts.append((cx, cy, -dy, dx))
                ldx, ldy = dx, dy
                cx += dx * radius * 0.9
                cy += dy * radius * 0.9
            if len(pts) < 2:
                pts.append((cx + radius * 0.6, cy, 0.0, 1.0))
            _bristle_stroke(d, pts, color, radius * 2)
    return out


def impasto(img):
    """Rilievo della pittura a olio e trama della tela, illuminati da sinistra in alto."""
    a = np.array(img).astype(np.float32)
    lum = a.mean(axis=2)
    hgt = np.array(Image.fromarray(lum.astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)
    gy, gx = np.gradient(hgt)
    light = np.clip(-(gx + gy) * 0.9, -30, 30)
    yy, xx = np.mgrid[0:H, 0:W]
    weave = (np.sin(xx * 1.9) * np.sin(yy * 1.9)) * 6.0
    a += (light + weave)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def finish(img, name, vignette=0.35, grain=5, colors=96):
    img = painterly(img)
    img = impasto(img)
    a = np.array(img).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    r = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    a *= (1 - vignette * np.clip(r - 0.4, 0, 1))[..., None]
    a += np.random.default_rng(len(name)).normal(0, grain, a.shape)
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    img = img.resize((FW, FH), Image.LANCZOS)
    img = img.quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))


def ell(d, cx, cy, rx, ry, fill):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill)


def face(d, cx, cy, s, skin=(214, 206, 190), eyes=(8, 6, 8), mouth="flat", hair=(30, 22, 18)):
    ell(d, cx, cy - s * 0.2, s * 0.98, s * 1.12, hair)                    # capelli che incorniciano il viso
    d.rectangle([cx - s * 0.98, cy - s * 0.2, cx + s * 0.98, cy + s * 1.05], fill=hair)
    ell(d, cx, cy, s * 0.78, s, skin)                                       # viso
    for side in (-1, 1):
        ell(d, cx + side * s * 0.3, cy - s * 0.12, s * 0.17, s * 0.21, eyes)
    if mouth == "flat":
        d.line([(cx - s * 0.25, cy + s * 0.48), (cx + s * 0.25, cy + s * 0.48)], fill=(60, 30, 30), width=max(2, int(s * 0.06)))
    elif mouth == "grin":
        d.chord([cx - s * 0.62, cy + s * 0.05, cx + s * 0.62, cy + s * 0.8], 0, 180, fill=(25, 8, 10))
        for i in range(11):
            x = cx - s * 0.55 + i * s * 0.11
            d.polygon([(x, cy + s * 0.42), (x + s * 0.05, cy + s * 0.42), (x + s * 0.025, cy + s * 0.55)], fill=(230, 222, 200))
    elif mouth == "open":
        ell(d, cx, cy + s * 0.5, s * 0.16, s * 0.26, (12, 4, 6))


# --- i dieci quadri ------------------------------------------------------------

def q01_famiglia():
    img = canvas((70, 52, 40), (38, 26, 20))
    d = ImageDraw.Draw(img)
    d.rectangle([40, 40, W - 40, H - 40], outline=(150, 112, 40), width=14)
    for i, (x, s) in enumerate([(200, 70), (330, 62), (450, 74)]):
        d.rectangle([x - s, 260, x + s, 470], fill=(40 + i * 10, 34, 46))   # vestiti
        face(d, x, 200, s, mouth="flat")
    # il viso centrale è graffiato via
    for k in range(40):
        y = 140 + k * 3
        d.line([(285 + R.randint(-8, 8), y), (375 + R.randint(-8, 8), y + R.randint(-6, 6))], fill=(20, 14, 12), width=3)
    finish(img, "quadro_01")


def q02_finestra():
    img = canvas((14, 18, 34), (8, 10, 16))
    d = ImageDraw.Draw(img)
    d.polygon([(120, 200), (320, 70), (520, 200)], fill=(28, 24, 30))
    d.rectangle([150, 200, 490, 470], fill=(34, 30, 36))
    d.rectangle([240, 230, 400, 380], fill=(236, 200, 110))
    d.rectangle([316, 230, 324, 380], fill=(60, 40, 30))
    d.rectangle([240, 300, 400, 306], fill=(60, 40, 30))
    ell(d, 350, 285, 26, 32, (250, 250, 245))                               # la donna alla finestra
    d.polygon([(322, 320), (378, 320), (392, 380), (308, 380)], fill=(245, 245, 240))
    d.rectangle([326, 262, 374, 330], fill=(10, 8, 10))                    # capelli davanti al viso
    ell(d, 350, 262, 26, 14, (10, 8, 10))
    for i in range(60):
        x, y = R.randrange(W), R.randrange(0, 160)
        d.point((x, y), fill=(200, 200, 220))
    finish(img, "quadro_02")


def q03_occhi():
    img = canvas((10, 20, 14), (4, 8, 6))
    d = ImageDraw.Draw(img)
    for i in range(14):
        x = R.randrange(-20, W)
        d.rectangle([x, 0, x + R.randint(18, 40), H], fill=(14 + R.randint(0, 12), 22 + R.randint(0, 10), 16))
    for i in range(34):
        x, y = R.randrange(30, W - 30), R.randrange(60, H - 60)
        c = (235, 230, 150) if R.random() < 0.7 else (220, 40, 30)
        for side in (-1, 1):
            ell(d, x + side * 13, y, 8, 5, c)
    finish(img, "quadro_03", vignette=0.5)


def q04_sorriso():
    img = canvas((60, 40, 48), (20, 10, 16))
    d = ImageDraw.Draw(img)
    face(d, W // 2, H // 2 + 20, 190, skin=(200, 196, 186), mouth="grin")
    for side in (-1, 1):
        ell(d, W // 2 + side * 57, H // 2 - 2, 6, 6, (255, 255, 255))     # pupille piccolissime
    finish(img, "quadro_04")


def q05_luna():
    img = canvas((40, 8, 10), (14, 8, 8))
    d = ImageDraw.Draw(img)
    ell(d, 470, 130, 70, 70, (190, 40, 30))
    d.rectangle([0, 360, W, H], fill=(20, 26, 14))
    d.rectangle([300, 120, 316, 370], fill=(6, 4, 6))                      # figura alta e sottile
    ell(d, 308, 108, 16, 20, (6, 4, 6))
    d.line([(300, 170), (250, 330)], fill=(6, 4, 6), width=7)
    d.line([(316, 170), (370, 330)], fill=(6, 4, 6), width=7)
    finish(img, "quadro_05")


def q06_raggio():
    img = canvas((8, 14, 20), (10, 22, 12))
    d = ImageDraw.Draw(img)
    d.polygon([(250, 120), (390, 120), (470, 470), (170, 470)], fill=(90, 190, 110))
    ell(d, 320, 100, 170, 34, (110, 118, 126))
    ell(d, 320, 82, 70, 30, (150, 220, 170))
    for i in range(7):
        ell(d, 190 + i * 44, 116, 8, 6, (255, 240, 120))
    d.rectangle([306, 260, 334, 330], fill=(40, 40, 60))                   # qualcuno sollevato
    ell(d, 320, 246, 14, 16, (220, 200, 180))
    d.polygon([(80, 470), (160, 380), (240, 470)], fill=(20, 18, 22))
    finish(img, "quadro_06")


def q07_dorme():
    img = canvas((18, 20, 34), (10, 10, 16))
    d = ImageDraw.Draw(img)
    d.rectangle([80, 330, 560, 420], fill=(90, 70, 60))
    d.rectangle([90, 300, 550, 340], fill=(200, 200, 210))
    ell(d, 150, 300, 36, 28, (214, 196, 180))
    d.rectangle([180, 290, 550, 330], fill=(60, 70, 120))
    d.rectangle([380, 40, 470, 300], fill=(4, 2, 6))                       # la figura china
    ell(d, 380, 90, 60, 50, (4, 2, 6))
    d.line([(390, 140), (200, 290)], fill=(4, 2, 6), width=18)
    for side in (-1, 1):
        ell(d, 362 + side * 18, 88, 5, 4, (230, 230, 230))
    finish(img, "quadro_07")


def q08_mano():
    img = canvas((50, 44, 40), (30, 26, 24))
    d = ImageDraw.Draw(img)
    d.rectangle([220, 60, 420, 470], fill=(4, 4, 6))
    d.polygon([(300, 300), (330, 300), (350, 250), (340, 160), (300, 170)], fill=(196, 196, 184))
    for i, x in enumerate([302, 314, 326, 338]):
        d.line([(x, 175), (x - 10 + i * 8, 60 + i * 6)], fill=(196, 196, 184), width=9)
    d.line([(300, 200), (262, 150)], fill=(196, 196, 184), width=9)
    finish(img, "quadro_08")


def q09_specchio():
    img = canvas((44, 40, 50), (24, 20, 26))
    d = ImageDraw.Draw(img)
    face(d, 190, 250, 110, mouth="flat")
    ell(d, 450, 240, 140, 180, (150, 110, 40))
    ell(d, 450, 240, 124, 164, (70, 80, 90))
    face(d, 450, 250, 100, skin=(190, 196, 200), mouth="grin")
    finish(img, "quadro_09")


def q10_mezzanotte():
    img = canvas((86, 70, 104), (40, 30, 48))
    d = ImageDraw.Draw(img)
    ell(d, 500, 110, 50, 50, (230, 226, 200))
    d.rectangle([0, 400, W, H], fill=(30, 24, 30))
    d.rectangle([270, 140, 370, 470], fill=(12, 10, 14))                   # cappotto lungo
    d.rectangle([280, 40, 360, 120], fill=(12, 10, 14))                    # cilindro
    d.rectangle([255, 116, 385, 128], fill=(12, 10, 14))
    ell(d, 320, 165, 48, 48, (232, 226, 210))                              # faccia-orologio
    d.ellipse([272, 117, 368, 213], outline=(30, 20, 20), width=4)
    d.line([(320, 165), (320, 128)], fill=(20, 10, 10), width=5)
    d.line([(320, 165), (346, 176)], fill=(20, 10, 10), width=4)
    for k in range(12):
        a = k / 12 * math.tau
        ell(d, 320 + math.sin(a) * 38, 165 - math.cos(a) * 38, 3, 3, (40, 20, 20))
    d.line([(280, 220), (200, 330)], fill=(12, 10, 14), width=14)
    for i in range(5):
        d.line([(200, 330), (180 + i * 8, 380)], fill=(200, 200, 190), width=3)   # dita lunghissime
    finish(img, "quadro_10")


def q11_senza_nome():
    """Il quadro senza nome: il mare di notte, una città sommersa dagli angoli
    sbagliati e, sotto la superficie, una forma enorme che dorme. Ha un occhio solo,
    verticale, socchiuso, e una corona di fronde sottili che ondeggiano."""
    rr = random.Random(1111)
    img = canvas((14, 26, 26), (4, 10, 12))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 250, W, H], fill=(8, 22, 24))                          # il mare
    for i in range(40):                                                    # riflessi
        y = rr.randint(255, 470)
        x = rr.randint(0, W)
        d.line([(x, y), (x + rr.randint(20, 70), y)], fill=(30, 60, 58), width=2)
    # la città sommersa: torri storte che escono dall'acqua
    for k in range(7):
        x = 40 + k * 85 + rr.randint(-15, 15)
        h = rr.randint(60, 150)
        lean = rr.randint(-25, 25)
        d.polygon([(x, 252), (x + 34, 252), (x + 34 + lean, 252 - h), (x + lean - 6, 252 - h + 12)], fill=(20, 34, 30))
    # la forma che dorme: un dorso immenso, appena sotto la superficie
    ell(d, 320, 330, 260, 110, (18, 40, 34))
    ell(d, 320, 300, 150, 90, (24, 52, 42))
    # l'occhio verticale, socchiuso
    ell(d, 320, 290, 16, 52, (150, 160, 60))
    ell(d, 320, 290, 5, 46, (10, 8, 6))
    # la corona di fronde sottili
    for k in range(26):
        a = math.pi + k / 25 * math.pi
        x0 = 320 + math.cos(a) * 140
        y0 = 300 + math.sin(a) * 80
        x1 = 320 + math.cos(a) * rr.randint(200, 290)
        y1 = 300 + math.sin(a) * rr.randint(130, 200)
        d.line([(x0, y0), ((x0 + x1) / 2 + rr.randint(-20, 20), (y0 + y1) / 2), (x1, y1)], fill=(30, 66, 52), width=4)
    # la luna, verde, velata di nebbia
    ell(d, 520, 70, 34, 34, (170, 190, 150))
    finish(img, "quadro_11")


if __name__ == "__main__":
    import sys
    if "11" in sys.argv[1:]:
        q11_senza_nome()
        print("quadro senza nome generato")
        sys.exit(0)
    for f in [q01_famiglia, q02_finestra, q03_occhi, q04_sorriso, q05_luna, q06_raggio,
              q07_dorme, q08_mano, q09_specchio, q10_mezzanotte]:
        f()
    print("quadri generati: 10")
