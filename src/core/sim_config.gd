class_name SimConfig
extends Resource
## All tunable numbers of the simulation. Edit `config/default_sim_config.tres`
## (or create variants per level/difficulty) instead of hard-coding values.
##
## Coordinates: the playfield is the XZ plane. Core code stores positions as
## Vector2(x, z) — Vector2.y means world Z.

@export_group("Field")
## Side walls sit at x = ±half_width.
@export var half_width: float = 5.6
## Goal lines sit at z = ±goal_z.
@export var goal_z: float = 9.6
## Fraction of sideways speed the comet keeps after a wall bounce.
@export var wall_restitution: float = 0.92

@export_group("Gravity")
## Newton: gravity acts instantly (c → ∞), so there is no delay and no gravitational waves.
## Off, gravity travels at `c_gravity`. Read the delay through `inverse_c()`, not `c_gravity`.
@export var instant_gravity: bool = false
## Speed at which changes in gravity propagate (units/s). The signature mechanic.
## Delay = distance / c_gravity, so higher means less lag. Also sets how fast ripples travel.
## Keep it above the hole speeds, or the delayed-position solve loses accuracy.
@export var c_gravity: float = 10.0
## Strength of the pull on the comet. Does not change how deep the grid dips.
@export var g_constant: float = 1.25
## Plummer softening (units²) so close passes don't explode numerically.
@export var softening: float = 0.03
## Seconds of hole history kept for retarded-position lookups.
## Longer delays than this are cut off: keep it above longest distance / c_gravity.
@export var history_seconds: float = 3.5
## Refinement steps when solving for the delayed position (CPU and GPU).
@export var retarded_iterations: int = 3

## Fixed masses on the field (campaign levels). Read-only at runtime. `duplicate()` (and so
## `with_overrides`) copies the array by reference: the copy shares its wells with the original,
## so assign a new array instead of editing this one. The data test keeps them to the grid
## shader's `MAX_WELLS` and off the holes' zones and the serve point. Read them for physics
## through `well_data()`.
@export var wells: Array[GravityWell] = []

@export_group("Black holes")
## Off, there is no event horizon: the comet is never captured and each hole is a Newtonian point
## mass. Read the capture distance through `capture_radius()`.
@export var horizons: bool = true
## Without horizons a hole is a Newtonian body of this radius (units), like a star: its mass is
## spread over it, so the pull is softened by radius² instead of peaking at a point. A point mass
## would trap the comet, because deep in its well the speed cap throws energy away on each pass.
## Read the softening through `hole_softening()`.
@export var body_radius: float = 0.25
## Starting mass, and the floor that evaporation and spitting return to.
@export var base_mass: float = 40.0
## Upper limit on mass from swallowing.
@export var max_mass: float = 110.0
## Schwarzschild radius per unit mass.
@export var horizon_per_mass: float = 0.009
## The comet is captured into the disk within horizon radius × this.
@export var capture_factor: float = 1.1
## Player hole's top speed (units/s) at base_mass. Heavier holes are slower.
@export var player_speed: float = 8.0
## Opponent hole's top speed at base_mass, before the AIProfile's speed_scale.
@export var ai_speed: float = 7.0
## Speed a hole aims for, per unit of distance to its target (up to top speed).
@export var steer_gain: float = 8.0
## How quickly a hole reaches that speed. Higher feels snappier, lower floatier.
@export var steer_response: float = 9.0
## Fraction of excess mass lost per second: leftover gas from captured comets blowing out of the
## disk (disk winds and radiation).
@export var evaporation_rate: float = 0.03
## Allowed z-range of the player's hole: Vector2(min_z, max_z).
@export var player_zone: Vector2 = Vector2(3.0, 8.6)
## Allowed z-range of the opponent's hole: Vector2(min_z, max_z).
@export var ai_zone: Vector2 = Vector2(-8.6, -1.5)
## Player hole's z at the start of a match.
@export var player_start_z: float = 6.5
## Opponent hole's z at the start of a match.
@export var ai_start_z: float = -6.5

@export_group("Comet")
## Comet speed at the serve (units/s).
@export var serve_speed: float = 6.0
## Width of the random serve angle (radians), centred on straight ahead.
@export var serve_spread: float = 0.9
## A comet slower than this is gently sped up.
@export var min_speed: float = 3.0
## Hard cap on comet speed. Without horizons it caps the comet's energy instead: see `speed_cap()`.
@export var max_speed: float = 15.0
## Seconds between a goal and the next serve.
@export var respawn_delay: float = 1.0
## Seconds from the start of the match to the first serve.
@export var first_serve_delay: float = 0.8
## Serve by itself once the delay is up. Off, the comet waits until a controller calls
## `GravitySim.request_serve()` (the tutorial does this to time its lessons).
@export var auto_serve: bool = true
## Comet physics steps per tick. Higher is more accurate on close passes.
@export var substeps: int = 4

@export_group("Swallow & spit")
## Mass a hole gains when it swallows the comet.
@export var swallow_mass_gain: float = 10.0
## Mass a hole loses when it spits (never below base_mass).
@export var spit_mass_loss: float = 6.0
## Comet speed when spat (units/s).
@export var spit_speed: float = 13.0
## Distance from the hole at which the spat comet appears, at base_mass.
@export var spit_base_distance: float = 1.2
## Extra launch distance per unit of mass above base_mass.
@export var spit_distance_per_mass: float = 0.022
## Widest spit angle to either side of straight ahead (radians).
@export var spit_max_angle: float = 0.75
## Spit angle (radians) per unit/s of the hole's sideways speed.
@export var spit_aim_per_velocity: float = 0.1
## Seconds after spitting during which that hole cannot swallow the comet.
@export var spit_immunity: float = 0.4
## The comet is spat automatically after this many seconds.
@export var max_hold_time: float = 2.5
## Seconds the comet must be held before a spit is accepted.
@export var min_hold_time: float = 0.15

@export_group("Waves")
## How hard a passing ripple pushes the comet down the ripple's slope (acceleration per unit of
## slope). 0 = ripples are only visual.
@export var wave_kick: float = 0.0
## Ripple height on a swallow.
@export var wave_amp_swallow: float = 0.9
## Ripple height on a spit.
@export var wave_amp_spit: float = 0.55
## Ripple height on a goal.
@export var wave_amp_goal: float = 0.6
## Ripple height when a hole changes velocity sharply.
@export var wave_amp_jerk: float = 0.12
## Acceleration (units/s²) above which a hole emits a jerk ripple.
@export var jerk_threshold: float = 60.0
## Minimum seconds between jerk ripples from one hole.
@export var jerk_cooldown: float = 0.3
## Seconds until a ripple has faded out.
@export var wave_lifetime: float = 2.6
## Ripples kept at once. The grid shader draws at most 8 (MAX_WAVES).
@export var max_waves: int = 8
## How strongly a passing wave distorts the bodies it hits (fractional stretch per unit of ripple
## height). Visual only: capture radius and pull stay the same. 0 = no distortion.
@export var wave_strain: float = 1.5
## How fast a hit body swings between stretched and squeezed (rad/s).
@export var strain_frequency: float = 22.0
## Seconds in which that swing falls to 1/e.
@export var strain_decay: float = 0.17

@export_group("Match")
## Score that ends the match.
@export var points_to_win: int = 7
## Seed for serves. 0 picks a random one.
@export var rng_seed: int = 0


func horizon_radius(mass: float) -> float:
	return horizon_per_mass * mass


## Seconds of delay per unit of distance: 1 / c, or 0 when gravity is instant.
func inverse_c() -> float:
	return 0.0 if instant_gravity else 1.0 / c_gravity


## The comet is captured inside this distance from a hole of `mass`. 0 when horizons are off.
func capture_radius(mass: float) -> float:
	return horizon_radius(mass) * capture_factor if horizons else 0.0


## True when the cap applies to the comet's energy, not its speed: without horizons. Falling into a
## well the comet then speeds up, and climbing out it slows down, as energy conservation says. A
## plain speed cap throws energy away deep in a well, so without a horizon to capture the comet
## first it could never climb back out.
func caps_energy() -> bool:
	return not horizons


## The comet's top speed at a point whose wells are `depth` deep (the sum of
## G·M / sqrt(r² + softening)): `max_speed`, or, when `caps_energy()`, the speed of a comet that
## had `max_speed` far from every mass.
func speed_cap(depth: float) -> float:
	return sqrt(max_speed * max_speed + 2.0 * depth) if caps_energy() else max_speed


## Plummer softening (units²) of a hole's pull: `softening`, or body_radius² when horizons are off.
func hole_softening() -> float:
	return softening if horizons else body_radius * body_radius


## The wells as one vector each: (x, z, mass, radius²), the radius² being the Plummer softening of
## its pull. The planner's inlined physics and the grid shader read this form.
func well_data() -> PackedVector4Array:
	var data := PackedVector4Array()
	for w in wells:
		data.append(Vector4(w.position.x, w.position.y, w.mass, w.radius * w.radius))
	return data


## A copy with `overrides` (property name → value) applied. Never modifies this resource, which
## is usually a cached, shared `.tres`. Campaign chapters and levels use it for their changes.
## A key that `override_errors` rejects is reported with `push_error` and skipped.
func with_overrides(overrides: Dictionary) -> SimConfig:
	var cfg := duplicate() as SimConfig
	var types := _property_types()
	for key: Variant in overrides:
		var error := _override_error(types, key, overrides[key])
		if error != "":
			push_error("SimConfig.with_overrides: " + error)
			continue
		cfg.set(StringName(str(key)), overrides[key])
	return cfg


## What is wrong with `overrides`, one message per bad entry: a key that is not a SimConfig
## property (`set` would drop a typo silently), a value of the wrong type (an int may stand for a
## float), or `wells`, which a level sets on `LevelDef.wells`. Empty when it is fine.
func override_errors(overrides: Dictionary) -> PackedStringArray:
	var types := _property_types()
	var errors := PackedStringArray()
	for key: Variant in overrides:
		var error := _override_error(types, key, overrides[key])
		if error != "":
			errors.append(error)
	return errors


## Property name → Variant type of every script variable of SimConfig.
func _property_types() -> Dictionary:
	var types := {}
	for prop in get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			types[prop["name"]] = prop["type"]
	return types


func _override_error(types: Dictionary, key: Variant, value: Variant) -> String:
	var name := str(key)
	if name == "wells":
		return "'wells' is not an override: set it on the level's `wells`"
	if not types.has(name):
		return "'%s' is not a SimConfig property" % name
	var want: int = types[name]
	var got := typeof(value)
	if got != want and not (want == TYPE_FLOAT and got == TYPE_INT):
		return "'%s' should be %s, is %s" % [name, type_string(want), type_string(got)]
	return ""
