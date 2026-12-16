extends TestCase
## Palette: the colour-blind safe palette keeps every pair of things the player must tell apart
## distinguishable under protan, deutan and tritan vision, and Settings hands it to the views.

const SETTINGS_SCRIPT := preload("res://src/autoload/settings.gd")
const TEST_CFG := "user://test_palette_settings.cfg"
const MATCH_SCENE := preload("res://src/game/match/match.tscn")
const MIN_DELTA_E := 40.0
## Machado, Oliveira and Fernandes 2009, severity 1.0, applied to linear RGB.
const PROTAN := [
	[0.152286, 1.052583, -0.204868],
	[0.114503, 0.786281, 0.099216],
	[-0.003882, -0.048116, 1.051998],
]
const DEUTAN := [
	[0.367322, 0.860646, -0.227968],
	[0.280085, 0.672501, 0.047413],
	[-0.011820, 0.042940, 0.968881],
]
const TRITAN := [
	[1.255528, -0.076749, -0.178779],
	[-0.078411, 0.930809, 0.147602],
	[0.004733, 0.691367, 0.303900],
]
const NORMAL := [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
const D65 := Vector3(0.95047, 1.0, 1.08883)

const STANDARD := preload("res://config/palettes/standard.tres")
const COLOUR_SAFE := preload("res://config/palettes/colour_safe.tres")


static func _to_linear(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func _simulate(color: Color, matrix: Array) -> Vector3:
	var rgb := Vector3(_to_linear(color.r), _to_linear(color.g), _to_linear(color.b))
	var out := Vector3()
	for i in 3:
		var row: Array = matrix[i]
		out[i] = clampf(row[0] * rgb.x + row[1] * rgb.y + row[2] * rgb.z, 0.0, 1.0)
	return out


static func _lab_f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 216.0 / 24389.0 else (24389.0 / 27.0 * t + 16.0) / 116.0


static func _lab(linear: Vector3) -> Vector3:
	var x := 0.4124564 * linear.x + 0.3575761 * linear.y + 0.1804375 * linear.z
	var y := 0.2126729 * linear.x + 0.7151522 * linear.y + 0.0721750 * linear.z
	var z := 0.0193339 * linear.x + 0.1191920 * linear.y + 0.9503041 * linear.z
	var fx := _lab_f(x / D65.x)
	var fy := _lab_f(y / D65.y)
	var fz := _lab_f(z / D65.z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


## CIE76 difference between two colours as seen through `matrix` (normal vision by default).
static func _delta_e(a: Color, b: Color, matrix: Array = NORMAL) -> float:
	return _lab(_simulate(a, matrix)).distance_to(_lab(_simulate(b, matrix)))


static func _distinct(p: Palette) -> Dictionary:
	return {
		"player": p.player,
		"opponent": p.opponent,
		"comet_coma": p.comet_coma,
		"grid_high": p.grid_high,
	}


func _check_pairs(p: Palette, label: String) -> void:
	var colors := _distinct(p)
	var names := colors.keys()
	var kinds := {"protan": PROTAN, "deutan": DEUTAN, "tritan": TRITAN}
	for i in names.size():
		for j in range(i + 1, names.size()):
			for kind: String in kinds:
				var de := _delta_e(colors[names[i]], colors[names[j]], kinds[kind])
				assert_true(
					de >= MIN_DELTA_E,
					"%s: %s vs %s under %s is dE %.1f" % [label, names[i], names[j], kind, de]
				)


func test_colour_safe_pairs_stay_apart_under_every_kind_of_colour_blindness() -> void:
	_check_pairs(COLOUR_SAFE, "colour_safe")


func test_standard_holes_are_already_apart_so_orange_and_cyan_stay() -> void:
	for kind: Array in [PROTAN, DEUTAN, TRITAN]:
		assert_true(_delta_e(STANDARD.player, STANDARD.opponent, kind) >= MIN_DELTA_E)
	assert_eq(COLOUR_SAFE.player, STANDARD.player)
	assert_eq(COLOUR_SAFE.opponent, STANDARD.opponent)


func test_the_simulation_tells_a_known_confusable_pair_apart_badly() -> void:
	# Guards the test code itself: pure red and green look alike to a protan, not to normal vision.
	var normal := _delta_e(Color.RED, Color.GREEN)
	var protan := _delta_e(Color.RED, Color.GREEN, PROTAN)
	assert_gt(normal, 100.0)
	assert_lt(protan, normal * 0.5)


func test_settings_pick_the_palette_and_round_trip_the_flag() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	assert_false(settings.get("colour_safe"), "off by default")
	assert_eq(settings.call("palette"), STANDARD)
	settings.set("colour_safe", true)
	assert_eq(settings.call("palette"), COLOUR_SAFE)
	settings.call("save_settings", TEST_CFG)
	var loaded := SETTINGS_SCRIPT.new() as Node
	loaded.call("load_settings", TEST_CFG)
	assert_true(loaded.get("colour_safe"), "saved value comes back")
	DirAccess.remove_absolute(TEST_CFG)
	settings.free()
	loaded.free()


func _match_with(colour_safe: bool) -> Match:
	Settings.colour_safe = colour_safe
	var node := MATCH_SCENE.instantiate() as Match
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func test_a_match_draws_with_the_chosen_palette() -> void:
	var before := Settings.colour_safe
	for safe in [false, true]:
		var palette := COLOUR_SAFE if safe else STANDARD
		var node := _match_with(safe)
		var disk := (node.get_node("PlayerHole/Disk") as MeshInstance3D).material_override
		assert_eq((disk as StandardMaterial3D).albedo_color, Color(palette.player, 0.75), "disk")
		var opp := (node.get_node("OpponentHole/Disk") as MeshInstance3D).material_override
		assert_eq((opp as StandardMaterial3D).albedo_color, Color(palette.opponent, 0.75), "opponent disk")
		var grid := (node.get_node("SpacetimeGrid") as MeshInstance3D).material_override as ShaderMaterial
		assert_eq(grid.get_shader_parameter("color_high"), palette.grid_high, "grid deep end")
		node.free()
	Settings.colour_safe = before
