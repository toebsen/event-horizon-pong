class_name AIProfile
extends Resource
## Difficulty settings for PlannerAI. Create one .tres per difficulty tier in
## config/ai/.

@export var display_name: String = "Normal"
## Seconds between re-plans. Higher = slower reactions.
@export var think_interval: float = 0.12
## Look-ahead: steps × step_dt seconds.
@export var horizon_steps: int = 64
@export var step_dt: float = 0.025
## Candidate grid over the AI's zone.
@export var grid_columns: int = 9
@export var grid_rows: int = 5
## Candidates on rings around the comet.
@export var ring_points: int = 10
@export var ring_radii: PackedFloat32Array = PackedFloat32Array([0.7, 1.4])
## Random offset (units) added to the chosen target — makes the AI beatable.
@export var target_noise: float = 0.0
## Random aim error (radians) when spitting.
@export var aim_noise: float = 0.0
## Seconds the AI waits before spitting a swallowed comet.
@export var spit_delay_min: float = 0.5
@export var spit_delay_max: float = 1.1
## Score of a plan in which the comet ends up captured by this hole (negative = avoid it).
## The tiers avoid captures; `capturer.tres` seeks them, to test whether always capturing wins.
@export var capture_score: float = -200.0
## Multiplier on SimConfig.ai_speed.
@export var speed_scale: float = 1.0
