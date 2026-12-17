# M4 design sketch: polish and release (first slice)

Status: **accepted by the owner, 2026-12-16**, as drafted, including the 9-anomaly starting pool. Covers four of the six M4 roadmap items: the Licenses
screen, the colour-blind palette (the accessibility part of the iOS/store line), visual polish, and
the daily anomaly mode. Left for later: macOS/Linux/iOS exports on real machines (need a Mac), store
assets and the privacy policy (owner's copy and accounts), and the metrics hookup (needs a backend
choice). Once accepted, decision 4 becomes ADR 0009 (daily anomaly). Accepted deviations made during
implementation go at the bottom, with who accepted them.

Build order, one commit (or PR) per item, each ending with `just check` green:
1. Licenses screen (blocks any store release).
2. Palette (one owner for every game colour, then the colour-safe option).
3. Visual polish (disk shader, lensing hint, shake on waves + reduce-motion toggle).
4. Daily anomaly.

Palette comes before polish so the new disk shader reads its colours from the palette.

## What the roadmap leaves unsaid

- **`CREDITS.md` is not in any export.** Every preset has an empty `include_filter`, so Godot ships
  only resources. A runtime read of `res://CREDITS.md` passes `just check` and is empty on the
  phone.
- **The GDD's anomaly example breaks the sim.** `c = 6` is below the hole speed (8) and
  `MatchOptions.c_min` (10), and the field diagonal / 6 ≈ 3.7 s is longer than `history_seconds`
  (3.5). "Triple mass" gives a base mass of 120, above `max_mass` (110). Random values per day
  would hit cases like these, so the modifiers have to be checked data.
- **Shaking the camera moves the controls.** `PlayerControl` maps a touch through
  `FieldCamera.screen_to_field`. A shaken camera would move the hole's target, which means a view
  would write to the sim through input.
- **The colour problem is not orange vs cyan.** Measured with the Machado 2009 CVD matrices
  (severity 1, CIE76 ΔE; script in the PR): player vs opponent is ≥ 81 under protan, deutan and
  tritan. The weak pairs are the **player's orange vs the grid's deep-well gold** (ΔE 21 protan,
  19 deutan, 39 even with normal vision), drawn exactly where the player's hole sits, and the
  **comet's pale green vs the opponent's cyan** (22 tritan, 43 normal).
- **Game colours have no single owner.** The hole colours live in `match.gd` constants, `match.tscn`
  overrides, the `BlackHoleView` default, `campaign_screen.gd`, `match_settings.gd`; the grid's in
  shader uniforms; the comet's in `CometView` exports. A toggle would miss some of them.
- **No screen-texture shaders.** The renderer is Mobile and the web export falls back to
  Compatibility; a lensing effect that reads the screen costs a full-screen copy per frame on the
  A52s. Lensing has to be drawn in world space.

## Decision 1: where the game's credits text lives

### Shape A: add `CREDITS.md` to every preset's `include_filter`, read it at runtime

The text exists only once. But it changes export settings (ask first, per CLAUDE.md), the in-game
screen shows Markdown syntax, and a preset added later ships without it and nobody is warned.

### Shape B: credits as data in the game, a test keeps them in step with `CREDITS.md` (picked)

```gdscript
# src/game/menu/license_text.gd
class_name LicenseText
extends RefCounted
## The text of the Licenses screen: this game's credits, then Godot's notice, then every
## component Godot bundles with its license.

## This game's own credits. `test_licenses` checks every component that CREDITS.md lists under
## "Shipped with the game" appears here.
const GAME_CREDITS := "…"

## BBCode for a RichTextLabel: credits, `Engine.get_license_text()`, then
## `Engine.get_copyright_info()` grouped by component, each followed by its license from
## `Engine.get_license_info()`.
static func build() -> String
```

The screen is `src/game/menu/licenses_screen.tscn`: one `RichTextLabel` (it scrolls and only lays
out what is visible, so the ~100 KB of license text is fine) and Back. It opens from a **Licenses**
button at the bottom of the Settings screen, so the root menu stays at its four buttons (five
after decision 4). Tests: the text contains `Engine.get_license_text()`, every component name from
`get_copyright_info()`, and every CREDITS.md component. "Every export shows it" is checked by
opening it on the Android debug APK and the web build.

## Decision 2: one owner for the game's colours

### Shape A: a Settings flag that each colour user checks

Each of the seven places picks between two hard-coded colours. Seven copies of the same `if`, and a
new view has to know about the flag.

### Shape B: a `Palette` resource, picked in Settings, passed down through `setup()` (picked)

```gdscript
# src/game/views/palette.gd
class_name Palette
extends Resource
## Every colour the game uses to tell things apart. Instances: config/palettes/standard.tres and
## colour_safe.tres. Views get it in setup(); menus read Settings.palette().

@export var player: Color          # hole disk, goal line, ghost, aim
@export var opponent: Color
@export var player_text: Color     # toasts, HUD, menu highlight
@export var opponent_text: Color
@export var comet_coma: Color
@export var comet_tail: Color
@export var grid_low: Color
@export var grid_mid: Color
@export var grid_high: Color       # deepest part of a well
@export var star_filled: Color
```

- `Settings.colour_safe: bool` (saved under `[accessibility]`), `Settings.palette() -> Palette`.
- `match.gd` loses the constants from `PLAYER_COLOR` to `OPPONENT_TOAST`, and `match.tscn` loses the
  `color =` overrides. `BlackHoleView.setup(cfg, color)`, `CometView.setup(palette)`,
  `SpacetimeGrid.setup(sim, palette)`, `ArenaLines.setup(cfg, palette)`. Menus read
  `Settings.palette().player_text`.
- **Standard** keeps today's values exactly (the screenshot must not change).
- **Colour-safe** keeps orange vs blue (already safe) and fixes the two weak pairs. The grid's deep
  end goes from gold to a pale violet-white, and the comet's coma from pale green to white-pink
  (exact values picked with the script, then checked in a screenshot).
- `tests/unit/test_palette.gd` ports the CVD simulation (test-only code) and asserts that in the
  colour-safe palette every pair that has to be told apart (player, opponent, comet, grid_high) has
  ΔE ≥ 40 under protan, deutan and tritan. That turns "colour-blind safe" into a check that fails.
- GDD §8 gets a line, and the Settings screen gets the toggle.

## Decision 3: screen shake on waves

### Shape A: shake a rig that holds the field views, not the camera

The input camera stays still, so touches are unaffected. But `BlackHoleView`'s ghost and aim line
and `CometView`'s tail are `top_level` and would not shake with the rig, and the grid shader
assumes model space is world space.

### Shape B: `FieldCamera` shakes its view offset, `screen_to_field` ignores the shake (picked)

```gdscript
# src/game/views/field_camera.gd (added)
## Off: no shake at all (the Settings "Screen shake" toggle, for players sensitive to motion).
var shake_enabled: bool = true
## Each frame: finds the waves whose front passed `listener` since the last frame and adds a
## shake ∝ their amplitude at that distance. Decays on its own. Reads sim state only.
func update_from(sim: GravitySim, listener: Vector2, delta: float) -> void
```

The shake is `h_offset` / `v_offset` (a lateral shift of the projection), so `fit()` keeps owning
`position`. `screen_to_field` subtracts the offset from the ray origin, and a unit test pins it:
the same screen point maps to the same field point with and without shake.

The physics: a gravitational wave is felt when it **arrives**, not when it is emitted. The shake
starts when the wave front (moving at `c_gravity`) passes the player's hole, with the strain falling
off with distance as in `SheetMath`. A capture at the far end reaches you about a second later. This
is the LIGO picture and goes into GDD §5 as one line. In local versus the listener is P1's hole.
Tunables (`shake_strength`, `shake_decay`) are `@export`s on `FieldCamera`, because they tune the
view and are not sim rules.

## Decision 4: daily anomaly (*ADR 0009*)

### Shape A: a new `AnomalyDef` type with random modifiers per day

This gives the most variety per day, but every combination is unplayed and unchecked. The `c = 6`
problem above turns up at random. And it would need its own intro card, rules, star goals and setup
path, all of which `LevelDef` already has.

### Shape B: a curated list of `LevelDef`s, the UTC day picks one (picked)

```gdscript
# src/core/campaign/daily_def.gd
class_name DailyDef
extends Resource
## The daily anomaly pool. Instance: config/daily/daily.tres. Each entry is an ordinary LevelDef:
## its overrides are the anomaly, its intro the physics fact behind it, its goals the stars.

@export var anomalies: Array[LevelDef] = []

## The anomaly for UTC day `day` (days since 1970-01-01). Walks the pool in a shuffled order that
## changes every cycle, so a day never repeats the day before and every anomaly comes once per
## cycle. Pure: uses a RandomNumberGenerator seeded with the cycle number, not String.hash().
func for_day(day: int) -> LevelDef
```

- `MatchSetup.Mode.DAILY`, `MatchSetup.daily(base, def, day)`: the level's overrides on the
  default config (no chapter), its points and wells, and `config.rng_seed = day + 1` so every
  player gets the same serves that day and scores compare. `for_level` and `daily` share one private
  helper for the level part.
- `DailyDirector` (a `MatchDirector`, about 30 lines): the anomaly's intro card, then on match over
  the stars, kept in `Progress` as the best mask per day, and the result panel with Retry and no
  Next. The game layer computes the day: `int(Time.get_unix_time_from_system()) / 86400`. UTC, so
  it is the same anomaly everywhere; a match started before midnight keeps its day.
- `Progress` gets a `[daily]` section (`"<day>" = mask`) in the same `progress.cfg`, so the
  unreadable-file and `.bak` handling covers it. A `DailyProgress` model next to
  `CampaignProgress`, or one more dictionary on it: decided at implementation by which keeps
  `Progress` simplest.
- Root menu: **Daily anomaly** between Campaign and Tutorial, showing today's title and its stars.
- Checks for every anomaly, reusing the campaign data tests: `override_errors` empty, finite `c`
  fast enough for `history_seconds` and above the hole speeds, base mass below max mass, a win goal
  first; plus a short headless AI-vs-AI run where the comet keeps coming back and no `ERROR:` line.
- Every anomaly gets its physics line in GDD §6.

Starting pool (to be tuned in playtest; each is one modifier, the GDD's "one concept" rule):

| Anomaly | Overrides | Real idea |
|---|---|---|
| Slow light | `c_gravity` 10 | gravity travels slower, so every pull arrives later |
| Fast light | `c_gravity` 30 | close to Newton, with little delay |
| Heavyweights | `base_mass` 60, `max_mass` 140 | heavier holes pull harder and move slower |
| Featherweights | `base_mass` 25 | light holes are quick, but the comet barely bends |
| Strong coupling | `g_constant` ×2 | a universe with a larger G |
| Wave storm | `wave_kick` > 0 | gravitational waves push matter (strain) |
| Hungry holes | `capture_factor` larger | a wider capture zone around the horizon |
| Binary wells | two `wells` | a fixed binary in the middle of the field |
| Newton's day | `instant_gravity` on | infinite `c`, so no delay and no waves |

## Lensing and the disk (no decision needed, only the approach)

- **Accretion disk shader** (`src/game/views/accretion_disk.gdshader`, on the existing disk torus):
  hotter and whiter towards the inner edge (temperature ∝ r^-3/4 of a thin disk), spiral streaks,
  and **Doppler beaming**, which makes the side moving towards the camera brighter. Colour from the
  palette. Hidden with `horizons` off, as now.
- **Lensing hint:** a vertex shader on the `Starfield` points pushes each star away from the holes'
  on-screen positions by α ∝ M / b (b = the star's screen distance from the hole) and brightens
  stars near the Einstein radius. Background light bends round the hole, and nothing is copied from
  the screen. If the screenshot shows too few stars behind the holes to read as lensing, add a faint
  Einstein ring on the hole instead, and record it below as a deviation.
- Check: `just screenshot` for each, and the phone's perf overlay (frame time must stay at the
  current 10 to 12 ms on the A52s).

## Roadmap after this slice

Tick "Visual polish", "Daily anomaly mode" and "In-game Licenses screen". The
"iOS export, store assets, privacy policy, accessibility" line stays open with a note that the
colour-safe palette and reduce-motion toggle are done.

## Accepted deviations

- **Einstein ring instead of starfield lensing (not yet accepted).** The sketch plans a lensing
  shader on the `Starfield` and allows a faint Einstein ring on the hole when too few stars sit
  behind the holes. `just screenshot` shows that none do. The starfield keeps its stars at
  `y = |r·u| - 25` above the plane, which the 60° camera never looks at in portrait, so no star is
  visible and a lensing shader on them does nothing. The starfield lensing shader was dropped; the
  hole view draws a soft, faint Einstein ring glow instead (`einstein_ring.gdshader`), made to fade
  out on both sides so it does not read as a boundary. Moving the stars into view is a separate look
  change and is not done here.
