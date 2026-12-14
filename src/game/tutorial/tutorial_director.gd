class_name TutorialDirector
extends CanvasLayer
## Runs the tutorial inside a match: shows the current instruction, serves the comet when a
## step needs it, and opens a fact card when a step is done. It never moves the holes. The
## match pauses the tree while a card is open (`card_opened` / `card_closed`) and quits to the
## menu on `finished`. Runs while paused so the card can be dismissed.

signal card_opened
signal card_closed
signal finished

var _tracker: TutorialTracker
var _hud: Hud
var _card_open: bool = false

@onready var _card: Control = %Card
@onready var _title: Label = %CardTitle
@onready var _body: Label = %CardBody
@onready var _diagram: FactDiagram = %Diagram
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	_card.visible = false
	_continue.pressed.connect(_close_card)


func setup(def: TutorialDef, sim: GravitySim, hud: Hud) -> void:
	_tracker = TutorialTracker.new(def)
	_tracker.attach(sim)
	_hud = hud
	_show_instruction()


func is_card_open() -> bool:
	return _card_open


## Call once per physics tick, before the simulation steps.
func update(sim: GravitySim) -> void:
	if _card_open or _tracker.is_done():
		return
	var step := _tracker.current()
	if step.serve_toward_player:
		sim.request_serve(GravitySim.PLAYER)
	if _tracker.update(sim):
		_open_card(step)


func _open_card(step: TutorialStep) -> void:
	_card_open = true
	_title.text = step.card_title
	_body.text = step.card_body
	_diagram.kind = step.kind
	_continue.text = "Done" if _tracker.is_done() else "Continue"
	_card.visible = true
	_continue.grab_focus()
	card_opened.emit()


func _close_card() -> void:
	_card_open = false
	_card.visible = false
	card_closed.emit()
	if _tracker.is_done():
		finished.emit()
	else:
		_show_instruction()


func _show_instruction() -> void:
	var step := _tracker.current()
	_hud.set_instruction("" if step == null else step.instruction)
