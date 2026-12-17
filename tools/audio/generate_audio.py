#!/usr/bin/env python3
"""Procedurally generates Monster's Gambit's original chiptune SFX (KAN-025). Music: generate_music.py.

Usage: python3 tools/audio/generate_audio.py [--out Assets/Audio]
Deterministic: the same script always produces the same files. Needs numpy only.
"""
import argparse, os, wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)

def t(d):
    return np.arange(int(SR * d)) / SR

def env(n, a=0.005, d=0.1, s=0.0, total=None):
    """Attack/decay envelope over n samples."""
    x = np.arange(n) / SR
    e = np.minimum(1.0, x / max(a, 1e-4))
    e *= np.exp(-np.maximum(0, x - a) / max(d, 1e-4)) * (1 - s) + s
    return e

def square(f, d, duty=0.5):
    ph = np.cumsum(np.broadcast_to(f, t(d).shape) / SR) if np.ndim(f) else t(d) * f
    return np.where((ph % 1.0) < duty, 1.0, -1.0)

def tri(f, d):
    ph = t(d) * f
    return 2 * np.abs(2 * (ph % 1.0) - 1) - 1

def noise(d):
    return rng.uniform(-1, 1, int(SR * d))

def sweep(f0, f1, d):
    return np.geomspace(f0, f1, int(SR * d))

def seq(*parts):
    return np.concatenate(parts)

def note(f, d, wave_fn=square, decay=0.12, vol=0.5, duty=0.5):
    w = wave_fn(f, d) if wave_fn is tri else wave_fn(f, d, duty)
    return w * env(len(w), d=decay) * vol

def hz(n):  # MIDI note -> Hz
    return 440.0 * 2 ** ((n - 69) / 12)

def sfx():
    out = {}
    # dice rattle: short filtered noise clicks
    clicks = []
    for i in range(7):
        c = noise(0.03) * env(int(SR * 0.03), d=0.008) * 0.6
        clicks.append(seq(c, np.zeros(int(SR * (0.025 + i * 0.006)))))
    out["roll"] = seq(*clicks)
    out["card"] = noise(0.06) * env(int(SR * 0.06), d=0.02) * 0.35 + note(hz(84), 0.06, decay=0.02, vol=0.15)
    out["click"] = note(hz(88), 0.04, decay=0.015, vol=0.3, duty=0.25)
    out["catch"] = seq(note(hz(72), 0.07, vol=0.4), note(hz(76), 0.07, vol=0.4), note(hz(79), 0.16, decay=0.15, vol=0.4))
    out["critical"] = seq(*[note(hz(n), 0.055, vol=0.4, duty=0.25) for n in (72, 76, 79, 84, 88)], note(hz(91), 0.25, decay=0.2, vol=0.4, duty=0.25))
    out["miss"] = square(sweep(330, 140, 0.22), 0.22, 0.5) * env(int(SR * 0.22), d=0.12) * 0.35
    hit = noise(0.18) * env(int(SR * 0.18), d=0.05) * 0.6
    out["hit"] = hit + square(sweep(160, 60, 0.18), 0.18) * env(int(SR * 0.18), d=0.08) * 0.4
    out["block"] = note(hz(55), 0.12, wave_fn=tri, decay=0.06, vol=0.7) + noise(0.12) * env(int(SR * 0.12), d=0.01) * 0.3
    out["heal"] = seq(*[note(hz(n), 0.06, wave_fn=tri, vol=0.5) for n in (67, 71, 74, 79)])
    out["coin"] = seq(note(hz(83), 0.05, vol=0.3, duty=0.25), note(hz(88), 0.18, decay=0.12, vol=0.3, duty=0.25))
    out["victory"] = seq(*[note(hz(n), d, vol=0.4) for n, d in ((67, .1), (72, .1), (76, .1), (79, .2), (76, .1), (79, .4))])
    out["defeat"] = seq(*[note(hz(n), d, wave_fn=tri, decay=0.3, vol=0.6) for n, d in ((67, .25), (63, .25), (60, .25), (55, .6))])
    out["curse"] = square(sweep(600, 200, 0.4), 0.4, 0.25) * env(int(SR * 0.4), d=0.3) * 0.25 * (1 + 0.5 * np.sin(t(0.4) * 2 * np.pi * 18))
    out.update(coin_sfx())
    return out

def smooth(x, k):
    """Moving-average low-pass (k samples)."""
    return np.convolve(x, np.ones(k) / k, mode="same")

def ring(freqs, d, decay, vol):
    """A struck-metal ring: inharmonic sines with an exponential decay."""
    x = t(d)
    w = sum(np.sin(2 * np.pi * f * x) / (i + 1) for i, f in enumerate(freqs))
    return w * np.exp(-x / decay) * vol

def tri_sweep(f0, f1, d):
    ph = np.cumsum(sweep(f0, f1, d)) / SR
    return 2 * np.abs(2 * (ph % 1.0) - 1) - 1

def pad(x, n):
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n]

def coin_sfx():
    """KAN-102 Lucky Coin. coin_flip: thumb flick + the coin spinning through the air (COIN_AIR s,
    matched by the combat screen's toss animation). coin_heads / coin_tails: it lands, then a pass
    jingle or a fail droop."""
    out = {}
    air = 0.95
    n = int(SR * air)
    flick = ring((2093, 3136, 4699), 0.35, 0.09, 0.25) + noise(0.35) * env(int(SR * 0.35), d=0.006) * 0.22
    x = t(air)
    rise = np.sin(np.pi * np.clip(x / air, 0, 1)) ** 1.5           # swells as it flies past, then falls
    spin = 0.55 + 0.45 * np.abs(np.sin(2 * np.pi * 7.0 * x))        # the coin turning over
    nz = noise(air)
    whoosh = (smooth(nz, 6) - smooth(nz, 40)) * 0.7 * rise * spin  # airy band of noise
    glint = np.sin(2 * np.pi * 2637 * x) * (np.abs(np.sin(2 * np.pi * 7.0 * x)) ** 8) * rise * 0.07
    out["coin_flip"] = pad(flick, n) + whoosh + glint
    land = ring((1568, 2489, 3729), 0.18, 0.05, 0.25) + noise(0.18) * env(int(SR * 0.18), d=0.004) * 0.3
    up = seq(*[note(hz(m), 0.07, vol=0.35, duty=0.25) for m in (84, 88, 91)],
             note(hz(96), 0.3, decay=0.22, vol=0.35, duty=0.25))
    sparkle = ring((4186, 5274), len(up) / SR, 0.25, 0.08)
    out["coin_heads"] = seq(land[:int(SR * 0.08)], up + sparkle)
    droop = seq(note(hz(62), 0.16, wave_fn=tri, decay=0.2, vol=0.6),
                tri_sweep(hz(57), hz(50), 0.4) * env(int(SR * 0.4), d=0.3) * 0.6)
    out["coin_tails"] = seq(land[:int(SR * 0.08)], droop)
    return out

def write(path, x):
    x = np.clip(x, -1, 1)
    pcm = (x * 0.8 * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "..", "Assets", "Audio"))
    a = ap.parse_args()
    os.makedirs(os.path.join(a.out, "sfx"), exist_ok=True)
    for name, x in sfx().items():
        write(os.path.join(a.out, "sfx", name + ".wav"), x)
    print("wrote", len(sfx()), "sfx to", os.path.normpath(a.out))

if __name__ == "__main__":
    main()
