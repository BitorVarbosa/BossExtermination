class_name PoiSetup
extends RefCounted
## What the POIs module needs from the rest of the hunt to build its run state (BE phase B5): the content roots (the
## trader, the quest rules, the level rules), the hero's character (its favored gear types, for the favored ware slots
## and the first choice of a choice-of-three reward), the gear bases, and the services other modules own, injected as
## Callables so this module never calls them by name: B2's gear roll (TraderStock's roller signature) and the hotbar
## lookup of the sale warnings. WorldSession (B7) fills one with [method from_game] and hands it to PoiWorld.build;
## tests fill it by hand. Run state, never saved.

## The traders' names, stock rules and prices.
var trader: TraderDef
## The quest slots, fixed quests and reward rows.
var quest_rules: QuestRules
## The level rules (kill XP and gold by level: quest rewards and clue-site XP).
var levels: LevelRules
## The character's favored gear types (CharacterDef.favored_types).
var favored_types: Array[ItemDef] = []
## The gear bases traders and rewards draw from (TraderDef.gear_pool when it has any).
var gear_bases: Array[ItemDef] = []
## B2's gear roll ([code]func(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef[/code]); invalid =
## TraderStock.plain_roll (the base as it is).
var gear_roller: Callable = Callable()
## The hotbar key an item is bound to ([code]func(def: ItemDef) -> int[/code], -1 for none): the sale warning "On your
## hotbar (key 9)."; invalid = no warning.
var hotbar_key_of: Callable = Callable()
## The quest gold multiplier (the Hunter's Gamble ×1.1, M3b; Gold Find never applies).
var gold_multiplier: float = 1.0


## A setup from [param game]'s BE roots (GameConfig.trader, GameConfig.quests, GameConfig.levels) and the hero's
## [param character] (its favored types); the gear bases are the trader's gear_pool.
static func from_game(game: GameConfig, character: CharacterDef = null) -> PoiSetup:
	var setup := PoiSetup.new()
	if game != null:
		setup.trader = game.trader
		setup.quest_rules = game.quests
		setup.levels = game.levels
	if character != null:
		setup.favored_types.assign(character.favored_types)
	if setup.trader != null:
		setup.gear_bases.assign(setup.trader.gear_pool)
	return setup


## The gear bases (the trader's pool when [member gear_bases] is empty).
func bases() -> Array[ItemDef]:
	if not gear_bases.is_empty() or trader == null:
		return gear_bases
	return trader.gear_pool
