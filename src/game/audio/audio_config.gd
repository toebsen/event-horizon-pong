class_name AudioConfig
extends Resource
## Tunable sound design for `GameAudio`: one `SfxRecipe` per sound plus mixing.

@export_group("Recipes")
@export var drone: SfxRecipe
@export var chirp: SfxRecipe
@export var spit: SfxRecipe
@export var goal: SfxRecipe
@export var whoosh: SfxRecipe

@export_group("Drone")
## Per-hole pitch_scale offsets so the two holes are distinguishable (1.5 = a fifth).
@export var player_drone_pitch: float = 1.0
@export var opponent_drone_pitch: float = 1.5
## pitch_scale = hole_pitch * (base_mass / mass) ^ exponent. Ringdown frequency is
## proportional to 1/M (exponent 1); lower keeps it audible on phone speakers.
@export var drone_mass_exponent: float = 0.5
@export var drone_volume_db: float = -14.0

@export_group("One-shots")
@export var chirp_volume_db: float = -6.0
@export var spit_volume_db: float = -4.0
@export var goal_volume_db: float = 0.0
@export var whoosh_volume_db: float = -8.0
## Wave amplitude at which the whoosh reaches full volume; louder is capped.
@export var whoosh_reference_amplitude: float = 0.9
## Whooshes closer together than this (seconds) are dropped.
@export var whoosh_min_interval: float = 0.15
