class_name TutorialDef
extends Resource
## The tutorial: its lessons in order. Instance: `config/tutorial/tutorial.tres`.

@export var steps: Array[TutorialStep] = []
## Goals are not the point of the tutorial: the match is effectively endless.
@export var points_to_win: int = 99
