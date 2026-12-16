class_name ChapterDef
extends Resource
## One campaign chapter: one physics concept, written as config overrides every level shares.

@export var title: String = ""
## The chapter's concept, shown before its first level.
@export_multiline var intro: String = ""
## SimConfig property name → value for every level of the chapter.
@export var overrides: Dictionary = {}
@export var levels: Array[LevelDef] = []
