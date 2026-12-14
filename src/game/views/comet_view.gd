class_name CometView
extends Node3D
## Comet: a bright nucleus inside a glowing coma, trailing a short dust tail that fans out and
## fades. The tail is a camera-facing ribbon that widens with age, so it reads as a comet rather
## than a dot on a thin line. The comet rides the spacetime sheet visually.

const SHEET_FOLLOW := 0.55
const HOVER := 0.2
const TELEPORT_DISTANCE := 2.0

@export var core_color: Color = Color("ffffff")
## Pale green: real comas glow green (diatomic carbon), and it stands apart from both holes.
@export var coma_color: Color = Color(0.72, 1.0, 0.86)
@export var coma_size: float = 1.2
@export var tail_color: Color = Color(0.7, 1.0, 0.88)
## Tail samples, one per frame. Short on purpose: a long thin trail reads as a squiggle.
@export var tail_length: int = 28
## Tail width at the nucleus and at its far end (units).
@export var tail_width_head: float = 0.3
@export var tail_width_end: float = 1.4
@export var tail_alpha: float = 0.85

var _tail_points := PackedVector3Array()
var _tail_mesh := ImmediateMesh.new()
var _tail_material: StandardMaterial3D

@onready var _core: MeshInstance3D = $Core
@onready var _coma: MeshInstance3D = $Coma
@onready var _tail: MeshInstance3D = $Tail


func _ready() -> void:
	_core.material_override = ViewMaterials.unshaded(core_color)
	_coma.material_override = _coma_material()
	_tail_material = ViewMaterials.vertex_colored(true)
	_tail.mesh = _tail_mesh
	_tail.top_level = true


func update_from(sim: GravitySim) -> void:
	var comet: Comet = sim.comet
	visible = comet.is_free()
	if not visible:
		_tail_points.clear()
		_tail_mesh.clear_surfaces()
		return

	var p := Vector3(
		comet.position.x, sim.sheet_height(comet.position) * SHEET_FOLLOW + HOVER, comet.position.y
	)
	if not _tail_points.is_empty() and _tail_points[0].distance_to(p) > TELEPORT_DISTANCE:
		_tail_points.clear()  # served or spat: don't draw a tail across the field
	position = p
	_tail_points.insert(0, p)
	if _tail_points.size() > tail_length:
		_tail_points.resize(tail_length)
	_draw_tail()


func _coma_material() -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(coma_color, 1.0))
	gradient.set_color(1, Color(coma_color, 0.0))
	gradient.add_point(0.35, Color(coma_color, 0.45))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var m := ViewMaterials.unshaded(Color.WHITE, true)
	m.albedo_texture = texture
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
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
		var half_width: float = lerpf(tail_width_head, tail_width_end, t) * 0.5
		var fade: float = (1.0 - t) * (1.0 - t) * tail_alpha
		var color := Color(tail_color.r * fade, tail_color.g * fade, tail_color.b * fade, fade)
		_tail_mesh.surface_set_color(color)
		_tail_mesh.surface_add_vertex(_tail_points[i] + side * half_width)
		_tail_mesh.surface_set_color(color)
		_tail_mesh.surface_add_vertex(_tail_points[i] - side * half_width)
	_tail_mesh.surface_end()
