class_name TutorialTracker
extends RefCounted
## Decides when the player has done what the current tutorial step asks. It only reads the
## simulation: call `attach(sim)` once, then `update(sim)` every physics tick.
##
## - STEER: the player's hole has travelled `steer_distance` along its path, in any directions.
## - SLING: the free comet came within `sling_radius` of the player's hole and its heading
##   turned by `sling_turn`. A comet that gets swallowed doesn't count.
## - SPIT: the player's hole spat the comet.
## - MASS: done at once; it only shows its card (what the mass from swallowing does).

var def: TutorialDef
var step_index: int = 0

var _travelled: float = 0.0
## The hole's position on the previous tick of a STEER step. INF: no tick yet.
var _last_position: Vector2 = Vector2.INF
var _inside: bool = false
var _entry_heading: Vector2 = Vector2.ZERO
var _spat: bool = false
var _missed: bool = false
## Simulation time when the current step began.
var _began: float = 0.0


func _init(tutorial: TutorialDef) -> void:
	def = tutorial


## Listens for the player's spit and for goals. The simulation holds the connections; the tracker
## holds no reference to the simulation.
func attach(sim: GravitySim) -> void:
	sim.spat.connect(_on_spat)
	sim.goal_scored.connect(_on_goal_scored)


func is_done() -> bool:
	return step_index >= def.steps.size()


## The step being worked on, or null once all are done.
func current() -> TutorialStep:
	return null if is_done() else def.steps[step_index]


## True when the current step wants a waiting comet served (and the player had time to read).
func wants_serve(sim: GravitySim) -> bool:
	var step := current()
	return step != null and step.serve_toward_player and sim.time - _began >= step.serve_delay


## Where to serve the comet so it passes beside the player's hole. INF: at a random angle.
func serve_lane(sim: GravitySim) -> float:
	var gap := current().serve_gap
	if gap <= 0.0:
		return INF
	var hole_x := sim.holes[GravitySim.PLAYER].position.x
	return hole_x - gap if hole_x > 0.0 else hole_x + gap


## What the player should read now: the step's instruction, or its advice for a moving hole, a held
## comet or one that got away.
func instruction(sim: GravitySim) -> String:
	var step := current()
	if step == null:
		return ""
	if _travelled > 0.0 and step.moving_instruction != "":
		return step.moving_instruction
	var holding := sim.comet.state == Comet.State.HELD and sim.comet.held_by == GravitySim.PLAYER
	if holding and step.held_instruction != "":
		return step.held_instruction
	return step.missed_instruction if _missed and step.missed_instruction != "" else step.instruction


## Returns true on the tick the current step is completed; the tracker is then on the next one.
func update(sim: GravitySim) -> bool:
	var step := current()
	if step == null:
		return false
	var done := false
	match step.kind:
		TutorialStep.Kind.STEER:
			done = _steered(sim, step)
		TutorialStep.Kind.SLING:
			done = _slung(sim, step)
		TutorialStep.Kind.SPIT:
			done = _spat
		TutorialStep.Kind.MASS:
			done = true
	if done:
		_advance(sim.time)
	return done


func _steered(sim: GravitySim, step: TutorialStep) -> bool:
	var position := sim.holes[GravitySim.PLAYER].position
	if _last_position != Vector2.INF:
		_travelled += position.distance_to(_last_position)
	_last_position = position
	return _travelled >= step.steer_distance


func _slung(sim: GravitySim, step: TutorialStep) -> bool:
	var comet := sim.comet
	var hole := sim.holes[GravitySim.PLAYER]
	var own_spit := comet.immune_hole == GravitySim.PLAYER and sim.time < comet.immune_until
	if not comet.is_free() or own_spit or comet.position.distance_to(hole.position) > step.sling_radius:
		_inside = false
		return false
	var heading := comet.velocity.normalized()
	if not _inside:
		_inside = true
		_entry_heading = heading
		return false
	return absf(_entry_heading.angle_to(heading)) >= step.sling_turn


func _on_spat(hole_index: int) -> void:
	var step := current()
	if step != null and step.kind == TutorialStep.Kind.SPIT and hole_index == GravitySim.PLAYER:
		_spat = true


func _on_goal_scored(scorer_index: int) -> void:
	_missed = _missed or scorer_index == GravitySim.OPPONENT


func _advance(time: float) -> void:
	step_index += 1
	_began = time
	_missed = false
	_travelled = 0.0
	_last_position = Vector2.INF
	_inside = false
	_spat = false
