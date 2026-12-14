extends Node
## Campaign progress (autoload "Progress"), persisted to user://progress.cfg. Kept apart from
## Settings: resetting the player's choices must not wipe their stars.

const PATH := "user://progress.cfg"
const SECTION := "stars"

var model := CampaignProgress.new()
## The file `load_progress` and `save_progress` use. Tests and the screenshot tool point it elsewhere.
var path: String = PATH

## True when `path` exists but could not be read. Saving would overwrite stars that are still on
## disk, so `save_progress` refuses until the game restarts.
var _unreadable := false


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var file := ConfigFile.new()
	var err := file.load(path)
	_unreadable = err != OK and err != ERR_FILE_NOT_FOUND
	if _unreadable:
		push_warning("Progress: cannot read %s (%s); it will not be overwritten" % [path, error_string(err)])
	var data := {}
	if err == OK and file.has_section(SECTION):
		for key in file.get_section_keys(SECTION):
			data[key] = file.get_value(SECTION, key)
	model = CampaignProgress.from_dict(data)


## Writes the stars to `path`. Returns false, and warns, if it did not: the file was unreadable at
## load, or the write failed.
func save_progress() -> bool:
	if _unreadable:
		push_warning("Progress: %s was unreadable at load, so it is not overwritten" % path)
		return false
	var file := ConfigFile.new()
	var data := model.to_dict()
	for id: StringName in data:
		file.set_value(SECTION, id, data[id])
	var err := file.save(path)
	if err != OK:
		push_warning("Progress: cannot write %s (%s)" % [path, error_string(err)])
	return err == OK
