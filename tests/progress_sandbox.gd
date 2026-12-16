class_name ProgressSandbox
extends RefCounted
## Points the Progress autoload at an empty model and a scratch file, so a test never touches the
## player's stars. Separate from `TestCase`: the test runner compiles that before the autoloads exist.

const PATH := "user://test_progress_isolated.cfg"

var _real_path: String
var _real_model: CampaignProgress
var _real_daily: DailyProgress


func begin() -> void:
	_real_path = Progress.path
	_real_model = Progress.model
	_real_daily = Progress.daily
	Progress.path = PATH
	DirAccess.remove_absolute(PATH)
	Progress.load_progress()  # empty, and writable whatever state the real file is in


func end() -> void:
	Progress.path = _real_path
	Progress.load_progress()  # re-checks that the real file can be read
	Progress.model = _real_model
	Progress.daily = _real_daily
	DirAccess.remove_absolute(PATH)
