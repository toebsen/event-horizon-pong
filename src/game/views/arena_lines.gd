class_name ArenaLines
extends MeshInstance3D
## Goal lines in the players' colours.


func setup(cfg: SimConfig, palette: Palette) -> void:
	var m := ImmediateMesh.new()
	var mat := ViewMaterials.vertex_colored(true)
	m.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for side: int in [1, -1]:
		var c: Color = palette.player if side == 1 else palette.opponent
		m.surface_set_color(c)
		m.surface_add_vertex(Vector3(-cfg.half_width, 0.02, cfg.goal_z * side))
		m.surface_set_color(c)
		m.surface_add_vertex(Vector3(cfg.half_width, 0.02, cfg.goal_z * side))
	m.surface_end()
	mesh = m
