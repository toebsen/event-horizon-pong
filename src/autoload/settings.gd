extends Node
## Player settings (autoload "Settings"), persisted to user://settings.cfg.
## Keys missing from an older file keep their defaults.

const PATH := "user://settings.cfg"
const AI_PROFILES := {
	"easy": "res://config/ai/easy.tres",
	"normal": "res://config/ai/normal.tres",
	"hard": "res://config/ai/hard.tres",
}
const OPTIONS := preload("res://config/match_options.tres")
## The game's own values: the defaults for the match options, so a fresh player's match is the
## designed one even after switching the physics lab on.
const DEFAULT_SIM := preload("res://config/default_sim_config.tres")
const STANDARD_PALETTE := preload("res://config/palettes/standard.tres")
const COLOUR_SAFE_PALETTE := preload("res://config/palettes/colour_safe.tres")

var difficulty: String = "normal"
var haptics_enabled: bool = true
## Colour-blind safe colours: the grid, comet and holes stay apart under every kind of colour
## blindness (see `Palette`).
var colour_safe: bool = false
## Shake the view when a gravitational wave reaches the player. Off for players sensitive to motion.
var screen_shake: bool = true
## Loudness of everything, 0 (silent) to 1, on the Master bus.
var master_volume: float = 1.0
## Right-handed players get the hole slightly left of the finger, left-handed ones to the right,
## so the thumb never covers it.
var left_handed: bool = false
## Score that ends a match.
var points_to_win: int = DEFAULT_SIM.points_to_win
## The "physics lab" toggle: only with it on does `c_gravity` apply.
var physics_lab: bool = false
## Speed of gravity picked with the lab slider (units/s).
var c_gravity: float = DEFAULT_SIM.c_gravity
## Whether the tutorial has been started once. The first launch starts it by itself.
var tutorial_seen: bool = false


func _ready() -> void:
	InputActions.ensure_registered()
	load_settings()
	apply_audio()


## The colours the game draws with, picked by `colour_safe`.
func palette() -> Palette:
	return COLOUR_SAFE_PALETTE if colour_safe else STANDARD_PALETTE


func ai_profile() -> AIProfile:
	var path: String = AI_PROFILES.get(difficulty, AI_PROFILES["normal"])
	return load(path) as AIProfile


## The match rules these settings ask for. With the lab off, gravity keeps the config's speed
## whatever the stored slider value is.
func match_rules() -> MatchRules:
	var rules := MatchRules.new()
	rules.points_to_win = points_to_win
	rules.c_gravity = c_gravity if physics_lab else 0.0
	return rules


## True exactly once: the first time it is asked, it sets `tutorial_seen`, saves, and returns true.
func take_first_run(path: String = PATH) -> bool:
	if tutorial_seen:
		return false
	mark_tutorial_seen(path)
	return true


func mark_tutorial_seen(path: String = PATH) -> void:
	tutorial_seen = true
	save_settings(path)


## Sets the Master bus loudness from `master_volume`.
func apply_audio() -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(bus, master_volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.001)))


func load_settings(path: String = PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	difficulty = file.get_value("game", "difficulty", difficulty)
	haptics_enabled = file.get_value("game", "haptics", haptics_enabled)
	master_volume = clampf(float(file.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	left_handed = file.get_value("controls", "left_handed", left_handed)
	points_to_win = maxi(1, int(file.get_value("match", "points_to_win", points_to_win)))
	physics_lab = file.get_value("match", "physics_lab", physics_lab)
	c_gravity = clampf(float(file.get_value("match", "c_gravity", c_gravity)), OPTIONS.c_min, OPTIONS.c_max)
	tutorial_seen = file.get_value("game", "tutorial_seen", tutorial_seen)
	colour_safe = file.get_value("accessibility", "colour_safe", colour_safe)
	screen_shake = file.get_value("accessibility", "screen_shake", screen_shake)


func save_settings(path: String = PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("game", "difficulty", difficulty)
	file.set_value("game", "haptics", haptics_enabled)
	file.set_value("game", "tutorial_seen", tutorial_seen)
	file.set_value("accessibility", "colour_safe", colour_safe)
	file.set_value("accessibility", "screen_shake", screen_shake)
	file.set_value("audio", "master_volume", master_volume)
	file.set_value("controls", "left_handed", left_handed)
	file.set_value("match", "points_to_win", points_to_win)
	file.set_value("match", "physics_lab", physics_lab)
	file.set_value("match", "c_gravity", c_gravity)
	file.save(path)
