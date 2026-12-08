# Talk 2 Me: notes for Claude

Godot 4.5 GDScript project, landscape-only mobile game (iOS + Android). Design source of truth: the "Talk 2 Me — Game Design Doc v0.1" doc (main tab + "Mobile layout" tab).

## Conventions
- All sizes, spacing, type and colours come from `src/core/tokens.gd`. Never hard-code a colour or a pt value that a token covers.
- Every number marked GUESS in the design doc lives in `src/data/balance.gd`.
- 1 game px is about 1 pt on device. Base canvas is 640 x 360 with integer scaling + expand aspect.
- Screens extend `Screen` (`src/ui/screen.gd`), build UI in `build()` inside `safe`, and handle Back in `on_back()`.
- Buttons are `ActionButton` (via `UI.button`). Use `set_unavailable(reason)` for disabled states, never a bare greyed-out button.
- Layout containers from `UI.vbox/hbox` ignore taps so they never block the movement pad.
- Accent (tomato) marks the main action, the current selection and the player only. Accent buttons use navy text (white fails contrast).
- Respect `Settings.reduce_motion` for any shake, flash or fade.
- Battles pause when the app loses focus; Discussions never time out.
- Mode rules live in `src/modes/*_engine.gd` (RefCounted, no UI). Mode screens extend `EncounterScreen` and end with `finish(outcome, details)`; Story applies the result.
- Story consequences go in `src/autoload/story.gd`. Every loss must leave a way forward (cooldown + hint), never a dead end.
- Location actions come from `Story.actions_at()`; an action that can't be done gets a `reason`, shown on the greyed-out button.

## Checks
- Tests: `godot --headless --path . res://tests/test_runner.tscn` (exit code 0 = pass). CI also fails on any "SCRIPT ERROR" in the log.
- Add a `test_*` method in `tests/test_runner.gd` for any new rule in GameState or SaveManager.
- New screens must be added to `Router.SCREENS`; the smoke test then builds them automatically.
