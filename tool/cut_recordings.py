#!/usr/bin/env python3
"""Turns real recordings into background sounds that loop.

For animals, weather, machines and places, which math can't imitate well. Every
recording is public domain or CC0, and listed with its source in
docs/RECORDINGS.md. The results are committed, so this only needs running again
to change them:

    python3 -m venv build/venv && build/venv/bin/pip install numpy soundfile
    build/venv/bin/python tool/cut_recordings.py <folder of recordings> [names]

A phone speaker turns any steady rush into radio static, so what never changes
is taken out of each recording and what moves is kept: chirps, pops, gurgles,
cracks and chuffs.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

import encode_hums
import make_sounds

RATE = 22050
OUT = make_sounds.HUM_MASTERS
SOURCE = Path(sys.argv[1] if len(sys.argv) > 1 else "build/recordings")


def load(name, start=0.0, seconds=None, rate=RATE):
    sound, was = sf.read(next(SOURCE.glob(name + ".*")), always_2d=True)
    sound = sound.mean(1)[int(start * was):]
    if seconds:
        sound = sound[:int(seconds * was)]
    return resample(sound, was / rate)


def resample(sound, speed):
    """Faster is also higher, like a record."""
    size = int(len(sound) / speed)
    spectrum = np.fft.rfft(sound)
    if speed > 1:
        spectrum[int(len(spectrum) / speed):] = 0
    sound = np.fft.irfft(spectrum, len(sound))
    return np.interp(np.arange(size) * speed, np.arange(len(sound)), sound)


def shape(sound, *points, rate=RATE):
    """Sets loudness by pitch, from (hertz, decibels) points."""
    spectrum = np.fft.rfft(sound)
    freqs = np.log(np.fft.rfftfreq(len(sound), 1 / rate) + 1)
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


def ship():
    # Old timbers leaning one way and then the other.
    hull = moving(shape(load("ship_hull", 0.3, 34), (90, -40), (250, -6), (450, 4),
                        (1500, 8), (4000, 2), (9000, -14)), 1.25, 0.06, 2048, 35)
    out = loop(hull / hull.std(), 30, 2)
    # The sea going by outside, far below.
    sea = moving(shape(load("ship_sea", 7, 33), (90, -40), (260, -4), (600, 0),
                       (1500, -8), (4000, -24)), 1.1, 0.1, 2048, 30)
    return out + loop(sea / sea.std(), 30, 2) * 0.3


def cafe():
    people = moving(shape(load("cafe_people", 14, 32), (90, -40), (250, -4), (500, 0),
                          (1800, 0), (3500, -6), (9000, -18)), 1.0, 0.2, 2048, 25)
    out = loop(people / people.std(), 28, 2.5)
    # Cups and plates, which are what make it a café.
    dishes = moving(shape(load("cafe_dishes", 2, 32), (800, -40), (2000, -6),
                          (3000, 0), (9000, -6)), 2.4, 0.0, 512, 55)
    return out + loop(np.tanh(dishes / dishes.std() / 3) * 3, 28, 2.5) * 0.5


def forge():
    strikes = shape(load("anvil", 7.4, 14.2), (90, -30), (300, 0), (1800, 0),
                    (2600, -9), (5000, -15), (9000, -22))
    loud = level(strikes, 0.02)
    jump = np.diff(loud, prepend=0)
    starts = []
    for i in np.argsort(-jump):
        if jump[i] < jump.max() * 0.12:
            break
        if all(abs(i - j) > 0.2 * RATE for j in starts):
            starts.append(i)
    starts = sorted(starts)
    hits = [strikes[max(0, a - 160):b - 160] for a, b in zip(starts, starts[1:])]
    hits = [h / level(h, 0.02).max() for h in hits if len(h) > 0.3 * RATE]
    print(f"  {len(hits)} strikes of", [round(len(h) / RATE, 2) for h in hits])
    rng = np.random.default_rng(5)
    out, at, n = np.zeros(26 * RATE), 0.4, 0
    while at < 24:
        # A few blows, a lighter tap or two on the anvil, then a look at the work.
        for size in (1, 0.9, 0.95, 0.85, 0.35, 0.22)[rng.integers(0, 2):]:
            hit = hits[n % len(hits)]
            place(out, edges(hit, 0.004, min(0.2, len(hit) / RATE / 2)), at,
                  size * rng.uniform(0.85, 1.05))
            at += (0.82 if size > 0.5 else 0.36) * rng.uniform(0.95, 1.06)
            n += 1
        at += rng.uniform(0.9, 1.5)
    return room(out, 0.5, 0.35)


def room(sound, seconds, wet):
    """Echoes of a room, so nothing sounds pressed against the ear."""
    rng, size = np.random.default_rng(8), int(seconds * RATE)
    tail = rng.normal(size=size) * np.exp(-np.arange(size) * 6 / size)
    tail = shape(tail, (200, -12), (500, 0), (2500, -4), (6000, -24))
    spectrum = np.fft.rfft(sound) * np.fft.rfft(tail, len(sound))
    echo = np.fft.irfft(spectrum, len(sound))
    return sound + echo * wet * sound.std() / echo.std()


def cowbells():
    near = moving(shape(load("cowbells_near", 10.5, 30), (150, -30), (400, 0),
                        (1500, -2), (3000, -8), (9000, -18)), 1.2, 0.04, 2048, 12)
    far = moving(shape(load("cowbells_far", 8, 30), (300, -40), (600, 0), (1500, -2),
                       (3000, -8), (9000, -20)), 1.4, 0.04, 2048, 40)
    out = loop(near / near.std(), 28, 2) * 0.8 + loop(far / far.std(), 28, 2) * 0.5
    return room(out, 1.2, 0.35)


def carriage():
    # Hooves and a rattling cart.
    real = moving(shape(load("carriage", 9.5, 30.5), (110, -50), (300, 0), (700, 5),
                        (2500, 6), (4500, -2), (9000, -16)), 1.5, 0.05, 512, 50)
    return loop(real, 28, 2)


def sewing():
    # It runs, stops to turn the cloth, and runs again.
    real = moving(shape(load("sewing", 17.4, 15.4), (90, -30), (250, -8), (500, 6),
                        (2000, 12), (4500, 6), (9000, -8)), 1.6, 0.03, 1024, 30)
    again = moving(shape(load("sewing", 39.4, 8.6), (90, -30), (250, -8), (500, 6),
                         (2000, 12), (4500, 6), (9000, -8)), 1.6, 0.03, 1024, 30)
    out = np.zeros(int(25 * RATE))
    place(out, edges(real, 0.05, 0.2), 0.3)
    place(out, edges(again, 0.05, 0.2), 16.0)
    return out


def barber():
    snips = moving(shape(load("scissors", 3, 12), (600, -60), (1200, -6), (2200, 0),
                         (5000, -5), (9000, -14)), 2.5, 0.0, 256, 60)
    loud = level(snips, 0.006)
    starts = []
    for i in np.argsort(-loud):
        if loud[i] < loud.max() * 0.16:
            break
        if all(abs(i - j) > 0.09 * RATE for j in starts):
            starts.append(i)
    cuts = [snips[max(0, i - 500):i + 2600] for i in sorted(starts)]
    cuts = [edges(c / level(c, 0.006).max(), 0.004, 0.05) for c in cuts if len(c) == 3100]
    print(f"  {len(cuts)} snips")
    rng, out, at, n = np.random.default_rng(9), np.zeros(26 * RATE), 0.3, 0
    while at < 24:
        # A quick run of snips in the air, then a careful cut or two.
        for _ in range(rng.integers(4, 8)):
            place(out, cuts[n % len(cuts)], at, rng.uniform(0.35, 0.6))
            at += rng.uniform(0.15, 0.2)
            n += 1
        at += rng.uniform(0.2, 0.4)
        for _ in range(rng.integers(1, 4)):
            place(out, resample(cuts[n % len(cuts)], 0.8), at, rng.uniform(0.8, 1))
            at += rng.uniform(0.5, 0.75)
            n += 1
        at += rng.uniform(0.5, 1.1)
    return room(out, 0.35, 0.5)


def birds():
    real = moving(shape(load("birds_outside", 1.3, 20.4), (900, -50), (1500, 0), (3500, -2),
                        (6000, -6), (10000, -14)), 2.0, 0.02, 1024, 55)
    return room(loop(real, 18.5, 1.5), 1.0, 0.3)


def frogs():
    real = moving(shape(load("frogs_pond"), (200, -50), (420, 0), (3500, 0),
                        (9000, -14)), 2.0, 0.02, 1024, 55)
    return loop(real, int(len(real) / RATE) - 2, 1.5)


LOUDNESS = {"heart": -23, "crickets": -29, "thunder": -22, "fire": -27,
            "train": -23, "stream": -23, "ship": -24, "cafe": -25,
            "forge": -28, "cowbells": -27, "carriage": -25, "sewing": -26,
            "barber": -31}

# The loudest a tenth of a second may get. Thunder is meant to crack.
MOST = {"thunder": 0.19}
# Where short, sharp sounds are rounded off, so a snip doesn't prick the ear.
PEAK = {"barber": 0.22, "forge": 0.34, "carriage": 0.34, "cafe": 0.34}


# Short sounds for the looks: (recording, start, seconds, speed, how steady a
# hiss to take out, then loudness by pitch). Recordings often begin with
# somebody reading out a number, so mind where they start.
WARM = ((90, -40), (220, 0), (2500, 0), (5000, -5), (10000, -14))
BRIGHT = ((300, -40), (600, 0), (2500, 0), (4500, -6), (10000, -18))
DEEP = ((90, -30), (200, -4), (450, 6), (1800, 6), (4000, -2), (9000, -14))
EFFECTS = {
    "pirate": {
        # A cannon, far across the water.
        "pop": ("cannon", 15.75, 0.5, 1.25, 0, DEEP),
        # Cutlasses crossing.
        "clack": ("fencing", 13.98, 0.22, 1, 0, BRIGHT),
        "clink": ("coin", 0, 0.45, 0.8, 0, BRIGHT),
        # The ship's timbers, as she rolls.
        "boing": ("hullcreak", 2.65, 0.75, 1.15, 0, WARM),
        "thud": ("chest", 0, 0.3, 1, 0, DEEP),
        # A wave slapping the hull.
        "splash": ("wave", 5.33, 0.5, 1, 0, WARM),
        "bowl": ("squeezes", 0.85, 1.6, 0.8, 0, WARM),
        "note": ("squeezebox", 0.02, 0.95, 1, 0, WARM),
        # Chain on the deck.
        "shake": ("deckchains", 8.52, 0.11, 1, 0, BRIGHT),
    },
    "west": {
        "pop": ("hooves", 1.16, 0.2, 1, 0, DEEP),
        "thud": ("boots", 6.1, 0.42, 1, 0, DEEP),
        "clink": ("spurclinks", 5.0, 0.6, 0.62, 1.5, BRIGHT),
        "bowl": ("harmonica", 2.2, 2.1, 1, 0, WARM),
    },
    "castle": {
        # An arrow, into the target.
        "pop": ("arrow", 0.6, 0.25, 1, 0, WARM),
        "clack": ("unlock", 1.45, 0.4, 1, 1.4, DEEP),
        # And one into a wooden door.
        "thud": ("arrowsoft", 0.5, 0.42, 1, 0, DEEP),
        # A harp, run up with one thumb.
        "chime": ("harp", 0.28, 1.1, 1, 0, WARM),
        "clink": ("swords", 11.445, 0.6, 0.72, 1.4, BRIGHT),
        "bowl": ("cowhorn", 0.45, 2.6, 0.9, 0, WARM),
        # The bugle, kept for the big moments.
        "fanfare": ("bugle", 6.3, 1.75, 1, 1.3, WARM),
    },
    "clay": {
        "clack": ("plates", 0.28, 0.45, 1, 0, DEEP),
        "clink": ("ceramic", 0, 0.5, 0.85, 0, WARM),
    },
    "stadium": {
        "pop": ("basketball", 0, 0.26, 1.15, 0, DEEP),
        "clack": ("boards", 1.28, 0.22, 1.2, 0, WARM),
        "thud": ("mitt", 1.6, 0.28, 0.8, 0, DEEP),
        "boing": ("peawhistle", 0.1, 0.6, 0.72, 0, WARM),
        "splash": ("dive", 0.05, 0.85, 1.1, 1.0, DEEP),
        # Ding ding! The bell at the ringside.
        "chime": ("fightbell", 5.82, 1.4, 1, 0, BRIGHT),
    },
    "farm": {
        "pop": ("hens2", 2.1, 0.12, 1, 1.5, WARM),
        "clack": ("latch", 0, 0.5, 1, 0, WARM),
        "boing": ("cows", 11.5, 1.95, 1.75, 1.2, WARM),
        # A sack of feed, dropped on the barn floor.
        "thud": ("sandbags", 7.1, 0.4, 1, 0, DEEP),
        "clink": ("cowbell", 0.02, 0.6, 0.8, 0, BRIGHT),
    },
}


def effect(name, start, seconds, speed, hiss, points):
    sound = load(name, start, seconds, 44100)
    sound = shape(sound, *points, rate=44100)
    if hiss:
        sound = moving(sound, hiss, 0.02, 512, 35)
    # Begins exactly when it's touched, even if the recording waits a little.
    loud = np.abs(sound)
    sound = sound[max(0, int(np.argmax(loud > 0.12 * loud.max())) - 60):]
    sound = resample(sound, speed)
    fall = int(len(sound) * 0.45)
    sound[-fall:] *= np.cos(np.linspace(0, np.pi / 2, fall)) ** 2
    return sound


def tune(notes, gap, seconds):
    """One recorded ring, played at several pitches."""
    out = np.zeros(int(seconds * 44100))
    for i, (sound, pitch) in enumerate(notes):
        part = resample(sound, pitch)[:len(out) - int(i * gap * 44100)]
        out[int(i * gap * 44100):][:len(part)] += part
    out[-4000:] *= np.linspace(1, 0, 4000)
    return out


def rings():
    """Bells and cups, which are played as little tunes."""
    ship = [effect("shipbell", at, 1.3, 0.78, 0, WARM) for at in (8.2, 9.6)]
    coin = effect("coin", 0, 0.5, 0.8, 0, BRIGHT)
    cup = effect("mug", 0, 1.0, 0.5, 0, BRIGHT)
    bar = effect("triangle", 0, 1.1, 0.55, 0, BRIGHT)
    yield "pirate", "chime", tune([(ship[0], 1), (ship[1], 1)], 0.3, 1.7)
    # Treasure! Gold tumbling onto the pile.
    yield "pirate", "fanfare", tune([(coin, p) for p in (1, 1.12, 0.94, 1.26, 1.06, 1.5)],
                                    0.085, 1.4)
    yield "clay", "chime", tune([(cup, 1), (cup, 1.5)], 0.12, 1.0)
    yield "clay", "fanfare", tune([(cup, p) for p in (1, 1.26, 1.5, 1.125, 1.68)], 0.15, 1.5)
    yield "farm", "chime", tune([(bar, 1)], 0, 1.1)
    # Dinner's ready!
    yield "farm", "fanfare", tune([(bar, p) for p in (1, 1.005, 0.995, 1, 1.004, 1)], 0.11, 1.6)


def effects():
    made = [(look, name, effect(*how)) for look, parts in EFFECTS.items()
            for name, how in parts.items()]
    for look, name, sound in [*made, *rings()]:
        loudness = make_sounds.LOUDNESS[name] + make_sounds.OFFSET.get(look, 0)
        sound = sound / np.abs(sound).max()
        sound[:24] *= np.linspace(0, 1, 24)
        # Peaks are rounded off until it's as loud as the same sound in other
        # looks. A boot on a board is one sharp spike otherwise.
        drive = 1.6
        while True:
            out = np.tanh(sound * drive)
            out *= np.sqrt(10 ** (loudness / 10) / make_sounds.loudest(out.tolist()))
            if np.abs(out).max() < 0.9 or drive > 40:
                break
            drive *= 1.25
        sound = out * min(1, 0.9 / np.abs(out).max())
        sound *= make_sounds.ease_off(look, name, sound.tolist(), 44100)
        folder = make_sounds.OUT / look
        folder.mkdir(exist_ok=True)
        sf.write(folder / f"{name}.wav", sound, 44100, subtype="PCM_16")
    print(len(made) + 6, "short sounds for the looks")


def main():
    if len(sys.argv) < 3 or "effects" in sys.argv:
        effects()
    makers = (crickets, heart, stream, thunder, fire, train, ship, cafe, forge,
              cowbells, carriage, sewing, barber)
    for make in makers:
        if len(sys.argv) > 2 and make.__name__ not in sys.argv[2:]:
            continue
        name = make.__name__
        sound = make()
        sound = sound - sound.mean()
        sound *= 10 ** (LOUDNESS[name] / 20) / sound.std()
        # Holds back loud moments, so nothing jumps out.
        most = MOST.get(name, 0.095)
        loud = np.maximum(level(np.tile(sound, 3), 0.1)[len(sound):2 * len(sound)], 1e-9)
        sound *= np.minimum(1, most / loud) ** 0.9
        peak = PEAK.get(name, 1 / 1.3)
        sound = np.tanh(sound / peak) * peak
        sf.write(OUT / f"{name}.wav", sound, RATE, subtype="PCM_16")
        print(name, f"{len(sound) / RATE:.0f} s, peak {np.abs(sound).max():.2f}")
    encode_hums.encode()


if __name__ == "__main__":
    main()
