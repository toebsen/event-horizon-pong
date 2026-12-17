class_name BlackHoleView
extends Node3D
## Visual for one BlackHole: black core, photon ring, spinning accretion disk, a faint Einstein ring,
## a "ghost" ring at the retarded position felt by the comet, and an aim line
## while holding a captured comet. Passing gravitational waves distort it.
## Reads simulation state; never writes it.

const DISK_SHADER := preload("res://src/game/views/accretion_disk.gdshader")
const EINSTEIN_SHADER := preload("res://src/game/views/einstein_ring.gdshader")
const DISK_SPIN := 1.5
const DISK_SPIN_HOLDING := 6.0
const AIM_LENGTH := 2.6
## Tilt of the disk and both rings towards the camera (rad), and how flat the rings are drawn.
const TILT := 0.25
const RING_FLATTEN := 0.15
## Peak brightness of the soft Einstein ring glow just outside the disk.
const EINSTEIN_RING_STRENGTH := 0.18

@export var show_aim: bool = false

var _disk_material: ShaderMaterial
var _disk_phase: float = 0.0
var _instant_gravity: bool = false
var _aim_mesh := ImmediateMesh.new()
var _aim_material: StandardMaterial3D

@onready var _core: MeshInstance3D = $Core
@onready var _photon: MeshInstance3D = $PhotonRing
@onready var _disk: MeshInstance3D = $Disk
@onready var _einstein: MeshInstance3D = $EinsteinRing
@onready var _ghost: MeshInstance3D = $Ghost
@onready var _aim: MeshInstance3D = $AimLine


func _ready() -> void:
	for ring in [_photon, _einstein]:
		(ring as MeshInstance3D).rotation.x = TILT
		(ring as MeshInstance3D).scale.y = RING_FLATTEN
	_disk.rotation.x = TILT
	_disk.scale.y = 0.06
	_ghost.top_level = true
	_ghost.scale = Vector3(1.0, 0.1, 1.0)
	_aim.mesh = _aim_mesh
	_aim.top_level = true


## The hole's colour, the rules and the materials, read once. Without horizons the hole is a
## glowing Newtonian mass: no photon ring, no disk, and a core in the hole's own colour, drawn
## at its usual size, so it stays visible on the dark field. With instant gravity there is no
## delayed position, so no ghost ring.
func setup(cfg: SimConfig, color: Color) -> void:
	_instant_gravity = cfg.instant_gravity
	_photon.material_override = ViewMaterials.unshaded(Color(1, 1, 1, 0.95), true)
	_disk_material = ShaderMaterial.new()
	_disk_material.shader = DISK_SHADER
	_disk_material.set_shader_parameter(&"disk_color", color)
	_disk.material_override = _disk_material
	_ghost.material_override = ViewMaterials.unshaded(Color(color, 0.7), true)
	_aim_material = ViewMaterials.unshaded(color.lightened(0.3), true)
	_core.material_override = ViewMaterials.unshaded(Color.BLACK if cfg.horizons else color)
	var einstein_material := ShaderMaterial.new()
	einstein_material.shader = EINSTEIN_SHADER
	einstein_material.set_shader_parameter(&"ring_color", color.lerp(Color.WHITE, 0.4))
	einstein_material.set_shader_parameter(&"strength", EINSTEIN_RING_STRENGTH)
	_einstein.material_override = einstein_material
	_photon.visible = cfg.horizons
	_einstein.visible = cfg.horizons
	_disk.visible = cfg.horizons


func update_from(sim: GravitySim, hole_index: int, delta: float) -> void:
	var hole: BlackHole = sim.holes[hole_index]
	var comet: Comet = sim.comet
	var holding: bool = comet.state == Comet.State.HELD and comet.held_by == hole_index

	position = Vector3(hole.position.x, sim.sheet_height(hole.position) * 0.55 + 0.1, hole.position.y)
	var strain := SheetMath.wave_strain(hole.position, sim.waves_hitting(hole), sim.time, sim.cfg)
	basis = strain * Basis.from_scale(Vector3.ONE * sim.cfg.horizon_radius(hole.mass))
	_disk_phase = fposmod(_disk_phase + (DISK_SPIN_HOLDING if holding else DISK_SPIN) * delta, TAU)
	_disk_material.set_shader_parameter(&"spin_phase", _disk_phase)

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
