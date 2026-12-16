extends Node
## Campaign and daily anomaly progress (autoload "Progress"), persisted to user://progress.cfg.
## Kept apart from Settings: resetting the player's choices must not wipe their stars.

const PATH := "user://progress.cfg"
const SECTION := "stars"
const DAILY_SECTION := "daily"

## Best stars per campaign level.
var model := StarRecord.new()
## Best stars per UTC day of the daily anomaly (`DailyDef.day_id`).
var daily := StarRecord.new()
## The file `load_progress` and `save_progress` use. Tests and the screenshot tool point it elsewhere.
var path: String = PATH

## True when `path` exists but could not be read for a reason other than a parse error (a parse
## error is never fixed by waiting: the file is moved aside instead). Saving would overwrite stars
## that may still be on disk, so `save_progress` refuses until the game restarts.
var _unreadable := false


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var file := ConfigFile.new()
	var err := file.load(path)
	if err == ERR_PARSE_ERROR and _move_aside():
		err = ERR_FILE_NOT_FOUND
	_unreadable = err != OK and err != ERR_FILE_NOT_FOUND
	if _unreadable:
		push_warning("Progress: cannot read %s (%s); it will not be overwritten" % [path, error_string(err)])
	model = _read(file, err == OK, SECTION)
	daily = _read(file, err == OK, DAILY_SECTION)


## A file that cannot be parsed is kept as `<path>.bak` and progress starts empty, so the player
## is not locked out of saving for good. Returns false if it could not be moved.
func _move_aside() -> bool:
	var backup := path + ".bak"
	var err := DirAccess.rename_absolute(path, backup)
	if err == OK:
		push_warning("Progress: %s could not be parsed; kept as %s and started over" % [path, backup])
	return err == OK


## Writes the campaign and daily stars to `path`. Returns false, and warns, if it did not: the file
## was unreadable at load, or the write failed.
func save_progress() -> bool:
	if _unreadable:
		push_warning("Progress: %s was unreadable at load, so it is not overwritten" % path)
		return false
	var file := ConfigFile.new()
	_write(file, SECTION, model)
	_write(file, DAILY_SECTION, daily)
	var err := file.save(path)
	if err != OK:
		push_warning("Progress: cannot write %s (%s)" % [path, error_string(err)])
	return err == OK


static func _read(file: ConfigFile, loaded: bool, section: String) -> StarRecord:
	var data := {}
	if loaded and file.has_section(section):
		for key in file.get_section_keys(section):
			data[key] = file.get_value(section, key)
	return StarRecord.from_dict(data)


static func _write(file: ConfigFile, section: String, record: StarRecord) -> void:
	var data := record.to_dict()
	for id: StringName in data:
		file.set_value(section, id, data[id])
