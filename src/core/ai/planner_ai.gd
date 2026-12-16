class_name PlannerAI
extends RefCounted
## Model-predictive opponent: every `think_interval` it simulates the next
## ~1.6 s for a set of candidate target points — using the same retarded
## gravity as the real game — and steers toward the best one.
##
## The candidates of one plan are scored a slice per tick across the think interval, all
## against a snapshot of the moment the plan started, so no single tick pays for the whole
## plan and the choice is the same as planning in one go (it just lands a few ticks later).
##
## Assumes the opponent hole stays where it is, and ignores ripples: with `SimConfig.wave_kick` on,
## the comet strays from its predictions and the planner is slightly weaker. Pure logic: call `update()`
## once per physics tick.

const SCORE_CONCEDE := 300.0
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
## Test hook. While true, `_evaluate` records where its model put the comet at each step and the
## acceleration it applied there, for the last candidate scored. Off in play: it costs a branch.
var probe := false
var probe_positions := PackedVector2Array()
var probe_accelerations := PackedVector2Array()
var probe_caps := PackedFloat32Array()

var _next_think: float = 0.0
var _hold_started_at: float = -1.0
var _spit_delay: float = 0.8
## Simulated future path of our own hole: Vector3(x, z, mass) per step.
var _trail := PackedVector3Array()
## Snapshot of the state the current plan starts from (see `_take_snapshot`).
var _o_time: float = 0.0
var _o_target := Vector2.ZERO
var _o_hole_pos := Vector2.ZERO
var _o_hole_vel := Vector2.ZERO
var _o_mass: float = 0.0
var _o_speed_limit: float = 0.0
var _o_comet_pos := Vector2.ZERO
var _o_comet_vel := Vector2.ZERO
## The level's fixed wells (`SimConfig.well_data`): (x, z, mass, radius²).
var _o_wells := PackedVector4Array()
## Plan in progress: candidates, how many are scored, how many per tick, best so far.
var _planning := false
var _plan_candidates := PackedVector2Array()
var _plan_cursor: int = 0
var _plan_slice: int = 1
var _plan_best := Vector2.ZERO
var _plan_best_score: float = -INF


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
		_planning = false
		_handle_spit(sim)
		return
	_hold_started_at = -1.0

	if _planning:
		if comet.state == Comet.State.FREE:
			if _evaluate_next(sim, _plan_slice):
				_finish_plan(me)
			return
		_planning = false  # the rally changed under the plan: drop it

	if sim.time < _next_think:
		return
	_next_think = sim.time + profile.think_interval

	if comet.state != Comet.State.FREE:
		var home_z: float = (
			sim.cfg.ai_start_z if hole_index == GravitySim.OPPONENT else sim.cfg.player_start_z
		)
		me.target = Vector2(0.0, home_z)
		return

	_begin_plan(sim)
	var ticks: int = maxi(1, floori(profile.think_interval / sim.fixed_dt))
	_plan_slice = ceili(float(_plan_candidates.size()) / float(ticks))
	_planning = true
	if _evaluate_next(sim, _plan_slice):
		_finish_plan(me)


## Returns the best target point for our hole, evaluating every candidate now. For tests and
## benchmarks: it reuses the plan state, so calling it mid-plan replaces the spread plan.
func plan(sim: GravitySim) -> Vector2:
	_begin_plan(sim)
	_evaluate_next(sim, _plan_candidates.size())
	return _plan_best


## True while a plan is being scored across ticks.
func is_planning() -> bool:
	return _planning


func _begin_plan(sim: GravitySim) -> void:
	_take_snapshot(sim)
	_plan_candidates = _candidates(sim.holes[hole_index], sim.comet)
	_plan_cursor = 0
	_plan_best = _o_target
	_plan_best_score = -INF


## Scores up to `count` more candidates; returns true once every candidate is scored.
func _evaluate_next(sim: GravitySim, count: int) -> bool:
	var end: int = mini(_plan_cursor + count, _plan_candidates.size())
	while _plan_cursor < end:
		var candidate: Vector2 = _plan_candidates[_plan_cursor]
		var s: float = _evaluate(sim, candidate)
		if s > _plan_best_score:
			_plan_best_score = s
			_plan_best = candidate
		_plan_cursor += 1
	return _plan_cursor >= _plan_candidates.size()


func _finish_plan(me: BlackHole) -> void:
	_planning = false
	var best := _plan_best
	if profile.target_noise > 0.0:
		best += Vector2(rng.randfn(), rng.randfn()) * profile.target_noise
	me.target = best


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


## Freezes the state a plan starts from, so every candidate is scored against the same
## moment even when the evaluation is spread over later ticks.
func _take_snapshot(sim: GravitySim) -> void:
	var me: BlackHole = sim.holes[hole_index]
	_o_time = sim.time
	_o_target = me.target
	_o_hole_pos = me.position
	_o_hole_vel = me.velocity
	_o_mass = me.mass
	_o_speed_limit = me.effective_speed(sim.cfg.base_mass)
	_o_comet_pos = sim.comet.position
	_o_comet_vel = sim.comet.velocity
	_o_wells = sim.cfg.well_data()


## Scores one candidate target by simulating the comet forward from the snapshot. Hot path:
## the math of BlackHole.steer, HoleHistory.sample, GravitySim.retarded_state and
## GravitySim.pull (holes and wells) is inlined on locals, so keep it in step with those.
func _evaluate(sim: GravitySim, candidate: Vector2) -> float:
	var cfg: SimConfig = sim.cfg
	var me: BlackHole = sim.holes[hole_index]
	var opp: BlackHole = sim.holes[1 - hole_index]
	var dir: float = float(GravitySim.attack_dir(hole_index))
	var sdt: float = profile.step_dt
	var tgt: Vector2 = me.clamp_target(candidate, cfg.half_width)
	var speed_limit: float = _o_speed_limit
	var steer_gain: float = cfg.steer_gain
	var steer_k: float = minf(1.0, sdt * cfg.steer_response)
	var inv_c: float = cfg.inverse_c()
	var g: float = cfg.g_constant
	var soft: float = cfg.hole_softening()
	var iterations: int = cfg.retarded_iterations
	var max_v: float = cfg.max_speed
	var energy_cap: bool = cfg.caps_energy()
	var half_width: float = cfg.half_width
	var restitution: float = cfg.wall_restitution
	var goal_z: float = cfg.goal_z
	var capture: float = cfg.capture_radius(_o_mass) * SELF_CAPTURE_MARGIN
	var capture2: float = capture * capture
	var mass: float = _o_mass
	var wells: PackedVector4Array = _o_wells
	var well_count: int = wells.size()
	# History ages are measured from now; the snapshot is `age_offset` seconds old.
	var t0: float = _o_time
	var age_offset: float = sim.time - t0

	var my_hist: HoleHistory = me.history
	var my_samples: PackedVector3Array = my_hist.samples
	var my_head: int = my_hist.head
	var my_cap: int = my_hist.capacity
	var my_last: float = float(my_hist.count - 1)
	var my_last_i: int = my_hist.count - 1
	var my_dt: float = my_hist.dt
	var op_hist: HoleHistory = opp.history
	var op_samples: PackedVector3Array = op_hist.samples
	var op_head: int = op_hist.head
	var op_cap: int = op_hist.capacity
	var op_last: float = float(op_hist.count - 1)
	var op_last_i: int = op_hist.count - 1
	var op_dt: float = op_hist.dt
	var op_now: Vector3 = _history_at(op_samples, op_head, op_cap, op_last, op_last_i, op_dt, age_offset)

	var hp: Vector2 = _o_hole_pos
	var hv: Vector2 = _o_hole_vel
	var p: Vector2 = _o_comet_pos
	var v: Vector2 = _o_comet_vel
	var t: float = t0
	var score := 0.0
	var finished := false
	_trail[0] = Vector3(hp.x, hp.y, mass)
	var n := 1
	if probe:
		probe_positions.clear()
		probe_accelerations.clear()
		probe_caps.clear()

	for s in profile.horizon_steps:
		var desired: Vector2 = (tgt - hp) * steer_gain
		if desired.length() > speed_limit:
			desired = desired.normalized() * speed_limit
		hv = hv + (desired - hv) * steer_k
		hp = hp + hv * sdt
		t += sdt
		_trail[n] = Vector3(hp.x, hp.y, mass)
		n += 1

		# Own pull: past from real history, future from the simulated trail.
		var src: Vector3 = _trail[n - 1]
		for _k in iterations:
			var tr: float = t - p.distance_to(Vector2(src.x, src.y)) * inv_c
			if tr <= t0:
				var hf: float = clampf((t0 - tr + age_offset) / my_dt, 0.0, my_last)
				var h0: int = int(hf)
				var h1: int = mini(h0 + 1, my_last_i)
				src = my_samples[posmod(my_head - h0, my_cap)].lerp(
					my_samples[posmod(my_head - h1, my_cap)], hf - float(h0)
				)
			else:
				var fi: float = (tr - t0) / sdt
				var i0: int = mini(int(floor(fi)), n - 1)
				var i1: int = mini(i0 + 1, n - 1)
				src = _trail[i0].lerp(_trail[i1], fi - float(i0))
		var d := Vector2(src.x - p.x, src.y - p.y)
		var r2: float = d.length_squared() + soft
		# Each source's well depth G·M/r (GravitySim.depth) also gives its pull, depth·d/r², so the
		# energy cap's depth sum costs one addition per source.
		var well: float = g * src.z / sqrt(r2)
		var depth: float = well
		var acc: Vector2 = d * (well / r2)
		if (p - hp).length_squared() < capture2:
			score += profile.capture_score + s
			finished = true
			break

		# Opponent: assumed to stay put; we only know its past (as of the snapshot).
		var os: Vector3 = op_now
		for _k in iterations:
			var age: float = p.distance_to(Vector2(os.x, os.y)) * inv_c
			var of: float = clampf((age + age_offset) / op_dt, 0.0, op_last)
			var o0: int = int(of)
			var o1: int = mini(o0 + 1, op_last_i)
			os = op_samples[posmod(op_head - o0, op_cap)].lerp(
				op_samples[posmod(op_head - o1, op_cap)], of - float(o0)
			)
		d = Vector2(os.x - p.x, os.y - p.y)
		r2 = d.length_squared() + soft
		well = g * os.z / sqrt(r2)
		depth += well
		acc += d * (well / r2)

		# Fixed wells: a static field, so there is no delay to solve.
		for k in well_count:
			var w: Vector4 = wells[k]
			d = Vector2(w.x - p.x, w.y - p.y)
			r2 = d.length_squared() + w.w
			well = g * w.z / sqrt(r2)
			depth += well
			acc += d * (well / r2)

		var cap: float = max_v
		if energy_cap:
			cap = sqrt(max_v * max_v + 2.0 * depth)
		if probe:
			probe_positions.append(p)
			probe_accelerations.append(acc)
			probe_caps.append(cap)
		v += acc * sdt
		if v.length() > cap:
			v = v.normalized() * cap
		p += v * sdt
		if p.x > half_width:
			p.x = half_width
			v.x = -absf(v.x) * restitution
		elif p.x < -half_width:
			p.x = -half_width
			v.x = absf(v.x) * restitution
		if p.y * dir < -goal_z:
			score -= SCORE_CONCEDE - s
			finished = true
			break
		if p.y * dir > goal_z:
			score += SCORE_GOAL
			finished = true
			break

	if not finished:
		score += v.y * dir * W_VELOCITY + p.y * dir * W_PROGRESS - absf(p.x) * W_CENTER
		score -= maxf(0.0, CLOSE_RADIUS - p.distance_to(hp)) * W_CLOSE
	score -= candidate.distance_to(_o_hole_pos) * W_TRAVEL
	return score


## HoleHistory.sample() on unpacked fields (same interpolation, no method call or assert).
static func _history_at(
	samples: PackedVector3Array, head: int, cap: int, last: float, last_i: int, dt: float, age: float
) -> Vector3:
	var f: float = clampf(age / dt, 0.0, last)
	var i0: int = int(f)
	var i1: int = mini(i0 + 1, last_i)
	return samples[posmod(head - i0, cap)].lerp(samples[posmod(head - i1, cap)], f - float(i0))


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
