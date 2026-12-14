class_name CampaignScreen
extends Control
## Level select: one section per chapter, one button per level with its stars. A level opens
## once the one before it has a star (`CampaignProgress.is_unlocked`). Built from
## `MatchSetup.CAMPAIGN` and `Progress.model` when it opens.

const SCREEN_SCENE := "res://src/game/menu/campaign_screen.tscn"
const CHAPTER_COLOR := Color("ff9a55")
const STAR_SIZE := 30.0
const STAR_MARGIN := 24.0

@onready var _levels: VBoxContainer = %Levels
@onready var _back: Button = %BackButton


## Replaces the running scene with the campaign screen.
static func open(tree: SceneTree) -> void:
	var scene := load(SCREEN_SCENE) as PackedScene
	tree.change_scene_to_node(scene.instantiate())


func _ready() -> void:
	var campaign := MatchSetup.CAMPAIGN
	var focus: Button
	for chapter in campaign.chapters:
		var title := Label.new()
		title.text = chapter.title.to_upper()
		title.add_theme_font_size_override("font_size", 30)
		title.add_theme_color_override("font_color", CHAPTER_COLOR)
		_levels.add_child(title)
		for level in chapter.levels:
			var button := _level_button(campaign, level)
			_levels.add_child(button)
			if focus == null and not button.disabled and Progress.model.stars(level.id) == 0:
				focus = button
	_back.pressed.connect(_leave)
	# Android back is handled here (see `_notification`), so the engine must not quit on it.
	get_tree().set_quit_on_go_back(false)
	(focus if focus != null else _back).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _level_button(campaign: CampaignDef, level: LevelDef) -> Button:
	var button := Button.new()
	button.name = level.id
	button.text = "%s  %s" % [campaign.number_of(level), level.title]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 72)
	button.add_theme_font_size_override("font_size", 28)
	button.disabled = not Progress.model.is_unlocked(campaign, level)
	var stars := StarRow.new()
	stars.name = "Stars"
	stars.star_size = STAR_SIZE
	stars.configure(level.star_goals.size(), Progress.model.stars(level.id))
	button.add_child(stars)
	# Right-aligned and centred on the button, over its text row.
	stars.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	stars.offset_left = -stars.custom_minimum_size.x - STAR_MARGIN
	stars.offset_right = -STAR_MARGIN
	button.pressed.connect(_play.bind(level))
	return button


func _play(level: LevelDef) -> void:
	Match.launch(get_tree(), MatchSetup.campaign_level(level))


func _leave() -> void:
	MainMenu.open(get_tree(), MainMenu.Page.ROOT)
