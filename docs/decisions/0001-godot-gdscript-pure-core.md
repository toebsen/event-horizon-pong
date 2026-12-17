# ADR 0001: Godot 4 and GDScript with a pure simulation core

- **Status:** accepted
- **Date:** 2026-12-12

## Context

The prototype is a three.js page. We want a mobile game (iOS/Android) that is easy to iterate on
with AI coding agents. Options considered: Godot, Unity, Bevy, Flutter + Flame, Capacitor-wrapped
web build.

## Decision

- Godot 4.8+ (Mobile renderer), GDScript with static typing.
- Gameplay simulation lives in `src/core/` as Node-free `RefCounted`/`Resource` classes, stepped
  at a fixed 60 Hz. Rendering and input are thin layers on top.
- Tests run headless with a tiny in-repo runner (`tests/run_tests.gd`) instead of an addon, so
  agents and CI need nothing but the Godot binary.

The engine version is pinned to **4.8** (stable since 10 Dec 2026) in the `justfile`
(`GODOT_VERSION`) and CI. Bump the pin deliberately (read the official "Upgrading from 4.x" page,
run `just check`, commit the re-saved scenes in a separate commit).

## Consequences

- + Free/open source, one-click mobile export, text-based scenes that diff well.
- + Core logic is testable without a window. Deterministic stepping allows replays and rollback
    later.
- − GDScript is slower than C#/Rust for the AI planner. Ways to make up for that are fewer
  candidates per profile, a worker thread, or porting `src/core` to a GDExtension (Rust/C++) later
  without touching views.
- − No test addon features (mocking, parametrisation). Revisit (e.g. GUT or gdUnit4) via a new ADR
  if the suite grows.
