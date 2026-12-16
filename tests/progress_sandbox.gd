class_name ProgressSandbox
extends RefCounted
## Points the Progress autoload at an empty model and a scratch file, so a test never touches the
## player's stars. Separate from `TestCase`: the test runner compiles that before the autoloads exist.

const PATH := "user://test_progress_isolated.cfg"

var _real_path: String
var _real_model: CampaignProgress


func begin() -> void:
	_real_path = Progress.path
	_real_model = Progress.model
	Progress.path = PATH
	Progress.model = CampaignProgress.new()


func end() -> void:
	Progress.path = _real_path
	Progress.model = _real_model
	DirAccess.remove_absolute(PATH)
