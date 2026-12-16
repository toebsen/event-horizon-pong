class_name StarRecord
extends RefCounted
## Best stars per id, as the bitmask of goals ever met (bit i = goal i, as `LevelDef.stars_earned`).
## `Progress` keeps one for the campaign (keyed by `LevelDef.id`) and one for the daily anomaly
## (keyed by `DailyDef.day_id`). Campaign unlocks are derived from it (`CampaignDef.is_unlocked`).

var _stars: Dictionary[StringName, int] = {}


## The goals of `id` met so far; 0 for one never won.
func stars(id: StringName) -> int:
	return _stars.get(id, 0)


## ORs `mask` into the stars of `id`. Returns true if that added a star.
func record(id: StringName, mask: int) -> bool:
	var before := stars(id)
	var after := before | mask
	if after == before:
		return false
	_stars[id] = after
	return true


func to_dict() -> Dictionary:
	return _stars.duplicate()


## Reads a dictionary of id to bitmask. Entries that are not a non-negative int are dropped (a
## hand-edited file); ids nothing knows any more are kept.
static func from_dict(data: Dictionary) -> StarRecord:
	var record := StarRecord.new()
	for key: Variant in data:
		var mask: Variant = data[key]
		if (key is String or key is StringName) and typeof(mask) == TYPE_INT and int(mask) >= 0:
			record._stars[StringName(key)] = int(mask)
	return record
