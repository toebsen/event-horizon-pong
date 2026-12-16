class_name MatchRecorder
extends RefCounted
## Debug builds only: records a match tick by tick to `user://recordings/*.csv` so a playtest can be
## analysed afterwards (`just pull-recordings` copies them from the phone to recordings/).
## Reads sim state and signals, never writes to the sim.
##
## File layout: `# key=value` header lines, then one CSV row per physics tick. `event` is empty
## except on the tick of a swallow, spit, goal or serve. Columns per hole: position, the target the
## controller asked for (the player's finger, or the AI's plan), mass.

const DIR := "user://recordings"
const KEEP := 100
const COLUMNS := (
	"t,comet_x,comet_z,comet_vx,comet_vz,comet_state,"
	+ "h0_x,h0_z,h0_tx,h0_tz,h0_mass,h1_x,h1_z,h1_tx,h1_tz,h1_mass,score0,score1,event"
)

var _header: PackedStringArray = []
var _rows: PackedStringArray = []
var _pending_events: PackedStringArray = []
var _path: String
var _dir: String


## `label` names the level or mode, `ai_name` the opponent's profile.
func start(sim: GravitySim, label: String, ai_name: String, dir: String = DIR) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	_dir = dir
	_path = "%s/%s_%s.csv" % [dir, stamp, label]
	_header = PackedStringArray(
		[
			"# label=%s" % label,
			"# ai=%s" % ai_name,
			"# started=%s" % stamp,
			"# app_version=%s" % str(ProjectSettings.get_setting("application/config/version", "")),
			"# device=%s" % OS.get_model_name(),
			"# tick_dt=%f" % sim.fixed_dt,
			"# rng_seed=%d" % sim.cfg.rng_seed,
			"# config=%s" % _config_line(sim.cfg),
			COLUMNS,
		]
	)
	sim.swallowed.connect(func(h: int) -> void: _pending_events.append("swallow%d" % h))
	sim.spat.connect(func(h: int) -> void: _pending_events.append("spit%d" % h))
	sim.goal_scored.connect(func(s: int) -> void: _pending_events.append("goal%d" % s))
	sim.served.connect(func() -> void: _pending_events.append("serve"))


## Call once per physics tick, after `sim.step()`.
func record(sim: GravitySim) -> void:
	var c := sim.comet
	var a := sim.holes[0]
	var b := sim.holes[1]
	(
		_rows
		. append(
			(
				"%.3f,%.3f,%.3f,%.3f,%.3f,%d,%.3f,%.3f,%.3f,%.3f,%.1f,%.3f,%.3f,%.3f,%.3f,%.1f,%d,%d,%s"
				% [
					sim.time,
					c.position.x,
					c.position.y,
					c.velocity.x,
					c.velocity.y,
					c.state,
					a.position.x,
					a.position.y,
					a.target.x,
					a.target.y,
					a.mass,
					b.position.x,
					b.position.y,
					b.target.x,
					b.target.y,
					b.mass,
					sim.score[0],
					sim.score[1],
					"|".join(_pending_events),
				]
			)
		)
	)
	_pending_events.clear()


## Writes the file (again, if called twice) and drops the oldest recordings beyond `KEEP`.
func save() -> void:
	if _rows.size() < 60:
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file == null:
		push_warning("MatchRecorder: cannot write %s" % _path)
		return
	file.store_string("\n".join(_header) + "\n" + "\n".join(_rows) + "\n")
	file.close()
	var names := Array(DirAccess.get_files_at(_dir)).filter(
		func(n: String) -> bool: return n.ends_with(".csv")
	)
	names.sort()
	for old: String in names.slice(0, maxi(0, names.size() - KEEP)):
		DirAccess.remove_absolute("%s/%s" % [_dir, old])


static func _config_line(cfg: SimConfig) -> String:
	var parts := PackedStringArray()
	for key in [
		"g_constant",
		"max_speed",
		"body_radius",
		"horizons",
		"instant_gravity",
		"c_gravity",
		"half_width",
		"player_speed",
		"ai_speed",
		"points_to_win",
	]:
		parts.append("%s:%s" % [key, str(cfg.get(key))])
	parts.append("wells:%d" % cfg.wells.size())
	return " ".join(parts)
