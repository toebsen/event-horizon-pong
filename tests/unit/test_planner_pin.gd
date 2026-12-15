extends TestCase
## Pins PlannerAI.plan() decisions on hand-built mid-rally states, so speed-ups to the
## planner keep its choices. If a change is meant to alter decisions, re-pin by running
## `dump()` (prints the table below) and re-check `just duel`.

const PROFILES: Array[String] = ["easy", "normal", "hard"]
## [profile][scenario] → target chosen by plan(). Easy and normal date from before the 2026-12-12
## optimisation; easy scenario 1 was re-pinned on 2026-12-15 when the campaign playtests retuned Easy;
## hard was re-pinned on 2026-12-14 when its capture penalty dropped (it now takes
## captures that beat a risky deflection).
const EXPECTED := {
	"easy": [Vector2(-2.2, -2.0), Vector2(-3.75, -6.825), Vector2(-2.5, -1.5)],
	"normal": [Vector2(-2.2, -2.0), Vector2(-3.75, -6.825), Vector2(-2.5, -1.5)],
	"hard": [Vector2(-2.9, -2.0), Vector2(-1.25, -3.275), Vector2(-2.5, -3.275)],
}


static func plan_for(profile_name: String, index: int) -> Vector2:
	var profile := load("res://config/ai/%s.tres" % profile_name) as AIProfile
	var ai := PlannerAI.new(profile, GravitySim.OPPONENT, 1)
	return ai.plan(PlannerScenarios.build(index))


## Prints the EXPECTED table for the current planner.
static func dump() -> void:
	for profile_name in PROFILES:
		var row: Array[String] = []
		for i in 3:
			var p := plan_for(profile_name, i)
			row.append("Vector2(%.6f, %.6f)" % [p.x, p.y])
		print('\t"%s": [%s],' % [profile_name, ", ".join(row)])


func test_plan_targets_are_pinned() -> void:
	for profile_name in PROFILES:
		var expected: Array = EXPECTED[profile_name]
		for i in 3:
			var got := plan_for(profile_name, i)
			var want: Vector2 = expected[i]
			assert_true(
				got.distance_to(want) < 1e-4, "%s scenario %d: want %s, got %s" % [profile_name, i, want, got]
			)
