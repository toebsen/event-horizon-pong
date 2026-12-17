# ADR 0009: The daily anomaly is a curated pool of levels, picked by the UTC day

- **Status:** accepted (owner, 2026-12-16; see `docs/design/m4-sketch.md`, Decision 4)
- **Date:** 2026-12-16

## Context

The GDD's daily anomaly was "a seeded modifier challenge (e.g. c = 6, triple mass)". Random
modifiers per day break the simulation. `c = 6` is below the hole speed (8) and `MatchOptions.c_min`
(10), and the farthest delay (about 3.7 s) is longer than `history_seconds` (3.5). Triple mass gives
a base mass of 120, above `max_mass` (110). Every random combination would also be unplayed and
unchecked, and a new type would need its own intro card, rules, goals and setup path, all of which
`LevelDef` already has.

## Decision

- `DailyDef` (`config/daily/daily.tres`) holds `anomalies: Array[LevelDef]`, one `.tres` per anomaly
  in `config/daily/`. An anomaly is an ordinary level with one modifier in `overrides` (or `wells`),
  a one-sentence physics intro, an opponent, and three star goals with the win first. The same data
  checks as the campaign (`tests/level_checks.gd`) run over every anomaly, plus a minute of AI vs AI
  where the comet must keep crossing the field.
- `DailyDef.for_day(day)` walks the pool in a shuffled order that changes every cycle (cycle = day
  / pool size). The shuffle uses a `RandomNumberGenerator` seeded with the cycle number, never
  `String.hash()` or the global RNG, so every device agrees. Every anomaly comes once per cycle and
  the first of a cycle differs from the last of the one before.
- The day is the UTC day, `unix time / 86400`, so the anomaly is the same everywhere. It is computed
  in the game layer (`MatchSetup.today()`), and `src/core` never reads the clock. A match keeps the
  day it started on.
- `MatchSetup.daily(base, def, day)` applies the anomaly to the default config with no chapter and
  sets `config.rng_seed = day + 1`. The serves and the AI's noise (`Match` passes a non-zero
  config seed to `PlannerAI`) come from it, so every player gets the same match that day and
  scores compare. The player's match settings and physics lab do not apply.
- `DailyDirector` shows the anomaly's card, then on match over records the best stars for the day
  (`Progress.daily`, a `StarRecord` like the campaign's, section `[daily]` of `progress.cfg`, `"<day>"` to mask, covered by the same
  unreadable-file and `.bak` handling) and shows the goals with Retry and no Next.

## Why not random modifiers

A curated list is checked by tests and tuned by playtest. Nobody checks a random draw. Variety comes
from the pool and its order, and adding an anomaly is adding a `.tres`.

## Consequences

- Adding or removing an anomaly changes which anomaly later days hold. That is fine before launch.
  After launch, only append, and accept that the pool size changes the cycle.
- The AI planner ignores ripples, so "Wave storm" favours the human a little. Revisit this in a
  playtest.
