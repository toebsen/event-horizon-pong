class_name NearPassDetector
extends RefCounted
## Spots a near miss: the free comet comes close to one hole and gets away without being
## swallowed. The comet leaving right after that hole's own spit doesn't count.

var _hole_index: int
var _enter_radii: float
var _exit_factor: float
var _inside: bool = false


func _init(hole_index: int, enter_capture_radii: float, exit_factor: float) -> void:
	_hole_index = hole_index
	_enter_radii = enter_capture_radii
	_exit_factor = exit_factor


## Call once per frame; returns true on the frame the comet escapes the near zone.
func update(sim: GravitySim) -> bool:
	var comet := sim.comet
	var own_spit := comet.immune_hole == _hole_index and sim.time < comet.immune_until
	if not comet.is_free() or own_spit:
		_inside = false
		return false
	var hole: BlackHole = sim.holes[_hole_index]
	var near := sim.cfg.horizon_radius(hole.mass) * sim.cfg.capture_factor * _enter_radii
	var distance := comet.position.distance_to(hole.position)
	if distance < near:
		_inside = true
		return false
	if _inside and distance > near * _exit_factor:
		_inside = false
		return true
	return false
