class_name HapticsConfig
extends Resource
## Vibration per gameplay event, always felt from the player's side. Opponent actions only
## buzz when they cost the player something (a goal against, a lost match).

@export var near_pass: HapticPulse
@export var swallow: HapticPulse
@export var spit: HapticPulse
@export var goal_for: HapticPulse
@export var goal_against: HapticPulse
@export var match_won: HapticPulse
@export var match_lost: HapticPulse

@export_group("Near pass")
## The comet counts as close inside this many capture radii of the player's hole.
@export var near_pass_capture_radii: float = 3.0
## It has escaped (and the tick fires) once it is this much farther out again.
@export var near_pass_exit_factor: float = 1.3
