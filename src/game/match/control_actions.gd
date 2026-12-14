class_name ControlActions
extends Resource
## The input actions that steer and spit one hole. Instances live in `config/controls/`: solo
## play listens to WASD and the arrows, local versus splits them between the two players.

@export var left: StringName = InputActions.MOVE_LEFT
@export var right: StringName = InputActions.MOVE_RIGHT
@export var up: StringName = InputActions.MOVE_UP
@export var down: StringName = InputActions.MOVE_DOWN
@export var spit: StringName = InputActions.SPIT
