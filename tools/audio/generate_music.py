#!/usr/bin/env python3
"""Monster's Gambit soundtrack (KAN-093): one original theme in four synced mixes.

A hypnotic lounge / psychedelic-jazz loop on warm analog-style synths: round bouncy bass, FM electric
piano stabs, detuned saw pads, a woozy vibrato lead, soft lo-fi drums, and a tape-wobble master.
Everything (chords, melody, sounds) is original and generated here; nothing is sampled or transcribed.

The four mixes share one timeline and have the same length, so the game plays them together
(AudioStreamSynchronized) and crossfades between them by screen:
  main   - title and map
  combat - fights: fuller drums, busier bass
  boss   - boss fights: combat plus a driving arpeggio and a gritty low layer
  calm   - shop, rest, rewards, summary: no drums, darker and softer

Usage: python3 tools/audio/generate_music.py [--out Assets/Audio/music] [--wav]
Deterministic: same script, same files. Needs numpy + scipy, and ffmpeg for .ogg.
"""
import argparse, os, subprocess, wave
import numpy as np
from scipy import signal

SR = 44100
BPM = 104
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 32
L = BARS * BAR                      # loop length in seconds (~74 s)
N = int(round(L * SR))
SWING = 0.54                        # off-beat eighths land a little late
rng = np.random.default_rng(93)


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
A = [
    [(38, [53, 57, 60, 64])],              # Dm9
    [(38, [53, 57, 60, 64])],              # Dm9
    [(34, [50, 53, 57, 64])],              # Bbmaj7#11
    [(34, [50, 53, 57, 64])],
    [(31, [53, 57, 58, 62])],              # Gm9
    [(39, [55, 58, 62, 65])],              # Ebmaj9
    [(33, [50, 55, 57, 64])],              # A7sus4
    [(33, [49, 55, 58, 64])],              # A7b9
]
B = [
    [(31, [58, 62, 65, 69])],              # Gm9
    [(36, [52, 58, 62, 64])],              # C9
    [(29, [57, 60, 64, 67])],              # Fmaj9
    [(34, [57, 62, 64, 65])],              # Bbmaj7#11
    [(40, [50, 55, 58, 62])],              # Em7b5
    [(33, [49, 55, 65, 67])],              # A7b13
    [(36, [50, 53, 57, 64])],              # Dm(add9)/C
    [(34, [56, 62, 64]), (33, [55, 61, 65])],  # Bb7#11 -> A7
]
CHORDS = A + A + B + A

# Lead melody: (bar within section, beat, length in beats, MIDI). Rests are simply gaps.
MEL_A = [
    (0, 0, 1.5, 69), (0, 1.5, .5, 65), (0, 2, .5, 67), (0, 2.5, .5, 69), (0, 3, 1, 72),
    (1, 0, 2.5, 74), (1, 2.5, .5, 72), (1, 3, 1, 69),
    (2, 0, 1.5, 76), (2, 1.5, .5, 74), (2, 2, 1, 69), (2, 3, 1, 65),
    (3, 0, .5, 67), (3, .5, .5, 69), (3, 1, 3, 64),
    (4, 0, 1.5, 70), (4, 1.5, .5, 69), (4, 2, .5, 67), (4, 2.5, .5, 65), (4, 3, 1, 62),
    (5, 0, 1, 67), (5, 1, 1, 70), (5, 2, 2, 74),
    (6, 0, 1.5, 76), (6, 1.5, .5, 74), (6, 2, 2, 69),
    (7, 0, 1, 73), (7, 1, 1, 70), (7, 2, 1, 67), (7, 3, 1, 64),
]
MEL_A2 = MEL_A[:12] + [
    (3, 0, .5, 67), (3, .5, .5, 69), (3, 1, 1, 72), (3, 2, 2, 74),
    (4, 0, 1, 70), (4, 1, 1, 74), (4, 2, 2, 77),
    (5, 0, 1.5, 79), (5, 1.5, .5, 77), (5, 2, 2, 74),
    (6, 0, 1, 76), (6, 1, .5, 77), (6, 1.5, .5, 76), (6, 2, 2, 74),
    (7, 0, 2, 73), (7, 2, 1, 76), (7, 3, 1, 69),
]
MEL_B = [
    (1, 2, .5, 76), (1, 2.5, .5, 77), (1, 3, 1, 79),
    (2, 0, 3, 81), (2, 3, 1, 79),
    (3, 0, 2, 76), (3, 2, 1, 74), (3, 3, 1, 69),
    (4, 0, 1.5, 70), (4, 1.5, .5, 69), (4, 2, 2, 67),
    (5, 0, 1.5, 77), (5, 1.5, .5, 76), (5, 2, 2, 73),
    (6, 0, 3, 74),
]
MELODY = ([(b, bt, ln, m) for b, bt, ln, m in MEL_A]
          + [(b + 8, bt, ln, m) for b, bt, ln, m in MEL_A2]
          + [(b + 16, bt, ln, m) for b, bt, ln, m in MEL_B]
          + [(b + 24, bt, ln, m) for b, bt, ln, m in MEL_A])

# Electric-piano comping rhythms (beats), cycled bar by bar.
COMP = [[0.5, 2.5], [0.5, 1.5, 3.5], [0, 2.5, 3.5], [0.5, 2, 3.5]]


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
    idx = 1.8 * np.exp(-x / 0.35) + 0.25
    mod = np.sin(2 * np.pi * f * x) * idx
    body = np.sin(2 * np.pi * f * x + mod)
    bell = 0.12 * np.sin(2 * np.pi * f * 14.0 * x) * np.exp(-x / 0.03)
    trem = 1.0 + 0.18 * np.sin(2 * np.pi * 4.6 * x)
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
            glide = 1 - np.exp(-k / (0.045 * SR))
            seg = start + (target - start) * glide
            vib_depth = 0.008 * np.clip((k / SR - 0.18) / 0.35, 0, 1)
            seg = seg * (1 + vib_depth * np.sin(2 * np.pi * 3.6 * k / SR))
            f[i0:i1] = seg
            env = np.minimum(1, k / (0.02 * SR)) * np.minimum(1, (i1 - i0 - k) / (0.06 * SR))
            amp[i0:i1] = np.maximum(amp[i0:i1], env)
            last = target
    f = np.where(f > 0, f, np.maximum.accumulate(np.where(f > 0, f, 0)) + 1)  # hold pitch in gaps
    ph = phase(f)
    x = 0.55 * pulse(ph, 0.32) + 0.45 * saw(ph + 0.25)
    x = lowpass(x, 1300 if dark else 2100, 2)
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
    d = int(0.75 * BEAT * SR)
    out = np.zeros((2, len(x)))
    tap = lowpass(x, 1800)
    for k in range(1, 6):
        g = 0.42 * 0.55 ** (k - 1)
        ch = (k + 1) % 2
        out[ch, d * k:] += tap[: len(x) - d * k] * g
    return out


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
            pat = [(0, 1.2, root), (1.5, .4, root + 12), (2.5, .4, root + 7), (3, .4, root), (3.5, .4, nxt + (1 if nxt < root else -1))]
            for bt, ln, m in pat:
                if b0 <= bt < b0 + span:
                    s["bass"].add(tpos(bar, bt), bass_note(m, ln * BEAT) * 0.36)
            busy = pat + [(0.75, .2, root), (2.75, .2, root + 12), (1, .3, root + 7)]
            for bt, ln, m in busy:
                if b0 <= bt < b0 + span:
                    s["bass_busy"].add(tpos(bar, bt), bass_note(m, ln * BEAT, 1.4) * 0.33)
            for bt in (0, 2):
                if b0 <= bt < b0 + span:
                    s["bass_grit"].add(tpos(bar, bt), bass_note(root - 12, 1.8 * BEAT, 0.6, grit=1.0) * 0.22)
            # pads hold the chord
            for m in voicing:
                s["pad"].add_st(tpos(bar, b0), pad_note(m, span * BEAT, 1100) * 0.2)
                s["pad_dark"].add_st(tpos(bar, b0), pad_note(m - 12 if m > 64 else m, span * BEAT, 650) * 0.2)
            # electric piano comping
            for bt in COMP[bar % len(COMP)]:
                if b0 <= bt < b0 + span:
                    vel = 0.9 if bt % 1 else 0.7
                    for j, m in enumerate(voicing):
                        s["keys"].add(tpos(bar, bt) + j * 0.006, epiano(m, 0.45 * BEAT, vel) * 0.09, pan=-0.6 + 0.4 * j)
            # boss arpeggio: 16ths up and down the voicing
            seq = voicing + voicing[-2:0:-1]
            for k in range(int(span * 4)):
                m = seq[k % len(seq)] + 12
                s["arp"].add(tpos(bar, b0 + k * 0.25), arp_note(m, 0.22 * BEAT) * 0.06, pan=0.4 * np.sin(k))
        # drums
        for bt in (0, 2.5):
            s["drums_soft"].add(tpos(bar, bt), kick() * 0.38)
        s["drums_soft"].add(tpos(bar, 3), snare() * 0.12, pan=0.1)
        for k in range(8):
            s["drums_soft"].add(tpos(bar, k * 0.5), hat() * (0.05 if k % 2 else 0.03), pan=0.55)
        for bt in (0, 1.5, 2, 3.5) if bar % 2 else (0, 2, 2.5):
            s["drums_full"].add(tpos(bar, bt), kick() * 0.45)
        for bt in (1, 3):
            s["drums_full"].add(tpos(bar, bt), snare() * 0.22, pan=0.1)
        for k in range(16):
            s["drums_full"].add(bar * BAR + k * BEAT / 4, hat(k == 14) * (0.06 if k % 4 == 2 else 0.035), pan=-0.5)
    for name, x in (("lead", lead_line(MELODY) * 0.15), ("lead_dark", lead_line(MELODY, dark=True) * 0.11)):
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
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for name, x in render().items():
        wav = os.path.join(a.out, name + ".wav")
        write_wav(wav, x)
        ogg = os.path.join(a.out, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
        if not a.wav:
            os.remove(wav)
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
        print(f"{name:7} {L:.1f}s  rms {rms:.1f} dBFS  peak {20 * np.log10(np.abs(x).max()):.1f} dBFS -> {ogg}")


if __name__ == "__main__":
    main()
