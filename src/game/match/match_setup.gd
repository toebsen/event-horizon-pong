class_name MatchSetup
extends RefCounted
## What match to play. Built by the menu, owned by the match scene for its lifetime. A restart
## relaunches the match with the same object.

enum Mode { VS_AI }

const DEFAULT_CONFIG := preload("res://config/default_sim_config.tres")

var mode: Mode
## Already duplicated and overridden: safe to keep and to hand to a `GravitySim`.
var config: SimConfig
## The opponent's difficulty. Null when no AI plays.
var ai_profile: AIProfile


## Hole indices driven by a person.
func human_holes() -> PackedInt32Array:
	return PackedInt32Array([GravitySim.PLAYER])


static func vs_ai(base: SimConfig, rules: MatchRules, profile: AIProfile) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = Mode.VS_AI
	setup.config = rules.apply_to(base)
	setup.ai_profile = profile
	return setup


## What `just run match.tscn` and the smoke boot get: vs AI with the saved settings.
static func from_settings() -> MatchSetup:
	return vs_ai(DEFAULT_CONFIG, Settings.match_rules(), Settings.ai_profile())
