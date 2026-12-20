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
        "splash": (0.36, lambda t: math.sin(dive(t) + 1.5 * sine(34, t))
                   * decay(t, 11)),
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

    return {
        "pop": (0.1, lambda t: square(up(t)) * decay(t, 36)),
        "click": (0.045, lambda t: snap(t) * decay(t, 190)
                  + 0.7 * square(TAU * 800 * t) * decay(t, 170)),
        "clack": (0.09, lambda t: crunch(t) * decay(t, 85)
                  + 0.8 * square(TAU * 240 * t) * decay(t, 70)),
        "tick": (0.022, lambda t: square(TAU * 1400 * t) * decay(t, 320)),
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
        "pluck": (0.6, lambda t: (square(TAU * 440 * t)
                                  + 0.7 * square(TAU * 880 * t)) * decay(t, 10)),
        "splash": (0.3, lambda t: 0.6 * square(plunge(t)) * decay(t, 14)
                   + spill(t) * decay(t, 18)),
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
    return {
        "pop": (0.13, lambda t: math.sin(hollow(t)) * decay(t, 38)
                + 0.4 * sine(1480, t) * decay(t, 120)),
        "click": (0.06, lambda t: block(980, 95)(t) + 0.3 * tap(t) * decay(t, 400)),
        "clack": (0.11, lambda t: block(410, 52)(t) + 0.5 * knock(t) * decay(t, 260)),
        "tick": (0.03, block(1650, 210)),
        "zip": (0.05, lambda t: saw(t) * decay(t, 110) + 0.5 * block(620, 120)(t)),
        "boing": (0.5, lambda t: math.sin(
            TAU * 165 * t + 3 * decay(t, 6) * sine(21, t)) * decay(t, 7.5)
            + 0.3 * sine(660, t) * decay(t, 30)),
        "thud": (0.24, lambda t: math.sin(bend(t)) * decay(t, 20)
                 + 0.9 * sine(340, t) * decay(t, 32)
                 + 0.5 * dust(t) * decay(t, 80)),
        "chime": (1.2, melody((523.3, 659.3, 784.0, 1046.5), 0.085,
                              lambda f, t: block(f, 8)(t))),
        "clink": (0.22, block(1250, 30)),
        "pluck": (1.0, lambda t: block(440, 7)(t)),
        "splash": (0.32, lambda t: math.sin(hollow(t) * 0.8) * decay(t, 18)
                   + melody((520, 700), 0.08, lambda f, u: 0.4 * block(f, 40)(u))(t)),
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
    return {
        "pop": (0.42, echo(lambda t: math.sin(rise(t)) * decay(t, 30))),
        "click": (0.2, echo(pad(720, 85), 0.06)),
        "clack": (0.34, echo(pad(290, 48), 0.08)),
        "tick": (0.035, pad(1500, 180)),
        "zip": (0.05, pad(540, 95, 60)),
        "boing": (0.7, echo(lambda t: math.sin(
            TAU * 120 * t + 4 * decay(t, 4) * sine(6, t)) * decay(t, 8), 0.14)),
        "thud": (0.45, echo(lambda t: math.sin(sink(t)) * decay(t, 16), 0.12, 0.3)),
        "chime": (1.8, echo(melody((392.0, 587.3, 784.0, 1174.7), 0.12,
                                   lambda f, t: pad(f, 5)(t)), 0.21, 0.4)),
        "clink": (0.5, echo(pad(1180, 26), 0.1)),
        "pluck": (1.2, echo(
            lambda t: pad(440, 7)(t) + 0.8 * pad(220, 5)(t), 0.16, 0.35)),
        "splash": (0.6, echo(lambda t: math.sin(dive(t)) * decay(t, 13), 0.12)),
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
    return {
        "pop": (0.16, bubble(260, 1000, 16, 24)),
        "click": (0.06, bubble(900, 1700, 60, 90)),
        "clack": (0.12, lambda t: bubble(300, 520, 40, 48)(t)
                  + 0.4 * foam(t) * decay(t, 120)),
        "tick": (0.03, bubble(1000, 3000, 80, 150)),
        "zip": (0.05, bubble(520, 1000, 60, 90)),
        "boing": (0.5, lambda t: math.sin(
            TAU * 190 * t + 6 * decay(t, 4) * sine(9, t)) * decay(t, 8)),
        "thud": (0.26, lambda t: math.sin(deep(t)) * decay(t, 17)
                 + 0.5 * wash(t) * decay(t, 35)),
        "chime": (1.1, melody((587.3, 740.0, 880.0, 1174.7), 0.09,
                              lambda f, t: math.sin(sweep(f * 0.9, f, 60)(t))
                              * decay(t, 6.5))),
        "clink": (0.22, bubble(1300, 1900, 70, 30)),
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
    return {
        "pop": (0.1, lambda t: tap(520, 60, 75, 0.25)(t)
                + 0.6 * math.sin(sweep(420, 760, 50)(t)) * decay(t, 55)),
        "click": (0.04, tap(1500, 190, 76, 0.2)),
        "clack": (0.08, tap(430, 85, 77, 0.13)),
        "tick": (0.02, tap(2100, 380, 78, 0.25)),
        "zip": (0.045, lambda t: scribble(t) * decay(t, 85) * min(1, t / 0.004)),
        "boing": (0.4, lambda t: math.sin(TAU * 210 * t + 2 * sine(26, t))
                  * decay(t, 9) + 0.4 * shuffle(t) * decay(t, 30)),
        "thud": (0.18, lambda t: math.sin(flap(t)) * decay(t, 26)
                 + 0.9 * crumple(t) * decay(t, 45)),
        "chime": (0.9, melody((659.3, 784.0, 987.8, 1318.5), 0.075,
                              lambda f, t: sine(f, t) * decay(t, 10)
                              + 0.2 * sine(f * 2, t) * decay(t, 25))),
        "clink": (0.14, lambda t: sine(1760, t) * decay(t, 42)
                  + 0.5 * tap(2400, 160, 79, 0.4)(t)),
        "pluck": (0.8, string(440, 0.9, 12, 80)),
        "splash": (0.3, lambda t: shuffle(t) * decay(t, 14)
                   * (0.6 + 0.4 * sine(31, t)) * min(1, t / 0.006)),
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
        "pop": (0.16, lambda t: math.sin(sweep(180, 300, 20)(t)) * decay(t, 26)
                * min(1, t / 0.004) + 0.3 * flame(t) * decay(t, 60)),
        "click": (0.07, glow(440, 75, 0.002)),
        "clack": (0.14, glow(250, 38, 0.002)),
        "tick": (0.04, glow(700, 130, 0.002)),
        "zip": (0.05, glow(360, 90, 0.003)),
        "boing": (0.55, lambda t: math.sin(
            TAU * 115 * t + 1.6 * decay(t, 4) * sine(5, t)) * decay(t, 6.5)
            * min(1, t / 0.01)),
        "thud": (0.32, lambda t: (sine(98, t) + 0.4 * sine(196, t)) * decay(t, 13)
                 * min(1, t / 0.005)),
        "chime": (1.7, melody((293.7, 370.0, 440.0, 587.3), 0.15,
                              lambda f, t: glow(f, 4)(t))),
        "clink": (0.35, glow(830, 15)),
        "pluck": (1.2, lambda t: glow(440, 5, 0.008)(t)),
        "splash": (0.45, lambda t: math.sin(wax(t)) * decay(t, 10)
                   * min(1, t / 0.015)),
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
    return {
        "pop": (0.12, lambda t: chirp(700, 1700, 45)(t)
                + 0.3 * sine(350, t) * decay(t, 60)),
        "click": (0.05, lambda t: 0.5 * twig(t) * decay(t, 330)
                  + sine(1750, t) * decay(t, 130) + 0.5 * sine(820, t) * decay(t, 120)),
        "clack": (0.1, lambda t: 0.5 * twig(t) * decay(t, 200)
                  + sine(620, t) * decay(t, 65) + 0.5 * sine(1510, t) * decay(t, 90)),
        "tick": (0.03, chirp(2700, 1800, 170)),
        "zip": (0.045, chirp(1100, 1900, 100)),
        "boing": (0.45, lambda t: math.sin(sweep(330, 240, 6)(t)
                                           + 2.5 * sine(17, t) * decay(t, 5))
                  * decay(t, 9)),
        "thud": (0.22, lambda t: sine(125, t) * decay(t, 24)
                 + 0.6 * sine(255, t) * decay(t, 34) + 0.6 * leaf(t) * decay(t, 40)),
        "chime": (1.1, lambda t: trill(t) * 0.5 + melody(
            (880.0, 1108.7, 1318.5), 0.1,
            lambda f, u: chirp(f * 0.96, f, 7, 6)(u))(t)),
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
    return {
        "pop": (0.16, lambda t: ping(920, 30)(t) + 0.25 * crack(t) * decay(t, 500)),
        "click": (0.06, ping(1650, 85)),
        "clack": (0.12, lambda t: ping(700, 45)(t) + 0.4 * crack(t) * decay(t, 320)),
        "tick": (0.035, ping(2450, 160)),
        "zip": (0.05, ping(1150, 105)),
        "boing": (0.5, lambda t: math.sin(TAU * 300 * t + 1.8 * sine(11, t))
                  * decay(t, 8) + 0.3 * sine(1274, t) * decay(t, 14)),
        "thud": (0.24, lambda t: sine(175, t) * decay(t, 19)
                 + 0.35 * ping(520, 40)(t)),
        "chime": (1.5, melody((1046.5, 1318.5, 1568.0, 2093.0), 0.085,
                              lambda f, t: ping(f, 5)(t))),
        "clink": (0.35, ping(2050, 16)),
        "pluck": (1.1, ping(440, 6)),
        "splash": (0.4, melody((1400, 1100, 1750, 900), 0.045,
                               lambda f, t: ping(f, 26)(t))),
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
    return {
        "pop": (0.14, lambda t: math.sin(sweep(520, 300, 30)(t)) * decay(t, 34)
                + 0.9 * puff(t) * decay(t, 60)),
        "click": (0.06, lambda t: brass(900, 100)(t)
                  + 0.3 * gear(t) * decay(t, 400)),
        "clack": (0.13, lambda t: brass(380, 42)(t)
                  + 0.4 * gear(t) * decay(t, 250)),
        "tick": (0.03, brass(1300, 170)),
        "zip": (0.045, brass(560, 105)),
        "boing": (0.55, lambda t: brass(140, 7)(t) * (0.7 + 0.3 * sine(15, t))),
        "thud": (0.28, lambda t: sine(110, t) * decay(t, 17)
                 + 0.4 * brass(230, 30)(t)),
        "chime": (1.4, melody((440.0, 554.4, 659.3, 880.0), 0.11,
                              lambda f, t: brass(f, 4.5)(t))),
        "clink": (0.3, brass(1080, 20)),
        "pluck": (1.0, brass(220, 7)),
        "splash": (0.4, lambda t: 1.6 * puff(t) * decay(t, 13) * min(1, t / 0.01)
                   + 0.7 * math.sin(sweep(260, 420, 12)(t)) * decay(t, 13)),
        "bowl": (2.5, bowl((247, 375, 603), 0.15)),
        "note": (1.3, lambda t: sine(523.3, t) * decay(t, 5)
                 + 0.9 * sine(1569.9, t) * decay(t, 7)
                 + 0.5 * sine(2826, t) * decay(t, 14)),
        **textures(lambda f, t: brass(f, 125)(t), 800, 337),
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

    return {
        "pop": (0.18, toy_squeak),
        "click": (0.07, boop(680, 75)),
        "clack": (0.13, lambda t: boop(360, 40)(t) + 0.7 * fluff(t) * decay(t, 60)),
        "tick": (0.04, boop(1080, 140)),
        "zip": (0.05, boop(500, 95, 0.7)),
        "boing": (0.5, lambda t: math.sin(sweep(170, 320, 5)(t)
                                          + 1.2 * sine(10, t)) * decay(t, 7)
                  * min(1, t / 0.008)),
        "thud": (0.26, lambda t: boop(120, 22, 1.5)(t) + 0.6 * boop(250, 30)(t)
                 + 1.6 * fluff(t) * decay(t, 35)),
        "chime": (1.2, melody((698.5, 880.0, 1046.5), 0.13,
                              lambda f, t: boop(f, 9, 1.12)(t))),
        "clink": (0.2, boop(1400, 30, 0.8)),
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


def scatter(out, seed, count, voice):
    """Adds [count] short sounds at random moments, wrapping past the end."""
    rng = random.Random(seed)
    for _ in range(count):
        at, (seconds, sample) = rng.randrange(len(out)), voice(rng)
        for i in range(int(seconds * HUM_RATE)):
            out[(at + i) % len(out)] += sample(i / HUM_RATE)


def swell(i, period, sharpness=1.0):
    """Rises and falls from 0 to 1. [period] must divide the loop length."""
    phase = i / HUM_RATE / period % 1
    return (0.5 - 0.5 * math.cos(TAU * phase)) ** sharpness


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
    low, hiss = bed(131, 0.006, 0.05), bed(132, 0.2, 0.6)
    out = [0.7 * a + 0.12 * b for a, b in zip(low, hiss)]

    def crackle(rng):
        size, fade = rng.uniform(0.8, 4) * rng.random(), rng.uniform(250, 900)
        grit = random.Random(rng.random())
        return 0.02, lambda t: size * grit.uniform(-1, 1) * decay(t, fade)

    scatter(out, 133, 260, crackle)
    return out


def purr():
    # Throaty pulses 26 times a second, louder breathing in than out.
    body, breath = bed(141, 0.02, 0.16), bed(142, 0.1, 0.3)
    out = []
    for i, (b, air) in enumerate(zip(body, breath)):
        phase = i / HUM_RATE / 3.2 % 1
        into = phase < 0.45
        part = phase / 0.45 if into else (phase - 0.45) / 0.55
        shape = math.sin(math.pi * part) ** 0.5 * (1.0 if into else 0.7)
        beat = i / HUM_RATE * (26.25 if into else 23.75) % 1
        pulse = min(1, beat / 0.15) * math.exp(-6 * beat)
        out.append(shape * (b * pulse * 2.2 + 0.05 * air))
    return out


def ring(out, start, seconds, voice):
    """Adds a sound at a set moment, wrapping past the end of the loop."""
    first = int(start * HUM_RATE)
    for i in range(int(seconds * HUM_RATE)):
        out[(first + i) % len(out)] += voice(i / HUM_RATE)


def crickets():
    out = [0.16 * s for s in bed(151, 0.02, 0.2)]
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
    far, shower = bed(161, 0.012, 0.06, seconds), bed(162, 0.06, 0.4, seconds)
    out = [0.0] * len(far)
    for i, (low, wet) in enumerate(zip(far, shower)):
        t, roll = i / HUM_RATE, 0.12
        # Each roll swells slowly, so there is never a sudden crack.
        for start, size, rise, fall in ((4, 1.0, 1.6, 0.5), (14.5, 0.6, 2.2, 0.6),
                                        (22, 0.85, 1.9, 0.55)):
            since = t - start
            if since > 0:
                rumble = 0.75 + 0.25 * math.sin(7.3 * since + 2 * math.sin(2.9 * since))
                roll += (size * rumble * min(1, since / rise) ** 2
                         * math.exp(-fall * max(0, since - rise)))
        # The last roll has to be over before the loop starts again.
        roll *= min(1, (seconds - t) / 1.5) * 0.9 + 0.1
        out[i] = low * roll * 1.25 + 0.26 * wet
    return out


def stream():
    out = [0.45 * s for s in bed(171, 0.06, 0.45)]

    def burble(rng):
        freq, size = rng.uniform(380, 1300), rng.uniform(0.15, 0.75)
        glide, fade = sweep(freq, freq * rng.uniform(1.2, 1.8), 18), rng.uniform(28, 60)
        return 0.14, lambda t: (size * math.sin(glide(t)) * decay(t, fade)
                                * min(1, t / 0.004))

    scatter(out, 172, 620, burble)
    return out


def fan():
    air, body = bed(181, 0.03, 0.22), bed(182, 0.008, 0.05)
    out = []
    for i, (a, b) in enumerate(zip(air, body)):
        t = i / HUM_RATE
        blades = 0.86 + 0.14 * sine(11, t)
        motor = 0.16 * sine(118, t) + 0.08 * sine(236, t)
        out.append((0.7 * a + 0.6 * b) * blades + motor)
    return out


def train():
    rumble, air = bed(191, 0.01, 0.07), bed(192, 0.04, 0.25)
    out = [0.75 * r * (0.85 + 0.15 * sine(1.25, i / HUM_RATE)) + 0.16 * a
           for i, (r, a) in enumerate(zip(rumble, air))]
    grit = noise(193, 0.2)

    def clack(size):
        return lambda t: size * (sine(150, t) + 0.6 * sine(310, t)
                                 + 0.7 * grit(t)) * decay(t, 42) * min(1, t / 0.004)

    # Two wheels over a joint in the rails, then two more.
    for n in range(10):
        for after, size in ((0, 1.1), (0.17, 0.9), (0.62, 0.8), (0.79, 0.65)):
            ring(out, n * 1.6 + after, 0.12, clack(size))
    return out


def wind():
    low, leaves = bed(201, 0.015, 0.11), bed(202, 0.14, 0.5)
    out = []
    for i, (a, b) in enumerate(zip(low, leaves)):
        gust = (0.5 * swell(i, 16) + 0.3 * swell(i + 3 * HUM_RATE, 8)
                + 0.2 * swell(i + HUM_RATE, 16 / 3))
        out.append(a * (0.35 + 0.8 * gust) + 0.6 * b * gust ** 2)
    return out


def heart():
    out = [0.05 * s for s in bed(211, 0.01, 0.06)]

    def beat(freq, size):
        # Overtones, because small speakers can't play the lowest notes.
        return lambda t: size * min(1, t / 0.03) * (
            sine(freq, t) + 0.8 * sine(freq * 2, t) * decay(t, 4)
            + 0.25 * sine(freq * 3, t) * decay(t, 14)) * decay(t, 17)

    for n in range(HUM_SECONDS):
        ring(out, n + 0.1, 0.4, beat(74, 1.0))
        ring(out, n + 0.42, 0.35, beat(90, 0.65))
    return out


def underwater():
    deep, murk = bed(221, 0.006, 0.035), bed(222, 0.02, 0.1)
    out = [d * (0.7 + 0.4 * swell(i, 8)) + 0.35 * m * (0.6 + 0.5 * swell(i, 16 / 3))
           for i, (d, m) in enumerate(zip(deep, murk))]

    def bubble(rng):
        freq, size = rng.uniform(170, 480), rng.uniform(0.2, 0.9)
        glide = sweep(freq, freq * 2, 9)
        return 0.24, lambda t: (size * math.sin(glide(t)) * decay(t, 19)
                                * min(1, t / 0.012))

    scatter(out, 223, 75, bubble)
    return out


# These have gaps between sounds, so their loud parts need holding back.
HUM_LOUDNESS = {"heart": -26, "crickets": -25, "thunder": -22}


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
