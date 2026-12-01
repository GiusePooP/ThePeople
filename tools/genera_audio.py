#!/usr/bin/env python3
"""Genera tutto l'audio di The People partendo da zero (nessun campione esterno).

    python3 tools/genera_audio.py

Crea:
  assets/audio/voce/<sillaba>_<tono>.wav   sillabe del Popolese (tono f=piatto, r=sale, d=scende)
  assets/audio/sfx/*.wav                    suoni dell'interfaccia e spaventi
  assets/audio/musica/menu.ogg              musica del menù (carillon inquietante, in loop)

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


def syllable(s, tone):
    base = 150.0
    curves = {"f": (152, 140), "r": (138, 205), "d": (178, 118)}
    fa, fb = curves[tone]
    onset, vowel, coda = parse(s)
    if onset == "mm":
        y = seg_voiced(0.32, fa, fb, (260, 1000, 2300), 0.6, 0.03, 0.08)
        return y
    vf = VOWELS[vowel]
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
    with open(os.path.join(ROOT, "data", "lingua.json"), encoding="utf-8") as f:
        lingua = json.load(f)
    syll = sorted({s for w in lingua["parole"].values() for s in w["sillabe"]})
    d = os.path.join(OUT, "voce")
    os.makedirs(d, exist_ok=True)
    for s in syll:
        for tone in "frd":
            write_wav(os.path.join(d, f"{s}_{tone}.wav"), syllable(s, tone), VSR)
    print(f"voce: {len(syll)} sillabe x 3 toni")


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


if __name__ == "__main__":
    build_voice()
    sfx()
    menu_music()
