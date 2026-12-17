# ADR 0008: Newtonian levels use two flags and two helpers, not `c = INF`

- **Status:** accepted (owner, 2026-12-14; see `docs/design/m3-sketch.md`, Decision 2)
- **Date:** 2026-12-14

## Context

Campaign chapters need Newtonian levels, where gravity acts instantly (Newton is the limit of
infinite `c`) and there is no event horizon, so a hole is a point mass the comet can fly through.

The obvious encoding is `c_gravity = INF`. It breaks in three places:

- `SheetMath.wave_height` computes `r - c·age`, and `INF · 0 = NaN` on the tick a wave is born,
  which slips through the range check.
- An `INF` uniform is undefined in GLSL ES, which the mobile renderer uses.
- `MatchRules` reads `0` as "keep the config's value", so "unset" and "infinite" would blur.

## Decision

- `SimConfig.instant_gravity: bool = false` and `SimConfig.horizons: bool = true`.
- Two helpers own the rules, and every site reads them:
  - `SimConfig.inverse_c()` is the delay per unit distance: `1 / c_gravity`, or `0.0` when
    gravity is instant.
  - `SimConfig.capture_radius(mass)` is `horizon_radius(mass) * capture_factor`, or `0.0` when
    horizons are off.
- Sites: `GravitySim.retarded_state`, `GravitySim._step_comet`, the inlined `PlannerAI._evaluate`,
  the `inv_c` uniform of `spacetime_grid.gdshader`, `NearPassDetector` and `BlackHoleView`.
- `GravitySim._emit_wave` emits nothing when gravity is instant, because Newtonian gravity has no
  waves. `c_gravity` stays a finite number, so the wave maths and the shader's ripples stay defined.
- Without horizons, `BlackHoleView` drops the photon ring and the disk and draws the core in the
  hole's own colour, so the hole stays visible on the dark field. With instant gravity it drops
  the ghost ring, since there is no delayed position to show.

- Without horizons a hole is a body of `body_radius` (0.25) and its pull is softened by its square
  (`SimConfig.hole_softening()`), and the comet's speed cap becomes an energy cap
  (`SimConfig.caps_energy()`, `speed_cap(depth)`, `GravitySim.depth_at`). Both are read by the sim
  and the planner. This was added after the owner's playtests. A plain speed cap throws energy away
  deep in a well, so the comet stayed bound to a hole for the whole match. A wide body (0.5) freed
  it but left too little pull to bend a fast comet back. The energy cap is tied to `horizons` so the
  trapping combination (no horizon, plain speed cap) cannot be configured.

## Consequences

- + Level files say what they mean ("instant gravity, no horizons"). Nothing turns into NaN.
- + The sim, the planner and the views cannot disagree, because one helper defines each rule.
- + With both flags at their defaults the sim and planner decisions are unchanged.
- − A new rule that reads `c_gravity` as a delay, or `horizon_radius * capture_factor` as a capture
  distance, must go through the helpers or it will ignore the flags.
- − The planner keeps an inlined copy of the retarded solve for speed, so it must be changed with
  `retarded_state`. `tests/unit/test_newton.gd` covers both flags in the sim and the planner, and
  `tests/unit/test_planner_parity.gd` checks that the planner's acceleration (holes, delay,
  softening, wells) equals `GravitySim.acceleration_at` for every flag combination.
