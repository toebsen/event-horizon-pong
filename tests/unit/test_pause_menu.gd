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


func test_enabling_again_brings_the_pause_button_back() -> void:
	var button := _menu.find_child("PauseButton") as Button
	_menu.enabled = false
	assert_false(button.visible, "hidden while disabled")
	_menu.enabled = true
	assert_true(button.visible, "shown again, e.g. after an intro card")
	_cleanup()


func test_android_back_pauses_during_the_match_and_leaves_after_it() -> void:
	var quits: Array[int] = [0]
	_menu.quit_requested.connect(func() -> void: quits[0] += 1)
	_menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_menu.is_open(), "back opens the pause menu mid-match")
	_menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_menu.is_open(), "back again resumes")
	assert_eq(quits[0], 0, "no quit during the match")
	_menu.enabled = false
	_menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(quits[0], 1, "after the match, back returns to the menu")
	assert_false(_tree.paused)
	_cleanup()


func _cleanup() -> void:
	_tree.paused = false
	_menu.free()
