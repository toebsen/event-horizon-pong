class_name PlannerAI
extends RefCounted
## Model-predictive opponent: every `think_interval` it simulates the next
## ~1.6 s for a set of candidate target points — using the same retarded
## gravity as the real game — and steers toward the best one.
##
## Assumes the opponent hole stays where it is. Pure logic: call `update()`
## once per physics tick.

const SCORE_CONCEDE := 300.0
const SCORE_SWALLOWED := 200.0
const SCORE_GOAL := 150.0
const W_VELOCITY := 3.0
const W_PROGRESS := 1.5
const W_CENTER := 0.2
const W_CLOSE := 20.0
const CLOSE_RADIUS := 1.2
const W_TRAVEL := 0.15
const SELF_CAPTURE_MARGIN := 1.4

var profile: AIProfile
var hole_index: int
var rng := RandomNumberGenerator.new()

var _next_think: float = 0.0
var _hold_started_at: float = -1.0
var _spit_delay: float = 0.8
## Simulated future path of our own hole: Vector3(x, z, mass) per step.
var _trail := PackedVector3Array()


func _init(ai_profile: AIProfile, index: int = 1, seed_value: int = 0) -> void:
	profile = ai_profile
	hole_index = index
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_trail.resize(profile.horizon_steps + 1)


## Applies profile settings that live on the simulated hole (call once).
func attach(sim: GravitySim) -> void:
	var base: float = sim.cfg.ai_speed if hole_index == GravitySim.OPPONENT else sim.cfg.player_speed
	sim.holes[hole_index].max_speed = base * profile.speed_scale


func update(sim: GravitySim) -> void:
	var me: BlackHole = sim.holes[hole_index]
	var comet: Comet = sim.comet

	if comet.state == Comet.State.HELD and comet.held_by == hole_index:
		_handle_spit(sim)
		return
	_hold_started_at = -1.0

	if sim.time < _next_think:
		return
	_next_think = sim.time + profile.think_interval

	if comet.state != Comet.State.FREE:
		var home_z: float = (
			sim.cfg.ai_start_z if hole_index == GravitySim.OPPONENT else sim.cfg.player_start_z
		)
		me.target = Vector2(0.0, home_z)
		return

	var best := plan(sim)
	if profile.target_noise > 0.0:
		best += Vector2(rng.randfn(), rng.randfn()) * profile.target_noise
	me.target = best


## Returns the best target point for our hole.
func plan(sim: GravitySim) -> Vector2:
	var me: BlackHole = sim.holes[hole_index]
	var comet: Comet = sim.comet
	var best_score := -INF
	var best: Vector2 = me.target
	for candidate in _candidates(me, comet):
		var s: float = _evaluate(sim, candidate)
		if s > best_score:
			best_score = s
			best = candidate
	return best


func _candidates(me: BlackHole, comet: Comet) -> PackedVector2Array:
	var out := PackedVector2Array([me.position])
	for i in profile.grid_columns:
		for j in profile.grid_rows:
			var x: float = -5.0 + 10.0 * float(i) / float(maxi(1, profile.grid_columns - 1))
			var z: float = (
				me.zone.x + (me.zone.y - me.zone.x) * float(j) / float(maxi(1, profile.grid_rows - 1))
			)
			out.append(Vector2(x, z))
	for i in profile.ring_points:
		var a: float = TAU * float(i) / float(profile.ring_points)
		for r in profile.ring_radii:
			out.append(comet.position + Vector2(cos(a), sin(a)) * r)
	return out


func _evaluate(sim: GravitySim, candidate: Vector2) -> float:
	var cfg: SimConfig = sim.cfg
	var me: BlackHole = sim.holes[hole_index]
	var opp: BlackHole = sim.holes[1 - hole_index]
	var dir: int = GravitySim.attack_dir(hole_index)
	var sdt: float = profile.step_dt
	var tgt: Vector2 = me.clamp_target(candidate, cfg.half_width)
	var speed_limit: float = me.effective_speed(cfg.base_mass)

	var hp: Vector2 = me.position
	var hv: Vector2 = me.velocity
	var p: Vector2 = sim.comet.position
	var v: Vector2 = sim.comet.velocity
	var t: float = sim.time
	var score := 0.0
	var finished := false
	_trail[0] = Vector3(hp.x, hp.y, me.mass)
	var n := 1

	for s in profile.horizon_steps:
		var r: PackedVector2Array = BlackHole.steer(
			hp, hv, tgt, speed_limit, cfg.steer_gain, cfg.steer_response, sdt
		)
		hp = r[0]
		hv = r[1]
		t += sdt
		_trail[n] = Vector3(hp.x, hp.y, me.mass)
		n += 1

		# Own pull: past from real history, future from the simulated trail.
		var src: Vector3 = _trail[n - 1]
		for _k in cfg.retarded_iterations:
			var tr: float = t - p.distance_to(Vector2(src.x, src.y)) / cfg.c_gravity
			if tr <= sim.time:
				src = me.history.sample(sim.time - tr)
			else:
				var fi: float = (tr - sim.time) / sdt
				var i0: int = mini(int(floor(fi)), n - 1)
				var i1: int = mini(i0 + 1, n - 1)
				src = _trail[i0].lerp(_trail[i1], fi - float(i0))
		var acc: Vector2 = GravitySim.pull(p, src, cfg.g_constant, cfg.softening)
		if p.distance_to(hp) < cfg.horizon_radius(me.mass) * SELF_CAPTURE_MARGIN:
			score -= SCORE_SWALLOWED - s
			finished = true
			break

		# Opponent: assumed to stay put; we only know its past.
		acc += GravitySim.pull(p, sim.retarded_state(opp, p), cfg.g_constant, cfg.softening)

		v += acc * sdt
		if v.length() > cfg.max_speed:
			v = v.normalized() * cfg.max_speed
		p += v * sdt
		if p.x > cfg.half_width:
			p.x = cfg.half_width
			v.x = -absf(v.x) * cfg.wall_restitution
		elif p.x < -cfg.half_width:
			p.x = -cfg.half_width
			v.x = absf(v.x) * cfg.wall_restitution
		if p.y * dir < -cfg.goal_z:
			score -= SCORE_CONCEDE - s
			finished = true
			break
		if p.y * dir > cfg.goal_z:
			score += SCORE_GOAL
			finished = true
			break

	if not finished:
		score += v.y * dir * W_VELOCITY + p.y * dir * W_PROGRESS - absf(p.x) * W_CENTER
		score -= maxf(0.0, CLOSE_RADIUS - p.distance_to(hp)) * W_CLOSE
	score -= candidate.distance_to(me.position) * W_TRAVEL
	return score


func _handle_spit(sim: GravitySim) -> void:
	if _hold_started_at < 0.0:
		_hold_started_at = sim.time
		_spit_delay = rng.randf_range(profile.spit_delay_min, profile.spit_delay_max)
		sim.holes[hole_index].target = sim.holes[hole_index].position
	if sim.time - _hold_started_at >= _spit_delay:
		if sim.request_spit(hole_index, aim_angle(sim) + rng.randfn() * profile.aim_noise):
			_hold_started_at = -1.0


## Aims the jet at the side of the goal away from the opponent.
func aim_angle(sim: GravitySim) -> float:
	var me: BlackHole = sim.holes[hole_index]
	var opp: BlackHole = sim.holes[1 - hole_index]
	var dir: int = GravitySim.attack_dir(hole_index)
	var tx: float = -4.6 if opp.position.x > 0.0 else 4.6
	var dz: float = absf(dir * sim.cfg.goal_z - me.position.y)
	return atan2(tx - me.position.x, dz)
