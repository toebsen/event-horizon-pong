extends Node
## Menu theme (autoload "MenuMusic"). One looping player that survives scene changes, so the song
## carries on from the main menu through the campaign, match settings and settings screens.
## Every menu screen calls `play()` (it never restarts a running song); `Match` fades it out
## because the match brings its own score.

const CONFIG_PATH := "res://config/audio/default_audio.tres"

var config: AudioConfig = load(CONFIG_PATH)

var _player := AudioStreamPlayer.new()
var _fade: Tween


func _ready() -> void:
	_player.stream = config.menu_theme
	_player.volume_db = config.menu_theme_volume_db
	add_child(_player)


## Starts the theme if it is not playing; cancels a running fade and restores the volume.
func play() -> void:
	_kill_fade()
	_player.volume_db = config.menu_theme_volume_db
	if not _player.playing:
		_player.play()


## Fades to silence over `seconds`, then stops.
func fade_out(seconds: float) -> void:
	if not _player.playing:
		return
	_kill_fade()
	_fade = create_tween()
	_fade.tween_property(_player, "volume_db", -80.0, seconds)
	_fade.tween_callback(_player.stop)


func is_playing() -> bool:
	return _player.playing


func _kill_fade() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
