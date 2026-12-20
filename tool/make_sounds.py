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


def hush(seed, smooth):
    """Noise dulled twice, like a hand over fabric."""
    rough, last = noise(seed, smooth), 0.0

    def sample(t):
        nonlocal last
        last += (rough(t) - last) * smooth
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
    teeth, drop, rumble = noise(5, 0.2), sweep(170, 62, 30), noise(6, 0.08)
    blip, glug = sweep(700, 1500, 60), sweep(260, 760, 14)
    peel, spray, sugar = noise(7, 0.3), noise(8, 0.25), noise(9, 0.25)

    def boing(t):
        wobble = 5 * decay(t, 5) * sine(13, t)
        return (math.sin(TAU * 175 * t + wobble) * decay(t, 8.5)
                + 0.25 * math.sin(2 * TAU * 175 * t + 2 * wobble) * decay(t, 13))

    return {
        "pop": (0.11, lambda t: math.sin(glide(t)) * decay(t, 42)
                + 0.5 * hiss(t) * decay(t, 420)),
        "click": (0.05, lambda t: 0.6 * sine(2100, t) * decay(t, 160)
                  + 0.5 * sine(620, t) * decay(t, 110)
                  + 0.6 * tap(t) * decay(t, 600)),
        "clack": (0.09, lambda t: sine(330, t) * decay(t, 70)
                  + 0.5 * sine(1240, t) * decay(t, 130)
                  + 0.7 * knock(t) * decay(t, 380)),
        "tick": (0.025, lambda t: sine(2900, t) * decay(t, 330)
                 + 0.4 * spark(t) * decay(t, 900)),
        "zip": (0.04, lambda t: math.sin(blip(t)) * decay(t, 105)
                + 0.25 * teeth(t) * decay(t, 200)),
        "boing": (0.5, boing),
        "thud": (0.22, lambda t: math.sin(drop(t)) * decay(t, 20)
                 + 0.6 * rumble(t) * decay(t, 90)),
        "chime": (1.0, melody(
            (784.0, 987.8, 1174.7, 1568.0), 0.06,
            lambda f, t: sine(f, t) * decay(t, 5.5)
            + 0.18 * sine(f * 2.76, t) * decay(t, 14))),
        "clink": (0.2, lambda t: sine(2350, t) * decay(t, 32)
                  + 0.6 * sine(3890, t) * decay(t, 48)
                  + 0.3 * sine(6120, t) * decay(t, 80)),
        "pluck": (1.2, string(440, 1.2, 2, 41)),
        "rip": (0.06, lambda t: peel(t) * decay(t, 60)
                + 0.35 * sine(900, t) * decay(t, 90)),
        "splash": (0.32, lambda t: math.sin(glug(t)) * decay(t, 17)
                   + 0.35 * spray(t) * decay(t, 24)
                   + melody((620, 930), 0.07, lambda f, u: 0.35 * math.sin(
                       sweep(f, f * 1.6, 30)(u)) * decay(u, 38))(t)),
        "grain": (0.045, lambda t: sugar(t) * decay(t, 90) * min(1, t / 0.002)
                  + 0.2 * sine(1100, t) * decay(t, 130)),
    }


def neon():
    """Electric: frequency-modulated zaps and bells."""
    def fm(freq, ratio, depth, fade, bend):
        return lambda t: (math.sin(TAU * freq * t
                                   + depth * decay(t, bend) * sine(freq * ratio, t))
                          * decay(t, fade))

    laser, fall, buzz = sweep(1900, 240, 34), sweep(300, 60, 22), noise(11, 0.4)
    dive = sweep(1100, 190, 13)
    bell = lambda f, t: fm(f, 1.41, 2.2, 5, 9)(t)  # noqa: E731
    return {
        "pop": (0.13, lambda t: math.sin(laser(t) + 1.5 * sine(90, t))
                * decay(t, 30)),
        "click": (0.05, fm(1250, 2.0, 3, 95, 130)),
        "clack": (0.1, fm(260, 3.5, 5, 48, 70)),
        "tick": (0.025, fm(2200, 1.5, 2, 260, 300)),
        "zip": (0.04, fm(700, 2.0, 3, 110, 140)),
        "boing": (0.55, lambda t: math.sin(
            TAU * 130 * t + (3 + 2 * sine(9, t)) * sine(260, t) * decay(t, 4))
            * decay(t, 7)),
        "thud": (0.28, lambda t: math.sin(fall(t) + 0.8 * math.sin(2 * fall(t)))
                 * decay(t, 14)),
        "chime": (1.1, melody((440.0, 659.3, 880.0, 1318.5), 0.075, bell)),
        "clink": (0.25, fm(1320, 1.41, 1.8, 22, 30)),
        "pluck": (1.1, fm(440, 1.0, 3, 5, 12)),
        "rip": (0.07, lambda t: fm(190, 3.1, 6, 45, 20)(t)
                + 0.2 * buzz(t) * decay(t, 70)),
        "splash": (0.36, lambda t: math.sin(dive(t) + 1.5 * sine(34, t))
                   * decay(t, 11)),
        "grain": (0.045, fm(520, 1.5, 2.5, 100, 120)),
    }


def pastel():
    """Quiet wooden and felt sounds with nothing sharp in them."""
    def wood(freq, fade):
        return lambda t: ((sine(freq, t) + 0.22 * sine(freq * 3.9, t) * decay(t, 60))
                          * decay(t, fade) * min(1, t / 0.0025))

    felt, brush, tear = noise(21, 0.12), noise(22, 0.04), hush(23, 0.12)
    silk, ripple = hush(24, 0.1), sweep(210, 430, 12)
    drip, sway = sweep(240, 560, 26), sweep(170, 95, 18)
    return {
        "pop": (0.13, lambda t: math.sin(drip(t)) * decay(t, 32)
                * min(1, t / 0.004)),
        "click": (0.07, wood(560, 70)),
        "clack": (0.12, wood(330, 42)),
        "tick": (0.035, wood(880, 150)),
        "zip": (0.05, lambda t: wood(430, 85)(t)
                + 0.7 * brush(t) * decay(t, 80) * min(1, t / 0.006)),
        "boing": (0.5, lambda t: math.sin(
            TAU * 150 * t + 2 * decay(t, 5) * sine(7, t)) * decay(t, 8)
            * min(1, t / 0.005)),
        "thud": (0.25, lambda t: (math.sin(sway(t)) + 0.5 * felt(t)
                                       * decay(t, 50)) * decay(t, 18)
                 * min(1, t / 0.004)),
        "chime": (1.4, melody(
            (523.3, 659.3, 784.0, 1046.5), 0.11,
            lambda f, t: wood(f, 4)(t))),
        "clink": (0.28, wood(990, 20)),
        "pluck": (1.2, string(440, 1.3, 220, 43)),
        "rip": (0.08, lambda t: tear(t) * decay(t, 45) * min(1, t / 0.007)),
        "splash": (0.4, lambda t: math.sin(ripple(t)) * decay(t, 11)
                   * min(1, t / 0.012)),
        "grain": (0.06, lambda t: silk(t) * decay(t, 60) * min(1, t / 0.009)),
    }


def retro():
    """Arcade blips and plastic snaps."""
    up, down, hit = sweep(330, 1400, 30), sweep(260, 55, 20), noise(31, 0.9)
    snap, rasp, crunch = noise(32, 0.3), noise(33, 0.3), noise(34, 0.2)
    shred, spill, grit = noise(35, 0.3), noise(36, 0.2), noise(37, 0.25)
    plunge = sweep(800, 150, 14)

    def jump(t):
        return square(TAU * (180 * t + 420 * t * t)) * decay(t, 7)

    return {
        "pop": (0.1, lambda t: square(up(t)) * decay(t, 36)),
        "click": (0.045, lambda t: snap(t) * decay(t, 190)
                  + 0.7 * square(TAU * 800 * t) * decay(t, 170)),
        "clack": (0.09, lambda t: crunch(t) * decay(t, 85)
                  + 0.8 * square(TAU * 240 * t) * decay(t, 70)),
        "tick": (0.022, lambda t: square(TAU * 1800 * t) * decay(t, 320)),
        "zip": (0.04, lambda t: 0.6 * rasp(t) * decay(t, 130)
                + 0.8 * square(TAU * 420 * t) * decay(t, 120)),
        "boing": (0.4, jump),
        "thud": (0.2, lambda t: square(down(t)) * decay(t, 18)
                 + 0.5 * hit(t) * decay(t, 70)),
        "chime": (0.75, melody(
            (659.3, 784.0, 1046.5, 1318.5), 0.07,
            lambda f, t: square(TAU * f * t) * decay(t, 9))),
        "clink": (0.16, melody(
            (1568.0, 2093.0), 0.035,
            lambda f, t: square(TAU * f * t) * decay(t, 34))),
        "pluck": (0.6, lambda t: square(TAU * 440 * t) * decay(t, 10)),
        "rip": (0.07, lambda t: shred(t) * decay(t, 45)
                + 0.5 * square(TAU * 130 * t) * decay(t, 50)),
        "splash": (0.3, lambda t: 0.6 * square(plunge(t)) * decay(t, 14)
                   + spill(t) * decay(t, 18)),
        "grain": (0.04, lambda t: grit(t) * decay(t, 100)
                  + 0.4 * square(TAU * 300 * t) * decay(t, 120)),
    }


# How loud each sound is at its loudest moment, in decibels. Sounds that repeat
# quickly are lowest. Keeping this the same across packs means switching looks
# changes the character of a sound and not its volume.
LOUDNESS = {
    "pop": -14, "click": -20, "clack": -16, "tick": -27, "zip": -26,
    "boing": -12, "thud": -10.5, "chime": -16, "clink": -19, "pluck": -15,
    "rip": -21, "splash": -15, "grain": -28,
}
# Pastel promises calm, so it is always the quietest.
OFFSET = {"pastel": -5}


def loudest(samples):
    """The average power of the loudest 50 milliseconds."""
    width = int(RATE * 0.05)
    starts = range(0, max(1, len(samples) - width // 2), width // 2)
    return max(sum(s * s for s in samples[i:i + width]) for i in starts) / width


def save(path, seconds, loudness, sample):
    samples = [sample(i / RATE) for i in range(int(RATE * seconds))]
    count, fade = len(samples), int(RATE * 0.004)
    samples = [s * min(1, (i + 1) / 24, (count - i) / fade)
               for i, s in enumerate(samples)]
    gain = math.sqrt(10 ** (loudness / 10) / loudest(samples))
    gain = min(gain, 0.9 / max(abs(s) for s in samples))
    data = b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


def main():
    for pack in (candy, neon, pastel, retro):
        folder = OUT / pack.__name__
        folder.mkdir(parents=True, exist_ok=True)
        for name, (seconds, sample) in pack().items():
            loudness = LOUDNESS[name] + OFFSET.get(pack.__name__, 0)
            save(folder / f"{name}.wav", seconds, loudness, sample)


if __name__ == "__main__":
    main()
