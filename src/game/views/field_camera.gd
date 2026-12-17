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

## Height (canvas units) at the top of the screen that the field must stay below: the HUD's text.
var top_margin: float = 0.0:
	set(value):
		if is_equal_approx(value, top_margin):
			return
		top_margin = value
		fit()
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
	# Back away along the view axis until the far end is below the margin.
	var far_end: Vector3 = transform.affine_inverse() * Vector3(0.0, 0.0, -visible_half_extents.y)
	var highest: float = t * (1.0 - 2.0 * top_margin / viewport_size.y)
	position += transform.basis.z * maxf(0.0, far_end.y / highest + far_end.z)


## Each frame: adds a shake for the waves that reached `listener` since the last call
## (`SheetMath.wave_arrivals`), then decays it. Reads sim state only; with instant gravity there
## are no waves.
func update_from(sim: GravitySim, listener: Vector2, delta: float) -> void:
	# A restarted sim starts its clock again; arrivals are counted from there.
	var since: float = minf(_last_time, sim.time)
	_last_time = sim.time
	if not shake_enabled:
		trauma = 0.0
		h_offset = 0.0
		v_offset = 0.0
		return
	var felt := SheetMath.wave_arrivals(listener, sim.waves, since, sim.time, sim.cfg.c_gravity)
	trauma = maxf(0.0, minf(trauma + shake_strength * felt, 1.0) - shake_decay * delta)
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
