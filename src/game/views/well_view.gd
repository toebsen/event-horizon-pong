class_name WellView
extends Node3D
## The fixed gravity wells of a level: a pale glowing body and a soft halo each, resting on the
## spacetime sheet. Passing gravitational waves distort them.
## Built once from `cfg.wells`. Reads simulation state; never writes it.

const BODY_COLOR := Color("e6dcff")
const HALO_COLOR := Color(0.75, 0.65, 1.0, 0.3)
const HALO_SCALE := 1.7
## Same placement as BlackHoleView: the body rides part of the way down the dent.
const SHEET_FOLLOW := 0.55
const HOVER := 0.1

var _bodies: Array[Node3D] = []
var _positions := PackedVector2Array()
var _radii := PackedFloat32Array()


func setup(cfg: SimConfig) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	for w in cfg.wells:
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.material_override = ViewMaterials.unshaded(BODY_COLOR)
		var halo := MeshInstance3D.new()
		halo.mesh = mesh
		halo.material_override = ViewMaterials.unshaded(HALO_COLOR, true)
		halo.scale = Vector3.ONE * HALO_SCALE
		body.add_child(halo)
		add_child(body)
		_bodies.append(body)
		_positions.append(w.position)
		_radii.append(w.radius)


func update_from(sim: GravitySim) -> void:
	for i in _bodies.size():
		var p: Vector2 = _positions[i]
		_bodies[i].position = Vector3(p.x, sim.sheet_height(p) * SHEET_FOLLOW + HOVER, p.y)
		var strain := SheetMath.wave_strain(p, sim.waves, sim.time, sim.cfg)
		_bodies[i].basis = strain * Basis.from_scale(Vector3.ONE * _radii[i])
