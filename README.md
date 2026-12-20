# Zipplepop

<img src="docs/icon.png" width="120" alt="Zipplepop icon: an open zipper with a bubble popping out">

A colorful pocketful of satisfying fidgets for busy hands and busy brains. Pop, zip, spin, squish and shake, with sound and vibration behind every touch. Made with ADHD and autistic people in mind.

Free, no ads, no accounts, no tracking, and it works entirely offline.

## Install on Android

1. On your phone, [**download Zipplepop.apk**](https://github.com/cgoulart35/Zipplepop/releases/latest/download/Zipplepop.apk).
2. Open the file and tap **Install**. The first time, Android asks you to allow installs from your browser.

New versions install over the old one and keep your settings. To look for one, open the app's settings and tap **Check for updates**.

## What's inside

Fifty toys: Bubbles, Zipper, Switches, Spinner, Blob, Wheels, Marbles (tilt), Compass (turn around), Glitter (shake), Cradle, Textures, Gears, Keys, Liquid (tilt), Pull cord, Sequins, Safe, Sand, Chimes (sway), Orb, Dominoes, Pegs, Velcro, Magnet, Coil, Strings, Abacus, Mirrors, Drums, Lava, Slime, Tape, Pen, Ratchet, Yo-yo, Singing bowl, Rainstick (tip over), Marble run (tilt), Scratch, Padlock, Spinning top, Kinetic sand, Seat belt, Roulette, Spirit level (lay flat), Rainy window, Maraca (shake), Snap bracelet, Bubble wand and Music box. Star your favorites to keep them on top in any order you like, and hide the rest. Pocket mode turns the whole dark screen into one fidget you can use without looking. Each works in fourteen looks: Candy, Retro, Plush, Pastel, Paper, Wood, Garden, Ocean, Ice, Glow, Space, Steampunk, Candlelight and Mono. Every look has its own sounds, which you can mix and match, and vibration strength is adjustable. Rain, waves, brown noise, a campfire or a purring cat can play quietly behind it all. More are planned in [docs/IDEAS.md](docs/IDEAS.md).

## Develop

You need [Flutter](https://docs.flutter.dev/get-started/install). The exact version is in [`.github/actions/setup/action.yml`](.github/actions/setup/action.yml).

```sh
flutter pub get
flutter run -d chrome                  # quickest preview on a computer (no vibration or sensors)
flutter run                            # on a connected phone or emulator
flutter test                           # every toy, look and screen size
flutter test tool/gallery_test.dart    # pictures of everything, in build/gallery
python3 tool/make_sounds.py            # regenerate the sounds
flutter test tool/icon_test.dart       # regenerate the app icons
```

## Release

```sh
git tag -m "Zipplepop v0.2.0" v0.2.0 && git push origin v0.2.0
```

GitHub then tests the app, builds it, signs it and publishes a [release](https://github.com/cgoulart35/Zipplepop/releases). See [docs/STORES.md](docs/STORES.md) for Google Play and the App Store.

## Maintain with Claude Code

Open this folder in Claude Code and use `/add-toy`, `/fix-bug`, `/qa`, `/security-check` or `/release`.

[Privacy](PRIVACY.md) · [Security](SECURITY.md) · The Fredoka font is used under the [Open Font License](assets/fonts/OFL.txt).
