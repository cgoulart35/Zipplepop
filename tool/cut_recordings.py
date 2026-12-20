#!/usr/bin/env python3
"""Turns real recordings into background sounds that loop.

Only for sounds that math can't imitate well: crickets, a heart, a stream,
thunder, a campfire and a steam train. Every recording is public domain or CC0;
they are listed with their sources in docs/RECORDINGS.md. The results are
committed, so this only needs running again to change them:

    python3 -m venv build/venv && build/venv/bin/pip install numpy soundfile
    build/venv/bin/python tool/cut_recordings.py <folder of recordings>

A phone speaker turns any steady rush into radio static, so what never changes
is taken out of each recording and what moves is kept: chirps, pops, gurgles,
cracks and chuffs.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds" / "hum"
SOURCE = Path(sys.argv[1] if len(sys.argv) > 1 else "build/recordings")


def load(name, start=0.0, seconds=None):
    sound, rate = sf.read(next(SOURCE.glob(name + ".*")), always_2d=True)
    sound = sound.mean(1)[int(start * rate):]
    if seconds:
        sound = sound[:int(seconds * rate)]
    return resample(sound, rate / RATE)


def resample(sound, speed):
    """Faster is also higher, like a record."""
    size = int(len(sound) / speed)
    spectrum = np.fft.rfft(sound)
    if speed > 1:
        spectrum[int(len(spectrum) / speed):] = 0
    sound = np.fft.irfft(spectrum, len(sound))
    return np.interp(np.arange(size) * speed, np.arange(len(sound)), sound)


def shape(sound, *points):
    """Sets loudness by pitch, from (hertz, decibels) points."""
    spectrum = np.fft.rfft(sound)
    freqs = np.log(np.fft.rfftfreq(len(sound), 1 / RATE) + 1)
    at, level = zip(*points)
    return np.fft.irfft(
        spectrum * 10 ** (np.interp(freqs, np.log(at), level) / 20), len(sound))


def moving(sound, strength=1.6, floor=0.05, size=1024, usual=50):
    """Keeps what changes and takes out the steady hiss or roar behind it."""
    hop, window = size // 4, np.hanning(size + 1)[:-1]
    padded = np.pad(sound, size)
    count = (len(padded) - size) // hop + 1
    frames = np.lib.stride_tricks.sliding_window_view(padded, size)[::hop][:count]
    spectra = np.fft.rfft(frames * window)
    loud = np.abs(spectra)
    steady = np.percentile(loud, usual, axis=0) * strength
    keep = np.clip(1 - (steady / (loud + 1e-9)) ** 2, 0, 1)
    # Smoothing stops single leftover specks from twinkling.
    for axis, reach in ((0, 1), (1, 2)):
        keep = sum(np.roll(keep, n, axis) for n in range(-reach, reach + 1)) / (
            2 * reach + 1)
    spectra *= floor + (1 - floor) * keep
    out, weight = np.zeros(len(padded)), np.zeros(len(padded))
    for n, frame in enumerate(np.fft.irfft(spectra, size)):
        out[n * hop:n * hop + size] += frame * window
        weight[n * hop:n * hop + size] += window ** 2
    return (out / np.maximum(weight, 1e-3))[size:size + len(sound)]


def loop(sound, seconds, blend=1.5):
    """Fades the end into the beginning, so there's no seam."""
    size, lap = int(seconds * RATE), int(blend * RATE)
    out = sound[:size].copy()
    turn = np.linspace(0, np.pi / 2, lap)
    out[:lap] = out[:lap] * np.sin(turn) + sound[size:size + lap] * np.cos(turn)
    return out


def place(out, sound, at, size=1.0):
    """Adds a sound at a moment, wrapping round past the end."""
    spots = (int(at * RATE) + np.arange(len(sound))) % len(out)
    np.add.at(out, spots, sound * size)


def edges(sound, rise, fall):
    out, up, down = sound.copy(), int(rise * RATE), int(fall * RATE)
    out[:up] *= np.sin(np.linspace(0, np.pi / 2, up)) ** 2
    out[-down:] *= np.cos(np.linspace(0, np.pi / 2, down)) ** 2
    return out


def level(sound, seconds=0.05):
    """How loud it is from moment to moment."""
    size = int(seconds * RATE)
    return np.sqrt(np.convolve(sound ** 2, np.ones(size) / size, "same"))


def crickets():
    # Chirps sit in a narrow, high band. Everything under it is desert wind.
    band = ((3500, -90), (4200, 0), (6500, 0), (8000, -40))
    real = moving(shape(load("crickets", 6.5, 18.5), *band), 1.5, 0.02)
    out = loop(real, 16)
    # The same field again, further off and a little lower.
    far = loop(moving(shape(load("crickets", 5.5, 19.5), *band), 1.5, 0.02)[::1], 16)
    far = loop(np.tile(resample(far, 0.9), 2), 16)
    place(out, far, 5.3, 0.4)
    return out


def heart():
    beats = shape(load("heart_rest"), (20, -30), (35, 0), (260, 0), (420, -60))
    loud = level(beats, 0.04)
    starts, last = [], -RATE
    for i in np.flatnonzero(loud > 0.28 * loud.max()):
        if i - last > 0.9 * RATE:
            starts.append(i)
            last = i
    rng, out = np.random.default_rng(1), np.zeros(16 * RATE)
    real = []
    for start in starts:
        # "Lub" is at the start, and "dub" about a third of a second later.
        lub = beats[max(0, start - int(0.05 * RATE)):start + int(0.19 * RATE)]
        dub = beats[start + int(0.2 * RATE):start + int(0.46 * RATE)]
        if len(dub) == int(0.46 * RATE) - int(0.2 * RATE):
            real.append((lub, dub))
    for n in range(16):
        lub, dub = real[n % len(real)]
        at = n + rng.uniform(-0.015, 0.015)
        for sound, after, size in ((lub, 0.05, 1.0), (dub, 0.36, 0.62)):
            # Higher, or a phone couldn't play it at all. The slower copy
            # gives it body, so it's a thump and not a click.
            sound, size = sound / np.abs(sound).max(), size * rng.uniform(0.92, 1.05)
            place(out, edges(resample(sound, 1.5), 0.02, 0.08), at + after, size)
            place(out, edges(resample(sound, 2.2), 0.015, 0.05), at + after + 0.008,
                  size * 0.9)
    # Pushing it a little adds the overtones ears use to fill in deep notes.
    out = np.tanh(2.2 * out)
    return shape(out, (40, -20), (90, -6), (250, 4), (480, 12), (750, 2), (1300, -50))


def stream():
    tone = ((150, -50), (320, 0), (1800, 0), (4000, -7), (9000, -16))
    near = moving(shape(load("stream_molln", 1, 25), *tone), 1.15, 0.22, 512)
    drops = moving(shape(load("stream_trickle", 1, 20), *tone), 1.5, 0.08, 512)
    out = loop(near / near.std(), 22)
    place(out, edges(drops / drops.std(), 1.5, 1.5), 0.8, 0.55)
    return out


def thunder():
    tone = ((40, -22), (120, -9), (300, 0), (900, 5), (2500, 3), (6000, -8))
    strike = moving(shape(load("thunder_strike", 2, 40), *tone), 1.3, 0.04, 2048, 20)
    # Birds were singing over this one, so it stops below them.
    rolls = moving(shape(load("thunder_rolls"), *tone[:4], (1900, 0), (2600, -70)),
                   1.5, 0.03, 2048, 25)
    strike, rolls = strike / np.abs(strike).max(), rolls / np.abs(rolls).max()
    first = strike[:int(8 * RATE)]
    crack = np.argmax(level(first, 0.02) / (level(first, 1.0) + 0.02)) / RATE
    print(f"  crack at {crack + 2:.2f} s")
    out = np.zeros(48 * RATE)

    def cut(sound, start, seconds, rise=0.6, fall=4.0):
        return edges(sound[int(start * RATE):int((start + seconds) * RATE)], rise, fall)

    # Each clap starts right on its crack, then crumbles away.
    place(out, cut(strike, crack - 0.04, 15, 0.02, 7), 1.5, 1.0)
    place(out, cut(rolls, 8, 13, 1.5, 6), 15.5, 0.4)
    place(out, cut(strike, crack + 8.45, 13, 0.02, 6), 24, 1.1)
    place(out, cut(rolls, 146, 12, 1.5, 6), 36, 0.45)
    return out


def fire():
    out = np.zeros(24 * RATE)
    # Crackles from two fires. Their roar is what sounded like static.
    for name, start, size, low in (("fire_place", 1, 1.0, 700), ("fire_trees", 4, 0.7, 900)):
        sound = shape(load(name, start, 27), (low * 0.5, -50), (low * 0.8, 0),
                      (2500, 0), (9000, -12))
        pops = moving(sound, 2.6, 0.0, 256, 60)
        loud = level(pops, 0.008)
        usual = np.percentile(loud, 88)
        pops *= np.clip((loud / usual - 1) / 2, 0, 1)
        pops = np.tanh(pops / (np.percentile(np.abs(pops), 99.8) * 1.5))
        place(out, loop(pops, 24), 0, size)
    # A soft, low flutter of flames underneath.
    glow = moving(shape(load("fire_place", 1, 27), (120, -40), (230, 0), (420, 0),
                        (800, -50)), 1.2, 0.1, 2048)
    return out + loop(glow / glow.std(), 24) * 0.035


def train():
    real = moving(shape(load("train_steam", 14, 16), (70, -40), (160, 0), (500, 3),
                        (1500, 2), (3500, -8), (9000, -30)), 1.1, 0.12, 1024, 12)
    loud = level(real, 0.12)
    # Every chuff is a hump in loudness. They speed up as it sets off, so each
    # is cut out and set down again at a steady pace.
    peaks = [i for i in range(len(loud)) if loud[i] > 0.02 * loud.max() and
             loud[i] == loud[max(0, i - int(0.2 * RATE)):i + int(0.2 * RATE)].max()]
    chuffs = [a + int(np.argmin(loud[a:b])) for a, b in zip(peaks, peaks[1:])]
    # A little of the next one is kept, so they run into each other.
    tail = int(0.1 * RATE)
    pieces = [real[a:b + tail] / loud[a:b].max() for a, b in zip(chuffs, chuffs[1:])
              if 0.36 * RATE < b - a < 0.52 * RATE][4:]
    print(f"  {len(pieces)} chuffs of", [round(len(p) / RATE, 2) for p in pieces])
    out, pace = np.zeros(int(0.46 * 52 * RATE)), 0.46
    rng = np.random.default_rng(3)
    for n in range(52):
        # Four to a turn of the wheels, with the first the strongest.
        piece = pieces[(n * 5 + n // 8) % len(pieces)]
        place(out, edges(piece, 0.04, 0.16), n * pace,
              (1.0, 0.72, 0.85, 0.68)[n % 4] * rng.uniform(0.92, 1.05))
    return out


LOUDNESS = {"heart": -23, "crickets": -29, "thunder": -22, "fire": -27,
            "train": -23, "stream": -23}

# The loudest a tenth of a second may get. Thunder is meant to crack.
MOST = {"thunder": 0.19}


def main():
    for make in (crickets, heart, stream, thunder, fire, train):
        name = make.__name__
        sound = make()
        sound = sound - sound.mean()
        sound *= 10 ** (LOUDNESS[name] / 20) / sound.std()
        # Holds back loud moments, so nothing jumps out.
        most = MOST.get(name, 0.095)
        loud = np.maximum(level(np.tile(sound, 3), 0.1)[len(sound):2 * len(sound)], 1e-9)
        sound *= np.minimum(1, most / loud) ** 0.9
        sound = np.tanh(sound * 1.3) / 1.3
        sf.write(OUT / f"{name}.wav", sound, RATE, subtype="PCM_16")
        print(name, f"{len(sound) / RATE:.0f} s, peak {np.abs(sound).max():.2f}")


if __name__ == "__main__":
    main()
