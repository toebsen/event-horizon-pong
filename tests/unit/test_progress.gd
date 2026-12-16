extends TestCase
## Campaign progress: stars add up across attempts, unlocks follow from them, and the file
## survives a round trip and a hand edit.

const PROGRESS_SCRIPT := preload("res://src/autoload/progress.gd")
const TEST_CFG := "user://test_progress.cfg"


## Chapter A with a1, a2 and chapter B with b1.
func _staged() -> CampaignDef:
	var a := ChapterDef.new()
	a.levels = [_level(&"a1"), _level(&"a2")]
	var b := ChapterDef.new()
	b.levels = [_level(&"b1")]
	var campaign := CampaignDef.new()
	campaign.chapters = [a, b]
	return campaign


func _level(id: StringName) -> LevelDef:
	var level := LevelDef.new()
	level.id = id
	return level


## A progress node on the scratch file.
func _node(model: CampaignProgress = null) -> Node:
	var node := PROGRESS_SCRIPT.new() as Node
	node.set("path", TEST_CFG)
	if model != null:
		node.set("model", model)
	return node


func _roundtrip(model: CampaignProgress) -> CampaignProgress:
	var saver := _node(model)
	saver.call("save_progress")
	var loader := _node()
	loader.call("load_progress")
	var loaded: CampaignProgress = loader.get("model")
	saver.free()
	loader.free()
	DirAccess.remove_absolute(TEST_CFG)
	return loaded


func test_stars_from_separate_attempts_add_up() -> void:
	var progress := CampaignProgress.new()
	assert_eq(progress.stars(&"a1"), 0, "unknown level")
	assert_true(progress.record(&"a1", 0b011), "first stars are an improvement")
	assert_true(progress.record(&"a1", 0b100), "a new star")
	assert_eq(progress.stars(&"a1"), 0b111)
	assert_false(progress.record(&"a1", 0b001), "nothing new")
	assert_eq(progress.stars(&"a1"), 0b111)


func test_the_first_level_is_open_and_the_next_needs_a_star() -> void:
	var campaign := _staged()
	var progress := CampaignProgress.new()
	assert_true(progress.is_unlocked(campaign, campaign.levels()[0]), "first level open")
	assert_false(progress.is_unlocked(campaign, campaign.levels()[1]), "second is locked")
	progress.record(&"a1", 0b001)
	assert_true(progress.is_unlocked(campaign, campaign.levels()[1]), "a win opens the next")
	assert_false(progress.is_unlocked(campaign, campaign.levels()[2]), "but not the one after")


func test_unlocking_crosses_a_chapter_boundary() -> void:
	var campaign := _staged()
	var progress := CampaignProgress.new()
	progress.record(&"a1", 0b001)
	progress.record(&"a2", 0b001)
	assert_true(progress.is_unlocked(campaign, campaign.levels()[2]), "chapter B opens")


func test_a_level_outside_the_campaign_is_locked() -> void:
	assert_false(CampaignProgress.new().is_unlocked(_staged(), _level(&"elsewhere")))


func test_progress_survives_a_save_and_an_unknown_id_is_kept() -> void:
	var progress := CampaignProgress.new()
	progress.record(&"a1", 0b101)
	progress.record(&"removed_level", 0b010)
	var loaded := _roundtrip(progress)
	assert_eq(loaded.stars(&"a1"), 0b101)
	assert_eq(loaded.stars(&"removed_level"), 0b010)


func test_a_missing_file_is_empty_progress() -> void:
	DirAccess.remove_absolute(TEST_CFG)
	var loader := _node()
	loader.call("load_progress")
	var loaded: CampaignProgress = loader.get("model")
	assert_eq(loaded.to_dict().size(), 0)
	loader.free()


func test_a_hand_edited_file_loses_only_its_bad_entries() -> void:
	var edited := ConfigFile.new()
	edited.set_value("stars", "a1", 0b011)
	edited.set_value("stars", "a2", "lots")
	edited.set_value("stars", "b1", -1)
	edited.save(TEST_CFG)
	var loader := _node()
	loader.call("load_progress")
	var loaded: CampaignProgress = loader.get("model")
	assert_eq(loaded.stars(&"a1"), 0b011, "the good entry stays")
	assert_eq(loaded.stars(&"a2"), 0, "a string is ignored")
	assert_eq(loaded.stars(&"b1"), 0, "a negative is ignored")
	loader.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_the_autoload_exists_and_opens_the_first_real_level() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var node := tree.root.get_node_or_null("Progress")
	assert_true(node != null, "Progress autoload is registered")
	var campaign := load("res://config/campaign/campaign.tres") as CampaignDef
	assert_true(CampaignProgress.new().is_unlocked(campaign, campaign.levels()[0]))


## A file that cannot be parsed would block saving forever, so it is kept as a backup and progress
## starts over.
func test_a_corrupt_file_is_backed_up_and_progress_can_be_saved() -> void:
	var bad := "[stars\na1 = = =\n"
	var garbage := FileAccess.open(TEST_CFG, FileAccess.WRITE)
	garbage.store_string(bad)
	garbage.close()
	var node := _node()
	node.call("load_progress")
	var model: CampaignProgress = node.get("model")
	model.record(&"a1", 0b001)
	assert_true(node.call("save_progress"), "saves again")
	assert_eq(FileAccess.get_file_as_string(TEST_CFG + ".bak"), bad, "the broken file is kept")
	node.call("load_progress")
	assert_eq(int((node.get("model") as CampaignProgress).stars(&"a1")), 1, "the new save loads")
	node.free()
	DirAccess.remove_absolute(TEST_CFG)
	DirAccess.remove_absolute(TEST_CFG + ".bak")


func test_a_missing_file_can_be_saved() -> void:
	DirAccess.remove_absolute(TEST_CFG)
	var node := _node()
	node.call("load_progress")
	assert_true(node.call("save_progress"), "a first save is fine")
	assert_true(FileAccess.file_exists(TEST_CFG))
	node.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_a_failed_write_is_reported() -> void:
	var node := _node()
	node.set("path", "user://no_such_directory/progress.cfg")
	assert_false(node.call("save_progress"), "the folder does not exist")
	node.free()


func test_daily_stars_add_up_per_day() -> void:
	var daily := DailyProgress.new()
	assert_eq(daily.stars(20803), 0, "a day never played")
	assert_true(daily.record(20803, 0b001))
	assert_true(daily.record(20803, 0b100), "a new star")
	assert_false(daily.record(20803, 0b001), "nothing new")
	assert_eq(daily.stars(20803), 0b101)
	assert_eq(daily.stars(20804), 0, "another day is separate")


func test_daily_stars_survive_a_save_next_to_the_campaign_stars() -> void:
	var saver := _node()
	(saver.get("model") as CampaignProgress).record(&"a1", 0b011)
	(saver.get("daily") as DailyProgress).record(20803, 0b101)
	saver.call("save_progress")
	var loader := _node()
	loader.call("load_progress")
	assert_eq((loader.get("daily") as DailyProgress).stars(20803), 0b101)
	assert_eq((loader.get("model") as CampaignProgress).stars(&"a1"), 0b011)
	saver.free()
	loader.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_a_hand_edited_daily_section_loses_only_its_bad_entries() -> void:
	var edited := ConfigFile.new()
	edited.set_value("daily", "20803", 0b011)
	edited.set_value("daily", "yesterday", 0b111)
	edited.set_value("daily", "20804", "lots")
	edited.set_value("daily", "20805", -1)
	edited.save(TEST_CFG)
	var loader := _node()
	loader.call("load_progress")
	var daily: DailyProgress = loader.get("daily")
	assert_eq(daily.stars(20803), 0b011, "the good entry stays")
	assert_eq(daily.to_dict().size(), 1, "the other three are dropped")
	loader.free()
	DirAccess.remove_absolute(TEST_CFG)
