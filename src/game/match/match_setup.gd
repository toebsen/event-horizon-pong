class_name MatchSetup
extends RefCounted
## What match to play. Built by the menu, owned by the match scene for its lifetime. A restart
## relaunches the match with the same object.

enum Mode { VS_AI, VERSUS, TUTORIAL, CAMPAIGN }

const DEFAULT_CONFIG := preload("res://config/default_sim_config.tres")
const TUTORIAL_DEF := preload("res://config/tutorial/tutorial.tres")
const CAMPAIGN := preload("res://config/campaign/campaign.tres")
## Where the match goes when it is left for the menu.
const MENU_SCENE := "res://src/game/menu/main_menu.tscn"
const CAMPAIGN_SCREEN_SCENE := "res://src/game/menu/campaign_screen.tscn"
const SOLO_ACTIONS := preload("res://config/controls/solo.tres")
const BOTTOM_ACTIONS := preload("res://config/controls/bottom.tres")
const TOP_ACTIONS := preload("res://config/controls/top.tres")
## Versus: each player owns their half of the screen.
const BOTTOM_HALF := Rect2(0.0, 0.5, 1.0, 0.5)
const TOP_HALF := Rect2(0.0, 0.0, 1.0, 0.5)

var mode: Mode
## Already duplicated and overridden: safe to keep and to hand to a `GravitySim`.
var config: SimConfig
## The opponent's difficulty. Null when no AI plays: in local versus the other hole is a
## person, in the tutorial it stays parked.
var ai_profile: AIProfile
## The lessons. Null unless `mode` is TUTORIAL.
var tutorial: TutorialDef
## The campaign level being played. Null unless `mode` is CAMPAIGN.
var level: LevelDef
## Campaign: the intro cards were shown, so a restart goes straight to play.
var intro_seen: bool = false


## Hole indices driven by a person.
func human_holes() -> PackedInt32Array:
	if mode == Mode.VERSUS:
		return PackedInt32Array([GravitySim.PLAYER, GravitySim.OPPONENT])
	return PackedInt32Array([GravitySim.PLAYER])


## The scene a match returns to when the player leaves it: level select for a campaign level,
## the main menu otherwise.
func exit_scene() -> String:
	return CAMPAIGN_SCREEN_SCENE if mode == Mode.CAMPAIGN else MENU_SCENE


## Keys that drive `hole_index`.
func control_actions(hole_index: int) -> ControlActions:
	if mode != Mode.VERSUS:
		return SOLO_ACTIONS
	return BOTTOM_ACTIONS if hole_index == GravitySim.PLAYER else TOP_ACTIONS


## Share of the screen (0..1 of the viewport) whose touches drive `hole_index`.
func touch_region(hole_index: int) -> Rect2:
	if mode != Mode.VERSUS:
		return Rect2(0.0, 0.0, 1.0, 1.0)
	return BOTTOM_HALF if hole_index == GravitySim.PLAYER else TOP_HALF


static func vs_ai(base: SimConfig, rules: MatchRules, profile: AIProfile) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = Mode.VS_AI
	setup.config = rules.apply_to(base)
	setup.ai_profile = profile
	return setup


## Two people on one phone: the opponent's hole mirrors the player's, and no AI plays.
static func versus(base: SimConfig, rules: MatchRules) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = Mode.VERSUS
	setup.config = MatchRules.mirrored(rules.apply_to(base))
	return setup


## The tutorial: one human, a parked opponent, and a comet that only comes when a lesson asks.
static func for_tutorial(base: SimConfig, def: TutorialDef) -> MatchSetup:
	var rules := MatchRules.new()
	rules.points_to_win = def.points_to_win
	var setup := MatchSetup.new()
	setup.mode = Mode.TUTORIAL
	setup.config = rules.apply_to(base)
	setup.config.auto_serve = false
	setup.tutorial = def
	return setup


## A campaign level vs the AI: the chapter's overrides, then the level's, then its points to win.
## The player's match settings (points, physics-lab `c`) do not apply: the level sets the rules.
static func for_level(base: SimConfig, campaign: CampaignDef, level: LevelDef) -> MatchSetup:
	var setup := MatchSetup.new()
	setup.mode = Mode.CAMPAIGN
	setup.config = base.with_overrides(campaign.chapter_of(level).overrides).with_overrides(level.overrides)
	setup.config.points_to_win = level.points_to_win
	setup.config.wells = level.wells
	setup.ai_profile = level.ai_profile
	setup.level = level
	return setup


## A campaign level with the default config and the real campaign.
static func campaign_level(level: LevelDef) -> MatchSetup:
	return for_level(DEFAULT_CONFIG, CAMPAIGN, level)


## What `just run match.tscn` and the smoke boot get: vs AI with the saved settings.
static func from_settings() -> MatchSetup:
	return vs_ai(DEFAULT_CONFIG, Settings.match_rules(), Settings.ai_profile())
