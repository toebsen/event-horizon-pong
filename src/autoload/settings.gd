extends Node
## Player settings (autoload "Settings"), persisted to user://settings.cfg.

const PATH := "user://settings.cfg"
const AI_PROFILES := {
	"easy": "res://config/ai/easy.tres",
	"normal": "res://config/ai/normal.tres",
	"hard": "res://config/ai/hard.tres",
}

var difficulty: String = "normal"
var haptics_enabled: bool = true


func _ready() -> void:
	InputActions.ensure_registered()
	load_settings()


func ai_profile() -> AIProfile:
	var path: String = AI_PROFILES.get(difficulty, AI_PROFILES["normal"])
	return load(path) as AIProfile


func vibrate(duration_ms: int) -> void:
	if haptics_enabled:
		Input.vibrate_handheld(duration_ms)


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	difficulty = file.get_value("game", "difficulty", difficulty)
	haptics_enabled = file.get_value("game", "haptics", haptics_enabled)


func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "difficulty", difficulty)
	file.set_value("game", "haptics", haptics_enabled)
	file.save(PATH)
