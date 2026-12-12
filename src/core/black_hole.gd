class_name BlackHole
extends RefCounted
## State of one black-hole "paddle". Pure data + movement; no rendering.

var index: int
var position: Vector2
var velocity: Vector2 = Vector2.ZERO
var mass: float
## Where the controller (player input or AI) wants the hole to go.
var target: Vector2
## Allowed z-range (Vector2(min_z, max_z)).
var zone: Vector2
var max_speed: float
var history: HoleHistory

var _prev_velocity: Vector2 = Vector2.ZERO
var _last_jerk_wave: float = -INF


func _init(
	idx: int,
	start: Vector2,
	start_mass: float,
	z_zone: Vector2,
	speed: float,
	fixed_dt: float,
	history_seconds: float
) -> void:
	index = idx
	position = start
	target = start
	mass = start_mass
	zone = z_zone
	max_speed = speed
	history = HoleHistory.new(fixed_dt, history_seconds)
	# Seed history so retarded lookups are valid from tick 0.
	history.push(position.x, position.y, mass)


func clamp_target(t: Vector2, half_width: float) -> Vector2:
	return Vector2(clampf(t.x, -half_width + 0.3, half_width - 0.3), clampf(t.y, zone.x, zone.y))


## Moves a hole toward `tgt`; returns [new_position, new_velocity]. Shared by the
## real simulation and the AI's look-ahead so both agree exactly.
static func steer(
	pos: Vector2, vel: Vector2, tgt: Vector2, speed_limit: float, gain: float, response: float, dt: float
) -> PackedVector2Array:
	var desired: Vector2 = (tgt - pos) * gain
	if desired.length() > speed_limit:
		desired = desired.normalized() * speed_limit
	var k: float = minf(1.0, dt * response)
	var new_vel: Vector2 = vel + (desired - vel) * k
	return PackedVector2Array([pos + new_vel * dt, new_vel])


func effective_speed(base_mass: float) -> float:
	return max_speed * pow(base_mass / mass, 0.7)


## Returns true when the hole jerked hard enough to emit a small wave.
func move(dt: float, now: float, cfg: SimConfig) -> bool:
	var tgt: Vector2 = clamp_target(target, cfg.half_width)
	var r: PackedVector2Array = steer(
		position, velocity, tgt, effective_speed(cfg.base_mass), cfg.steer_gain, cfg.steer_response, dt
	)
	position = r[0]
	velocity = r[1]
	var accel: float = (velocity - _prev_velocity).length() / dt
	_prev_velocity = velocity
	mass += (cfg.base_mass - mass) * cfg.evaporation_rate * dt
	if accel > cfg.jerk_threshold and now - _last_jerk_wave > cfg.jerk_cooldown:
		_last_jerk_wave = now
		return true
	return false


func record() -> void:
	history.push(position.x, position.y, mass)
