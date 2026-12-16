class_name FieldCamera
extends Camera3D
## Tilted camera that keeps the whole field visible on any aspect ratio
## (portrait phones, tablets, desktop windows). Shakes when a gravitational wave reaches the
## listener (LIGO picture: a wave is felt on arrival, not when it is emitted).

## Strain felt from a wave of amplitude 1 right at the listener, as trauma (0..1).
@export var shake_strength: float = 0.9
## Trauma lost per second.
@export var shake_decay: float = 1.6
## Largest shake offset (view units) at full trauma.
@export var max_offset: Vector2 = Vector2(0.35, 0.25)
## How fast the shake wobbles (rad/s).
@export var shake_frequency: float = 38.0

@export var tilt_degrees: float = 60.0
## Half extents that must stay visible (x = width, y = length).
@export var visible_half_extents: Vector2 = Vector2(6.6, 10.2)
@export var look_at_point: Vector3 = Vector3(0.0, -0.6, 0.8)
@export var z_offset: float = 1.2

## Off: no shake at all (the Settings "Screen shake" toggle, for players sensitive to motion).
var shake_enabled: bool = true
## Current shake, 0 (still) to 1 (full).
var trauma: float = 0.0

var _last_time: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


func fit() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.y <= 0.0:
		return
	var aspect: float = viewport_size.x / viewport_size.y
	var t: float = tan(deg_to_rad(fov) * 0.5)
	var dist: float = maxf(visible_half_extents.y / t * 0.95, visible_half_extents.x / (t * aspect))
	var tilt: float = deg_to_rad(tilt_degrees)
	position = Vector3(0.0, dist * sin(tilt), dist * cos(tilt) + z_offset)
	look_at(look_at_point, Vector3.UP)


## Each frame: finds the waves whose front passed `listener` since the last call and adds a
## shake proportional to their amplitude at that distance (attenuated like the sheet ripples),
## then decays it. Reads sim state only; with instant gravity there are no waves.
func update_from(sim: GravitySim, listener: Vector2, delta: float) -> void:
	if sim.time < _last_time:
		_last_time = sim.time
	if shake_enabled:
		var c: float = sim.cfg.c_gravity
		for w in sim.waves:
			var r: float = listener.distance_to(Vector2(w.x, w.y))
			var front_before: float = c * (_last_time - w.z)
			var front_now: float = c * (sim.time - w.z)
			if front_before < r and r <= front_now:
				trauma += shake_strength * w.w / sqrt(1.0 + r * SheetMath.WAVE_SPREAD)
		trauma = minf(trauma, 1.0)
	_last_time = sim.time
	trauma = maxf(0.0, trauma - shake_decay * delta)
	if not shake_enabled:
		trauma = 0.0
	_clock += delta
	var amount: float = trauma * trauma
	h_offset = max_offset.x * amount * sin(_clock * shake_frequency)
	v_offset = max_offset.y * amount * sin(_clock * shake_frequency * 1.31 + 1.7)


## Projects a screen position onto the playfield plane (y = 0). The shake is ignored: touches map
## to the same field point whether or not the view is shaking.
## Returns Vector2(x, z), or `fallback` if the ray misses the plane.
func screen_to_field(screen_pos: Vector2, fallback: Vector2) -> Vector2:
	var origin: Vector3 = (
		project_ray_origin(screen_pos)
		- (global_transform.basis.x * h_offset + global_transform.basis.y * v_offset)
	)
	var dir: Vector3 = project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return fallback
	var t: float = -origin.y / dir.y
	if t < 0.0:
		return fallback
	var hit: Vector3 = origin + dir * t
	return Vector2(hit.x, hit.z)
