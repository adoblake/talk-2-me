# Talk 2 Me

A turn-based, top-down pixel RPG for iPhone and Android where the "dungeons" are job interviews, apartment viewings and first dates. You spend one in-game year in Port Halden trying to land a job, move out and start a relationship.

This repo is the **MVP build**: the full first year in four districts, the character creator, all five encounter modes, the story's three goal paths with their bosses, the phone and four endings. Art is drawn in code (procedural chibis and tiles) until real pixel art arrives. The source of truth for design is the **Talk 2 Me — Game Design Doc v0.1** (main tab and the *Mobile layout* tab).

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

The test suite covers the game rules, every mode engine (win and loss), the story rules, save and load (including damaged files and old saves), settings, and a smoke test that builds every screen. GitHub Actions runs the same tests on every push (`.github/workflows/ci.yml`). It fails the run on any failed test or Godot script error.

## What's in the game

| Area | What it does | Where |
| --- | --- | --- |
| Character creator | Build, skin, hair, hair colour, face, outfit; name; pronouns (including your own); Background | `src/scenes/new_game.gd` |
| City | Four districts on tile maps (Maple Row, Campus Hill, Old Market, The Wharf). Walk to a door, press Act, pick an action. Costs in Time, Energy and Cash are shown, and anything you can't do says why | `src/scenes/city.gd`, `src/data/districts.gd` |
| Story | First hour, job / home / relationship goal paths, bosses, soft losses with cooldowns, messages, rent, endings | `src/autoload/story.gd` |
| Trainer Duel | Interviews, promotions, dates, haggling: a team of Talent cards against Concerns, tone triangle, Read, Steady, Bag, signature Moves, the Closer | `src/modes/duel_engine.gd`, `src/scenes/modes/duel.gd` |
| Evidence Case | Car deal, apartment hearings (with a rival applicant), heart-to-hearts: Press, Present, Credibility | `src/modes/case_engine.gd`, `src/scenes/modes/case.gd` |
| Party Clash | Group standoffs with Bonded friends, roles and combos | `src/modes/clash_engine.gd`, `src/scenes/modes/clash.gd` |
| Brawl | Side-on fights: Hit, hold Block, swipe to dodge, Power / Stare, telegraphed wind-ups, auto-mash | `src/modes/brawl_engine.gd`, `src/scenes/modes/brawl.gd` |
| Clock-Out Run | First-person office maze against the clock, with coworkers, meetings, the boss and Excuses | `src/modes/run_engine.gd`, `src/scenes/modes/run.gd` |
| Phone | Messages, Goals (what to do next), Jobs, Listings, Binder, Talents and team, Collection, Me (stats, Moves, outfit) | `src/scenes/phone.gd` |
| Game data | Talents, Concerns, items, gear, Evidence, characters, encounters | `src/data/` |
| Foundation | Tokens, theme, safe areas, saving (schema 2, migrates schema 1), settings, router | `src/core/`, `src/ui/`, `src/autoload/` |

Every mode engine is plain rules with no UI, so the tests play each one to a win and a loss headlessly. The dev-only **Mode lab** (Title screen, debug builds) opens any encounter directly without touching your save.

## Project layout

```
src/
  autoload/     global services: GameState, SaveManager, Settings, Router, Story
  core/         Tokens, InputActions
  data/         Balance and all design-doc data (Talents, Concerns, encounters...)
  modes/        rules engines for the five encounter modes (no UI)
  ui/           Screen base class, UI builders, ThemeBuilder, components/
  scenes/       one .tscn + .gd per screen; modes/ holds encounter screens, dev/ the labs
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
