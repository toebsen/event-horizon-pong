extends Node
## Campaign progress (autoload "Progress"), persisted to user://progress.cfg. Kept apart from
## Settings: resetting the player's choices must not wipe their stars.

const PATH := "user://progress.cfg"
const SECTION := "stars"

var model := CampaignProgress.new()
## Where `load_progress` and `save_progress` read and write by default. Tests point it elsewhere.
var path: String = PATH


func _ready() -> void:
	load_progress()


func load_progress(from: String = path) -> void:
	var file := ConfigFile.new()
	var data := {}
	if file.load(from) == OK and file.has_section(SECTION):
		for key in file.get_section_keys(SECTION):
			data[key] = file.get_value(SECTION, key)
	model = CampaignProgress.from_dict(data)


func save_progress(to: String = path) -> void:
	var file := ConfigFile.new()
	var data := model.to_dict()
	for id: StringName in data:
		file.set_value(SECTION, id, data[id])
	file.save(to)
