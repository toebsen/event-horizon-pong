# ADR 0007: Campaign levels are sparse overrides, and progress has its own autoload

- **Status:** accepted (owner, 2026-12-14; see `docs/design/m3-sketch.md`, Decisions 1 and 3)
- **Date:** 2026-12-14

## Context

The M3 campaign needs per-level rules (Decision 1) and a record of the stars a player has earned
(Decision 3). The defaults have been retuned twice already (`c` 10 to 16, spit 13 to 11), so
anything that copies them goes stale.

## Decision

- **Level data:** a `LevelDef` stores only the `SimConfig` properties it changes, as a sparse
  `overrides` dictionary. A `ChapterDef` stores its concept the same way. They apply on top of
  `default_sim_config.tres` through `SimConfig.with_overrides`, which returns a copy. The
  alternative, one full `SimConfig` `.tres` per level, freezes every default at the time it was
  copied. `tests/unit/test_campaign.gd` checks every key and value type against `SimConfig`, so
  a typo fails a test instead of being dropped by `set`.
- **Progress:** `CampaignProgress` (`src/core/campaign/`, `RefCounted`) holds the best stars per
  level id as a bitmask of goals ever met. A thin `Progress` autoload owns one model and persists
  it to `user://progress.cfg`. It is not a `[progress]` section in `Settings`: ADR 0006 limits
  `Settings` to the player's choices, and a settings reset must not wipe stars.
- **Unlocks are derived.** The first level is open. Any other opens once the previous level in
  campaign order has a star (every goal needs a win). Nothing about unlocks is stored.
- **Keys are `LevelDef.id`.** Ids are stable, so reordering or inserting levels does not move
  anyone's stars. Ids no longer in the campaign are kept in the file and ignored.
- **Loading is tolerant.** A value that is not a non-negative int is dropped, and the rest loads.

## Consequences

- + Retuning a default reaches every level that does not override it.
- + The unlock rule is a pure function, tested without a file.
- + Stars from separate attempts add up (a "no capture" win and a "win by 3" make two stars).
- − One more autoload (`project.godot` `[autoload]`).
- − The rule "previous level has a star" is fixed in code. A branching campaign would need a
  per-level prerequisite.
