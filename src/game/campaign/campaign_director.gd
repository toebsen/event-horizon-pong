class_name CampaignDirector
extends MatchDirector
## Runs a campaign level inside a match: the chapter intro (before its first level) and the
## level's intro as cards, then, when the match ends, the stars it earned (kept in `Progress`)
## and the Next button. The match pauses the tree while a card is open. The cards are skipped on
## a restart (`MatchSetup.intro_seen`).

var _setup: MatchSetup
var _hud: Hud


func setup(match_setup: MatchSetup, _sim: GravitySim, hud: Hud) -> void:
	_setup = match_setup
	_hud = hud
	_hud.next_requested.connect(_play_next)
	if not _setup.intro_seen:
		_setup.intro_seen = true
		_show_intros()


func match_over(sim: GravitySim) -> void:
	var level := _setup.level
	var mask := level.stars_earned(sim)
	if Progress.model.record(level.id, mask):
		Progress.save_progress()
	var next := MatchSetup.CAMPAIGN.next_level(level)
	var has_next := next != null and Progress.model.is_unlocked(MatchSetup.CAMPAIGN, next)
	_hud.show_campaign_result(level, mask, has_next, "Retry")


## The chapter card (before its first level only), then the level's card.
func _show_intros() -> void:
	var level := _setup.level
	var chapter := MatchSetup.CAMPAIGN.chapter_of(level)
	if chapter.levels[0] == level:
		_card.open(chapter.title, chapter.intro)
		await _card.closed
	var number := MatchSetup.CAMPAIGN.number_of(level)
	_card.open("%s %s" % [number, level.title], level.intro, "Play")


func _play_next() -> void:
	var next := MatchSetup.CAMPAIGN.next_level(_setup.level)
	Match.launch(get_tree(), MatchSetup.campaign_level(next))
