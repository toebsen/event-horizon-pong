extends TestCase
## The signature mechanic: gravity reaches a point only after distance / c.

const DT := 1.0 / 60.0


func _record_ticks(hole: BlackHole, ticks: int) -> void:
	for _i in ticks:
		hole.record()


func test_pull_points_at_source_and_scales_with_mass() -> void:
	var a := GravitySim.pull(Vector2.ZERO, Vector3(2.0, 0.0, 40.0), 1.0, 0.0)
	var b := GravitySim.pull(Vector2.ZERO, Vector3(2.0, 0.0, 80.0), 1.0, 0.0)
	assert_gt(a.x, 0.0, "attractive")
	assert_almost(a.y, 0.0)
	assert_almost(b.x / a.x, 2.0, 0.0001, "linear in mass")
	var far := GravitySim.pull(Vector2.ZERO, Vector3(4.0, 0.0, 40.0), 1.0, 0.0)
	assert_almost(a.x / far.x, 4.0, 0.0001, "inverse square")


func test_change_arrives_after_light_travel_time() -> void:
	var cfg := make_config()
	var sim := GravitySim.new(cfg, DT)
	var hole: BlackHole = sim.holes[0]
	hole.position = Vector2(0.0, 6.0)
	_record_ticks(hole, 120)
	var probe := Vector2(0.0, -4.0)  # 10 units away → 1.0 s delay at c = 10

	# Teleport the hole 3 units sideways.
	hole.position = Vector2(3.0, 6.0)
	_record_ticks(hole, 1)
	assert_almost(sim.retarded_state(hole, probe).x, 0.0, 0.01, "probe still feels the old position")

	_record_ticks(hole, 30)  # 0.5 s later: still in flight
	assert_almost(sim.retarded_state(hole, probe).x, 0.0, 0.01)

	_record_ticks(hole, 40)  # ~1.18 s after the move: information has arrived
	assert_almost(sim.retarded_state(hole, probe).x, 3.0, 0.01)


func test_nearby_points_learn_sooner() -> void:
	var sim := GravitySim.new(make_config(), DT)
	var hole: BlackHole = sim.holes[0]
	hole.position = Vector2(0.0, 6.0)
	_record_ticks(hole, 120)
	hole.position = Vector2(2.0, 6.0)
	_record_ticks(hole, 20)  # 0.33 s
	assert_almost(sim.retarded_state(hole, Vector2(1.0, 5.0)).x, 2.0, 0.01, "close probe updated")
	assert_almost(sim.retarded_state(hole, Vector2(0.0, -4.0)).x, 0.0, 0.01, "far probe not yet")


func test_mass_changes_propagate_too() -> void:
	var sim := GravitySim.new(make_config(), DT)
	var hole: BlackHole = sim.holes[0]
	_record_ticks(hole, 120)
	hole.mass = 80.0
	_record_ticks(hole, 1)
	var far := Vector2(hole.position.x, hole.position.y - 10.0)
	assert_almost(sim.retarded_state(hole, far).z, 40.0, 0.01)
