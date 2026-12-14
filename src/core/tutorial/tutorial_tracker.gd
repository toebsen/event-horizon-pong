class_name TutorialTracker
extends RefCounted
## Decides when the player has done what the current tutorial step asks. It only reads the
## simulation: call `attach(sim)` once, then `update(sim)` every physics tick.
##
## - STEER: the player's hole has moved `steer_distance` from where it was when the step began.
## - SLING: the free comet came within `sling_radius` of the player's hole and its heading
##   turned by `sling_turn`. A comet that gets swallowed doesn't count.
## - SPIT: the player's hole spat the comet.
## - MASS: done at once; it only shows its card (what the mass from swallowing does).

var def: TutorialDef
var step_index: int = 0

var _anchor: Vector2 = Vector2.ZERO
var _anchored: bool = false
var _inside: bool = false
var _entry_heading: Vector2 = Vector2.ZERO
var _spat: bool = false


func _init(tutorial: TutorialDef) -> void:
	def = tutorial


## Listens for the player's spit. The simulation holds the connection; the tracker holds no
## reference to the simulation.
func attach(sim: GravitySim) -> void:
	sim.spat.connect(_on_spat)


func is_done() -> bool:
	return step_index >= def.steps.size()


## The step being worked on, or null once all are done.
func current() -> TutorialStep:
	return null if is_done() else def.steps[step_index]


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
		_advance()
	return done


func _steered(sim: GravitySim, step: TutorialStep) -> bool:
	var position := sim.holes[GravitySim.PLAYER].position
	if not _anchored:
		_anchor = position
		_anchored = true
	return position.distance_to(_anchor) >= step.steer_distance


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


func _advance() -> void:
	step_index += 1
	_anchored = false
	_inside = false
	_spat = false
