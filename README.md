# Event Horizon Pong

Pong where the paddles are black holes. You never touch the ball: you bend spacetime to sling a
comet past your opponent, while your gravity travels at a finite speed and lags behind you.
Swallow the comet and spit it back as a jet.

![prototype](docs/media/prototype_reference.jpg)

- **Engine:** Godot 4.7+ (Mobile renderer), GDScript, portrait, iOS/Android first
- **Status:** pre-production. M0 skeleton, see [`docs/ROADMAP.md`](docs/ROADMAP.md)

## Quick start

```bash
# Run the game (uses $GODOT, `godot` on PATH, or downloads the pinned version to .tools/)
tools/godot.sh --path .

# Everything CI runs: format + lint + unit tests + headless smoke boot
pip install "gdtoolkit==4.*"
tools/check.sh
```

Open in the editor: `tools/godot.sh --path . -e` (or import `project.godot` from the Godot
project manager).

## Repository layout

```
config/            SimConfig + AI difficulty resources (.tres): all tuning lives here
docs/              GDD, architecture, roadmap, ADRs, reference media
prototype/web/     Original three.js prototype (behavioural reference)
src/core/          Pure simulation: gravity, comet, swallow/spit, waves, planner AI (no Nodes)
src/game/          Scenes, views, shader, HUD, menu, input
src/autoload/      Events (signal bus), Settings
tests/             Headless test runner + unit tests
tools/             godot.sh, test.sh, lint.sh, check.sh
```

## Working with coding agents

The repo is set up for agentic development (Claude Code, Codex, etc.):

- [`AGENTS.md`](AGENTS.md) is the working agreement: commands, architecture rules, conventions,
  definition of done. `CLAUDE.md` imports it.
- [`docs/ROADMAP.md`](docs/ROADMAP.md) is the work queue with acceptance criteria.
- `tools/check.sh` is the single "am I done?" command, identical to CI.
- Physics is in `src/core` and fully unit-testable headless, so agents can verify gameplay
  changes without a screen.

A good first prompt: *"Read AGENTS.md, then do the first unchecked item in docs/ROADMAP.md."*

## Docs

- [Game design document](docs/GDD.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Decisions (ADRs)](docs/decisions/)
