class_name CampaignScreen
extends Control
## Level select: one section per chapter, one button per level with its stars. A level opens
## once the one before it has a star (`CampaignProgress.is_unlocked`). Built from
## `MatchSetup.CAMPAIGN` and `Progress.model` when it opens.

const SCREEN_SCENE := "res://src/game/menu/campaign_screen.tscn"
const CHAPTER_COLOR := Color("ff9a55")

@onready var _levels: VBoxContainer = %Levels
@onready var _back: Button = %BackButton


## Replaces the running scene with the campaign screen.
static func open(tree: SceneTree) -> void:
	var scene := load(SCREEN_SCENE) as PackedScene
	tree.change_scene_to_node(scene.instantiate())


## "★★☆": one star per goal of `level`, filled for each bit set in `mask`.
static func stars_text(level: LevelDef, mask: int) -> String:
	var text := ""
	for i in level.star_goals.size():
		text += "★" if mask & (1 << i) != 0 else "☆"
	return text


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
	(focus if focus != null else _back).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _level_button(campaign: CampaignDef, level: LevelDef) -> Button:
	var button := Button.new()
	button.name = level.id
	button.text = (
		"%s  %s  %s"
		% [campaign.number_of(level), level.title, stars_text(level, Progress.model.stars(level.id))]
	)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 72)
	button.add_theme_font_size_override("font_size", 28)
	button.disabled = not Progress.model.is_unlocked(campaign, level)
	button.pressed.connect(_play.bind(level))
	return button


func _play(level: LevelDef) -> void:
	Match.launch(get_tree(), MatchSetup.for_level(MatchSetup.DEFAULT_CONFIG, MatchSetup.CAMPAIGN, level))


func _leave() -> void:
	MainMenu.open(get_tree(), MainMenu.Page.ROOT)
