extends TestCase
## Pause menu: freezes the match, and never leaves the tree paused when handing control back.

const PAUSE_SCENE := preload("res://src/game/pause/pause_menu.tscn")

var _tree: SceneTree
var _menu: PauseMenu


func before_each() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	_menu = PAUSE_SCENE.instantiate() as PauseMenu
	_tree.root.add_child(_menu)


func test_pause_freezes_tree_and_resume_unfreezes() -> void:
	_menu.pause()
	assert_true(_tree.paused, "tree paused")
	assert_true(_menu.is_open(), "overlay shown")
	_menu.resume()
	assert_false(_tree.paused, "tree running again")
	assert_false(_menu.is_open(), "overlay hidden")
	_cleanup()


func test_pause_action_toggles() -> void:
	_menu.toggle()
	assert_true(_tree.paused)
	_menu.toggle()
	assert_false(_tree.paused)
	_cleanup()


func test_restart_and_quit_unpause_before_leaving() -> void:
	var seen: Array[String] = []
	_menu.restart_requested.connect(func() -> void: seen.append("restart:%s" % _tree.paused))
	_menu.quit_requested.connect(func() -> void: seen.append("quit:%s" % _tree.paused))
	_menu.pause()
	(_menu.find_child("RestartButton") as Button).pressed.emit()
	_menu.pause()
	(_menu.find_child("QuitButton") as Button).pressed.emit()
	assert_eq(seen, ["restart:false", "quit:false"] as Array[String])
	_cleanup()


func test_cannot_pause_after_match_over() -> void:
	_menu.pause()
	_menu.enabled = false
	assert_false(_tree.paused, "disabling resumes")
	_menu.pause()
	assert_false(_tree.paused, "stays unpaused once disabled")
	_cleanup()


func _cleanup() -> void:
	_tree.paused = false
	_menu.free()
