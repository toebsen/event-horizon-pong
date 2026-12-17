class_name TutorialDirector
extends MatchDirector
## Runs the tutorial inside a match: shows the current instruction, serves the comet when a
## step needs it, and opens a fact card when a step is done. It never moves the holes. Goals
## are not counted here, so the score and masses are hidden. `finished` fires after the last card.

var _tracker: TutorialTracker
var _sim: GravitySim
var _hud: Hud


func setup(match_setup: MatchSetup, sim: GravitySim, hud: Hud) -> void:
	_tracker = TutorialTracker.new(match_setup.tutorial)
	_tracker.attach(sim)
	_sim = sim
	_hud = hud
	_hud.hide_scoreboard()
	_show_instruction()


func update(sim: GravitySim) -> void:
	if _card.is_open() or _tracker.is_done():
		return
	var step := _tracker.current()
	if _tracker.wants_serve(sim):
		sim.request_serve(GravitySim.PLAYER, _tracker.serve_lane(sim))
	if _tracker.update(sim):
		_open_card(step)
	else:
		_show_instruction()


func _open_card(step: TutorialStep) -> void:
	_card.open_with_diagram(
		step.card_title, step.card_body, step.kind, "Done" if _tracker.is_done() else "Continue"
	)


func _after_card_closed() -> void:
	if _tracker.is_done():
		finished.emit()
	else:
		_show_instruction()


func _show_instruction() -> void:
	_hud.set_instruction(_tracker.instruction(_sim))
