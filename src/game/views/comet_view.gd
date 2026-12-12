class_name CometView
extends Node3D
## Comet core + fading trail. The comet rides the spacetime sheet visually.

const TRAIL_LENGTH := 60
const SHEET_FOLLOW := 0.55
const HOVER := 0.2
const TELEPORT_DISTANCE := 2.0

@export var core_color: Color = Color("fff1c4")
@export var trail_color: Color = Color(1.0, 0.85, 0.6)

var _trail_points := PackedVector3Array()
var _trail_mesh := ImmediateMesh.new()
var _trail_material: StandardMaterial3D

@onready var _core: MeshInstance3D = $Core
@onready var _trail: MeshInstance3D = $Trail


func _ready() -> void:
	_core.material_override = ViewMaterials.unshaded(core_color)
	_trail_material = ViewMaterials.vertex_colored(true)
	_trail.mesh = _trail_mesh
	_trail.top_level = true


func update_from(sim: GravitySim) -> void:
	var comet: Comet = sim.comet
	visible = comet.is_free()
	if not visible:
		_trail_points.clear()
		_trail_mesh.clear_surfaces()
		return

	var p := Vector3(
		comet.position.x, sim.sheet_height(comet.position) * SHEET_FOLLOW + HOVER, comet.position.y
	)
	if not _trail_points.is_empty() and _trail_points[0].distance_to(p) > TELEPORT_DISTANCE:
		_trail_points.clear()  # served or spat: don't draw a line across the field
	position = p
	_trail_points.insert(0, p)
	if _trail_points.size() > TRAIL_LENGTH:
		_trail_points.resize(TRAIL_LENGTH)
	_draw_trail()


func _draw_trail() -> void:
	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _trail_material)
	var n: int = _trail_points.size()
	for i in n:
		var f: float = 1.0 - float(i) / float(TRAIL_LENGTH)
		_trail_mesh.surface_set_color(Color(trail_color.r * f, trail_color.g * f, trail_color.b * f, f))
		_trail_mesh.surface_add_vertex(_trail_points[i])
	_trail_mesh.surface_end()
