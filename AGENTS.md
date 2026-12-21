# AGENTS.md: working agreement for coding agents

This file is the entry point for AI coding agents (Claude Code, Codex, etc.) and humans alike. Read
all of it before changing anything. `CLAUDE.md` imports this file.

## Project in one paragraph

**Event Horizon Pong** is a mobile (portrait) Godot 4.8+ game. It is Pong where the paddles are
black holes and gravity propagates at a finite speed. Design: `docs/GDD.md`. Architecture:
`docs/ARCHITECTURE.md`. Work queue: `docs/ROADMAP.md`. The original three.js prototype is in
`prototype/web/`. It is the behavioural reference for the physics feel.

## Commands

All project automation goes through [`just`](https://just.systems) (`justfile` at the root). Run
`just` to list every recipe. **Never add shell scripts or ad-hoc CI steps. Add a recipe.**

Recipes must work on Linux/macOS (`sh`) **and** Windows (PowerShell 5.1+). Rules:
- A recipe line is a single plain command: no `&&`, `||`, pipes, redirects, `$VAR`, `[[ ]]`,
  `if`, backslash line continuations or shebang (`#!`) recipes.
- Anything with logic (downloads, file ops, conditions, env checks) goes into `tools/dev.py`
  (Python 3.15+ stdlib only) and the recipe calls `{{ dev }} <command>`.
- Python always runs through [uv](https://docs.astral.sh/uv/). Use `uv run …` in recipes, never bare
  `python`/`pip`. Python dev tools (gdtoolkit) are pinned in `pyproject.toml` + `uv.lock`.
- Read env vars with just's `env("NAME", "")`, not shell syntax. Use forward slashes in paths.
- CI runs `just ci` on Ubuntu, Windows and macOS, so a non-portable recipe fails the build.

| Task | Command |
|---|---|
| One-time setup (Python tools via `uv sync`, Godot, export templates) | `just setup` |
| Everything CI runs (format, lint, tests, smoke boot) | `just check` (alias `just ci`) |
| Unit tests only | `just test` · filtered: `just test gravity` |
| Micro-benchmarks of core hot paths (local, not in CI) | `just bench [filter] [save] [compare]` e.g. `just bench planner base` then `just bench planner "" base`. Prints median, MAD, outliers and the change against the baseline |
| Web build in a real browser (Playwright, also run by deploy-web before deploying) | `just build-web` then `just web-smoke`. Screenshots go to `build/web-smoke/` |
| AI-vs-AI difficulty series (slow, not in CI) | `just duel hard normal 20`. Prints win rate, point share and AI tick time |
| Player study: is the game clear from its in-game help? (Claude Agent SDK with your Claude Code sign-in, costs tokens, not in CI; extend it in `tools/player_study/`) | `just study <name> [runs] [touches] [models] [judge]`. Writes `build/study/<name>/report.md`. Questions and answer key are in `tests/study/` |
| Re-render sound effects from `tools/sounds.py` to `assets/audio/*.ogg` (commit the result) | `just sounds` |
| Format / lint | `just fmt` · `just fmt-check` · `just lint` |
| Python checks (ruff check, ruff format, ty on `tools/`, configured in `prek.toml`). Part of `just check` | `just hooks` once installs them as a git pre-commit hook · `just pre-commit` runs them on every file |
| Run the game / one scene | `just run` · `just run res://src/game/match/match.tscn` |
| Open the editor | `just editor` |
| Any Godot CLI call | `just godot <args>` |
| Look at the game (renders a PNG, Xvfb if headless) | `just screenshot`. Writes `build/screenshot.png` |
| Phone (Android, USB or Wi-Fi) | `just adb-wifi` once per phone reboot (cable plugged in), then `just build-android` and `just install-android`. Set `ANDROID_DEVICE` in `.env` to skip the cable |
| Builds | `just build-web`, `build-android`, `build-android-aab`, `build-ios`, `build-linux`, `build-windows`, `build-macos`, `build-all` |
| Bump tooling to the latest releases: Python packages in `uv.lock`, prek hooks, butler, GitHub Actions (Godot stays pinned). Review the diff, then `just check` | `just bump-tools` |
| Release | `just bump 0.2.0` in a PR with the `release` label. Merging it builds, tags `v0.2.0` and publishes. Pushing the tag by hand works too |
| Deploy | `just deploy-itch`, `just deploy-itch-all` (butler is the pinned `BUTLER_VERSION`. One on PATH is used only if it matches, else it is fetched into `.tools/`. `just butler <args>` runs it), `just deploy-play internal`. The Pages deploy runs in CI |

`just godot` uses `$GODOT`, then a matching `godot` on PATH, else downloads the pinned version
(`GODOT_VERSION`, default 4.8) into `.tools/` (Linux, needs github.com). Secrets and machine paths
go in `.env` (see `.env.example`), which `just` loads automatically.

CI (`.github/workflows/`) only calls recipes:
- `ci.yml` calls `just ci`.
- `deploy-web.yml` calls `just pages` and `just web-smoke`.
- `release.yml` calls `just release-check`, `just ci`, `just build-all`, `just package`,
  `just github-release` and `just deploy-itch-all`.

## Definition of done

1. `just check` passes (format, lint, unit tests, headless smoke boot with no `ERROR:` lines).
2. For visual changes, run `just screenshot` and look at the image (agents can read PNGs).
3. New gameplay rules have unit tests in `tests/unit/` (test the *behaviour*, e.g. "comet escapes
   after spit at max mass", not implementation details).
4. Tunable numbers live in `SimConfig` / `AIProfile` resources, not literals in logic.
5. Docs updated when behaviour changes: `docs/GDD.md` (design), `docs/ARCHITECTURE.md`
   (structure), roadmap checkbox ticked. Significant decisions get an ADR in `docs/decisions/`.
6. If you could not run something (e.g. no Godot binary available), say so in your summary. Never
   claim tests passed without running them.

## Architecture rules (enforced in review)

- **`src/core/` is pure logic.** Classes extend `RefCounted` or `Resource`. No `Node`, no `Input`,
  no rendering, no autoload access, no `randf()` (use the sim's seeded `rng`). This lets tests run
  headless and prepares the game for replays and rollback netcode.
- **Fixed timestep.** The simulation only advances in `GravitySim.step(fixed_dt)` from
  `_physics_process`. Never step it from `_process`, never use frame delta inside `src/core`.
- **One-way data flow.** Controllers (`PlayerControl`, `PlannerAI`, `TutorialDirector`) write
  `BlackHole.target` and call `GravitySim.request_spit()`; with `SimConfig.auto_serve` off they
  may also call `GravitySim.request_serve(toward)`, valid only while the comet waits to be
  served (ADR 0006). Views (`src/game/views/`) only *read* sim state in `_process`.
  Views never mutate the simulation.
- **Signals up, calls down.** The sim emits signals. `match.gd` connects them and forwards
  cross-cutting events to the `Events` autoload (UI, audio, haptics listen there).
- **CPU/GPU parity.** The spacetime sheet formula exists twice, in `src/core/sheet_math.gd` +
  `GravitySim.sheet_height()` (CPU, for placing objects) and in
  `src/game/views/spacetime_grid.gdshader` (GPU, for the grid). Change both together.
- **Coordinates.** The field is the XZ plane. Core code uses `Vector2(x, z)`, so `Vector2.y` is
  world Z. Hole 0 = player (bottom, +z, attacks −z); hole 1 = opponent (top, −z, attacks +z).

## GDScript conventions

- Static typing everywhere (`var speed: float`, `func f(a: int) -> void`). The project enables
  warnings for untyped declarations and unsafe access. Keep the warning count at zero.
- `snake_case` files, functions, variables; `PascalCase` for `class_name` and nodes;
  `UPPER_SNAKE` for constants; private members start with `_`.
- Order inside a script: `class_name`/`extends`, doc comment, signals, enums, constants,
  `@export`, public vars, private vars, `@onready`, built-in callbacks, public methods, private
  methods (matches the official GDScript style guide).
- Reference nodes via `@onready var _x: Type = %UniqueName` (unique names) or `$Path`; never
  `get_node()` strings scattered through logic.
- Scenes are small and self-contained (`*.tscn` next to its script). Prefer composition
  (instanced scenes) over deep inheritance.
- Doc comments (`##`) on every class and on non-obvious public methods.
- Line length 110, tabs for indentation (enforced by `gdformat`).
- Never redeclare or shadow a member that a base class already has (e.g. a `size` var in a
  `Camera3D` script). Since Godot 4.8 this is an error ("Object 'X' already has member 'Y'"),
  and shadowing with locals is confusing even where it's only a warning.

## Working on `.tscn` / `.tres` files

These are text files that break easily. When you edit one by hand, keep `format=3`, keep
`ext_resource` ids unique, use `unique_name_in_owner = true` for nodes accessed with `%`, and run
`just check`. The smoke boot catches broken scenes. Let Godot regenerate `uid` values, and commit
the `.uid` files Godot creates next to scripts.

## Physics and design guardrails

- Every mechanic must map to a real physics concept (see GDD pillar 1). If you add or change a
  rule, add a line to the GDD explaining the real-world idea it represents.
- The finite speed of gravity is what sets this game apart. Don't "optimise" it away (e.g. by
  reading current positions instead of `retarded_state`).
- Keep the AI beatable. Difficulty lives in `config/ai/*.tres`. If you strengthen the planner,
  re-check with `just duel` (Hard vs Normal ≥ 70 %, Normal beats Easy) and a human playtest.

## Audio

- Every game sound is designed in `tools/sounds.py` and rendered through pedalboard (`just sounds`)
  into `assets/audio/*.ogg`. Commit the OGGs together with the script change (ADR 0005). Always
  build the raw sound in numpy, then shape it with a pedalboard chain (filters, reverb, limiter).
- No runtime synthesis in GDScript, and no sound files from elsewhere. That rules out downloads,
  packs and the licensed SFX bundle, since the repo is public. `tests/unit/test_audio.gd` fails for
  any `assets/audio/*.ogg` that `tools/sounds.py` doesn't save.
- Aim for a cinematic, reverberant feel (slow organ-like pads, layered one-shots), not
  chiptune. Each sound maps to a physics idea in `docs/GDD.md`.
- To check a sound without listening, render a spectrogram (`ffmpeg -nostdin … showspectrumpic`) and
  look at it. Tell the user to listen to it, because none of the checks can hear.

## Task workflow for agents

1. Pick the first unchecked item in the current milestone of `docs/ROADMAP.md` (or the task
   you were given). Restate the acceptance criteria before coding.
2. For core logic, write or adjust tests first, then implement, then do the views and UI.
3. Run `just check`. Fix everything it reports.
4. Tick the roadmap box, update docs, summarise what changed and what you could not verify.
5. Keep commits focused (one feature/fix per commit, imperative subject line).

## Don'ts

- Don't add addons/plugins without an ADR (`docs/decisions/`).
- Don't commit `.godot/`, `.tools/`, export credentials, keystores.
- Don't change `project.godot` renderer, physics tick rate, or orientation without an ADR.
- Don't edit version numbers by hand. Use `just bump`.
- Don't commit `.env`, keystores or store credentials. CI reads them from repository secrets.
- Don't put secrets, API keys or signing passwords anywhere in the repo.
