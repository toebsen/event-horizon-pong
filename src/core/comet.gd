class_name Comet
extends RefCounted
## The "ball". Pure data.

enum State { FREE, HELD, RESPAWNING }

var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var state: State = State.RESPAWNING
## Index of the hole holding the comet (valid while HELD).
var held_by: int = -1
var hold_time: float = 0.0
## Hole that just spat the comet and can't re-swallow it until `immune_until`.
var immune_hole: int = -1
var immune_until: float = -INF
var respawn_timer: float = 0.8
## +1 = serve toward +z (player side), -1 = toward the AI.
var serve_dir: int = -1


func is_free() -> bool:
	return state == State.FREE
