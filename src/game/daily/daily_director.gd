class_name DailyDirector
extends MatchDirector
## Runs the daily anomaly inside a match: the anomaly's card before play (skipped on a restart,
## `MatchSetup.intro_seen`), then, when the match ends, the stars it earned that day (kept in
## `Progress`) and the goals with Retry and no Next: there is one anomaly a day.

var _setup: MatchSetup
var _hud: Hud


func setup(match_setup: MatchSetup, _sim: GravitySim, hud: Hud) -> void:
	_setup = match_setup
	_hud = hud
	if not _setup.intro_seen:
		_setup.intro_seen = true
		_card.open("Daily anomaly: %s" % _setup.level.title, _setup.level.intro, "Play")


func match_over(sim: GravitySim) -> void:
	var mask := _setup.level.stars_earned(sim)
	if Progress.daily.record(DailyDef.day_id(_setup.day), mask):
		Progress.save_progress()
	_hud.show_campaign_result(_setup.level, mask, false, "Retry")
