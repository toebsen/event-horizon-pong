class_name SimConfig
extends Resource
## All tunable numbers of the simulation. Edit `config/default_sim_config.tres`
## (or create variants per level/difficulty) instead of hard-coding values.
##
## Coordinates: the playfield is the XZ plane. Core code stores positions as
## Vector2(x, z) — Vector2.y means world Z.

@export_group("Field")
@export var half_width: float = 5.6
@export var goal_z: float = 9.6
@export var wall_restitution: float = 0.92

@export_group("Gravity")
## Speed at which changes in gravity propagate (units/s). The signature mechanic.
@export var c_gravity: float = 10.0
@export var g_constant: float = 1.25
## Plummer softening (units²) so close passes don't explode numerically.
@export var softening: float = 0.03
## Seconds of hole history kept for retarded-position lookups.
@export var history_seconds: float = 3.5
@export var retarded_iterations: int = 3

@export_group("Black holes")
@export var base_mass: float = 40.0
@export var max_mass: float = 110.0
## Schwarzschild radius per unit mass.
@export var horizon_per_mass: float = 0.009
@export var capture_factor: float = 1.1
@export var player_speed: float = 8.0
@export var ai_speed: float = 7.0
@export var steer_gain: float = 8.0
@export var steer_response: float = 9.0
## Fraction of excess mass lost per second ("Hawking" evaporation, gamified).
@export var evaporation_rate: float = 0.03
## Allowed z-range per side: Vector2(min_z, max_z).
@export var player_zone: Vector2 = Vector2(3.0, 8.6)
@export var ai_zone: Vector2 = Vector2(-8.6, -1.5)
@export var player_start_z: float = 6.5
@export var ai_start_z: float = -6.5

@export_group("Comet")
@export var serve_speed: float = 6.0
@export var serve_spread: float = 0.9
@export var min_speed: float = 3.0
@export var max_speed: float = 15.0
@export var respawn_delay: float = 1.0
@export var substeps: int = 4

@export_group("Swallow & spit")
@export var swallow_mass_gain: float = 10.0
@export var spit_mass_loss: float = 6.0
@export var spit_speed: float = 13.0
@export var spit_base_distance: float = 1.2
@export var spit_distance_per_mass: float = 0.022
@export var spit_max_angle: float = 0.75
@export var spit_aim_per_velocity: float = 0.1
@export var spit_immunity: float = 0.4
@export var max_hold_time: float = 2.5
@export var min_hold_time: float = 0.15

@export_group("Waves")
@export var wave_amp_swallow: float = 0.9
@export var wave_amp_spit: float = 0.55
@export var wave_amp_goal: float = 0.6
@export var wave_amp_jerk: float = 0.12
@export var jerk_threshold: float = 60.0
@export var jerk_cooldown: float = 0.3
@export var wave_lifetime: float = 2.6
@export var max_waves: int = 8

@export_group("Match")
@export var points_to_win: int = 7
@export var rng_seed: int = 0


func horizon_radius(mass: float) -> float:
	return horizon_per_mass * mass
