# AGENTS.md — working agreement for coding agents

This file is the entry point for AI coding agents (Claude Code, Codex, etc.) and humans alike.
Read it fully before changing anything. `CLAUDE.md` simply imports this file.

## Project in one paragraph

**Event Horizon Pong** is a mobile (portrait) Godot 4.8+ game: Pong where the paddles are black
holes and gravity propagates at a finite speed. Design: `docs/GDD.md`. Architecture:
`docs/ARCHITECTURE.md`. Work queue: `docs/ROADMAP.md`. The original three.js prototype is in
`prototype/web/` — it is the behavioural reference for the physics feel.

## Commands

| Task | Command |
|---|---|
| Everything CI runs (lint + tests + smoke boot) | `tools/check.sh` |
| Unit tests only | `tools/test.sh` (filter: `tools/test.sh --filter=gravity`) |
| Lint / format check | `tools/lint.sh` · auto-fix: `gdformat --line-length 110 src tests` |
| Run the game | `tools/godot.sh --path .` |
| Run one scene | `tools/godot.sh --path . res://src/game/match/match.tscn` |
| Open the editor | `tools/godot.sh --path . -e` |

`tools/godot.sh` uses `$GODOT`, then `godot` on PATH, else downloads the pinned version into
`.tools/` (needs network access to github.com). Lint needs `pip install "gdtoolkit==4.*"`.

## Definition of done

1. `tools/check.sh` passes (lint, format, unit tests, headless smoke boot with no `ERROR:` lines).
2. New gameplay rules have unit tests in `tests/unit/` (test the *behaviour*, e.g. "comet escapes
   after spit at max mass", not implementation details).
3. Tunable numbers live in `SimConfig` / `AIProfile` resources, not literals in logic.
4. Docs updated when behaviour changes: `docs/GDD.md` (design), `docs/ARCHITECTURE.md`
   (structure), roadmap checkbox ticked. Significant decisions get an ADR in `docs/decisions/`.
5. If you could not run something (e.g. no Godot binary available), say so explicitly in your
   summary — never claim tests passed without running them.

## Architecture rules (enforced in review)

- **`src/core/` is pure logic.** Classes extend `RefCounted` or `Resource`; no `Node`, no
  `Input`, no rendering, no autoload access, no `randf()` (use the sim's seeded `rng`). This is
  what makes the game testable headless and ready for replays / rollback netcode.
- **Fixed timestep.** The simulation only advances in `GravitySim.step(fixed_dt)` from
  `_physics_process`. Never step it from `_process`, never use frame delta inside `src/core`.
- **One-way data flow.** Controllers (`PlayerControl`, `PlannerAI`) write `BlackHole.target` and
  call `GravitySim.request_spit()`. Views (`src/game/views/`) only *read* sim state in `_process`.
  Views never mutate the simulation.
- **Signals up, calls down.** The sim emits signals; `match.gd` connects them and forwards
  cross-cutting events to the `Events` autoload (UI, audio, haptics listen there).
- **CPU/GPU parity.** The spacetime sheet formula exists twice: `src/core/sheet_math.gd` +
  `GravitySim.sheet_height()` (CPU, for placing objects) and
  `src/game/views/spacetime_grid.gdshader` (GPU, for the grid). Change both together.
- **Coordinates.** The field is the XZ plane. Core code uses `Vector2(x, z)` — `Vector2.y` is
  world Z. Hole 0 = player (bottom, +z, attacks −z); hole 1 = opponent (top, −z, attacks +z).

## GDScript conventions

- Static typing everywhere (`var speed: float`, `func f(a: int) -> void`). The project enables
  warnings for untyped declarations and unsafe access — keep the warning count at zero.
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

These are text but brittle. When editing by hand: keep `format=3`, keep `ext_resource` ids
unique, use `unique_name_in_owner = true` for nodes accessed with `%`, and run
`tools/check.sh` — the smoke boot catches broken scenes. Let Godot regenerate `uid` values;
commit the `.uid` files Godot creates next to scripts.

## Physics and design guardrails

- Every mechanic must map to a real physics concept (see GDD pillar 1). If you add or change a
  rule, add a line to the GDD explaining the real-world idea it represents.
- The finite speed of gravity is the core identity — don't "optimise" it away (e.g. by reading
  current positions instead of `retarded_state`).
- Keep the AI beatable: difficulty lives in `config/ai/*.tres`. If you strengthen the planner,
  re-check Easy/Normal still lose regularly.

## Task workflow for agents

1. Pick the first unchecked item in the current milestone of `docs/ROADMAP.md` (or the task
   you were given). Restate the acceptance criteria before coding.
2. Write/adjust tests first for core logic; then implement; then views/UI.
3. Run `tools/check.sh`. Fix everything it reports.
4. Tick the roadmap box, update docs, summarise what changed and what you could not verify.
5. Keep commits focused (one feature/fix per commit, imperative subject line).

## Don'ts

- Don't add addons/plugins without an ADR (`docs/decisions/`).
- Don't commit `.godot/`, `.tools/`, export credentials, keystores.
- Don't change `project.godot` renderer, physics tick rate, or orientation without an ADR.
- Don't put secrets, API keys or signing passwords anywhere in the repo.
