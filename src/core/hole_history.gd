class_name HoleHistory
extends RefCounted
## Fixed-timestep ring buffer of a black hole's past states (x, z, mass).
##
## Because samples are taken every simulation tick, looking up the state
## `age` seconds ago is O(1): index = age / dt. The same layout is uploaded to
## the GPU (see SpacetimeGrid) so the shader can solve retarded positions too.

var dt: float
var capacity: int
var count: int = 0
## Index of the newest sample.
var head: int = -1
## Each sample: Vector3(x, z, mass).
var samples: PackedVector3Array


func _init(fixed_dt: float, seconds: float) -> void:
	dt = fixed_dt
	capacity = int(ceil(seconds / fixed_dt)) + 2
	samples.resize(capacity)


func push(x: float, z: float, mass: float) -> void:
	head = (head + 1) % capacity
	samples[head] = Vector3(x, z, mass)
	count = mini(count + 1, capacity)


## Returns Vector3(x, z, mass) as it was `age` seconds ago (linear interpolation,
## clamped to the oldest stored sample).
func sample(age: float) -> Vector3:
	assert(count > 0, "HoleHistory.sample() called before any push()")
	var f: float = clampf(age / dt, 0.0, float(count - 1))
	var i0: int = int(floor(f))
	var i1: int = mini(i0 + 1, count - 1)
	var t: float = f - float(i0)
	var a: Vector3 = samples[_index(i0)]
	var b: Vector3 = samples[_index(i1)]
	return a.lerp(b, t)


func newest() -> Vector3:
	return samples[head]


func _index(steps_back: int) -> int:
	return posmod(head - steps_back, capacity)
