extends TestCase
## FieldCamera shake: a gravitational wave is felt when its front arrives at the listener (LIGO
## picture), weaker the farther it travelled, and touches map to the same field point while
## the view shakes.

const DT := 1.0 / 60.0
const SETTINGS_SCRIPT := preload("res://src/autoload/settings.gd")
const TEST_CFG := "user://test_field_camera_settings.cfg"


func _make_camera() -> FieldCamera:
	var cam := FieldCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(cam)
	return cam


func _sim_with_wave(origin: Vector2, amplitude: float) -> GravitySim:
	var sim := GravitySim.new(make_config(), DT)
	sim.waves.append(Vector4(origin.x, origin.y, 0.0, amplitude))
	return sim


## Advances the sim clock to `until` seconds in frames of DT, feeding the camera each frame.
## Returns the largest shake offset seen.
func _run(cam: FieldCamera, sim: GravitySim, listener: Vector2, until: float) -> float:
	var peak := 0.0
	while sim.time < until:
		sim.time += DT
		cam.update_from(sim, listener, DT)
		peak = maxf(peak, absf(cam.h_offset) + absf(cam.v_offset))
	return peak


func test_no_shake_before_the_wave_front_arrives() -> void:
	var cam := _make_camera()
	var sim := _sim_with_wave(Vector2(0.0, -8.0), 1.0)
	var listener := Vector2(0.0, 8.0)  # 16 units away: arrives at 1.6 s with c = 10
	assert_almost(_run(cam, sim, listener, 1.4), 0.0, 0.0001, "front still in flight")
	assert_almost(cam.trauma, 0.0)


func test_shake_after_the_wave_front_arrives() -> void:
	var cam := _make_camera()
	var sim := _sim_with_wave(Vector2(0.0, -8.0), 1.0)
	assert_gt(_run(cam, sim, Vector2(0.0, 8.0), 1.9), 0.01, "the wave arrived")


func test_farther_listener_feels_it_later_and_weaker() -> void:
	var near_cam := _make_camera()
	var far_cam := _make_camera()
	var near_sim := _sim_with_wave(Vector2.ZERO, 1.0)
	var far_sim := _sim_with_wave(Vector2.ZERO, 1.0)
	near_cam.update_from(near_sim, Vector2(0.0, 4.0), DT)
	far_cam.update_from(far_sim, Vector2(0.0, 12.0), DT)
	var near_peak := _run(near_cam, near_sim, Vector2(0.0, 4.0), 0.9)
	var far_peak := _run(far_cam, far_sim, Vector2(0.0, 12.0), 0.9)
	assert_gt(near_peak, 0.01, "near listener felt it by 0.9 s")
	assert_almost(far_peak, 0.0, 0.0001, "far listener: front arrives at 1.2 s")
	var far_peak_later := _run(far_cam, far_sim, Vector2(0.0, 12.0), 1.5)
	assert_gt(far_peak_later, 0.0, "far listener feels it later")
	assert_gt(near_cam.trauma + near_peak, far_peak_later, "and weaker")


func test_disabled_shake_never_offsets_the_view() -> void:
	var cam := _make_camera()
	cam.shake_enabled = false
	var sim := _sim_with_wave(Vector2(0.0, -8.0), 1.0)
	assert_almost(_run(cam, sim, Vector2(0.0, 8.0), 2.0), 0.0, 0.0001)
	assert_almost(cam.h_offset, 0.0)
	assert_almost(cam.v_offset, 0.0)


func test_shake_decays() -> void:
	var cam := _make_camera()
	var sim := _sim_with_wave(Vector2(0.0, 0.0), 1.0)
	_run(cam, sim, Vector2(0.0, 2.0), 0.4)
	assert_gt(cam.trauma, 0.0, "just hit")
	_run(cam, sim, Vector2(0.0, 2.0), 3.0)
	assert_almost(cam.trauma, 0.0, 0.0001, "settled")
	assert_almost(cam.h_offset, 0.0, 0.0001)


func test_instant_gravity_has_no_waves_and_no_shake() -> void:
	var cam := _make_camera()
	var cfg := make_config()
	cfg.instant_gravity = true
	var sim := GravitySim.new(cfg, DT)
	assert_almost(_run(cam, sim, Vector2(0.0, 8.0), 1.0), 0.0, 0.0001)


func test_touches_map_to_the_same_field_point_while_shaking() -> void:
	var cam := _make_camera()
	var screen := Vector2(300.0, 500.0)
	var still := cam.screen_to_field(screen, Vector2.ZERO)
	cam.h_offset = 0.3
	cam.v_offset = -0.2
	assert_gt(absf(cam.h_offset) + absf(cam.v_offset), 0.1, "really shaking")
	var shaken := cam.screen_to_field(screen, Vector2.ZERO)
	assert_almost(shaken.x, still.x, 0.0001, "x")
	assert_almost(shaken.y, still.y, 0.0001, "z")


func test_screen_shake_setting_survives_a_save() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	assert_true(settings.get("screen_shake"), "on by default")
	settings.set("screen_shake", false)
	settings.call("save_settings", TEST_CFG)
	var loaded := SETTINGS_SCRIPT.new() as Node
	loaded.call("load_settings", TEST_CFG)
	assert_false(loaded.get("screen_shake"), "saved value comes back")
	settings.free()
	loaded.free()
	DirAccess.remove_absolute(TEST_CFG)
