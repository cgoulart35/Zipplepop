# Zipplepop

A Flutter fidget-toy app for Android and iOS, aimed at people with ADHD or autism. Android is the priority; iOS compiles in CI but has not been run on a device.

## Principles
- Every touch answers immediately with motion, sound and vibration.
- No internet, accounts, ads, analytics or stored data beyond settings. CI fails if the APK requests any permission except vibration.
- No scores, streaks, timers or pressure. Nothing flashes rapidly or makes a sudden loud noise.
- It must be usable one-handed and half-watched, on any screen shape.

## Layout
- `lib/core/look.dart`: the looks, how each draws solid shapes and its backdrop. Toys draw through `look.solid`, `circle` and `recess`, and never hard-code a style.
- `lib/core/feel.dart`: all sound and vibration, via `feel.play(...)`.
- `lib/core/motion.dart`: sensors, converted to screen axes.
- `lib/toys/toy_state.dart`: the base for canvas toys (sizing, multi-touch, frame loop).
- `lib/toys/catalog.dart`: the list of toys. The home screen and tests are built from it.

## Conventions
- Material widgets come from `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- `step` must return false once a toy is at rest. Toys that animate forever drain the battery, and a test checks this.
- Sensor toys must also work by touch.
- Each look has its own sound pack, which players can mix and match. Sounds are synthesized in `tool/make_sounds.py`, never downloaded.
- GitHub Actions are pinned to commit hashes. The Flutter version lives only in `.github/actions/setup/action.yml`.

## Before finishing any change
`dart format . && flutter analyze && flutter test`
