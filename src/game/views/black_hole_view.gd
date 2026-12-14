class_name BlackHoleView
extends Node3D
## Visual for one BlackHole: black core, photon ring, spinning accretion disk,
## a "ghost" ring at the retarded position felt by the comet, and an aim line
## while holding a captured comet. Reads simulation state; never writes it.

const DISK_SPIN := 1.5
const DISK_SPIN_HOLDING := 6.0
const AIM_LENGTH := 2.6

@export var color: Color = Color("ff8a3d")
@export var show_aim: bool = false

var _instant_gravity: bool = false
## Without horizons the hole has a fixed body radius (`SimConfig.body_radius`); 0 = scale with mass.
var _body_radius: float = 0.0
var _aim_mesh := ImmediateMesh.new()
var _aim_material: StandardMaterial3D

@onready var _core: MeshInstance3D = $Core
@onready var _photon: MeshInstance3D = $PhotonRing
@onready var _disk: MeshInstance3D = $Disk
@onready var _ghost: MeshInstance3D = $Ghost
@onready var _aim: MeshInstance3D = $AimLine


func _ready() -> void:
	_core.material_override = ViewMaterials.unshaded(Color.BLACK)
	_photon.material_override = ViewMaterials.unshaded(Color(1, 1, 1, 0.95), true)
	_photon.rotation.x = 0.25
	_photon.scale.y = 0.15
	var disk_color := color
	disk_color.a = 0.75
	_disk.material_override = ViewMaterials.unshaded(disk_color, true)
	_disk.rotation.x = 0.25
	_disk.scale.y = 0.06
	var ghost_color := color
	ghost_color.a = 0.7
	_ghost.material_override = ViewMaterials.unshaded(ghost_color, true)
	_ghost.top_level = true
	_ghost.scale = Vector3(1.0, 0.1, 1.0)
	_aim_material = ViewMaterials.unshaded(color.lightened(0.3), true)
	_aim.mesh = _aim_mesh
	_aim.top_level = true


## Reads the rules once. Without horizons the hole is a glowing Newtonian mass: no photon ring,
## no disk, and a core of the body's radius in the hole's own colour so it stays visible on the
## dark field. With
## instant gravity there is no delayed position, so no ghost ring.
func setup(cfg: SimConfig) -> void:
	_instant_gravity = cfg.instant_gravity
	if not cfg.horizons:
		_photon.visible = false
		_disk.visible = false
		_core.material_override = ViewMaterials.unshaded(color)
		_body_radius = cfg.body_radius


func update_from(sim: GravitySim, hole_index: int, delta: float) -> void:
	var hole: BlackHole = sim.holes[hole_index]
	var comet: Comet = sim.comet
	var holding: bool = comet.state == Comet.State.HELD and comet.held_by == hole_index

	position = Vector3(hole.position.x, sim.sheet_height(hole.position) * 0.55 + 0.1, hole.position.y)
	scale = Vector3.ONE * (_body_radius if _body_radius > 0.0 else sim.cfg.horizon_radius(hole.mass))
	_disk.rotate_object_local(Vector3.UP, (DISK_SPIN_HOLDING if holding else DISK_SPIN) * delta)

	_ghost.visible = false
	if comet.is_free() and not _instant_gravity:
		var s: Vector3 = sim.retarded_state(hole, comet.position)
		if Vector2(s.x, s.y).distance_to(hole.position) > 0.15:
			_ghost.visible = true
			_ghost.global_position = Vector3(s.x, 0.15, s.y)

	_aim_mesh.clear_surfaces()
	if show_aim and holding:
		var angle: float = sim.velocity_aim(hole_index)
		var dir := Vector2(sin(angle), cos(angle) * GravitySim.attack_dir(hole_index))
		var from := Vector3(hole.position.x, 0.3, hole.position.y)
		var to := from + Vector3(dir.x, 0.0, dir.y) * AIM_LENGTH
		_aim_material.albedo_color.a = 0.5 + 0.5 * sin(sim.time * 14.0)
		_aim_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _aim_material)
		_aim_mesh.surface_add_vertex(from)
		_aim_mesh.surface_add_vertex(to)
		_aim_mesh.surface_end()
