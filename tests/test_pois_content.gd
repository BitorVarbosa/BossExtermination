extends TestCase
## The POIs module's content and its validators (BE phase B5; GDD §13, §18.9 "Content"): the shipped PoiDefs, their
## props and kinds, the NPCs, the trader (six names with their possessives), the quest rules and quests all load, pass
## ChecksPois and carry GDD §13's numbers; ChecksPois flags broken content.

## Every PoiDef of the registry (CONTRACTS.md §10.6) with its kind.
const POIS := {
	&"poi.trader": Enums.PoiKind.TRADER, &"poi.fountain": Enums.PoiKind.FOUNTAIN,
	&"poi.campfire": Enums.PoiKind.CAMPFIRE, &"poi.clue_desecrated_shrine": Enums.PoiKind.CLUE_SITE,
	&"poi.clue_open_grave": Enums.PoiKind.CLUE_SITE, &"poi.clue_bone_cairn": Enums.PoiKind.CLUE_SITE,
	&"poi.landmark_tamsins_camp": Enums.PoiKind.LANDMARK, &"poi.giver_elder_maren": Enums.PoiKind.QUEST_GIVER,
	&"poi.giver_huntmaster": Enums.PoiKind.QUEST_GIVER, &"poi.giver_priestess": Enums.PoiKind.QUEST_GIVER,
}

var _checks := ChecksPois.new()


func test_every_poi_loads_and_passes_the_checks() -> void:
	for poi_id: StringName in POIS:
		var poi := DB.get_def(poi_id) as PoiDef
		assert_not_null(poi, String(poi_id))
		if poi == null:
			continue
		assert_eq(poi.kind, POIS[poi_id], "%s kind" % poi_id)
		assert_eq(_checks.check(poi), PackedStringArray(), String(poi_id))
		assert_eq(DB.check(poi), PackedStringArray(), "%s passes DB" % poi_id)
		var prop := poi.template
		assert_eq(prop.faction, Enums.Faction.NEUTRAL, "%s: a NEUTRAL prop" % poi_id)
		assert_true(prop.blocks_movement and not prop.blocks_sight, "%s blocks movement, never sight" % poi_id)
		assert_false(prop.can_move or prop.pushable)
		assert_eq(prop.map_memory, Enums.MapMemory.ONCE_SEEN, "%s is remembered once seen" % poi_id)
		assert_eq(prop.texture.get_size(), Vector2(128, 128), "%s: 128-px world art" % poi_id)
		assert_not_null(prop.kind)
		assert_eq(prop.description, prop.kind.description, "%s shows its kind's description" % poi_id)
	assert_eq((DB.get_def(&"poi.clue_open_grave") as PoiDef).template.hunt_for, [&"boss.morvath"] as Array[StringName])


func test_the_numbers_of_gdd_13() -> void:
	var fountain := DB.get_def(&"poi.fountain") as PoiDef
	assert_eq(fountain.cooldown, 150)
	assert_eq(fountain.restore_fraction, 1.0)
	assert_true(fountain.cleanse)
	var campfire := DB.get_def(&"poi.campfire") as PoiDef
	assert_eq(campfire.rest_heal_fraction, 0.02)
	assert_eq(campfire.rest_radius, 2)
	var rings := {&"poi.clue_desecrated_shrine": 1, &"poi.clue_open_grave": 2, &"poi.clue_bone_cairn": 3}
	for clue_id: StringName in rings:
		var clue := DB.get_def(clue_id) as PoiDef
		assert_eq(clue.clue_ring, rings[clue_id], "clue sites take their names in ring order")
		assert_eq(clue.clue_boss, &"boss.morvath")
		assert_eq(clue.intel, 1)
		assert_eq(clue.xp_kills, 1.0)
	var trader := DB.get_def(&"trader.standard") as TraderDef
	assert_eq(trader.names, PackedStringArray(["Marta", "Bertil", "Lisbet", "Anselm", "Hedda", "Jory"]))
	assert_eq(trader.possessives, PackedStringArray(["her", "his", "her", "his", "her", "his"]))
	assert_eq(trader.ware_slots, 6)
	assert_eq(trader.favored_slots, 2)
	assert_eq(trader.markup, 25)
	assert_eq(trader.jitter, Vector2i(90, 110))
	assert_eq(trader.gear_weights, PackedFloat32Array([45, 35, 17, 3, 0]))
	assert_eq(trader.rumor_price, 40)
	assert_eq(trader.restock_count, 2)
	assert_eq(trader.buyback_size, 10)
	assert_eq(_checks.check(trader), PackedStringArray())
	var rules := DB.get_def(&"quest.rules") as QuestRules
	assert_eq(rules.slots, PackedInt32Array([0, 1, 1, 2, 2, 3]))
	assert_eq(rules.clue_quests, 2)
	assert_eq(rules.rare_plus_weights, PackedFloat32Array([0, 0, 70, 25, 5]))
	assert_eq(rules.choice_weights, PackedFloat32Array([0, 0, 85, 15, 0]))
	assert_eq(_checks.check(rules), PackedStringArray())


func test_the_npcs() -> void:
	var expected := {&"npc.elder_maren": ["Elder {name}", 0, 1], &"npc.huntmaster": ["Huntmaster {name}", 1, 4],
		&"npc.priestess": ["Priestess {name}", 1, 4]}
	for npc_id: StringName in expected:
		var npc := DB.get_def(npc_id) as NpcDef
		assert_not_null(npc, String(npc_id))
		if npc == null:
			continue
		assert_eq(npc.name_format, expected[npc_id][0])
		assert_eq(npc.min_ring, expected[npc_id][1])
		assert_eq(npc.names.size(), expected[npc_id][2])
		assert_eq(_checks.check(npc), PackedStringArray(), String(npc_id))
	assert_eq(QuestBook.display_giver(DB.get_def(&"npc.elder_maren") as NpcDef, ""), "Elder Maren", "a fixed name")
	assert_eq(QuestBook.display_giver(DB.get_def(&"npc.huntmaster") as NpcDef, "Kessa"), "Huntmaster Kessa")


func test_every_shipped_quest_passes_the_checks() -> void:
	var quests := DB.all(&"QuestDef")
	assert_true(quests.size() >= 1)
	for res: Resource in quests:
		assert_eq(_checks.check(res), PackedStringArray(), String((res as QuestDef).id))
	var scout := DB.get_def(&"quest.missing_scout") as QuestDef
	assert_eq(scout.goal, Enums.QuestGoal.SCOUT)
	assert_true(scout.is_clue)
	assert_eq(scout.target_landmark, DB.get_def(&"poi.landmark_tamsins_camp"))
	assert_eq(_checks.check_content(DB), PackedStringArray(), "the content holds together")


func test_the_checks_catch_broken_pois() -> void:
	var poi := PoiDef.new()
	poi.kind = Enums.PoiKind.FOUNTAIN
	poi.cooldown = 0
	poi.restore_fraction = 1.5
	var problems := ChecksPois.check_poi(poi)
	_assert_flags(problems, "the POI has no prop template")
	_assert_flags(problems, "a fountain cools at least one turn")
	_assert_flags(problems, "a fountain restores a share in (0, 1]")
	_assert_flags(problems, "a fountain needs its act label")
	poi.template = (DB.get_def(&"poiprop.trader") as EntityTemplate)
	_assert_flags(ChecksPois.check_poi(poi), "the prop of a FOUNTAIN POI must interact as FOUNTAIN")
	var clue := PoiDef.new()
	clue.kind = Enums.PoiKind.CLUE_SITE
	problems = ChecksPois.check_poi(clue)
	_assert_flags(problems, "a clue site names its boss")
	_assert_flags(problems, "a clue site's ring is 1 or more")
	_assert_flags(problems, "a clue site needs its story line")
	var mark := PoiDef.new()
	mark.kind = Enums.PoiKind.LANDMARK
	mark.blocks_sight = true
	mark.template = (DB.get_def(&"poiprop.tamsins_camp") as EntityTemplate)
	problems = ChecksPois.check_poi(mark)
	_assert_flags(problems, "a landmark needs its bump line")
	_assert_flags(problems, "a landmark flagged blocks_sight needs a prop that blocks sight")


func test_the_checks_catch_broken_traders_npcs_and_quests() -> void:
	var trader := (DB.get_def(&"trader.standard") as TraderDef).duplicate() as TraderDef
	trader.names = PackedStringArray(["Marta", "Bertil"])
	trader.gear_weights = PackedFloat32Array([1.0])
	trader.supplies.assign([TraderSupply.new()])
	var problems := ChecksPois.check_trader(trader)
	_assert_flags(problems, "a trader holds 6 names, not 2")
	_assert_flags(problems, "a trader holds one possessive per name")
	_assert_flags(problems, "a trader's gear weights hold one weight per rarity")
	_assert_flags(problems, "a supply row needs its item")
	var npc := NpcDef.new()
	npc.name_format = "Huntmaster"
	problems = ChecksPois.check_npc(npc)
	_assert_flags(problems, "an NPC needs at least one name")
	_assert_flags(problems, "an NPC's name format holds {name}")
	_assert_flags(problems, "an NPC needs its prop template")
	var quest := QuestDef.new()
	quest.goal = Enums.QuestGoal.KILL_KIND
	quest.amount = 0
	problems = ChecksPois.check_quest(quest)
	_assert_flags(problems, "a quest needs its giver")
	_assert_flags(problems, "a quest asks for at least one")
	_assert_flags(problems, "a KILL_KIND quest needs its kind")
	_assert_flags(problems, "a quest needs its offer text")
	quest.goal = Enums.QuestGoal.SCOUT
	_assert_flags(ChecksPois.check_quest(quest), "a SCOUT quest needs a LANDMARK PoiDef")
	var rules := QuestRules.new()
	rules.fixed_quests.assign([QuestDef.new()])
	problems = ChecksPois.check_rules(rules)
	_assert_flags(problems, "the fixed quests fill every slot: 6 slots, 1 quests")
	_assert_flags(problems, "no reward row for ring 0")
	var wrong := PoisFixture.quest(&"quest.test_far", Enums.QuestGoal.KILL_KIND)
	wrong.rings = Vector2i(2, 3)
	rules.fixed_quests.assign([wrong, wrong, wrong, wrong, wrong, wrong])
	_assert_flags(ChecksPois.check_rules(rules), "fixed slot 0 (ring 0) cannot hold quest.test_far (rings 2-3)")


func _assert_flags(problems: PackedStringArray, expected: String) -> void:
	assert_true(problems.has(expected), "expected <%s> in %s" % [expected, problems])
