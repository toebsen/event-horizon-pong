class_name CampaignProgress
extends RefCounted
## Best stars per level, as the bitmask of goals ever met (bit i = goal i, as `LevelDef.stars_earned`).
## Unlocks are derived from it, never stored.

var _stars: Dictionary[StringName, int] = {}


## The goals of level `id` met so far; 0 for a level never won.
func stars(id: StringName) -> int:
	return _stars.get(id, 0)


## ORs `mask` into the level's stars. Returns true if that added a star.
func record(id: StringName, mask: int) -> bool:
	var before := stars(id)
	var after := before | mask
	if after == before:
		return false
	_stars[id] = after
	return true


## The first level is always open; any other opens once the one before it in campaign order has a
## star (every goal needs a win, so any star means it was won).
func is_unlocked(campaign: CampaignDef, level: LevelDef) -> bool:
	var all := campaign.levels()
	var i := all.find(level)
	if i <= 0:
		return i == 0
	return stars(all[i - 1].id) != 0


func to_dict() -> Dictionary:
	return _stars.duplicate()


## Reads a dictionary of level id to bitmask. Entries that are not a non-negative int are
## dropped (a hand-edited file); ids the campaign no longer has are kept.
static func from_dict(data: Dictionary) -> CampaignProgress:
	var progress := CampaignProgress.new()
	for key: Variant in data:
		var mask: Variant = data[key]
		if (key is String or key is StringName) and typeof(mask) == TYPE_INT and int(mask) >= 0:
			progress._stars[StringName(key)] = int(mask)
	return progress
