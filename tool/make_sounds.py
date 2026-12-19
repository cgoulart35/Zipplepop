#!/usr/bin/env python3
"""Synthesizes every sound effect into assets/sounds/<pack>. Standard library only.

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
TAU = 2 * math.pi


def decay(t, rate):
    return math.exp(-rate * t)


def sine(freq, t):
    return math.sin(TAU * freq * t)


def square(phase):
    """A softened square wave, so it buzzes without being harsh."""
    return math.tanh(3 * math.sin(phase))


def sweep(start, end, speed):
    """Phase of a tone that glides from one pitch to another."""
    return lambda t: TAU * (
        end * t + (start - end) * (1 - math.exp(-speed * t)) / speed
    )


def noise(seed, smooth):
    """Random hiss. Lower [smooth] is duller."""
    rng, last = random.Random(seed), 0.0

    def sample(_):
        nonlocal last
        last += (rng.uniform(-1, 1) - last) * smooth
        return last

    return sample


def melody(notes, gap, voice):
    """Plays voice(freq, t) for each note, [gap] seconds apart."""
    return lambda t: sum(
        voice(freq, t - i * gap) for i, freq in enumerate(notes) if t > i * gap
    )


def string(freq, seconds, softness, seed):
    """A plucked string (Karplus-Strong). More [softness] is duller."""
    rng = random.Random(seed)
    loop = [rng.uniform(-1, 1) for _ in range(int(RATE / freq))]
    for _ in range(softness):
        loop = [(loop[i] + loop[i - 1]) / 2 for i in range(len(loop))]
    samples = []
    for i in range(int(RATE * seconds) + 1):
        at = i % len(loop)
        samples.append(loop[at])
        loop[at] = 0.4985 * (loop[at] + loop[(at + 1) % len(loop)])
    return lambda t: samples[int(t * RATE)]


def candy():
    """Bright and bubbly."""
    glide, hiss = sweep(260, 1050, 38), noise(1, 0.7)
    tap, knock, spark = noise(2, 0.8), noise(3, 0.5), noise(4, 0.9)
    teeth, drop, rumble = noise(5, 0.45), sweep(170, 62, 30), noise(6, 0.08)

    def boing(t):
        wobble = 5 * decay(t, 5) * sine(13, t)
        return (math.sin(TAU * 175 * t + wobble) * decay(t, 8.5)
                + 0.25 * math.sin(2 * TAU * 175 * t + 2 * wobble) * decay(t, 13))

    return {
        "pop": (0.11, 0.8, lambda t: math.sin(glide(t)) * decay(t, 42)
                + 0.5 * hiss(t) * decay(t, 420)),
        "click": (0.05, 0.65, lambda t: 0.6 * sine(2100, t) * decay(t, 160)
                  + 0.5 * sine(620, t) * decay(t, 110)
                  + 0.6 * tap(t) * decay(t, 600)),
        "clack": (0.09, 0.75, lambda t: sine(330, t) * decay(t, 70)
                  + 0.5 * sine(1240, t) * decay(t, 130)
                  + 0.7 * knock(t) * decay(t, 380)),
        "tick": (0.025, 0.4, lambda t: sine(2900, t) * decay(t, 330)
                 + 0.4 * spark(t) * decay(t, 900)),
        "zip": (0.035, 0.5, lambda t: teeth(t) * decay(t, 170)
                + 0.3 * sine(1500, t) * decay(t, 200)),
        "boing": (0.5, 0.6, boing),
        "thud": (0.22, 0.8, lambda t: math.sin(drop(t)) * decay(t, 20)
                 + 0.6 * rumble(t) * decay(t, 90)),
        "chime": (1.0, 0.5, melody(
            (784.0, 987.8, 1174.7, 1568.0), 0.06,
            lambda f, t: sine(f, t) * decay(t, 5.5)
            + 0.18 * sine(f * 2.76, t) * decay(t, 14))),
        "clink": (0.2, 0.45, lambda t: sine(2350, t) * decay(t, 32)
                  + 0.6 * sine(3890, t) * decay(t, 48)
                  + 0.3 * sine(6120, t) * decay(t, 80)),
        "pluck": (1.2, 0.5, string(440, 1.2, 2, 41)),
    }


def neon():
    """Electric: frequency-modulated zaps and bells."""
    def fm(freq, ratio, depth, fade, bend):
        return lambda t: (math.sin(TAU * freq * t
                                   + depth * decay(t, bend) * sine(freq * ratio, t))
                          * decay(t, fade))

    laser, fall, buzz = sweep(1900, 240, 34), sweep(300, 48, 22), noise(11, 0.6)
    bell = lambda f, t: fm(f, 1.41, 2.2, 5, 9)(t)  # noqa: E731
    return {
        "pop": (0.13, 0.6, lambda t: math.sin(laser(t) + 1.5 * sine(90, t))
                * decay(t, 30)),
        "click": (0.05, 0.5, fm(1250, 2.0, 3, 95, 130)),
        "clack": (0.1, 0.6, fm(260, 3.5, 5, 48, 70)),
        "tick": (0.025, 0.35, fm(2200, 1.5, 2, 260, 300)),
        "zip": (0.035, 0.42, lambda t: fm(900, 2.7, 4, 130, 160)(t)
                + 0.3 * buzz(t) * decay(t, 260)),
        "boing": (0.55, 0.5, lambda t: math.sin(
            TAU * 130 * t + (3 + 2 * sine(9, t)) * sine(260, t) * decay(t, 4))
            * decay(t, 7)),
        "thud": (0.28, 0.8, lambda t: math.tanh(1.8 * math.sin(fall(t)))
                 * decay(t, 14)),
        "chime": (1.1, 0.45, melody((440.0, 659.3, 880.0, 1318.5), 0.075, bell)),
        "clink": (0.25, 0.4, fm(1760, 2.41, 2.5, 22, 30)),
        "pluck": (1.1, 0.42, fm(440, 1.0, 3, 5, 12)),
    }


def pastel():
    """Quiet wooden and felt sounds with nothing sharp in them."""
    def wood(freq, fade):
        return lambda t: ((sine(freq, t) + 0.22 * sine(freq * 3.9, t) * decay(t, 60))
                          * decay(t, fade) * min(1, t / 0.0025))

    felt, brush = noise(21, 0.12), noise(22, 0.16)
    drip, sway = sweep(240, 560, 26), sweep(150, 78, 18)
    return {
        "pop": (0.13, 0.5, lambda t: math.sin(drip(t)) * decay(t, 32)
                * min(1, t / 0.004)),
        "click": (0.07, 0.38, wood(740, 75)),
        "clack": (0.12, 0.48, wood(330, 42)),
        "tick": (0.035, 0.24, wood(1150, 170)),
        "zip": (0.045, 0.34, lambda t: brush(t) * decay(t, 95)
                * min(1, t / 0.003)),
        "boing": (0.5, 0.42, lambda t: math.sin(
            TAU * 150 * t + 2 * decay(t, 5) * sine(7, t)) * decay(t, 8)
            * min(1, t / 0.005)),
        "thud": (0.25, 0.6, lambda t: (math.sin(sway(t)) + 0.5 * felt(t)
                                       * decay(t, 50)) * decay(t, 18)
                 * min(1, t / 0.004)),
        "chime": (1.4, 0.36, melody(
            (523.3, 659.3, 784.0, 1046.5), 0.11,
            lambda f, t: wood(f, 4)(t))),
        "clink": (0.25, 0.3, wood(1320, 24)),
        "pluck": (1.2, 0.36, string(440, 1.3, 14, 43)),
    }


def retro():
    """Arcade blips and plastic snaps."""
    up, down, hit = sweep(330, 1400, 30), sweep(260, 55, 20), noise(31, 0.9)
    snap, rasp = noise(32, 0.55), noise(33, 0.75)

    def jump(t):
        return square(TAU * (180 * t + 420 * t * t)) * decay(t, 7)

    return {
        "pop": (0.1, 0.42, lambda t: square(up(t)) * decay(t, 36)),
        "click": (0.045, 0.5, lambda t: snap(t) * decay(t, 210)
                  + 0.5 * square(TAU * 1000 * t) * decay(t, 190)),
        "clack": (0.09, 0.6, lambda t: snap(t) * decay(t, 85)
                  + 0.6 * square(TAU * 240 * t) * decay(t, 80)),
        "tick": (0.022, 0.3, lambda t: square(TAU * 1800 * t) * decay(t, 320)),
        "zip": (0.035, 0.42, lambda t: rasp(t) * decay(t, 140)
                + 0.3 * square(TAU * 620 * t) * decay(t, 170)),
        "boing": (0.4, 0.38, jump),
        "thud": (0.2, 0.6, lambda t: square(down(t)) * decay(t, 18)
                 + 0.5 * hit(t) * decay(t, 70)),
        "chime": (0.75, 0.34, melody(
            (659.3, 784.0, 1046.5, 1318.5), 0.07,
            lambda f, t: square(TAU * f * t) * decay(t, 9))),
        "clink": (0.16, 0.3, melody(
            (1568.0, 2093.0), 0.035,
            lambda f, t: square(TAU * f * t) * decay(t, 34))),
        "pluck": (0.6, 0.34, lambda t: square(TAU * 440 * t) * decay(t, 10)),
    }


def save(path, seconds, peak, sample):
    samples = [sample(i / RATE) for i in range(int(RATE * seconds))]
    top = max(abs(s) for s in samples)
    count, fade = len(samples), int(RATE * 0.004)
    data = bytearray()
    for i, s in enumerate(samples):
        edge = min(1, (i + 1) / 24, (count - i) / fade)
        data += struct.pack("<h", int(s / top * peak * edge * 32767))
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(bytes(data))


def main():
    for pack in (candy, neon, pastel, retro):
        folder = OUT / pack.__name__
        folder.mkdir(parents=True, exist_ok=True)
        for name, (seconds, peak, sample) in pack().items():
            save(folder / f"{name}.wav", seconds, peak, sample)


if __name__ == "__main__":
    main()
