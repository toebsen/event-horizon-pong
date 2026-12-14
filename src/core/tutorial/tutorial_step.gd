class_name TutorialStep
extends Resource
## One lesson of the tutorial: what to do, what counts as done, and the fact card shown after.

## MASS has nothing to do: its card follows the previous lesson's right away.
enum Kind { STEER, SLING, SPIT, MASS }

@export var kind: Kind = Kind.STEER
## Shown on the HUD while the step is running.
@export_multiline var instruction: String = ""
## Fact card shown when the step is done.
@export var card_title: String = ""
@export_multiline var card_body: String = ""
## The comet is served toward the player whenever it waits during this step.
@export var serve_toward_player: bool = false
## STEER: distance (units) the player's hole must travel.
@export var steer_distance: float = 3.0
## SLING: the comet must come within this distance (units) of the player's hole...
@export var sling_radius: float = 2.5
## ...and turn its heading by at least this much (radians) without being swallowed.
@export var sling_turn: float = 0.8
