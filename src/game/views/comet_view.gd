class_name CometView
extends Node3D
## Comet: a bright nucleus inside a glowing coma, trailing a short dust tail that fans out and
## fades. The tail is a camera-facing ribbon that widens with age, so it reads as a comet rather
## than a dot on a thin line. The comet rides the spacetime sheet visually, and passing gravitational
## waves distort its head.
##
## A captured comet (state HELD) stays visible, circling in the holder's accretion disk: it was
## caught outside the horizon, not eaten, so the player sees where it is until it is flung out.

const SHEET_FOLLOW := 0.55
const HOVER := 0.2
const TELEPORT_DISTANCE := 2.0
## Captured: orbit radius in horizon radii (at the outer rim of the disk drawn by BlackHoleView,
## 1.4–3.0, so the bright disk does not wash it out),
## angular speed (rad/s) and size of the comet while it circles.
const ORBIT_RADII := 3.1
const ORBIT_SPIN := 7.0
const ORBIT_SCALE := 0.8

@export var core_color: Color = Color("ffffff")
@export var coma_size: float = 1.2
## Tail samples, one per frame. Short on purpose: a long thin trail reads as a squiggle.
@export var tail_length: int = 28
## Tail width at the nucleus and at its far end (units).
@export var tail_width_head: float = 0.3
@export var tail_width_end: float = 1.4
@export var tail_alpha: float = 0.85

var _coma_color: Color
var _tail_color: Color
var _tail_points := PackedVector3Array()
var _tail_mesh := ImmediateMesh.new()
var _tail_material: StandardMaterial3D
## Tail width factor: narrower while the comet circles in a disk.
var _tail_scale: float = 1.0

@onready var _core: MeshInstance3D = $Core
@onready var _coma: MeshInstance3D = $Coma
@onready var _tail: MeshInstance3D = $Tail


func _ready() -> void:
	_core.material_override = ViewMaterials.unshaded(core_color)
	_tail_material = ViewMaterials.vertex_colored(true)
	_tail.mesh = _tail_mesh
	_tail.top_level = true


## The coma and tail colours. The standard palette's are pale green (real comas glow green,
## diatomic carbon, and it stands apart from both holes).
func setup(palette: Palette) -> void:
	_coma_color = palette.comet_coma
	_tail_color = palette.comet_tail
	_coma.material_override = _coma_material()


func update_from(sim: GravitySim) -> void:
	var comet: Comet = sim.comet
	visible = comet.state != Comet.State.RESPAWNING
	if not visible:
		_tail_points.clear()
		_tail_mesh.clear_surfaces()
		return

	var p: Vector3
	var size := 1.0
	if comet.state == Comet.State.HELD:
		p = _orbit_position(sim, sim.holes[comet.held_by])
		size = ORBIT_SCALE
		_tail_scale = ORBIT_SCALE * 0.5
	else:
		p = Vector3(
			comet.position.x, sim.sheet_height(comet.position) * SHEET_FOLLOW + HOVER, comet.position.y
		)
		_tail_scale = 1.0
	if not _tail_points.is_empty() and _tail_points[0].distance_to(p) > TELEPORT_DISTANCE:
		_tail_points.clear()  # served or spat: don't draw a tail across the field
	position = p
	var strain := SheetMath.wave_strain(Vector2(p.x, p.z), sim.waves, sim.time, sim.cfg)
	basis = strain * Basis.from_scale(Vector3.ONE * size)
	_face_coma(strain)
	_tail_points.insert(0, p)
	if _tail_points.size() > tail_length:
		_tail_points.resize(tail_length)
	_draw_tail()


## Turns the coma to the camera, then distorts it. A billboard material would ignore the strain.
func _face_coma(strain: Basis) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_coma.global_basis = strain * camera.global_basis


## Point on the captured comet's circle in `hole`'s disk: it starts on the side the comet came in
## on and keeps going round the same way, with or against the disk.
func _orbit_position(sim: GravitySim, hole: BlackHole) -> Vector3:
	var radius: float = sim.cfg.horizon_radius(hole.mass) * ORBIT_RADII
	var comet: Comet = sim.comet
	var angle: float = comet.capture_angle + comet.orbit_dir * ORBIT_SPIN * comet.hold_time
	var center := Vector3(
		hole.position.x, sim.sheet_height(hole.position) * SHEET_FOLLOW + HOVER, hole.position.y
	)
	return center + Vector3(cos(angle), 0.0, sin(angle)) * radius


func _coma_material() -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(_coma_color, 1.0))
	gradient.set_color(1, Color(_coma_color, 0.0))
	gradient.add_point(0.35, Color(_coma_color, 0.45))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var m := ViewMaterials.unshaded(Color.WHITE, true)
	m.albedo_texture = texture
	(_coma.mesh as QuadMesh).size = Vector2(coma_size, coma_size)
	return m


## Camera-facing triangle strip: wide and faint at the old end, narrow and bright at the nucleus.
func _draw_tail() -> void:
	_tail_mesh.clear_surfaces()
	var n: int = _tail_points.size()
	var camera := get_viewport().get_camera_3d()
	if n < 2 or camera == null:
		return
	var eye: Vector3 = camera.global_position
	_tail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _tail_material)
	for i in n:
		var t: float = float(i) / float(tail_length - 1)
		var along: Vector3 = _tail_points[maxi(i - 1, 0)] - _tail_points[mini(i + 1, n - 1)]
		var side: Vector3 = along.cross(eye - _tail_points[i]).normalized()
		var half_width: float = lerpf(tail_width_head, tail_width_end, t) * 0.5 * _tail_scale
		var fade: float = (1.0 - t) * (1.0 - t) * tail_alpha
		var color := Color(_tail_color.r * fade, _tail_color.g * fade, _tail_color.b * fade, fade)
		_tail_mesh.surface_set_color(color)
		_tail_mesh.surface_add_vertex(_tail_points[i] + side * half_width)
		_tail_mesh.surface_set_color(color)
		_tail_mesh.surface_add_vertex(_tail_points[i] - side * half_width)
	_tail_mesh.surface_end()
