#!/usr/bin/env python3
"""Cavaldo soundtrack (KAN-093, KAN-094): original themes, each in four synced mixes.

A hypnotic lounge / psychedelic-jazz loop on warm analog-style synths: round bouncy bass, FM electric
piano stabs, detuned saw pads, a woozy vibrato lead, soft lo-fi drums, and a tape-wobble master.
Everything (chords, melody, sounds) is original and generated here; nothing is sampled or transcribed.

The four mixes share one timeline and have the same length, so the game plays them together
(AudioStreamSynchronized) and crossfades between them by screen:
  main   - title and map
  combat - fights: fuller drums, busier bass
  boss   - boss fights: combat plus a driving arpeggio and a gritty low layer
  calm   - shop, rest, rewards, summary: no drums, darker and softer

Themes (KAN-094): lounge (the KAN-093 piece), velvet, drift, jackpot. Each renders to
Assets/Audio/music/<theme>/<mix>.ogg; data/music.json picks which file each screen plays.

Usage: python3 tools/audio/generate_music.py [--theme NAME ...] [--out Assets/Audio/music] [--wav]
       python3 tools/audio/generate_music.py --trailer A|B|C [--out build/trailer_music]

Trailer cuts (KAN-153, docs/TRAILER.md): one theme's mixes switched on bar lines, with hits, as one
48 kHz WAV per trailer plus a cue sheet of the bar-snapped times for the edit.
Deterministic: same script, same files. Needs numpy + scipy, and ffmpeg for .ogg.
"""
import argparse, os, subprocess, wave
import numpy as np
from scipy import signal

SR = 44100
BARS = 32
# Set per theme by configure(): tempo, swing, loop length, the score and sound settings.
BPM = BEAT = BAR = L = SWING = 0.0
N = 0
T = {}
CHORDS, MELODY, COMP = [], [], []
rng = np.random.default_rng(93)


def configure(theme):
    """Points the module-level score and timing at one theme."""
    global BPM, BEAT, BAR, L, N, SWING, T, CHORDS, MELODY, COMP, rng
    T = dict(DEFAULTS, **theme)
    BPM = T["bpm"]
    BEAT = 60.0 / BPM
    BAR = 4 * BEAT
    L = BARS * BAR
    N = int(round(L * SR))
    SWING = T["swing"]
    A, B = T["A"], T["B"]
    CHORDS = A + A + B + A
    ma, ma2, mb = T["mel_A"], T.get("mel_A2") or T["mel_A"], T["mel_B"]
    MELODY = ([(b, bt, ln, m) for b, bt, ln, m in ma]
              + [(b + 8, bt, ln, m) for b, bt, ln, m in ma2]
              + [(b + 16, bt, ln, m) for b, bt, ln, m in mb]
              + [(b + 24, bt, ln, m) for b, bt, ln, m in ma])
    COMP = T["comp"]
    rng = np.random.default_rng(T["seed"])


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def snap(f):
    """An LFO rate with a whole number of cycles per loop, so the loop is seamless."""
    return max(1, round(f * L)) / L


def tpos(bar, beat):
    """Seconds from loop start; eighth-note off-beats are swung."""
    frac = beat % 1.0
    if abs(frac - 0.5) < 1e-6:
        beat = int(beat) + SWING
    return bar * BAR + beat * BEAT


def adsr(n, a, d, s, r, hold):
    """Attack/decay/sustain for `hold` seconds, then release; n samples total."""
    x = np.arange(n) / SR
    e = np.where(x < a, x / max(a, 1e-4), s + (1 - s) * np.exp(-(x - a) / max(d, 1e-4)))
    rel = x > hold
    e[rel] *= np.exp(-(x[rel] - hold) / max(r, 1e-4))
    return e


def lowpass(x, fc, order=2):
    sos = signal.butter(order, min(fc, SR * 0.45), "low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def highpass(x, fc, order=2):
    sos = signal.butter(order, fc, "high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def bandpass(x, lo, hi):
    sos = signal.butter(2, [lo, hi], "band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def saw(ph):
    return 2.0 * (ph % 1.0) - 1.0


def pulse(ph, duty):
    return np.where((ph % 1.0) < duty, 1.0, -1.0)


def phase(freq_arr):
    return np.cumsum(freq_arr) / SR


# ---- the score (original) ---------------------------------------------------------------------
# Chords per bar: (bass root MIDI, voicing MIDI notes). Two entries in a bar = half a bar each.
LOUNGE_A = [
    [(38, [53, 57, 60, 64])],              # Dm9
    [(38, [53, 57, 60, 64])],              # Dm9
    [(34, [50, 53, 57, 64])],              # Bbmaj7#11
    [(34, [50, 53, 57, 64])],
    [(31, [53, 57, 58, 62])],              # Gm9
    [(39, [55, 58, 62, 65])],              # Ebmaj9
    [(33, [50, 55, 57, 64])],              # A7sus4
    [(33, [49, 55, 58, 64])],              # A7b9
]
LOUNGE_B = [
    [(31, [58, 62, 65, 69])],              # Gm9
    [(36, [52, 58, 62, 64])],              # C9
    [(29, [57, 60, 64, 67])],              # Fmaj9
    [(34, [57, 62, 64, 65])],              # Bbmaj7#11
    [(40, [50, 55, 58, 62])],              # Em7b5
    [(33, [49, 55, 65, 67])],              # A7b13
    [(36, [50, 53, 57, 64])],              # Dm(add9)/C
    [(34, [56, 62, 64]), (33, [55, 61, 65])],  # Bb7#11 -> A7
]

# Lead melody: (bar within section, beat, length in beats, MIDI). Rests are simply gaps.
LOUNGE_MEL_A = [
    (0, 0, 1.5, 69), (0, 1.5, .5, 65), (0, 2, .5, 67), (0, 2.5, .5, 69), (0, 3, 1, 72),
    (1, 0, 2.5, 74), (1, 2.5, .5, 72), (1, 3, 1, 69),
    (2, 0, 1.5, 76), (2, 1.5, .5, 74), (2, 2, 1, 69), (2, 3, 1, 65),
    (3, 0, .5, 67), (3, .5, .5, 69), (3, 1, 3, 64),
    (4, 0, 1.5, 70), (4, 1.5, .5, 69), (4, 2, .5, 67), (4, 2.5, .5, 65), (4, 3, 1, 62),
    (5, 0, 1, 67), (5, 1, 1, 70), (5, 2, 2, 74),
    (6, 0, 1.5, 76), (6, 1.5, .5, 74), (6, 2, 2, 69),
    (7, 0, 1, 73), (7, 1, 1, 70), (7, 2, 1, 67), (7, 3, 1, 64),
]
LOUNGE_MEL_A2 = LOUNGE_MEL_A[:12] + [
    (3, 0, .5, 67), (3, .5, .5, 69), (3, 1, 1, 72), (3, 2, 2, 74),
    (4, 0, 1, 70), (4, 1, 1, 74), (4, 2, 2, 77),
    (5, 0, 1.5, 79), (5, 1.5, .5, 77), (5, 2, 2, 74),
    (6, 0, 1, 76), (6, 1, .5, 77), (6, 1.5, .5, 76), (6, 2, 2, 74),
    (7, 0, 2, 73), (7, 2, 1, 76), (7, 3, 1, 69),
]
LOUNGE_MEL_B = [
    (1, 2, .5, 76), (1, 2.5, .5, 77), (1, 3, 1, 79),
    (2, 0, 3, 81), (2, 3, 1, 79),
    (3, 0, 2, 76), (3, 2, 1, 74), (3, 3, 1, 69),
    (4, 0, 1.5, 70), (4, 1.5, .5, 69), (4, 2, 2, 67),
    (5, 0, 1.5, 77), (5, 1.5, .5, 76), (5, 2, 2, 73),
    (6, 0, 3, 74),
]
# Electric-piano comping rhythms (beats), cycled bar by bar.
LOUNGE_COMP = [[0.5, 2.5], [0.5, 1.5, 3.5], [0, 2.5, 3.5], [0.5, 2, 3.5]]


DEFAULTS = {"swing": 0.54, "seed": 93, "comp": LOUNGE_COMP, "comp_len": 0.45, "bass": "bounce", "groove": "lounge",
            "ep_bright": 1.8, "trem": 4.6, "vib_rate": 3.6, "vib_depth": 0.008, "glide": 0.045, "lead_saw": 0.45,
            "lead_duty": 0.32, "lead_cut": 2100, "echo_beats": 0.75, "pad_cut": 1100, "pad_gain": 1.0,
            "keys_gain": 1.0, "arp_oct": 0, "lead_gain": 1.0}

THEMES = {
    # KAN-093: hypnotic swung lounge in D minor.
    "lounge": {"bpm": 104, "A": LOUNGE_A, "B": LOUNGE_B, "mel_A": LOUNGE_MEL_A, "mel_A2": LOUNGE_MEL_A2,
               "mel_B": LOUNGE_MEL_B},

    # Velvet Hustle: funky A minor, a short call-and-answer hook that returns every 4 bars.
    "velvet": {
        "bpm": 112, "swing": 0.56, "seed": 7, "bass": "funk", "groove": "funk", "ep_bright": 2.4, "trem": 5.2,
        "vib_rate": 4.2, "lead_saw": 0.6, "lead_duty": 0.25, "lead_cut": 2400, "echo_beats": 0.5,
        "comp": [[0.5, 1.75, 3], [0.75, 2.5], [0.5, 1.5, 2.75], [0.25, 2.5, 3.5]], "comp_len": 0.3,
        "A": [
            [(33, [60, 64, 67, 71])], [(33, [60, 64, 67, 71])], [(29, [57, 60, 64, 67])], [(28, [56, 62, 67])],
            [(38, [53, 57, 60, 64])], [(31, [53, 59, 64])], [(36, [52, 55, 59, 64])], [(28, [56, 62, 65, 72])],
        ],
        "B": [
            [(29, [57, 60, 64, 67])], [(28, [55, 59, 62, 67])], [(38, [53, 57, 60, 65])], [(36, [52, 55, 59, 64])],
            [(35, [57, 62, 65])], [(28, [56, 59, 62])], [(33, [60, 64, 67, 71])], [(28, [56, 62, 65])],
        ],
        "mel_A": [
            (0, 0, .5, 76), (0, .5, .5, 76), (0, 1, .5, 79), (0, 1.5, 1, 81), (0, 2.5, .5, 79), (0, 3, 1, 76),
            (1, 0, .5, 74), (1, .5, .5, 76), (1, 1, 1, 72), (1, 2, 2, 69),
            (2, 0, 1, 84), (2, 1, .5, 81), (2, 1.5, .5, 79), (2, 2, 1, 77), (2, 3, 1, 76),
            (3, 0, 1, 80), (3, 1, 1, 83), (3, 2, 2, 76),
            (4, 0, .5, 77), (4, .5, .5, 77), (4, 1, .5, 81), (4, 1.5, 1, 84), (4, 2.5, .5, 81), (4, 3, 1, 77),
            (5, 0, .5, 76), (5, .5, .5, 79), (5, 1, 1, 74), (5, 2, 2, 71),
            (6, 0, 1.5, 79), (6, 1.5, .5, 76), (6, 2, 2, 72),
            (7, 0, 1, 80), (7, 1, 1, 77), (7, 2, 1, 76), (7, 3, 1, 74),
        ],
        "mel_B": [
            (0, 0, 2, 81), (0, 2, 2, 79), (1, 0, 3, 79), (1, 3, 1, 76), (2, 0, 2, 77), (2, 2, 2, 76),
            (3, 0, 4, 76), (4, 0, 1.5, 74), (4, 1.5, .5, 72), (4, 2, 2, 71), (5, 0, 2, 80), (5, 2, 2, 83),
            (6, 0, 3, 81), (7, 0, 1, 80), (7, 1, 1, 76), (7, 2, 2, 74),
        ],
    },

    # Neon Drift: slow dreamy E minor, long floating notes, half-time feel.
    "drift": {
        "bpm": 88, "swing": 0.52, "seed": 21, "bass": "float", "groove": "drift", "ep_bright": 1.2, "trem": 3.4,
        "vib_rate": 2.6, "vib_depth": 0.011, "glide": 0.09, "lead_saw": 0.25, "lead_duty": 0.45, "lead_cut": 1600,
        "echo_beats": 1.5, "pad_cut": 1400, "pad_gain": 1.25, "keys_gain": 0.8, "arp_oct": -12,
        "comp": [[0, 2.5], [1.5], [0.5, 3], [2]], "comp_len": 0.9,
        "A": [
            [(28, [55, 59, 62, 66])], [(28, [55, 59, 62, 66])], [(36, [52, 55, 59, 62])], [(36, [52, 55, 59, 62])],
            [(33, [55, 59, 60, 64])], [(38, [54, 57, 59, 64])], [(35, [54, 57, 62, 66])], [(35, [52, 57, 61, 66])],
        ],
        "B": [
            [(31, [54, 59, 62, 66])], [(30, [52, 57, 61, 64])], [(28, [55, 59, 62, 66])], [(33, [55, 61, 66])],
            [(36, [55, 59, 64])], [(35, [54, 57, 62, 66])], [(33, [55, 60, 64, 67])], [(35, [51, 57, 60, 63])],
        ],
        "mel_A": [
            (0, 0, 3, 71), (0, 3, 1, 74), (1, 0, 2, 78), (1, 2, 2, 76), (2, 0, 3, 74), (2, 3, 1, 71),
            (3, 0, 4, 67), (4, 0, 2, 76), (4, 2, 1, 72), (4, 3, 1, 71), (5, 0, 4, 69),
            (6, 0, 2, 74), (6, 2, 2, 71), (7, 0, 2, 69), (7, 2, 2, 75),
        ],
        "mel_B": [
            (0, 0, 4, 78), (1, 0, 2, 76), (1, 2, 2, 73), (2, 0, 3, 74), (2, 3, 1, 71), (3, 0, 4, 73),
            (4, 0, 2, 76), (4, 2, 2, 79), (5, 0, 3, 78), (6, 0, 2, 76), (6, 2, 2, 72), (7, 0, 4, 75),
        ],
    },

    # Jackpot Fever: fast straight-eighth G minor riff with four-on-the-floor in fights.
    "jackpot": {
        "bpm": 120, "swing": 0.5, "seed": 77, "bass": "drive", "groove": "drive", "ep_bright": 2.8, "trem": 6.0,
        "vib_rate": 4.8, "vib_depth": 0.006, "glide": 0.03, "lead_saw": 0.7, "lead_duty": 0.2, "lead_cut": 2600,
        "echo_beats": 0.75, "pad_cut": 1000, "pad_gain": 0.85,
        "comp": [[0.5, 1.5, 2.5, 3.5], [0.5, 1.5, 2.5, 3.5], [0.5, 2.5, 3], [0.5, 1.5, 2.5, 3.5]], "comp_len": 0.25,
        "A": [
            [(31, [58, 62, 65, 69])], [(31, [58, 62, 65, 69])], [(39, [55, 58, 62])], [(38, [54, 60, 65])],
            [(36, [55, 58, 62, 63])], [(29, [57, 63, 67])], [(34, [53, 57, 62])], [(38, [54, 60, 63])],
        ],
        "B": [
            [(39, [55, 58, 62])], [(38, [53, 57, 60, 65])], [(36, [55, 58, 63, 67])], [(34, [53, 57, 62])],
            [(33, [55, 60, 63, 67])], [(38, [54, 57, 60, 66])], [(31, [58, 62, 65, 69])], [(38, [54, 60, 65])],
        ],
        "mel_A": [
            (0, 0, .5, 74), (0, .5, .5, 77), (0, 1, .5, 79), (0, 1.5, .5, 77), (0, 2, 1, 74), (0, 3, .5, 70), (0, 3.5, .5, 72),
            (1, 0, 1.5, 74), (1, 2, .5, 79), (1, 2.5, .5, 81), (1, 3, 1, 82),
            (2, 0, .5, 79), (2, .5, .5, 77), (2, 1, 1, 74), (2, 2, 1, 75), (2, 3, 1, 79),
            (3, 0, 2, 78), (3, 2, 1, 72), (3, 3, 1, 69),
            (4, 0, .5, 75), (4, .5, .5, 79), (4, 1, .5, 82), (4, 1.5, .5, 79), (4, 2, 1, 75), (4, 3, .5, 74), (4, 3.5, .5, 72),
            (5, 0, 1.5, 69), (5, 2, .5, 72), (5, 2.5, .5, 75), (5, 3, 1, 77),
            (6, 0, 1, 74), (6, 1, 1, 77), (6, 2, 2, 81),
            (7, 0, 1, 78), (7, 1, 1, 75), (7, 2, 1, 72), (7, 3, 1, 66),
        ],
        "mel_B": [
            (0, 0, 2, 79), (0, 2, 2, 82), (1, 0, 2, 81), (1, 2, 2, 77), (2, 0, 2, 79), (2, 2, 1, 75), (2, 3, 1, 74),
            (3, 0, 4, 77), (4, 0, 1, 79), (4, 1, 1, 75), (4, 2, 2, 72), (5, 0, 2, 78), (5, 2, 2, 81),
            (6, 0, 3, 82), (6, 3, 1, 79), (7, 0, 1, 78), (7, 1, 1, 75), (7, 2, 1, 72), (7, 3, 1, 69),
        ],
    },
}


def chord_at(bar, beat):
    parts = CHORDS[bar % BARS]
    return parts[0] if len(parts) == 1 or beat < 2 else parts[1]


# ---- instruments -------------------------------------------------------------------------------
class Track:
    """A stereo buffer two loops long (+ tail); notes for both loops are written so the second
    loop carries the first one's tails, which makes the cut-out loop seamless."""

    def __init__(self):
        self.buf = np.zeros((2, 2 * N + SR * 4))

    def add(self, t0, x, pan=0.0):
        for cycle in (0, 1):
            i = int(round((t0 + cycle * L) * SR))
            if i >= self.buf.shape[1]:
                continue
            seg = x[: self.buf.shape[1] - i]
            gl, gr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
            self.buf[0, i:i + len(seg)] += seg * gl * 1.414
            self.buf[1, i:i + len(seg)] += seg * gr * 1.414

    def add_st(self, t0, x):
        for cycle in (0, 1):
            i = int(round((t0 + cycle * L) * SR))
            seg = x[:, : max(0, self.buf.shape[1] - i)]
            self.buf[:, i:i + seg.shape[1]] += seg

    def loop(self):
        return self.buf[:, N:2 * N]


def bass_note(m, dur, bright=1.0, grit=0.0):
    n = int((dur + 0.25) * SR)
    f = np.full(n, hz(m))
    ph = phase(f)
    x = 0.8 * np.sin(2 * np.pi * ph) + 0.35 * saw(ph)
    x = lowpass(x, 240 + 420 * bright, 2)
    if grit > 0:
        x += grit * lowpass(np.tanh(3 * saw(ph * 0.5)), 900) * 0.4
    return x * adsr(n, 0.006, 0.35, 0.55, 0.08, dur)


def epiano(m, dur, vel=1.0):
    """Two-operator FM electric piano: warm tine body plus a small bell on the attack."""
    n = int((dur + 1.2) * SR)
    x = np.arange(n) / SR
    f = hz(m)
    idx = T["ep_bright"] * np.exp(-x / 0.35) + 0.25
    mod = np.sin(2 * np.pi * f * x) * idx
    body = np.sin(2 * np.pi * f * x + mod)
    bell = 0.12 * np.sin(2 * np.pi * f * 14.0 * x) * np.exp(-x / 0.03)
    trem = 1.0 + 0.18 * np.sin(2 * np.pi * T["trem"] * x)
    return (body + bell) * adsr(n, 0.003, 0.9, 0.25, 0.35, dur) * trem * vel


def pad_note(m, dur, cutoff):
    """Stereo: four detuned saws, two per side, so the pad spreads wide."""
    n = int((dur + 1.0) * SR)
    out = np.zeros((2, n))
    for ch, pair in enumerate(((-9, 4), (-3, 10))):
        for cents in pair:
            ph = phase(np.full(n, hz(m) * 2 ** (cents / 1200)))
            out[ch] += saw(ph + rng.random())
    e = adsr(n, 0.55, 1.5, 0.75, 0.8, dur)
    return np.stack([highpass(lowpass(c / 2, cutoff, 2), 160) * e for c in out])


def lead_line(notes, dark=False):
    """The whole melody as one voice: glides between notes, delayed vibrato, pulse+saw blend."""
    n = 2 * N + SR * 4
    f = np.zeros(n)
    amp = np.zeros(n)
    last = None
    for cycle in (0, 1):
        for b, bt, ln, m in notes:
            t0 = tpos(b, bt) + cycle * L
            i0, i1 = int(t0 * SR), int((t0 + ln * BEAT * 0.94) * SR)
            k = np.arange(i1 - i0)
            target = hz(m)
            start = last if last is not None and abs(np.log2(last / target)) < 1.0 else target
            glide = 1 - np.exp(-k / (T["glide"] * SR))
            seg = start + (target - start) * glide
            vib_depth = T["vib_depth"] * np.clip((k / SR - 0.18) / 0.35, 0, 1)
            seg = seg * (1 + vib_depth * np.sin(2 * np.pi * T["vib_rate"] * k / SR))
            f[i0:i1] = seg
            env = np.minimum(1, k / (0.02 * SR)) * np.minimum(1, (i1 - i0 - k) / (0.06 * SR))
            amp[i0:i1] = np.maximum(amp[i0:i1], env)
            last = target
    f = np.where(f > 0, f, np.maximum.accumulate(np.where(f > 0, f, 0)) + 1)  # hold pitch in gaps
    ph = phase(f)
    mix = T["lead_saw"]
    x = (1 - mix) * pulse(ph, T["lead_duty"]) + mix * saw(ph + 0.25)
    x = lowpass(x, T["lead_cut"] * (0.62 if dark else 1.0), 2)
    amp = lowpass(amp, 30, 1)
    return x * amp


def kick():
    n = int(0.3 * SR)
    x = np.arange(n) / SR
    f = 45 + 75 * np.exp(-x / 0.04)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / 0.12)


def snare():
    n = int(0.22 * SR)
    x = np.arange(n) / SR
    return (bandpass(rng.uniform(-1, 1, n), 900, 5000) * np.exp(-x / 0.06) * 0.8
            + np.sin(2 * np.pi * 190 * x) * np.exp(-x / 0.04) * 0.5)


def hat(open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    x = np.arange(n) / SR
    return highpass(rng.uniform(-1, 1, n), 7000) * np.exp(-x / (0.07 if open_ else 0.015))


def arp_note(m, dur):
    n = int((dur + 0.1) * SR)
    ph = phase(np.full(n, hz(m)))
    x = lowpass(pulse(ph, 0.25), 1800, 2)
    return x * adsr(n, 0.002, 0.09, 0.2, 0.05, dur)


def pingpong(x):
    """Dotted-eighth echo bouncing left/right, dark and fading."""
    d = int(T["echo_beats"] * BEAT * SR)
    out = np.zeros((2, len(x)))
    tap = lowpass(x, 1800)
    for k in range(1, 6):
        g = 0.42 * 0.55 ** (k - 1)
        ch = (k + 1) % 2
        out[ch, d * k:] += tap[: len(x) - d * k] * g
    return out


def bass_pattern(style, root, nxt):
    """(beat, length in beats, MIDI) for one bar; `nxt` is the next bar's root."""
    app = nxt + (1 if nxt < root else -1)
    return {
        "bounce": [(0, 1.2, root), (1.5, .4, root + 12), (2.5, .4, root + 7), (3, .4, root), (3.5, .4, app)],
        "bounce_fill": [(0.75, .2, root), (2.75, .2, root + 12), (1, .3, root + 7)],
        "funk": [(0, .4, root), (0.75, .2, root), (1.5, .2, root + 12), (2, .4, root), (2.75, .2, root + 10),
                 (3, .4, root + 7), (3.5, .3, app)],
        "funk_fill": [(1, .2, root + 12), (2.5, .2, root), (3.25, .15, root + 12)],
        "float": [(0, 2.2, root), (2.5, .5, root + 12), (3, .9, root + 7)],
        "float_fill": [(1.5, .4, root + 7), (3.5, .4, app)],
        "drive": [(k * 0.5, .4, root + (12 if k % 4 == 3 else 0)) for k in range(7)] + [(3.5, .4, app)],
        "drive_fill": [(0.25, .15, root), (2.25, .15, root)],
    }[style]


GROOVES = {
    "lounge": {"soft_kick": (0, 2.5), "soft_snare": (3,), "hat": 1.0, "hat_step": 1,
               "full_kick": ((0, 2, 2.5), (0, 1.5, 2, 3.5)), "full_snare": (1, 3)},
    "funk":   {"soft_kick": (0, 1.75, 2.5), "soft_snare": (1, 3), "hat": 1.1, "hat_step": 1,
               "full_kick": ((0, 0.75, 2.5), (0, 1.75, 2.5, 3.25)), "full_snare": (1, 3), "clap": True},
    "drift":  {"soft_kick": (0,), "soft_snare": (2,), "hat": 0.7, "hat_step": 2,
               "full_kick": ((0, 2.5), (0, 1.5)), "full_snare": (2,)},
    "drive":  {"soft_kick": (0, 2), "soft_snare": (1, 3), "hat": 1.0, "hat_step": 1,
               "full_kick": ((0, 1, 2, 3), (0, 1, 2, 3, 3.5)), "full_snare": (1, 3), "clap": True},
}


# ---- stems -------------------------------------------------------------------------------------
def stems():
    s = {k: Track() for k in ["bass", "bass_busy", "bass_grit", "keys", "pad", "pad_dark", "lead", "lead_dark",
                              "drums_soft", "drums_full", "arp"]}
    for bar in range(BARS):
        for half, (root, voicing) in enumerate(CHORDS[bar]):
            span = 4 / len(CHORDS[bar])
            b0 = half * span
            nxt = chord_at(bar + 1, 0)[0]
            # bass: bouncy root / octave / fifth with a chromatic approach to the next root
            pat = bass_pattern(T["bass"], root, nxt)
            for bt, ln, m in pat:
                if b0 <= bt < b0 + span:
                    s["bass"].add(tpos(bar, bt), bass_note(m, ln * BEAT) * 0.36)
            busy = pat + bass_pattern(T["bass"] + "_fill", root, nxt)
            for bt, ln, m in busy:
                if b0 <= bt < b0 + span:
                    s["bass_busy"].add(tpos(bar, bt), bass_note(m, ln * BEAT, 1.4) * 0.33)
            for bt in (0, 2):
                if b0 <= bt < b0 + span:
                    s["bass_grit"].add(tpos(bar, bt), bass_note(root - 12, 1.8 * BEAT, 0.6, grit=1.0) * 0.22)
            # pads hold the chord
            for m in voicing:
                s["pad"].add_st(tpos(bar, b0), pad_note(m, span * BEAT, T["pad_cut"]) * 0.2 * T["pad_gain"])
                s["pad_dark"].add_st(tpos(bar, b0), pad_note(m - 12 if m > 64 else m, span * BEAT, T["pad_cut"] * 0.6) * 0.2 * T["pad_gain"])
            # electric piano comping
            for bt in COMP[bar % len(COMP)]:
                if b0 <= bt < b0 + span:
                    vel = 0.9 if bt % 1 else 0.7
                    for j, m in enumerate(voicing):
                        s["keys"].add(tpos(bar, bt) + j * 0.006, epiano(m, T["comp_len"] * BEAT, vel) * 0.09 * T["keys_gain"], pan=-0.6 + 0.4 * j)
            # boss arpeggio: 16ths up and down the voicing
            seq = voicing + voicing[-2:0:-1]
            for k in range(int(span * 4)):
                m = seq[k % len(seq)] + 12 + T["arp_oct"]
                s["arp"].add(tpos(bar, b0 + k * 0.25), arp_note(m, 0.22 * BEAT) * 0.06, pan=0.4 * np.sin(k))
        # drums
        g = GROOVES[T["groove"]]
        for bt in g["soft_kick"]:
            s["drums_soft"].add(tpos(bar, bt), kick() * 0.38)
        for bt in g["soft_snare"]:
            s["drums_soft"].add(tpos(bar, bt), snare() * 0.12, pan=0.1)
        for k in range(8):
            s["drums_soft"].add(tpos(bar, k * 0.5), hat() * (0.05 if k % 2 else 0.03) * g["hat"], pan=0.55)
        for bt in g["full_kick"][bar % 2]:
            s["drums_full"].add(tpos(bar, bt), kick() * 0.45)
        for bt in g["full_snare"]:
            s["drums_full"].add(tpos(bar, bt), snare() * 0.22, pan=0.1)
        for k in range(16):
            if k % g["hat_step"] == 0:
                s["drums_full"].add(bar * BAR + k * BEAT / 4, hat(k == 14) * (0.06 if k % 4 == 2 else 0.035) * g["hat"], pan=-0.5)
        if g.get("clap") and bar % 4 == 3:
            s["drums_full"].add(tpos(bar, 3.5), snare() * 0.12, pan=-0.2)
    for name, x in (("lead", lead_line(MELODY) * 0.15 * T["lead_gain"]), ("lead_dark", lead_line(MELODY, dark=True) * 0.11)):
        t = Track()
        t.buf[0] = t.buf[1] = x
        t.buf += pingpong(x)
        s[name] = t
    return {k: v.loop() for k, v in s.items()}


MIXES = {
    "main":   {"bass": 1, "keys": 1, "pad": 1, "lead": 1, "drums_soft": 1},
    "combat": {"bass_busy": 1, "keys": 1, "pad": 0.8, "lead": 1, "drums_full": 1},
    "boss":   {"bass_busy": 1, "bass_grit": 1, "keys": 0.8, "pad": 0.8, "lead": 1, "drums_full": 1.1, "arp": 1},
    "calm":   {"bass": 0.7, "keys": 0.8, "pad_dark": 1.2, "lead_dark": 1},
}
REVERB_SEND = {"keys": 0.35, "pad": 0.3, "pad_dark": 0.4, "lead": 0.3, "lead_dark": 0.45, "arp": 0.3,
               "drums_soft": 0.08, "drums_full": 0.06}


# ---- master ------------------------------------------------------------------------------------
def reverb(x):
    """Small Schroeder room, run over two loops so the tail wraps into the loop start."""
    out = np.zeros_like(x)
    xx = np.concatenate([x, x], axis=1)
    for ch, spread in ((0, 0), (1, 211)):
        y = np.zeros(xx.shape[1])
        for d, g in ((1557, .80), (1617, .79), (1491, .78), (1422, .77)):
            d += spread
            a = np.zeros(d + 1); a[0] = 1; a[d] = -g
            b = np.zeros(d + 1); b[d] = 1
            y += signal.lfilter(b, a, xx[ch])
        for d, g in ((225, .5), (556, .5)):
            a = np.zeros(d + 1); a[0] = 1; a[d] = g
            b = np.zeros(d + 1); b[0] = g; b[d] = 1
            y = signal.lfilter(b, a, y)
        out[ch] = highpass(lowpass(y[N:], 4500), 200) * 0.2
    return out


def tape(x):
    """Wow and flutter: a slowly wandering delay (whole LFO cycles per loop, so still seamless)."""
    t = np.arange(N) / SR
    d = 0.006 + 0.0018 * np.sin(2 * np.pi * snap(0.27) * t) + 0.00018 * np.sin(2 * np.pi * snap(3.3) * t)
    idx = np.arange(N) - d * SR
    out = np.empty_like(x)
    for ch in range(2):
        xx = np.concatenate([x[ch], x[ch]])
        i0 = np.floor(idx).astype(int) + N
        fr = idx - np.floor(idx)
        out[ch] = xx[i0] * (1 - fr) + xx[i0 + 1] * fr
    return out


def master(mix):
    y = tape(mix)
    y = np.tanh(1.3 * y) / np.tanh(1.3)
    # filter two loops back to back and keep the second, so the filter is warm at the loop point
    y = np.stack([lowpass(np.concatenate([c, c]), 11000)[N:] for c in y])
    return y


def render():
    st = stems()
    out = {}
    for name, parts in MIXES.items():
        dry = sum(st[k] * g for k, g in parts.items())
        wet = reverb(sum(st[k] * g * REVERB_SEND.get(k, 0) for k, g in parts.items()))
        out[name] = master(dry + wet)
    # one shared gain (the mixes keep their relative loudness): main at about -16 dBFS RMS, no clipping
    g = 10 ** (-16 / 20) / np.sqrt(np.mean(out["main"] ** 2))
    g = min(g, 0.89 / max(np.abs(v).max() for v in out.values()))
    for k in out:
        out[k] = out[k] * g
    return out


# ---- trailer cuts (KAN-153) ----------------------------------------------------------------------
# Each plan: a theme, a length in seconds, sections (start second, mix) and hits (seconds). Times snap
# to the nearest bar so cuts land on the beat. "end" starts the final hit and a fade under the end card.
TRAILERS = {
    "A": {"theme": "drift", "length": 75, "sections": [(0, "calm"), (9, "combat"), (42, "boss")],
          "hits": [9, 42], "end": 66, "title": "Roll. Bend. Catch."},
    "B": {"theme": "jackpot", "length": 40, "sections": [(0, "combat"), (24, "boss")],
          "hits": [0, 24], "end": 35, "title": "Numbers go up"},
    "C": {"theme": "lounge", "length": 60, "sections": [(0, "calm"), (20, "main"), (35, "combat"), (50, "main")],
          "hits": [5, 20, 35, 50], "end": 55, "title": "The Knight's Die"},
}
TRAILER_SR = 48000
XFADE_BEATS = 0.5  # crossfade between mixes


def snap_bar(t):
    return round(t / BAR) * BAR


def hit():
    """A cinematic hit: kick, snare crack and a low boom, with a long room tail."""
    n = int(2.5 * SR)
    x = np.arange(n) / SR
    boom = np.sin(2 * np.pi * np.cumsum(38 + 40 * np.exp(-x / 0.08)) / SR) * np.exp(-x / 0.7)
    y = boom * 0.9
    k = kick(); y[:len(k)] += k * 1.2
    sn = snare(); y[:len(sn)] += sn * 0.7
    noise = lowpass(rng.uniform(-1, 1, n), 2500) * np.exp(-x / 0.35) * 0.25
    y += noise
    st = np.stack([y, y])
    tail = np.zeros((2, n))
    for ch, spread in ((0, 0), (1, 211)):
        z = np.zeros(n)
        for d, g in ((1557, .84), (1617, .83), (1491, .82), (1422, .81)):
            d += spread
            a = np.zeros(d + 1); a[0] = 1; a[d] = -g
            b = np.zeros(d + 1); b[d] = 1
            z += signal.lfilter(b, a, st[ch])
        tail[ch] = lowpass(z, 5000) * 0.12
    return st + tail


def render_trailer(key, out_dir):
    plan = TRAILERS[key]
    configure(THEMES[plan["theme"]])
    mixes = render()
    total = int(plan["length"] * SR)
    idx = np.arange(total) % N
    end = snap_bar(plan["end"])
    cuts = [(snap_bar(t0), m) for t0, m in plan["sections"]]
    xf = max(1, int(XFADE_BEATS * BEAT * SR))
    kernel = np.ones(xf) / xf
    out = np.zeros((2, total))
    for name in mixes:
        g = np.zeros(total)
        for i, (t0, m) in enumerate(cuts):
            if m != name:
                continue
            t1 = cuts[i + 1][0] if i + 1 < len(cuts) else plan["length"]
            g[int(t0 * SR):int(t1 * SR)] = 1.0
        if g.any():
            g = np.convolve(g, kernel, mode="same")
            out += mixes[name][:, idx] * g
    # The end: the music drops out over one bar after the final hit, and a quiet calm tail holds the
    # end card, fading to silence on the last frame.
    e = int(end * SR)
    fade = np.ones(total)
    fl = min(total - e, int(BAR * SR))
    fade[e:e + fl] = np.linspace(1, 0, fl) ** 2
    fade[e + fl:] = 0
    out *= fade
    tail = np.zeros(total)
    tail[e:] = 0.45 * np.minimum(1, np.linspace(0, 4, total - e)) * np.linspace(1, 0, total - e) ** 1.5
    out += mixes["calm"][:, idx] * tail
    h = hit()
    for t in [snap_bar(t) for t in plan["hits"]] + [end]:
        i = int(t * SR)
        j = min(total, i + h.shape[1])
        out[:, i:j] += h[:, :j - i] * 0.6
    out *= 10 ** (-1 / 20) / max(1e-9, np.abs(out).max())  # peak -1 dBFS
    os.makedirs(out_dir, exist_ok=True)
    wav44 = os.path.join(out_dir, f"trailer_{key}_44k.wav")
    write_wav(wav44, out)
    wav = os.path.join(out_dir, f"trailer_{key}.wav")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav44, "-ar", str(TRAILER_SR), wav], check=True)
    os.remove(wav44)
    cues = [f"Trailer {key} - {plan['title']} - theme {plan['theme']} {BPM} bpm, bar {BAR:.3f}s, {plan['length']}s",
            "Cuts (bar-snapped):"] + [f"  {t:6.2f}s  {m}" for t, m in cuts] + \
           ["Hits:"] + [f"  {snap_bar(t):6.2f}s" for t in plan["hits"]] + [f"End card hit and fade: {end:.2f}s"]
    with open(os.path.join(out_dir, f"trailer_{key}_cues.txt"), "w") as f:
        f.write("\n".join(cues) + "\n")
    print("\n".join(cues))
    print(f"-> {wav}")


def write_wav(path, x):
    pcm = (np.clip(x, -1, 1).T * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "..", "Assets", "Audio", "music"))
    ap.add_argument("--wav", action="store_true", help="also keep the .wav files")
    ap.add_argument("--theme", nargs="*", default=list(THEMES), help="themes to render (default: all)")
    ap.add_argument("--trailer", nargs="*", choices=list(TRAILERS), help="render trailer cuts instead (docs/TRAILER.md)")
    a = ap.parse_args()
    if a.trailer is not None:
        out = a.out if "--out" in os.sys.argv else os.path.join(os.path.dirname(__file__), "..", "..", "build", "trailer_music")
        for key in a.trailer or list(TRAILERS):
            render_trailer(key, out)
        return
    for theme in a.theme:
        configure(THEMES[theme])
        out_dir = os.path.join(a.out, theme)
        os.makedirs(out_dir, exist_ok=True)
        render_theme(out_dir, a.wav)


def render_theme(out_dir, keep_wav):
    for name, x in render().items():
        wav = os.path.join(out_dir, name + ".wav")
        write_wav(wav, x)
        ogg = os.path.join(out_dir, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
        if not keep_wav:
            os.remove(wav)
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
        print(f"{os.path.basename(out_dir)}/{name:7} {BPM} bpm {L:.1f}s  rms {rms:.1f} dBFS  peak {20 * np.log10(np.abs(x).max()):.1f} dBFS -> {ogg}")


if __name__ == "__main__":
    main()
