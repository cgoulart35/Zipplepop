![Zipplepop: a colorful pocketful of satisfying fidgets](docs/images/banner.png)

<p align="center">
  <a href="https://github.com/cgoulart35/Zipplepop/releases/latest"><img src="https://img.shields.io/github/v/release/cgoulart35/Zipplepop?label=release&color=ff5fa2" alt="Latest release"></a>
  <a href="https://github.com/cgoulart35/Zipplepop/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/cgoulart35/Zipplepop/ci.yml?branch=main&label=tests" alt="Test status"></a>
  <img src="https://img.shields.io/badge/built%20with-Flutter-36b3ff" alt="Built with Flutter">
  <img src="https://img.shields.io/badge/ads%20%26%20tracking-none-35cf8d" alt="No ads or tracking">
</p>

**A hundred fidget toys for busy hands and busy brains.** Pop, zip, spin, squish and shake, with sound and vibration behind every touch. Made with ADHD and autistic people in mind.

<p align="center">
  <a href="https://github.com/cgoulart35/Zipplepop/releases/latest/download/Zipplepop.apk"><b>⬇ Download for Android</b></a>
</p>

<p align="center"><img src="docs/images/demo.gif" width="750" alt="Popping bubbles, flicking a spinner, stretching slime, cranking a music box, turning gears and stroking sequins"></p>

## Why it feels good

- **Every touch answers** with motion, sound and vibration, right away.
- **Twenty-five looks,** from Candy and Pirate to Castle and Glow, each with its own material and its own sounds. Mix and match them.
- **Calm when you need it:** adjustable vibration, a Calm motion setting, and no scores, streaks or timers.
- **Thirty background sounds,** from rain, birdsong and a campfire to a purring cat, a cozy café, a creaking ship, wind chimes, and white, pink, green or brown noise.
- **Pocket mode** turns the dark screen into one big fidget you can use without looking.
- **Make it yours:** star and reorder your favorites, hide the rest, and search for any toy.
- **Private:** free, works offline, with no ads, accounts or tracking. The only permission it asks for is vibration.

![The same gears in all twenty-five looks](docs/images/looks.png)

## The toys

| | |
|---|---|
| **Pop and press** | Bubbles, Switches, Keys, Pen, Orb, Drums, Bubble wand, Balloon |
| **Spin and turn** | Spinner, Wheels, Gears, Safe, Ratchet, Yo-yo, Spinning top, Roulette, Music box, Gyroscope |
| **Pull and snap** | Zipper, Pull cord, Coil, Velcro, Tape, Padlock, Seat belt, Snap bracelet |
| **Squish and stroke** | Blob, Textures, Sequins, Sand, Slime, Scratch, Kinetic sand, Rainy window, Koi pond |
| **Flick and play** | Pinball, Bowling, Hoops, Ping pong, Dice |
| **Drop and slide** | Cradle, Slide tiles, Dominoes, Pegs, Abacus, Lava, Magnet, Mirrors |
| **Tilt, turn and shake** | Marbles, Circle maze, Compass, Glitter, Liquid, Rainstick, Marble run, Spirit level, Maraca |
| **Ring and strum** | Chimes, Strings, Singing bowl |
| **Everyday jobs** | Apple peeler, Veggie chopper, Toaster, Popcorn, Cake icing, Hammer and nails, Hole punch, Wax seal, Suitcase, Bonsai |
| **Gadgets** | Rotary phone, Cash register, Vending machine, Instant camera, Gear stick, Plug board, Record player, Flip board, Umbrella, Light beams |
| **Making things** | Pottery wheel, Loom, Ink marbling, Loop drawer, Beat grid, Accordion, Toy railway, Pipes, Stone stack, Card shuffler |
| **Play and nature** | Claw machine, Digger, Water rings, Skipping stones, Paper plane, Wind-up robot, Nesting dolls, Dandelion, Flytrap, Hedgehog |

More ideas are in [docs/IDEAS.md](docs/IDEAS.md).

## Install on Android

1. On your phone, [**download Zipplepop.apk**](https://github.com/cgoulart35/Zipplepop/releases/latest/download/Zipplepop.apk).
2. Open the file and tap **Install**. The first time, Android asks you to allow installs from your browser.

New versions install over the old one and keep your settings. To look for one, open the app's settings and tap **Check for updates**.

## How it's made

- **Flutter**, with every toy drawn and simulated in code. There are no image files or game engine.
- **Toy sounds are synthesized** by [one Python script](tool/make_sounds.py), and nature and machines are [real, free recordings](docs/RECORDINGS.md). An [automatic check](tool/audit_sounds.py) rejects any sound that is harsh, look-alike, louder than in the other looks, slow to start, or lost on a phone's small speaker.
- **Hundreds of tests** play with every toy in every look and on five screen shapes. Simulated Android phones then open every one before a release.
- **Releases are automatic:** GitHub Actions tests, builds, signs and publishes the app.

## Develop

You need [Flutter](https://docs.flutter.dev/get-started/install). The exact version is in [`.github/actions/setup/action.yml`](.github/actions/setup/action.yml).

```sh
flutter pub get
flutter run -d chrome                  # quickest preview on a computer (no vibration or sensors)
flutter run                            # on a connected phone or emulator
flutter test                           # every toy, look and screen size
flutter test tool/gallery_test.dart    # pictures of everything, in build/gallery
python3 tool/make_sounds.py            # regenerate the sounds
python3 tool/audit_sounds.py --check   # make sure none are harsh or look-alike
tool/showcase.sh                       # regenerate the pictures on this page
flutter test tool/icon_test.dart       # regenerate the app icons
```

## Release

```sh
# First say what changed in CHANGELOG.md, which becomes the release page.
git tag -m "Zipplepop v0.2.0" v0.2.0 && git push origin v0.2.0
```

GitHub then tests the app, builds it, signs it and publishes a [release](https://github.com/cgoulart35/Zipplepop/releases). See [docs/STORES.md](docs/STORES.md) for Google Play and the App Store.

## Maintain with Claude Code

Open this folder in Claude Code and use `/add-toy`, `/fix-bug`, `/qa`, `/security-check` or `/release`.

[What's new](CHANGELOG.md) · [Privacy](PRIVACY.md) · [Security](SECURITY.md) · The Fredoka font is used under the [Open Font License](assets/fonts/OFL.txt).
