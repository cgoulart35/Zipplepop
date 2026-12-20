---
name: add-toy
description: Design and build a new fidget toy for Zipplepop, or add a feature to an existing one. Use when asked for a new toy, idea, look, sound or interaction.
---

1. If no toy was named, suggest three from `docs/IDEAS.md`, and ask which. Before suggesting or building anything, do the repeats check in `CLAUDE.md` with `tool/inventory.sh`, and add what you drop to `docs/IDEAS.md` with the reason.
2. Read `lib/toys/toy_state.dart` and the closest existing toy: `wheels.dart` for momentum, `marbles.dart` for tilt and collisions, `blob.dart` for soft bodies, `switchboard.dart` for several controls at once.
3. Write down what each touch does, sounds like and feels like before coding. Save `Buzz.heavy` for big moments such as hitting an end.
4. Create `lib/toys/<name>.dart` extending `ToyState`:
   - Size everything from `size` in `layout()`, and handle both orientations.
   - Draw with `look`, so every look works. Respect `calm`.
   - Track pointers by id so several fingers work.
   - Return false from `step()` at rest.
5. Add it to `Toy` in `lib/toys/catalog.dart`. The tests then cover it automatically; if its center is empty, give the "comes to rest" test a place to grab.
6. For a new sound, add it to every pack in `tool/make_sounds.py` and to `Sfx`, run the script, then run `python3 tool/audit_sounds.py --check`.
7. Update the toy count and table in `README.md`, run `tool/showcase.sh` if a pictured toy or look changed, update the `toys` list in `tool/smoke_test.sh`, and remove the idea from `docs/IDEAS.md`.
8. Go through "Every new look, sound, toy or feature" in `CLAUDE.md`, item by item.
9. Run the `qa` skill and look at the new toy's pictures in every look.
