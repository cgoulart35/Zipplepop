#!/usr/bin/env python3
"""Synthesizes the sounds in assets/sounds. Standard library only.

These are all original. A few background sounds are real recordings instead:
see cut_recordings.py.
Run from the repo root: python3 tool/make_sounds.py
"""
import math
import random
import struct
import wave
from concurrent.futures import ProcessPoolExecutor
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


def bowl(partials, swell):
    """A sung note that swells in and shimmers as it fades."""
    return lambda t: sum(
        (sine(f, t) + 0.6 * sine(f * 1.004, t)) / (i + 1) ** 1.3 * decay(t, 1.2 + i)
        for i, f in enumerate(partials)) * min(1, t / swell)


def scattered(voice, seed, low, high, count, spread):
    """A few tiny notes close together, like grains under a finger."""
    rng = random.Random(seed)
    notes = [(spread * i / count + rng.uniform(0, spread / count / 2),
              low * (high / low) ** rng.random(), rng.uniform(0.5, 1))
             for i in range(count)]
    return lambda t: sum(size * voice(f, t - at) for at, f, size in notes if t >= at)


def creak(length, low, high, catch=0.0, body=0.4):
    """A squeak that bends from one pitch to another, for hinges and pulleys.

    [catch] is how many times a second it sticks and slips.
    """
    def sample(t):
        if t > length:
            return 0.0
        turn = TAU * (low * t + (high - low) * t * t / length / 2)
        grip = 1 if not catch else 0.35 + 0.65 * (0.5 + 0.5 * sine(catch, t)) ** 2
        return grip * (math.sin(turn) + body * math.sin(2 * turn)
                       + body * 0.6 * math.sin(3 * turn)) * math.sin(math.pi * t / length) ** 0.6
    return sample


def textures(voice, base, seed, tail=0.03):
    """The sounds toys repeat under a moving finger, in one look's own voice.

    Repeated static turns into a harsh roar, so these are made of notes.
    """
    def part(low, high, count, spread):
        seconds = spread + tail
        return seconds, scattered(voice, seed + count, base * low, base * high,
                                  count, spread)

    return {
        "grain": part(1.3, 2.6, 5, 0.03),
        "bead": part(1.7, 1.9, 1, 0.001),
        "scrape": part(0.75, 1.1, 3, 0.03),
        "shimmer": part(2.4, 3.6, 2, 0.02),
        "rub": part(0.45, 0.5, 1, 0.001),
        "rip": part(0.6, 1.9, 4, 0.034),
        "peel": part(1.05, 1.35, 2, 0.012),
        "shake": part(1.9, 3.1, 6, 0.055),
        # Catching and slipping quickly, like a wet finger on glass.
        "squeak": (0.05 + tail, lambda t: sum(
            voice(base * 1.1 * 1.1 ** i, t - 0.012 * i)
            for i in range(5) if t >= 0.012 * i)),
    }


def later(start, voice):
    """Delays a sound, for things that happen in two steps."""
    return lambda t: voice(t - start) if t >= start else 0.0


def blend(*voices):
    return lambda t: sum(voice(t) for voice in voices)


def air(seed, freq, narrow, fade, attack=0.003):
    """A puff of air around one pitch, which is softer than plain hiss."""
    rng, low, band = random.Random(seed), 0.0, 0.0
    pitch = freq if callable(freq) else lambda t: freq

    def sample(t):
        nonlocal low, band
        f = 2 * math.sin(math.pi * min(pitch(t), 7000) / RATE)
        low += f * band
        band += f * (rng.uniform(-1, 1) - low - band / narrow)
        return band * decay(t, fade) * min(1, t / attack)

    return sample


def tine(freq, partials, fade, attack=0.001):
    """One music box note. Partials are (multiple of the pitch, loudness)."""
    return lambda t: min(1, t / attack) * sum(
        size * sine(freq * ratio, t) * decay(t, fade * (0.6 + 0.4 * ratio))
        for ratio, size in partials)


def echo(voice, gap=0.085, fade=0.42, repeats=3):
    """Repeats a tone, quieter each time, as if in a huge empty room."""
    return lambda t: sum(
        voice(t - i * gap) * fade ** i for i in range(repeats + 1) if t >= i * gap)


def candy():
    """Bright and bubbly."""
    glide, hiss = sweep(260, 1050, 38), noise(1, 0.7)
    tap, knock, spark = noise(2, 0.8), noise(3, 0.5), noise(4, 0.9)
    teeth, drop, rumble = noise(5, 0.2), sweep(170, 62, 30), noise(6, 0.08)
    blip, glug = sweep(700, 1500, 60), sweep(260, 760, 14)
    peel, spray, sugar = noise(7, 0.3), noise(8, 0.25), noise(9, 0.25)

    def boing(t):
        wobble = 5 * decay(t, 5) * sine(13, t)
        # The higher notes are what a phone can play.
        return ((math.sin(TAU * 175 * t + wobble)
                 + 0.45 * math.sin(3 * (TAU * 175 * t + wobble)) * decay(t, 4))
                * decay(t, 8.5)
                + 0.25 * math.sin(2 * TAU * 175 * t + 2 * wobble) * decay(t, 13))

    def gum(t):
        # A bubble blown until it bursts.
        if t < 0.07:
            return 0.45 * math.sin(sweep(260, 640, 12)(t)) * min(1, t / 0.02)
        return (math.sin(sweep(1250, 420, 50)(t - 0.07))
                + 0.5 * hiss(t) * decay(t - 0.07, 260)) * decay(t - 0.07, 40)

    sprinkles = melody((1568, 2093, 1760, 2637, 2349), 0.032,
                       lambda f, t: sine(f, t) * decay(t, 30))
    return {
        "pop": (0.19, gum),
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
                 + 0.45 * math.sin(sweep(900, 420, 40)(t)) * decay(t, 26)
                 + 0.6 * rumble(t) * decay(t, 90)),
        "chime": (1.1, lambda t: melody((784.0, 987.8, 1174.7, 1568.0), 0.07,
                                  lambda f, u: sine(f, u) * decay(u, 5.5)
                                  + 0.2 * sine(f * 3, u) * decay(u, 12))(t)
                  + 0.4 * later(0.3, sprinkles)(t)),
        "clink": (0.32, sprinkles),
        "pluck": (1.2, string(440, 1.2, 2, 41)),
        "splash": (0.32, lambda t: math.sin(glug(t)) * decay(t, 17)
                   + 0.35 * spray(t) * decay(t, 24)
                   + melody((620, 930), 0.07, lambda f, u: 0.35 * math.sin(
                       sweep(f, f * 1.6, 30)(u)) * decay(u, 38))(t)),
        "bowl": (2.4, bowl((392, 788, 1180), 0.35)),
        **textures(lambda f, t: math.sin(sweep(f, f * 1.7, 70)(t)) * decay(t, 130),
                   900, 200),
        "note": (1.1, tine(1046.5, ((1, 1), (2.76, 0.3)), 5)),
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
    def hum_tube(t):
        # A neon tube flickering on.
        on = 1.0 if (t * 38) % 1 < 0.55 or t > 0.16 else 0.15
        return on * sum(math.sin(TAU * 120 * n * t) / n for n in (1, 2, 3, 5, 7))
    return {
        "pop": (0.13, lambda t: math.sin(laser(t) + 1.5 * sine(90, t))
                * decay(t, 30)),
        "click": (0.05, fm(1250, 2.0, 3, 95, 130)),
        "clack": (0.2, blend(fm(230, 3.5, 5, 30, 40), lambda t: 0.5 * hum_tube(t) * decay(t, 16))),
        "tick": (0.025, fm(2200, 1.5, 2, 260, 300)),
        "zip": (0.04, fm(700, 2.0, 3, 110, 140)),
        "boing": (0.6, lambda t: math.sin(TAU * 110 * t + (4 + 3 * math.sin(
            TAU * (4 * t + 14 * t * t))) * sine(220, t)) * decay(t, 5.5)),
        "thud": (0.34, lambda t: math.sin(sweep(420, 62, 20)(t) + 1.2 * math.sin(
            2 * sweep(420, 62, 20)(t))) * decay(t, 11)),
        "chime": (1.1, melody((440.0, 659.3, 880.0, 1318.5), 0.075, bell)),
        "clink": (0.25, fm(1320, 1.41, 1.8, 22, 30)),
        "pluck": (1.1, fm(440, 1.0, 3, 5, 12)),
        "splash": (0.5, lambda t: math.sin(sweep(2400, 160, 8)(t) + 2.2 * sine(46, t))
                   * decay(t, 8)),
        "bowl": (2.4, lambda t: fm(294, 2.0, 1.6, 1.2, 0.8)(t) * min(1, t / 0.25)),
        **textures(lambda f, t: fm(f, 1.5, 1.6, 110, 140)(t),
                   600, 210),
        "note": (1.1, lambda t: fm(523.3, 3.0, 1.6, 5, 7)(t)),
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
        "clack": (0.16, blend(wood(294, 44), later(0.04, wood(392, 48)))),
        "tick": (0.035, wood(880, 150)),
        "zip": (0.05, lambda t: wood(430, 85)(t)
                + 0.7 * brush(t) * decay(t, 80) * min(1, t / 0.006)),
        "boing": (0.5, lambda t: math.sin(
            TAU * 150 * t + 2 * decay(t, 5) * sine(7, t)) * decay(t, 8)
            * min(1, t / 0.005)),
        "thud": (0.25, lambda t: (math.sin(sway(t)) + 0.35 * felt(t)
                                       * decay(t, 50)) * decay(t, 18)
                 * min(1, t / 0.004)),
        "chime": (1.4, melody(
            (523.3, 659.3, 784.0, 1046.5), 0.11,
            lambda f, t: wood(f, 4)(t))),
        "clink": (0.28, wood(990, 20)),
        "pluck": (1.2, string(440, 1.3, 600, 43)),
        "splash": (0.4, lambda t: math.sin(ripple(t)) * decay(t, 11)
                   * min(1, t / 0.012)),
        "bowl": (2.4, bowl((262, 525), 0.5)),
        **textures(lambda f, t: sine(f, t) * decay(t, 85) * min(1, t / 0.006),
                   400, 220, 0.05),
        "note": (1.1, tine(392, ((1, 1),), 4.5, 0.006)),
    }


def retro():
    """Arcade blips and plastic snaps."""
    up, down, hit = sweep(330, 1400, 30), sweep(420, 80, 20), noise(31, 0.9)
    snap, rasp, crunch = noise(32, 0.3), noise(33, 0.3), noise(34, 0.2)
    shred, spill, grit = noise(35, 0.3), noise(36, 0.2), noise(37, 0.25)
    plunge = sweep(800, 150, 14)

    def jump(t):
        return square(TAU * (180 * t + 420 * t * t)) * decay(t, 7)

    def steps(notes, each, fade):
        # Old consoles faked chords and swoops by jumping between notes.
        return lambda t: (square(TAU * notes[min(int(t / each), len(notes) - 1)] * t)
                          * decay(t, fade))

    def rumble(seed, hold, fade):
        # Their static was coarse, because it only changed now and then.
        rng, last = random.Random(seed), [0, 0.0]

        def sample(t):
            if int(t * RATE / hold) != last[0]:
                last[:] = [int(t * RATE / hold), rng.choice((-1, 1))]
            return last[1] * decay(t, fade)

        return sample
    return {
        "pop": (0.12, steps((440, 660, 1100), 0.022, 24)),
        "click": (0.045, lambda t: snap(t) * decay(t, 190)
                  + 0.7 * square(TAU * 800 * t) * decay(t, 170)),
        "clack": (0.1, blend(steps((520, 260, 130), 0.02, 34), rumble(34, 14, 70))),
        "tick": (0.022, lambda t: square(TAU * 1400 * t) * decay(t, 320)),
        "zip": (0.05, steps((390, 520, 780), 0.011, 70)),
        "boing": (0.42, steps([220 * 2 ** (n / 12) for n in (0, 3, 7, 12, 5, 8, 12, 17)], 0.045, 7)),
        "thud": (0.26, blend(steps((240, 180, 130, 95, 70), 0.03, 13), rumble(31, 60, 22))),
        "chime": (0.95, steps([523.3 * 2 ** (n / 12) for n in (0, 4, 7, 12, 4, 7, 12, 16, 7, 12, 16, 19)],
                        0.05, 4)),
        "clink": (0.16, melody(
            (1568.0, 2093.0), 0.035,
            lambda f, t: square(TAU * f * t) * decay(t, 34))),
        "pluck": (0.6, lambda t: (square(TAU * 440 * t)
                                  + 0.7 * square(TAU * 880 * t)) * decay(t, 10)),
        "splash": (0.36, blend(rumble(36, 34, 12), steps((980, 740, 560, 420, 310), 0.045, 12))),
        "bowl": (2.4, lambda t: math.tanh(1.6 * bowl((330, 662), 0.2)(t))),
        **textures(lambda f, t: square(TAU * f * t) * decay(t, 120),
                   480, 230),
        "note": (1.1, lambda t: square(TAU * 523.3 * t) * decay(t, 7)),
    }


def wood():
    """Knocks on carved blocks, and a marimba."""
    def block(freq, fade):
        return lambda t: (sine(freq, t) * decay(t, fade)
                          + 0.45 * sine(freq * 3.93, t) * decay(t, fade * 2.4)
                          + 0.18 * sine(freq * 9.2, t) * decay(t, fade * 5))

    tap, knock, saw = noise(41, 0.35), noise(42, 0.2), noise(43, 0.22)
    dust, splinter, rub = noise(44, 0.16), noise(45, 0.3), noise(46, 0.14)
    hollow, bend = sweep(290, 520, 40), sweep(150, 88, 25)
    def ruler(t):
        # Held on a table's edge and twanged, speeding up as it is pulled in.
        turn = TAU * (46 * t + 34 * t * t)
        slap = max(0.0, math.sin(turn)) ** 6
        return slap * (sine(420, t) + 0.6 * sine(1130, t)) * decay(t, 5.5)

    def creak(low, high, fade):
        glide = sweep(low, high, 18)
        return lambda t: max(0.0, math.sin(glide(t))) ** 4 * (
            sine(640, t) + 0.5 * sine(1510, t)) * decay(t, fade)

    def log(freq, fade):
        # Hollow, so the second knock is the wood answering.
        return blend(block(freq, fade), later(0.028, lambda t: 0.5 * block(
            freq * 0.74, fade * 1.2)(t)))
    return {
        "pop": (0.16, blend(lambda t: math.sin(hollow(t)) * decay(t, 32), log(560, 60))),
        "click": (0.06, lambda t: block(980, 95)(t) + 0.3 * tap(t) * decay(t, 400)),
        "clack": (0.16, log(440, 44)),
        "tick": (0.03, block(1650, 210)),
        "zip": (0.05, creak(130, 210, 45)),
        "boing": (0.6, ruler),
        "thud": (0.24, lambda t: math.sin(bend(t)) * decay(t, 20)
                 + 0.9 * sine(340, t) * decay(t, 32)
                 + 0.5 * dust(t) * decay(t, 80)),
        "chime": (1.2, melody((523.3, 659.3, 784.0, 1046.5), 0.085,
                              lambda f, t: block(f, 8)(t))),
        "clink": (0.22, block(1250, 30)),
        "pluck": (1.0, lambda t: block(440, 7)(t)),
        "splash": (0.42, melody((392, 523.3, 466.2, 698.5, 587.3), 0.055,
                              lambda f, u: block(f, 30)(u))),
        "bowl": (2.4, bowl((220, 872), 0.25)),
        **textures(lambda f, t: block(f, 130)(t),
                   620, 240),
        "note": (1.1, tine(523.3, ((1, 1), (3.93, 0.5), (9.2, 0.15)), 9)),
    }


def space():
    """Low, floating tones that echo away."""
    def pad(freq, fade, wobble=5):
        return lambda t: (math.sin(TAU * freq * t + 0.5 * sine(wobble, t))
                          + 0.3 * sine(freq * 2.01, t)) * decay(t, fade)

    rise, dive, sink = sweep(170, 620, 18), sweep(720, 130, 11), sweep(190, 58, 14)
    static, dustcloud = noise(51, 0.12), noise(52, 0.1)
    def theremin(low, high, fade, speed=7):
        glide = sweep(low, high, speed)
        return lambda t: (math.sin(glide(t) + 1.1 * math.sin(TAU * 6 * t))
                          + 0.25 * math.sin(2 * glide(t))) * decay(t, fade) * min(
                              1, t / 0.008)

    def beacon(freq, fade):
        # A computer talking: two quick notes, then silence and an echo.
        return blend(pad(freq, fade), later(0.045, pad(freq * 1.5, fade)))
    return {
        "pop": (0.45, echo(lambda t: math.sin(sweep(1500, 190, 22)(t)) * decay(t, 18), 0.11, 0.38)),
        "click": (0.32, echo(beacon(780, 60), 0.12, 0.35)),
        "clack": (0.4, echo(blend(pad(250, 34), lambda t: 0.6 * math.sin(
            sweep(900, 300, 40)(t)) * decay(t, 45)), 0.1)),
        "tick": (0.035, pad(1500, 180)),
        "zip": (0.05, pad(540, 95, 60)),
        "boing": (0.9, echo(theremin(210, 520, 6, 5), 0.17, 0.35)),
        "thud": (0.45, echo(lambda t: math.sin(sink(t)) * decay(t, 16) + 0.45 * math.sin(
            sweep(840, 430, 18)(t)) * decay(t, 20), 0.12, 0.3)),
        "chime": (1.8, echo(melody((392.0, 587.3, 784.0, 1174.7), 0.12,
                                   lambda f, t: pad(f, 5)(t)), 0.21, 0.4)),
        "clink": (0.6, echo(beacon(1180, 24), 0.13, 0.4)),
        "pluck": (1.2, echo(
            lambda t: pad(440, 7)(t) + 0.8 * pad(220, 5)(t), 0.16, 0.35)),
        "splash": (0.8, echo(lambda t: math.sin(sweep(140, 980, 5)(t) + 1.5 * sine(31, t))
                             * decay(t, 7) * min(1, t / 0.03), 0.15, 0.4)),
        "bowl": (2.6, blend(bowl((196, 294, 588), 0.5), lambda t: 0.35 * math.sin(
            TAU * 830 * t + 2 * sine(0.7, t)) * min(1, t / 0.7) * decay(t, 1.1))),
        **textures(lambda f, t: pad(f, 42, 9)(t) * min(1, t / 0.003),
                   520, 250, 0.12),
        "note": (1.1, echo(pad(349.2, 5), 0.18, 0.4)),
    }


def ocean():
    """Bubbles, drips and soft washes."""
    def bubble(low, high, speed, fade):
        glide = sweep(low, high, speed)
        return lambda t: math.sin(glide(t)) * decay(t, fade) * min(1, t / 0.0015)

    foam, wash, spray = noise(61, 0.14), noise(62, 0.1), noise(63, 0.12)
    sand, deep = noise(64, 0.15), sweep(160, 70, 16)
    def dolphin(t):
        call = sweep(700, 1900, 7)(t) if t < 0.2 else (
            sweep(700, 1900, 7)(0.2) - sweep(1650, 800, 7)(0) + sweep(
                1650, 800, 7)(t - 0.2))
        return math.sin(call + 0.5 * sine(24, t)) * decay(t, 6) * min(1, t / 0.02)

    def sonar(freq, fade):
        return echo(lambda t: (sine(freq, t) + 0.2 * sine(freq * 2, t))
                    * decay(t, fade) * min(1, t / 0.004), 0.19, 0.45)
    return {
        "pop": (0.16, bubble(260, 1000, 16, 24)),
        "click": (0.1, blend(bubble(700, 1500, 50, 60), later(0.04, bubble(1200, 2300, 60, 80)))),
        "clack": (0.12, lambda t: bubble(300, 520, 40, 48)(t)
                  + 0.4 * foam(t) * decay(t, 120)),
        "tick": (0.03, bubble(1000, 3000, 80, 150)),
        "zip": (0.05, bubble(520, 1000, 60, 90)),
        "boing": (0.5, dolphin),
        "thud": (0.34, blend(lambda t: math.sin(deep(t)) * decay(t, 15),
                            bubble(230, 480, 12, 16), air(67, 420, 1.4, 14, 0.02))),
        "chime": (1.6, echo(melody((587.3, 740.0, 880.0, 1174.7), 0.11, lambda f, t: math.sin(
            sweep(f * 0.82, f, 45)(t)) * decay(t, 7)), 0.2, 0.35)),
        "clink": (0.75, sonar(1150, 16)),
        "pluck": (0.9, lambda t: math.sin(sweep(280, 440, 30)(t)) * decay(t, 7)
                  + 0.6 * sine(880, t) * decay(t, 9)),
        "splash": (0.42, lambda t: 0.9 * foam(t) * decay(t, 12) * min(1, t / 0.008)
                   + bubble(260, 900, 14, 16)(t)
                   + melody((480, 820), 0.1, lambda f, u: 0.5 * bubble(
                       f, f * 1.9, 30, 32)(u))(t)),
        "bowl": (2.4, bowl((330, 496), 0.4)),
        **textures(lambda f, t: bubble(f * 0.7, f * 1.9, 45, 85)(t),
                   640, 260, 0.045),
        "note": (1.1, lambda t: math.sin(sweep(470, 523.3, 40)(t)) * decay(t, 5)
        + 0.45 * sine(1046.5, t) * decay(t, 7)),
    }


def paper():
    """Rustles, taps and pencil strokes."""
    def tap(freq, fade, seed, smooth):
        hit = noise(seed, smooth)
        return lambda t: (hit(t) * decay(t, fade)
                          + 0.35 * sine(freq, t) * decay(t, fade * 0.9))

    def rustle(seed, smooth, fade):
        soft = hush(seed, smooth)
        return lambda t: soft(t) * decay(t, fade) * min(1, t / 0.006)

    rub, pencil = hush(86, 0.12), rustle(83, 0.2, 55)
    seeds = rustle(89, 0.6, 30)
    crease, scribble, crumple = noise(71, 0.16), noise(72, 0.13), noise(73, 0.12)
    shuffle, flap = noise(74, 0.12), sweep(230, 110, 30)
    def riffle(gap, count, fade, seed):
        flaps = [air(seed + i, 1300 + 130 * i, 1.6, 130) for i in range(count)]
        return lambda t: sum(flaps[i](t - i * gap * (1 - 0.04 * i)) * 0.93 ** i
                             for i in range(count)
                             if t >= i * gap * (1 - 0.04 * i)) * decay(t, fade)
    return {
        "pop": (0.16, blend(air(75, 900, 2.5, 45), lambda t: 0.6 * math.sin(
            sweep(330, 620, 30)(t)) * decay(t, 34))),
        "click": (0.04, tap(1500, 190, 76, 0.2)),
        "clack": (0.08, tap(430, 85, 77, 0.13)),
        "tick": (0.02, tap(2100, 380, 78, 0.25)),
        "zip": (0.05, air(72, lambda t: 1400 + 22000 * t, 2, 60, 0.005)),
        "boing": (0.5, riffle(0.034, 13, 3, 180)),
        "thud": (0.3, blend(lambda t: math.sin(flap(t)) * decay(t, 20),
                           air(73, 520, 1.1, 24), later(0.05, air(93, 1500, 1.2, 22)))),
        "chime": (0.9, melody((659.3, 784.0, 987.8, 1318.5), 0.075,
                              lambda f, t: sine(f, t) * decay(t, 10)
                              + 0.2 * sine(f * 2, t) * decay(t, 25))),
        "clink": (0.14, lambda t: sine(1760, t) * decay(t, 42)
                  + 0.5 * tap(2400, 160, 79, 0.4)(t)),
        "pluck": (0.8, string(440, 0.9, 12, 80)),
        "splash": (0.5, blend(riffle(0.041, 9, 5, 200), air(74, 2400, 1, 9, 0.05))),
        "bowl": (2.2, bowl((440, 1245), 0.12)),
        # Paper is the one look where a soft rustle is the right sound.
        "grain": (0.06, rustle(81, 0.14, 70)),
        "bead": (0.03, tap(1500, 260, 82, 0.12)),
        "scrape": (0.07, lambda t: pencil(t) * (0.6 + 0.4 * sine(90, t))),
        "shimmer": (0.04, tap(2600, 200, 84, 0.2)),
        "rub": (0.07, rustle(85, 0.07, 55)),
        "rip": (0.07, lambda t: crease(t) * decay(t, 50) * abs(sine(70, t))),
        "peel": (0.06, lambda t: 0.5 * rub(t) * decay(t, 65)
                 + 0.5 * math.sin(sweep(700, 1000, 30)(t)) * decay(t, 80)),
        "note": (1.1, string(523.3, 1.1, 4, 88)),
        "shake": (0.07, lambda t: seeds(t) * abs(sine(45, t))),
        "squeak": (0.07, lambda t: 0.4 * rub(t) * decay(t, 60)
                   + math.sin(sweep(900, 1500, 18)(t) + sine(120, t))
                   * decay(t, 45)),
    }


def mono():
    """Tiny, dry and exact."""
    def dot(freq, fade):
        return lambda t: sine(freq, t) * decay(t, fade)

    return {
        "pop": (0.06, dot(620, 80)),
        "click": (0.025, dot(1250, 230)),
        "clack": (0.05, dot(520, 110)),
        "tick": (0.015, dot(2300, 420)),
        "zip": (0.025, dot(900, 220)),
        "boing": (0.25, lambda t: math.sin(sweep(260, 180, 14)(t)) * decay(t, 16)),
        "thud": (0.12, dot(150, 38)),
        "chime": (0.5, melody((784.0, 1174.7), 0.11, lambda f, t: dot(f, 12)(t))),
        "clink": (0.08, dot(1568, 70)),
        "pluck": (0.4, dot(440, 14)),
        "splash": (0.14, lambda t: math.sin(sweep(420, 260, 30)(t)) * decay(t, 32)),
        "bowl": (2.0, bowl((466,), 0.3)),
        **textures(lambda f, t: dot(f, 240)(t),
                   760, 280, 0.02),
        "note": (1.1, dot(880, 11)),
    }


def candle():
    """Low, round and hushed, for winding down."""
    def glow(freq, fade, attack=0.004):
        return lambda t: ((sine(freq, t) + 0.35 * sine(freq * 0.5, t)
                           + 0.15 * sine(freq * 2, t) * decay(t, 30))
                          * decay(t, fade) * min(1, t / attack))

    flame, wax = hush(301, 0.12), sweep(300, 190, 16)
    return {
        "pop": (0.28, blend(air(303, lambda t: 500 + 900 * t, 1.6, 16, 0.02),
                           lambda t: 0.7 * math.sin(sweep(180, 300, 20)(t))
                           * decay(t, 22) * min(1, t / 0.006))),
        "click": (0.07, glow(440, 75, 0.002)),
        "clack": (0.14, glow(250, 38, 0.002)),
        "tick": (0.05, blend(glow(540, 110, 0.002), later(0.016, glow(810, 170, 0.002)))),
        "zip": (0.05, glow(360, 90, 0.003)),
        "boing": (0.55, lambda t: math.sin(
            TAU * 115 * t + 1.6 * decay(t, 4) * sine(5, t)) * decay(t, 6.5)
            * min(1, t / 0.01)),
        "thud": (0.4, lambda t: (sine(98, t) + 0.8 * sine(196, t) + 0.5 * sine(294, t)
                                  ) * decay(t, 10) * min(1, t / 0.006)),
        "chime": (1.7, melody((293.7, 370.0, 440.0, 587.3), 0.15,
                              lambda f, t: glow(f, 4)(t))),
        "clink": (0.35, glow(830, 15)),
        "pluck": (1.2, lambda t: glow(440, 5, 0.008)(t)),
        "splash": (0.7, blend(air(304, lambda t: 950 - 700 * t, 1.8, 5, 0.07),
                             lambda t: 0.25 * math.sin(wax(t)) * decay(t, 10))),
        "bowl": (2.6, bowl((147, 294, 441), 0.6)),
        "note": (1.5, glow(523.3, 3.5, 0.004)),
        **textures(lambda f, t: glow(f, 80)(t), 330, 300, 0.05),
    }


def garden():
    """Chirps, petals and snapping twigs."""
    def chirp(low, high, fade, flutter=28):
        glide = sweep(low, high, 45)
        return lambda t: (math.sin(glide(t) + 0.9 * sine(flutter, t))
                          * decay(t, fade) * min(1, t / 0.002))

    twig, leaf = noise(311, 0.3), hush(312, 0.2)
    trill = melody((2100, 2500, 2200), 0.05,
                   lambda f, t: chirp(f, f * 1.25, 45)(t))
    def song(t):
        # Three rising whistles, then a trill, like a small bird.
        notes = ((0, 1900, 2500), (0.13, 2100, 2750), (0.26, 2300, 1900),
                 (0.37, 2600, 2400), (0.43, 2600, 2400), (0.49, 2600, 2400))
        return sum(chirp(low, high, 26)(t - at) for at, low, high in notes if t >= at)

    def frog(t):
        # A croak is one low note switched on and off very fast.
        beat = 0.5 + 0.5 * math.sin(TAU * 34 * t)
        note = TAU * (340 + 70 * math.sin(math.pi * min(1, t / 0.3))) * t
        return (math.sin(note) + 0.5 * math.sin(2 * note)) * beat ** 2 * (
            decay(t, 5) * min(1, t / 0.02))

    def bee(t):
        wings = TAU * 215 * t + 0.6 * sine(9, t)
        return sum(math.sin(n * wings) / n for n in (1, 2, 3, 4)) * min(
            1, t / 0.006) * decay(t, 60)
    return {
        "pop": (0.12, lambda t: chirp(700, 1700, 45)(t)
                + 0.3 * sine(350, t) * decay(t, 60)),
        "click": (0.05, lambda t: 0.5 * twig(t) * decay(t, 330)
                  + sine(1750, t) * decay(t, 130) + 0.5 * sine(820, t) * decay(t, 120)),
        "clack": (0.14, blend(lambda t: 0.6 * twig(t) * decay(t, 240) + sine(700, t) * decay(t, 70),
                             later(0.035, lambda t: 0.5 * sine(980, t) * decay(t, 80)))),
        "tick": (0.03, chirp(2700, 1800, 170)),
        "zip": (0.05, bee),
        "boing": (0.45, frog),
        # An apple landing on the grass, with one small bounce.
        "thud": (0.34, blend(*(later(at, lambda t, f=freq, z=size: z * (
            math.sin(sweep(f * 1.5, f, 40)(t)) + 0.5 * sine(f * 2.4, t)
            * decay(t, 25)) * decay(t, 26)) for at, freq, size in (
                (0, 175, 1), (0.13, 235, 0.45))), air(315, 800, 1.2, 26, 0.008))),
        "chime": (1.0, lambda t: 0.6 * song(t) + melody(
            (880.0, 1108.7, 1318.5), 0.12,
            lambda f, u: 0.7 * sine(f, u) * decay(u, 7))(t)),
        "clink": (0.2, chirp(2300, 1900, 28, 40)),
        "pluck": (0.9, string(440, 1.0, 30, 313)),
        "splash": (0.35, lambda t: leaf(t) * 1.2 * decay(t, 14) * min(1, t / 0.01)
                   + 0.5 * trill(t) + 0.4 * sine(420, t) * decay(t, 16)),
        "bowl": (2.4, bowl((587, 880), 0.3)),
        "note": (1.0, lambda t: chirp(740, 784, 6, 7)(t)
                 + 0.3 * sine(1568, t) * decay(t, 14)),
        **textures(lambda f, t: 0.7 * chirp(f * 1.5, f, 110, 60)(t)
                   + 0.6 * sine(f * 0.5, t) * decay(t, 110), 1250, 310),
    }


def ice():
    """Crystal pings and tiny cracks."""
    def ping(freq, fade):
        return lambda t: (sine(freq, t) * decay(t, fade)
                          + 0.55 * sine(freq * 2.32, t) * decay(t, fade * 1.5)
                          + 0.35 * sine(freq * 4.25, t) * decay(t, fade * 2.2))

    crack = noise(321, 0.5)
    def lake(high, low, fade, speed=16):
        # Ice on a lake carries high notes faster, so cracks go "pew".
        glide = sweep(high, low, speed)
        return lambda t: (math.sin(glide(t)) + 0.3 * math.sin(2.32 * glide(t))
                          ) * decay(t, fade)

    shards = melody((2093, 1568, 2637, 1760, 2349, 1397), 0.052,
                    lambda f, t: ping(f, 24)(t))
    return {
        "pop": (0.24, blend(lake(2600, 420, 17, 24), lambda t: 0.25 * crack(t) * decay(t, 500))),
        "click": (0.06, ping(1650, 85)),
        "clack": (0.2, blend(ping(620, 30), later(0.03, ping(930, 40)),
                            lambda t: 0.5 * crack(t) * decay(t, 260))),
        "tick": (0.035, ping(2450, 160)),
        "zip": (0.05, ping(1150, 105)),
        "boing": (0.7, echo(lake(3200, 240, 9, 13), 0.16, 0.35, 2)),
        "thud": (0.3, blend(lambda t: sine(190, t) * decay(t, 17), lake(900, 230, 20, 30))),
        "chime": (1.5, melody((1046.5, 1318.5, 1568.0, 2093.0), 0.085,
                              lambda f, t: ping(f, 5)(t))),
        "clink": (0.35, ping(2050, 16)),
        "pluck": (1.1, ping(440, 6)),
        "splash": (0.55, shards),
        "bowl": (2.6, bowl((784, 1822), 0.2)),
        "note": (1.4, ping(1046.5, 4)),
        **textures(lambda f, t: ping(f, 115)(t), 1000, 320),
    }


def steam():
    """Brass, clockwork and a little puff of steam."""
    def brass(freq, fade):
        return lambda t: sum(
            sine(freq * ratio, t) * size * decay(t, fade * (0.7 + 0.3 * i))
            for i, (ratio, size) in enumerate(
                ((1, 1), (1.52, 0.6), (2.44, 0.5), (3.41, 0.3))))

    puff, gear = hush(331, 0.3), noise(332, 0.35)
    def clang(freq, fade, size=1.0):
        # Struck plate: overtones that don't line up, beating against each other.
        return lambda t: size * sum(
            level * (sine(freq * ratio, t) + 0.6 * sine(freq * ratio * 1.013, t))
            * decay(t, fade * (0.8 + 0.35 * i))
            for i, (ratio, level) in enumerate(
                ((1, 0.8), (2.76, 0.7), (4.07, 0.45), (5.4, 0.35))))

    def organ(freq):
        # A steam organ pipe, with its breathy start and wavering note.
        breath = air(int(freq), freq * 2, 4, 14)

        def pipe(t):
            turn = TAU * freq * t + 0.12 * math.sin(TAU * 6.5 * t)
            return (math.sin(turn) + 0.45 * math.sin(2 * turn)
                    + 0.2 * math.sin(3 * turn) + 0.5 * breath(t)
                    ) * decay(t, 4.5) * min(1, t / 0.012)

        return pipe

    def gears(freq, gap, teeth, fade):
        return lambda t: sum(
            (0.8 + 0.2 * (i % 2)) * brass(freq * (1 + 0.12 * (i % 2)), fade)(
                t - i * gap) for i in range(teeth) if t >= i * gap)

    def spring(t):
        # High notes run ahead of low ones along a metal coil.
        return sum(0.72 ** k * math.sin(sweep(2600, 260, 42)(t - k * 0.062))
                   * decay(t - k * 0.062, 20) for k in range(7) if t >= k * 0.062)

    organs = [organ(f) for f in (349.2, 440.0, 523.3, 698.5)]
    return {
        "pop": (0.24, blend(air(333, lambda t: 2600 - 5000 * t, 1.6, 20),
                           lambda t: 0.45 * math.sin(sweep(700, 1350, 14)(t))
                           * decay(t, 24))),
        "click": (0.13, blend(clang(1150, 75), later(0.05, clang(1700, 60, 0.8)),
                              lambda t: 0.3 * gear(t) * decay(t, 400))),
        "clack": (0.4, blend(clang(430, 13), later(0.035, clang(610, 22, 0.5)),
                            lambda t: 0.9 * sine(170, t) * decay(t, 45))),
        "tick": (0.05, blend(brass(1900, 190), lambda t: 0.8 * sine(950, t)
                              * decay(t, 130))),
        "zip": (0.06, gears(820, 0.014, 3, 230)),
        "boing": (0.6, blend(spring, lambda t: 0.5 * brass(150, 8)(t))),
        "thud": (0.4, blend(lambda t: sine(104, t) * decay(t, 18)
                           + 0.6 * sine(208, t) * decay(t, 24),
                           air(334, 620, 1.2, 16, 0.01), clang(300, 30, 0.3))),
        "chime": (1.7, lambda t: sum(organs[i](t - i * 0.13) for i in range(4)
                                  if t >= i * 0.13)
                  + later(0.52, clang(1396, 5, 0.3))(t)),
        "clink": (0.5, blend(clang(1280, 10), later(0.07, clang(1290, 14, 0.4)))),
        "pluck": (1.2, lambda t: sine(440, t) * decay(t, 5)
                  + 0.5 * sine(881, t) * decay(t, 9)
                  + 0.5 * sine(2758, t) * decay(t, 26)),
        "splash": (0.6, blend(air(335, lambda t: 1500 + 2600 * t, 2, 7, 0.02),
                             lambda t: 0.3 * math.sin(sweep(900, 1500, 5)(t))
                             * decay(t, 9) * min(1, t / 0.05))),
        "bowl": (2.5, bowl((247, 375, 603), 0.15)),
        "note": (1.3, blend(clang(1046.5, 7, 0.4), lambda t: sine(523.3, t) * decay(t, 5)
                            + 0.8 * sine(1569.9, t) * decay(t, 7))),
        **{**textures(lambda f, t: clang(f, 125)(t), 620, 337),
           # Cogs and ratchets instead of cloth and sticky tape.
           "rip": (0.075, gears(540, 0.017, 4, 190)),
           "grain": (0.06, gears(1250, 0.011, 4, 260))},
    }


def plush():
    """Muffled squeaks and soft little boops."""
    def boop(freq, fade, bend=1.35):
        glide = sweep(freq * bend, freq, 35)
        return lambda t: ((math.sin(glide(t)) + 0.25 * math.sin(3 * glide(t)))
                          * decay(t, fade) * min(1, t / 0.005))

    fluff = hush(341, 0.16)

    def toy_squeak(t):
        up = sweep(620, 1250, 22)(t)
        return (math.sin(up) + 0.45 * math.sin(2 * up)) * math.sin(
            math.pi * min(1, t / 0.16)) if t < 0.16 else 0.0

    def squeaker(low, high, length):
        # In on the press, out on the release.
        def sample(t):
            part = t / length
            if part >= 1:
                return 0.0
            turn = TAU * (low * t + (high - low) * length / math.pi
                          * (1 - math.cos(math.pi * part)) / 1)
            return (math.sin(turn) + 0.5 * math.sin(2 * turn)
                    + 0.25 * math.sin(3 * turn)) * math.sin(math.pi * part) ** 0.6

        return sample
    return {
        "pop": (0.18, toy_squeak),
        "click": (0.07, boop(680, 75)),
        "clack": (0.16, lambda t: math.sin(sweep(250, 400, 24)(t)) * decay(t, 34)
                  * min(1, t / 0.008) + 0.7 * fluff(t) * decay(t, 60)),
        "tick": (0.04, boop(1080, 140)),
        "zip": (0.05, boop(500, 95, 0.7)),
        "boing": (0.5, blend(squeaker(420, 620, 0.2), later(0.23, squeaker(560, 330, 0.24)))),
        "thud": (0.26, lambda t: boop(120, 22, 1.5)(t) + 0.6 * boop(250, 30)(t)
                 + 1.6 * fluff(t) * decay(t, 35)),
        "chime": (1.2, melody((698.5, 880.0, 1046.5), 0.13,
                              lambda f, t: boop(f, 9, 1.12)(t))),
        "clink": (0.3, blend(boop(1250, 26, 0.8), later(0.06, boop(1570, 30, 0.8)),
                            later(0.12, boop(1050, 30, 0.8)))),
        "pluck": (0.8, boop(440, 10, 1.25)),
        "splash": (0.4, melody((420, 560, 340), 0.07,
                               lambda f, t: boop(f, 24, 0.6)(t))),
        "bowl": (2.2, bowl((349, 1047), 0.45)),
        "note": (0.9, lambda t: (sine(659.3, t) + 0.3 * sine(1978, t)
                                 + 0.4 * sine(329.6, t)) * decay(t, 9)
                 * min(1, t / 0.006)),
        **textures(lambda f, t: boop(f, 95)(t), 560, 340, 0.045),
    }


def bell(freq, fade, partials=((1, 1), (2.0, 0.5), (2.76, 0.4), (5.4, 0.2))):
    return lambda t: sum(size * sine(freq * ratio, t) * decay(t, fade * ratio ** 0.6)
                         for ratio, size in partials)


def glug(low, high, speed, fade):
    """One bubble: a note that slides up as it shrinks."""
    glide = sweep(low, high, speed)
    return lambda t: math.sin(glide(t)) * decay(t, fade) * min(1, t / 0.004)


def arch(low, high, length):
    """Phase of a note that rises to [high] and comes back by [length]."""
    return lambda t: TAU * (low * t + (high - low) * (
        t / 2 - length / (4 * math.pi) * math.sin(TAU * t / length)))


def comic():
    """Slide whistles, bonks and a xylophone, like an old cartoon."""
    def xylo(freq, fade):
        return lambda t: (sine(freq, t) * decay(t, fade)
                          + 0.55 * sine(freq * 3, t) * decay(t, fade * 1.8)
                          + 0.2 * sine(freq * 6.1, t) * decay(t, fade * 3))

    def whistle(low, high, speed, fade):
        glide = sweep(low, high, speed)
        return lambda t: (math.sin(glide(t) + 0.25 * sine(6, t))
                          + 0.15 * math.sin(3 * glide(t))) * decay(t, fade) * min(
                              1, t / 0.01)

    def harp(t):
        # A jaw harp: one low twang, with a mouth opening and closing over it.
        mouth = 850 + 550 * sine(7 + 5 * t, t)
        return sum(math.exp(-((n * 124 - mouth) / 330) ** 2) * sine(n * 124, t)
                   for n in range(2, 14)) * decay(t, 5) * min(1, t / 0.003)

    return {
        "pop": (0.16, blend(glug(420, 1500, 34, 26), lambda t: 0.6 * xylo(700, 90)(t))),
        "click": (0.07, lambda t: math.sin(sweep(1900, 1150, 70)(t)) * decay(t, 75)),
        "clack": (0.2, blend(xylo(523, 34), later(0.06, xylo(392, 36)))),
        "tick": (0.04, xylo(1568, 170)),
        "zip": (0.05, whistle(600, 2200, 30, 45)),
        "boing": (0.75, harp),
        "thud": (0.34, blend(lambda t: math.sin(sweep(460, 105, 16)(t)) * decay(t, 14),
                             lambda t: 0.5 * xylo(262, 30)(t))),
        "chime": (1.1, melody((523.3, 659.3, 784.0, 1046.5, 784.0, 1046.5), 0.085, lambda f, t:
                              xylo(f, 9)(t))),
        "clink": (0.5, bell(2093, 9, ((1, 1), (2.7, 0.4)))),
        "pluck": (0.7, lambda t, s=string(440, 0.8, 3, 401): s(t) * decay(t, 6)),
        "splash": (0.55, blend(whistle(1500, 380, 5, 5),
                               later(0.3, lambda t, a=air(402, 900, 1.6, 24): 1.6 * a(t)))),
        "bowl": (2.2, lambda t: (math.sin(TAU * 784 * t + 0.9 * sine(5.5, t))
                                 + 0.2 * sine(1568, t)) * decay(t, 1.6) * min(1, t / 0.25)),
        # A toy piano.
        "note": (1.0, bell(523.3, 5, ((1, 0.6), (2.02, 0.8), (4.2, 0.6), (6.6, 0.25)))),
        **textures(lambda f, t: xylo(f, 120)(t), 820, 400),
    }


def bakery():
    """Biscuits, mixing bowls and a kitchen timer."""
    def china(freq, fade):
        return bell(freq, fade, ((1, 1), (1.58, 0.55), (2.91, 0.35)))

    def snap(seed, freq, crumbs):
        # A biscuit breaking: a few dry cracks, not one burst of static.
        rng = random.Random(seed)
        bits = [(0.0 if i == 0 else rng.uniform(0.004, 0.011 * crumbs),
                 air(seed + i, freq * rng.uniform(0.7, 1.5), 4, 170),
                 1.0 if i == 0 else rng.uniform(0.3, 0.8)) for i in range(crumbs)]
        return lambda t: sum(size * bit(t - at) for at, bit, size in bits if t >= at)

    def pin(freq, fade):
        return lambda t: (sine(freq, t) + 0.6 * sine(freq * 2.4, t) * decay(t, 50)
                          ) * decay(t, fade)

    pour = melody((330, 392, 440, 523, 622, 740), 0.075,
                  lambda f, t: glug(f, f * 1.7, 22, 24)(t))
    return {
        # The lid popping on a jar of jam.
        "pop": (0.16, blend(lambda t: math.sin(sweep(980, 520, 60)(t)) * decay(t, 42),
                            later(0.03, china(1250, 60)))),
        "click": (0.09, blend(snap(411, 1700, 3), lambda t: 0.5 * sine(1250, t) * decay(t, 130))),
        "clack": (0.2, blend(pin(330, 36), later(0.055, pin(415, 42)))),
        "tick": (0.035, lambda t: (sine(2350, t) + 0.5 * sine(1500, t)) * decay(t, 210)),
        "zip": (0.06, lambda t: sum(china(1150 + 160 * i, 190)(t - i * 0.015)
                                    for i in range(3) if t >= i * 0.015)),
        # A jelly, wobbling on its plate.
        "boing": (0.65, lambda t: (math.sin(TAU * 205 * t + 5 * sine(8, t))
                                   + 0.5 * math.sin(TAU * 410 * t + 10 * sine(8, t)))
                  * decay(t, 6) * min(1, t / 0.015)),
        # Dough dropped on a floury counter.
        "thud": (0.28, blend(lambda t: (0.8 * sine(125, t) + 0.8 * sine(250, t)
                                                + 0.5 * sine(510, t)) * decay(t, 21),
                             air(412, 520, 1.4, 24, 0.008))),
        # Ding! Then a fainter one.
        "chime": (1.8, blend(bell(1568, 3.2), later(0.34, lambda t: 0.6 * bell(1568, 3.2)(t)))),
        "clink": (0.4, blend(china(1480, 16), later(0.09, china(1560, 20)))),
        "pluck": (1.0, china(440, 7)),
        "splash": (0.62, pour),
        "bowl": (2.4, bowl((494, 780, 1437), 0.35)),
        "note": (1.2, china(1046.5, 5)),
        **textures(lambda f, t: china(f, 130)(t), 640, 410),
        # Whole handfuls of crumbs.
        "grain": (0.07, blend(snap(430, 1300, 5), scattered(
            lambda f, t: 0.5 * sine(f, t) * decay(t, 200), 431, 900, 1700, 5, 0.04))),
    }


def chalk():
    """Taps, strokes and a school bell."""
    def tap(seed, freq, fade, dusty=0.3):
        # Chalk on slate: a dry knock, and the board behind it.
        dust = air(seed, freq * 1.9, 5, fade * 1.6, 0.001)
        return lambda t: ((sine(freq, t) + 0.5 * sine(freq * 1.47, t)) * decay(t, fade)
                          + dusty * dust(t))

    def stroke(seed, low, high, length):
        # Chalk skips along the board, catching many times a second.
        rasp = air(seed, lambda t: low + (high - low) * t / length, 11, 1, 0.01)
        return lambda t: (rasp(t) * (0.6 + 0.4 * sine(62, t))
                          * max(0.0, 1 - t / length) ** 0.5)

    def recorder(freq, fade):
        breath = air(int(freq), freq * 2, 6, 8)
        return lambda t: (math.sin(TAU * freq * t + 0.1 * sine(5, t))
                          + 0.3 * sine(freq * 2, t) + 0.1 * sine(freq * 3, t)
                          + 0.3 * breath(t)) * decay(t, fade) * min(1, t / 0.02)

    return {
        # A board rubber patted clean.
        "pop": (0.16, blend(air(421, 620, 2, 30, 0.005),
                            lambda t: 0.7 * math.sin(sweep(420, 260, 40)(t)) * decay(t, 34))),
        "click": (0.07, tap(422, 1480, 85)),
        # The stick snapping, and the bit that lands.
        "clack": (0.2, blend(tap(423, 780, 60), later(0.075, lambda t, v=tap(424, 1050, 70):
                                                     0.6 * v(t)))),
        "tick": (0.035, blend(tap(425, 1400, 260), later(0.007, tap(430, 2500, 200)))),
        "zip": (0.07, stroke(426, 1100, 1900, 0.065)),
        # An elastic band stretched over a desk.
        "boing": (0.55, lambda t: sum(
            math.sin(n * (TAU * 165 * t + 1.3 * decay(t, 7) * sine(11, t))) / n
            for n in (1, 2, 3, 4)) * decay(t, 7) * min(1, t / 0.003)),
        # A desk lid.
        "thud": (0.3, blend(lambda t: (0.8 * sine(135, t) + 0.8 * sine(318, t) * decay(t, 14)
                                       + 0.5 * sine(590, t) * decay(t, 12))
                            * decay(t, 19), later(0.045, lambda t, a=air(427, 700, 2, 40):
                                                  0.7 * a(t)))),
        # The bell at the end of the day.
        "chime": (2.0, melody((659.3, 523.3, 587.3, 392.0), 0.24,
                              lambda f, t: bell(f, 3.4)(t))),
        "clink": (0.55, bell(1318, 8)),
        "pluck": (0.8, lambda t: (0.6 * sine(440, t) + 0.8 * sine(880, t)
                                  + 0.6 * sine(1325, t) * decay(t, 4)) * decay(t, 7)),
        # A wet sponge: two wipes and a drip.
        "splash": (0.6, blend(stroke(428, 500, 1000, 0.2), later(0.2, stroke(429, 900, 450, 0.2)),
                              later(0.42, lambda t: 0.5 * glug(700, 1500, 40, 30)(t)))),
        "bowl": (2.4, recorder(392, 1.4)),
        "note": (1.0, recorder(523.3, 3.5)),
        **textures(lambda f, t, v={}: v.setdefault(f, blend(
            tap(int(f), f, 150, 0.0), later(0.009, tap(int(f) + 1, f * 1.6, 120, 0.0))))(t), 840, 420),
        "scrape": (0.075, stroke(435, 900, 1300, 0.07)),
    }


def haunted():
    """Friendly ghosts, rattling bones and a bubbling cauldron."""
    def bone(freq, fade):
        return lambda t: (sine(freq, t) + 0.7 * sine(freq * 1.64, t)
                          + 0.3 * sine(freq * 2.9, t)) * decay(t, fade)

    def ghost(low, high, length):
        turn, breath = arch(low, high, length), air(441, (low + high) / 2, 8, 0.5, 0.05)
        return lambda t: (math.sin(turn(t) + 0.7 * sine(5.5, t))
                          + 0.25 * math.sin(2 * turn(t)) + 0.4 * breath(t)) * (
                              math.sin(math.pi * min(1, t / length)) ** 0.8)

    def organ(freq, fade):
        return lambda t: sum(size * math.sin(TAU * freq * n * t + 0.15 * sine(6, t))
                             for n, size in ((0.5, 0.5), (1, 1), (2, 0.6), (3, 0.35), (4, 0.3))
                             ) * decay(t, fade) * min(1, t / 0.015)

    flaps = [air(442 + i, 900 + 150 * i, 11, 130, 0.004) for i in range(3)]
    boil = melody((260, 350, 300, 420, 330, 500), 0.07,
                  lambda f, t: glug(f, f * 2.2, 18, 22)(t))
    return {
        "pop": (0.3, echo(blend(glug(240, 620, 22, 26), later(0.05, glug(380, 900, 26, 34))),
                          0.11, 0.3, 1)),
        "click": (0.08, bone(1050, 95)),
        "clack": (0.22, blend(bone(540, 45), later(0.05, bone(690, 50)),
                              later(0.085, bone(610, 60)))),
        "tick": (0.035, bone(1650, 200)),
        # A bat going by.
        "zip": (0.075, lambda t: sum(flaps[i](t - i * 0.021) for i in range(3)
                                     if t >= i * 0.021)),
        "boing": (0.75, ghost(330, 640, 0.72)),
        # A heavy door, closing somewhere below.
        "thud": (0.5, echo(blend(lambda t: (sine(92, t) + 0.8 * sine(184, t)
                                            + 0.6 * sine(276, t) + 0.6 * sine(460, t)) * decay(t, 15),
                                 air(445, 420, 1.6, 18, 0.01)), 0.15, 0.3, 1)),
        "chime": (1.9, melody((440.0, 523.3, 622.3, 880.0), 0.17, lambda f, t: organ(f, 3)(t))),
        "clink": (0.7, echo(bell(1180, 11, ((1, 1), (1.41, 0.7), (2.1, 0.4))), 0.16, 0.35, 2)),
        # A harpsichord.
        "pluck": (1.0, lambda t: sum(sine(440 * n, t) / n ** 0.8 * decay(t, 4 + n)
                                     for n in range(1, 9))),
        "splash": (0.65, boil),
        # A choir of them.
        "bowl": (2.6, lambda t: sum(
            (math.sin(TAU * f * t + 1.1 * sine(4.6 + 0.5 * i, t))
             + 0.3 * math.sin(2 * TAU * f * t)) * decay(t, 1.1)
            for i, f in enumerate((440, 523.3, 622.3))) * min(1, t / 0.5)),
        "note": (1.3, lambda t: organ(523.3, 4)(t)),
        **textures(lambda f, t: bone(f, 130)(t), 720, 440),
    }


def jungle():
    """Marimbas, hand drums and noisy neighbors."""
    def marimba(freq, fade):
        return lambda t: (sine(freq, t) * decay(t, fade) + 0.4 * sine(freq * 3.93, t)
                          * decay(t, fade * 3) + 0.15 * sine(freq * 9.2, t)
                          * decay(t, fade * 7)) * min(1, t / 0.001)

    def skin(freq, fade, slap):
        glide, hand = sweep(freq * 1.5, freq, 45), air(int(freq), freq * 5, 2.5, 120)
        return lambda t: (math.sin(glide(t)) + 0.5 * sine(freq * 2.14, t) * decay(t, 18)
                          ) * decay(t, fade) + slap * hand(t)

    def bamboo(freq, fade):
        return lambda t: (sine(freq, t) + 0.5 * sine(freq * 2.6, t) * decay(t, 60)
                          + 0.35 * sine(freq * 0.5, t)) * decay(t, fade)

    def hoot(low, high, length):
        turn = arch(low, high, length)
        return lambda t: 0.0 if t > length else (
            math.sin(turn(t)) + 0.5 * math.sin(2 * turn(t)) + 0.2 * math.sin(3 * turn(t))
        ) * math.sin(math.pi * t / length) ** 0.7

    def parrot(t):
        turn = arch(1250, 2100, 0.16)(t)
        return (math.sin(turn + 1.6 * sine(88, t)) + 0.4 * math.sin(2 * turn)) * decay(
            t, 14) * min(1, t / 0.006)

    seeds = scattered(lambda f, t: air(451, f, 6, 120)(t) if t < 0.04 else 0.0,
                      452, 1500, 2600, 7, 0.22)
    return {
        "pop": (0.22, skin(330, 26, 0.5)),
        "click": (0.07, bamboo(1380, 100)),
        "clack": (0.2, blend(bamboo(470, 42), later(0.07, bamboo(620, 48)))),
        "tick": (0.035, bamboo(1950, 210)),
        "zip": (0.07, lambda t: sum(bamboo(760 + 90 * i, 230)(t - i * 0.016)
                                    for i in range(4) if t >= i * 0.016)),
        # Ooh-ooh-aah!
        "boing": (0.62, blend(hoot(360, 520, 0.14), later(0.18, hoot(400, 600, 0.14)),
                              later(0.36, hoot(520, 900, 0.24)))),
        "thud": (0.38, blend(skin(112, 13, 1.2), lambda t: 0.6 * sine(336, t) * decay(t, 18)
                             + 0.45 * sine(560, t) * decay(t, 26))),
        "chime": (1.3, melody((523.3, 587.3, 784.0, 880.0, 1174.7), 0.1,
                              lambda f, t: marimba(f, 6)(t))),
        "clink": (0.24, parrot),
        # A thumb piano.
        "pluck": (1.1, lambda t: sine(440, t) * decay(t, 5) + 0.7 * sine(2420, t) * decay(t, 9)
                  + 0.2 * sine(442.5, t) * decay(t, 4)),
        "splash": (0.5, blend(glug(380, 900, 16, 17), later(0.09, glug(560, 1300, 20, 22)), seeds)),
        # A wooden flute.
        "bowl": (2.4, lambda t, a=air(453, 660, 8, 1.2, 0.1): (
            math.sin(TAU * 330 * t + 0.5 * sine(4.5, t)) + 0.5 * sine(660, t)
            + 0.4 * a(t)) * decay(t, 1.3) * min(1, t / 0.2)),
        "note": (1.2, lambda t: marimba(523.3, 5)(t) + 0.6 * sine(261.6, t) * decay(t, 6)
                 + 0.5 * sine(1400, t) * decay(t, 9)),
        # Seed pods: each tap rattles once.
        **textures(lambda f, t: bamboo(f, 110)(t)
                   + 0.6 * later(0.01, bamboo(f * 1.35, 110))(t),
                   640, 450),
    }


# The looks below also have real recordings, cut by cut_recordings.py. Their
# names are left out here.


def pirate():
    """Coins, rope and creaking planks."""
    def doubloon(freq, fade):
        # A coin's own notes crowd together, and it flips over as it rings.
        return lambda t: sum(size * sine(freq * ratio, t) * decay(t, fade * rate)
                             for ratio, size, rate in (
                                 (1, 0.8, 1), (1.62, 0.7, 1.2), (2.18, 0.45, 1.5))
                             ) * (1 + 0.3 * sine(38, t))

    def glint(freq):
        return lambda t: (sine(freq, t) + 0.4 * sine(freq * 1.5, t) * decay(t, 140)
                          ) * decay(t, 90) * min(1, t / 0.0008)

    def plank(freq, fade):
        return lambda t: (sine(freq, t) + 0.7 * sine(freq * 1.83, t) * decay(t, 40)
                          + 0.5 * sine(freq * 3.1, t) * decay(t, 90)) * decay(t, fade)

    def rope(t):
        # A slack line pulled tight, thrumming against the mast.
        turn = TAU * 196 * t + 2.2 * decay(t, 5) * sine(7.5, t)
        return sum(math.sin(n * turn) / n ** 1.1 for n in (1, 2, 3, 4, 5)) * decay(
            t, 4.5) * min(1, t / 0.004) + 0.5 * plank(520, 60)(t)

    return {
        "click": (0.09, blend(plank(720, 70), later(0.03, lambda t: 0.5 * plank(980, 90)(t)))),
        "tick": (0.04, plank(940, 170)),
        # Rope running through a pulley.
        "zip": (0.07, lambda t: sum((1 - 0.12 * i) * plank(560 + 70 * i, 200)(t - i * 0.017)
                                    for i in range(4) if t >= i * 0.017)),
        "pluck": (0.9, rope),
        **textures(lambda f, t: doubloon(f, 85)(t), 830, 510),
        # Gold catching the light: bright little glints, two or three at once.
        "shimmer": (0.07, scattered(lambda f, t: glint(f)(t), 512, 2500, 3900, 3, 0.03)),
        # Feet on planks, and canvas.
        "rub": (0.07, plank(430, 90)),
        "rip": (0.07, lambda t: sum(plank(f, 150)(t - i * 0.016) for i, f in enumerate(
            (640, 910, 560, 1040)) if t >= i * 0.016)),
        # A dry pulley.
        "squeak": (0.09, blend(
            creak(0.05, 980, 700, 0, 0.7), later(0.045, creak(0.045, 720, 900, 0, 0.7)))),
    }


def west():
    """Saloon piano, spurs and a twangy guitar."""
    def piano(freq, fade=3.2):
        # Every key has two strings, and nobody has tuned them in years.
        return lambda t: sum(
            (sine(freq * n * (1 + 0.0004 * n * n), t) + 0.9 * sine(freq * n * 1.011, t))
            / n ** 1.25 * decay(t, fade * (0.7 + 0.35 * n)) for n in range(1, 7)
        ) * min(1, t / 0.001) + 0.5 * sine(freq * 7.3, t) * decay(t, 90)

    low, high = string(147, 1.7, 14, 521), string(220, 1.7, 9, 522)

    def twang(voice, bend, speed):
        # The tremolo arm: time runs fast and slow, and the pitch goes with it.
        def sample(t):
            at = max(0.0, t + bend * math.sin(TAU * speed * t) * min(1, t * 6)) * RATE
            part = at % 1
            return (1 - part) * voice((int(at) + 0.5) / RATE) + part * voice(
                (int(at) + 1.5) / RATE)
        return sample

    def steel(freq, fade):
        return lambda t: sum(size * sine(freq * ratio, t) * decay(t, fade * rate)
                             for ratio, size, rate in ((1, 1, 1), (2.32, 0.8, 1.3),
                                                       (4.25, 0.5, 2), (6.63, 0.2, 3)))

    def muted(freq, fade):
        # A hand resting on the strings.
        return lambda t: sum(math.sin(TAU * freq * n * t + n) / n ** 0.8
                             for n in (1, 2, 3, 4)) * decay(t, fade) * min(1, t / 0.0012)

    def rattle(t):
        # A rattlesnake, at a friendly distance.
        return sum((0.6 + 0.4 * (i % 2)) * sine(2350 + 260 * (i % 3), t - i * 0.0095)
                   * decay(t - i * 0.0095, 420) for i in range(9) if t >= i * 0.0095)

    return {
        "click": (0.06, muted(760, 130)),
        # A horseshoe ringing on a stake, then settling.
        "clack": (0.5, blend(steel(690, 11), later(0.085, lambda t: 0.6 * steel(705, 16)(t)),
                             later(0.15, lambda t: 0.35 * steel(698, 20)(t)))),
        "tick": (0.035, muted(1150, 240)),
        "zip": (0.07, lambda t: sum(muted(520 * 1.17 ** i, 210)(t - i * 0.015)
                                    for i in range(4) if t >= i * 0.015)),
        "boing": (0.75, lambda t, v=twang(low, 0.007, 5.5): v(t) * decay(t, 2.2)),
        # Two keys, then a whole run of them when something's finished.
        "chime": (1.3, blend(lambda t: 0.8 * piano(784)(t),
                             later(0.09, lambda t: piano(1046.5)(t)))),
        "fanfare": (1.5, lambda t: sum(size * piano(f)(t - at) for at, f, size in (
            (0, 523.3, 0.8), (0.11, 622.3, 0.6), (0.17, 659.3, 0.9), (0.34, 784, 0.9),
            (0.51, 880, 0.9), (0.68, 784, 1), (0.68, 1046.5, 0.9)) if t >= at)),
        "pluck": (1.2, lambda t, v=twang(high, 0.0012, 6): v(t)
                  + 0.35 * (v(t - 0.09) if t > 0.09 else 0)),
        "note": (1.2, piano(440)),
        **textures(lambda f, t: muted(f, 120)(t), 560, 530),
        "shake": (0.1, rattle),
        # A saddle, shifting.
        "squeak": (0.085, creak(0.085, 560, 700, 70, 0.8)),
        # A horse drinking from a trough.
        "splash": (0.6, blend(glug(330, 720, 18, 14), later(0.15, glug(420, 980, 20, 18)),
                              later(0.31, glug(360, 800, 18, 16)),
                              later(0.02, lambda t, a=air(531, 1300, 4, 9, 0.02): 0.5 * a(t)))),
    }


def castle():
    """Swords, a harp and a horn across the valley."""
    def link(freq, fade):
        # One ring of chain mail against another.
        return lambda t: (sine(freq, t) + 0.8 * sine(freq * 1.07, t)
                          + 0.5 * sine(freq * 2.41, t) * decay(t, fade * 0.7)
                          ) * decay(t, fade)

    def stone(freq, fade):
        return lambda t: (math.sin(sweep(freq * 1.4, freq, 120)(t))
                          + 0.5 * sine(freq * 2.7, t) * decay(t, fade)) * decay(t, fade)

    def hall(voice):
        # Bare stone walls answer.
        return echo(voice, 0.11, 0.34, 4)

    harp = [string(f, 1.5, 7, 540 + i) for i, f in enumerate((293.7, 440, 587.3))]
    lute = [string(f, 1.2, 4, 545 + i) for i, f in enumerate((392, 393.6, 784))]

    def blade(t):
        # A sword flexed and let go.
        sway = 1 + 0.5 * math.sin(TAU * 13 * t) * decay(t, 2)
        return sum(size * math.sin(TAU * f * t + 2.4 * math.sin(TAU * 13 * t) * decay(t, 4))
                   for f, size in ((620, 1), (1410, 0.6), (2490, 0.25))) * sway * decay(
                       t, 5) * min(1, t / 0.004)

    return {
        "pop": (0.22, hall(lambda t: stone(310, 46)(t))),
        "click": (0.09, blend(link(1180, 95), later(0.028, lambda t: 0.7 * stone(540, 120)(t)))),
        "tick": (0.045, link(1680, 190)),
        # A chain running over a wheel.
        "zip": (0.07, lambda t: sum(link(760 + 110 * (i % 2), 200)(t - i * 0.018)
                                    for i in range(4) if t >= i * 0.018)),
        "boing": (0.7, blade),
        "pluck": (1.4, lambda t: sum((0.8 + 0.1 * i) * v(t - i * 0.075)
                                     for i, v in enumerate(harp) if t >= i * 0.075)),
        "note": (1.1, lambda t: lute[0](t) + lute[1](t) + 0.4 * lute[2](t)),
        # A pebble down a very deep well.
        "splash": (0.9, hall(blend(glug(520, 1150, 22, 15),
                                   later(0.07, lambda t: 0.6 * glug(800, 1700, 30, 24)(t))))),
        **textures(lambda f, t: link(f, 110)(t), 700, 550),
        # Tiny elven bells.
        "shimmer": (0.08, scattered(lambda f, t: bell(f, 55, (
            (1, 1), (2.32, 0.45), (4.07, 0.2)))(t), 557, 1900, 3300, 3, 0.035)),
        "rub": (0.07, stone(470, 90)),
        "scrape": (0.075, lambda t: sum(stone(f, 160)(t - i * 0.013) for i, f in enumerate(
            (690, 560, 740, 610)) if t >= i * 0.013)),
        # A hinge that hasn't been oiled since the siege.
        "squeak": (0.09, creak(0.09, 720, 980, 95, 0.55)),
        # A ring of heavy keys.
        "shake": (0.11, blend(link(1250, 70), later(0.03, link(1540, 80)),
                              later(0.055, link(1110, 70)))),
    }


def clay():
    """Wet pats, clay pots and an ocarina."""
    def pat(low, high, speed, fade):
        # A wet hand lifting off: the sound closes up, then lets go.
        skin, glide = air(int(low), high, 3, fade * 1.6, 0.002), sweep(low, high, speed)
        return lambda t: (math.sin(glide(t)) + 0.4 * math.sin(2 * glide(t))) * decay(
            t, fade) * min(1, t / 0.003) + 0.35 * skin(t)

    def pot(freq, fade):
        # Struck earthenware: round, short and a little dull.
        return lambda t: (sine(freq, t) + 0.55 * sine(freq * 1.58, t) * decay(t, fade)
                          + 0.25 * sine(freq * 2.9, t) * decay(t, fade * 3)) * decay(t, fade)

    def ocarina(freq, fade):
        breath = air(int(freq), freq, 14, 1.2, 0.04)

        def blow(t):
            # It scoops up to the note, as breath fills the chamber.
            return (math.sin(sweep(freq * 0.91, freq, 28)(t)) + 0.07 * sine(freq * 2, t)
                    + 0.5 * breath(t)) * decay(t, fade) * min(1, t / 0.035)

        return blow

    # A clay drum with a hole in its side: the palm covers it and lets go.
    palm = arch(300, 630, 0.34)

    def udu(t):
        return (math.sin(palm(t)) + 0.35 * math.sin(2 * palm(t))) * decay(t, 4.5) * min(
            1, t / 0.005)

    return {
        "pop": (0.16, blend(pat(230, 500, 26, 34), later(0.035, pat(480, 820, 40, 46)))),
        "click": (0.08, pot(910, 85)),
        "tick": (0.04, pot(800, 165)),
        # A wire slicing through a block.
        "zip": (0.07, lambda t: math.sin(sweep(900, 380, 26)(t)) * (
            0.6 + 0.4 * sine(95, t)) * math.sin(math.pi * min(1, t / 0.07))),
        "boing": (0.6, udu),
        # A lump thrown down on the wheel.
        "thud": (0.34, blend(pat(190, 120, 30, 17), lambda t: 0.7 * sine(365, t) * decay(t, 26),
                             later(0.05, lambda t, p=pat(420, 260, 40, 40): 0.4 * p(t)))),
        "pluck": (0.7, blend(pot(440, 9), lambda t: 0.5 * sine(880, t) * decay(t, 14))),
        "splash": (0.6, blend(pat(340, 760, 20, 18), later(0.13, pat(480, 300, 24, 22)),
                              later(0.27, pat(390, 900, 26, 22)))),
        "bowl": (2.4, ocarina(493.9, 1.0)),
        "note": (1.0, blend(lambda t, o=ocarina(493.9, 3):
                            o(t) * max(0.0, min(1, (0.1 - t) / 0.02)),
                             later(0.085, ocarina(659.3, 3.2)))),
        **textures(lambda f, t: pat(f * 0.75, f * 1.3, 60, 130)(t), 560, 560),
        "grain": (0.06, scattered(lambda f, t: pot(f, 190)(t), 565, 560, 1000, 3, 0.035)),
        "shake": (0.1, scattered(lambda f, t: pot(f, 150)(t), 566, 620, 1050, 4, 0.06)),
        # A wet thumb round the rim.
        "squeak": (0.085, lambda t: math.sin(arch(820, 1180, 0.085)(t))
                   * math.sin(math.pi * min(1, t / 0.085))),
    }


def stadium():
    """Bat cracks, sneakers and the stadium organ."""
    def organ(freq, hold):
        def play(t):
            # A spinning speaker makes it throb.
            spin = sine(6.6, t)
            turn = TAU * freq * t + 0.10 * spin
            return sum(size * math.sin(n * turn) for n, size in (
                (1, 0.9), (2, 0.8), (3, 0.45), (4, 0.5), (6, 0.25))) * (1 + 0.18 * spin) * min(
                    1, t / 0.006, max(0.0, (hold - t) / 0.06 + 1))
        return play

    def charge(t):
        out = 0.0
        for at, freq, hold in ((0, 392, 0.08), (0.12, 523.3, 0.08), (0.24, 659.3, 0.08),
                               (0.36, 784, 0.2), (0.62, 659.3, 0.08), (0.74, 784, 0.5)):
            if t >= at:
                out += organ(freq, hold)(t - at)
        return out

    def stick(freq, fade):
        # Drumsticks on a rim.
        return lambda t: (sine(freq, t) + 0.7 * sine(freq * 2.13, t) * decay(t, fade * 0.8)
                          + 0.3 * sine(freq * 3.55, t) * decay(t, fade * 2)
                          ) * decay(t, fade) * min(1, t / 0.0004)

    net = air(575, lambda t: 1000 + 750 * math.sin(math.pi * min(1, t / 0.075)), 14, 9, 0.012)

    def sneaker(t):
        out = 0.0
        for at, low, high in ((0, 980, 1500), (0.045, 1150, 1330)):
            u = t - at
            if 0 <= u < 0.04:
                turn = sweep(low, high, 55)(u)
                out += (math.sin(turn) + 0.5 * math.sin(2 * turn) + 0.3 * math.sin(3 * turn)
                        ) * math.sin(math.pi * u / 0.04)
        return out

    return {
        "click": (0.07, stick(820, 95)),
        "tick": (0.035, blend(stick(1120, 260), later(0.011, stick(1500, 260)))),
        # Nothing but net.
        "zip": (0.075, lambda t: net(t) * math.sin(math.pi * min(1, t / 0.075))
                + 0.5 * sine(900, t) * decay(t, 50)),
        # Charge! Saved for the big moments: the bell rings the rest.
        "fanfare": (1.45, charge),
        # A medal against its chain.
        "clink": (0.5, blend(bell(1568, 9, ((1, 1), (1.51, 0.6), (2.3, 0.3))),
                             later(0.06, lambda t: 0.4 * bell(1975, 16)(t)))),
        # A ball off tight racket strings.
        "pluck": (0.5, lambda t: (sine(495, t) + 0.8 * sine(990, t) * decay(t, 12)
                                  + 0.5 * sine(1540, t) * decay(t, 22)) * decay(t, 13)
                  * min(1, t / 0.0015) * (1 + 0.5 * sine(31, t))),
        "bowl": (2.5, lambda t, a=organ(261.6, 9), b=organ(329.6, 9), c=organ(392, 9): (
            a(t) + 0.8 * b(t) + 0.8 * c(t)) * min(1, t / 0.12) * decay(t, 1.5)),
        "note": (0.9, lambda t, a=organ(523.3, 0.35): a(t) * decay(t, 2)),
        **textures(lambda f, t: stick(f, 135)(t), 720, 570),
        "squeak": (0.09, sneaker),
    }


def farm():
    """Hens, a milk pail and a banjo on the porch."""
    strings = {f: string(f, 1.2, 1, 580 + i) for i, f in enumerate((293.7, 392, 493.9))}

    def banjo(freq, fade):
        # A bright string over a tight skin, which soaks it up quickly.
        v = strings[freq]
        return lambda t: (v(t) * decay(t, fade) + 0.35 * sine(freq * 2.02, t) * decay(t, 16)
                          + 0.4 * sine(610, t) * decay(t, 42))

    def tin(freq, fade):
        return lambda t: (sine(freq, t) + 0.6 * sine(freq * 1.34, t) * decay(t, fade * 0.5)
                          + 0.45 * sine(freq * 2.07, t) * decay(t, fade)) * decay(t, fade)

    def peg(freq, fade):
        return lambda t: (sine(freq, t) + 0.5 * sine(freq * 2.4, t) * decay(t, fade)
                          ) * decay(t, fade)

    def peg_at(fade):
        return lambda f, t: peg(f, fade)(t)

    def jug(freq, fade):
        # Blowing across the top of a jug.
        breath = air(int(freq), freq * 2, 5, 0.6, 0.06)
        edge = air(int(freq) + 1, freq * 4, 4, 2, 0.02)

        def blow(t):
            turn = TAU * freq * (1 - 0.04 * decay(t, 18)) * t
            return (0.8 * math.sin(turn) + 0.7 * math.sin(2 * turn) + 0.25 * math.sin(3 * turn)
                    + 0.8 * breath(t) + 0.3 * edge(t)) * decay(t, fade) * min(1, t / 0.07)

        return blow

    def milk(t):
        # Two squirts into a tin pail.
        out = 0.0
        for at, seed in ((0, 586), (0.24, 587)):
            u = t - at
            if 0 <= u < 0.2:
                out += squirts[seed](u) * math.sin(math.pi * u / 0.2) + 0.5 * tin(
                    740, 22)(u) + 0.35 * glug(900, 1500, 30, 24)(u)
        return out

    squirts = {seed: air(seed, lambda t: 1500 + 2600 * t, 5, 4, 0.02) for seed in (586, 587)}
    return {
        "click": (0.07, peg(640, 95)),
        "tick": (0.04, peg(1120, 210)),
        # Thimbles down a washboard.
        "zip": (0.072, lambda t: sum((0.7 + 0.3 * (i % 2)) * tin(820 + 35 * i, 260)(t - i * 0.0115)
                                     for i in range(6) if t >= i * 0.0115)),
        "pluck": (0.9, blend(banjo(293.7, 4), later(0.1, banjo(392, 4)),
                             later(0.2, banjo(493.9, 4)))),
        "note": (0.9, banjo(392, 3)),
        "splash": (0.5, milk),
        "bowl": (2.2, jug(233, 1.2)),
        # Corn in a tin scoop.
        **textures(lambda f, t: tin(f, 150)(t), 640, 580),
        "rub": (0.07, blend(peg(390, 95), later(0.018, peg(545, 110)))),
        "peel": (0.06, lambda t: sum(peg(f, 170)(t - i * 0.02) for i, f in enumerate(
            (820, 1010)) if t >= i * 0.02)),
        "grain": (0.06, scattered(peg_at(170), 588, 1250, 2100, 4, 0.035)),
        "scrape": (0.075, lambda t: sum((1 - 0.3 * (i % 2)) * peg(900 - 210 * (i % 2), 210)(
            t - i * 0.012) for i in range(5) if t >= i * 0.012)),
        "shake": (0.11, scattered(peg_at(110), 589, 700, 1500, 7, 0.07)),
        # The handle of a water pump.
        "squeak": (0.09, blend(creak(0.04, 880, 1320, 0, 0.6),
                               later(0.045, creak(0.045, 1180, 760, 0, 0.6)))),
    }


# How loud each sound is at its loudest moment, in decibels. Sounds that repeat
# quickly are lowest. Keeping this the same across packs means switching looks
# changes the character of a sound and not its volume.
LOUDNESS = {
    "pop": -14, "click": -20, "clack": -16, "tick": -27, "zip": -26,
    "boing": -12, "thud": -10.5, "chime": -16, "clink": -19, "pluck": -15,
    "splash": -15, "bowl": -19, "fanfare": -16,
    "grain": -29, "bead": -27, "scrape": -27, "shimmer": -29, "rub": -24,
    "rip": -25, "peel": -26, "squeak": -27, "shake": -27, "note": -17,
}
# Pastel promises calm, so it is always the quietest. Mono is for when
# everything else is too much, and Candlelight is for bedtime.
OFFSET = {"pastel": -5, "mono": -3, "candle": -3}
# The most each sound may seem from a phone, over its loudest 400 ms (see
# heard). A sound that rings or booms on is turned down to this, so a castle
# gate isn't far louder than another look's knock. Each is a little above
# where most looks were when this was added.
HEARD = {
    "pop": -24, "click": -28, "clack": -25, "tick": -34.5, "zip": -34.5,
    "boing": -17.5, "thud": -26.5, "chime": -17.5, "clink": -25, "pluck": -23,
    "splash": -20.5, "bowl": -25, "note": -23, "fanfare": -17.5,
    "grain": -37, "bead": -35, "scrape": -37, "shimmer": -36, "rub": -38.5,
    "rip": -34.5, "peel": -34.5, "squeak": -35, "shake": -34,
}


# Phone speakers barely play deep notes, so these need help to be heard.
DEEP = {"thud", "boing", "clack"}


def loudest(samples):
    """The average power of the loudest 50 milliseconds."""
    width = int(RATE * 0.05)
    starts = range(0, max(1, len(samples) - width // 2), width // 2)
    return max(sum(s * s for s in samples[i:i + width]) for i in starts) / width


def on_phone(samples, rate=RATE):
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


def heard(samples, rate=RATE):
    """How loud a sound seems from a phone, in decibels: its loudest 400 ms.

    Ears add up about that long, so a gate that booms on for half a second
    seems far louder than a click with the same peak.
    """
    width, total, sums = int(rate * 0.4), 0.0, [0.0]
    for s in on_phone(samples, rate):
        total += s * s
        sums.append(total)
    sums += [total] * max(0, width + 1 - len(sums))
    most = max(sums[i + width] - sums[i] for i in range(len(sums) - width))
    return 10 * math.log10(most / width + 1e-12)


def ease_off(look, name, samples, rate=RATE):
    """How much to turn a sound down so it seems no louder than HEARD allows."""
    over = heard(samples, rate) - HEARD[name] - OFFSET.get(look, 0)
    return 10 ** (-max(0.0, over) / 20)


def save(path, seconds, loudness, sample):
    samples = [sample(i / RATE) for i in range(int(RATE * seconds))]
    if path.stem in DEEP and path.parent.name != "pastel":
        # Rounding off the peaks adds overtones. Ears fill in the deep note.
        peak = max(abs(s) for s in samples)
        samples = [0.5 * s / peak + 0.5 * math.tanh(3 * s / peak) for s in samples]
    count, fade = len(samples), int(RATE * 0.004)
    samples = [s * min(1, (i + 1) / 24, (count - i) / fade)
               for i, s in enumerate(samples)]
    gain = math.sqrt(10 ** (loudness / 10) / loudest(samples))
    gain = min(gain, 0.9 / max(abs(s) for s in samples))
    gain *= ease_off(path.parent.name, path.stem, [s * gain for s in samples])
    data = b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


HUM_RATE = 22050
# The background sounds' WAV masters. The app gets Ogg copies: see encode_hums.py.
HUM_MASTERS = Path(__file__).resolve().parent / "hum"
HUM_SECONDS = 16


def bed(seed, low, high, seconds=HUM_SECONDS):
    """Steady noise between two smoothing amounts, joined into a loop.

    The end fades into the start, so there is no click or gap.
    """
    rng = random.Random(seed)
    total, fade = HUM_RATE * seconds, HUM_RATE * 2
    fast = slow = 0.0
    out = []
    for _ in range(total + fade):
        fast += (rng.uniform(-1, 1) - fast) * high
        slow += (fast - slow) * low
        out.append(fast - slow)
    for i in range(fade):
        mix = i / fade * math.pi / 2
        out[i] = out[i] * math.sin(mix) + out[total + i] * math.cos(mix)
    out = out[:total]
    level = math.sqrt(sum(s * s for s in out) / total)
    return [s / level for s in out]


def looped(make, seconds):
    """Runs a sample maker for a bit too long and blends the end into the start."""
    total, fade = HUM_RATE * seconds, HUM_RATE * 2
    out = [make(i / HUM_RATE) for i in range(total + fade)]
    for i in range(fade):
        mix = i / fade * math.pi / 2
        out[i] = out[i] * math.sin(mix) + out[total + i] * math.cos(mix)
    return out[:total]


def tuned(seed, freq, narrow, seconds=HUM_SECONDS):
    """Noise around one pitch. More [narrow] whistles, less rushes.

    [freq] can be a function of time, as long as it repeats with the loop.
    """
    rng, low, band = random.Random(seed), 0.0, 0.0
    pitch = freq if callable(freq) else lambda t: freq

    def make(t):
        nonlocal low, band
        f = 2 * math.sin(math.pi * pitch(t) / HUM_RATE)
        low += f * band
        band += f * (rng.uniform(-1, 1) - low - band / narrow)
        return band

    out = looped(make, seconds)
    level = math.sqrt(sum(s * s for s in out) / len(out))
    return [s / level for s in out]


def flutter(seed, speed, seconds=HUM_SECONDS):
    """Wanders at random around 1, never below 0."""
    return [max(0.0, 1 + 0.6 * s) for s in bed(seed, speed / 4, speed, seconds)]


def scatter(out, seed, count, voice):
    """Adds [count] short sounds at random moments, wrapping past the end."""
    rng = random.Random(seed)
    for _ in range(count):
        at, (seconds, sample) = rng.randrange(len(out)), voice(rng)
        for i in range(int(seconds * HUM_RATE)):
            out[(at + i) % len(out)] += sample(i / HUM_RATE)


def ring(out, start, seconds, voice):
    """Adds a sound at a set moment, wrapping past the end of the loop."""
    first = int(start * HUM_RATE)
    for i in range(int(seconds * HUM_RATE)):
        out[(first + i) % len(out)] += voice(i / HUM_RATE)


def swell(i, period, sharpness=1.0):
    """Rises and falls from 0 to 1. [period] must divide the loop length."""
    phase = i / HUM_RATE / period % 1
    return (0.5 - 0.5 * math.cos(TAU * phase)) ** sharpness


# Phone speakers barely play anything below about 400 Hz. A background sound
# needs its character above that, or all that's left is hiss, which is rain.


def rain():
    out = [0.8 * s for s in bed(101, 0.08, 0.55)]

    def drop(rng):
        freq, size = rng.uniform(900, 3200), rng.uniform(0.3, 1.6)
        return 0.03, lambda t: size * sine(freq, t) * decay(t, 170)

    scatter(out, 102, 900, drop)
    return out


def waves():
    deep, foam = bed(111, 0.01, 0.07), bed(112, 0.05, 0.4)
    return [d * (0.35 + 0.9 * swell(i, 8)) + f * 0.75 * swell(i + HUM_RATE, 8, 3)
            for i, (d, f) in enumerate(zip(deep, foam))]


def brown():
    return bed(121, 0.004, 0.035)


def purr():
    # Throaty pulses 26 times a second, louder breathing in than out.
    body, breath = tuned(141, 420, 1.4), bed(142, 0.1, 0.3)
    out = []
    for i, (b, air) in enumerate(zip(body, breath)):
        phase = i / HUM_RATE / 3.2 % 1
        into = phase < 0.45
        part = phase / 0.45 if into else (phase - 0.45) / 0.55
        shape = math.sin(math.pi * part) ** 0.5 * (1.0 if into else 0.7)
        beat = i / HUM_RATE * (26.25 if into else 23.75) % 1
        pulse = min(1, beat / 0.15) * math.exp(-6 * beat)
        out.append(shape * (b * pulse * 2.2 + 0.03 * air))
    return out


def ring(out, start, seconds, voice):
    """Adds a sound at a set moment, wrapping past the end of the loop."""
    first = int(start * HUM_RATE)
    for i in range(int(seconds * HUM_RATE)):
        out[(first + i) % len(out)] += voice(i / HUM_RATE)


def outdoors(out, seed, wet=0.3):
    """Adds the faint echoes that trees and hills give back.

    Without them, sounds seem to come from inside a machine.
    """
    rng = random.Random(seed)
    back = [0.0] * len(out)
    for _ in range(9):
        late = rng.uniform(0.03, 0.42)
        shift, size = int(late * HUM_RATE), rng.choice((-1, 1)) * math.exp(-late * 4)
        back = [b + size * out[i - shift] for i, b in enumerate(back)]
    dull = 0.0
    for i, b in enumerate(back):
        dull += (b - dull) * 0.45
        out[i] += wet * dull
    return out


def alive(seed, wander=0.004, rough=0.3):
    """A voice whose pitch drifts and whose loudness flickers, as throats and
    wings do. Plain sine waves are what makes an animal sound electronic."""
    rng = random.Random(seed)
    turn = drift = flicker = 0.0

    def sample(freq):
        nonlocal turn, drift, flicker
        drift += (rng.uniform(-1, 1) - drift) * 0.02
        flicker += (rng.uniform(-1, 1) - flicker) * 0.25
        turn += freq * (1 + wander * 8 * drift) / HUM_RATE
        size = 1 + rough * 3 * flicker
        return size * (math.sin(TAU * turn) + 0.18 * math.sin(2 * TAU * turn))

    return sample


def frogs():
    rng = random.Random(231)
    out = [0.02 * s for s in bed(232, 0.03, 0.2)]
    # Two deep croakers, and little ones peeping behind them.
    for n, (base, size, every) in enumerate(((330, 0.9, 2.4), (430, 0.6, 1.9))):
        voice, at = alive(233 + n, 0.012, 0.3), rng.uniform(0, 1.5)
        while at < HUM_SECONDS - 0.5:
            for again in range(rng.choice((1, 2, 2, 3))):
                length, rate = rng.uniform(0.22, 0.32), rng.uniform(38, 46)

                def croak(t, z=length, r=rate, f=base, e=size * rng.uniform(0.6, 1)):
                    part = t / z
                    # Each croak is a run of separate glottal clicks.
                    beat = t * r % 1
                    return e * math.sin(math.pi * part) ** 0.7 * math.exp(-beat * 4) * (
                        voice(f * (0.9 + 0.25 * part)) * 0.7
                        + 0.5 * sine(f * 3.1, beat / r) * math.exp(-beat * 5))

                ring(out, at, length, croak)
                at += length + rng.uniform(0.12, 0.25)
            at += every * rng.uniform(0.6, 1.5)
    for n, freq in enumerate((1650, 1820, 2050)):
        voice, at = alive(236 + n, 0.004, 0.2), rng.uniform(0, 1)
        while at < HUM_SECONDS:
            length = rng.uniform(0.07, 0.1)
            ring(out, at, length, lambda t, z=length, f=freq, e=0.13 * rng.uniform(0.4, 1):
                 e * math.sin(math.pi * t / z) * voice(f * (0.96 + 0.08 * t / z)))
            at += rng.uniform(0.6, 1.5)

    def plop(rng):
        low, size = rng.uniform(350, 600), rng.uniform(0.15, 0.4)
        glide = sweep(low, low * 2, 14)
        return 0.2, lambda t: size * math.sin(glide(t)) * decay(t, 22) * min(1, t / 0.005)

    scatter(out, 239, 8, plop)
    return outdoors(out, 240, 0.35)


def birds():
    rng = random.Random(241)
    out = [0.025 * a + 0.02 * b for a, b in zip(bed(242, 0.02, 0.25), tuned(243, 900, 1))]

    def whistle(at, length, size, voice, pitch):
        # [pitch] gives the note's path from 0 to 1.
        ring(out, at, length, lambda t: size * min(1, t / 0.012, (length - t) / 0.02)
             * voice(pitch(t / length)))

    robin, finch, dove = alive(244, 0.003, 0.15), alive(245, 0.004, 0.2), alive(246, 0.006, 0.2)
    at = 0.4
    while at < HUM_SECONDS - 1:
        for _ in range(rng.randint(3, 6)):
            low, bend = rng.uniform(1900, 2700), rng.uniform(-500, 600)
            wave, length = rng.uniform(0, 150), rng.uniform(0.08, 0.22)
            whistle(at, length, rng.uniform(0.25, 0.5), robin,
                    lambda p, l=low, b=bend, w=wave: l + b * p + w * sine(3, p))
            at += length + rng.uniform(0.03, 0.12)
        at += rng.uniform(0.9, 2.2)
    for start in (1.9, 7.1, 12.6):
        for n in range(rng.randint(6, 9)):
            whistle(start + n * 0.085, 0.055, 0.15 * (1 - n * 0.06), finch,
                    lambda p, n=n: 3500 - 900 * p - 40 * n)
    for start in (4.3, 10.4):
        for after, length, size in ((0, 0.28, 0.5), (0.4, 0.5, 0.8), (1.1, 0.3, 0.5), (1.5, 0.3, 0.4)):
            whistle(start + after, length, 0.5 * size, dove,
                    lambda p: 480 + 90 * math.sin(math.pi * p))
    return outdoors(out, 247, 0.4)


def chimes():
    rng = random.Random(251)
    out = [0.03 * a * (0.5 + swell(i, 8)) for i, a in enumerate(bed(252, 0.05, 0.25))]
    tubes = (523.3, 587.3, 698.5, 784.0, 880.0, 1046.5)

    def tube(freq, size):
        # A free metal tube's overtones aren't a musical chord.
        return lambda t: size * min(1, t / 0.004) * sum(
            level * sine(freq * ratio * (1 + 0.0007 * k), t) * decay(t, fade)
            for k, (ratio, level, fade) in enumerate(
                ((1, 1, 1.3), (1.003, 0.5, 1.2), (2.76, 0.35, 3), (5.4, 0.12, 7))))

    at = 0.2
    while at < HUM_SECONDS:
        # A breath of wind knocks a few together.
        for _ in range(rng.randint(1, 5)):
            ring(out, at, 3.2, tube(rng.choice(tubes), rng.uniform(0.15, 0.6)))
            at += rng.uniform(0.09, 0.4)
        at += rng.uniform(0.7, 2)
    return outdoors(out, 253, 0.2)


def clock():
    out = [0.004 * s for s in bed(261, 0.02, 0.1)]

    def tock(freq, size, seed):
        latch = air(seed, freq * 1.8, 5, 240, 0.001)
        case = noise(seed, 0.3)
        return lambda t: size * ((sine(freq, t) * decay(t, 75)
                                  + 0.5 * sine(freq * 2.3, t) * decay(t, 130)
                                  + 0.5 * sine(freq * 0.43, t) * decay(t, 40)) * min(1, t / 0.001)
                                 + 0.8 * latch(t * HUM_RATE / RATE) + 0.15 * case(t) * decay(t, 90))

    rng = random.Random(262)
    for n in range(HUM_SECONDS):
        even = n % 2 == 0
        size = (1 if even else 0.8) * rng.uniform(0.9, 1.05)
        ring(out, n + 0.1, 0.14, tock(1150 if even else 920, size, 263 + n))
        # The escapement lets go just before each tick.
        ring(out, n + 0.1 - 0.055, 0.05, tock(1700, 0.2 * size, 290 + n))
    return outdoors(out, 264, 0.12)


def drift():
    # Long soft notes that fade through each other and never resolve.
    seconds = 32
    out = [0.0] * HUM_RATE * seconds
    rng = random.Random(271)
    for n, freq in enumerate((293.7, 440.0, 370.0, 587.3, 493.9, 329.6, 659.3, 440.0,
                              587.3, 392.0, 740.0, 493.9)):
        length, spin = rng.uniform(7, 9), rng.uniform(0.1, 0.25)
        ring(out, n * seconds / 12, length, lambda t, f=freq, z=length, w=spin:
             math.sin(math.pi * t / z) ** 2 * (
                 sine(f, t) + 0.7 * sine(f * 1.003, t) + 0.35 * sine(f * 2.001, t)
                 * (0.6 + 0.4 * sine(w, t)) + 0.12 * sine(f * 3, t)))
    return out


def white():
    return bed(281, 0.001, 0.95)


def pink():
    # Equal loudness in every octave, by adding up noises of different speeds.
    layers = [bed(282 + i, 0.0005, 0.9 / 2.6 ** i) for i in range(6)]
    return [sum(parts) for parts in zip(*layers)]


def green():
    # The middle of the range only, like a distant waterfall.
    return [a + 0.5 * b for a, b in zip(tuned(288, 560, 0.9), tuned(289, 900, 1))]


def fan():
    air = tuned(181, 620, 0.7)
    out = []
    for i, a in enumerate(air):
        t = i / HUM_RATE
        blades = 0.72 + 0.28 * sine(13, t)
        motor = sum(size * sine(freq, t) for freq, size in (
            (120, 0.5), (240, 0.45), (360, 0.3), (480, 0.34), (720, 0.14)))
        out.append((0.27 * a + 0.8 * motor) * blades)
    return out


def wind():
    def gust(t):
        i = t * HUM_RATE
        return 0.5 * swell(i, 16) + 0.3 * swell(i + 3 * HUM_RATE, 8) + 0.2 * swell(
            i + HUM_RATE, 16 / 3)

    # The pitch climbs as it blows harder, which makes it howl.
    howl = tuned(201, lambda t: 330 + 520 * gust(t), 9)
    moan = tuned(202, lambda t: 560 + 700 * gust(t), 13)
    leaves = bed(203, 0.14, 0.5)
    out = []
    for i, (a, b, c, f) in enumerate(zip(howl, moan, leaves, flutter(204, 0.004))):
        g = gust(i / HUM_RATE)
        out.append(a * (0.12 + g ** 1.5) + 0.45 * b * g ** 2 + 0.16 * c * f * f * g ** 3)
    return out


def underwater():
    deep = tuned(221, 210, 1.5)
    current = tuned(222, lambda t: 430 + 170 * sine(0.125, t), 8)
    out = [0.35 * d + 0.28 * c * (0.4 + 0.6 * swell(i, 8))
           for i, (d, c) in enumerate(zip(deep, current))]
    rng = random.Random(223)

    # Strings of bubbles that rise and get smaller.
    for _ in range(11):
        at, freq = rng.uniform(0, HUM_SECONDS), rng.uniform(300, 480)
        size = rng.uniform(0.7, 1.6)
        for n in range(rng.randint(4, 9)):
            glide = sweep(freq, freq * 1.9, 16)
            ring(out, at, 0.2, lambda t, g=glide, z=size: z * math.sin(g(t))
                 * decay(t, 20) * min(1, t / 0.008))
            at += rng.uniform(0.07, 0.17)
            freq *= rng.uniform(1.04, 1.16)
            size *= 0.88

    def whale(low, high, length):
        # A slow call that rises, then sinks away.
        turn = 0.0

        def voice(t):
            nonlocal turn
            part = t / length
            turn += (low + (high - low) * math.sin(math.pi * part ** 0.7)
                     + 5 * sine(5, t)) / HUM_RATE
            body = math.sin(TAU * turn) + 0.3 * math.sin(2 * TAU * turn)
            return 0.5 * body * math.sin(math.pi * part) ** 1.5

        return voice

    for at, low, high, length in ((2.5, 330, 520, 2.6), (6, 420, 610, 1.7),
                                  (11.5, 300, 450, 3)):
        ring(out, at, length, whale(low, high, length))
        for n in (1, 2):
            quieter = whale(low, high, length)
            ring(out, at + 0.42 * n, length,
                 lambda t, v=quieter, n=n: v(t) * 0.4 ** n)
    return out


# These have gaps between sounds, so their loud parts need holding back.
HUM_LOUDNESS = {"underwater": -22, "frogs": -25, "birds": -25, "chimes": -24,
                "clock": -31, "drift": -22, "white": -24, "lofi": -22.5}


def save_hum(name, samples):
    level = math.sqrt(sum(s * s for s in samples) / len(samples))
    gain = 10 ** (HUM_LOUDNESS.get(name, -20) / 20) / level
    # Round off the odd loud crackle instead of letting it jump out.
    data = b"".join(struct.pack("<h", int(math.tanh(s * gain * 1.4) / 1.4 * 32767))
                    for s in samples)
    with wave.open(str(HUM_MASTERS / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(HUM_RATE)
        f.writeframes(data)


def plucked(out, at, freq, size, seed, seconds=3.2, softness=5):
    """A nylon guitar string (Karplus-Strong), wrapping past the end."""
    rng = random.Random(seed)
    # The string's length is rarely a whole number of samples. The rest of it is
    # a small delay inside the loop, which keeps high notes in tune.
    length = HUM_RATE / freq - 0.5
    whole = int(length - 0.2)
    part = length - whole
    lean = (1 - part) / (1 + part)
    loop = [rng.uniform(-1, 1) for _ in range(whole)]
    for _ in range(softness):
        loop = [(loop[i] + loop[i - 1]) / 2 for i in range(whole)]
    middle = sum(loop) / whole
    loop = [v - middle for v in loop]
    first, count = int(at * HUM_RATE), int(seconds * HUM_RATE)
    last = late = body = 0.0
    for i in range(count):
        value = loop[i % whole]
        dulled = 0.4988 * (value + last)
        last = value
        fresh = lean * dulled + late
        late = dulled - lean * fresh
        loop[i % whole] = fresh
        body += (value - body) * 0.35
        out[(first + i) % len(out)] += size * (value + 0.5 * body) * min(
            1, i / 40, (count - i) / 900)


def midi(note):
    return 440 * 2 ** ((note - 69) / 12)


def guitar():
    # Someone picking slowly through four chords, not in any hurry.
    beat, rng = 0.48, random.Random(611)
    out = [0.0] * int(HUM_RATE * beat * 64)
    chords = ((48, 55, 60, 64, 71), (45, 55, 60, 64, 67), (41, 53, 57, 64, 69),
              (43, 55, 59, 62, 69))
    picks = ((0, 2, 3, 4, 3, 2, 3, 1), (0, 1, 2, 4, 3, 4, 2, 3),
             (0, 2, 4, 3, 2, 3, 1, 2), (0, 3, 2, 4, None, 3, 2, None))
    tune = {6: 76, 22: 74, 28: 72, 38: 77, 41: 76, 52: 74, 55: 71, 60: 67}
    for step in range(64):
        bar, place = divmod(step, 8)
        chord, pick = chords[bar % 4], picks[(bar + bar // 4) % 4][place]
        late = max(0.0, rng.gauss(0.012, 0.01))
        if pick is not None:
            size = rng.uniform(0.6, 0.85) * (1.1 if place == 0 else 1)
            plucked(out, step * beat + late, midi(chord[pick]), size, step, 3.4,
                    4 if pick else 6)
        if step in tune:
            plucked(out, step * beat + late, midi(tune[step]), 0.8, 90 + step, 3, 5)
    return outdoors(out, 612, 0.25)


def lofi():
    """A slow, dusty beat with a warm electric piano."""
    beat, rng = 60 / 74, random.Random(621)
    out = [0.0] * int(HUM_RATE * beat * 32)

    def keys(freq, size, wobble):
        # The pitch sways a little, like a worn tape.
        return lambda t: size * decay(t, 0.65) * min(1, t / 0.02) * (
            math.sin(TAU * freq * t + 0.5 * sine(0.9, t + wobble)
                     + 0.7 * decay(t, 5) * sine(freq, t))
            + 0.16 * sine(freq * 4, t) * decay(t, 7)) * (1 + 0.12 * sine(4.2, t))

    def bass(freq):
        return lambda t: 0.36 * math.tanh(
            1.6 * (sine(freq, t) + 0.8 * sine(freq * 2, t) + 0.5 * sine(freq * 4, t))
        ) * decay(t, 2.2) * min(1, t / 0.01, max(0, (beat * 1.4 - t) / 0.05))

    def kick(t):
        return 0.45 * math.tanh(2.6 * math.sin(sweep(340, 66, 30)(t))) * decay(t, 15)

    # Air is tuned for twice this rate, so it sounds an octave lower here.
    def rim(seed):
        hit = air(seed, 3000, 2.5, 34)
        return lambda t: hit(t) * 1.6 + 0.5 * (sine(410, t) + sine(655, t)) * decay(t, 45)

    chords = ((62, 65, 69, 72, 76), (55, 65, 69, 71, 76), (60, 64, 67, 71, 74),
              (57, 64, 67, 72, 76))
    roots = (38, 43, 36, 45)
    for bar in range(8):
        start, chord = bar * 4 * beat, chords[bar % 4]
        for when, size in ((0, 0.42), (2.66, 0.26)) if bar % 2 else (
                (0, 0.42), (1.66, 0.24)):
            for n, note in enumerate(chord):
                ring(out, start + when * beat + n * 0.014, 3.4,
                     keys(midi(note), size, bar + n * 0.3))
        for when, step in ((0, 0), (1.66, 0), (2.5, 7)):
            ring(out, start + when * beat, beat * 1.4, bass(midi(roots[bar % 4] + step)))
        for when in (0, 1.66 if bar % 2 else 2.5):
            ring(out, start + when * beat, 0.3, kick)
        for when in (1, 3):
            ring(out, start + (when + 0.02) * beat, 0.14, rim(630 + bar * 4 + when))
        for half in range(8):
            # Swung, and soft enough not to hiss.
            when = half // 2 + (0.62 if half % 2 else 0)
            tap, size = air(660 + bar * 8 + half, 7000, 4, 90), rng.uniform(0.2, 0.4)
            ring(out, start + when * beat, 0.05, lambda t, a=tap, z=size: z * a(t))
    tune = ((1, 2, 76), (1, 3, 79), (3, 1.66, 76), (3, 2.66, 74), (5, 2, 81), (5, 2.66, 79),
            (5, 3, 76), (7, 1, 72), (7, 2, 71))
    for bar, when, note in tune:
        ring(out, (bar * 4 + when) * beat + 0.02, 1.8, keys(midi(note + 12), 0.2, bar))

    def dust(pick):
        freq, size = pick.uniform(900, 2600), pick.uniform(0.05, 0.22)
        return 0.008, lambda t: size * sine(freq, t) * decay(t, 500)

    scatter(out, 691, 70, dust)
    return out


PACKS = (candy, neon, pastel, retro, wood, space, ocean, paper, mono,
         candle, garden, ice, steam, plush, comic, bakery, chalk, haunted, jungle,
         pirate, west, castle, clay, stadium, farm)
# The rest are real recordings, made by cut_recordings.py.
HUMS = (rain, waves, brown, purr, fan, wind, underwater, frogs, birds, chimes,
        clock, drift, white, pink, green, guitar, lofi)


def make_pack(index):
    pack = PACKS[index]
    folder = OUT / pack.__name__
    folder.mkdir(parents=True, exist_ok=True)
    for name, (seconds, sample) in pack().items():
        loudness = LOUDNESS[name] + OFFSET.get(pack.__name__, 0)
        save(folder / f"{name}.wav", seconds, loudness, sample)


def make_hum(index):
    save_hum(HUMS[index].__name__, HUMS[index]())


def main():
    HUM_MASTERS.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(max_workers=4) as pool:
        list(pool.map(make_pack, range(len(PACKS))))
        list(pool.map(make_hum, range(len(HUMS))))
    try:
        import encode_hums
    except ImportError:
        print("Background sounds changed: run tool/encode_hums.py where soundfile is installed.")
    else:
        encode_hums.encode()


if __name__ == "__main__":
    main()
