extends TestCase
## The captured comet on screen: it keeps circling the hole the way it flew in, from the side it
## came in on, whichever hole caught it.

const DT := 1.0 / 60.0
const COMET_VIEW := preload("res://src/game/views/comet_view.tscn")


## Flies a comet past hole `hole_index`, `miss` units beside its centre and then on into its capture
## radius, with both drifting sideways at `hole_speed`. Returns the angles (rad, field
## plane) the drawn comet turned by around the hole: x = in the last free frame, y = from the last
## free frame to the first captured one, z = in the captured frames that follow.
func _turns(hole_index: int, miss: float, hole_speed: float = 0.0) -> Vector3:
	var view := COMET_VIEW.instantiate() as CometView
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(Settings.palette())
	var sim := GravitySim.new(make_config(), DT)
	var hole: BlackHole = sim.holes[hole_index]
	var ahead := float(GravitySim.attack_dir(hole_index))
	sim.comet.state = Comet.State.FREE
	sim.comet.position = hole.position + Vector2(miss, 4.0 * ahead)
	sim.comet.velocity = Vector2(hole_speed, -9.0 * ahead)
	hole.velocity = Vector2(hole_speed, 0.0)
	var offsets := PackedVector2Array()
	var captured_at := -1
	for _i in 120:
		hole.target = hole.position + Vector2(hole_speed / sim.cfg.steer_gain, 0.0)
		sim.step(DT)
		view.update_from(sim)
		offsets.append(Vector2(view.position.x, view.position.z) - hole.position)
		if captured_at < 0 and sim.comet.state == Comet.State.HELD:
			captured_at = offsets.size() - 1
		if captured_at >= 0 and offsets.size() == captured_at + 6:
			break
	view.free()
	assert_gt(float(captured_at), 1.0, "the hole caught the comet")
	if captured_at < 2:
		return Vector3.ZERO
	return Vector3(
		offsets[captured_at - 2].angle_to(offsets[captured_at - 1]),
		offsets[captured_at - 1].angle_to(offsets[captured_at]),
		offsets[captured_at].angle_to(offsets[captured_at + 5])
	)


func test_a_captured_comet_keeps_turning_the_way_it_came_in() -> void:
	for hole_index: int in [GravitySim.PLAYER, GravitySim.OPPONENT]:
		for miss: float in [-0.6, 0.6]:
			for hole_speed: float in [-4.0, 0.0, 4.0]:
				var turns := _turns(hole_index, miss, hole_speed)
				var label := "hole %d, miss %.1f, hole speed %.0f" % [hole_index, miss, hole_speed]
				assert_gt(absf(turns.x), 0.01, label + ": it was turning before the capture")
				assert_eq(signf(turns.z), signf(turns.x), label + ": same way after the capture")


func test_a_captured_comet_starts_circling_where_it_came_in() -> void:
	for hole_index: int in [GravitySim.PLAYER, GravitySim.OPPONENT]:
		for miss: float in [-0.6, 0.6]:
			var turns := _turns(hole_index, miss)
			assert_lt(absf(turns.y), 1.0, "hole %d, miss %.1f: no jump round the hole" % [hole_index, miss])
