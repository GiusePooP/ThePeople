#!/usr/bin/env python3
"""Genera tutto l'audio di The People partendo da zero (nessun campione esterno).

    python3 tools/genera_audio.py

Crea:
  assets/audio/voce/<sillaba>_<tono>.wav   sillabe del Popolese (tono f=piatto, r=sale, d=scende)
  assets/audio/sfx/*.wav                    suoni dell'interfaccia, spaventi ed eventi
  assets/audio/musica/menu.ogg              musica del menù (carillon inquietante, in loop)
  assets/audio/musica/compra.ogg            musica della modalità Compra (lounge)
  assets/audio/musica/costruisci.ogg        musica della modalità Costruisci

Richiede numpy, scipy e ffmpeg (per l'Ogg Vorbis).
"""
import json
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, sosfilt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
RNG = np.random.default_rng(616)


def write_wav(path, x, sr):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) if len(x) else 0
    if peak > 1.0:
        x = x / peak
    wavfile.write(path, sr, (x * 32000).astype(np.int16))


def bandpass(x, lo, hi, sr, order=2):
    sos = butter(order, [lo / (sr / 2), min(hi / (sr / 2), 0.99)], btype="band", output="sos")
    return sosfilt(sos, x)


def lowpass(x, f, sr, order=2):
    sos = butter(order, f / (sr / 2), btype="low", output="sos")
    return sosfilt(sos, x)


def highpass(x, f, sr, order=2):
    sos = butter(order, f / (sr / 2), btype="high", output="sos")
    return sosfilt(sos, x)


def env_ar(n, a, r, sr):
    e = np.ones(n)
    na = max(1, int(a * sr))
    nr = max(1, int(r * sr))
    e[:na] = np.linspace(0, 1, min(na, n))[: min(na, n)]
    if nr < n:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


# =============================================================================
#  VOCE: sintesi a formanti delle sillabe del Popolese
# =============================================================================
VSR = 22050
VOWELS = {  # formanti (F1, F2, F3)
    "a": (760, 1280, 2550),
    "e": (480, 1850, 2550),
    "i": (300, 2250, 3000),
    "o": (500, 880, 2450),
    "u": (340, 760, 2300),
}
ONSETS = ["sh", "sp", "st", "br", "gr", "pr", "b", "d", "f", "g", "h", "j", "k", "l", "m", "n", "p", "r", "s", "t", "v", "z"]
CODAS = ["sh", "b", "m", "k", "z", "n", "s", "r", "f"]


def resonate(x, f, bw, sr):
    r = np.exp(-np.pi * bw / sr)
    a1 = -2 * r * np.cos(2 * np.pi * f / sr)
    a2 = r * r
    return lfilter([1 - r], [1, a1, a2], x)


def formant_filter(src, formants, sr):
    f1, f2, f3 = formants
    y = resonate(src, f1, 90, sr) * 1.0 + resonate(src, f2, 120, sr) * 0.55 + resonate(src, f3, 170, sr) * 0.3
    return y


def glottal(n, f0_curve, sr):
    """Sorgente vocale: somma di armoniche con un po' di vibrato e jitter."""
    t = np.arange(n) / sr
    f0 = f0_curve * (1 + 0.012 * np.sin(2 * np.pi * 5.2 * t)) * (1 + 0.004 * RNG.standard_normal(n).cumsum() / np.sqrt(n + 1))
    phase = 2 * np.pi * np.cumsum(f0) / sr
    out = np.zeros(n)
    kmax = int(3800 / max(f0.min(), 60))
    for k in range(1, kmax + 1):
        out += np.sin(k * phase) / (k ** 1.15)
    return out + 0.015 * RNG.standard_normal(n)


def noise(n):
    return RNG.standard_normal(n)


def seg_voiced(dur, f0a, f0b, formants, amp=1.0, a=0.012, r=0.03):
    n = int(dur * VSR)
    f0 = np.linspace(f0a, f0b, n)
    y = formant_filter(glottal(n, f0, VSR), formants, VSR)
    y /= (np.max(np.abs(y)) + 1e-9)
    return y * env_ar(n, a, r, VSR) * amp


def seg_noise(dur, lo, hi, amp, a=0.005, r=0.02):
    n = int(dur * VSR)
    y = bandpass(noise(n), lo, hi, VSR)
    y /= (np.max(np.abs(y)) + 1e-9)
    return y * env_ar(n, a, r, VSR) * amp


def silence(dur):
    return np.zeros(int(dur * VSR))


def consonant(c, f0, vowel_f, onset=True):
    """Restituisce i campioni di una consonante (attacco o coda)."""
    nasal_m = (260, 1000, 2300)
    nasal_n = (280, 1500, 2500)
    if c == "p":
        return np.concatenate([silence(0.03), seg_noise(0.012, 300, 1600, 0.6), seg_noise(0.02, 500, 2500, 0.25)])
    if c == "t":
        return np.concatenate([silence(0.03), seg_noise(0.012, 3000, 8000, 0.6), seg_noise(0.02, 2000, 6000, 0.2)])
    if c == "k":
        return np.concatenate([silence(0.035), seg_noise(0.016, 1500, 3500, 0.65), seg_noise(0.025, 1200, 3000, 0.2)])
    if c == "b":
        return np.concatenate([seg_voiced(0.03, f0, f0, (250, 700, 2200), 0.25), seg_noise(0.008, 200, 1500, 0.35)])
    if c == "d":
        return np.concatenate([seg_voiced(0.03, f0, f0, (250, 1600, 2600), 0.25), seg_noise(0.008, 2500, 6000, 0.35)])
    if c == "g":
        return np.concatenate([seg_voiced(0.03, f0, f0, (250, 1300, 2300), 0.25), seg_noise(0.01, 1200, 3000, 0.4)])
    if c == "s":
        return seg_noise(0.09 if onset else 0.1, 4000, 9500, 0.45)
    if c == "sh":
        return seg_noise(0.1, 1800, 5000, 0.5)
    if c == "f":
        return seg_noise(0.08, 900, 7500, 0.25)
    if c == "h":
        return seg_noise(0.06, 400, 3500, 0.25) * 0.8
    if c == "z":
        return seg_noise(0.08, 3800, 9000, 0.3) + seg_voiced(0.08, f0, f0, (260, 1500, 2500), 0.3)
    if c == "v":
        return seg_noise(0.06, 900, 6000, 0.18) + seg_voiced(0.06, f0, f0, (280, 1100, 2300), 0.35)
    if c == "m":
        return seg_voiced(0.07, f0, f0, nasal_m, 0.5)
    if c == "n":
        return seg_voiced(0.065, f0, f0, nasal_n, 0.5)
    if c == "l":
        return seg_voiced(0.05, f0, f0, (360, 1100, 2700), 0.6)
    if c == "j":
        return seg_voiced(0.05, f0, f0, VOWELS["i"], 0.55)
    if c == "r":
        y = seg_voiced(0.07, f0, f0, (450, 1250, 1800), 0.6)
        t = np.arange(len(y)) / VSR
        return y * (0.55 + 0.45 * np.cos(2 * np.pi * 28 * t))
    if c == "sp":
        return np.concatenate([consonant("s", f0, vowel_f), consonant("p", f0, vowel_f)])
    if c == "st":
        return np.concatenate([consonant("s", f0, vowel_f), consonant("t", f0, vowel_f)])
    if c in ("br", "gr", "pr"):
        return np.concatenate([consonant(c[0], f0, vowel_f), consonant("r", f0, vowel_f)[: int(0.04 * VSR)]])
    return silence(0.0)


def parse(s):
    if s == "mm":
        return "mm", "", ""
    onset = ""
    for o in ONSETS:
        if s.startswith(o):
            onset = o
            break
    rest = s[len(onset):]
    vowel = rest[0]
    coda = rest[1:]
    return onset, vowel, coda


def crossfade_concat(parts, fade=0.006):
    nf = int(fade * VSR)
    out = parts[0]
    for p in parts[1:]:
        if len(out) > nf and len(p) > nf:
            ramp = np.linspace(0, 1, nf)
            mixed = out[-nf:] * (1 - ramp) + p[:nf] * ramp
            out = np.concatenate([out[:-nf], mixed, p[nf:]])
        else:
            out = np.concatenate([out, p])
    return out


VOICE = {"pitch": 1.0, "formants": 1.0}   # cambiato da build_voice per la voce femminile


def syllable(s, tone):
    base = 150.0
    curves = {"f": (152, 140), "r": (138, 205), "d": (178, 118)}
    fa, fb = curves[tone]
    fa *= VOICE["pitch"]
    fb *= VOICE["pitch"]
    onset, vowel, coda = parse(s)
    if onset == "mm":
        y = seg_voiced(0.32, fa, fb, (260, 1000, 2300), 0.6, 0.03, 0.08)
        return y
    vf = tuple(x * VOICE["formants"] for x in VOWELS[vowel])
    parts = []
    if onset:
        parts.append(consonant(onset, fa, vf, True))
    vdur = 0.15 if coda else 0.17
    parts.append(seg_voiced(vdur, fa, fb, vf, 1.0, 0.015, 0.03 if coda else 0.06))
    if coda:
        parts.append(consonant(coda, fb, vf, False))
    y = crossfade_concat(parts)
    y = y / (np.max(np.abs(y)) + 1e-9) * 0.85
    # leggera "stanza"
    tail = np.zeros(int(0.03 * VSR))
    return np.concatenate([y, tail])


def build_voice():
    """Due banchi di sillabe: maschile (voce/) e femminile (voce_f/), stesso ritmo,
    altezza e risonanze diverse. Così nel gioco l'altezza si tocca appena e
    tutti parlano alla stessa velocità."""
    with open(os.path.join(ROOT, "data", "lingua.json"), encoding="utf-8") as f:
        lingua = json.load(f)
    syll = sorted({s for w in lingua["parole"].values() for s in w["sillabe"]})
    for folder, pitch, form in [("voce", 0.8, 0.95), ("voce_f", 1.42, 1.16)]:
        VOICE["pitch"] = pitch
        VOICE["formants"] = form
        d = os.path.join(OUT, folder)
        os.makedirs(d, exist_ok=True)
        for s in syll:
            for tone in "frd":
                write_wav(os.path.join(d, f"{s}_{tone}.wav"), syllable(s, tone), VSR)
    VOICE["pitch"] = 1.0
    VOICE["formants"] = 1.0
    print(f"voce: {len(syll)} sillabe x 3 toni x 2 voci")


# =============================================================================
#  EFFETTI
# =============================================================================
SSR = 44100


def t_axis(dur, sr=SSR):
    return np.arange(int(dur * sr)) / sr


def reverb(x, sr, mix=0.3, size=1.0):
    """Riverbero semplice: comb in parallelo + allpass in serie."""
    y = np.zeros(len(x))
    for d, g in [(0.0297, 0.77), (0.0371, 0.75), (0.0411, 0.73), (0.0437, 0.71)]:
        n = int(d * size * sr)
        a = np.zeros(n + 1)
        a[0] = 1
        a[n] = -g
        y += lfilter([1], a, x)
    for d, g in [(0.005, 0.7), (0.0017, 0.7)]:
        n = int(d * sr)
        b = np.zeros(n + 1)
        b[0] = -g
        b[n] = 1
        a = np.zeros(n + 1)
        a[0] = 1
        a[n] = -g
        y = lfilter(b, a, y)
    y /= (np.max(np.abs(y)) + 1e-9)
    xm = np.max(np.abs(x)) + 1e-9
    return x * (1 - mix) + y * xm * mix


def bell(freq, dur, sr, detune_cents=0.0, decay=1.1):
    """Nota di carillon: parziali inarmoniche con decadimento esponenziale."""
    t = t_axis(dur, sr)
    f = freq * 2 ** (detune_cents / 1200)
    y = np.zeros(len(t))
    for ratio, amp, dk in [(1.0, 1.0, 1.0), (2.0, 0.25, 1.8), (3.98, 0.32, 3.0), (9.2, 0.12, 6.0), (14.1, 0.05, 9.0)]:
        y += amp * np.sin(2 * np.pi * f * ratio * t + RNG.uniform(0, 6.28)) * np.exp(-t * dk / decay)
    att = np.minimum(1, t / 0.003)
    return y * att


def sfx():
    d = os.path.join(OUT, "sfx")
    os.makedirs(d, exist_ok=True)
    sr = SSR
    # passaggio del mouse: tic di macchina da scrivere attutito
    t = t_axis(0.06)
    hover = highpass(noise(len(t)), 2500, sr) * np.exp(-t * 180) * 0.5 + np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 90) * 0.25
    write_wav(os.path.join(d, "ui_hover.wav"), hover * 0.5, sr)
    # clic: tasto pesante + nota di carillon sommessa
    t = t_axis(0.5)
    thock = np.sin(2 * np.pi * (380 - 140 * np.minimum(t / 0.05, 1)) * t) * np.exp(-t * 40)
    thock += lowpass(noise(len(t)), 2500, sr) * np.exp(-t * 120) * 0.6
    tick = bell(1318.5, 0.5, sr, -18, 0.5) * 0.18
    write_wav(os.path.join(d, "ui_click.wav"), reverb(thock * 0.7 + tick, sr, 0.25, 0.6), sr)
    # campione colore
    t = t_axis(0.12)
    plip = np.sin(2 * np.pi * (900 + 500 * t / 0.12) * t) * np.exp(-t * 35) * 0.4
    write_wav(os.path.join(d, "ui_swatch.wav"), plip, sr)
    # inizia a vivere: swell al contrario, colpo grave, accordo di carillon stonato
    t = t_axis(4.0)
    swell = bandpass(noise(int(1.2 * sr)), 800, 6000, sr) * np.linspace(0, 1, int(1.2 * sr)) ** 3
    boom = np.sin(2 * np.pi * (55 - 15 * np.minimum(t / 1.5, 1)) * t) * np.exp(-t * 1.4)
    chord = sum(bell(f, 4.0, sr, RNG.uniform(-25, 25), 1.6) for f in (440.0, 523.25, 659.25, 830.6)) * 0.22
    start = np.zeros(len(t) + len(swell))
    start[: len(swell)] += swell * 0.35
    start[len(swell):] += boom * 0.9 + chord
    write_wav(os.path.join(d, "ui_start.wav"), reverb(start, sr, 0.35, 1.4), sr)
    # spavento 1: stridio di archi a cluster
    t = t_axis(0.9)
    screech = np.zeros(len(t))
    for f in (1567, 1661, 1760, 1864):
        ph = 2 * np.pi * f * t + 0.003 * np.sin(2 * np.pi * 7 * t) * f
        screech += ((ph / np.pi) % 2 - 1)  # dente di sega
    screech = bandpass(screech, 1200, 6000, sr) * np.exp(-t * 4.0) * np.minimum(1, t / 0.01)
    write_wav(os.path.join(d, "sting_1.wav"), reverb(screech, sr, 0.4, 1.2), sr)
    # spavento 2: colpo sordo + respiro
    t = t_axis(1.4)
    thud = np.sin(2 * np.pi * (70 - 30 * np.minimum(t / 0.3, 1)) * t) * np.exp(-t * 6)
    breath = bandpass(noise(len(t)), 500, 2200, sr) * np.sin(np.pi * np.minimum(t / 1.4, 1)) ** 2 * 0.35
    write_wav(os.path.join(d, "sting_2.wav"), reverb(thud + breath, sr, 0.3), sr)
    # spavento 3: scarica di statico con tono distorto
    t = t_axis(0.6)
    static = noise(len(t)) * (RNG.random(len(t)) < 0.35) * 0.6
    tone = np.tanh(4 * np.sin(2 * np.pi * 98 * t)) * 0.4
    write_wav(os.path.join(d, "sting_3.wav"), (static + tone) * np.exp(-t * 4), sr)
    print("effetti: 7")


# =============================================================================
#  SUONI DEGLI EVENTI (generatore separato: non cambia gli altri file)
# =============================================================================
HRNG = np.random.default_rng(6166)


def hnoise(n):
    return HRNG.standard_normal(n)


def ghost_voice(dur, f0_pts, vowels, sr, breath=0.25, wobble=0.03, rate=4.5):
    """Voce femminile lamentosa: f0 per punti, vocali in dissolvenza, coro stonato."""
    n = int(dur * sr)
    t = np.arange(n) / sr
    xs = np.linspace(0, 1, len(f0_pts))
    f0 = np.interp(np.linspace(0, 1, n), xs, f0_pts)
    f0 = f0 * (1 + wobble * np.sin(2 * np.pi * rate * t) + 0.01 * np.sin(2 * np.pi * 0.7 * t))
    out = np.zeros(n)
    for det in (1.0, 1.013, 0.988):
        ph = 2 * np.pi * np.cumsum(f0 * det) / sr
        src = np.zeros(n)
        kmax = int(5000 / max(f0.min() * det, 60))
        for k in range(1, kmax + 1):
            src += np.sin(k * ph + HRNG.uniform(0, 6.28)) / (k ** 1.3)
        src += breath * hnoise(n)
        mix = np.zeros(n)
        w = np.linspace(0, 1, n)
        nv = len(vowels)
        for i, v in enumerate(vowels):
            c = i / max(nv - 1, 1)
            wt = np.clip(1 - np.abs(w - c) * max(nv - 1, 1), 0, 1) if nv > 1 else np.ones(n)
            mix += formant_filter(src, VOWELS[v], sr) * wt
        out += mix
    out /= np.max(np.abs(out)) + 1e-9
    return out


def horror_sfx():
    d = os.path.join(OUT, "sfx")
    os.makedirs(d, exist_ok=True)
    sr = SSR
    # lamenti del fantasma
    for name, dur, pts, vw in [("lamento_1", 3.6, [300, 320, 260, 210], "ou"),
                               ("lamento_2", 4.2, [220, 330, 350, 240, 180], "aou"),
                               ("lamento_3", 2.8, [420, 380, 300], "eo")]:
        v = ghost_voice(dur, pts, list(vw), sr, breath=0.35)
        n = len(v)
        e = np.sin(np.pi * np.linspace(0, 1, n)) ** 1.2
        y = lowpass(v * e, 4500, sr)
        write_wav(os.path.join(d, name + ".wav"), reverb(np.concatenate([y, np.zeros(int(1.2 * sr))]), sr, 0.55, 1.8) * 0.9, sr)
    # urlo
    v = ghost_voice(1.7, [600, 1050, 1150, 900, 620], ["a", "e", "a"], sr, breath=0.6, wobble=0.06, rate=11)
    n = len(v)
    e = np.minimum(1, np.arange(n) / (0.04 * sr)) * np.exp(-np.maximum(0, np.arange(n) / sr - 1.0) * 5)
    scream = np.tanh(v * e * 2.5)
    write_wav(os.path.join(d, "urlo.wav"), reverb(np.concatenate([scream, np.zeros(int(sr))]), sr, 0.4, 1.4), sr)
    # jumpscare: urlo + stridio di archi + colpo + rumore, tutto saturato
    t = t_axis(1.5)
    n = len(t)
    v2 = ghost_voice(1.5, [900, 1300, 1250, 800], ["a", "e"], sr, breath=0.8, wobble=0.08, rate=13)
    screech = np.zeros(n)
    for f in (1480, 1567, 1661, 1760, 2093):
        ph = 2 * np.pi * f * t + 0.004 * np.sin(2 * np.pi * 9 * t) * f
        screech += (ph / np.pi) % 2 - 1
    screech = bandpass(screech, 1000, 7000, sr)
    screech /= np.max(np.abs(screech)) + 1e-9
    boom = np.sin(2 * np.pi * (60 - 25 * np.minimum(t / 0.4, 1)) * t) * np.exp(-t * 3)
    burst = hnoise(n) * np.exp(-t * 9)
    env = np.minimum(1, t / 0.008) * np.exp(-np.maximum(0, t - 0.7) * 4)
    js = np.tanh((v2 * 0.9 + screech * 0.7 + boom * 1.2 + burst * 0.5) * env * 2.2)
    write_wav(os.path.join(d, "jumpscare.wav"), reverb(js, sr, 0.25, 1.0), sr)
    # respiro vicinissimo
    parts = []
    for dur, lo, hi in [(1.1, 400, 2600), (0.35, 0, 0), (1.4, 250, 1800), (0.4, 0, 0)]:
        k = int(dur * sr)
        if lo == 0:
            parts.append(np.zeros(k))
            continue
        b = bandpass(hnoise(k), lo, hi, sr) * np.sin(np.pi * np.linspace(0, 1, k)) ** 2
        rasp = np.sin(2 * np.pi * 70 * np.arange(k) / sr) * (HRNG.random(k) < 0.08) * 0.3
        parts.append(b / (np.max(np.abs(b)) + 1e-9) + rasp * np.sin(np.pi * np.linspace(0, 1, k)))
    write_wav(os.path.join(d, "respiro.wav"), lowpass(np.concatenate(parts), 2800, sr) * 0.7, sr)
    # tre colpi alla porta
    out = np.zeros(int(1.8 * sr))
    for i, at in enumerate((0.0, 0.32, 0.64)):
        k = int(0.3 * sr)
        tt = np.arange(k) / sr
        knock = np.sin(2 * np.pi * 150 * tt) * np.exp(-tt * 28) + np.sin(2 * np.pi * 410 * tt) * np.exp(-tt * 50) * 0.4
        knock += lowpass(hnoise(k), 3000, sr) * np.exp(-tt * 150) * 0.5
        s0 = int(at * sr)
        out[s0:s0 + k] += knock * (1.0 - i * 0.1)
    write_wav(os.path.join(d, "bussare.wav"), reverb(out, sr, 0.35, 1.3), sr)
    # porta che sbatte
    t = t_axis(1.6)
    slam = np.sin(2 * np.pi * (85 - 30 * np.minimum(t / 0.2, 1)) * t) * np.exp(-t * 7)
    slam += lowpass(hnoise(len(t)), 1800, sr) * np.exp(-t * 25) * 0.8
    rattle = bandpass(hnoise(len(t)), 900, 3500, sr) * (np.sin(2 * np.pi * 23 * t) > 0.6) * np.exp(-t * 5) * 0.25
    write_wav(os.path.join(d, "porta.wav"), reverb(slam + rattle, sr, 0.4, 1.6), sr)
    # sussurro: rumore modellato da vocali, a sillabe
    segs = []
    for v in "eaiouai":
        k = int(HRNG.uniform(0.12, 0.22) * sr)
        b = formant_filter(hnoise(k), VOWELS[v], sr)
        b = highpass(b, 900, sr)
        segs.append(b / (np.max(np.abs(b)) + 1e-9) * np.sin(np.pi * np.linspace(0, 1, k)) ** 1.5)
        segs.append(highpass(hnoise(int(0.05 * sr)), 4000, sr) * 0.3)
    w = np.concatenate(segs)
    write_wav(os.path.join(d, "sussurro.wav"), reverb(w * 0.6, sr, 0.45, 1.5), sr)
    # ronzio dell'astronave (loop perfetto di 4 s)
    L = 4.0
    t = t_axis(L)
    hum = np.sin(2 * np.pi * 55 * t) * 0.5 + np.sin(2 * np.pi * 110.5 * t) * 0.3 + np.sin(2 * np.pi * 165 * t) * 0.12
    hum *= 0.75 + 0.25 * np.sin(2 * np.pi * 2.0 * t)
    f = 400 + 70 * np.sin(2 * np.pi * 0.75 * t)
    theremin = np.sin(2 * np.pi * np.cumsum(f) / sr) * 0.22 * (0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * t))
    sh = np.sin(2 * np.pi * 1320 * t + 3 * np.sin(2 * np.pi * 6 * t)) * 0.04
    write_wav(os.path.join(d, "ufo_ronzio.wav"), (hum + theremin + sh) * 0.8, sr)
    # verso alieno: cinguettio a scatti
    t = t_axis(0.9)
    n = len(t)
    gate = (np.sin(2 * np.pi * 14 * t) > 0.2).astype(float)
    gate = lowpass(gate, 120, sr)
    f = 900 + 600 * np.sin(2 * np.pi * 3.3 * t) + 300 * HRNG.standard_normal(n).cumsum() / np.sqrt(n)
    chirp = np.sin(2 * np.pi * np.cumsum(f) / sr) + 0.4 * np.sin(4 * np.pi * np.cumsum(f) / sr)
    clicks = (HRNG.random(n) < 0.004) * HRNG.uniform(-1, 1, n)
    al = chirp * gate * 0.6 + highpass(clicks, 2000, sr) * 2
    al *= np.sin(np.pi * np.linspace(0, 1, n)) ** 0.5
    write_wav(os.path.join(d, "alieno.wav"), reverb(al, sr, 0.3, 0.8), sr)
    # raggio traente
    t = t_axis(2.6)
    f = 180 + 900 * (t / 2.6) ** 1.5
    beam = np.sin(2 * np.pi * np.cumsum(f) / sr) * 0.5 + np.sin(2 * np.pi * np.cumsum(f * 1.5) / sr) * 0.25
    beam *= 0.7 + 0.3 * np.sin(2 * np.pi * 18 * t)
    beam += bandpass(hnoise(len(t)), 2000, 8000, sr) * 0.15
    beam *= np.minimum(1, t / 0.2) * np.minimum(1, (2.6 - t) / 0.4)
    write_wav(os.path.join(d, "raggio.wav"), reverb(beam, sr, 0.3), sr)
    print("effetti degli eventi: 13")


# =============================================================================
#  OROLOGIO A PENDOLO E SIGNOR MEZZANOTTE
# =============================================================================
CRNG = np.random.default_rng(1200)


def clock_sfx():
    d = os.path.join(OUT, "sfx")
    sr = SSR
    # rintocco: campana stonata (parziali inarmoniche), un "risucchio" al
    # contrario prima del colpo e un ronzio grave che resta
    dur = 3.4
    t = t_axis(dur)
    f0 = 98.0
    bell = np.zeros(len(t))
    for ratio, amp, dec in [(0.5, 0.9, 0.7), (1.0, 1.0, 1.1), (1.183, 0.7, 1.6), (1.506, 0.5, 2.2),
                            (2.0, 0.45, 2.8), (2.52, 0.35, 3.5), (2.97, 0.25, 4.5), (4.07, 0.15, 6.0)]:
        f = f0 * ratio * (1 + 0.004 * CRNG.standard_normal())
        bell += amp * np.sin(2 * np.pi * f * t + 0.4 * np.sin(2 * np.pi * 0.9 * t)) * np.exp(-t * dec * 0.55)
    bell *= np.minimum(1, t / 0.004)
    swell_n = int(0.45 * sr)
    sw = bell[:swell_n][::-1] * np.linspace(0, 0.35, swell_n) ** 2
    drone = np.sin(2 * np.pi * 49 * t) * 0.25 * np.exp(-t * 0.6) + np.sin(2 * np.pi * 51.3 * t) * 0.2 * np.exp(-t * 0.6)
    out = np.concatenate([sw, bell + drone])
    out = np.tanh(out * 0.9)
    write_wav(os.path.join(d, "rintocco.wav"), reverb(out, sr, 0.55, 2.2) * 0.9, sr)
    # tic-tac (loop di 1 s esatto)
    n = sr
    tt = np.zeros(n)
    for at, f in [(0.0, 2600), (0.5, 2100)]:
        k = int(0.03 * sr)
        x = np.arange(k) / sr
        tt[int(at * sr):int(at * sr) + k] += np.sin(2 * np.pi * f * x) * np.exp(-x * 160) + bandpass(CRNG.standard_normal(k), 1500, 6000, sr) * np.exp(-x * 260) * 0.4
    write_wav(os.path.join(d, "tic_tac.wav"), tt * 0.7, sr)
    # risatina: "eh-eh-eh" acuto e stonato
    segs = []
    for i in range(6):
        k = int(CRNG.uniform(0.09, 0.13) * sr)
        v = ghost_voice(k / sr, [520 + i * 25, 480 + i * 30], ["e"], sr, breath=0.5, wobble=0.05, rate=9)
        segs.append(v * np.sin(np.pi * np.linspace(0, 1, len(v))) ** 0.8)
        segs.append(np.zeros(int(0.06 * sr)))
    r = np.concatenate(segs)
    write_wav(os.path.join(d, "risatina.wav"), reverb(r * 0.8, sr, 0.4, 1.2), sr)
    print("effetti dell'orologio: 3")


# =============================================================================
#  IL MONDO CHE CROLLA: rumori lontani e convogli
# =============================================================================
DRNG = np.random.default_rng(2600)


def far(x, sr, cut=1800, wet=0.7):
    """Rende un suono "lontano": niente acuti, tanto riverbero, attacco morbido."""
    y = lowpass(x, cut, sr)
    y = reverb(np.concatenate([y, np.zeros(int(1.5 * sr))]), sr, wet, 2.6)
    return y / (np.max(np.abs(y)) + 1e-9) * 0.8


def decline_sfx():
    d = os.path.join(OUT, "sfx")
    sr = SSR
    # sirena che sale e scende (due cicli), con effetto doppler leggero
    t = t_axis(6.0)
    f = 650 + 300 * (0.5 - 0.5 * np.cos(2 * np.pi * t / 3.0))
    f *= 1 - 0.03 * t / 6.0
    sir = np.sin(2 * np.pi * np.cumsum(f) / sr) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / sr)
    sir *= np.minimum(1, t / 1.5) * np.minimum(1, (6.0 - t) / 2.0)
    write_wav(os.path.join(d, "sirena_lontana.wav"), far(sir, sr, 2200), sr)
    # allarme di casa: bip-bip insistente
    t = t_axis(5.0)
    gate = (np.sin(2 * np.pi * 2.6 * t) > 0).astype(float)
    al = np.sign(np.sin(2 * np.pi * 1450 * t)) * gate * 0.6
    al *= np.minimum(1, (5.0 - t) / 1.0)
    write_wav(os.path.join(d, "allarme_lontano.wav"), far(al, sr, 2500, 0.6), sr)
    # incidente: frenata, schianto di lamiere e vetri
    t = t_axis(2.6)
    n = len(t)
    skid = bandpass(DRNG.standard_normal(n), 1800, 4200, sr) * np.exp(-((t - 0.45) / 0.35) ** 2)
    crash = lowpass(DRNG.standard_normal(n), 900, sr) * (t > 0.75) * np.exp(-np.maximum(0, t - 0.75) * 4)
    boom = np.sin(2 * np.pi * 55 * t) * (t > 0.75) * np.exp(-np.maximum(0, t - 0.75) * 5)
    glass = bandpass(DRNG.standard_normal(n), 3000, 7000, sr) * (DRNG.random(n) < 0.02) * (t > 0.8) * np.exp(-np.maximum(0, t - 0.8) * 3)
    write_wav(os.path.join(d, "incidente_lontano.wav"), far(skid * 0.5 + crash + boom + glass * 2, sr, 2400, 0.55), sr)
    # urla lontane (più voci, sovrapposte)
    parts = []
    for k in range(3):
        v = ghost_voice(DRNG.uniform(0.8, 1.4), [DRNG.uniform(500, 700), DRNG.uniform(800, 1000), DRNG.uniform(500, 600)], ["a", "o"], sr, breath=0.7, wobble=0.07, rate=10)
        pad = np.zeros(int(DRNG.uniform(0.1, 0.9) * sr))
        parts.append(np.concatenate([pad, np.tanh(v * 2)]))
    L = max(len(p) for p in parts)
    mix = sum(np.pad(p, (0, L - len(p))) for p in parts)
    write_wav(os.path.join(d, "urla_lontane.wav"), far(mix, sr, 2000, 0.75), sr)
    # convoglio militare: motore diesel grave e pulsante (loop di 4 s)
    t = t_axis(4.0)
    rumble = np.sin(2 * np.pi * 38 * t) * 0.6 + np.sin(2 * np.pi * 76 * t) * 0.3 + np.sin(2 * np.pi * 114.5 * t) * 0.15
    rumble *= 0.75 + 0.25 * np.sin(2 * np.pi * 9.0 * t)
    rumble += lowpass(DRNG.standard_normal(len(t)), 400, sr) * 0.25
    write_wav(os.path.join(d, "convoglio.wav"), np.tanh(rumble * 1.3) * 0.8, sr)
    print("rumori del declino: 5")


# =============================================================================
#  MUSICA DEL MENÙ
# =============================================================================
def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def saw_pad(freqs, dur, sr):
    t = t_axis(dur, sr)
    y = np.zeros(len(t))
    for f in freqs:
        for det in (-7, 6):
            ff = f * 2 ** (det / 1200)
            y += ((2 * ff * t + RNG.uniform(0, 1)) % 2 - 1)
    y = lowpass(y, 700, sr, 2)
    a = np.minimum(1, t / 1.2)
    r = np.minimum(1, (dur - t) / 1.0)
    return y * a * np.clip(r, 0, 1) / (len(freqs) * 2)


def menu_music():
    sr = SSR
    bpm = 64
    beat = 60 / bpm
    bar = beat * 4
    chords = [  # (accordo, nota di basso)
        ([57, 60, 64], 45), ([57, 60, 64], 45), ([53, 57, 60], 41), ([53, 57, 60], 41),
        ([48, 52, 55], 48), ([48, 52, 55], 43), ([52, 56, 59], 40), ([52, 56, 59], 40),
    ]
    # melodia: (battito nel giro di 8 battute, nota midi, durata in battiti)
    motif = [
        (0, 76, 1), (1, 72, 1), (2, 69, 2), (4, 76, 1), (5, 77, 1), (6, 76, 2),
        (8, 77, 1), (9, 76, 1), (10, 72, 2), (12, 69, 1), (13, 72, 1), (14, 71, 2),
        (16, 72, 1), (17, 76, 1), (18, 79, 2), (20, 76, 1), (21, 72, 1), (22, 74, 2),
        (24, 71, 1), (25, 68, 1), (26, 71, 1.5), (28, 76, 3),
    ]
    cycles = 3
    total_bars = 8 * cycles
    L = total_bars * bar
    tail = 5.0
    n = int((L + tail) * sr)
    music = np.zeros(n)
    pads = np.zeros(n)

    def add(buf, start_s, y, gain=1.0):
        i = int(start_s * sr)
        j = min(n, i + len(y))
        if i < n:
            buf[i:j] += y[: j - i] * gain

    for c in range(cycles):
        base = c * 8 * bar
        for b, (ch, bass) in enumerate(chords):
            freqs = [midi(x) for x in ch]
            if c == 2 and b >= 6:
                freqs = [midi(x) for x in [52, 56, 59, 62]]  # E7 con la settima che stride
            add(pads, base + b * bar, saw_pad(freqs, bar + 1.0, sr), 0.5)
            t = t_axis(bar + 1.0)
            add(pads, base + b * bar, np.sin(2 * np.pi * midi(bass - 12) * t) * np.minimum(1, t / 0.8) * np.exp(-t * 0.35), 0.35)
        for beat_i, note, dur in motif:
            if c == 2 and RNG.random() < 0.4:
                continue  # terzo giro più rado, "rotto"
            nn = note + (12 if c == 1 and beat_i < 16 else 0)
            detune = RNG.uniform(-22, 22)
            if (c, beat_i) in [(1, 9), (2, 21), (0, 25)]:
                nn += 1  # una nota sbagliata, un semitono sopra
                detune += 30
            when = base + beat_i * beat + RNG.uniform(-0.015, 0.03)
            add(music, when, bell(midi(nn), 3.0, sr, detune, 1.0 + dur * 0.3), 0.45)
            if RNG.random() < 0.25:
                add(music, when + beat * 0.5, bell(midi(nn - 12), 2.0, sr, detune, 0.8), 0.15)
    # swell al contrario prima di ogni giro
    for c in range(1, cycles):
        sw = bandpass(noise(int(2.5 * sr)), 300, 4000, sr) * np.linspace(0, 1, int(2.5 * sr)) ** 4
        add(pads, c * 8 * bar - 2.5, sw, 0.12)
    # sussurro lontano
    for when in (L * 0.31, L * 0.78):
        wn = int(2.2 * sr)
        w = bandpass(noise(wn), 1200, 3800, sr) * np.sin(np.pi * np.arange(wn) / wn) ** 2
        w *= 0.5 + 0.5 * np.sin(2 * np.pi * 5.5 * np.arange(wn) / sr)
        add(pads, when, w, 0.05)
    # ronzio grave
    t = t_axis(L + tail)
    drone = np.sin(2 * np.pi * 55 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * t / L * 3)) * 0.06
    mix = reverb(music, sr, 0.42, 1.6) + pads * 0.6 + drone
    # coda riportata all'inizio: il loop è senza stacchi
    nl = int(L * sr)
    out = mix[:nl].copy()
    out[: n - nl] += mix[nl:]
    # nastro che ondeggia (periodico sulla durata del loop)
    tt = np.arange(nl) / sr
    wow = 0.0035 * np.sin(2 * np.pi * tt * 9 / L) + 0.0015 * np.sin(2 * np.pi * tt * 23 / L)
    rate = 1 + wow
    pos = np.cumsum(rate) / sr
    pos = pos / pos[-1] * (nl - 1) / sr
    out = np.interp(pos * sr, np.arange(nl), out)
    # fruscio e crepitio da vinile
    hiss = lowpass(noise(nl), 5000, sr) * 0.006
    crackle = (RNG.random(nl) < 0.0004) * RNG.uniform(-0.25, 0.25, nl)
    out = out + hiss + highpass(crackle, 1500, sr)
    out = lowpass(out, 9000, sr)
    out /= np.max(np.abs(out)) + 1e-9
    out *= 0.8
    d = os.path.join(OUT, "musica")
    os.makedirs(d, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        w = os.path.join(tmp, "menu.wav")
        write_wav(w, out, sr)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "4", os.path.join(d, "menu.ogg")], check=True)
    print(f"musica: menu.ogg, {L:.1f} s")


# =============================================================================
#  MUSICHE DI COMPRA E COSTRUISCI (lounge rilassata, con qualche nota storta)
# =============================================================================
MRNG = np.random.default_rng(1999)


def epiano(freq, dur, sr, vel=1.0):
    """Piano elettrico: FM morbida con decadimento, un filo di tremolo."""
    t = t_axis(dur)
    mod = np.sin(2 * np.pi * freq * 1.0 * t) * (1.6 * np.exp(-t * 4.0) + 0.2)
    y = np.sin(2 * np.pi * freq * t + mod) * np.exp(-t * 1.6)
    y += 0.25 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t * 3.0)
    y *= np.minimum(1, t / 0.004) * (1 + 0.08 * np.sin(2 * np.pi * 5.0 * t))
    return y * vel


def pluck_bass(freq, dur, sr):
    t = t_axis(dur)
    y = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(4 * np.pi * freq * t) * np.exp(-t * 6)
    return y * np.minimum(1, t / 0.01) * np.exp(-t * 2.2)


def mode_music(name, bpm, chords, scale_top, swing=0.58, seed_shift=0):
    sr = SSR
    beat = 60 / bpm
    bar = beat * 4
    cycles = 4
    L = cycles * len(chords) * bar
    n = int((L + 4.0) * sr)
    keys = np.zeros(n)
    bass = np.zeros(n)
    drums = np.zeros(n)
    lead = np.zeros(n)
    rng = np.random.default_rng(1999 + seed_shift)

    def add(buf, start, y, g=1.0):
        i = int(start * sr)
        j = min(n, i + len(y))
        if 0 <= i < n:
            buf[i:j] += y[: j - i] * g

    hat = highpass(rng.standard_normal(int(0.06 * sr)), 6000, sr) * np.exp(-np.arange(int(0.06 * sr)) / sr * 60)
    kick_t = t_axis(0.3)
    kick = np.sin(2 * np.pi * (90 - 40 * np.minimum(kick_t / 0.12, 1)) * kick_t) * np.exp(-kick_t * 12)
    brush = bandpass(rng.standard_normal(int(0.25 * sr)), 1500, 7000, sr) * np.exp(-np.arange(int(0.25 * sr)) / sr * 14)
    for c in range(cycles):
        for b, (ch, root) in enumerate(chords):
            t0 = (c * len(chords) + b) * bar
            # accordi "comping" sui tempi in levare
            for hit in ([0, 2.5] if b % 2 == 0 else [0.5, 2, 3.5]):
                for k, m in enumerate(ch):
                    add(keys, t0 + hit * beat + k * 0.012, epiano(midi(m), 1.6, sr, 0.5), 0.22)
            # basso a passeggio
            walk = [root, root + 7, root + 12 if rng.random() < 0.5 else root + 5, root + 4]
            for k, m in enumerate(walk):
                add(bass, t0 + k * beat, pluck_bass(midi(m - 12), beat * 1.1, sr), 0.45)
            # batteria con le spazzole, ritmo swing
            for k in range(4):
                add(drums, t0 + k * beat, hat, 0.12)
                add(drums, t0 + (k + swing) * beat, hat, 0.07)
                if k in (1, 3):
                    add(drums, t0 + k * beat, brush, 0.18)
            add(drums, t0, kick, 0.35)
            add(drums, t0 + 2 * beat + (0.5 * beat if rng.random() < 0.3 else 0), kick, 0.25)
            # melodia a frasi, più fitta nel secondo e terzo giro
            if c > 0 and rng.random() < 0.8:
                pos = 0.0
                while pos < 4:
                    if rng.random() < 0.7:
                        m = rng.choice(ch) + 12 + rng.choice([0, 0, 2, -1, 12 if scale_top else 0])
                        det = rng.uniform(-8, 8)
                        if rng.random() < 0.06:
                            m += 1   # la nota storta
                            det += 25
                        add(lead, t0 + pos * beat, bell(midi(m), 1.4, sr, det, 0.9), 0.3)
                    pos += rng.choice([0.5, 0.5, 1.0, 1.5])
    mix = reverb(keys + lead, sr, 0.3, 1.2) + bass + drums
    nl = int(L * sr)
    out = mix[:nl].copy()
    out[: n - nl] += mix[nl:]
    tt = np.arange(nl) / sr
    pos = np.cumsum(1 + 0.002 * np.sin(2 * np.pi * tt * 7 / L)) / sr
    pos = pos / pos[-1] * (nl - 1) / sr
    out = np.interp(pos * sr, np.arange(nl), out)
    out += lowpass(rng.standard_normal(nl), 5000, sr) * 0.004
    # filtro "circolare" (tre copie, si tiene quella in mezzo): così la fine si
    # raccorda all'inizio senza scatti quando il brano riparte
    out = lowpass(np.concatenate([out, out, out]), 10000, sr)[nl:2 * nl]
    out /= np.max(np.abs(out)) + 1e-9
    out *= 0.75
    d = os.path.join(OUT, "musica")
    os.makedirs(d, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        w = os.path.join(tmp, name + ".wav")
        write_wav(w, out, sr)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "4", os.path.join(d, name + ".ogg")], check=True)
    print(f"musica: {name}.ogg, {L:.1f} s")


def buildbuy_music():
    # Compra: bossa lounge in Re (ii-V-I con settime e none)
    mode_music("compra", 96, [
        ([64, 67, 71, 74], 52), ([62, 66, 69, 72], 57), ([62, 66, 69, 73], 50), ([59, 62, 66, 69], 59),
        ([64, 67, 71, 74], 52), ([61, 65, 68, 71], 57), ([62, 66, 69, 73], 50), ([62, 66, 69, 73], 50),
    ], False)
    # Costruisci: più brillante e saltellante in Fa
    mode_music("costruisci", 118, [
        ([65, 69, 72, 76], 53), ([62, 65, 69, 72], 50), ([58, 62, 65, 69], 46), ([60, 64, 67, 70], 48),
        ([65, 69, 72, 76], 53), ([57, 60, 64, 67], 57), ([58, 62, 65, 69], 46), ([60, 64, 67, 70], 48),
    ], True, seed_shift=7)


def creepy_sfx():
    """Inquietudini della 0.8.2: passi in casa, telefono che squilla, radio."""
    rng = np.random.default_rng(8200)
    d = os.path.join(OUT, "sfx")
    sr = SSR
    # passi lenti sul pavimento di legno (4 passi, tonfo sordo + scricchiolio)
    out = np.zeros(int(3.2 * sr))
    for k in range(4):
        st = int((0.15 + k * 0.72 + rng.uniform(-0.04, 0.04)) * sr)
        n = int(0.35 * sr)
        tt = np.arange(n) / sr
        thud = np.sin(2 * np.pi * (70 + rng.uniform(-6, 6)) * tt) * np.exp(-tt * 28)
        knock = lowpass(rng.standard_normal(n), 600, sr) * np.exp(-tt * 40) * 0.8
        creak = bandpass(rng.standard_normal(n), 900, 1600, sr) * np.exp(-((tt - 0.12) / 0.06) ** 2) * (0.25 if k % 2 else 0.5)
        out[st:st + n] += (thud + knock + creak) * (0.9 if k % 2 == 0 else 0.75)
    write_wav(os.path.join(d, "passi.wav"), reverb(out * 0.8, sr, 0.25, 0.6), sr)
    # vecchio telefono a campanello: due squilli
    t = t_axis(4.2)
    gate = ((t % 3.0) < 1.6).astype(float) * (np.sin(2 * np.pi * 20 * t) > 0)
    ring = (np.sin(2 * np.pi * 1180 * t) + 0.6 * np.sin(2 * np.pi * 1520 * t) + 0.3 * np.sin(2 * np.pi * 2400 * t)) * gate
    write_wav(os.path.join(d, "squillo.wav"), lowpass(ring, 4200, sr) * 0.45, sr)
    # voce al telefono: sussurro filtrato come una cornetta
    v = ghost_voice(2.4, [180, 150, 165, 120], ["o", "e", "a", "o"], sr, breath=0.5, wobble=0.04, rate=6)
    write_wav(os.path.join(d, "voce_telefono.wav"), bandpass(np.tanh(v * 1.5), 350, 2800, sr) * 0.8, sr)
    # radio: fruscio tra le stazioni (loop)
    t = t_axis(3.0)
    hiss = bandpass(rng.standard_normal(len(t)), 600, 5000, sr) * (0.55 + 0.45 * np.sin(2 * np.pi * 0.7 * t) ** 2)
    whine = np.sin(2 * np.pi * (1200 + 300 * np.sin(2 * np.pi * 0.33 * t)) * t) * 0.05
    write_wav(os.path.join(d, "radio_fruscio.wav"), (hiss + whine) * 0.35, sr)
    # segnale di emergenza (tre toni lunghi e gelidi)
    t = t_axis(5.5)
    tone = np.zeros(len(t))
    for k, f0 in enumerate([853, 960, 853]):
        m = (t >= k * 1.7) & (t < k * 1.7 + 1.4)
        tone += (np.sin(2 * np.pi * f0 * t) + 0.5 * np.sin(2 * np.pi * f0 * 1.5 * t)) * m
    write_wav(os.path.join(d, "allerta.wav"), lowpass(tone, 3500, sr) * 0.4, sr)
    print("inquietudini: 5")


def fps_sfx():
    """Il sogno FPS: spari, ricariche, colpi, raccolte, sirena delle ondate."""
    rng = np.random.default_rng(8400)
    d = os.path.join(OUT, "sogno")
    os.makedirs(d, exist_ok=True)
    sr = SSR

    def shot(dur, body_f, crack_hi, boom, tail, seed):
        r = np.random.default_rng(seed)
        n = int(dur * sr)
        tt = np.arange(n) / sr
        crack = highpass(r.standard_normal(n), crack_hi, sr) * np.exp(-tt * 60)
        body = lowpass(r.standard_normal(n), body_f, sr) * np.exp(-tt * (18 / tail))
        thump = np.sin(2 * np.pi * (boom * np.exp(-tt * 6)) * tt) * np.exp(-tt * 14)
        x = np.tanh((crack * 0.9 + body * 1.4 + thump * 0.9) * 1.6)
        return reverb(x * 0.7, sr, 0.35, 1.4)

    write_wav(os.path.join(d, "pistola.wav"), shot(0.9, 2200, 2500, 110, 1.0, 1), sr)
    write_wav(os.path.join(d, "fucile.wav"), shot(1.4, 1200, 1800, 70, 1.8, 2), sr)
    write_wav(os.path.join(d, "mitra.wav"), shot(0.5, 2600, 3000, 120, 0.6, 3), sr)
    # ricarica: due scatti metallici
    out = np.zeros(int(0.9 * sr))
    for k, st in enumerate([0.08, 0.55]):
        n = int(0.12 * sr)
        tt = np.arange(n) / sr
        clk = bandpass(rng.standard_normal(n), 2500, 7000, sr) * np.exp(-tt * 90)
        clk += np.sin(2 * np.pi * (1800 + k * 600) * tt) * np.exp(-tt * 70) * 0.5
        out[int(st * sr):int(st * sr) + n] += clk
    write_wav(os.path.join(d, "ricarica.wav"), out * 0.6, sr)
    # caricatore vuoto
    n = int(0.15 * sr)
    tt = np.arange(n) / sr
    write_wav(os.path.join(d, "vuoto.wav"), np.sin(2 * np.pi * 2400 * tt) * np.exp(-tt * 80) * 0.4, sr)
    # colpo a segno su qualcosa di molle
    n = int(0.25 * sr)
    tt = np.arange(n) / sr
    hit = lowpass(rng.standard_normal(n), 900, sr) * np.exp(-tt * 30) + np.sin(2 * np.pi * 90 * tt) * np.exp(-tt * 25)
    write_wav(os.path.join(d, "colpito.wav"), np.tanh(hit * 1.5) * 0.6, sr)
    # mostro che muore: urlo che si spegne, rovesciato e filtrato
    v = ghost_voice(1.2, [320, 260, 140, 90], ["a", "o", "u", "u"], sr, breath=0.6, wobble=0.08, rate=9)
    write_wav(os.path.join(d, "mostro_muore.wav"), reverb(np.tanh(v * 2.2) * 0.7, sr, 0.4, 1.2), sr)
    # mostro ferito: grugnito
    v = ghost_voice(0.4, [180, 120], ["o", "u"], sr, breath=0.7, wobble=0.1, rate=12)
    write_wav(os.path.join(d, "mostro_colpito.wav"), np.tanh(v * 2.0) * 0.6, sr)
    # il giocatore viene ferito: respiro mozzato + tonfo
    n = int(0.45 * sr)
    tt = np.arange(n) / sr
    gasp = bandpass(rng.standard_normal(n), 500, 2500, sr) * np.exp(-((tt - 0.08) / 0.07) ** 2)
    thud = np.sin(2 * np.pi * 60 * tt) * np.exp(-tt * 18)
    write_wav(os.path.join(d, "ferito.wav"), (gasp * 0.7 + thud * 0.8) * 0.7, sr)
    # raccolta (munizioni, kit medico)
    t = t_axis(0.35)
    pick = (np.sin(2 * np.pi * 880 * t) * (t < 0.12) + np.sin(2 * np.pi * 1320 * t) * (t >= 0.12)) * np.exp(-t * 8)
    write_wav(os.path.join(d, "raccolta.wav"), pick * 0.4, sr)
    # sirena di inizio ondata: lamento che sale e scende
    t = t_axis(3.2)
    f = 380 + 260 * np.sin(np.pi * t / 3.2)
    ph = 2 * np.pi * np.cumsum(f) / sr
    siren = (np.sin(ph) + 0.4 * np.sin(2 * ph)) * np.minimum(1, t * 3) * np.minimum(1, (3.2 - t) * 2)
    write_wav(os.path.join(d, "ondata.wav"), reverb(lowpass(siren, 2500, sr) * 0.45, sr, 0.5, 2.0), sr)
    # proiettile alieno: ronzio che scende
    t = t_axis(0.5)
    zap = np.sin(2 * np.pi * (1400 * np.exp(-t * 5) + 200) * t) * np.exp(-t * 6)
    write_wav(os.path.join(d, "raggio_alieno.wav"), zap * 0.4, sr)
    # ronzio dei neon (loop)
    t = t_axis(2.0)
    hum = (np.sin(2 * np.pi * 100 * t) * 0.5 + np.sin(2 * np.pi * 200 * t) * 0.25 + np.sin(2 * np.pi * 300 * t) * 0.1) * (0.8 + 0.2 * np.sin(2 * np.pi * 0.5 * t))
    write_wav(os.path.join(d, "neon.wav"), hum * 0.12, sr)
    # risveglio di colpo
    t = t_axis(1.6)
    wake = bandpass(rng.standard_normal(len(t)), 300, 6000, sr) * np.exp(-t * 2.5) + np.sin(2 * np.pi * (900 * np.exp(-t * 2) + 60) * t) * np.exp(-t * 2) * 0.5
    write_wav(os.path.join(d, "risveglio.wav"), wake * 0.5, sr)
    print("sogno: 14")


def strike_sfx():
    """Serie di uccisioni del sogno: bombardieri, esplosioni, tetto a portellone, Canadair, fiamme."""
    rng = np.random.default_rng(8412)
    d = os.path.join(OUT, "sogno")
    os.makedirs(d, exist_ok=True)
    sr = SSR
    # bombardieri: rombo basso che arriva e se ne va
    t = t_axis(9.0)
    env = np.sin(np.pi * t / 9.0) ** 1.5
    drone = lowpass(rng.standard_normal(len(t)), 180, sr) * 2.5
    for f in (48, 52, 96):
        drone += np.sin(2 * np.pi * f * t + np.sin(2 * np.pi * 0.3 * t) * 2) * 0.35
    write_wav(os.path.join(d, "aereo.wav"), np.tanh(drone * env * 1.2) * 0.6, sr)
    # esplosione
    n = int(2.4 * sr)
    tt = np.arange(n) / sr
    boom = lowpass(rng.standard_normal(n), 400, sr) * np.exp(-tt * 2.2) * 3
    boom += np.sin(2 * np.pi * (60 * np.exp(-tt * 1.5) + 25) * tt) * np.exp(-tt * 3) * 1.2
    crack = highpass(rng.standard_normal(n), 1500, sr) * np.exp(-tt * 18)
    write_wav(os.path.join(d, "esplosione.wav"), reverb(np.tanh((boom + crack) * 1.4) * 0.8, sr, 0.5, 2.2), sr)
    # tetto a portellone: motore idraulico + lamiera che geme
    t = t_axis(3.8)
    hyd = (np.sin(2 * np.pi * 70 * t) * 0.4 + lowpass(rng.standard_normal(len(t)), 300, sr) * 0.8) * np.minimum(1, t * 3) * np.minimum(1, (3.8 - t) * 3)
    creak_f = 180 + 60 * np.sin(2 * np.pi * 0.7 * t)
    creak = np.sin(2 * np.pi * np.cumsum(creak_f) / sr) * (0.5 + 0.5 * np.sin(2 * np.pi * 13 * t)) * 0.25
    clunk = np.zeros(len(t))
    k = int(3.6 * sr)
    m = len(t) - k
    clunk[k:] = np.sin(2 * np.pi * 50 * np.arange(m) / sr) * np.exp(-np.arange(m) / sr * 20)
    write_wav(os.path.join(d, "portellone.wav"), reverb(np.tanh((hyd + creak + clunk) * 1.3) * 0.6, sr, 0.45, 1.6), sr)
    # Canadair: elica a pistoni, passa sopra
    t = t_axis(10.0)
    env = np.exp(-((t - 5.0) / 2.6) ** 2)
    prop = np.sign(np.sin(2 * np.pi * 38 * t)) * 0.3 + lowpass(rng.standard_normal(len(t)), 900, sr) * 0.6
    prop *= (0.7 + 0.3 * np.sin(2 * np.pi * 19 * t))
    write_wav(os.path.join(d, "canadair.wav"), np.tanh(lowpass(prop, 2200, sr) * env * 1.6) * 0.6, sr)
    # fiamme: ruggito (loop)
    t = t_axis(3.0)
    roar = lowpass(rng.standard_normal(len(t)), 700, sr) * (0.8 + 0.2 * np.sin(2 * np.pi * 3 * t)) + highpass(rng.standard_normal(len(t)), 3000, sr) * 0.08 * (rng.random(len(t)) < 0.02)
    write_wav(os.path.join(d, "fiamme.wav"), np.tanh(roar * 1.5) * 0.5, sr)
    # scaffale trascinato
    t = t_axis(0.7)
    scrape = bandpass(rng.standard_normal(len(t)), 200, 1800, sr) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t)) * np.minimum(1, t * 10) * np.minimum(1, (0.7 - t) * 6)
    write_wav(os.path.join(d, "scaffale.wav"), scrape * 0.5, sr)
    print("serie: 6")


def dream_life_sfx():
    """Il sogno: passi, salti, rimbalzi, versi dei mostri, urla, folla, musichetta del supermercato."""
    rng = np.random.default_rng(8433)
    d = os.path.join(OUT, "sogno")
    sr = SSR

    def burst(dur, lo, hi, decay, amp=0.5, seed=0):
        r = np.random.default_rng(seed)
        n = int(dur * sr)
        tt = np.arange(n) / sr
        return bandpass(r.standard_normal(n), lo, hi, sr) * np.exp(-tt * decay) * amp

    for i in range(3):
        x = burst(0.18, 150, 2500, 35, 0.6, 10 + i) + np.sin(2 * np.pi * 70 * np.arange(int(0.18 * sr)) / sr) * np.exp(-np.arange(int(0.18 * sr)) / sr * 40) * 0.4
        write_wav(os.path.join(d, "passo%d.wav" % i), x, sr)
    write_wav(os.path.join(d, "salto.wav"), burst(0.25, 300, 3000, 20, 0.35, 20), sr)
    n = int(0.3 * sr)
    tt = np.arange(n) / sr
    write_wav(os.path.join(d, "atterraggio.wav"), burst(0.3, 80, 1500, 18, 0.7, 21) + np.sin(2 * np.pi * 55 * tt) * np.exp(-tt * 20) * 0.6, sr)
    # cambio arma: due clic metallici
    out = np.zeros(int(0.35 * sr))
    for st, f in ((0.0, 3200), (0.18, 2400)):
        m = int(0.08 * sr)
        t2 = np.arange(m) / sr
        out[int(st * sr):int(st * sr) + m] += (np.sin(2 * np.pi * f * t2) * 0.4 + bandpass(rng.standard_normal(m), 2000, 8000, sr) * 0.5) * np.exp(-t2 * 80)
    write_wav(os.path.join(d, "cambio_arma.wav"), out * 0.6, sr)
    # impatto sul muro e rimbalzo
    write_wav(os.path.join(d, "impatto.wav"), burst(0.2, 800, 6000, 40, 0.6, 22), sr)
    t = t_axis(0.5)
    ric = np.sin(2 * np.pi * np.cumsum(3800 - 2600 * t) / sr) * np.exp(-t * 7) * 0.35 + burst(0.5, 2000, 7000, 30, 0.3, 23)
    write_wav(os.path.join(d, "rimbalzo.wav"), ric, sr)
    # mostro: verso basso e rantolante
    for i in range(3):
        v = ghost_voice(1.1 + i * 0.3, [110 + i * 20, 80, 95 + i * 10], ["o", "u", "a"], sr, breath=0.8, wobble=0.12, rate=7 + i)
        write_wav(os.path.join(d, "mostro_verso%d.wav" % i), reverb(np.tanh(v * 2.5) * 0.6, sr, 0.35, 1.0), sr)
    # attacco: fendente + ringhio
    t = t_axis(0.45)
    swipe = bandpass(rng.standard_normal(len(t)), 400, 3500, sr) * np.exp(-((t - 0.12) / 0.06) ** 2) * 0.8
    g = ghost_voice(0.45, [140, 100], ["a", "o"], sr, breath=0.9, wobble=0.2, rate=15)
    write_wav(os.path.join(d, "mostro_attacco.wav"), np.tanh((swipe + g[:len(swipe)] * 0.8) * 1.8) * 0.6, sr)
    # urla dei civili (spavento) e grido di morte
    for i in range(3):
        f0 = [520, 440, 330][i]
        v = ghost_voice(0.9, [f0, f0 * 1.15, f0 * 0.9], ["a", "a", "e"], sr, breath=0.35, wobble=0.04, rate=6)
        write_wav(os.path.join(d, "urlo%d.wav" % i), reverb(np.tanh(v * 2.0) * 0.55, sr, 0.3, 1.0), sr)
    v = ghost_voice(1.0, [420, 380, 260, 150], ["a", "a", "o", "u"], sr, breath=0.4, wobble=0.06, rate=5)
    write_wav(os.path.join(d, "urlo_morte.wav"), reverb(np.tanh(v * 2.0) * 0.55, sr, 0.3, 1.0), sr)
    n = int(0.5 * sr)
    tt = np.arange(n) / sr
    write_wav(os.path.join(d, "tonfo.wav"), (lowpass(rng.standard_normal(n), 300, sr) * np.exp(-tt * 14) + np.sin(2 * np.pi * 48 * tt) * np.exp(-tt * 12)) * 0.7, sr)
    # brusio della folla (loop)
    t = t_axis(6.0)
    crowd = np.zeros(len(t))
    for k in range(14):
        ph = rng.uniform(0, 6)
        f0 = rng.uniform(140, 260)
        env = np.clip(np.sin(2 * np.pi * rng.uniform(0.15, 0.4) * (t + ph)), 0, 1) ** 2
        syl = 0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(3, 5) * t)
        crowd += np.sin(2 * np.pi * f0 * t + 2 * np.sin(2 * np.pi * 4 * t)) * env * syl
    crowd = bandpass(crowd + rng.standard_normal(len(t)) * 0.3, 200, 1800, sr)
    crowd *= np.minimum(1, np.minimum(t, 6 - t) * 4)
    write_wav(os.path.join(d, "folla.wav"), crowd * 0.12, sr)
    # musichetta del supermercato (loop): piano elettrico allegro, un po' rovinato
    bpm = 104
    beat = 60.0 / bpm
    melody = [(72, 1), (76, 1), (79, 1), (76, 1), (74, 1), (77, 1), (81, 2), (79, 1), (76, 1), (72, 1), (74, 1), (76, 2), (72, 2),
              (69, 1), (72, 1), (76, 1), (74, 1), (72, 1), (71, 1), (72, 2), (67, 2), (69, 2), (72, 4)]
    chords = [(48, 52, 55), (53, 57, 60), (55, 59, 62), (48, 52, 55)]
    total = sum(dd for _, dd in melody) * beat
    t = t_axis(total)
    mus = np.zeros(len(t))
    pos = 0.0
    for note, dd in melody:
        f = 440 * 2 ** ((note - 69) / 12)
        a = int(pos * sr)
        b = min(len(t), int((pos + dd * beat) * sr))
        tt = np.arange(b - a) / sr
        mus[a:b] += (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(4 * np.pi * f * tt)) * np.exp(-tt * 2.2) * 0.4
        pos += dd * beat
    bar = 4 * beat
    for i in range(int(total / bar) + 1):
        ch = chords[i % len(chords)]
        a = int(i * bar * sr)
        b = min(len(t), int((i + 1) * bar * sr))
        tt = np.arange(b - a) / sr
        for nn in ch:
            f = 440 * 2 ** ((nn - 69) / 12)
            mus[a:b] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 0.8) * 0.12
    mus = lowpass(mus, 3500, sr) * (1 + 0.02 * np.sin(2 * np.pi * 0.7 * t))
    write_wav(os.path.join(d, "muzak.wav"), mus * 0.5, sr)
    # bip della cassa
    t = t_axis(0.12)
    write_wav(os.path.join(d, "bip.wav"), np.sin(2 * np.pi * 2900 * t) * np.minimum(1, (0.12 - t) * 60) * 0.3, sr)
    print("vita del sogno: ok")


def piano_sfx():
    """Note di pianoforte (Do3, Do4, Do5): il gioco le traspone per suonare i brani."""
    d = os.path.join(OUT, "sfx")
    sr = SSR
    for name, f0 in [("piano_c3", 130.81), ("piano_c4", 261.63), ("piano_c5", 523.25)]:
        t = t_axis(2.2)
        tone = np.zeros(len(t))
        for k, a in enumerate([1.0, 0.55, 0.3, 0.18, 0.1, 0.06, 0.04]):
            h = k + 1
            fk = f0 * h * (1.0 + 0.0004 * h * h)          # leggera inarmonicità delle corde
            tone += a * np.sin(2 * np.pi * fk * t) * np.exp(-t * (1.6 + h * 0.9))
        hammer = np.exp(-t * 90) * bandpass(np.random.default_rng(3).standard_normal(len(t)), 800, 4000, sr) * 0.15
        env = np.minimum(1.0, t / 0.004)
        write_wav(os.path.join(d, name + ".wav"), lowpass((tone + hammer) * env, 6000, sr) * 0.5, sr)
    print("pianoforte: 3")


def ambient_sfx():
    """Suoni d'ambiente (0.8.3): vento, pioggia, tuono, uccelli, grilli, cicale,
    gufo, cane lontano, campane della domenica, motore, clacson, porte, cassa."""
    rng = np.random.default_rng(8300)
    d = os.path.join(OUT, "sfx")
    sr = SSR

    def loopify(x, fade=0.4):
        n = int(fade * sr)
        head = x[:n].copy()
        x = x[n:]
        x[-n:] = x[-n:] * np.linspace(1, 0, n) + head * np.linspace(0, 1, n)
        return x

    # vento (loop): rumore filtrato con raffiche lente
    t = t_axis(8.4)
    w = lowpass(rng.standard_normal(len(t)), 500, sr) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.13 * t + 1.0) ** 2)
    w += bandpass(rng.standard_normal(len(t)), 700, 1600, sr) * 0.15 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.21 * t) ** 4)
    write_wav(os.path.join(d, "vento.wav"), loopify(w / np.max(np.abs(w)) * 0.5), sr)
    # pioggia (loop)
    t = t_axis(6.4)
    r = bandpass(rng.standard_normal(len(t)), 900, 7000, sr) * 0.35
    drops = np.zeros(len(t))
    for k in range(900):
        i = rng.integers(0, len(t) - 600)
        drops[i:i + 600] += np.exp(-np.arange(600) / 60) * rng.uniform(0.1, 0.5) * np.sin(np.arange(600) * rng.uniform(0.3, 0.9))
    write_wav(os.path.join(d, "pioggia.wav"), loopify(r + highpass(drops, 1500, sr) * 0.3), sr)
    # tuono
    t = t_axis(5.0)
    th = lowpass(rng.standard_normal(len(t)), 180, sr) * np.exp(-t * 0.9) * (1 + 0.6 * np.sin(2 * np.pi * 1.3 * t))
    th[:int(0.15 * sr)] += bandpass(rng.standard_normal(int(0.15 * sr)), 300, 3000, sr) * np.exp(-np.arange(int(0.15 * sr)) / (0.03 * sr))
    write_wav(os.path.join(d, "tuono.wav"), reverb(th / np.max(np.abs(th)) * 0.9, sr, 0.4, 1.6), sr)
    # uccelli (loop): cinguettii sparsi
    t = t_axis(9.0)
    b = np.zeros(len(t))
    for k in range(26):
        st = rng.integers(0, len(t) - int(0.5 * sr))
        n = int(rng.uniform(0.06, 0.16) * sr)
        tt = np.arange(n) / sr
        f0 = rng.uniform(2800, 5200)
        sweep = f0 + np.sin(2 * np.pi * rng.uniform(15, 40) * tt) * rng.uniform(300, 900)
        chirp = np.sin(2 * np.pi * np.cumsum(sweep) / sr) * np.sin(np.pi * tt / tt[-1]) ** 2
        for rep in range(rng.integers(1, 4)):
            o = st + rep * int(0.13 * sr)
            if o + n < len(b):
                b[o:o + n] += chirp * rng.uniform(0.2, 0.6)
    write_wav(os.path.join(d, "uccelli.wav"), loopify(reverb(b, sr, 0.2, 0.8) * 0.5), sr)
    # grilli (loop)
    t = t_axis(4.8)
    g = np.sin(2 * np.pi * 4300 * t) * ((np.sin(2 * np.pi * 30 * t) > 0.3) * (np.sin(2 * np.pi * 1.6 * t) > -0.2))
    g += np.sin(2 * np.pi * 3900 * t) * ((np.sin(2 * np.pi * 27 * t + 1) > 0.4) * (np.sin(2 * np.pi * 1.1 * t + 2) > 0.0)) * 0.6
    write_wav(os.path.join(d, "grilli.wav"), loopify(lowpass(g, 6000, sr) * 0.18), sr)
    # cicale (loop): ronzio pulsante
    t = t_axis(6.0)
    c = bandpass(rng.standard_normal(len(t)), 4500, 7500, sr) * (0.6 + 0.4 * np.sin(2 * np.pi * 85 * t)) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.25 * t))
    write_wav(os.path.join(d, "cicale.wav"), loopify(c / np.max(np.abs(c)) * 0.3), sr)
    # gufo: "uh... uh-uh-uuuh"
    out = np.zeros(int(2.6 * sr))
    for st, dur in [(0.0, 0.35), (0.7, 0.18), (0.95, 0.18), (1.2, 0.6)]:
        n = int(dur * sr)
        tt = np.arange(n) / sr
        f = 380 - 40 * tt / dur
        hoot = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.sin(np.pi * tt / dur) ** 1.5
        hoot += bandpass(rng.standard_normal(n), 300, 900, sr) * 0.1
        out[int(st * sr):int(st * sr) + n] += hoot
    write_wav(os.path.join(d, "gufo.wav"), reverb(out * 0.5, sr, 0.35, 1.4), sr)
    # cane lontano
    out = np.zeros(int(2.0 * sr))
    for st in [0.0, 0.45, 1.2]:
        n = int(0.22 * sr)
        tt = np.arange(n) / sr
        bark = np.tanh(3 * np.sin(2 * np.pi * (480 - 600 * tt) * tt)) * np.exp(-tt * 12) + bandpass(rng.standard_normal(n), 600, 2500, sr) * np.exp(-tt * 20) * 0.5
        out[int(st * sr):int(st * sr) + n] += bark
    write_wav(os.path.join(d, "cane.wav"), reverb(lowpass(out, 2200, sr) * 0.3, sr, 0.5, 2.0), sr)
    # campane della domenica
    t = t_axis(7.0)
    bell = np.zeros(len(t))
    for k, f0 in enumerate([392, 330, 392, 262, 330, 392]):
        st = int(k * 1.0 * sr)
        tt = np.arange(len(t) - st) / sr
        tone = sum(a * np.sin(2 * np.pi * f0 * m * tt) for a, m in [(1, 1), (0.6, 2.0), (0.4, 2.76), (0.25, 5.4)])
        bell[st:] += tone * np.exp(-tt * 1.4)
    write_wav(os.path.join(d, "campane.wav"), reverb(lowpass(bell, 3000, sr) / 6.0, sr, 0.5, 2.2), sr)
    # motore d'auto (loop): armoniche basse con ruvidità
    t = t_axis(3.0)
    f0 = 46.0
    eng = sum(a * np.sin(2 * np.pi * f0 * h * t + h) for h, a in [(1, 1.0), (2, 0.6), (3, 0.4), (4, 0.25), (6, 0.15)])
    eng *= 1 + 0.25 * np.sin(2 * np.pi * f0 * 0.5 * t)
    eng += lowpass(rng.standard_normal(len(t)), 900, sr) * 0.4
    write_wav(os.path.join(d, "motore.wav"), loopify(lowpass(eng, 1800, sr) / 3.0 * 0.6, 0.2), sr)
    # clacson da utilitaria: due colpi
    t = t_axis(0.9)
    gate = ((t < 0.22) | ((t > 0.36) & (t < 0.62))).astype(float)
    horn = (np.sign(np.sin(2 * np.pi * 420 * t)) + 0.7 * np.sign(np.sin(2 * np.pi * 520 * t))) * gate
    write_wav(os.path.join(d, "clacson.wav"), lowpass(horn, 2600, sr) * 0.22, sr)
    # porta che si apre e si chiude
    t = t_axis(1.3)
    creak = bandpass(rng.standard_normal(len(t)), 500, 1400, sr) * (np.sin(2 * np.pi * 22 * t) > 0.5) * np.exp(-((t - 0.25) / 0.18) ** 2) * 0.35
    thump = np.zeros(len(t))
    i = int(0.95 * sr)
    n = int(0.25 * sr)
    tt = np.arange(n) / sr
    thump[i:i + n] = (np.sin(2 * np.pi * 85 * tt) + lowpass(rng.standard_normal(n), 900, sr) * 0.6) * np.exp(-tt * 25)
    write_wav(os.path.join(d, "porta_passa.wav"), (creak + thump * 0.8) * 0.7, sr)
    # registratore di cassa (uscita) e moneta (entrata)
    t = t_axis(0.8)
    ding = (np.sin(2 * np.pi * 2093 * t) + 0.5 * np.sin(2 * np.pi * 4186 * t)) * np.exp(-t * 6) * (t > 0.22)
    clunk = lowpass(rng.standard_normal(len(t)), 1500, sr) * np.exp(-t * 30) * 0.6
    drawer = bandpass(rng.standard_normal(len(t)), 1200, 4000, sr) * np.exp(-((t - 0.12) / 0.04) ** 2) * 0.4
    write_wav(os.path.join(d, "cassa.wav"), (ding * 0.4 + clunk + drawer) * 0.6, sr)
    t = t_axis(0.35)
    coin = (np.sin(2 * np.pi * 2637 * t) + np.sin(2 * np.pi * 3520 * t) * (t > 0.08)) * np.exp(-t * 10)
    write_wav(os.path.join(d, "moneta.wav"), coin * 0.25, sr)
    print("ambiente: 15")


def visite_sfx():
    """Suoni delle visite: antifurto di casa, sirena della volante vicina, campanello."""
    d = os.path.join(OUT, "sfx")
    sr = SSR
    # antifurto: due toni alternati, forte e vicino
    t = t_axis(4.0)
    tone = np.where((t * 2.0) % 1.0 < 0.5, 1300.0, 950.0)
    al = np.sign(np.sin(2 * np.pi * np.cumsum(tone) / sr)) * 0.35
    al = lowpass(al, 5000, sr)
    al *= np.minimum(1, t / 0.05) * np.minimum(1, (4.0 - t) / 0.3)
    write_wav(os.path.join(d, "allarme.wav"), al, sr)
    # sirena della polizia che arriva: due toni all'italiana, volume che cresce
    t = t_axis(5.0)
    f = np.where((t / 0.7) % 2.0 < 1.0, 660.0, 880.0)
    sir = np.sin(2 * np.pi * np.cumsum(f) / sr) + 0.35 * np.sin(4 * np.pi * np.cumsum(f) / sr)
    sir *= 0.3 + 0.7 * np.minimum(1, t / 3.0)
    sir *= np.minimum(1, (5.0 - t) / 0.6)
    write_wav(os.path.join(d, "sirena.wav"), reverb(sir * 0.5, sr, 0.2, 0.6), sr)
    # campanello: din-don
    din = bell(988.0, 1.6, sr, decay=1.6)
    don = bell(784.0, 2.0, sr, decay=1.4)
    out = np.zeros(int(sr * 2.6))
    out[:len(din)] += din[:len(out)]
    k = int(sr * 0.55)
    out[k:k + len(don)] += don[:len(out) - k]
    write_wav(os.path.join(d, "campanello.wav"), out / (np.max(np.abs(out)) + 1e-6) * 0.6, sr)


if __name__ == "__main__":
    build_voice()
    sfx()
    menu_music()
    horror_sfx()
    clock_sfx()
    decline_sfx()
    buildbuy_music()
    creepy_sfx()
    piano_sfx()
    ambient_sfx()
    visite_sfx()
