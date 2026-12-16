class_name FactDiagram
extends Control
## Small looping animation on a tutorial fact card, so the card shows the idea instead of
## explaining it in a paragraph. Drawn with `_draw` in the game's colours; display only.
##
## - STEER: the hole moves, its pull spreads in rings at c, and the comet feels the hole where
##   it was (the ghost ring), not where it is.
## - SLING: a comet's path bends around the hole; the dotted line is the path without gravity.
## - SPIT: the hole captures the comet, which circles in its disk while the hole is heavier,
##   then flings it out along a jet and gets lighter.
## - MASS: a hole at base mass next to one that just captured: the heavy one has a bigger
##   horizon and a wider pull but swings more slowly, and its leftover disk gas blows away.

const LABEL_COLOR := Color(0.75, 0.78, 0.9)
const HOLE_RADIUS := 18.0
const COMET_RADIUS := 7.0
const LABEL_SIZE := 18

## STEER: speed of gravity in the drawing (px/s), and how far and how fast the hole swings.
const C_PX := 110.0
const SWING := 95.0
const SWING_PERIOD := 4.0
const RIPPLE_EVERY := 0.5
## SLING: start, velocity and pull strength of the simulated comet.
const SLING_START := Vector2(20.0, 70.0)
const SLING_VELOCITY := Vector2(230.0, 0.0)
const SLING_GM := 1.6e6
const SLING_SECONDS := 2.2
## MASS: mass ratio after a capture, seconds it stays heavy, seconds it takes to evaporate.
const MASS_HEAVY := 2.0
const MASS_HOLD := 1.5
const MASS_EVAPORATE := 3.0
## SPIT: seconds of approach, hold and jet.
const SPIT_PHASES := Vector3(1.2, 0.8, 1.4)

var kind: TutorialStep.Kind = TutorialStep.Kind.STEER:
	set(value):
		kind = value
		_time = 0.0
		queue_redraw()

var _time: float = 0.0
var _sling_path := PackedVector2Array()


func _ready() -> void:
	_sling_path = _simulate_sling()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _hole_color() -> Color:
	return Settings.palette().player


func _comet_color() -> Color:
	return Settings.palette().comet_coma


func _draw() -> void:
	match kind:
		TutorialStep.Kind.STEER:
			_draw_steer()
		TutorialStep.Kind.SLING:
			_draw_sling()
		TutorialStep.Kind.SPIT:
			_draw_spit()
		TutorialStep.Kind.MASS:
			_draw_mass()


# --- STEER: gravity has a speed ---------------------------------------------------------


func _hole_at(t: float) -> Vector2:
	return Vector2(size.x * 0.32 + SWING * sin(TAU * t / SWING_PERIOD), size.y * 0.625)


func _draw_steer() -> void:
	var comet := Vector2(size.x * 0.85, size.y * 0.25)
	# Ripples: each was sent from where the hole was, and has spread at c since.
	var newest: float = floorf(_time / RIPPLE_EVERY) * RIPPLE_EVERY
	for k in 8:
		var sent: float = newest - k * RIPPLE_EVERY
		var radius: float = C_PX * (_time - sent)
		var fade: float = clampf(1.0 - radius / (size.x * 0.9), 0.0, 1.0)
		if fade > 0.0:
			draw_arc(_hole_at(sent), radius, 0.0, TAU, 64, Color(_hole_color(), 0.35 * fade), 2.0, true)
	# Where the comet feels the hole: solve t_r = now - |comet - x(t_r)| / c.
	var t_r: float = _time
	for _i in 4:
		t_r = _time - comet.distance_to(_hole_at(t_r)) / C_PX
	var ghost := _hole_at(t_r)
	_dashed_line(comet, ghost, Color(_comet_color(), 0.7))
	draw_arc(ghost, HOLE_RADIUS, 0.0, TAU, 48, Color(_hole_color(), 0.8), 2.0, true)
	_label(ghost + Vector2(-60.0, -HOLE_RADIUS - 10.0), "felt from here")
	var hole := _hole_at(_time)
	_hole(hole, HOLE_RADIUS)
	_label(hole + Vector2(-18.0, HOLE_RADIUS + 24.0), "now")
	_comet(comet)


# --- SLING: gravity bends the path ----------------------------------------------------


func _sling_hole() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.625)


func _simulate_sling() -> PackedVector2Array:
	var hole := Vector2(250.0, 150.0)  # matches _sling_hole() at the card's minimum size
	var p := SLING_START
	var v := SLING_VELOCITY
	var dt := 1.0 / 120.0
	var path := PackedVector2Array()
	for _i in int(SLING_SECONDS / dt):
		var d := hole - p
		var r2: float = d.length_squared() + 400.0
		v += d * (SLING_GM / (r2 * sqrt(r2))) * dt
		p += v * dt
		path.append(p)
	return path


func _draw_sling() -> void:
	var shift := _sling_hole() - Vector2(250.0, 150.0)
	var straight_end := SLING_START + SLING_VELOCITY * SLING_SECONDS
	_dashed_line(SLING_START + shift, straight_end + shift, Color(LABEL_COLOR, 0.5))
	_label(Vector2(size.x - 150.0, SLING_START.y - 12.0) + shift, "without gravity")
	_hole(_sling_hole(), HOLE_RADIUS)
	var n: int = _sling_path.size()
	var loop: float = SLING_SECONDS + 0.6
	var shown: int = mini(n, int(fmod(_time, loop) / SLING_SECONDS * n))
	for i in range(1, shown):
		var a: float = 0.25 + 0.55 * float(i) / float(maxi(shown, 1))
		draw_line(_sling_path[i - 1] + shift, _sling_path[i] + shift, Color(_comet_color(), a), 3.0, true)
	if shown > 0:
		_comet(_sling_path[shown - 1] + shift)
	if shown >= n:
		_label(_sling_path[n - 1] + shift + Vector2(-150.0, -14.0), "bent by your pull")


# --- SPIT: capture, circle, jet -------------------------------------------------------------


func _draw_spit() -> void:
	var hole := Vector2(size.x * 0.5, size.y * 0.7)
	var from := Vector2(size.x * 0.1, size.y * 0.15)
	var to := Vector2(size.x * 0.62, -10.0)
	var loop: float = SPIT_PHASES.x + SPIT_PHASES.y + SPIT_PHASES.z + 0.4
	var t: float = fmod(_time, loop)
	var big := HOLE_RADIUS * 1.35
	if t < SPIT_PHASES.x:
		var k: float = ease(t / SPIT_PHASES.x, 2.2)
		_hole(hole, HOLE_RADIUS)
		_comet(from.lerp(hole, k))
		_label(Vector2(12.0, size.y - 12.0), "1  capture")
	elif t < SPIT_PHASES.x + SPIT_PHASES.y:
		var k: float = (t - SPIT_PHASES.x) / SPIT_PHASES.y
		var radius: float = lerpf(HOLE_RADIUS, big, minf(1.0, k * 3.0))
		_hole(hole, radius)
		var a: float = _time * 7.0
		_comet(hole + Vector2(cos(a), sin(a) * 0.45) * radius * 2.0)
		_label(Vector2(12.0, size.y - 12.0), "2  circling: heavier")
	else:
		var k: float = clampf((t - SPIT_PHASES.x - SPIT_PHASES.y) / SPIT_PHASES.z, 0.0, 1.0)
		var p := hole.lerp(to, ease(k, 0.6))
		draw_line(hole, p, Color(_comet_color(), 0.8 * (1.0 - k)), 6.0, true)
		_hole(hole, lerpf(big, HOLE_RADIUS, minf(1.0, k * 3.0)))
		_comet(p)
		_label(Vector2(12.0, size.y - 12.0), "3  spit: lighter")


# --- MASS: heavier is stronger but slower, and its disk gas blows away ---------------------------------


func _draw_mass() -> void:
	var t: float = fmod(_time, MASS_HOLD + MASS_EVAPORATE + 0.5)
	var k: float = smoothstep(MASS_HOLD, MASS_HOLD + MASS_EVAPORATE, t)
	var heavy: float = lerpf(MASS_HEAVY, 1.0, k)
	_draw_swinging_hole(Vector2(size.x * 0.27, size.y * 0.5), 1.0)
	_draw_swinging_hole(Vector2(size.x * 0.73, size.y * 0.5), heavy)
	_label(Vector2(size.x * 0.27 - 42.0, size.y - 12.0), "base mass")
	var right := "after a capture" if t < MASS_HOLD else "gas blowing off"
	_label(Vector2(size.x * 0.73 - 66.0, size.y - 12.0), right)


## A hole of `mass` (1 = base) swinging sideways: heavier means a bigger horizon, a wider pull
## and a smaller, slower swing (top speed ∝ mass^-0.7, as in the game).
func _draw_swinging_hole(center: Vector2, mass: float) -> void:
	var swing: float = 55.0 * pow(mass, -0.7)
	var p := center + Vector2(swing * sin(TAU * _time / 1.6), 0.0)
	for ring in 3:
		var radius: float = (34.0 + ring * 18.0) * sqrt(mass)
		draw_arc(p, radius, 0.0, TAU, 48, Color(_hole_color(), 0.28 - ring * 0.08), 2.0, true)
	_hole(p, HOLE_RADIUS * (0.6 + 0.4 * mass))


# --- Shapes -------------------------------------------------------------------------------


func _hole(p: Vector2, radius: float) -> void:
	draw_circle(p, radius * 1.9, Color(_hole_color(), 0.12))
	draw_circle(p, radius * 1.4, Color(_hole_color(), 0.25))
	draw_circle(p, radius, Color(0.02, 0.02, 0.05))
	draw_arc(p, radius, 0.0, TAU, 48, Color.WHITE, 2.5, true)


func _comet(p: Vector2) -> void:
	draw_circle(p, COMET_RADIUS * 2.4, Color(_comet_color(), 0.18))
	draw_circle(p, COMET_RADIUS * 1.5, Color(_comet_color(), 0.4))
	draw_circle(p, COMET_RADIUS * 0.7, Color.WHITE)


func _dashed_line(a: Vector2, b: Vector2, color: Color) -> void:
	draw_dashed_line(a, b, color, 2.0, 8.0, true, true)


func _label(p: Vector2, text: String) -> void:
	draw_string(ThemeDB.fallback_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, LABEL_COLOR)
