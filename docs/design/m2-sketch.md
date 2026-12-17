# M2 design sketch: modes and onboarding

Status: **accepted by the owner, 2026-12-14** (shape A, `request_serve`, `c` 10 to 30, offset away
from the thumb). Covers the four M2 roadmap items:
tutorial, local versus, match settings, settings screen. Once accepted, the match-setup choice
becomes ADR 0006. Accepted deviations made during implementation are recorded at the bottom,
with who accepted them.

## The decision the rest depends on

Every M2 item changes *what match gets played*, meaning the mode (vs AI, versus or tutorial), which
holes are human, the points to win and `c`. Today `match.gd` reads `Settings.ai_profile()` in
`_ready` and `preload`s one shared `SimConfig`. Restart is `reload_current_scene()`.

### Shape A: an injected `MatchSetup` (picked)

The menu builds a value object and hands it to the match. The match owns it for its lifetime, and a
restart relaunches with the same object.

```gdscript
# src/game/match/match_setup.gd
class_name MatchSetup
extends RefCounted
## What match to play. Built by the menu, owned by the match scene.

enum Mode { VS_AI, VERSUS, TUTORIAL }

var mode: Mode
var config: SimConfig          ## Already duplicated and overridden: safe to keep.
var ai_profile: AIProfile      ## null unless mode == VS_AI.
var tutorial: TutorialDef      ## null unless mode == TUTORIAL.

## Hole indices driven by a person (drives PlayerControls, HUD labels, haptics).
func human_holes() -> PackedInt32Array

static func vs_ai(base: SimConfig, rules: MatchRules, profile: AIProfile) -> MatchSetup
static func versus(base: SimConfig, rules: MatchRules) -> MatchSetup
static func tutorial(base: SimConfig, def: TutorialDef) -> MatchSetup
## What `just run match.tscn` and the smoke boot get: vs AI from current Settings.
static func from_settings() -> MatchSetup
```

```gdscript
# match.gd
var setup: MatchSetup   # set before add to tree; null → MatchSetup.from_settings()

static func launch(tree: SceneTree, setup: MatchSetup) -> void:
	var m := MATCH_SCENE.instantiate()
	m.setup = setup
	tree.change_scene_to_node(m)    # present in the 4.8 binary (checked)

func _restart() -> void:
	launch(get_tree(), setup)        # replaces reload_current_scene(), which would drop setup
```

### Shape B: setup lives in an autoload

`Settings` (or a new `Session` autoload) holds "the next match". `match.gd` reads it in `_ready`,
and a restart keeps using `reload_current_scene()`.

### Why A

- **One owner.** In B the setup is global mutable state that the menu writes and the match reads
  later. A test, the smoke boot or `just run match.tscn` sees whatever the last writer left. In A
  the match holds the only reference.
- **Settings stays prefs only.** Persisted player choices (difficulty, volume, points, `c`) stay in
  `Settings`. The temporary "this match" never goes there.
- **M3 fits.** A `LevelDef` becomes one more `MatchSetup` factory, no new global.
- **Cost:** restart must relaunch (one line), and the menu calls `Match.launch` instead of
  `change_scene_to_file`. Both are one call site each.

## Per-item shapes

### 1. Match settings (points to win, `c` slider behind a "physics lab" toggle)

- `MatchRules` (`src/core/match_rules.gd`, RefCounted): `points_to_win: int`, `c_gravity: float`
  (`0` = config default). One method, pure and tested: `apply_to(base: SimConfig) -> SimConfig`
  returns `base.duplicate()` with overrides and with `history_seconds` raised to cover the farthest
  delay (field diagonal / c + margin). Never mutate the preloaded `.tres`, because it is a shared
  cached Resource.
- Slider range lives in a Resource (`config/match_options.tres`: `c_min`, `c_max`,
  `points_choices`), not in the menu script.
- `Settings` persists `points_to_win`, `physics_lab` and `c_gravity`. With the lab off, `c` is the
  config default regardless of the stored slider value.
- **Open:** the retarded solve needs `c` above hole speed (player 8). With the current 3
  iterations that makes the default (`10`) the practical floor, so the slider can only make
  gravity *faster*, which is the less fun direction. Options: (a) range 10 to 30 only;
  (b) allow ~6 to 30 and raise `retarded_iterations` when `c` is low (CPU and shader both loop on
  it; needs a convergence test and a bench). Default if no answer: (a), with (b) as a follow-up.

### 2. Settings screen (haptics, volume, left-handed offset)

- New scene `src/game/settings/settings_screen.tscn`, reachable from the main menu (and the pause
  menu, later if wanted). The haptics toggle moves there from the main menu.
- `Settings` gains `master_volume: float` (0 to 1) and `left_handed: bool`, stored with defaults so
  old `settings.cfg` files still load. `Settings.apply_audio()` sets the Master bus volume and is
  called on load and on change. Nothing is set per scene.
- Left-handed: `PlayerControl` gets a touch offset `Vector2(x, z)` instead of `touch_offset_z`. The
  x part mirrors with handedness so the hole sits on the side away from the thumb. **Assumption to
  confirm:** right-handed = small offset to the left, left-handed = to the right.

### 3. Local versus

- Fairness needs no sim change. `MatchRules.mirrored(cfg)` sets, on the duplicated config,
  `ai_speed = player_speed`, `ai_zone` = mirrored `player_zone`, `ai_start_z = -player_start_z`. Today hole 1
  gets `ai_speed` 7 and a 7.1-wide `ai_zone`. Tested: "in versus both holes have the same top speed
  and zone depth". The versus path never calls `PlannerAI.attach`.
- `PlayerControl` stays one class, and each instance is configured with:
  - `hole_index`
  - `actions: ControlActions` (Resource: left/right/up/down/spit action names).
    `config/controls/solo.tres` = current actions (WASD + arrows, Space);
    `bottom.tres` = arrows + Enter; `top.tres` = WASD + Space. `InputActions` registers the
    new `p1_*`/`p2_*` actions.
  - `touch_region: Rect2` in normalised screen space (solo: whole screen; versus: bottom/top half).
    A finger is claimed on touch-down inside the region. Drags and lifts of unclaimed fingers are
    ignored (extends today's `_fingers_down`).
  - The z offset sign comes from `GravitySim.attack_dir(hole_index)`, so the top player's hole
    also sits away from their thumb. No extra setting.
- `match.gd` creates one `PlayerControl` per human hole and one `PlannerAI` per AI hole
  (`Array[PlayerControl]`, `Array[PlannerAI]`). The `input`/`ai` perf timings stay as they are. The
  `PlayerControl` node leaves `match.tscn`, and the match adds the controls in code.
- Views take `human_holes`/names instead of assuming hole 1 is the AI:
  `Hud.setup(names: PackedStringArray)` ("YOU"/"AI" or "P1"/"P2"), toasts and the result text use them.
  `GameHaptics.setup(felt_by: PackedInt32Array)`. In versus both holes count as "own" and goals use
  `goal_for` (one shared phone). Near-pass detector per human hole.

### 4. Tutorial (steer, sling, spit, with fact cards)

- `TutorialDef` Resource (`config/tutorial/tutorial.tres`): ordered `TutorialStep`s, each with
  `kind` (STEER / SLING / SPIT), instruction text, fact-card title and body, and thresholds
  (steer distance, sling turn angle and radius). No literals in logic.
- `TutorialTracker` (`src/core/tutorial/tutorial_tracker.gd`, pure RefCounted):
  `update(sim) -> bool` (true when the current step just completed), `step_index`, `is_done()`. It listens to
  `sim.spat` and otherwise reads positions. Tests drive a real `GravitySim`:
  - steer completes after the hole moves the threshold distance;
  - sling completes when the comet's heading turns by the threshold near your hole and it was not
    swallowed (a swallow does not count);
  - spit completes on `spat(PLAYER)`.
- `TutorialDirector` node (game side, added by `match.gd` in TUTORIAL mode): calls the tracker
  each physics tick, shows the instruction line on the HUD, and on completion pauses the tree
  and shows a fact card (process_mode ALWAYS, tap to continue), like `PauseMenu`.
- The opponent is parked and has no planner (no controller writes its target). Score hidden, high
  `points_to_win`.
- **Open, touches an architecture rule:** steps 2 and 3 need the comet to come *to* the
  player, but serves go toward whoever conceded, and in step 1 the comet is already flying.
  Proposal: `SimConfig.auto_serve: bool` (default true) plus
  `GravitySim.request_serve(toward: int)`, valid only while the comet is waiting, so the director serves at the start of steps 2
  and 3. That extends the controller contract ("controllers write `target`, call
  `request_spit()`") with one more request, so it needs the owner's OK. Also moves the
  hard-coded first-serve delay (`0.8` in `GravitySim._init`) into `SimConfig`.
  Fallback without the change: let the comet run, tutorial waits until it comes near.

## Menu flow

Main menu: **Play vs AI** (difficulty), **Local versus**, **Tutorial**, **Match settings** (points,
lab toggle + `c`), **Settings**. Each start button calls
`Match.launch(get_tree(), MatchSetup.<factory>(...))`. The first launch could offer the tutorial, but that is not in scope
unless asked.

## Order (each step ends `just check` green, one commit each)

1. `MatchSetup` + `MatchRules` + launch/restart plumbing; match settings UI. (ADR 0006.)
2. Settings screen: volume, handedness, haptics moved.
3. Local versus: symmetric holes, `ControlActions`, touch regions, view labels, haptics.
4. Tutorial: `request_serve` (if accepted), tracker + tests, director, fact cards.

Docs per step: GDD (modes table, controls, a physics line for the `c` lab and the tutorial
cards), ARCHITECTURE (layer diagram, `MatchSetup`, autoload line), roadmap boxes.

## Decisions (owner, 2026-12-14)

- Shape A (injected `MatchSetup`) approved. Record it as ADR 0006.
- `SimConfig.auto_serve` + `GravitySim.request_serve(toward)` approved (this extends the controller
  contract, so document it in AGENTS.md and ARCHITECTURE.md with ADR 0006).
- The `c` slider range is 10 to 30. A lower range (more retarded iterations) is a follow-up.
- Left-handed offset: right-handed = hole slightly left of the finger, left-handed = right.

## Accepted deviations

Accepted by the owner (toebsen) on 2026-12-14.

- `MatchSetup.tutorial(base, def)` is named `MatchSetup.for_tutorial(base, def)`, because a static
  function cannot share a name with the `tutorial` member variable.
- `MatchSetup.Mode` gained `VERSUS` and `TUTORIAL` in the commits that use them, not up front.
- `MatchRules` has no `history_seconds` adjustment. A test checks instead that the slowest `c`
  in `config/match_options.tres` keeps the field diagonal / `c` below `history_seconds`.
  `MatchRules.mirrored(base)` is a static function next to `apply_to`, as sketched.
- `Match` is `class_name Match`; its `sim_config` / `ai_profile_override` exports are gone.
- In versus, both players use the saved left-handed setting. The top player's touch offset is the
  bottom player's turned by 180 degrees, so "away from the thumb" holds for both.
- `PlayerControl` ignores drags from fingers it did not claim (the sketch only said so for
  lifts). A finger that went down outside its region, or on a button, never steers.
- Tutorial: the fact-card dismiss is a Continue button (Done on the last card), not tap-anywhere.
  The last card's button returns to the menu.
- Tutorial: the comet does not fly during step 1 (`auto_serve` is off and step 1 asks for no
  serve), so the steer lesson cannot end in a goal. The sketch had it already flying.
- Tutorial: `SimConfig.first_serve_delay` and `auto_serve` as proposed. `request_serve` is also
  refused while the serve delay has not elapsed, and `Comet.respawn_timer` now stops at 0.
- Tutorial: goals show no toast and the score is hidden. The auto-spit after 2.5 s counts as
  the player's spit (`spat(PLAYER)`), as sketched.
- The haptics node got `setup(felt_by)` as sketched. Its default is the player's hole alone, so
  `game_haptics.tscn` works unconfigured.
