class_name FactCard
extends CanvasLayer
## Full-screen card: a title, one sentence or two, an optional looping diagram and a button.
## Shared by the tutorial (a fact after each lesson) and the campaign (chapter and level
## intros). Runs while the tree is paused so the button works. The owner pauses the game while
## `opened` and resumes on `closed`.

signal opened
signal closed

@onready var _card: Control = %Card
@onready var _title: Label = %CardTitle
@onready var _body: Label = %CardBody
@onready var _diagram: FactDiagram = %Diagram
@onready var _button: Button = %ContinueButton


func _ready() -> void:
	_card.visible = false
	_button.pressed.connect(_close)


func is_open() -> bool:
	return _card.visible


## Shows the card with no diagram.
func open(title: String, body: String, button_text: String = "Continue") -> void:
	_diagram.visible = false
	_show(title, body, button_text)


## Shows the card with the looping diagram for `kind`.
func open_with_diagram(
	title: String, body: String, kind: TutorialStep.Kind, button_text: String = "Continue"
) -> void:
	_diagram.kind = kind
	_diagram.visible = true
	_show(title, body, button_text)


func _show(title: String, body: String, button_text: String) -> void:
	_title.text = title
	_body.text = body
	_button.text = button_text
	_card.visible = true
	_button.grab_focus()
	opened.emit()


func _close() -> void:
	_card.visible = false
	closed.emit()
