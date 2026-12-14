class_name MatchRules
extends RefCounted
## Per-match overrides of the base `SimConfig`, picked by the player in the match settings.
## Pure data plus one pure function: it never touches the base config.

## Score that ends the match. 0 keeps the base config's value.
var points_to_win: int = 0
## Speed of gravity (units/s). 0 keeps the base config's value.
var c_gravity: float = 0.0


## A copy of `base` with these rules applied. `base` is usually a cached, shared `.tres`, so
## it is never modified.
func apply_to(base: SimConfig) -> SimConfig:
	var cfg := base.duplicate() as SimConfig
	if points_to_win > 0:
		cfg.points_to_win = points_to_win
	if c_gravity > 0.0:
		cfg.c_gravity = c_gravity
	return cfg


## A copy of `base` in which the opponent's hole has the same top speed, zone depth and start
## as the player's, mirrored across the middle of the field. Local versus uses it so neither
## side is handicapped; `base` gives the AI a 7-unit speed and a deeper zone.
static func mirrored(base: SimConfig) -> SimConfig:
	var cfg := base.duplicate() as SimConfig
	cfg.ai_speed = cfg.player_speed
	cfg.ai_zone = Vector2(-cfg.player_zone.y, -cfg.player_zone.x)
	cfg.ai_start_z = -cfg.player_start_z
	return cfg
