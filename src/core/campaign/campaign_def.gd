class_name CampaignDef
extends Resource
## The campaign ("Curriculum"): its chapters in order. Instance: `config/campaign/campaign.tres`.

@export var chapters: Array[ChapterDef] = []


## Every level in campaign order.
func levels() -> Array[LevelDef]:
	var all: Array[LevelDef] = []
	for chapter in chapters:
		all.append_array(chapter.levels)
	return all


## The chapter holding `level`, or null if it is not in this campaign.
func chapter_of(level: LevelDef) -> ChapterDef:
	for chapter in chapters:
		if level in chapter.levels:
			return chapter
	return null


## "chapter.level" as players see it, e.g. "1.2"; empty if `level` is not in this campaign.
func number_of(level: LevelDef) -> String:
	for c in chapters.size():
		var i := chapters[c].levels.find(level)
		if i >= 0:
			return "%d.%d" % [c + 1, i + 1]
	return ""


## The level after `level` in campaign order; null after the last one.
func next_level(level: LevelDef) -> LevelDef:
	var all := levels()
	var i := all.find(level)
	if i < 0 or i + 1 >= all.size():
		return null
	return all[i + 1]


## The first level is always open; any other opens once the one before it in campaign order has a
## star in `record` (every goal needs a win, so any star means it was won).
func is_unlocked(record: StarRecord, level: LevelDef) -> bool:
	var all := levels()
	var i := all.find(level)
	if i <= 0:
		return i == 0
	return record.stars(all[i - 1].id) != 0
