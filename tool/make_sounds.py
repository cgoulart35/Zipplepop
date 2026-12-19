#!/usr/bin/env python3
"""Synthesizes every sound effect into assets/sounds. Standard library only.

All sounds are original, so there is nothing to license or credit.
Run from the repo root: python3 tool/make_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def render(seconds, sample):
    return [sample(i / RATE) for i in range(int(RATE * seconds))]


def sweep(start, end, speed):
    """Phase of a tone that glides from one pitch to another."""
    return lambda t: 2 * math.pi * (
        end * t + (start - end) * (1 - math.exp(-speed * t)) / speed
    )


def noise(seed, smooth):
    rng, last = random.Random(seed), 0.0

    def sample():
        nonlocal last
        last += (rng.uniform(-1, 1) - last) * smooth
        return last

    return sample


def save(name, samples, peak):
    top = max(abs(s) for s in samples)
    fade = int(RATE * 0.004)
    count = len(samples)
    data = bytearray()
    for i, s in enumerate(samples):
        edge = min(1, (i + 1) / 24, (count - i) / fade)
        data += struct.pack("<h", int(s / top * peak * edge * 32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(bytes(data))


def decay(t, rate):
    return math.exp(-rate * t)


def main():
    OUT.mkdir(parents=True, exist_ok=True)

    glide, hiss = sweep(260, 1050, 38), noise(1, 0.7)
    save("pop", render(0.11, lambda t: math.sin(glide(t)) * decay(t, 42)
                       + 0.5 * hiss() * decay(t, 420)), 0.8)

    hiss = noise(2, 0.8)
    save("click", render(0.05, lambda t: 0.6 * math.sin(2 * math.pi * 2100 * t) * decay(t, 160)
                         + 0.5 * math.sin(2 * math.pi * 620 * t) * decay(t, 110)
                         + 0.6 * hiss() * decay(t, 600)), 0.65)

    hiss2 = noise(3, 0.5)
    save("clack", render(0.09, lambda t: math.sin(2 * math.pi * 330 * t) * decay(t, 70)
                         + 0.5 * math.sin(2 * math.pi * 1240 * t) * decay(t, 130)
                         + 0.7 * hiss2() * decay(t, 380)), 0.75)

    hiss3 = noise(4, 0.9)
    save("tick", render(0.025, lambda t: math.sin(2 * math.pi * 2900 * t) * decay(t, 330)
                        + 0.4 * hiss3() * decay(t, 900)), 0.4)

    hiss4 = noise(5, 0.45)
    save("zip", render(0.035, lambda t: hiss4() * decay(t, 170)
                       + 0.3 * math.sin(2 * math.pi * 1500 * t) * decay(t, 200)), 0.5)

    def boing(t):
        wobble = 5 * math.exp(-5 * t) * math.sin(2 * math.pi * 13 * t)
        return math.sin(2 * math.pi * 175 * t + wobble) * decay(t, 8.5) \
            + 0.25 * math.sin(4 * math.pi * 175 * t + 2 * wobble) * decay(t, 13)
    save("boing", render(0.5, boing), 0.6)

    drop, hiss5 = sweep(170, 62, 30), noise(6, 0.08)
    save("thud", render(0.22, lambda t: math.sin(drop(t)) * decay(t, 20)
                        + 0.6 * hiss5() * decay(t, 90)), 0.8)

    def chime(t):
        total = 0.0
        for n, freq in enumerate((784.0, 987.8, 1174.7, 1568.0)):
            s = t - n * 0.06
            if s > 0:
                total += math.sin(2 * math.pi * freq * s) * decay(s, 5.5)
                total += 0.18 * math.sin(2 * math.pi * freq * 2.76 * s) * decay(s, 14)
        return total
    save("chime", render(1.0, chime), 0.5)

    save("clink", render(0.2, lambda t: math.sin(2 * math.pi * 2350 * t) * decay(t, 32)
                         + 0.6 * math.sin(2 * math.pi * 3890 * t) * decay(t, 48)
                         + 0.3 * math.sin(2 * math.pi * 6120 * t) * decay(t, 80)), 0.45)


if __name__ == "__main__":
    main()
