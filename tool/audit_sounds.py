#!/usr/bin/env python3
"""Reports how well each sound suits its look. Standard library only.

For every sound in every look:
  hiss      0 is a pure tone and 1 is raw static
  pitch     where most of its energy is, in hertz
  dragging  loudness to the ear when repeated quickly under a finger (dB)
  phone     how much a phone speaker drops, as it can't play deep notes (dB)
  heard     how loud it seems from a phone, over its loudest 400 ms (dB)
Then lists sounds that are harsh, nearly the same as another, lost on a phone,
or louder to the ear than make_sounds.HEARD allows. Background sounds must also not be mistaken for rain.

Run from the repo root: python3 tool/audit_sounds.py
With --check it prints only the problems, and fails if there are any.
"""
import array
import cmath
import hashlib
import itertools
import math
import random
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import make_sounds

SOUNDS = Path(__file__).resolve().parent.parent / "assets" / "sounds"
# Background sounds are measured from their WAV masters; the app gets Ogg copies.
HUM_MASTERS = Path(__file__).resolve().parent / "hum"
LOOKS = ("candy neon pastel retro wood space ocean paper mono "
         "candle garden ice steam plush "
         "comic bakery chalk haunted jungle "
         "pirate west castle clay stadium farm").split()
# Sounds that toys repeat many times a second.
SURFACES = ["grain", "bead", "scrape", "shimmer", "rub", "rip", "peel",
            "squeak", "shake"]
REPEATED = {"tick", "zip", *SURFACES}
GAP = {"pastel": 0.045}
# Pastel, Mono and Candlelight are meant to be dull and quiet.
HUSHED = {"pastel", "mono", "candle"}
PUFFS = {("steam", "pop"), ("steam", "thud"), ("steam", "splash")}
# A deep guitar string and clashing steel have overtones so close together that
# they measure like static, but don't sound like it. A boxing bell does too, for
# the moment its hammer strikes.
DENSE = {("west", "boing"), ("castle", "clink"), ("stadium", "chime")}
# These are steady rushes on purpose, and differ mostly in how bright they are.
STEADY = {"rain", "waves", "white", "pink", "green", "brown", "fan"}
SIZE = 2048
TAU = 2 * math.pi


def on_phone(samples, rate):
    """Roughly what a phone's tiny speaker plays: little below 450 Hz."""
    keep = math.exp(-TAU * 450 / rate)
    for _ in range(2):
        out, last, before = [], 0.0, 0.0
        for s in samples:
            last = keep * (last + s - before)
            before = s
            out.append(last)
        samples = out
    return samples


def power(samples):
    return sum(s * s for s in samples) / len(samples) + 1e-12


def measure_hum(path):
    """What a phone plays of a background sound: its pitches and its rhythm."""
    with wave.open(str(path)) as f:
        rate = f.getframerate()
        samples = [s / 32768 for s in array.array("h", f.readframes(f.getnframes()))]
    heard = on_phone(samples, rate)
    lost = 10 * math.log10(power(samples) / power(heard))
    width = rate // 40
    levels = sorted(power(heard[i:i + width]) ** 0.5
                    for i in range(0, len(heard) - width, width))
    middle = levels[len(levels) // 2]
    peaks, lulls = levels[int(len(levels) * 0.97)], levels[int(len(levels) * 0.03)]
    # How quickly it changes, which tells a crackle from a slow roll.
    ordered = [power(heard[i:i + width]) ** 0.5
               for i in range(0, len(heard) - width, width)]
    busy = sum(abs(a - b) for a, b in zip(ordered, ordered[1:])) / sum(ordered)
    total = [0.0] * (SIZE // 2 - 1)
    for i in range(0, len(heard) - SIZE, 7000):
        total = [a + b for a, b in zip(total, spectrum(heard[i:i + SIZE]))]
    bands, freq = [], 200.0
    while freq < 9000:
        lo, hi = (int(f * SIZE / rate) for f in (freq, freq * 1.26))
        bands.append(sum(total[lo:max(hi, lo + 1)]))
        freq *= 1.26
    whole = sum(bands)
    return path.stem, (lost, peaks / (middle + 1e-9), lulls / (middle + 1e-9),
                       [math.sqrt(b / whole) for b in bands], busy)


def load(look, name):
    with wave.open(str(SOUNDS / look / f"{name}.wav")) as f:
        return [s / 32768 for s in array.array("h", f.readframes(f.getnframes()))]


def fft(x):
    if len(x) == 1:
        return x
    even, odd = fft(x[::2]), fft(x[1::2])
    half = len(x) // 2
    turn = [cmath.exp(-2j * math.pi * k / len(x)) * odd[k] for k in range(half)]
    return [even[k] + turn[k] for k in range(half)] + [
        even[k] - turn[k] for k in range(half)]


def spectrum(samples):
    """Power at each frequency, from the start of the sound."""
    part = (samples[:SIZE] + [0.0] * SIZE)[:SIZE]
    return [abs(v) ** 2 for v in fft(part)[1:SIZE // 2]]


def ear(freq):
    """How sensitive hearing is at a frequency (the A-weighting curve)."""
    f = freq * freq
    top = 12194 ** 2 * f * f
    low = math.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2))
    return (1.2589 * top / ((f + 20.6 ** 2) * low * (f + 12194 ** 2))) ** 2


def fingerprint(samples):
    """Energy by pitch (third-octave bands, as ears group it) and by moment."""
    out = []
    for start in (0, 700, 2048, 5000, 12000):
        power, freq = spectrum(samples[start:start + SIZE]), 100.0
        while freq < 12000:
            lo, hi = (int(f * SIZE / 44100) for f in (freq, freq * 1.26))
            out.append(sum(power[lo:max(hi, lo + 1)]))
            freq *= 1.26
    total = sum(out) or 1
    return [math.sqrt(v / total) for v in out]


def hiss(power):
    """Spectral flatness over the part of the range that carries the energy."""
    used = power[4:370]
    mean = sum(used) / len(used)
    smooth = [sum(used[i:i + 3]) / 3 + mean * 1e-6 for i in range(0, len(used), 3)]
    log = sum(math.log(v) for v in smooth) / len(smooth)
    return math.exp(log) / (sum(smooth) / len(smooth))


def dragging(samples, gap):
    """Loudness to the ear of a second of fast repeats, as the app plays them."""
    rng, out = random.Random(1), [0.0] * 44100
    at = 0.0
    while at < 0.9:
        pitch, start = rng.uniform(0.85, 1.15), int(at * 44100)
        for i in range(min(int(len(samples) / pitch), 44100 - start)):
            out[start + i] += samples[min(int(i * pitch), len(samples) - 1)]
        at += gap
    power = [0.0] * (SIZE // 2 - 1)
    for start in range(4410, 36000, 4410):
        power = [a + b for a, b in zip(power, spectrum(out[start:start + SIZE]))]
    total = sum(p * ear((i + 1) * 44100 / SIZE) for i, p in enumerate(power))
    return 10 * math.log10(2 * total / SIZE ** 2 / 8 + 1e-12)


def alike(a, b):
    return sum(x * y for x, y in zip(a, b))


def measure(key):
    look, name = key
    samples, loud = load(look, name), None
    if name in REPEATED:
        loud = dragging(
            samples, GAP.get(look, 0.032 if name in SURFACES else 0.018))
    phone = on_phone(samples, 44100)
    lost = 10 * math.log10(power(samples) / power(phone))
    return key, (spectrum(samples), fingerprint(samples), loud, lost,
                 make_sounds.heard(samples, 44100), waits(phone))


def waits(phone):
    """How long a sound takes to be heard, in ms: until it gets within 12 dB of
    its loudest moment on a phone."""
    width = 441
    levels = [power(phone[i:i + width]) for i in range(0, len(phone) - width, width)]
    loudest = max(levels)
    return next(i for i, level in enumerate(levels) if level > loudest / 16) * 10


def shipped_problems():
    """Each background sound's Ogg must be a fresh copy of its master."""
    problems = []
    masters = {p.stem: p for p in HUM_MASTERS.glob("*.wav")}
    for path in sorted((SOUNDS / "hum").iterdir()):
        if path.suffix != ".ogg" or path.stem not in masters:
            problems.append(f"{path.name} has no master in tool/hum")
    for name, master in sorted(masters.items()):
        shipped = SOUNDS / "hum" / f"{name}.ogg"
        if not shipped.exists():
            problems.append(f"{name} is not shipped: run tool/encode_hums.py")
            continue
        data = shipped.read_bytes()
        header = data.find(b"\x01vorbis")
        rate = int.from_bytes(data[header + 12:header + 16], "little")
        last = data.rfind(b"OggS")
        frames = int.from_bytes(data[last + 6:last + 14], "little")
        mark = "master " + hashlib.sha256(master.read_bytes()).hexdigest()[:16]
        with wave.open(str(master)) as f:
            right = (f.getframerate(), f.getnframes())
        if (rate, frames) != right or mark.encode() not in data[:4096]:
            problems.append(f"{name}.ogg is out of date: run tool/encode_hums.py")
    return problems


def main():
    check = "--check" in sys.argv
    names = sorted({p.stem for look in LOOKS for p in (SOUNDS / look).glob("*.wav")})
    # Only some looks have a fanfare of their own. The rest play their chime.
    own = [(look, name) for look, name in itertools.product(LOOKS, names)
           if (SOUNDS / look / f"{name}.wav").exists()]
    missing = [f"{look} has no {name}" for look, name in itertools.product(LOOKS, names)
               if name != "fanfare" and (look, name) not in own]
    prints, problems = {}, missing
    with ProcessPoolExecutor(max_workers=4) as pool:
        measured = dict(pool.map(measure, own, chunksize=8))
        hums = dict(pool.map(measure_hum, sorted(HUM_MASTERS.glob("*.wav"))))
    problems += shipped_problems()
    for name in names:
        rows = {"hiss": [], "pitch": [], "drag": [], "phone": [], "heard": []}
        for look in LOOKS:
            if (look, name) not in measured:
                for label in ("hiss", "pitch", "phone", "heard"):
                    rows[label].append(f"{'-':>9}")
                continue
            tones, prints[look, name], loud, lost, seems, wait = measured[look, name]
            # A touch is answered at once. Even a swelling bowl gets going sooner.
            if wait > 100:
                problems.append(f"{look} {name} starts late ({wait} ms)")
            rows["heard"].append(f"{seems:9.1f}")
            most = make_sounds.HEARD[name] + make_sounds.OFFSET.get(look, 0)
            if seems > most + 0.5:
                problems.append(f"{look} {name} seems louder than in other looks "
                                f"({seems - most:+.1f} dB): see make_sounds.HEARD")
            centre = sum(p * i for i, p in enumerate(tones, 1)) / sum(tones)
            static = hiss(tones)
            rows["phone"].append(f"{lost:9.1f}")
            if lost > 14 and look not in HUSHED:
                problems.append(f"{look} {name} is too deep for a phone ({lost:.1f} dB lost)")
            rows["hiss"].append(f"{static:9.2f}")
            rows["pitch"].append(f"{centre * 44100 / SIZE:9.0f}")
            # A shaker is meant to be a little grainy, and steam has to hiss.
            most = 0.2 if name == "shake" else 0.12
            if static > most and look != "paper" and (look, name) not in PUFFS | DENSE:
                problems.append(f"{look} {name} is mostly static ({static:.2f})")
            if name in REPEATED:
                rows["drag"].append(f"{loud:9.1f}")
                if loud > -20:
                    problems.append(f"{look} {name} is loud when repeated ({loud:.1f} dB)")
        if not check:
            print(f"\n{name:8}" + "".join(f"{look:>9}" for look in LOOKS))
            for label, row in rows.items():
                if row:
                    print(f"  {label:6}" + "".join(row))
    for name in names:
        for a, b in itertools.combinations(LOOKS, 2):
            if (a, name) not in prints or (b, name) not in prints:
                continue
            same = alike(prints[a, name], prints[b, name])
            if same > 0.95:
                problems.append(f"{name} is the same in {a} and {b} ({same:.0%})")
    for look in LOOKS:
        for a, b in itertools.combinations(SURFACES, 2):
            same = alike(prints[look, a], prints[look, b])
            if same > 0.93:
                problems.append(f"{look} {a} and {b} are the same ({same:.0%})")
    if not check:
        print("\nBackground sounds, as a phone plays them")
    for name, (lost, peaks, lulls, bands, busy) in hums.items():
        like = alike(bands, hums["rain"][3])
        if not check:
            print(f"  {name:11} drops {lost:4.1f} dB, loud parts x{peaks:4.1f}, "
                  f"quiet parts x{lulls:4.2f}, changes {busy:4.2f}, {like:.0%} like rain")
        # Either the pitches or the rhythm has to set it apart.
        # Rain never stops and starts, as a crackling fire does.
        if name not in STEADY and busy < 0.6 and (like > 0.9 or like > 0.87 and peaks < 2 and lulls > 0.4):
            problems.append(f"{name} sounds like rain on a phone ({like:.0%})")
        if lost > 13:
            problems.append(f"{name} is too deep for a phone ({lost:.1f} dB lost)")
    for a, b in itertools.combinations(hums, 2):
        same = alike(hums[a][3], hums[b][3])
        steady = {a, b} <= STEADY - {"waves"}
        pace = hums[a][4] / hums[b][4]
        if same > (0.985 if steady else 0.97) and 0.7 < pace < 1.4 and abs(
                hums[a][2] - hums[b][2]) < 0.3:
            problems.append(f"{a} and {b} sound the same on a phone ({same:.0%})")
    print("\n".join(problems) or "Every sound suits its look.")
    return 1 if check and problems else 0


if __name__ == "__main__":
    sys.exit(main())
