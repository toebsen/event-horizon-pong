class_name GravitySim
extends RefCounted
## Deterministic match simulation: two black holes, one comet, gravitational
## waves, scoring. Advance it with `step(fixed_dt)` from _physics_process.
##
## No Nodes, no rendering, no input — controllers write `BlackHole.target`
## and call `request_spit()`; views read state and listen to signals.
##
## Hole 0 = player (bottom, +z, attacks toward -z).
## Hole 1 = opponent (top, -z, attacks toward +z).

signal swallowed(hole_index: int)
signal spat(hole_index: int)
signal goal_scored(scorer_index: int)
signal wave_emitted(position: Vector2, amplitude: float)
signal served
signal match_over(winner_index: int)

const PLAYER := 0
const OPPONENT := 1
## A wave that started this close to a hole's centre was sent by that hole.
const OWN_WAVE_DISTANCE := 0.05

var cfg: SimConfig
var fixed_dt: float
var time: float = 0.0
var holes: Array[BlackHole] = []
var comet := Comet.new()
## Active waves: Vector4(x, z, start_time, amplitude).
var waves: Array[Vector4] = []
var score: PackedInt32Array = PackedInt32Array([0, 0])
## Comets each hole has swallowed this match (for star goals).
var captures: PackedInt32Array = PackedInt32Array([0, 0])
var is_over: bool = false
var rng := RandomNumberGenerator.new()


func _init(config: SimConfig, dt: float = 1.0 / 60.0) -> void:
	cfg = config
	fixed_dt = dt
	if cfg.rng_seed != 0:
		rng.seed = cfg.rng_seed
	else:
		rng.randomize()
	var player_start := Vector2(0.0, cfg.player_start_z)
	var ai_start := Vector2(0.0, cfg.ai_start_z)
	holes.append(
		BlackHole.new(
			PLAYER, player_start, cfg.base_mass, cfg.player_zone, cfg.player_speed, dt, cfg.history_seconds
		)
	)
	holes.append(
		BlackHole.new(OPPONENT, ai_start, cfg.base_mass, cfg.ai_zone, cfg.ai_speed, dt, cfg.history_seconds)
	)
	comet.respawn_timer = cfg.first_serve_delay
	comet.serve_dir = -1


## Direction (sign of z) in which a hole attacks.
static func attack_dir(hole_index: int) -> int:
	return -1 if hole_index == PLAYER else 1


func step(dt: float) -> void:
	if is_over:
		return
	time += dt
	for hole in holes:
		if hole.move(dt, time, cfg):
			_emit_wave(hole.position, cfg.wave_amp_jerk)
	for hole in holes:
		hole.record()

	match comet.state:
		Comet.State.FREE:
			var sub_dt: float = dt / float(cfg.substeps)
			for _i in cfg.substeps:
				if comet.state != Comet.State.FREE:
					break
				_step_comet(sub_dt)
		Comet.State.HELD:
			comet.hold_time += dt
			comet.position = holes[comet.held_by].position
			if comet.hold_time >= cfg.max_hold_time:
				spit(comet.held_by, velocity_aim(comet.held_by))
		Comet.State.RESPAWNING:
			comet.respawn_timer = maxf(0.0, comet.respawn_timer - dt)
			if cfg.auto_serve and comet.respawn_timer <= 0.0:
				serve()

	_prune_waves()


# --- Gravity -----------------------------------------------------------------


## State (x, z, mass) of `hole` as currently felt at point `p`, i.e. where the
## hole was `distance / c` seconds ago. Solved by fixed-point iteration.
func retarded_state(hole: BlackHole, p: Vector2) -> Vector3:
	var s: Vector3 = hole.history.newest()
	var inv_c: float = cfg.inverse_c()
	for _i in cfg.retarded_iterations:
		var age: float = p.distance_to(Vector2(s.x, s.y)) * inv_c
		s = hole.history.sample(age)
	return s


## Softened Newtonian acceleration at `p` toward a source state (x, z, mass).
static func pull(p: Vector2, source: Vector3, g: float, softening: float) -> Vector2:
	var d := Vector2(source.x - p.x, source.y - p.y)
	var r2: float = d.length_squared() + softening
	return d * (g * source.z / (r2 * sqrt(r2)))


## Depth of a softened source's well at `p` (G·M / sqrt(r² + softening)): half the speed² a
## comet gains falling there from far away.
static func depth(p: Vector2, source: Vector3, g: float, softening: float) -> float:
	return g * source.z / sqrt(Vector2(source.x - p.x, source.y - p.y).length_squared() + softening)


## Summed well depth at `p` of the holes (as felt there, delayed) and the fixed wells.
func depth_at(p: Vector2) -> float:
	var total := 0.0
	for hole in holes:
		total += depth(p, retarded_state(hole, p), cfg.g_constant, cfg.hole_softening())
	for w in cfg.wells:
		total += depth(p, Vector3(w.position.x, w.position.y, w.mass), cfg.g_constant, w.radius * w.radius)
	return total


func acceleration_at(p: Vector2) -> Vector2:
	var a := Vector2.ZERO
	for hole in holes:
		a += pull(p, retarded_state(hole, p), cfg.g_constant, cfg.hole_softening())
	for w in cfg.wells:
		a += pull(p, Vector3(w.position.x, w.position.y, w.mass), cfg.g_constant, w.radius * w.radius)
	return a


# --- Comet ---------------------------------------------------------------------


## Launches the comet from the middle line at a random angle, or straight along `lane_x` if given.
func serve(lane_x: float = INF) -> void:
	var ang: float = (rng.randf() - 0.5) * cfg.serve_spread
	comet.position = Vector2((rng.randf() - 0.5) * 2.0, 0.0)
	comet.velocity = Vector2(sin(ang), cos(ang) * comet.serve_dir) * cfg.serve_speed
	if is_finite(lane_x):
		comet.position.x = clampf(lane_x, -cfg.half_width, cfg.half_width)
		comet.velocity = Vector2(0.0, comet.serve_dir * cfg.serve_speed)
	comet.state = Comet.State.FREE
	comet.held_by = -1
	served.emit()


## Called by controllers when `cfg.auto_serve` is off: launches the waiting comet toward hole
## `toward`, at a random angle, or straight along `lane_x` if one is given. Returns true if it was
## served; false while the comet is in play, held, or still inside its serve delay.
func request_serve(toward: int, lane_x: float = INF) -> bool:
	if comet.state != Comet.State.RESPAWNING or comet.respawn_timer > 0.0:
		return false
	comet.serve_dir = -attack_dir(toward)
	serve(lane_x)
	return true


func _step_comet(dt: float) -> void:
	comet.velocity += acceleration_at(comet.position) * dt
	if cfg.wave_kick > 0.0:
		var slope := SheetMath.wave_slope(comet.position, waves, time, cfg.c_gravity, cfg.wave_lifetime)
		comet.velocity -= slope * (cfg.wave_kick * dt)
	var speed: float = comet.velocity.length()
	var cap: float = cfg.speed_cap(depth_at(comet.position)) if cfg.caps_energy() else cfg.max_speed
	if speed > cap:
		comet.velocity *= cap / speed
	elif speed < cfg.min_speed:
		comet.velocity *= 1.0 + dt
	comet.position += comet.velocity * dt
	_bounce_walls()

	# Event horizons are local: no propagation delay.
	for hole in holes:
		if hole.index == comet.immune_hole and time < comet.immune_until:
			continue
		if comet.position.distance_to(hole.position) < cfg.capture_radius(hole.mass):
			_swallow(hole)
			return

	if comet.position.y > cfg.goal_z:
		_goal(OPPONENT)
	elif comet.position.y < -cfg.goal_z:
		_goal(PLAYER)


func _bounce_walls() -> void:
	if comet.position.x > cfg.half_width:
		comet.position.x = cfg.half_width
		comet.velocity.x = -absf(comet.velocity.x) * cfg.wall_restitution
	elif comet.position.x < -cfg.half_width:
		comet.position.x = -cfg.half_width
		comet.velocity.x = absf(comet.velocity.x) * cfg.wall_restitution


func _swallow(hole: BlackHole) -> void:
	captures[hole.index] += 1
	comet.state = Comet.State.HELD
	comet.held_by = hole.index
	comet.hold_time = 0.0
	var offset := comet.position - hole.position
	comet.capture_angle = offset.angle()
	comet.orbit_dir = 1 if offset.cross(comet.velocity - hole.velocity) > 0.0 else -1
	comet.velocity = Vector2.ZERO
	hole.mass = minf(cfg.max_mass, hole.mass + cfg.swallow_mass_gain)
	_emit_wave(hole.position, cfg.wave_amp_swallow)
	swallowed.emit(hole.index)


## Aim angle from the hole's sideways velocity (used by touch controls and auto-spit).
func velocity_aim(hole_index: int) -> float:
	var v: float = holes[hole_index].velocity.x * cfg.spit_aim_per_velocity
	return clampf(v, -cfg.spit_max_angle, cfg.spit_max_angle)


## Called by controllers. Returns true if the spit happened.
func request_spit(hole_index: int, angle: float) -> bool:
	if comet.state != Comet.State.HELD or comet.held_by != hole_index:
		return false
	if comet.hold_time < cfg.min_hold_time:
		return false
	spit(hole_index, angle)
	return true


## Fires the held comet out as a jet. Angle 0 = straight at the opponent's goal.
func spit(hole_index: int, angle: float) -> void:
	var hole: BlackHole = holes[hole_index]
	angle = clampf(angle, -cfg.spit_max_angle, cfg.spit_max_angle)
	var dir := Vector2(sin(angle), cos(angle) * attack_dir(hole_index))
	hole.mass = maxf(cfg.base_mass, hole.mass - cfg.spit_mass_loss)
	# Heavier holes launch from further out so the comet always escapes.
	var r0: float = cfg.spit_base_distance + (hole.mass - cfg.base_mass) * cfg.spit_distance_per_mass
	var start: Vector2 = hole.position + dir * r0
	start.x = clampf(start.x, -cfg.half_width + 0.1, cfg.half_width - 0.1)
	comet.position = start
	comet.velocity = dir * cfg.spit_speed
	comet.state = Comet.State.FREE
	comet.held_by = -1
	comet.immune_hole = hole_index
	comet.immune_until = time + cfg.spit_immunity
	_emit_wave(hole.position, cfg.wave_amp_spit)
	spat.emit(hole_index)


func _goal(scorer: int) -> void:
	score[scorer] += 1
	var line_z: float = cfg.goal_z if scorer == OPPONENT else -cfg.goal_z
	_emit_wave(Vector2(comet.position.x, line_z), cfg.wave_amp_goal)
	comet.state = Comet.State.RESPAWNING
	comet.respawn_timer = cfg.respawn_delay
	# Serve toward the player who conceded.
	comet.serve_dir = 1 if scorer == OPPONENT else -1
	goal_scored.emit(scorer)
	if score[scorer] >= cfg.points_to_win:
		is_over = true
		match_over.emit(scorer)


# --- Waves & spacetime sheet (shared with the grid shader) ----------------------


func _emit_wave(p: Vector2, amplitude: float) -> void:
	if cfg.instant_gravity:
		return
	waves.append(Vector4(p.x, p.y, time, amplitude))
	while waves.size() > cfg.max_waves:
		waves.pop_front()
	wave_emitted.emit(p, amplitude)


func _prune_waves() -> void:
	while not waves.is_empty() and time - waves[0].z > cfg.wave_lifetime:
		waves.pop_front()


## The active waves that `hole` did not send itself, i.e. that can hit it: a hole is slower than
## its own waves, so they never catch it. Its own waves started exactly where it was at the time.
func waves_hitting(hole: BlackHole) -> Array[Vector4]:
	return waves.filter(
		func(w: Vector4) -> bool:
			var then: Vector3 = hole.history.sample(time - w.z)
			return Vector2(then.x - w.x, then.y - w.y).length() > OWN_WAVE_DISTANCE
	)


## Visual height of the spacetime sheet at `p`. Must match spacetime_grid.gdshader.
func sheet_height(p: Vector2) -> float:
	var y := 0.0
	for hole in holes:
		var s: Vector3 = retarded_state(hole, p)
		var d2: float = Vector2(s.x - p.x, s.y - p.y).length_squared()
		y -= SheetMath.dent(d2, s.z)
	for w in cfg.wells:
		y -= SheetMath.dent(p.distance_squared_to(w.position), w.mass)
	y = maxf(y, -SheetMath.MAX_DEPTH)
	for w in waves:
		y += SheetMath.wave_height(p, w, time, cfg.c_gravity, cfg.wave_lifetime)
	return y
