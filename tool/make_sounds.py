#!/usr/bin/env python3
"""Synthesizes every sound effect into assets/sounds/<pack>. Standard library only.

All sounds are original, so there is nothing to license or credit.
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
        return (math.sin(TAU * 175 * t + wobble) * decay(t, 8.5)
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
        "thud": (0.45, echo(lambda t: math.sin(sink(t)) * decay(t, 16), 0.12, 0.3)),
        "chime": (1.8, echo(melody((392.0, 587.3, 784.0, 1174.7), 0.12,
                                   lambda f, t: pad(f, 5)(t)), 0.21, 0.4)),
        "clink": (0.6, echo(beacon(1180, 24), 0.13, 0.4)),
        "pluck": (1.2, echo(
            lambda t: pad(440, 7)(t) + 0.8 * pad(220, 5)(t), 0.16, 0.35)),
        "splash": (0.8, echo(lambda t: math.sin(sweep(140, 980, 5)(t) + 1.5 * sine(31, t))
                             * decay(t, 7) * min(1, t / 0.03), 0.15, 0.4)),
        "bowl": (2.6, bowl((196, 294, 588), 0.5)),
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


# How loud each sound is at its loudest moment, in decibels. Sounds that repeat
# quickly are lowest. Keeping this the same across packs means switching looks
# changes the character of a sound and not its volume.
LOUDNESS = {
    "pop": -14, "click": -20, "clack": -16, "tick": -27, "zip": -26,
    "boing": -12, "thud": -10.5, "chime": -16, "clink": -19, "pluck": -15,
    "splash": -15, "bowl": -19,
    "grain": -29, "bead": -27, "scrape": -27, "shimmer": -29, "rub": -24,
    "rip": -25, "peel": -26, "squeak": -27, "shake": -27, "note": -17,
}
# Pastel promises calm, so it is always the quietest. Mono is for when
# everything else is too much, and Candlelight is for bedtime.
OFFSET = {"pastel": -5, "mono": -3, "candle": -3}


# Phone speakers barely play deep notes, so these need help to be heard.
DEEP = {"thud", "boing", "clack"}


def loudest(samples):
    """The average power of the loudest 50 milliseconds."""
    width = int(RATE * 0.05)
    starts = range(0, max(1, len(samples) - width // 2), width // 2)
    return max(sum(s * s for s in samples[i:i + width]) for i in starts) / width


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
    data = b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


HUM_RATE = 22050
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


def fire():
    glow, air = tuned(131, 330, 0.8), bed(132, 0.2, 0.6)
    out = [0.4 * a * f + 0.025 * b
           for a, b, f in zip(glow, air, flutter(134, 0.0012))]

    def crackle(rng):
        size, fade = 5 * rng.random() ** 3 + 0.25, rng.uniform(350, 1100)
        freq, grit = rng.uniform(1100, 3600), random.Random(rng.random())
        return 0.018, lambda t: size * decay(t, fade) * (
            0.6 * grit.uniform(-1, 1) + 0.7 * sine(freq, t))

    def snap(rng):
        # A log popping, with a few sparks straight after it.
        freq, size = rng.uniform(450, 900), rng.uniform(2.2, 4.2)
        grit = random.Random(rng.random())
        sparks = [rng.uniform(0.02, 0.3) for _ in range(7)]
        return 0.34, lambda t: size * (
            sine(freq, t) * decay(t, 70) + 0.7 * grit.uniform(-1, 1) * decay(t, 160)
            + sum(0.5 * grit.uniform(-1, 1) * decay(t - at, 420)
                  for at in sparks if t >= at))

    scatter(out, 133, 210, crackle)
    scatter(out, 135, 15, snap)
    return out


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


def crickets():
    out = [0.035 * s for s in bed(151, 0.02, 0.2)]
    # Each cricket has its own pitch, distance and pace. Paces divide the loop.
    for freq, size, every, pulses, shift in (
            (3150, 0.55, 1.0, 3, 0.1), (3420, 0.3, 0.8, 3, 0.45),
            (2880, 0.35, 1.6, 4, 0.9), (3650, 0.16, 0.64, 2, 0.3)):
        def chirp(t, freq=freq, size=size, pulses=pulses):
            beat = t / 0.045
            if beat >= pulses:
                return 0.0
            return size * math.sin(math.pi * (beat % 1)) ** 2 * sine(freq, t)

        for n in range(round(HUM_SECONDS / every)):
            ring(out, n * every + shift, pulses * 0.045, chirp)
    return out


def thunder():
    # A longer loop, so the rolls don't come round too often.
    seconds = 32
    deep, mid = tuned(161, 150, 1.1, seconds), tuned(162, 430, 1.3, seconds)
    night = bed(163, 0.03, 0.2, seconds)
    rng = random.Random(164)
    rolls = [0.0] * len(deep)
    for start, size, length in ((2, 1.0, 5.5), (11, 0.55, 4), (18, 0.85, 6),
                                (26.5, 0.45, 2.5)):
        # A roll is many overlapping booms, and each one swells gently.
        for n in range(int(length * 5)):
            at = start + length * rng.random() ** 1.4
            force = size * rng.uniform(0.25, 1) * (1 - 0.75 * (at - start) / length)
            rise, fall = rng.uniform(0.1, 0.3), rng.uniform(2.2, 6)
            ring(rolls, at, 1.9, lambda t, f=force, r=rise, d=fall:
                 f * min(1, t / r) * decay(max(0, t - r), d) * min(1, (1.9 - t) / 0.3))
    return [math.tanh(0.9 * r * low) + 1.1 * r * m * 0.6 + 0.012 * n
            for r, low, m, n in zip(rolls, deep, mid, night)]


def stream():
    out = [0.1 * s for s in bed(171, 0.06, 0.45)]

    def burble(rng):
        freq, size = rng.uniform(420, 1500), rng.random() ** 2 + 0.12
        glide, fade = sweep(freq, freq * rng.uniform(1.25, 2), 16), rng.uniform(22, 55)
        return 0.16, lambda t: (size * math.sin(glide(t)) * decay(t, fade)
                                * min(1, t / 0.004))

    scatter(out, 172, 720, burble)
    return out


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


def train():
    seconds = 32
    rumble, sway = tuned(191, 260, 1.2, seconds), flutter(192, 0.001, seconds)
    out = [0.3 * r * f for r, f in zip(rumble, sway)]
    grit = noise(193, 0.3)

    def clack(size, freq):
        return lambda t: size * min(1, t / 0.003) * (
            sine(freq, t) * decay(t, 55) + 0.7 * sine(freq * 1.63, t) * decay(t, 75)
            + 0.8 * sine(170, t) * decay(t, 30) + 0.5 * grit(t) * decay(t, 120))

    # Two wheels over a joint in the rails, then two more.
    for n in range(20):
        for after, size, freq in ((0, 1.5, 560), (0.17, 1.2, 640),
                                  (0.62, 1.1, 520), (0.79, 0.9, 600)):
            ring(out, n * 1.6 + after, 0.16, clack(size, freq))

    def whistle(length):
        # Far away down the line.
        return lambda t: 0.3 * sum(
            sine(f * (1 + 0.004 * sine(5, t)), t) + 0.35 * sine(2 * f, t)
            for f in (466.2, 554.4, 698.5)) * min(1, t / 0.25, (length - t) / 0.5)

    ring(out, 12.2, 1.7, whistle(1.7))
    ring(out, 14.2, 2.6, whistle(2.6))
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


def heart():
    out = [0.0] * HUM_RATE * HUM_SECONDS
    thump = noise(211, 0.12)

    def beat(freq, size):
        # Phones can't play a real heartbeat's notes, but ears fill them in
        # from the overtones.
        return lambda t: size * min(1, t / 0.055) * (
            sum(sine(freq * n, t) * level * decay(t, 11 + 2.5 * n) for n, level in (
                (1, 0.55), (2, 0.8), (3, 0.9), (4, 0.9), (5, 0.8), (6, 0.6)))
            + 0.6 * thump(t) * decay(t, 30))

    for n in range(HUM_SECONDS):
        ring(out, n + 0.1, 0.4, beat(82, 1.0))
        ring(out, n + 0.42, 0.35, beat(101, 0.6))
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
HUM_LOUDNESS = {"heart": -28, "crickets": -25, "thunder": -23, "fire": -24,
                "train": -22, "underwater": -22}


def save_hum(name, samples):
    level = math.sqrt(sum(s * s for s in samples) / len(samples))
    gain = 10 ** (HUM_LOUDNESS.get(name, -20) / 20) / level
    # Round off the odd loud crackle instead of letting it jump out.
    data = b"".join(struct.pack("<h", int(math.tanh(s * gain * 1.4) / 1.4 * 32767))
                    for s in samples)
    with wave.open(str(OUT / "hum" / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(HUM_RATE)
        f.writeframes(data)


PACKS = (candy, neon, pastel, retro, wood, space, ocean, paper, mono,
         candle, garden, ice, steam, plush)
HUMS = (rain, waves, brown, fire, purr, crickets, thunder, stream, fan,
        train, wind, heart, underwater)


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
    (OUT / "hum").mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(max_workers=4) as pool:
        list(pool.map(make_pack, range(len(PACKS))))
        list(pool.map(make_hum, range(len(HUMS))))


if __name__ == "__main__":
    main()
