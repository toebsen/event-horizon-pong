class_name Palette
extends Resource
## Every colour the game uses to tell things apart. Instances: `config/palettes/standard.tres` and
## `colour_safe.tres`; `Settings.palette()` picks one. Views get it in `setup()`, menus read it
## from `Settings.palette()`. Neutral greys and whites are not here: they carry no identity.

## Hole disk, goal line, ghost ring and aim line of the player (hole 0).
@export var player: Color
@export var opponent: Color
## Brighter variants for text on the dark background: toasts, HUD, menu highlights.
@export var player_text: Color
@export var opponent_text: Color
@export var comet_coma: Color
@export var comet_tail: Color
## The spacetime grid, shallow to deep: `grid_high` is the deepest part of a well.
@export var grid_low: Color
@export var grid_mid: Color
@export var grid_high: Color
@export var star_filled: Color
