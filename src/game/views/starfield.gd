class_name Starfield
extends MeshInstance3D
## Static point-cloud backdrop.

@export var star_count: int = 1400
@export var star_color: Color = Color(0.53, 0.6, 1.0, 0.7)
@export var point_size: float = 2.0
@export var seed_value: int = 7


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := PackedVector3Array()
	for _i in star_count:
		var u: float = rng.randf_range(-1.0, 1.0)
		var theta: float = rng.randf() * TAU
		var r: float = rng.randf_range(70.0, 110.0)
		var s: float = sqrt(1.0 - u * u)
		points.append(Vector3(r * s * cos(theta), absf(r * u) - 25.0, r * s * sin(theta)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	mesh = m
	var mat := ViewMaterials.unshaded(star_color, true)
	mat.use_point_size = true
	mat.point_size = point_size
	material_override = mat
