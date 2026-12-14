class_name SheetMath
extends RefCounted
## Visual-only formulas for the "rubber sheet" picture of spacetime.
## Keep in sync with res://src/game/views/spacetime_grid.gdshader.

const DEPTH_SCALE := 0.05
const DEPTH_SOFTENING := 0.45
const MAX_DEPTH := 2.4
const WAVE_NUMBER := 5.0
const WAVE_ENVELOPE := 1.4
const WAVE_SPREAD := 0.4


## Depth of the dent a mass makes at squared distance `d2`. The same for holes and wells.
static func dent(d2: float, mass: float) -> float:
	return DEPTH_SCALE * mass / sqrt(d2 + DEPTH_SOFTENING)


## Ripple height at `p` from wave `w` = Vector4(x, z, start_time, amplitude).
static func wave_height(p: Vector2, w: Vector4, now: float, c: float, lifetime: float) -> float:
	var age: float = now - w.z
	var r: float = p.distance_to(Vector2(w.x, w.y))
	var s: float = r - c * age
	if s < -2.2 or s > 0.6:
		return 0.0
	var fade: float = maxf(0.0, 1.0 - age / lifetime)
	return w.w * exp(-s * s * WAVE_ENVELOPE) * sin(s * WAVE_NUMBER) * fade / sqrt(1.0 + r * WAVE_SPREAD)
