# Working tips (updated as we go)

Short, reusable ways to get better results, learned on this project.

## Asking for work
- **Name the scope.** "Foundation only" vs "fully revised version" changed the build from about 2k to about 8k lines. Say which one you mean up front.
- **Point at the source of truth.** "Use the Game-Time doc, Mobile layout tab" beats describing the design again.
- **Ask for a lab.** A dev screen that opens any encounter directly (the Mode lab) makes testing one mode take seconds, not a full play-through.

## Design habits used here
- **Tokens first.** Every size and colour comes from `src/core/tokens.gd`. Change one value and every screen follows.
- **Never a bare grey button.** Disabled actions say why ("Need $800", "Evenings only"). Players stop guessing.
- **Losses open a path.** Every loss gives a hint plus a retry after a cooldown. Stuck players quit; players with a next step keep going.
- **Colour is never the only signal.** Wind-ups show a "!" and a text cue; tones show their names; meters show numbers.
- **Empty states teach.** "Your binder is empty. Evidence comes from work, the bank, friends and dates."

## Engineering habits used here
- **Rules without UI.** Each mode is a plain engine class, so tests can play it to a win and a loss in milliseconds.
- **Let CI be the compiler.** When the engine can't run in this sandbox, push to the branch and read the GitHub Actions log.
- **One test per rule.** A new rule in GameState or Story gets a `test_*` method.

## Next skills to try
- `/code-review` on a branch before merging.
- `/simplify` after a big build, to tidy duplicated UI code.
