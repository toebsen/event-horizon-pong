class_name DailyProgress
extends RefCounted
## Best stars per UTC day of the daily anomaly, as the bitmask of goals met that day (bit i =
## goal i, as `LevelDef.stars_earned`). Which anomaly a day holds is `DailyDef.for_day`.

var _stars: Dictionary[int, int] = {}


## The goals met on `day` so far; 0 for a day not won.
func stars(day: int) -> int:
	return _stars.get(day, 0)


## ORs `mask` into the day's stars. Returns true if that added a star.
func record(day: int, mask: int) -> bool:
	var before := stars(day)
	var after := before | mask
	if after == before:
		return false
	_stars[day] = after
	return true


## Day → bitmask, as `from_dict` reads it.
func to_dict() -> Dictionary:
	return _stars.duplicate()


## Reads a dictionary of day (an int or a numeric string, as a config file keys it) to bitmask.
## Entries that are not a day with a non-negative int are dropped (a hand-edited file).
static func from_dict(data: Dictionary) -> DailyProgress:
	var progress := DailyProgress.new()
	for key: Variant in data:
		var mask: Variant = data[key]
		var text := str(key)
		if text.is_valid_int() and typeof(mask) == TYPE_INT and int(mask) >= 0:
			progress._stars[text.to_int()] = int(mask)
	return progress
