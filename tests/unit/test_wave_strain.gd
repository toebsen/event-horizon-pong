extends TestCase
## Passing gravitational waves distort what they hit: sideways and vertically in opposite ways,
## never along the direction of travel, and only once they have arrived.

const DT := 1.0 / 60.0
## 4 units from a wave at the origin, along x.
const PROBE := Vector2(4.0, 0.0)
const HOLE_VIEW := preload("res://src/game/views/black_hole_view.tscn")


func _strain(p: Vector2, since_arrival: float, amplitude: float = 0.9, copies: int = 1) -> Basis:
	var cfg := make_config()
	var waves: Array[Vector4] = []
	for _i in copies:
		waves.append(Vector4(0.0, 0.0, 0.0, amplitude))
	return SheetMath.wave_strain(p, waves, p.length() / cfg.c_gravity + since_arrival, cfg)


func test_nothing_is_distorted_before_the_wave_arrives() -> void:
	assert_eq(_strain(PROBE, -0.01), Basis.IDENTITY)


func test_a_wave_distorts_only_across_its_travel() -> void:
	for angle: float in [0.0, 0.7, 2.0]:
		var travel := Vector3(cos(angle), 0.0, sin(angle))
		var sideways := Vector3(-travel.z, 0.0, travel.x)
		var b := _strain(PROBE.rotated(angle), 0.05)
		assert_lt((b * travel - travel).length(), 0.0001, "same length along the travel")
		var stretch: float = (b * sideways).length() - 1.0
		assert_gt(stretch, 0.05, "visibly stretched sideways")
		assert_almost(b.y.y, 1.0 - stretch, 0.0001, "squeezed vertically by the same share")


func test_a_hit_body_swings_both_ways_and_comes_to_rest() -> void:
	var widest := 1.0
	var narrowest := 1.0
	for i in 60:
		var width: float = _strain(PROBE, i * DT).z.z
		widest = maxf(widest, width)
		narrowest = minf(narrowest, width)
	assert_gt(widest, 1.05)
	assert_lt(narrowest, 0.95)
	assert_almost(_strain(PROBE, 1.5).z.z, 1.0, 0.01, "at rest again")


func test_a_farther_body_is_distorted_less() -> void:
	assert_lt(_strain(PROBE * 3.0, 0.05).z.z, _strain(PROBE, 0.05).z.z)


func test_the_source_is_not_distorted_by_its_own_wave() -> void:
	assert_eq(_strain(Vector2.ZERO, 0.05), Basis.IDENTITY)
	assert_almost(_strain(Vector2(0.02, 0.0), 0.05).z.z, 1.0, 0.01)


func test_many_strong_waves_never_turn_a_body_inside_out() -> void:
	for i in 30:
		var b := _strain(PROBE, i * DT, 5.0, 8)
		assert_gt(minf(b.y.y, b.z.z), 0.0)


func test_a_wave_distorts_the_drawn_hole() -> void:
	var view := HOLE_VIEW.instantiate() as BlackHoleView
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var sim := GravitySim.new(make_config(), DT)
	view.setup(sim.cfg, Color.WHITE)
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	hole.record()
	var radius: float = sim.cfg.horizon_radius(hole.mass)
	view.update_from(sim, GravitySim.PLAYER, DT)
	assert_almost(view.basis.x.length(), radius)
	sim.waves.append(Vector4(hole.position.x, hole.position.y - 4.0, 0.0, 0.9))
	sim.time = 4.0 / sim.cfg.c_gravity + 0.05
	view.update_from(sim, GravitySim.PLAYER, DT)
	assert_gt(view.basis.x.length(), radius * 1.05, "wider across the wave")
	assert_almost(view.basis.z.length(), radius, 0.001, "same along the wave")
	view.free()


func test_a_moving_hole_is_not_distorted_by_its_own_wave() -> void:
	var view := HOLE_VIEW.instantiate() as BlackHoleView
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var sim := GravitySim.new(make_config(), DT)
	view.setup(sim.cfg, Color.WHITE)
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	var start := hole.position
	var worst := 0.0
	sim.step(DT)
	for _i in 60:
		hole.target = start + Vector2(4.0, 0.0)
		sim.step(DT)
		view.update_from(sim, GravitySim.PLAYER, DT)
		var radius: float = sim.cfg.horizon_radius(hole.mass)
		worst = maxf(worst, absf(view.basis.z.length() / radius - 1.0))
	assert_gt(float(sim.waves.size()), 0.0, "the jerk sent a wave")
	assert_gt(start.distance_to(hole.position), 2.0, "the hole moved off")
	assert_lt(worst, 0.001, "its own wave left it alone")
	view.free()
