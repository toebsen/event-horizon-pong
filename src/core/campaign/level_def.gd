class_name LevelDef
extends Resource
## One campaign level: its rules, opponent, star goals and intro card. Its chapter's overrides
## apply first, then this level's (see `MatchSetup.for_level`).

## Stable save key, e.g. &"newton_1". Never reuse or rename one that has shipped.
@export var id: StringName
@export var title: String = ""
## Intro card: one real physics fact, one sentence (GDD pillar 4).
@export_multiline var intro: String = ""
## SimConfig property name → value, applied on top of the chapter's overrides.
@export var overrides: Dictionary = {}
## Fixed masses on the field, copied into the match's config. Set them here, never in `overrides`.
@export var wells: Array[GravityWell] = []
@export var ai_profile: AIProfile
@export var points_to_win: int = 5
## Exactly three, in display order. Each one needs a win.
@export var star_goals: Array[StarGoal] = []


## Bit i is set if `star_goals[i]` was met in the finished match `sim`.
func stars_earned(sim: GravitySim) -> int:
	var mask := 0
	for i in star_goals.size():
		if star_goals[i].is_met(sim):
			mask |= 1 << i
	return mask
