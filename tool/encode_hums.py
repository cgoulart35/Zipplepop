#!/usr/bin/env python3
"""Ships the background sounds as Ogg Vorbis, about a fifth of their WAV size.

make_sounds.py and cut_recordings.py write WAV masters to tool/hum, and the
audit and tests measure those. Vorbis keeps each loop's exact length, so the
loops stay seamless, and at this quality no band of a sound above 400 Hz moves
by more than about 0.3 dB.

Each Ogg carries a fingerprint of its master, so only loops that changed are
encoded again. Needs numpy and soundfile, like cut_recordings.py.
"""

import hashlib
import sys
from pathlib import Path

import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent
MASTERS = ROOT / "tool" / "hum"
SHIPPED = ROOT / "assets" / "sounds" / "hum"
# libsndfile's compression level: 0 is the best quality, 1 the smallest file.
LEVEL = 0.2


def fingerprint(master):
    return "master " + hashlib.sha256(master.read_bytes()).hexdigest()[:16]


def encode(every=False):
    SHIPPED.mkdir(parents=True, exist_ok=True)
    for master in sorted(MASTERS.glob("*.wav")):
        out = SHIPPED / f"{master.stem}.ogg"
        mark = fingerprint(master)
        if not every and out.exists() and mark.encode() in out.read_bytes()[:4096]:
            continue
        sound, rate = sf.read(master, dtype="float32")
        with sf.SoundFile(out, "w", rate, 1, format="OGG", subtype="VORBIS",
                          compression_level=LEVEL) as f:
            f.comment = mark
            f.write(sound)
        print(out.relative_to(ROOT), f"{out.stat().st_size // 1024} KB")
    for stray in SHIPPED.glob("*"):
        if stray.suffix != ".ogg" or not (MASTERS / f"{stray.stem}.wav").exists():
            print("not a background sound:", stray.relative_to(ROOT))


if __name__ == "__main__":
    encode(every="--all" in sys.argv)
