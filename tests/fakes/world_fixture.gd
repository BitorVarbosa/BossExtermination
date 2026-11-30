class_name WorldFixture
extends RefCounted
## In-code content for the WorldBuilder's tests (B4; GDD §10, §18.9): a Morvath-like boss with an exclusive
## Necropolis, three Cursed-Graveyard-like structures with two guardians each and three clue sites; the camp's,
## traders', fountains' and quest givers' PoiDefs; M3a's six quests in their fixed slots (two of them clue quests, The
## Missing Scout with its SCOUT landmark); spawn tables of the slice's dispositions built from copies of DD's enemy
## templates; B4's own WorldConfig, biomes, set pieces and chests from the content. The other modules' content (B3's
## kinds and tables, B5's POIs and quests, B6's boss) can change during the wave without moving these tests. New
## resources only (copies), never the shared ones. Built once per run and cached.

## The cached content, built on first use.
static var _content: Dictionary = {}
## The champion rolls the fixture's champion maker received, in order (ring of each), for the tests to read.
static var champion_rolls: Array[int] = []


## A request for a Standard island of [param seed_value] with the fixture's content and a bare host.
static func request(seed_value: int) -> WorldBuildRequest:
	var c := content()
	var req := WorldBuildRequest.new()
	req.run_seed = seed_value
	req.mode = Enums.Mode.STANDARD
	req.config = c["config"]
	req.boss = c["boss"]
	req.biomes.assign(c["biomes"])
	req.game = DB.config
	req.quest_rules = c["quest_rules"]
	req.camp_piece = DB.get_def(&"setpiece.hunters_camp") as SetPieceDef
	req.shrine_piece = DB.get_def(&"setpiece.guarded_shrine") as SetPieceDef
	req.chest_template = DB.get_def(&"chest.standard") as EntityTemplate
	req.big_chest_template = DB.get_def(&"chest.big") as EntityTemplate
	req.campfire_poi = c["campfire"]
	req.trader_poi = c["trader"]
	req.fountain_poi = c["fountain"]
	req.giver_pois.assign(c["givers"])
	req.shrine_guardian = c["armor"]
	req.big_chest_guard = c["ogre"]
	var dispositions: Dictionary = c["dispositions"]
	req.disposition_of = func(template: EntityTemplate) -> int:
		return int(dispositions.get(template, Enums.Disposition.HOSTILE))
	req.champion_maker = func(_e: Entity, ring: int, _rng: SeededRng) -> void:
		champion_rolls.append(ring)
	return req


## The fixture's content (built once): config, boss, biomes, POIs, quests, kinds and their dispositions.
static func content() -> Dictionary:
	if not _content.is_empty():
		return _content
	var c := {}
	var dispositions := {}
	var bandit := DB.get_def(&"enemy.bandit") as EntityTemplate
	var bat := DB.get_def(&"enemy.bat") as EntityTemplate
	var bear := DB.get_def(&"enemy.black_bear") as EntityTemplate
	var boar := _kind(bandit, &"test.wild_boar", 1, 8, Enums.Rank.STANDARD)
	var stag := _kind(bat, &"test.stag", 1, 19, Enums.Rank.MINION)
	var goblin := _kind(bat, &"test.coin_goblin", 1, 19, Enums.Rank.MINION)
	var rat := _kind(bat, &"test.giant_rat", 1, 19, Enums.Rank.MINION)
	var rat_king := _kind(bandit, &"test.rat_king", 3, 19, Enums.Rank.STANDARD)
	var owlbear := _kind(bear, &"test.owlbear", 3, 19, Enums.Rank.STANDARD)
	var ogre := _kind(bear, &"test.ogre_brute", 6, 19, Enums.Rank.STRONG)
	var armor := _kind(bandit, &"test.living_armor", 5, 19, Enums.Rank.STRONG)
	var wraith := _kind(bandit, &"test.shadow_wraith", 6, 19, Enums.Rank.STANDARD)
	var skeleton := _kind(bandit, &"test.skeleton_spearman", 1, 20, Enums.Rank.STANDARD)
	var zombie := _kind(bandit, &"test.zombie", 1, 20, Enums.Rank.STANDARD)
	dispositions[boar] = Enums.Disposition.PASSIVE
	dispositions[owlbear] = Enums.Disposition.PASSIVE
	dispositions[armor] = Enums.Disposition.PASSIVE
	dispositions[stag] = Enums.Disposition.SKITTISH
	dispositions[goblin] = Enums.Disposition.TIMID
	c["dispositions"] = dispositions
	c["armor"] = armor
	c["ogre"] = ogre
	c["kinds"] = [boar, stag, goblin, rat, rat_king, owlbear, ogre, armor, wraith, skeleton, zombie]
	var meadow_table := _table([[boar, 30.0, 0, 1, 3], [stag, 20.0, 0, 1, 3], [goblin, 15.0, 0, 1, 1],
			[rat, 18.0, 1, 2, 4], [rat_king, 10.0, 1, 1, 1]])
	var woods_table := _table([[boar, 14.0, 0, 1, 3], [stag, 10.0, 0, 1, 3], [goblin, 6.0, 0, 1, 1],
			[rat_king, 10.0, 0, 1, 1], [owlbear, 18.0, 0, 1, 1], [wraith, 12.0, 2, 1, 1], [ogre, 8.0, 2, 1, 1]])
	var necro_table := _table([[skeleton, 30.0, 0, 2, 3], [zombie, 25.0, 0, 2, 3], [wraith, 15.0, 0, 1, 1]])
	var meadow := _biome(&"biome.heartland_meadow", meadow_table)
	var woods := _biome(&"biome.whispering_woods", woods_table)
	var necropolis := _biome(&"biome.necropolis", necro_table)
	c["biomes"] = [meadow, woods]
	c["necropolis"] = necropolis
	c["config"] = DB.get_def(&"world.standard") as WorldConfig
	var prop := _prop(&"test.poi_prop", false)
	c["campfire"] = _poi(&"test.poi_campfire", Enums.PoiKind.CAMPFIRE, prop)
	c["trader"] = _poi(&"test.poi_trader", Enums.PoiKind.TRADER, prop)
	c["fountain"] = _poi(&"test.poi_fountain", Enums.PoiKind.FOUNTAIN, prop)
	var elder := _npc(&"test.npc_elder", ["Maren"], 0, [])
	var hunter := _npc(&"test.npc_huntmaster", ["Ardo", "Kessa", "Torvin", "Ylsa"], 1, [meadow, woods])
	var priestess := _npc(&"test.npc_priestess", ["Ilse", "Orla", "Seraphine", "Wenna"], 1, [])
	var givers: Array[PoiDef] = []
	for npc: NpcDef in [elder, hunter, priestess]:
		var giver := _poi(StringName("test.poi_giver_" + String(npc.id).get_extension()), Enums.PoiKind.QUEST_GIVER,
				prop)
		giver.npc = npc
		givers.append(giver)
	c["givers"] = givers
	var landmark := _poi(&"test.poi_tamsins_camp", Enums.PoiKind.LANDMARK, prop)
	c["landmark"] = landmark
	var scout_rule := QuestSiteRule.new()
	scout_rule.ring_offset = 1
	scout_rule.bearing_window = 45.0
	scout_rule.distance = Vector2i(15, 0)
	scout_rule.from_giver = true
	var quests: Array[QuestDef] = [
		_quest(&"test.quest_meat", elder, Vector2i(0, 0), Enums.QuestGoal.COLLECT, false),
		_quest(&"test.quest_purses", priestess, Vector2i(1, 2), Enums.QuestGoal.COLLECT, false),
		_quest(&"test.quest_rat_kings", hunter, Vector2i(1, 2), Enums.QuestGoal.KILL_KIND, false),
		_quest(&"test.quest_owlbears", hunter, Vector2i(1, 2), Enums.QuestGoal.KILL_KIND, false),
		_quest(&"test.quest_scout", hunter, Vector2i(1, 2), Enums.QuestGoal.SCOUT, true),
		_quest(&"test.quest_shadow", priestess, Vector2i(2, 3), Enums.QuestGoal.COLLECT, true),
	]
	quests[4].site_rule = scout_rule
	quests[4].target_landmark = landmark
	var rules := QuestRules.new()
	rules.id = &"test.quest_rules"
	rules.fixed_quests = quests
	c["quest_rules"] = rules
	c["boss"] = _boss(necropolis, bear, skeleton, zombie, prop)
	_content = c
	return c


## A copy of [param source] named [param id] with the level range [param lo]-[param hi] and [param rank].
static func _kind(source: EntityTemplate, id: StringName, lo: int, hi: int, rank: int) -> EntityTemplate:
	var t := source.duplicate() as EntityTemplate
	t.id = id
	t.level_min = lo
	t.level_max = hi
	t.rank = rank
	return t


## A spawn table of rows [template, weight, min_ring, group_min, group_max] (B3's SpawnEntry fields, set by name).
static func _table(rows: Array) -> SpawnTable:
	var table := SpawnTable.new()
	var entries: Array[SpawnEntry] = []
	for row: Array in rows:
		var entry := SpawnEntry.new()
		entry.template = row[0]
		entry.weight = row[1]
		entry.set(&"min_ring", row[2])
		entry.set(&"group_min", row[3])
		entry.set(&"group_max", row[4])
		entries.append(entry)
	table.enemies = entries
	return table


## A copy of B4's biome [param id] drawing from [param table].
static func _biome(id: StringName, table: SpawnTable) -> BiomeDef:
	var biome := (DB.get_def(id) as BiomeDef).duplicate() as BiomeDef
	biome.spawn_table = table
	return biome


## A POI prop: a neutral, immobile blocker (a copy of DD's pillar), blocking sight only when [param sight].
static func _prop(id: StringName, sight: bool) -> EntityTemplate:
	var t := (DB.get_def(&"prop.pillar") as EntityTemplate).duplicate() as EntityTemplate
	t.id = id
	t.blocks_sight = sight
	return t


static func _poi(id: StringName, kind: Enums.PoiKind, template: EntityTemplate) -> PoiDef:
	var poi := PoiDef.new()
	poi.id = id
	poi.display_name = String(id)
	poi.kind = kind
	poi.template = template
	return poi


static func _npc(id: StringName, names: Array, min_ring: int, preferred: Array) -> NpcDef:
	var npc := NpcDef.new()
	npc.id = id
	npc.display_name = String(id)
	npc.names = PackedStringArray(names)
	npc.min_ring = min_ring
	for biome: BiomeDef in preferred:
		npc.preferred_biomes.append(biome)
	return npc


static func _quest(id: StringName, giver: NpcDef, rings: Vector2i, goal: Enums.QuestGoal, clue: bool) -> QuestDef:
	var quest := QuestDef.new()
	quest.id = id
	quest.display_name = String(id)
	quest.giver = giver
	quest.rings = rings
	quest.goal = goal
	quest.is_clue = clue
	return quest


# A Morvath-like boss: the Necropolis, three structures with a skeleton and a zombie each, three clue sites.
static func _boss(necropolis: BiomeDef, body: EntityTemplate, skeleton: EntityTemplate, zombie: EntityTemplate,
		prop: EntityTemplate) -> BossDef:
	var boss := BossDef.new()
	boss.id = &"test.boss"
	boss.display_name = "Fixture Lich"
	boss.exclusive_biome = necropolis
	boss.exclusive_region_name = "The Necropolis"
	boss.template = _kind(body, &"test.boss_body", 15, 20, Enums.Rank.BOSS)
	boss.level = 15
	var structure := StructureDef.new()
	structure.id = &"test.structure"
	var building := _kind(body, &"test.structure_body", 1, 20, Enums.Rank.STRONG)
	building.behavior = null
	building.can_move = false
	building.pushable = false
	structure.template = building
	for guardian_kind: EntityTemplate in [skeleton, zombie]:
		var entry := GuardianEntry.new()
		entry.template = guardian_kind
		entry.count = 1
		structure.guardians.append(entry)
	boss.structure = structure
	boss.structure_count = 3
	for ring in [1, 2, 3]:
		var clue := _poi(StringName("test.poi_clue_%d" % ring), Enums.PoiKind.CLUE_SITE, prop)
		clue.clue_ring = ring
		boss.clue_sites.append(clue)
	return boss
