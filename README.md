# Talk 2 Me

A turn-based, top-down pixel RPG for iPhone and Android where the "dungeons" are job interviews, apartment viewings and first dates. You spend one in-game year in Port Halden trying to land a job, move out and start a relationship.

This repo is the **foundation build (v0.1)**: engine setup, design tokens, screen scaling, saving, settings and layout test screens. Real gameplay (character creator, Discussions, Battles) builds on top of it. The source of truth for design is the **Talk 2 Me — Game Design Doc v0.1** (main tab and the *Mobile layout* tab).

## Run it

1. Install [Godot 4.5](https://godotengine.org/download) (standard build, not .NET).
2. Open Godot, choose **Import**, and pick this folder's `project.godot`.
3. Press **F5**. The window opens at the 844 x 390 design-target size.

Desktop controls: arrows / WASD to move, Space or Enter to act, X to block, Esc to pause or go back. Clicks act as touches.

**Fonts (one-time step):** the style guide uses two free fonts that aren't in the repo yet. Download them from Google Fonts and put these files in `assets/fonts/`:

| File | From |
| --- | --- |
| `PixelifySans.ttf` (rename the variable font file) | [Pixelify Sans](https://fonts.google.com/specimen/Pixelify+Sans) |
| `AtkinsonHyperlegible-Regular.ttf`, `AtkinsonHyperlegible-Bold.ttf` | [Atkinson Hyperlegible](https://fonts.google.com/specimen/Atkinson+Hyperlegible) |

Both are under the SIL Open Font License, which allows shipping them in a game. Until they're added, the game falls back to Godot's built-in font.

## Run the tests

```bash
godot --headless --path . res://tests/test_runner.tscn
```

The test suite covers the game rules (time, Energy, rent day, levels), save and load (including damaged files), settings, and a smoke test that builds every screen. GitHub Actions runs the same tests on every push (`.github/workflows/ci.yml`). It fails the run on any failed test or Godot script error.

## What's in the foundation

| Area | What it does | Where |
| --- | --- | --- |
| Screen scaling | 640 x 360 minimum canvas, whole-number scaling, landscape only. A 667 x 375 phone renders at 2x, the 844 x 390 target at 3x, and wider phones show more at the sides | `project.godot` |
| Design tokens | Spacing (8 pt grid), tap sizes (44 / 64 / 96 pt), type scale, colours with checked contrast | `src/core/tokens.gd` |
| Theme | Navy-and-gold game windows, tomato main action, visible focus ring, all button states | `src/ui/theme_builder.gd` |
| Safe areas | Keeps controls clear of the notch, home indicator and edge-swipe zones (24 pt) | `src/ui/components/safe_area.gd` |
| Components | `ActionButton` (disabled-with-reason, loading, multi-touch), `Meter`, `Toast`, `MovementPad`, `Hud`, `PauseMenu` | `src/ui/components/` |
| Game state | Character, six stats, Cash / Energy / Time blocks / Rep, levels, the in-game clock, rent every 7 days | `src/autoload/game_state.gd` |
| Saving | 3 local slots, crash-safe writes, autosave at day-end and when the app is backgrounded, damaged-save detection | `src/autoload/save_manager.gd` |
| Settings | Left-handed mode, reduce motion, text size, auto-mash, instant text, vibration | `src/autoload/settings.gd` |
| Navigation | Fade transitions, back history, Android back button | `src/autoload/router.gd` |
| Tunable numbers | Every GUESS value from the design doc in one file | `src/data/balance.gd` |

**Screens:** Title, Save slots, New game (Background pick), Settings, City (placeholder district) and a dev-only **Layout lab** with Discussion and Battle layout shells. The lab is for checking thumb zones and states on a real phone; its numbers are not game rules.

## Project layout

```
src/
  autoload/     global services: GameState, SaveManager, Settings, Router
  core/         Tokens, InputActions
  data/         Balance, Backgrounds, Districts (design-doc data)
  ui/           Screen base class, UI builders, ThemeBuilder, components/
  scenes/       one .tscn + .gd per screen; dev/ holds the layout lab
tests/          headless test runner
assets/fonts/   drop the two font families here
```

Screens build their UI in code from tokens and components rather than in the editor. Every screen then gets the same spacing, sizes and states, and a token change updates every screen at once.

## Before shipping to phones

These items need a real device or decisions outside the code:

- **Export presets:** in Godot, open *Project > Export* and add Android and iOS presets. They're kept out of git (`export_presets.cfg` can hold signing passwords).
- **Edge-gesture deferral:** the doc asks the OS to defer edge swipes during Battles. That needs a small native plugin (iOS `preferredScreenEdgesDeferringSystemGestures`, Android `setSystemGestureExclusionRects`). Until then, buttons stay 24 pt from the edges.
- **Device checks:** run the *Responsive and accessibility checks* list from the design doc on a small, a standard and a large phone. Multi-touch (pad plus Act at the same time) especially needs a real device.
- **Screen reader:** Godot 4.5's screen-reader support is still experimental. VoiceOver / TalkBack support for menus needs testing once it's enabled for export.
