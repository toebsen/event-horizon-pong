# Roadmap

Agents: work top to bottom within the current milestone. Each item lists acceptance criteria.
Tick the box (`[x]`) in the same commit that completes the item.

## M0 — Foundation (this commit)

- [x] Repo skeleton, agent docs, CI (lint + headless tests + smoke boot)
- [x] Core simulation ported from the web prototype (retarded gravity, swallow/spit, waves, scoring)
- [x] Planner AI with Easy/Normal/Hard profiles
- [x] GPU spacetime grid, hole/comet views, HUD, menu
- [ ] **Verify on a real Godot install** — the initial skeleton was written without running
      Godot. Run `tools/check.sh`, open the editor once (commit generated `.uid` files), fix any
      errors. *Done when CI is green and a match is playable on desktop.*

## M1 — Playable vertical slice

- [ ] Feel parity with `prototype/web/index.html` (side-by-side): grid look, glow, sling feel.
      *Done when* a playtester can't tell which feels "more right".
- [ ] Pause menu (action `pause`), resume / restart / quit.
- [ ] Audio pass: mass-pitched drone per hole, swallow chirp, spit, goal, wave whoosh (listen to `Events`).
- [ ] Haptics tuned per event; setting respected.
- [ ] Android export preset + debug build on a device; measure frame time and AI plan time.
- [ ] Difficulty tuning: Easy beatable by a first-time player, Hard wins ≥ 70 % vs. Normal AI
      (add an AI-vs-AI test harness in `tests/`).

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
