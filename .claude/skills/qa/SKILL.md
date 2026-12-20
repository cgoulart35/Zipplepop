---
name: qa
description: Test Zipplepop thoroughly before merging or releasing. Use when asked to test, check, verify or QA the app.
---

1. Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze` and `flutter test`.
2. Run `flutter test tool/gallery_test.dart`, then look at the pictures in `build/gallery` for anything touched by the change. Check every look plus sideways: clipped or overlapping shapes, unreadable text, shapes that vanish into the background.
3. If `adb devices` lists a device, run `flutter build apk --release` and `tool/smoke_test.sh build/app/outputs/flutter-apk/app-release.apk`. Otherwise CI does this on an emulator for every pull request. Look at its `screenshots` artifacts, because a toy can look wrong without crashing. Those builds turn off Flutter's Impeller renderer, which crashes GitHub's emulators, so drawing on a real phone can differ slightly.
4. Go through "Every new look, sound, toy or feature" in `CLAUDE.md`, item by item.
5. List what needs hands on a real phone: vibration, sound delay, tilt, compass and shake, playing over music, and the back gesture near the screen edge.

Report what passed, what failed with its output, and what was not tested. Never describe something as tested if it was not.
