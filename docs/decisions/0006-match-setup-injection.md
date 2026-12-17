# ADR 0006: A match is configured by an injected `MatchSetup`

- **Status:** accepted (owner, 2026-12-14; see `docs/design/m2-sketch.md`)
- **Date:** 2026-12-14

## Context

Every M2 item changes what match gets played: the mode (against the AI, versus or the tutorial),
which holes a person drives, the points to win or the speed of gravity. The match scene read the
difficulty from `Settings` in `_ready` and `preload`ed one shared `SimConfig`. A restart was
`reload_current_scene()`.

The alternative was a "next match" field in an autoload that the menu writes and the match reads.

## Decision

- The menu builds a `MatchSetup` (`src/game/match/match_setup.gd`) and calls
  `Match.launch(tree, setup)`. The match scene owns that object for its lifetime and a restart
  calls `launch` again with the same one.
- `MatchSetup` holds a `SimConfig` that is already a copy with the player's `MatchRules`
  applied (`MatchRules.apply_to`), so the shared `.tres` is never modified.
- `Settings` keeps only the player's persisted choices. It never holds "the match about to start".
- Opening `match.tscn` directly (`just run`, `just screenshot`, the smoke boot) falls back to
  `MatchSetup.from_settings()`.
- The tutorial needs the comet to come to the player, so `SimConfig.auto_serve` and
  `GravitySim.request_serve(toward)` are added with it. That widens the controller contract
  from "write `BlackHole.target`, call `request_spit()`" to also "call `request_serve()`", valid
  only while the comet is waiting to be served.

## Consequences

- + The match holds the only reference to its setup. A test or the smoke boot sees no state left
  behind by an earlier writer.
- + A campaign `LevelDef` (M3) becomes one more `MatchSetup` factory.
- + `c` and the score limit can differ per match without cloning `.tres` files.
- − Restart must relaunch the scene (one line) and the menu calls `Match.launch` instead of
  `change_scene_to_file`.
- − The scene is loaded by path inside `launch`, because a `preload` of the match scene from its own
    script would be cyclic.
- − The controller contract has one more request, documented in `AGENTS.md` and
  `ARCHITECTURE.md`.
