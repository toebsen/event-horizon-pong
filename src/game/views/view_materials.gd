class_name ViewMaterials
extends RefCounted
## Small factory for the unshaded/additive materials used by the neon look.


static func unshaded(color: Color, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


static func vertex_colored(additive: bool = true) -> StandardMaterial3D:
	var m := unshaded(Color.WHITE, additive)
	m.vertex_color_use_as_albedo = true
	return m
