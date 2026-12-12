class_name FieldCamera
extends Camera3D
## Tilted camera that keeps the whole field visible on any aspect ratio
## (portrait phones, tablets, desktop windows).

@export var tilt_degrees: float = 60.0
## Half extents that must stay visible (x = width, y = length).
@export var visible_half_extents: Vector2 = Vector2(6.6, 10.2)
@export var look_at_point: Vector3 = Vector3(0.0, -0.6, 0.8)
@export var z_offset: float = 1.2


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


## Projects a screen position onto the playfield plane (y = 0).
## Returns Vector2(x, z), or `fallback` if the ray misses the plane.
func screen_to_field(screen_pos: Vector2, fallback: Vector2) -> Vector2:
	var origin: Vector3 = project_ray_origin(screen_pos)
	var dir: Vector3 = project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return fallback
	var t: float = -origin.y / dir.y
	if t < 0.0:
		return fallback
	var hit: Vector3 = origin + dir * t
	return Vector2(hit.x, hit.z)
