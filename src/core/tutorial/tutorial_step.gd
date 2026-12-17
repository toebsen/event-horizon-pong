class_name TutorialStep
extends Resource
## One lesson of the tutorial: what to do, what counts as done, and the fact card shown after.

## MASS has nothing to do: its card follows the previous lesson's right away.
enum Kind { STEER, SLING, SPIT, MASS }

@export var kind: Kind = Kind.STEER
## Shown on the HUD while the step is running.
@export_multiline var instruction: String = ""
## STEER: shown instead once the hole has started moving. Empty: the instruction stays.
@export_multiline var moving_instruction: String = ""
## Shown instead while the player's hole holds the comet. Empty: the instruction stays.
@export_multiline var held_instruction: String = ""
## Shown instead after a comet got past the player in this step. Empty: the instruction stays.
@export_multiline var missed_instruction: String = ""
## Fact card shown when the step is done.
@export var card_title: String = ""
@export_multiline var card_body: String = ""
## The comet is served toward the player whenever it waits during this step.
@export var serve_toward_player: bool = false
## Seconds to read the instruction before this step's first serve.
@export var serve_delay: float = 0.0
## How far beside the player's hole (units) the comet is served, on the side with more room.
## 0: at a random angle, like in a match.
@export var serve_gap: float = 0.0
## STEER: distance (units) the player's hole must travel, in any direction.
@export var steer_distance: float = 3.0
## SLING: the comet must come within this distance (units) of the player's hole...
@export var sling_radius: float = 2.5
## ...and turn its heading by at least this much (radians) without being swallowed.
@export var sling_turn: float = 0.8
