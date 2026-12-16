class_name SheetMath
extends RefCounted
## Formulas for the "rubber sheet" picture of spacetime. Dents and ripples are drawn from them;
## the comet also feels the ripples' slope when `SimConfig.wave_kick` is on (`wave_slope`).
## Keep in sync with res://src/game/views/spacetime_grid.gdshader.

const DEPTH_SCALE := 0.05
const DEPTH_SOFTENING := 0.45
const MAX_DEPTH := 2.4
const WAVE_NUMBER := 5.0
const WAVE_ENVELOPE := 1.4
const WAVE_SPREAD := 0.4
## Half-width of the central difference in `wave_slope`. Ripples are ~0.6 wide, so this is fine.
const WAVE_SLOPE_STEP := 0.01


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
	return w.w * exp(-s * s * WAVE_ENVELOPE) * sin(s * WAVE_NUMBER) * fade * wave_falloff(r)


## How much of a wave's amplitude is left `r` from where it was sent (the ripple spreads out).
static func wave_falloff(r: float) -> float:
	return 1.0 / sqrt(1.0 + r * WAVE_SPREAD)


## Summed amplitude, at `p`, of the waves whose front reached `p` after `from` and by `to`: what
## a detector at `p` feels arrive in that interval. Zero when no front crossed `p`.
static func wave_arrivals(p: Vector2, waves: Array[Vector4], from: float, to: float, c: float) -> float:
	var total := 0.0
	for w in waves:
		var r: float = p.distance_to(Vector2(w.x, w.y))
		if c * (from - w.z) < r and r <= c * (to - w.z):
			total += w.w * wave_falloff(r)
	return total


## Gradient (d/dx, d/dz) of the summed ripple height of `waves` at `p`, by central difference of
## `wave_height`. Zero where no ripple's shell reaches `p`.
static func wave_slope(p: Vector2, waves: Array[Vector4], now: float, c: float, lifetime: float) -> Vector2:
	var step_x := Vector2(WAVE_SLOPE_STEP, 0.0)
	var step_z := Vector2(0.0, WAVE_SLOPE_STEP)
	var slope := Vector2.ZERO
	for w in waves:
		var dx: float = (
			wave_height(p + step_x, w, now, c, lifetime) - wave_height(p - step_x, w, now, c, lifetime)
		)
		var dz: float = (
			wave_height(p + step_z, w, now, c, lifetime) - wave_height(p - step_z, w, now, c, lifetime)
		)
		slope += Vector2(dx, dz)
	return slope / (2.0 * WAVE_SLOPE_STEP)
