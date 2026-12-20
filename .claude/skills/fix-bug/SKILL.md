---
name: fix-bug
description: Reproduce, diagnose and fix a bug in Zipplepop. Use for crashes, glitches, wrong physics, missing sound or vibration, layout problems or a failing CI run.
---

1. Get the details that matter: which toy and look, phone model and Android version, orientation, and app version. For a CI failure, read it with `gh run view <id> --log-failed` and download the `screenshots artifacts of the Emulator workflow, which includes the device log.
2. Reproduce it with a failing test in `test/` first. Use `pumpApp` and `frames` from `test/support.dart`.
3. Fix the cause, not the symptom. If the fault is in `lib/core` or `toy_state.dart`, check whether other toys share it.
4. Confirm that the test fails without the fix and passes with it, then run the `qa` skill.

Things tests cannot show, so ask someone with a phone:
- How vibration feels. It also depends on the phone's own touch vibration setting.
- Sound delay, and compass accuracy near magnets or metal cases.
