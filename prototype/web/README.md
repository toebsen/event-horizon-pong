# Web prototype (three.js)

The original playable prototype that the Godot project is ported from. It is the **behavioural
reference** for physics feel: when tuning the Godot version, compare side by side.

![reference](../../docs/media/prototype_reference.jpg)

## Run

Any static file server works (ES modules need http, not file://):

```bash
cd prototype/web
python3 -m http.server 8000
# open http://localhost:8000
```

three.js r181 loads from the jsDelivr CDN, so you need internet access.

## Controls

- Drag (touch) or move the mouse: steer the orange black hole
- WASD / arrow keys also steer
- When you swallow the comet: move sideways to aim, then lift the finger / click / press Space to spit

## Mapping to the Godot port

| Prototype (JS) | Godot |
|---|---|
| constants at the top (`C`, `G`, `M0`, …) | `config/default_sim_config.tres` (`SimConfig`) |
| `histAt` / `retarded` (timestamp binary search) | `HoleHistory.sample` / `GravitySim.retarded_state` (fixed-step ring buffer) |
| `stepBall`, swallow/spit block | `GravitySim._step_comet`, `_swallow`, `spit` |
| `aiThink` (planner) | `PlannerAI.plan` / `_evaluate` |
| `updateGrid` (CPU, per vertex) | `spacetime_grid.gdshader` (GPU, per vertex) |

Known prototype simplifications: layout is computed once (page reloads on resize), single-file
code, no tests.
