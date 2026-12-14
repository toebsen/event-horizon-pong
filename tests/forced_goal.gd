class_name ForcedGoal
extends RefCounted
## Puts the comet just inside a goal line, flying into it, so the next physics tick scores. For
## tests and the screenshot tool, which need a match to end without playing it.

## How far inside the line the comet starts (units), and how fast it flies at it.
const MARGIN := 0.05
const SPEED := 12.0


## `scorer` is GravitySim.PLAYER (the comet enters the opponent's goal) or GravitySim.OPPONENT.
static func aim(sim: GravitySim, scorer: int) -> void:
	var line := sim.cfg.goal_z - MARGIN
	var from_z := -line if scorer == GravitySim.PLAYER else line
	sim.comet.state = Comet.State.FREE
	sim.comet.position = Vector2(0.0, from_z)
	sim.comet.velocity = Vector2(0.0, SPEED * signf(from_z))
