class_name WorldBuildRequest
extends RefCounted
## What the WorldBuilder builds an island from (GDD §10.11 step 0, §18.5): the seed, the mode and its WorldConfig,
## the boss (or the pool a Random pick draws from), the shared biomes, the set pieces, chest templates, POI defs and
## quest rules the sites need, and the hooks other modules plug in (B2's chest contents, B3's champions and
## dispositions). The core never loads content by path, so the session resolves the ids (see [method standard]) and
## tests build fixtures field by field. Run state, never saved. The world module (B4) owns it.

## The content ids [method standard] resolves (GDD §10, the CONTRACTS registry §10).
const WORLD_IDS: Array[StringName] = [&"world.standard", &"world.expert"]
## The shared biomes, in draw order (Stonebarrow Highlands joins in M3b; a missing id is skipped).
const SHARED_BIOME_IDS: Array[StringName] = [&"biome.heartland_meadow", &"biome.whispering_woods",
		&"biome.stonebarrow_highlands"]
## The Hunter's Camp's set piece.
const CAMP_ID := &"setpiece.hunters_camp"
## The guarded shrine's set piece.
const SHRINE_ID := &"setpiece.guarded_shrine"
## The chest's template.
const CHEST_ID := &"chest.standard"
## The big chest's template.
const BIG_CHEST_ID := &"chest.big"
## The campfire's PoiDef.
const CAMPFIRE_ID := &"poi.campfire"
## The trader's PoiDef (every trader, the camp's included).
const TRADER_ID := &"poi.trader"
## The fountain's PoiDef (the Hunter's Spring included).
const FOUNTAIN_ID := &"poi.fountain"
## The quest givers' PoiDefs (one per look).
const GIVER_IDS: Array[StringName] = [&"poi.giver_elder_maren", &"poi.giver_huntmaster", &"poi.giver_priestess",
		&"poi.giver_old_miner"]
## The quest rules (slots, M3a's fixed quests).
const QUEST_RULES_ID := &"quest.rules"
## The shrine guardian's kind (Living Armor, GDD §10.10).
const SHRINE_GUARDIAN_ID := &"enemy.living_armor"
## The big chest's guard (an Ogre Brute in v1, GDD §10.10).
const BIG_CHEST_GUARD_ID := &"enemy.ogre_brute"

## The requested run seed (u32; GDD §3). A re-seed builds on seed + 1, + 2... (GDD §10.12).
var run_seed: int = 0
## The mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The mode's island and hunt numbers.
var config: WorldConfig
## The hunt's boss; null = Random: draw 1 of `boss` picks it from [member boss_pool] (GDD §3, §10.11 step 0).
var boss: BossDef
## The bosses a Random pick draws from, in order.
var boss_pool: Array[BossDef] = []
## The shared biomes regions draw from, in order (GDD §10.3); the boss's exclusive biome is its own.
var biomes: Array[BiomeDef] = []
## The game's rules (level rules for spawn levels, rarity weights for the fallback chest roll).
var game: GameConfig
## The run whose factory context the entities are built with (B7's session: components keep it); null = a bare host
## made for the build (tests, tools).
var host: RunSession
## The quest rules: the slots and M3a's fixed quests (GDD §13.4, §20.3); null = no quests.
var quest_rules: QuestRules
## The Hunter's Camp's layout (GDD §10.9).
var camp_piece: SetPieceDef
## The guarded shrine's layout (GDD §10.7).
var shrine_piece: SetPieceDef
## The chest's template (GDD §9.12).
var chest_template: EntityTemplate
## The big chest's template.
var big_chest_template: EntityTemplate
## The campfire's PoiDef.
var campfire_poi: PoiDef
## The traders' PoiDef.
var trader_poi: PoiDef
## The fountains' PoiDef.
var fountain_poi: PoiDef
## The quest givers' PoiDefs; the selected quest's giver look (PoiDef.npc) picks one.
var giver_pois: Array[PoiDef] = []
## The shrine guardian's kind (Living Armor); null = the shrine set piece's guardian template.
var shrine_guardian: EntityTemplate
## The big chest's guard (Ogre Brute); null = none.
var big_chest_guard: EntityTemplate
## B2's chest contents: func(template: EntityTemplate, site_kind: int, item_level: int, loot_rng: SeededRng,
## props_rng: SeededRng) -> Array[ItemStack] (rarity and base on loot, affixes on props, GDD §10.11 step 7). Invalid =
## DD's Spawner.roll_loot over the template's pool on loot.
var loot_roller: Callable
## B3's champion layer: func(e: Entity, ring: int, rng: SeededRng) -> void, called for a roaming leader whose
## champion roll hit (its powers draw on `spawn`, GDD §11.8). Invalid = the roll is drawn and nothing more.
var champion_maker: Callable
## B3's dispositions: func(template: EntityTemplate) -> int (an Enums.Disposition value). Invalid = the template's
## behaviour's `disposition` property when it has one, else HOSTILE.
var disposition_of: Callable
## Re-seeds tried before the build gives up and returns its last attempt marked invalid (a guard against broken
## content; GDD §10.12 re-seeds until a build passes).
var max_reseeds: int = 50
## Tests and tools: an extra check run after the validator on every attempt, func(state: WorldBuildState) ->
## PackedStringArray (failures); invalid = none. It forces the retry and re-seed paths deterministically.
var validation_hook: Callable


## The PoiDef whose giver look is [param npc] (the first of [member giver_pois]), or null.
func giver_poi_for(npc: NpcDef) -> PoiDef:
	if npc == null:
		return null
	for poi: PoiDef in giver_pois:
		if poi != null and poi.npc == npc:
			return poi
	return null


## A request for [param mode] built from the shipped content: [param resolver] maps an id to its Definition or null
## (DB.get_def); missing ids are left null or skipped (the build then places what it can and the validator fails the
## rest). [param chosen_boss] null = Random over [member GameConfig.hunt_bosses]. [param session] is the run the
## entities are built for (null = a bare host).
static func standard(resolver: Callable, game_config: GameConfig, chosen_boss: BossDef, build_mode: int,
		seed_value: int, session: RunSession = null) -> WorldBuildRequest:
	var request := WorldBuildRequest.new()
	request.run_seed = seed_value
	request.mode = build_mode
	request.game = game_config
	request.host = session
	request.boss = chosen_boss
	if game_config != null:
		for pool_boss: BossDef in game_config.hunt_bosses:
			if pool_boss != null:
				request.boss_pool.append(pool_boss)
	var world_index := clampi(build_mode, 0, WORLD_IDS.size() - 1)
	request.config = _resolve(resolver, WORLD_IDS[world_index]) as WorldConfig
	if request.config == null and game_config != null and build_mode < game_config.worlds.size():
		request.config = game_config.worlds[build_mode]
	for biome_id: StringName in SHARED_BIOME_IDS:
		var biome := _resolve(resolver, biome_id) as BiomeDef
		if biome != null:
			request.biomes.append(biome)
	request.camp_piece = _resolve(resolver, CAMP_ID) as SetPieceDef
	request.shrine_piece = _resolve(resolver, SHRINE_ID) as SetPieceDef
	request.chest_template = _resolve(resolver, CHEST_ID) as EntityTemplate
	request.big_chest_template = _resolve(resolver, BIG_CHEST_ID) as EntityTemplate
	request.campfire_poi = _resolve(resolver, CAMPFIRE_ID) as PoiDef
	request.trader_poi = _resolve(resolver, TRADER_ID) as PoiDef
	request.fountain_poi = _resolve(resolver, FOUNTAIN_ID) as PoiDef
	for giver_id: StringName in GIVER_IDS:
		var giver := _resolve(resolver, giver_id) as PoiDef
		if giver != null:
			request.giver_pois.append(giver)
	request.quest_rules = _resolve(resolver, QUEST_RULES_ID) as QuestRules
	if request.quest_rules == null and game_config != null:
		request.quest_rules = game_config.quests
	request.shrine_guardian = _resolve(resolver, SHRINE_GUARDIAN_ID) as EntityTemplate
	request.big_chest_guard = _resolve(resolver, BIG_CHEST_GUARD_ID) as EntityTemplate
	return request


# [param resolver]'s answer for [param id], or null without a valid resolver.
static func _resolve(resolver: Callable, id: StringName) -> Resource:
	if not resolver.is_valid():
		return null
	var value: Variant = resolver.call(id)
	return value as Resource if value is Resource else null
