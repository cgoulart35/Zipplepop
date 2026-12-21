# Zipplepop

A Flutter fidget-toy app for Android and iOS, aimed at people with ADHD or autism. Android is the priority; iOS compiles in CI but has not been run on a device.

## Principles
- Every touch answers immediately with motion, sound and vibration.
- No internet, accounts, ads, analytics or stored data beyond settings. CI fails if the APK requests any permission except vibration.
- No scores, streaks, timers or pressure. Nothing flashes rapidly or makes a sudden loud noise.
- It must be usable one-handed and half-watched, on any screen shape.

## Every new look, sound, toy or feature
These are things the owner has asked for more than once, or asked to have checked. Go through all of them every time, without being asked:
- **Sounds match their look.** Every look has its own version of all sounds, recognizable from its name alone, and clearly different from the other looks. Use more than a tuned beep: what would that place really sound like?
- **Sounds are what they say on a phone speaker.** Thunder must not pass for rain, and animals must not sound electronic, so let their pitch, loudness and timing wander. `tool/audit_sounds.py --check` covers the first part, but passing it doesn't mean a sound is good. Never bend a sound just to satisfy it. Nobody here can hear, so say which sounds need the owner's ears.
- **Nothing is harsh or loud,** above all sounds that repeat under a finger. Pastel stays the quietest.
- **Looks and their sounds are listed in the same, sensible order** (playful, natural, dark, plain). Background sounds are grouped too.
- **The toy answers with motion, sound and vibration,** works in every look, screen shape and orientation, respects Calm motion, and says how to play in one plain sentence. If it makes a mess, it can be reset.
- **Objects react to each other** as they look like they should (balls to water, stones to sand).
- **Fixing one thing means checking the same thing everywhere,** in every toy and look.
- **Check every idea for repeats before suggesting it,** without being asked. Run `tool/inventory.sh` and compare what things *do*, not their names:
  - A toy repeats another if the finger does the same thing for the same payoff, whatever it's dressed as. "Stretch the cat" was Blob, and "mow the lawn" was Scratch.
  - A look repeats another if its sounds or its material do. Pixel was Retro, and bamboo is already in Jungle.
  - A background sound repeats another if it's the same kind of place. Whale songs were already in Underwater.
  - Compare the new ideas with each other too, and with the dropped ones in `docs/IDEAS.md`. Show the owner what was dropped and why, and replace it.
- **Keep variety across toys,** and don't copy other products. Prefer toys that do something useful or mechanical.
- **Text stays readable** on every look's colors. Look at pictures, not just test results.
- **Tell players what changed** in `CHANGELOG.md`, which becomes the release page. Update the README's counts, lists and pictures.
- **A feature release adds about the same as the ones before:** ten toys, five looks with their sounds, and five to eight background sounds, until the owner says otherwise.
- **Version numbers:** patch for fixes only, minor for features. 1.0.0 is saved for the Google Play launch.
- **Say what to test.** When reporting, list everything the owner hasn't tried yet, including from earlier rounds that weren't released.
- **Offer ideas first and build what's approved.** Don't release while the owner is still gathering feedback.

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
- Each look has its own sound pack, which players can mix and match. Toy sounds are synthesized in `tool/make_sounds.py`. Nature and machines are better as real recordings (public domain or CC0 only, listed in `docs/RECORDINGS.md`), cut by `tool/cut_recordings.py`: the owner could always tell the imitations. Background sounds are kept as WAV masters in `tool/hum` and shipped as Ogg copies made by `tool/encode_hums.py` (both tools run it). After changing one, run `python3 tool/audit_sounds.py --check`: it fails on harsh static, sounds that get loud when repeated, sounds that seem louder than in other looks (`HEARD` in make_sounds.py) or start late, and sounds that are the same in two looks.
- Big wins (a maze solved, every pin down) play `fanfare`; looks without one play their chime. A look whose chime would be a long, recognizable tune (a bugle call, "Charge!") makes that its fanfare and rings once for its chime, or the tune is heard on every small win and wears thin.
- Toys that repeat a sound under a moving finger use the surface sounds (`grain` sand, `bead` rainstick, `scrape` scratching, `shimmer` sequins, `rub` fabric, `rip` velcro, `peel` tape, `squeak` wet glass, `shake` maraca). Give a new kind of surface its own.
- Phone speakers barely play anything below about 400 Hz. Every sound, background ones included, needs its character above that, or only its hiss is left and it sounds like rain.
- GitHub Actions are pinned to commit hashes. The Flutter version lives only in `.github/actions/setup/action.yml`.

## Before finishing any change
`dart format . && flutter analyze && flutter test`
