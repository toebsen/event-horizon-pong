# ADR 0002: Retarded gravity via history ring buffers (CPU + GPU)

- **Status:** accepted
- **Date:** 2026-12-12

## Context

The core mechanic is that gravity propagates at speed `c`. Each point must feel each hole's *past*
state. The prototype did this per grid vertex on the CPU in JavaScript with a binary search over
timestamps, which is too slow for GDScript on phones.

## Decision

- Record hole state every fixed tick into a ring buffer, so "state `age` seconds ago" is an index.
- Solve the retarded time with 3 fixed-point iterations (`retarded_iterations`).
- Upload both buffers as a 2×N `RGBAF` texture per frame; the grid's vertex shader solves the
  retarded state per vertex. The CPU solves it only for the few points gameplay needs.

## Consequences

- Grid cost moves to the GPU and scales with vertex count, not script speed.
- The sheet formula exists in two places (`sheet_math.gd` and the shader), which must stay in sync
  (documented in AGENTS.md).
- History length limits the maximum delay, so `history_seconds ≥ field diagonal / c` must hold
  (3.5 s covers c ≥ 6.5 for the current field).
