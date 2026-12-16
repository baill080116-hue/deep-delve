#!/usr/bin/env python3
"""Generate original 8-bit style sound effects and a looping chiptune track.

All sounds are synthesized from scratch (square / triangle / noise), so there is
no third-party audio content and no licensing questions. Output: 16-bit mono WAV.
"""
import math
import os
import wave

import numpy as np

SR = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")

# ---------------------------------------------------------------- primitives


def _t(dur):
    return np.arange(int(SR * dur)) / SR


def square(freq, dur, vol=0.35, duty=0.5):
    t = _t(dur)
    if np.isscalar(freq):
        phase = (freq * t) % 1.0
    else:
        phase = (np.cumsum(freq) / SR) % 1.0
    wave_ = np.where(phase < duty, 1.0, -1.0)
    return wave_ * vol


def triangle(freq, dur, vol=0.35):
    t = _t(dur)
    phase = (freq * t) % 1.0
    wave_ = 4.0 * np.abs(phase - 0.5) - 1.0
    return wave_ * vol


def noise(dur, vol=0.3, seed=0):
    rng = np.random.default_rng(seed)
    return rng.uniform(-1.0, 1.0, int(SR * dur)) * vol


def env(n, attack=0.005, decay=0.9, power=2.0):
    """Simple attack + exponential decay envelope."""
    if n <= 0:
        return np.zeros(0)
    a = max(1, int(SR * attack))
    e = np.ones(n)
    if a < n:
        e[:a] = np.linspace(0.0, 1.0, a)
        tail = np.linspace(0.0, 1.0, n - a)
        e[a:] = (1.0 - tail) ** power
    return e * (1.0 - decay * 0.0)


def sweep(f0, f1, dur, vol=0.35, duty=0.5):
    n = int(SR * dur)
    freqs = np.linspace(f0, f1, n)
    return square(freqs, dur, vol, duty)


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = np.zeros(n)
    for t in tracks:
        out[: len(t)] += t
    return out


def pad(sig, total):
    if len(sig) >= total:
        return sig[:total]
    return np.concatenate([sig, np.zeros(total - len(sig))])


def place(buf, sig, at, gain=1.0):
    start = int(at * SR)
    end = min(len(buf), start + len(sig))
    if start >= len(buf):
        return
    buf[start:end] += sig[: end - start] * gain


def silence(dur):
    return np.zeros(int(SR * dur))


def concat(*parts):
    return np.concatenate([p for p in parts if len(p) > 0])


def normalize(sig, peak=0.9):
    m = np.max(np.abs(sig)) if len(sig) else 0.0
    if m < 1e-6:
        return sig
    return sig * (peak / m)


def write_wav(name, sig, loop=False):
    os.makedirs(OUT_DIR, exist_ok=True)
    data = np.clip(sig, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{name:14s} {len(data) / SR:6.2f}s  {os.path.getsize(path) / 1024:7.1f} KB  loop={loop}")


# ---------------------------------------------------------------- SFX

def make_coin():
    a = square(987.77, 0.055, 0.34, 0.5) * env(int(SR * 0.055), decay=0.0, power=1.0)
    b = square(1318.51, 0.32, 0.34, 0.5) * env(int(SR * 0.32), power=2.6)
    return normalize(concat(a, b), 0.75)


def make_jump():
    n = int(SR * 0.16)
    f = np.linspace(300, 900, n)
    tone = square(f, 0.16, 0.32, 0.25) * env(n, power=1.6)
    return normalize(tone, 0.55)


def make_stomp():
    thump = sweep(420, 110, 0.11, 0.3, 0.5) * env(int(SR * 0.11), power=2.0)
    click = noise(0.05, 0.22, seed=7) * env(int(SR * 0.05), power=3.0)
    return normalize(concat(click, thump), 0.7)


def make_bump():
    thud = sweep(200, 80, 0.10, 0.32, 0.5) * env(int(SR * 0.10), power=2.2)
    return normalize(thud, 0.6)


def make_die():
    notes = [(659.25, 0.10), (523.25, 0.10), (392.00, 0.12), (261.63, 0.22)]
    parts = []
    for f, d in notes:
        parts.append(square(f, d, 0.30, 0.5) * env(int(SR * d), power=1.8))
    return normalize(concat(*parts), 0.7)


def make_clear():
    notes = [(523.25, 0.10), (659.25, 0.10), (783.99, 0.10), (1046.50, 0.30)]
    parts = []
    for f, d in notes:
        parts.append(square(f, d, 0.30, 0.5) * env(int(SR * d), power=1.4))
    tail = triangle(1046.50, 0.25, 0.18) * env(int(SR * 0.25), power=2.5)
    return normalize(concat(*parts, tail), 0.75)


def make_gameover():
    notes = [(392.00, 0.16), (329.63, 0.16), (246.94, 0.20), (196.00, 0.40)]
    parts = []
    for f, d in notes:
        parts.append(square(f, d, 0.30, 0.5) * env(int(SR * d), power=1.6))
    return normalize(concat(*parts), 0.7)


# ---------------------------------------------------------------- music

SEMI = {
    "C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5,
    "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11,
}


def note_freq(name_with_octave):
    name = name_with_octave[:-1]
    octave = int(name_with_octave[-1])
    midi = 12 * (octave + 1) + SEMI[name]
    return 440.0 * (2 ** ((midi - 69) / 12.0))


BPM = 140
EIGHTH = 60.0 / BPM / 2.0

# 8 bars, eighth-note grid. Chords: C | C | G | G | Am | Am | F | F
CHORD_ROOTS = {
    "C": ["C3", "G3"], "G": ["G2", "D3"], "Am": ["A2", "E3"], "F": ["F2", "C3"],
}
CHORDS = ["C", "C", "G", "G", "Am", "Am", "F", "F"]

MELODY = [
    # bar 1 (C)
    ["E5", "G5", "E5", "C5", "D5", "E5", "G5", None],
    # bar 2 (C)
    ["A5", "G5", "E5", "C5", "D5", "C5", None, None],
    # bar 3 (G)
    ["D5", "B4", "G4", "B4", "D5", "E5", "D5", "B4"],
    # bar 4 (G)
    ["G4", "B4", "D5", "G5", "F5", "D5", "B4", None],
    # bar 5 (Am)
    ["C5", "A4", "E5", "C5", "A4", "C5", "E5", "A5"],
    # bar 6 (Am)
    ["G5", "E5", "C5", "A4", "E5", "D5", "C5", None],
    # bar 7 (F)
    ["A4", "C5", "F5", "E5", "D5", "C5", "A4", "G4"],
    # bar 8 (F)
    ["F4", "A4", "C5", "F5", "E5", "D5", "C5", None],
]


def make_music():
    total_beats = len(MELODY) * 4
    duration = total_beats * (60.0 / BPM)
    buf = np.zeros(int(SR * duration) + SR)

    # lead
    for bar_idx, bar in enumerate(MELODY):
        for step, note in enumerate(bar):
            if note is None:
                continue
            at = (bar_idx * 4 + step * 0.5) * (60.0 / BPM)
            f = note_freq(note)
            sig = square(f, EIGHTH * 0.92, 0.20, 0.25)
            sig = sig * env(len(sig), power=1.2)
            place(buf, sig, at)

    # bass: root / fifth alternating eighths
    for bar_idx, chord in enumerate(CHORDS):
        roots = CHORD_ROOTS[chord]
        for step in range(8):
            at = (bar_idx * 4 + step * 0.5) * (60.0 / BPM)
            name = roots[0] if step % 4 in (0, 3) else roots[1]
            f = note_freq(name) / 2.0
            sig = triangle(f, EIGHTH * 0.85, 0.22)
            sig = sig * env(len(sig), power=1.4)
            place(buf, sig, at)

    # hi-hat on every eighth
    for i in range(int(total_beats * 2)):
        at = i * EIGHTH
        sig = noise(0.02, 0.055, seed=i) * env(int(SR * 0.02), power=3.0)
        place(buf, sig, at)

    # snare on beats 2 and 4
    for i in range(int(total_beats)):
        if i % 4 in (1, 3):
            at = i * (60.0 / BPM)
            sig = noise(0.07, 0.10, seed=100 + i) * env(int(SR * 0.07), power=2.4)
            place(buf, sig, at)

    return normalize(buf[: int(SR * duration)], 0.8)


def main():
    write_wav("coin.wav", make_coin())
    write_wav("jump.wav", make_jump())
    write_wav("stomp.wav", make_stomp())
    write_wav("bump.wav", make_bump())
    write_wav("die.wav", make_die())
    write_wav("clear.wav", make_clear())
    write_wav("gameover.wav", make_gameover())
    write_wav("music.wav", make_music(), loop=True)


if __name__ == "__main__":
    main()