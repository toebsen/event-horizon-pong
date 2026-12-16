class_name DailyDef
extends Resource
## The daily anomaly pool. Instance: `config/daily/daily.tres`. Each entry is an ordinary LevelDef:
## its overrides are the anomaly, its intro the physics fact behind it, its goals the stars.

@export var anomalies: Array[LevelDef] = []


## The anomaly for UTC day `day` (days since 1970-01-01). Walks the pool in a shuffled order that
## changes every cycle, so every anomaly comes once per cycle and, with three or more, the first
## of a cycle is never the last of the one before. Pure: the order comes from a
## RandomNumberGenerator seeded with the cycle number, so it is the same on every device.
func for_day(day: int) -> LevelDef:
	var n := anomalies.size()
	assert(n > 0, "the daily pool is empty")
	var cycle := floori(float(day) / float(n))
	var order := _shuffled(cycle)
	if cycle > 0 and n >= 3 and order[0] == _shuffled(cycle - 1)[n - 1]:
		# Swap the first two: the last place, which the next cycle checks, stays as it was.
		var first: int = order[0]
		order[0] = order[1]
		order[1] = first
	return anomalies[order[posmod(day, n)]]


## The id the stars of UTC day `day` are kept under in `Progress.daily`.
static func day_id(day: int) -> StringName:
	return StringName(str(day))


## Indices into `anomalies` in the order cycle `cycle` plays them (Fisher-Yates).
func _shuffled(cycle: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = cycle
	var order: Array[int] = []
	for i in anomalies.size():
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := order[i]
		order[i] = order[j]
		order[j] = held
	return order
