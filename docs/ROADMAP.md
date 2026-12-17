# Roadmap

Agents: work top to bottom within the current milestone. Each item lists acceptance criteria.
Tick the box (`[x]`) in the same commit that completes the item.

## M0 — Foundation (this commit)

- [x] Repo skeleton, agent docs, CI (lint + headless tests + smoke boot)
- [x] `justfile` for setup, checks, builds, releases and deploys; export presets; release + Pages workflows
- [x] Core simulation ported from the web prototype (retarded gravity, swallow/spit, waves, scoring)
- [x] Planner AI with Easy/Normal/Hard profiles
- [x] GPU spacetime grid, hole/comet views, HUD, menu
- [x] Verify on real Godot 4.8: 24/24 unit tests pass, headless smoke boot clean, match renders
      with the Mobile renderer (`just screenshot`), web export runs in Chrome.
- [x] Open once in the editor (`just editor`), let it re-save scenes/presets, commit the diff.
- [x] First green CI run on GitHub (Ubuntu, Windows, macOS matrix).

## M1 — Playable vertical slice

- [x] Feel parity with `prototype/web/index.html` (side-by-side): grid look, glow, sling feel.
      *Done when* a playtester can't tell which feels "more right". *Signed off by the owner
      after a side-by-side check, 2026-12-12.*
- [x] Pause menu (action `pause`), resume / restart / quit.
- [x] Audio pass: mass-pitched drone per hole, swallow chirp, spit, goal, wave whoosh (listen to `Events`).
- [x] Haptics tuned per event; setting respected. *Pulses per event in `config/haptics/default_haptics.tres`;
      feel checked on a Galaxy A52s, 2026-12-12.*
- [x] Verify the export presets on a real machine (`just build-*`); let the editor re-save
      `export_presets.cfg` and commit the result. *2026-12-12 on Windows: Windows exe boots clean
      (headless and windowed), web build runs in the browser (render, audio, no console errors),
      Android debug APK builds, signs and runs on a device. Editor re-save gave no diff. App id
      `de.tobiasbichlmaier.eventhorizonpong`. macOS/Linux desktop and iOS moved to M4 (need a Mac).*
- [x] Android debug build on a device (`just android-debug-keystore`, `just build-android`);
      measure frame time and AI plan time. *2026-12-12, Galaxy A52s (Adreno 642L, Android 14,
      120 Hz), debug APK, Normal AI, perf overlay over ~15 s: 106–116 fps, frame 10–12 ms, GPU
      3.5–3.9 ms, sim step avg 0.2 ms (max 3.5–7.5 ms), **AI worst tick 43.7–45.2 ms** (avg
      0.8–2.1 ms): a visible hitch every `think_interval`, about 3× the desktop debug cost. See M1.5.*
- [x] Enable GitHub Pages (Settings → Pages → GitHub Actions) and confirm the web deploy.
- [x] Difficulty tuning: Easy beatable by a first-time player, Hard wins ≥ 70 % vs. Normal AI
      (add an AI-vs-AI test harness in `tests/`). *Harness done (`just duel`); 2026-12-12: Hard 18/20
      vs Normal, Normal 19/20 vs Easy. Easy judged beatable by the owner, 2026-12-12; a true
      first-time-player test is still worth doing before the soft launch.*

## M1.5 — Performance budget

Tools exist: perf overlay (F3 / three-finger tap), editor Debugger → Monitors (`game/ai_ms`,
`game/sim_ms`), `just bench` (criterion-style, baselines in `build/bench/`), `just duel`.

- [x] Perf overlay and core micro-benchmarks (`just bench`).
- [x] **PlannerAI per-tick cost.** *Before:* the whole plan ran in one physics tick every
      `think_interval`. Measured 2026-12-12 (desktop, editor binary, debug GDScript, `just bench`):
      `plan_hard` 14.7 ms, `plan_normal` 12.7 ms, `plan_easy` 10.9 ms; 66 candidates each, about
      3.4 µs per simulated step per candidate (one opponent `retarded_state` alone is 1.7 µs).
      Budget in ARCHITECTURE.md was 4 ms per plan (now 2 ms per tick). Fix in two separately measured commits:
      1. *Cheaper, same decisions:* first add a fast unit test that pins `plan()` targets on
         deterministic states, then optimise `_evaluate`: no per-step `PackedVector2Array`
         from `BlackHole.steer`, inline `pull` and the history index math, hoist `cfg` reads.
         The pin test must still pass. Compare with `just bench planner "" <baseline>`.
      2. *Spread over ticks:* evaluate a slice of candidates per physics tick across one
         `think_interval` and apply the best target when the slice set is done (spit and
         "go home" stay immediate; single-threaded, deterministic). Add a worst-single-tick
         `ai.update()` bench. Slicing is meant to keep decisions (checked by `test_planner_slicing`), but they land later, so re-run `just duel hard normal 20`
         and `just duel normal easy 20` and compare with the M1 baseline (Hard 18/20, 76 %
         points; Normal 19/20, 74 %); lower `think_interval` if every tier got weaker.
      Phone (Galaxy A52s, debug APK, 2026-12-12): worst `ai.update()` tick 43.7–45.2 ms.
      *Done when* worst `ai.update()` tick ≤ 2 ms for every profile on desktop debug, the duel
      targets still hold, and the Android overlay shows no AI spikes over the frame budget.
      *Result 2026-12-12* (cheaper evaluation, then slicing; "before" re-measured in a second
      bench session, hence the higher numbers than above): one-shot plan on
      desktop debug easy 12.7 → 2.8 ms, normal 14.4 → 3.4 ms, hard 16.8 → 3.7 ms; worst tick
      0.18 / 0.34 / 0.54 ms. Duels: hard beats normal 18/20 (71 % of points), normal beats easy
      20/20 (79 %). Galaxy A52s, Normal AI: worst AI tick 43.7–45.2 → 1.30–1.37 ms, no spikes in
      the overlay graph, 116–121 fps.

## M2 — Modes & onboarding

- [x] Tutorial (3 short steps: steer → sling → spit) with physics fact cards. *Thresholds and card
      text in `config/tutorial/tutorial.tres`; the sling and spit thresholds still need a playtest.*
- [x] Local versus (two touch regions; keyboard WASD vs arrows on desktop). *P1 bottom: arrows +
      Enter, P2 top: WASD + Space; touch halves split at mid-screen.*
- [x] Match settings: points to win, `c` slider (fun "physics lab" toggle). *`c` offers 10–30
      (`config/match_options.tres`); a lower range needs more `retarded_iterations` and is a follow-up.*
- [x] Settings screen: haptics, sound volume, left-handed offset. *Haptics toggle moved off the main
      menu; volume drives the Master bus.*

## M3 — Campaign ("Curriculum")

- [x] `LevelDef` Resource (config overrides, AI profile, star goals, intro text). *With `ChapterDef`,
      `CampaignDef`, `StarGoal` and `MatchSetup.for_level`; checking the goals and showing the intro
      come with the chapters.*
- [x] Chapter 1 Newton (`c = ∞` option in sim), Chapter 2 Speed limit, Chapter 3 Horizons.
      *Playable from the menu: campaign screen, intro cards, result panel with goals and Next
      (step 3b). Wells for levels 1.3, 2.3, 3.3 came with the next item.*
- [x] Progress save (ConfigFile or JSON in `user://`). *`Progress` autoload, `user://progress.cfg`; the
      campaign screen reads it.*
- [x] Gravity wells: fixed masses on the field that pull the comet and dent the grid (static, no
      horizon), used by levels 1.3, 2.3, 3.3. *Design: `docs/design/m3-sketch.md`, decision 6.
      `GravityWell`, `LevelDef.wells`, pull in sim and planner, dent in sheet and shader, `WellView`.*
- [x] Waves affect the comet (strain kick) — behind a config flag, with tests. *`SimConfig.wave_kick`
      (default 0 = visual only, no level sets it), `SheetMath.wave_slope`; the planner ignores waves.*

## M4 — Polish & release

- [x] Visual polish: accretion-disk shader, lensing hint around holes, screen shake on waves.
      *Disk shader (temperature, spiral streaks, Doppler beaming), a soft Einstein
      ring as the lensing hint, and wave-arrival shake with a Settings toggle. On-device frame time not yet
      measured.*
- [x] Linux export verified on a real machine (deferred from M1). *Tested by the owner, who also tested
      Windows and Android, 2026-12-17. macOS and iOS are parked, see "Apple platforms" below.*
- [ ] Store assets, privacy policy, accessibility (colour-blind safe palette option).
      *The colour-blind safe palette option is done (Settings toggle, `Palette`), and so is the
      reduce-motion toggle (Settings "Screen shake"). The privacy policy is done
      (`docs/privacy.html`, published with the Pages site, and the Privacy screen in Settings). Store assets
      are open.*
- [x] Daily anomaly mode. *A curated pool of nine `LevelDef`s picked by the UTC day, serves seeded from the day, best stars per day; ADR 0009. Values to tune in playtest.*
- [x] Soft launch metrics. *Google Play Console's built-in statistics only, so the game has no tracking
      code (owner's decision, 2026-12-17). In-game metrics moved to "Later" below.*
- [x] In-game Licenses screen (from the menu): the Godot notice from `Engine.get_license_text()`
      plus `Engine.get_copyright_info()`, and this game's credits. *Done when* every export
      shows it; required before any store release (see `CREDITS.md`).
      *Screen reached from Settings; checked headless only (text, scene flow). The owner still
      has to confirm it on Android and web builds.*

## Later (after the first release)

- [ ] Opt-in gameplay metrics with Aptabase (EU region): tutorial completion, match and campaign results.
      *Done when* nothing is stored or sent before the player agrees, there is no persistent player ID, and
      the decision has an ADR. Needs the Android internet permission and an updated `docs/privacy.html`.
- [ ] Signed Android APK in the GitHub release. `just build-all` is web and desktop only, because a release
      APK needs a keystore, the Android SDK and Java. Keep it that way and add the APK as a step of
      `release.yml` that is skipped without the keystore secrets. *Done when* a release has an APK that
      installs on a phone, and releases still work without the secrets. The owner has to create the release
      keystore, back it up (updates must be signed with the same key) and add it as GitHub secrets.

## Apple platforms (parked)

Out of scope for now (owner's decision, 2026-12-17); needs a Mac. The build recipes stay, and the README
marks both as untested.

- [ ] macOS and iOS exports verified on real machines.

## Ideas backlog (unscheduled)      

Binary black holes as wave emitters · Orbiting gravity wells (need a history: their pull is
delayed) · Gravity wells with a horizon that eat the comet (re-serve, no point) · Kerr spin / frame dragging · Online versus with rollback ·
Replays (deterministic sim makes this cheap) · Gravitational lensing of the starfield.
