class_name MatchDirector
extends Node
## Base of what a special match mode runs inside the match scene: the tutorial, the campaign and
## the daily anomaly. `Match` picks one for the mode, calls `setup`, then `update` once per
## physics tick before the simulation steps and `match_over` when it ends. It pauses the tree while
## a card is open (`card_opened` / `card_closed`) and quits to the menu on `finished`.
##
## A director owns a `FactCard` child named "FactCard" and never moves the holes.

signal card_opened
signal card_closed
## The match is done and should return to the menu (the tutorial's last card).
signal finished

@onready var _card: FactCard = $FactCard


func _ready() -> void:
	_card.opened.connect(card_opened.emit)
	_card.closed.connect(_on_card_closed)


func is_card_open() -> bool:
	return _card.is_open()


## Called once, after the director is in the tree.
func setup(_match_setup: MatchSetup, _sim: GravitySim, _hud: Hud) -> void:
	pass


## Call once per physics tick, before the simulation steps.
func update(_sim: GravitySim) -> void:
	pass


## Called when the match ends, after the HUD shows the winner.
func match_over(_sim: GravitySim) -> void:
	pass


## Called after `card_closed`, when a card was closed.
func _after_card_closed() -> void:
	pass


func _on_card_closed() -> void:
	card_closed.emit()
	_after_card_closed()
