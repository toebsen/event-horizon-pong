class_name StarGoal
extends Resource
## One of a level's three star goals. Every goal needs a win.

enum Kind { WIN, MARGIN, MAX_CAPTURES }

@export var kind: Kind = Kind.WIN
## MARGIN: win by at least this many points. MAX_CAPTURES: the player captured at most this many.
@export var amount: int = 0
## Shown on the result panel and in level select, e.g. "Win by 3".
@export var label: String = ""


## True if the match is over, the player won, and the goal's condition holds.
func is_met(sim: GravitySim) -> bool:
	if not sim.is_over or sim.score[GravitySim.PLAYER] <= sim.score[GravitySim.OPPONENT]:
		return false
	match kind:
		Kind.MARGIN:
			return sim.score[GravitySim.PLAYER] - sim.score[GravitySim.OPPONENT] >= amount
		Kind.MAX_CAPTURES:
			return sim.captures[GravitySim.PLAYER] <= amount
	return true
