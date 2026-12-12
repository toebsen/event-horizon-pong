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

- [ ] Feel parity with `prototype/web/index.html` (side-by-side): grid look, glow, sling feel.
      *Done when* a playtester can't tell which feels "more right".
- [x] Pause menu (action `pause`), resume / restart / quit.
- [ ] Audio pass: mass-pitched drone per hole, swallow chirp, spit, goal, wave whoosh (listen to `Events`).
- [ ] Haptics tuned per event; setting respected.
- [ ] Verify every export preset once on a real machine (`just build-*`); let the editor re-save
      `export_presets.cfg` and commit the result.
- [ ] Android debug build on a device (`just android-debug-keystore`, `just build-android`);
      measure frame time and AI plan time.
- [ ] Enable GitHub Pages (Settings → Pages → GitHub Actions) and confirm the web deploy.
- [ ] Difficulty tuning: Easy beatable by a first-time player, Hard wins ≥ 70 % vs. Normal AI
      (add an AI-vs-AI test harness in `tests/`). *Harness done (`just duel`); 2026-12-12: Hard 18/20
      vs Normal, Normal 19/20 vs Easy. Open: first-time-player playtest of Easy.*

## M2 — Modes & onboarding

- [ ] Tutorial (3 short steps: steer → sling → spit) with physics fact cards.
- [ ] Local versus (two touch regions; keyboard WASD vs arrows on desktop).
- [ ] Match settings: points to win, `c` slider (fun "physics lab" toggle).
- [ ] Settings screen: haptics, sound volume, left-handed offset.

## M3 — Campaign ("Curriculum")

- [ ] `LevelDef` Resource (config overrides, AI profile, star goals, intro text).
- [ ] Chapter 1 Newton (`c = ∞` option in sim), Chapter 2 Speed limit, Chapter 3 Horizons.
- [ ] Waves affect the comet (strain kick) — behind a config flag, with tests.
- [ ] Progress save (ConfigFile or JSON in `user://`).

## M4 — Polish & release

- [ ] Visual polish: accretion-disk shader, lensing hint around holes, screen shake on waves.
- [ ] iOS export, store assets, privacy policy, accessibility (colour-blind safe palette option).
- [ ] Daily anomaly mode (seeded modifiers).
- [ ] Soft launch metrics hookup (privacy-friendly, opt-in).

## Ideas backlog (unscheduled)

Binary black holes as wave emitters · Kerr spin / frame dragging · Online versus with rollback ·
Replays (deterministic sim makes this cheap) · Gravitational lensing of the starfield.
