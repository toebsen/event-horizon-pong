# Architecture

## Layers

```
┌──────────────────────────── src/game (Nodes, scenes) ────────────────────────────┐
│  menu/main_menu.tscn ──MatchSetup──► match/match.tscn                            │
│                            │                                                      │
│   PlayerControl ──writes target / spit──┐        ┌──reads state── views/*        │
│   (touch, mouse, keys)                  ▼        │   SpacetimeGrid (GPU shader)   │
│                                  ┌─────────────┐ │   BlackHoleView ×2, CometView  │
│   PlannerAI (src/core/ai) ─────► │ GravitySim  │─┘   FieldCamera, ArenaLines      │
│                                  │ (src/core)  │──signals──► match.gd ─► Hud      │
│                                  └─────────────┘                  └──► Events     │
└───────────────────────────────────────────────────────────────────────────────────┘
autoload: Events (signal bus) · Settings (difficulty, haptics, volume, handedness, colour-blind safe palette, screen shake, match rules, input actions) · Progress (best stars per level, unlocks derived) · MenuMusic (the looping menu theme)
```

### `src/core/`: simulation (pure GDScript)

| File | Responsibility |
|---|---|
| `sim_config.gd` | `SimConfig` Resource: every tunable number. Default: `config/default_sim_config.tres`. Helpers own the rules that flags change: `inverse_c()`, `capture_radius(mass)`, `hole_softening()` (`body_radius²` without horizons), `caps_energy()` / `speed_cap(depth)` (an energy cap without horizons), `well_data()`. `with_overrides` applies sparse overrides to a copy. `override_errors` says what is wrong with a set of them (unknown key, wrong type, `wells`). |
| `hole_history.gd` | Fixed-step ring buffer of (x, z, mass). O(1) lookup of "state `age` seconds ago". |
| `black_hole.gd` | Paddle state + steering (`steer()` is static and shared with the AI's look-ahead). |
| `comet.gd` | Ball state machine: `FREE`, `HELD`, `RESPAWNING`. |
| `gravity_sim.gd` | The match: retarded gravity, substepped comet integration, horizons, swallow/spit, goals, waves, signals. |
| `sheet_math.gd` | "Rubber sheet" formulas shared with the shader: the dent of a mass (holes and wells), the ripple height, `wave_slope` (its gradient by central difference) and `wave_arrivals` (the amplitude of the wave fronts that passed a point in a time interval, used for the camera shake) and `wave_strain` (the `Basis` by which arrived waves distort a body, used by the hole, comet and well views, not by the grid shader; holes pass `GravitySim.waves_hitting(hole)`, which leaves out the waves they sent). Mostly visual, but the comet reads `wave_slope` when `SimConfig.wave_kick` > 0 (default 0), so it follows `wave_height` automatically. The CPU copy (`SheetMath` + `GravitySim.sheet_height`) and `spacetime_grid.gdshader` change together, wells included. |
| `gravity_well.gd` | `GravityWell` Resource: a fixed mass (position, mass, radius). Set per level in `LevelDef.wells`. `MatchSetup.for_level` copies them into `SimConfig.wells`, read-only at runtime. Their field is static, so `GravitySim.acceleration_at` adds their pull with no retarded solve, and `PlannerAI` inlines the same pull on `SimConfig.well_data()` (x, z, mass, radius²), which the grid upload shares. At most `SpacetimeGrid.MAX_WELLS` (4) per level, checked by `tests/unit/test_campaign.gd` together with the field, hole-zone and serve-point rules. |
| `tutorial/tutorial_def.gd`, `tutorial_step.gd` | `TutorialDef` / `TutorialStep` Resources: the lessons (kind, instruction, fact card, thresholds). Instance: `config/tutorial/tutorial.tres`. |
| `tutorial/tutorial_tracker.gd` | `TutorialTracker`: reads the sim and says when the current lesson is done (steer distance, sling turn near your hole without a swallow, your spit). Holds no reference to the sim. |
| `match_rules.gd` | `MatchRules`: the player's per-match overrides (points to win, `c`). `apply_to(base)` returns a modified copy, never the shared config. `mirrored(base)` gives the opponent the player's speed, zone and start for local versus. |
| `campaign/campaign_def.gd`, `chapter_def.gd`, `level_def.gd`, `star_goal.gd` | The campaign as Resources (`config/campaign/campaign.tres`, one `.tres` per chapter holding its levels). A chapter's `overrides` (its physics concept) and then a level's (its one modifier) are sparse `SimConfig` changes applied by `SimConfig.with_overrides`, so levels follow the tuned defaults. `LevelDef.id` is the stable save key. `GravitySim.captures` counts swallows per hole. `StarGoal.is_met` and `LevelDef.stars_earned(sim)` (bit i = goal i met) read the finished sim. `tests/unit/test_campaign.gd` checks every override key and type, the goals and the physics limits of all 12 levels. Design: `docs/design/m3-sketch.md`. |
| `match_options.gd` | `MatchOptions` Resource: choices the match settings screen offers (`config/match_options.tres`). |
| `ai/ai_profile.gd` | `AIProfile` Resource: difficulty knobs. Instances in `config/ai/`. |
| `ai/planner_ai.gd` | Model-predictive opponent (simulates candidate moves with the same physics, inlined for speed). Its `probe` flag records the acceleration its model applies along a plan. `tests/unit/test_planner_parity.gd` checks that against `GravitySim.acceleration_at` for every instant/horizons combination, with wells. |

### `src/game/`: presentation and input

| Path | Responsibility |
|---|---|
| `match/match.gd/.tscn` | Puts a match together, runs its fixed-step loop and connects its signals. `Match.launch(tree, setup)` starts one. Restart relaunches with the same setup. For the tutorial and campaign modes it adds the matching `MatchDirector` (one place picks it by mode) and wires the same signals for both. |
| `campaign/star_record.gd` · `autoload/progress.gd` | `StarRecord`: best stars per id (OR of every attempt's `stars_earned` mask). `CampaignDef.is_unlocked(record, level)` derives unlocks from the campaign's record (first level open, then the previous level needs any star), so no unlock state is stored. `Progress` autoload (ADR 0007) holds two records, `model` (campaign, by `LevelDef.id`) and `daily` (by `DailyDef.day_id`), and persists them to `user://progress.cfg` (sections `stars` and `daily`, each from id to mask). A hand-edited bad value is dropped and unknown ids are kept. A file that exists but cannot be read is never overwritten (`save_progress` returns false). `Progress.path` is the one way to redirect it (tests, `tests/capture/capture.gd`). Separate from `Settings`. `tests/unit/test_progress.gd`. |
| `match/match_setup.gd` | `MatchSetup`: which match to play (`VS_AI`, `VERSUS`, `TUTORIAL`, `CAMPAIGN` or `DAILY`): config copy, AI profile, which holes are human, their keys and touch halves, and `exit_scene()`, where Menu goes (level select for a campaign level, else the main menu). `campaign_level(level)` builds a level's setup from the default config and the real campaign. `for_level` ignores the player's match settings. `daily(base, def, day)` applies a daily anomaly's level to the default config with no chapter and seeds the serves with `day + 1`. `for_level` and `daily` share one private helper for the level part. `today()` is the UTC day, the only clock read of the daily mode (ADR 0009). Built by the menu, owned by the match (ADR 0006). `from_settings()` is the fallback for `match.tscn` opened directly. |
| `match/player_control.gd`, `match/control_actions.gd` | Turns input into the target point and spit requests of one hole. Mouse is emulated as touch. One instance per human, configured (`hole_index`, `ControlActions` from `config/controls/`, `touch_region`), not subclassed. A finger steers and spits only for the control whose region its touch-down hit. The target is offset from the finger (ahead of it, and to the side away from the thumb). It is mirrored when left-handed, and the top player is the bottom one turned around. |
| `views/spacetime_grid.*` | Triangle plane (one vertex per line crossing) displaced in a vertex shader using both holes' history textures. The wells are uploaded once in `setup` from `SimConfig.well_data()` (`wells[4]`, `well_count`, and the shader ignores the radius). |
| `views/black_hole_view.*`, `views/comet_view.*`, `views/well_view.gd` | Visuals with read-only access to the sim. Each sets its `basis` to `SheetMath.wave_strain` at its position times its size, so don't set `scale` on them. `CometView` turns the coma to the camera itself, because a billboard material ignores the strain. `BlackHoleView` draws a soft Einstein ring glow just outside the disk (`einstein_ring.gdshader`, additive, a radial falloff peaking at the ring radius) and the disk with `accretion_disk.gdshader` (unshaded, additive, no screen texture; radius from model-space `VERTEX.xz`, Doppler beaming from the orbit direction against the view direction). The view owns the spin as the `spin_phase` uniform, and the mesh itself does not rotate. `WellView` draws a pale glowing body per well, built once from `cfg.wells`, resting on the sheet. |
| `views/palette.gd` · `config/palettes/*.tres` | `Palette` Resource: the only place that defines the identity colours (holes, toasts and menu highlights, comet coma and tail, the grid's three depth colours, filled stars). `standard.tres` and `colour_safe.tres`; `Settings.palette()` picks one from `Settings.colour_safe` (`[accessibility] colour_safe` in the settings file). `match.gd` hands it to `BlackHoleView.setup(cfg, color)`, `CometView.setup(palette)`, `SpacetimeGrid.setup(sim, palette)` and `ArenaLines.setup(cfg, palette)`. Menus, HUD and `FactDiagram` read `Settings.palette()`. The grid shader's `color_*` uniforms have no defaults, because the palette sets them. `tests/unit/test_palette.gd` holds the colour-blindness check. `tests/capture/capture.gd --colour-safe` screenshots it. |
| `views/field_camera.gd` | Aspect-aware framing and projection from the screen to the field. `match.gd` sets `top_margin` from `Hud.header_bottom()` each frame, and `fit()` backs away until the far end of the field is below it. `update_from(sim, listener, delta)` (from `match.gd`'s `_process`, listener = the player's hole) adds trauma for the waves that reached the listener since the last frame (`SheetMath.wave_arrivals`: front `c_gravity * age` crossed it, amplitude times `wave_falloff`) and shakes through `h_offset` / `v_offset`, so `fit()` keeps owning `position`. `screen_to_field` subtracts the offset, so touches ignore the shake. `shake_enabled` follows `Settings.screen_shake`; `shake_strength`, `shake_decay`, `max_offset` are `@export`s. |
| `hud/hud.*` | Score, masses, toasts, game-over panel. Takes the hole names (`YOU`/`AI` or `P1`/`P2`) from the match. `show_campaign_result(level, mask, has_next, restart_text)` lists the goals, one `StarRow` star each. |
| `debug/perf_*` | Perf overlay (`PerfOverlay`, `PerfGraph`) and `PerfStats` rolling ms windows. The match times input, AI and sim each physics tick, and the overlay only reads. F3 or three-finger tap toggles it (debug builds only). |
| `pause/pause_menu.*` | Pause overlay (`pause` action, on-screen button, Android back, focus loss). It pauses the tree, runs with `process_mode = ALWAYS` and unpauses before restart/quit. |
| `match/match_director.gd` | `MatchDirector`: base of what runs a special mode inside the match. Owns the `FactCard` child and the `card_opened` / `card_closed` / `finished` signals. Subclasses override `setup`, `update(sim)` (called each tick) and `match_over(sim)`. The match pauses the tree while a card is open. |
| `tutorial/tutorial_director.*` | `TutorialDirector`: in a tutorial match shows the instruction, calls `request_serve` when a lesson needs the comet, shows the lesson's `moving_instruction` once the hole moves, its `held_instruction` while the player holds the comet, and its `missed_instruction` after one got past, opens a fact card per finished lesson and hides the score and masses. |
| `ui/fact_card.*` | `FactCard`: full-screen card with title, body, optional `FactDiagram` and a button; `open(title, body, button_text)` or `open_with_diagram(title, body, kind, button_text)`, `closed` signal. Runs while the tree is paused. Used by both directors. |
| `ui/star_row.gd` | `StarRow`: a Control that draws filled and outlined five-point stars (the default font has no ★/☆ on every platform). The only class that turns a goal bitmask into stars. Level select and the result panel use it. |
| `menu/campaign_screen.*` | `CampaignScreen`: level select built at runtime from `MatchSetup.CAMPAIGN` and `Progress.model` (chapter titles, one button per level with a `StarRow`, locked ones disabled, scrolls, safe area). A level starts `Match.launch(MatchSetup.campaign_level(level))`. Back, `ui_cancel` and Android back go to the main menu root. Screens that handle Android back turn `quit_on_go_back` off while open (the main menu only on its sub pages). |
| `daily/daily_director.*` · `campaign/daily_def.gd` | `DailyDef` (`config/daily/daily.tres`, one `LevelDef` `.tres` per anomaly). `for_day(day)` is pure and walks a shuffled order per cycle from a seeded `RandomNumberGenerator`. `DailyDirector` with `Mode.DAILY` shows the anomaly's card (skipped once `intro_seen`), records `stars_earned` for `setup.day` in `Progress.daily` on `match_over`, and has the HUD show the goals with Retry and no Next. Checked by `tests/unit/test_daily.gd` with the helpers of `tests/level_checks.gd`, shared with the campaign test. ADR 0009. |
| `campaign/campaign_director.*` | `CampaignDirector`: with `Mode.CAMPAIGN` plays the chapter intro (before its first level) and the level intro as `FactCard`s (`await card.closed`; skipped once `setup.intro_seen`), and on `match_over` records `level.stars_earned(sim)` in `Progress`, saves, has the HUD show the goals (Restart reads "Retry") and Next (if the following level is unlocked), and starts the next level. Menu and the pause menu's Quit go where `MatchSetup.exit_scene()` says. |
| `menu/main_menu.*` | `MainMenu`: three pages (root, Play, vs AI; `Page` enum, `PARENT` table for Back), one visible at a time. Starts matches with `Match.launch`. `MainMenu.open(tree, page)` reopens it on a page (match settings returns to Play). On the first launch (`Settings.take_first_run()`) it starts the tutorial. |
| `settings/settings_screen.*` | Volume (applies to the Master bus through `Settings.apply_audio()`), haptics toggle, colour-blind safe colours toggle and left-handed offset, all saved in `Settings`. A Licenses button opens `menu/licenses_screen.*`. A Privacy button opens `menu/privacy_screen.*`. |
| `menu/licenses_screen.*` · `menu/license_text.gd` | `LicensesScreen`: one scrolling `RichTextLabel`. Back, `ui_cancel` and Android back return to Settings. `LicenseText.build()` makes its BBCode from `GAME_CREDITS` (kept in step with `CREDITS.md` by `tests/unit/test_licenses.gd`), `Engine.get_license_text()`, then `Engine.get_copyright_info()` and `Engine.get_license_info()`. |
| `menu/privacy_screen.*` | `PrivacyScreen`: the policy in short (readable offline) and a button that opens the full one, `docs/privacy.html`, in the browser. `just pages` publishes it next to the web build. `tests/unit/test_privacy.gd` fails if an Android preset gets the internet permission. Change the policy, the screen and the test together. |
| `menu/match_settings.*` | Points to win and the "physics lab" `c` slider, both saved in `Settings`. |
| `input_actions.gd` | Registers default key bindings at startup. |

## Simulation tick (60 Hz)

1. Each `PlayerControl.apply(sim)` and `PlannerAI.update(sim)` set targets and request spits. In the
   tutorial `TutorialDirector.update(sim)` (a `MatchDirector`) also runs and may request a serve.
   The match runs one control per human hole and one planner per AI hole (none in local versus).
2. `GravitySim.step(dt)`:
   1. advance `time`, move the holes (steering, evaporation, jerk waves) and record history.
   2. update the comet for its state:
      - `FREE`: 4 substeps of retarded-gravity integration, walls, horizons and goals. With
        `wave_kick` above 0 (default 0, no campaign level sets it) the ripple slope times
        `wave_kick` is added. `PlannerAI` ignores ripples.
      - `HELD`: follow the holder, auto-spit after `max_hold_time`.
      - `RESPAWNING`: count down, then serve (or wait for `request_serve` when `cfg.auto_serve`
        is off).
   3. prune expired waves.
3. Signals fire synchronously during step (`swallowed`, `spat`, `goal_scored`, `wave_emitted`,
   `served`, `match_over`).

## Finite-speed gravity

`retarded_state(hole, p)` solves `t_r = now − |p − x(t_r)| / c` by 3 fixed-point iterations starting
from the newest sample. History is recorded every tick, so `sample(age)` is an index computation
plus a lerp. The GPU does the same per grid vertex. `SpacetimeGrid` uploads both ring buffers into a
2-row `RGBAF` texture each frame (`head`, `count`, `capacity` as uniforms).

Newtonian levels set `SimConfig.instant_gravity` and `SimConfig.horizons` (ADR 0008). Rules read the
flags only through helpers: `SimConfig.inverse_c()` (the delay per unit distance, 0 when instant;
the shader's `inv_c` uniform), `SimConfig.capture_radius(mass)` (0 without horizons) and
`SimConfig.hole_softening()` (`body_radius²` without horizons, else `softening`) and
`SimConfig.speed_cap(depth)` (an energy cap without horizons, from `GravitySim.depth_at`). The sim,
the planner's inlined copy, the grid shader and `NearPassDetector` use them. Presentation and wave
emission read the flags directly. `GravitySim._emit_wave` emits nothing when gravity is instant,
`BlackHoleView` draws a plain coloured core (no disk, no photon ring) without horizons and no ghost
ring when gravity is instant.

## Determinism

- All randomness goes through `GravitySim.rng` / `PlannerAI.rng`, seeded from config (`rng_seed = 0`
  picks a random seed). Tests use fixed seeds.
- Only fixed `dt` steps. Float determinism across platforms is *not* guaranteed by GDScript. For
  future online play use input-delay/rollback with periodic state sync.

## Performance budget (mid-range phone)

| Item | Budget | Notes |
|---|---|---|
| Sim step | < 0.5 ms | 4 substeps × 2 holes × 3 retarded iterations |
| AI tick | < 2 ms worst `PlannerAI.update()` per physics tick (desktop debug) | A plan (~66 candidates × 48 to 64 steps, ~3 ms) is scored a slice per tick across `think_interval` from a snapshot of the start state, so the choice equals one-shot planning and lands a few ticks later. `just bench planner` reports `plan_*` and the per-tick `tick_*`. |
| Grid | GPU only | ~3.8k vertices × 2 holes × 4 texture fetches |

Profile on a device before optimising. Candidates for later are planning on a worker thread, caching
the opponent's retarded pull per step and lowering the grid resolution on low-end devices.

## Profiling

- **Overlay:** F3 or a three-finger tap (debug builds only) shows fps, frame/physics ms,
  input/AI/sim cost (last, avg, max over 120 ticks), render CPU/GPU ms and draw calls, plus a
  per-tick bar graph (AI in orange, 16.7 ms budget line) that shows any spike in AI or sim cost.
  Render GPU shows `n/a` when the driver reports no GPU timing.
- **Monitors:** the editor Debugger > Monitors tab graphs `game/ai_ms` and `game/sim_ms`. This also
  works with a phone attached via remote debug.
- **Per-function detail:** the editor Profiler / Visual Profiler (also over remote debug).
- **Core micro-benchmarks:** `just bench`.

## Extending

- **New mechanic:** add config fields, then logic in `src/core` with tests, then the view or UI,
  then the GDD entry.
- **New level:** add a `LevelDef` sub-resource to its chapter's `.tres` in `config/campaign/` with a
  new `id`, its `overrides`, opponent and three star goals. `just test campaign` checks it.
- **Audio/haptics:** `GameAudio` (`src/game/audio/`, instanced in `match.tscn`) listens to `Events` and never touches the sim. It plays OGG files from `assets/audio/` named in `config/audio/default_audio.tres`: a looped multi-instrument music score (a table of notes in `tools/sounds.py`), a looped hum per hole retuned through `pitch_scale` from the masses `match.gd` pushes each frame, and a voice pool for one-shots.
  - The `MenuMusic` autoload (`src/autoload/menu_music.gd`) owns one looping player for the menu theme (`menu_theme` in the same config). Each menu screen calls `play()` from `_ready`, which never restarts a running song, so it carries on across scene changes. `match.gd` calls `fade_out()` because the match brings its own score.
  - The OGGs are rendered offline by `tools/sounds.py` (`just sounds`, ADR 0005), because web exports skip bus effects and reverb is too slow to synthesise at runtime.
  - `GameHaptics` (`src/game/haptics/`, also in `match.tscn`) does the same for vibration. It maps `Events` to `HapticPulse`s from `config/haptics/default_haptics.tres`, gets a read-only `update_from(sim)` each frame for the near-pass tick (`NearPassDetector`), and checks `Settings.haptics_enabled` before every pulse. `GameHaptics.setup(felt_by)` names the holes the holder drives, which is one in solo play and both in local versus.
