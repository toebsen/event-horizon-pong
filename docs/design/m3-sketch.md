# M3 design sketch: campaign ("Curriculum")

Status: **accepted by the owner, 2026-12-14**, with shapes B for decisions 1 to 3 and 6, the
`Progress` autoload, the 12-level draft as the playtest start, and text-only intro cards. Holes in
chapters 1 and 2 drop the disk and photon ring. Wells stay static and never capture in M3. Capturing
or orbiting wells go to the backlog. Wells get their own roadmap line. Covers the four M3 roadmap
items: `LevelDef`, chapters 1 to 3, the wave strain kick, and saving progress. Once accepted, the
decisions marked *ADR* become ADR 0007 (campaign data and progress) and ADR 0008 (instant gravity
and horizons off). Accepted deviations made during implementation go at the bottom, with who
accepted them.

## What the roadmap leaves unsaid

- **Chapters 1 and 2 have no horizon.** GDD §6: Newton is "instant gravity, no horizon", and
  captures only arrive in chapter 3 ("Horizons"). So "captures off" is a sim option too, not
  only `c = ∞`.
- **Newton has no gravitational waves.** Instant gravity has no ripples to propagate, so the
  sim emits no waves when gravity is instant.
- **A campaign match ignores the player's match settings.** The physics-lab `c` must not
  override a "Speed limit" level, and the points to win come from the level.
- **Star goals need a capture count.** "Win without capturing" can't be read from the score.
- **There's a new flow.** It goes from level select to the intro card, the match, the stars with
  Next, and back to level select.

## Decision 1: how a level changes the config (*ADR*)

### Shape A: one full `SimConfig` `.tres` per level

This is what ARCHITECTURE.md "Extending" hints at. It's typed and the editor shows every field. But
each copy freezes every default value. When we retune the defaults, which has already happened twice
(`c` from 10 to 16, spit from 13 to 11), 12 to 30 levels keep the old values without any warning.

### Shape B: sparse overrides on top of `default_sim_config.tres` (picked)

A level stores only what it changes. A chapter stores its concept, and the level adds its one
modifier on top. This is the GDD's "one concept per chapter, one modifier per level"
written as data.

```gdscript
# src/core/sim_config.gd (added)
## A copy with `overrides` (property name → value) applied. Never modifies this resource.
func with_overrides(overrides: Dictionary) -> SimConfig
```

```gdscript
# src/core/campaign/level_def.gd
class_name LevelDef
extends Resource
## One campaign level: its rules, opponent, goals and intro card.

## Stable save key, e.g. &"newton_1". Never reuse or rename one that has shipped.
@export var id: StringName
@export var title: String
## Intro card: one real physics fact, one sentence (GDD pillar 4).
@export_multiline var intro: String
## SimConfig property → value, applied after the chapter's overrides.
@export var overrides: Dictionary = {}
@export var ai_profile: AIProfile
@export var points_to_win: int = 5
## Exactly three. Each one needs a win.
@export var star_goals: Array[StarGoal] = []

## Bit i is set if star_goals[i] was met in this finished match.
func stars_earned(sim: GravitySim) -> int
```

```gdscript
# src/core/campaign/star_goal.gd
class_name StarGoal
extends Resource
enum Kind { WIN, MARGIN, MAX_CAPTURES }
@export var kind: Kind = Kind.WIN
## MARGIN: win by at least this many points. MAX_CAPTURES: the player captured at most this many.
@export var amount: int = 0
@export var label: String   # "Win by 3", shown on the result panel and in level select
func is_met(sim: GravitySim) -> bool   # false unless the player won
```

```gdscript
# src/core/campaign/chapter_def.gd
class_name ChapterDef
extends Resource
@export var title: String               # "Newton"
@export_multiline var intro: String     # the chapter's concept, shown before its first level
@export var overrides: Dictionary = {}  # the concept, e.g. {instant_gravity = true, horizons = false}
@export var levels: Array[LevelDef] = []

# src/core/campaign/campaign_def.gd
class_name CampaignDef
extends Resource
@export var chapters: Array[ChapterDef] = []
func chapter_of(level: LevelDef) -> ChapterDef
func next_level(level: LevelDef) -> LevelDef   # null after the last
func levels() -> Array[LevelDef]               # campaign order
```

Data: `config/campaign/campaign.tres` lists `ch1_newton.tres`, `ch2_speed_limit.tres` and
`ch3_horizons.tres`. Each chapter file holds its levels as sub-resources, so one file is one
chapter. A dictionary loses the type checks, so one unit test loads the campaign and checks that
every override key is a real `SimConfig` property of the same type, that ids are unique, and that
each level has three goals.

**Why B:** each level reads as its one modifier, defaults stay in one place, and levels can't fall
behind them. The cost is that the dictionary isn't type-checked in the editor (the test above makes
up for it).

## Decision 2: `c = ∞` and horizons off (*ADR*, CPU/GPU parity)

### Shape A: `c_gravity = INF`

No code change at first sight, but it breaks in three places:
- `SheetMath.wave_height` computes `r - c·age`, which gives `INF·0 = NaN` on the emit tick and
  slips through the range check.
- An `INF` uniform is undefined behaviour in GLSL ES on mobile.
- `MatchRules` treats `0` as "keep", so the meaning of "unset" gets muddy.

### Shape B: explicit flags, and one derived value that every site reads (picked)

```gdscript
# SimConfig (added)
@export_group("Gravity")
## Newton: gravity acts instantly (c → ∞). No delay, and no gravitational waves.
@export var instant_gravity: bool = false
@export_group("Black holes")
## Off: no event horizon, so the comet is never captured (a Newtonian point mass).
@export var horizons: bool = true

## Seconds of delay per unit of distance: 1/c, or 0 when gravity is instant.
func inverse_c() -> float
## The comet is captured inside this distance. 0 when horizons are off.
func capture_radius(mass: float) -> float   # horizon_radius(mass) * capture_factor, or 0
```

Every site changes in the same commit:

| Site | Change |
|---|---|
| `GravitySim.retarded_state` | `age = dist * cfg.inverse_c()` |
| `PlannerAI._evaluate` (inlined copy) | `tr = t - dist * inv_c`; its capture radius is `cfg.capture_radius(mass) * SELF_CAPTURE_MARGIN` |
| `spacetime_grid.gdshader` + `.gd` | uniform `inv_c` replaces `c_gravity` in the retarded solve (waves keep `c`) |
| `GravitySim._step_comet` | captures when the comet is closer than `cfg.capture_radius(hole.mass)` |
| `GravitySim._emit_wave` | does nothing when `instant_gravity` is on |
| `NearPassDetector` | uses `capture_radius`, so there's no near-miss tick when nothing can capture |
| `BlackHoleView` | hides the ghost ring when gravity is instant; hides the disk/photon ring when horizons are off (see question 3) |

There are parity tests for both new flags in the sim and the planner. `just duel` is re-run after
this unit, because the planner's math changes (the results must stay the same with the flags off).

**Why B:** the meaning shows in the level files ("instant gravity, no horizons"), nothing turns
into NaN, and one helper owns each rule, so the sim, the planner and the views can't disagree.

## Decision 3: where progress lives (*ADR*)

### Shape A: a `[progress]` section in `Settings`

That's one file and no new autoload. But ADR 0006 limits `Settings` to the player's choices, and
progress isn't a choice. A "reset settings" action shouldn't wipe stars.

### Shape B: a pure model plus a thin `Progress` autoload (picked)

```gdscript
# src/core/campaign/campaign_progress.gd
class_name CampaignProgress
extends RefCounted
## Best stars per level, as a bitmask of goals ever met. Unlocks are derived, never stored.
func stars(id: StringName) -> int
## ORs in `mask`. Returns true if a new star was added.
func record(id: StringName, mask: int) -> bool
## The first level is always open. After that, a level opens once the previous one (in
## campaign order) has been won.
func is_unlocked(campaign: CampaignDef, level: LevelDef) -> bool
func to_dict() -> Dictionary
static func from_dict(data: Dictionary) -> CampaignProgress
```

```gdscript
# src/autoload/progress.gd (autoload "Progress"): user://progress.cfg, ConfigFile like Settings
var model: CampaignProgress
func load_progress(path: String = PATH) -> void
func save_progress(path: String = PATH) -> void
```

Stars are stored per goal, as the union of every attempt, so a "no capture" win and a "win by 3"
in two separate tries add up to three stars. Ids that are no longer in the campaign are kept
but ignored. The file holds nothing else, so there's no data stored twice.

**Why B:** settings and progress each get one owner, and the unlock rule is a pure function you can
test without a file. The cost is one more autoload (this is the architecture change to approve).

## Decision 4: stars need a capture count

- **Picked:** `GravitySim.captures: PackedInt32Array`, counted in `_swallow` next to `score`.
  That's two lines, it's deterministic, and it travels with the sim the way `score` does. Then
  `StarGoal.is_met(sim)` is a pure check on the finished sim.
- **Alternative:** a `MatchStatsRecorder` that listens to the signals, as `TutorialTracker`
  does. That's one more class and one more thing to wire, just to count something the sim
  already knows.

## Decision 5: strain kick (behind a flag, not used by any M3 level)

```gdscript
# SimConfig, Waves group
## How hard a passing ripple pushes the comet down the ripple's slope. 0 (default): waves are
## only visual.
@export var wave_kick: float = 0.0

# SheetMath
## Slope of the ripples at p (the sum over waves). Central difference of wave_height.
static func wave_slope(p: Vector2, waves: Array[Vector4], now: float, c: float, lifetime: float) -> Vector2
```

- **Where it applies:** in `_step_comet`,
  `velocity += -wave_slope(...) * cfg.wave_kick * dt` for each substep. The push is continuous
  and keeps no per-wave state, so `waves: Array[Vector4]` stays as it is, and the comet moves the
  way the grid shows it (pillar 2).
- **Physics line for the GDD:** a passing wave stretches and squeezes space, and the comet
  rides that strain. This is exaggerated, because real strain moves test masses relative to each
  other.
- **Docs to update:** the "ripples are visual" comments in `SheetMath` and `SimConfig`.
- **Planner:** it ignores waves, which makes it slightly weaker when the kick is on. That's
  written down, not fixed (the kick only becomes gameplay in chapter 5).
- **Tests:**
  - With `wave_kick` = 0, the comet's path is the same as before.
  - With the kick on, a wave passing a still comet changes its velocity, and the push points
    down the slope.

## Decision 6: other gravity wells on the field (requested by the owner, 2026-12-14)

Fixed masses (a planet, a star, a dead black hole) that pull the comet and bend the grid. The
holes steer around them and are not pulled. The comet curves around them, so they are
slingshot obstacles.

**Physics:** a mass that doesn't move has a static field, so its delayed position is its current
one. Finite `c` only matters for moving masses. A Speed-limit level can teach exactly that, because
the planet's dent never lags and the holes' dents do. In M3 wells stay still and have no horizon.
Orbiting wells, which would need a history, and wells that capture are later ideas.

```gdscript
# src/core/gravity_well.gd
class_name GravityWell
extends Resource
## A fixed mass on the field. It pulls the comet and dents the sheet. It never moves, so its
## pull has no delay.
@export var position: Vector2          # (x, z), inside the field
@export var mass: float = 30.0
## Size of the body: drawn at this radius, and used as softening (radius²) so a close pass
## stays finite.
@export var radius: float = 0.4
```

### Shape A: wells as one more `overrides` key

`{"wells": [SubResource(...)]}` uses the mechanism that already exists. But an array of
resources inside an untyped dictionary is awkward to edit and to check.

### Shape B: a typed `LevelDef.wells`, carried at runtime by `SimConfig.wells` (picked)

- `SimConfig.wells: Array[GravityWell] = []`. The sim and the planner already read `cfg`, so no
  constructor changes. Vs AI, versus and the tutorial keep an empty list.
- `LevelDef.wells: Array[GravityWell]`, which the editor checks. `for_level` copies it into the
  config. The data test rejects a `wells` key in `overrides`, so there is one way to set them.

Every site changes together:

| Site | Change |
|---|---|
| `GravitySim.acceleration_at` | adds `pull(p, Vector3(w.position.x, w.position.y, w.mass), g, w.radius²)` per well, with no retarded solve |
| `PlannerAI._evaluate` | the same pull inlined, so the AI plans around wells. Re-bench `just bench planner` (budget 2 ms per tick) |
| `GravitySim.sheet_height` + `SheetMath` | a well dent (same formula as a hole, static) |
| `spacetime_grid.gdshader` + `.gd` | `uniform vec4 wells[MAX_WELLS]` (x, z, mass, radius) + `well_count`. `MAX_WELLS = 4`, enforced by the data test |
| new `src/game/views/well_view.*` | draws each well (a glowing body); built once from `cfg.wells`, read-only |

Level-design rule, checked by the data test: a well sits inside the field, outside both hole
zones, and at least 1.5 units from the serve point (centre), so a serve isn't swallowed by a
dent.

**Tests:**
- A comet passing a well is deflected toward it.
- With an empty list the comet's path is the same as before.
- The sheet at a well is dented (CPU side of the parity).
- The planner pin test still passes with no wells.

## The flow (`src/game`)

```gdscript
# MatchSetup (added)
enum Mode { VS_AI, VERSUS, TUTORIAL, CAMPAIGN }
const CAMPAIGN := preload("res://config/campaign/campaign.tres")
var level: LevelDef   # null unless CAMPAIGN
## Chapter overrides, then level overrides, then points_to_win. Settings.match_rules() is not used.
static func for_level(base: SimConfig, campaign: CampaignDef, level: LevelDef) -> MatchSetup
```

- **Level select:** a new `src/game/menu/campaign_screen.tscn`, built at runtime from
  `CampaignDef` and `Progress`. It has one row per chapter, a button per level showing its stars,
  and locked levels greyed out. The root menu gets a Campaign button, and Back returns to the
  root.
- **Intro card:**
  - Move the card out of `TutorialDirector` into `src/game/ui/fact_card.tscn`
    (`open(title, body, diagram)` and a `closed` signal), so the tutorial and the campaign share one card.
  - At the start of a campaign match, `match.gd` opens it with the chapter intro (first level of
    a chapter only) and then the level intro. The tree stays paused while it's open, as in the
    tutorial.
- **Match over:**
  - `match.gd` computes `level.stars_earned(sim)`, calls `Progress.model.record(...)` and saves.
  - `Hud.show_match_over` gets a campaign variant showing the three goal labels, each lit or not,
    and a Next button if the next level is unlocked.
  - Menu goes to the campaign screen.
- **Tests:**
  - `stars_earned` on staged sims
  - `record` / `is_unlocked` / dictionary round-trip
  - `for_level` ignores the physics lab
  - the campaign data test
  - a smoke boot of the campaign screen.

## Draft content: 12 levels (4 per chapter)

| Level | Modifier on top of the chapter | Wells (x, z · mass) | AI | Goals 2 and 3 |
|---|---|---|---|---|
| **Ch 1 Newton** | `instant_gravity`, `horizons = false`, `g_constant` 3, `max_speed` 10 | | | |
| 1.1 First orbit | none | | easy | win by 2 · win by 3 |
| 1.2 Narrow tube | `half_width` 4.5 | | easy | win by 3 · win to 0 |
| 1.3 A moon | none | (2.5, 0) · 15 | normal | win by 2 · win by 3 |
| 1.4 Newton's duel | none | | normal | win by 3 · win to 0 |
| **Ch 2 Speed limit** | `horizons = false`, `g_constant` 3, `max_speed` 10 | | | |
| 2.1 Barely late | `c_gravity` 30 | | easy | win by 2 · win by 3 |
| 2.2 Ghost rings | `c_gravity` 16 (default) | | normal | win by 2 · win by 3 |
| 2.3 Still planet | `c_gravity` 12 | (-2.8, 0.8) · 15 | normal | win by 3 · win to 0 |
| 2.4 Slow light | `c_gravity` 10 | | hard | win by 2 · win by 3 |
| **Ch 3 Horizons** | none (the full game) | | | |
| 3.1 Big appetite | `horizon_per_mass` 0.013 | | easy | win by 3 · no captures |
| 3.2 The disk | none | | normal | win by 3 · no captures |
| 3.3 Binary field | none | (-3, 0) · 25 and (3, 0) · 25 | normal | win by 3 · at most 2 captures |
| 3.4 Event horizon | none | | hard | win by 3 · no captures |

"Win to 0" is `MARGIN` with `amount = points_to_win`. Goal 1 is always "win". The GDD's "win
without capturing" only makes sense from chapter 3 on, because in chapters 1 and 2 it's free.

## Order of work (each unit ends with `just check` green)

1. **`SimConfig.with_overrides`, `LevelDef`, `ChapterDef`, `CampaignDef`, `StarGoal`,
   `MatchSetup.for_level`.**
   - Data test, `for_level` test.
   - One placeholder level, played from a debug entry.
2. **`instant_gravity` + `horizons` across every site in the table.**
   - Parity tests.
   - `just duel hard normal 20` and `just duel normal easy 20` still match M2.
   - `just screenshot` of a Newton level.
   - ADR 0008.
3. **Capture count, star evaluation, the fact card moved out, intro and result panels, the
   campaign screen, the 12 levels.** Screenshots. GDD §6 updated. ADR 0007.
4. **`CampaignProgress` + `Progress` autoload + unlocks in the campaign screen.**
5. **Gravity wells.**
   - `GravityWell`, sim + planner + sheet + shader, `WellView`.
   - Tests, `just bench planner`, `just screenshot` of 1.3.
   - Levels 1.3, 2.3 and 3.3 use wells. Until this unit lands they play without them.
   - GDD line (static field: no delay).
6. **The `wave_kick` strain kick** (independent of 1 to 5). GDD §5.5 line.

## Questions for the owner (answered 2026-12-14, see Status)

1. Are you OK with the new `Progress` autoload (decision 3)? It's an architecture change.
2. Content: is 4 levels per chapter and the table above (numbers, AI tiers, goals) the right
   start for a playtest?
3. In chapters 1 and 2 (`horizons = false`), should the hole still look like a black hole (core,
   photon ring, disk)? The other option is to draw a plain glowing mass, which matches "Newtonian
   point mass" but needs a new visual.
4. Should the intro card in campaign levels show a diagram? M3 would ship text only, with the
   diagram hidden. Diagrams per level would follow the M2 `FactDiagram` work.

5. Wells (decision 6): in M3 they stay still and have no horizon, so the comet slingshots past but
   is never captured. Should a well that captures the comet (re-serve, no point) or an orbiting well
   come in M3, or later?
6. Should wells also get a roadmap line of their own under M3?

## Accepted deviations

(none yet)

## Proposed deviations (not yet accepted)

The owner decides which of these become accepted. Listed by the step they belong to.

- Step 1 has no debug menu entry. It ships the real level 3.2 ("The disk") instead of a
  placeholder, and a test plays it as a match (`test_a_level_plays_as_a_match`). The menu entry
  arrives with the campaign screen in step 3.
- Step 1 moves override validation into core: `SimConfig.override_errors(overrides)` (unknown key,
  wrong type, `wells`) instead of a checker inside the data test, and `with_overrides` skips and
  `push_error`s a bad key.
- Step 2 adds `BlackHoleView.setup(cfg)`, called from `match.gd`, so the view reads the flags
  once. It also adds `--set=name=value` to `tests/capture/capture.gd` for screenshots of other
  configs.
- Step 2 gives a hole without a horizon a body: `SimConfig.body_radius` (0.25) and
  `SimConfig.hole_softening()`, and caps the comet's energy instead of its speed
  (`SimConfig.caps_energy()`, `speed_cap()`), all read by the sim and the planner. A point mass
  trapped the comet in the owner's playtest (the speed cap drains its energy on every deep pass). A
  wide body (0.5) freed it but made fast comets impossible to bend back (second playtest). The owner
  chose realistic flybys, tuned easier. Chapters 1 and 2 set `g_constant` 3 and `max_speed` 10, and
  their wells weigh 15 instead of 30. The energy cap is tied to `horizons` rather than a separate
  switch, so the trapping combination can't be configured, and holes without a horizon are drawn at
  their usual size again (the 0.25 body would be a speck). The sketch said "Newtonian point mass".
  With no horizon the capture radius is 0, so the near-miss haptic tick never fires in Newton and
  Speed-limit levels.
- Step 3 is split in two, with progress in between, so the campaign screen gets real stars and
  unlocks the first time it is built:
  - **3a:** capture count, star evaluation and the 12 levels (core and data).
  - **4:** progress.
  - **3b:** fact card, intro and result panels, campaign screen, and a hint without capture
    wording in levels with no horizons.
- Step 3b adds `MatchDirector`, with `TutorialDirector` and a new `CampaignDirector` on it. The
  campaign's intro cards, star recording and Next live in `CampaignDirector` rather than in
  `match.gd`, and `MatchSetup.exit_scene()` says where Menu goes.
- Step 3b draws the stars (`StarRow`) instead of typing the ★ and ☆ glyphs, which the default
  font lacks on some platforms (web).
- Step 3b makes Android back on the campaign and settings screens return to the menu. They turn
  `quit_on_go_back` off while open, as the pause menu does. The main menu's sub pages had the same
  bug.
- Step 4: `Progress` refuses to save over a file it could not read, and `save_progress` reports a
  failed write. `capture.gd` redirects it to a scratch file.
- Step 5 moves the 2.3 "Still planet" well from (0, -2.5) to (-2.8, 0.8), because z = -2.5 is inside
  the opponent's zone (-8.6..-1.5), which the placement rule forbids. It also adds `SheetMath.dent`,
  the one dent formula that holes and wells share, and the data test rejects a `wells` override key.
- Step 5 adds `SimConfig.well_data()` (one packed form for the planner and the grid) and a
  `PlannerAI.probe` test hook, which `tests/unit/test_planner_parity.gd` uses to check the
  planner's inlined gravity against the sim's.
