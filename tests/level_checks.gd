class_name LevelChecks
extends RefCounted
## What every shipped level (campaign or daily anomaly) must satisfy, as one list of problems per
## level. Shared by the data tests so a new level kind gets the same rules.

## A well is at least this far from the serve point (the centre), so a serve isn't swallowed.
const MIN_WELL_SERVE_DISTANCE := 1.5
const MATCH_OPTIONS := preload("res://config/match_options.tres")


## Every problem with `level`, whose match config is `cfg` (`base` with the level's rules applied).
static func errors(base: SimConfig, level: LevelDef, cfg: SimConfig) -> PackedStringArray:
	var found := PackedStringArray()
	if level.title == "" or level.intro == "":
		found.append("needs a title and an intro")
	if level.ai_profile == null:
		found.append("has no opponent")
	if level.points_to_win <= 0:
		found.append("points_to_win must be positive")
	found.append_array(goal_errors(level, cfg))
	found.append_array(base.override_errors(level.overrides))
	found.append_array(well_errors(cfg))
	found.append_array(gravity_errors(cfg))
	found.append_array(mass_errors(cfg))
	return found


## Three labelled goals, the win first, margins the match can reach, and a capture limit only
## where the comet can be captured.
static func goal_errors(level: LevelDef, cfg: SimConfig) -> PackedStringArray:
	var found := PackedStringArray()
	if level.star_goals.size() != 3:
		found.append("%d star goals, needs three" % level.star_goals.size())
		return found
	if level.star_goals[0].kind != StarGoal.Kind.WIN:
		found.append("goal 1 must be the win")
	for goal in level.star_goals:
		if goal.label == "":
			found.append("a goal has no label")
		if goal.kind == StarGoal.Kind.MARGIN and goal.amount > level.points_to_win:
			found.append("'%s' is out of reach in a match to %d" % [goal.label, level.points_to_win])
		if goal.kind == StarGoal.Kind.MAX_CAPTURES and not cfg.horizons:
			found.append("'%s': a capture limit needs horizons" % goal.label)
	return found


## A well sits inside the field, between the hole zones, clear of the serve point, and a level
## has no more than the grid shader draws.
static func well_errors(cfg: SimConfig) -> PackedStringArray:
	var found := PackedStringArray()
	if cfg.wells.size() > SpacetimeGrid.MAX_WELLS:
		found.append("%d wells, at most %d" % [cfg.wells.size(), SpacetimeGrid.MAX_WELLS])
	for w in cfg.wells:
		var p := w.position
		if absf(p.x) >= cfg.half_width or absf(p.y) >= cfg.goal_z:
			found.append("well %s is outside the field" % p)
		if p.y >= cfg.player_zone.x or p.y <= cfg.ai_zone.y:
			found.append("well %s is inside a hole's zone" % p)
		if p.length() < MIN_WELL_SERVE_DISTANCE:
			found.append("well %s is too close to the serve point" % p)
	return found


## Finite gravity must be above the slowest speed the physics lab allows and the holes' top
## speeds, and fast enough that the farthest delay fits in the hole history.
static func gravity_errors(cfg: SimConfig) -> PackedStringArray:
	var found := PackedStringArray()
	if cfg.instant_gravity:
		return found
	var diagonal := Vector2(2.0 * cfg.half_width, 2.0 * cfg.goal_z).length()
	if cfg.c_gravity < MATCH_OPTIONS.c_min:
		found.append("c %s is below the slowest allowed, %s" % [cfg.c_gravity, MATCH_OPTIONS.c_min])
	if cfg.c_gravity <= maxf(cfg.player_speed, cfg.ai_speed):
		found.append("c %s is not above the hole speeds" % cfg.c_gravity)
	if diagonal / cfg.c_gravity >= cfg.history_seconds:
		found.append("the farthest delay is longer than history_seconds")
	return found


## The mass a hole starts and falls back to must be below the cap it can swallow up to.
static func mass_errors(cfg: SimConfig) -> PackedStringArray:
	var found := PackedStringArray()
	if cfg.base_mass >= cfg.max_mass:
		found.append("base_mass %s is not below max_mass %s" % [cfg.base_mass, cfg.max_mass])
	return found
