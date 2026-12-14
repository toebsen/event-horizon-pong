extends TestCase
## Settings: volume reaches the Master bus, and handedness moves the held hole to the side
## away from the thumb.

const SETTINGS_SCRIPT := preload("res://src/autoload/settings.gd")
const TEST_CFG := "user://test_settings.cfg"

var _bus: int
var _db_before: float
var _muted_before: bool


func before_each() -> void:
	_bus = AudioServer.get_bus_index(&"Master")
	_db_before = AudioServer.get_bus_volume_db(_bus)
	_muted_before = AudioServer.is_bus_mute(_bus)


func _restore_bus() -> void:
	AudioServer.set_bus_volume_db(_bus, _db_before)
	AudioServer.set_bus_mute(_bus, _muted_before)


func test_volume_sets_the_master_bus() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.set("master_volume", 0.5)
	settings.call("apply_audio")
	assert_almost(AudioServer.get_bus_volume_db(_bus), linear_to_db(0.5), 0.01, "half volume")
	assert_false(AudioServer.is_bus_mute(_bus))
	settings.set("master_volume", 0.0)
	settings.call("apply_audio")
	assert_true(AudioServer.is_bus_mute(_bus), "zero is silent")
	settings.set("master_volume", 1.0)
	settings.call("apply_audio")
	assert_almost(AudioServer.get_bus_volume_db(_bus), 0.0, 0.01, "full volume is unity")
	assert_false(AudioServer.is_bus_mute(_bus))
	settings.free()
	_restore_bus()


func test_audio_and_handedness_survive_a_save() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.set("master_volume", 0.25)
	settings.set("left_handed", true)
	settings.call("save_settings", TEST_CFG)
	var loaded := SETTINGS_SCRIPT.new() as Node
	loaded.call("load_settings", TEST_CFG)
	assert_almost(loaded.get("master_volume"), 0.25)
	assert_eq(loaded.get("left_handed"), true)
	settings.free()
	loaded.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_an_old_file_keeps_full_volume_and_right_hand() -> void:
	var old := ConfigFile.new()
	old.set_value("game", "difficulty", "easy")
	old.save(TEST_CFG)
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.call("load_settings", TEST_CFG)
	assert_almost(settings.get("master_volume"), 1.0)
	assert_eq(settings.get("left_handed"), false)
	settings.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_out_of_range_volume_is_clamped() -> void:
	var edited := ConfigFile.new()
	edited.set_value("audio", "master_volume", 7.0)
	edited.save(TEST_CFG)
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.call("load_settings", TEST_CFG)
	assert_almost(settings.get("master_volume"), 1.0)
	settings.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_first_run_is_true_once_and_survives_a_reload() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.set("tutorial_seen", false)
	assert_false(settings.get("tutorial_seen"), "a fresh player has not seen it")
	settings.call("save_settings", TEST_CFG)
	var first: bool = settings.call("take_first_run", TEST_CFG)
	assert_true(first, "first ask is the first run")
	assert_false(settings.call("take_first_run", TEST_CFG), "never again")
	settings.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_tutorial_seen_round_trips_and_old_files_default_to_unseen() -> void:
	var settings := SETTINGS_SCRIPT.new() as Node
	settings.set("tutorial_seen", true)
	settings.call("save_settings", TEST_CFG)
	var loaded := SETTINGS_SCRIPT.new() as Node
	loaded.call("load_settings", TEST_CFG)
	assert_true(loaded.get("tutorial_seen"), "seen flag persisted")
	assert_false(loaded.call("take_first_run", TEST_CFG), "a reloaded player is not a first-timer")
	var old := ConfigFile.new()
	old.set_value("game", "difficulty", "easy")
	old.save(TEST_CFG)
	var legacy := SETTINGS_SCRIPT.new() as Node
	legacy.call("load_settings", TEST_CFG)
	assert_false(legacy.get("tutorial_seen"), "old file has no flag")
	settings.free()
	loaded.free()
	legacy.free()
	DirAccess.remove_absolute(TEST_CFG)
