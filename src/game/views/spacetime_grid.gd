class_name SpacetimeGrid
extends MeshInstance3D
## Spacetime grid: a triangle plane whose vertices are displaced on the GPU (spacetime_grid.gdshader).
## The shader draws the grid lines anti-aliased in the fragment stage, so the mesh only needs a
## vertex per line crossing.
## Each frame we upload both holes' history ring buffers as a float texture
## so the shader can solve retarded positions per vertex. Wells are static, so they are
## uploaded once in `setup`.

## Must match MAX_WAVES in the shader.
const MAX_WAVES := 8
## Must match MAX_WELLS in the shader.
const MAX_WELLS := 4

@export var columns: int = 46
@export var rows: int = 80
@export var shader: Shader = preload("res://src/game/views/spacetime_grid.gdshader")

var _material: ShaderMaterial
var _image: Image
var _texture: ImageTexture
var _floats := PackedFloat32Array()


func setup(sim: GravitySim, palette: Palette) -> void:
	var cfg: SimConfig = sim.cfg
	var half_w: float = cfg.half_width + 0.1
	var half_l: float = cfg.goal_z + 0.2
	mesh = _build_plane(half_w, half_l)
	# Vertices move in the shader; give culling a box that contains the dip.
	custom_aabb = AABB(Vector3(-half_w, -3.5, -half_l), Vector3(half_w * 2.0, 5.0, half_l * 2.0))

	var capacity: int = sim.holes[0].history.capacity
	_floats.resize(capacity * 2 * 4)
	_image = Image.create_empty(capacity, 2, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)

	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("hole_history", _texture)
	_material.set_shader_parameter("history_capacity", capacity)
	_material.set_shader_parameter("fixed_dt", sim.fixed_dt)
	_material.set_shader_parameter("c_gravity", cfg.c_gravity)
	_material.set_shader_parameter("inv_c", cfg.inverse_c())
	_material.set_shader_parameter("retarded_iterations", cfg.retarded_iterations)
	_material.set_shader_parameter("wave_lifetime", cfg.wave_lifetime)
	_material.set_shader_parameter("field_half_length", half_l)
	_material.set_shader_parameter("field_half_width", half_w)
	_material.set_shader_parameter("grid_cells", Vector2(columns, rows))
	_material.set_shader_parameter("color_low", palette.grid_low)
	_material.set_shader_parameter("color_mid", palette.grid_mid)
	_material.set_shader_parameter("color_high", palette.grid_high)
	var wells := cfg.well_data()
	_material.set_shader_parameter("well_count", wells.size())
	wells.resize(MAX_WELLS)  # new entries are zero
	_material.set_shader_parameter("wells", wells)
	material_override = _material


func update_from(sim: GravitySim) -> void:
	var h0: HoleHistory = sim.holes[0].history
	var cap: int = h0.capacity
	for row in 2:
		var samples: PackedVector3Array = sim.holes[row].history.samples
		var base: int = row * cap * 4
		for i in cap:
			var s: Vector3 = samples[i]
			_floats[base + i * 4] = s.x
			_floats[base + i * 4 + 1] = s.y
			_floats[base + i * 4 + 2] = s.z
	_image.set_data(cap, 2, false, Image.FORMAT_RGBAF, _floats.to_byte_array())
	_texture.update(_image)

	_material.set_shader_parameter("history_head", h0.head)
	_material.set_shader_parameter("history_count", h0.count)
	_material.set_shader_parameter("now", sim.time)
	var packed := PackedVector4Array()
	for w in sim.waves:
		packed.append(w)
	var count: int = packed.size()
	packed.resize(MAX_WAVES)  # new entries are zero

	_material.set_shader_parameter("waves", packed)
	_material.set_shader_parameter("wave_count", count)


func _build_plane(half_w: float, half_l: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in rows + 1:
		for i in columns + 1:
			var x: float = -half_w + 2.0 * half_w * float(i) / float(columns)
			var z: float = -half_l + 2.0 * half_l * float(j) / float(rows)
			verts.append(Vector3(x, 0.0, z))
			if i < columns and j < rows:
				var k: int = j * (columns + 1) + i
				indices.append_array([k, k + 1, k + columns + 1, k + 1, k + columns + 2, k + columns + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
