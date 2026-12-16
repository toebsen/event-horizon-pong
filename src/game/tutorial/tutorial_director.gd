class_name TutorialDirector
extends MatchDirector
## Runs the tutorial inside a match: shows the current instruction, serves the comet when a
## step needs it, and opens a fact card when a step is done. It never moves the holes. Goals
## do not matter here, so the score is hidden. `finished` fires after the last card.

var _tracker: TutorialTracker
var _hud: Hud


func setup(match_setup: MatchSetup, sim: GravitySim, hud: Hud) -> void:
	_tracker = TutorialTracker.new(match_setup.tutorial)
	_tracker.attach(sim)
	_hud = hud
	_hud.set_score_visible(false)
	_show_instruction()


func update(sim: GravitySim) -> void:
	if _card.is_open() or _tracker.is_done():
		return
	var step := _tracker.current()
	if step.serve_toward_player:
		sim.request_serve(GravitySim.PLAYER)
	if _tracker.update(sim):
		_open_card(step)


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
	var step := _tracker.current()
	_hud.set_instruction("" if step == null else step.instruction)
