extends TestCase
## The POIs module's run state built from the WorldBuilder's output (BE phase B5; CONTRACTS.md §9, GDD §13, §14,
## §18.3 step 8): PoiWorld.build names the POIs back into the site records, knows the Hunter's Camp from turn 0, links
## the quest givers; close_round turns first sight into markers, discovery lines, Intel and the lair mark; a stage
## change restocks every trader with one toast; Magic Mapping and despawns reach the map memory; a destroyed structure
## pays its Intel; the same seed builds the same state.

var _pf: PoisFixture


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null


# A hunt with the camp's trader, spring and Elder, a meadow trader, spring and clue site, Tamsin's Camp, and a
# structure-like entity standing for a boss structure.
func _hunt() -> PoiWorld:
	_pf = PoisFixture.make(Vector2i(5, 6))
	_pf.add_poi(&"poi.campfire", PoisFixture.CAMP, Enums.SiteKind.CAMP)
	_pf.add_poi(&"poi.trader", Vector2i(3, 3), Enums.SiteKind.TRADER, 0)
	_pf.add_poi(&"poi.fountain", Vector2i(6, 3), Enums.SiteKind.FOUNTAIN, 0)
	var elder := _pf.add_poi(&"poi.giver_elder_maren", Vector2i(3, 9), Enums.SiteKind.QUEST_GIVER, 0)
	_pf.add_poi(&"poi.trader", Vector2i(14, 3), Enums.SiteKind.TRADER, 1)
	_pf.add_poi(&"poi.fountain", Vector2i(16, 9), Enums.SiteKind.FOUNTAIN, 1)
	_pf.add_poi(&"poi.clue_desecrated_shrine", Vector2i(12, 11), Enums.SiteKind.CLUE_SITE, 0)
	var quest := PoisFixture.quest(&"quest.test_meat", Enums.QuestGoal.COLLECT, 5)
	quest.giver = DB.get_def(&"npc.elder_maren") as NpcDef
	quest.target_item = DB.item(&"it.bread")
	_pf.add_slot(quest, elder, "Maren")
	return _pf.build()


func test_build_names_and_links_everything() -> void:
	var hunt := _hunt()
	assert_eq(hunt.pois.all().size(), 7)
	assert_eq(hunt.pois.traders().size(), 2)
	assert_eq(hunt.pois.traders()[0].index, 0, "the camp's trader is trader 0")
	assert_ne(hunt.pois.traders()[0].trader_name, hunt.pois.traders()[1].trader_name)
	var names := []
	for site: PlacedSite in _pf.world.sites:
		names.append(site.display_name)
	assert_true(names.has("Hunter's Spring"), str(names))
	assert_true(names.has("Elmbrook Spring"), str(names))
	assert_true(names.has("Elder Maren"), "the giver's name from its quest: %s" % [names])
	assert_true(names.has("Desecrated Shrine"))
	var camp := hunt.markers.of_kind(MapMarker.Kind.CAMP)
	assert_eq(camp.size(), 1, "the Hunter's Camp is known from turn 0")
	assert_eq(camp[0].cell, PoisFixture.CAMP)
	assert_eq(camp[0].label, "Hunter's Camp")
	assert_eq(hunt.markers.boss_id, &"boss.morvath")
	assert_eq(hunt.quests.states.size(), 1)
	assert_eq(hunt.quests.states[0].giver_name, "Elder Maren")
	assert_eq(hunt.quests.tokens["direction"], "east", "the compass word of the boss bearing")
	assert_eq(hunt.hunt_counts(), {"clue_sites": 0, "clue_sites_total": 1, "clue_quests": 0,
		"clue_quests_total": 0, "rumors": 0})


func test_the_same_seed_builds_the_same_state() -> void:
	var hunt := _hunt()
	var first := _print(hunt)
	_pf.dispose()
	var again := _hunt()
	assert_eq(_print(again), first)


func test_close_round_turns_first_sight_into_memory() -> void:
	var hunt := _hunt()
	var seen := _pf.run.registry.live().filter(func(e: Entity) -> bool: return e.poi_def != null)
	var typed: Array[Entity] = []
	typed.assign(seen)
	hunt.close_round(_pf.run, typed)
	assert_eq(hunt.markers.count(), 1 + 7, "the camp and every POI seen")
	for state: PoiSite in hunt.pois.all():
		assert_true(state.discovered, state.display_name)
	var lines := _pf.take_lines()
	assert_true(lines.has("Elder Maren waits by the fire, leaning on her walking staff."), str(lines))
	var fountains := hunt.markers.of_kind(MapMarker.Kind.FOUNTAIN)
	assert_eq(fountains.size(), 2)
	assert_eq(fountains[0].category, Enums.MapCategory.FOUNTAINS)


func test_a_stage_change_restocks_every_trader_with_one_toast() -> void:
	var hunt := _hunt()
	var all_props: Array[Entity] = []
	all_props.assign(_pf.run.registry.live().filter(func(e: Entity) -> bool: return e.poi_def != null))
	hunt.close_round(_pf.run, all_props)
	_pf.take_lines()
	var before: Array = []
	for trader: TraderState in hunt.pois.traders():
		before.append(trader.stock.restocks)
	hunt.on_stage_changed(_pf.run, 1)
	assert_eq(hunt.pois.traders()[0].stock.restocks, 0, "stage 1 is the start: no restock")
	hunt.on_stage_changed(_pf.run, 2)
	var batch := _pf.run.recorder.take_batch()
	var toasts := RunFixture.events_of(batch, Enums.VisualKind.ANNOUNCE)
	assert_eq(toasts.size(), 1, "one toast covers all traders")
	assert_eq(toasts[0].text, "The traders have restocked.")
	for trader: TraderState in hunt.pois.traders():
		assert_eq(trader.stock.restocks, 1)
		assert_true(hunt.markers.of_entity(trader.entity_id).new_wares, "the new wares dot")
	var rng := SeedService.new(PoisFixture.SEED).stream("trade:1:2")
	assert_eq(hunt.pois.traders()[1].stream_name(2), "trade:1:2")
	assert_not_null(rng)


func test_mapping_despawns_and_structures() -> void:
	var hunt := _hunt()
	var structure := _pf.fx.spawn(&"prop.chest", Vector2i(24, 3))
	structure.structure_def = StructureDef.new()
	hunt.intel.add_structure(structure.id, structure.cell)
	hunt.note_mapped([structure] as Array[Entity])
	var marker := hunt.markers.of_entity(structure.id)
	assert_eq(marker.kind, MapMarker.Kind.STRUCTURE)
	assert_true(marker.mapped)
	assert_true(hunt.intel.known_structures.has(structure.id), "mapped: marked exactly")
	assert_eq(hunt.intel.level, 0, "mapping a structure gives no Intel")
	hunt.close_round(_pf.run, [structure] as Array[Entity])
	assert_eq(hunt.intel.level, 1, "its first sight sets Intel 1")
	hunt.on_structure_destroyed(_pf.run, structure.id)
	assert_eq(hunt.intel.level, 2, "destroyed: +1")
	assert_eq(marker.state, MapMarker.STATE_DESTROYED)
	var bread: Array[ItemStack] = [ItemStack.new(DB.item(&"it.bread"), 1)]
	var pile := ItemPiles.drop(_pf.run, Vector2i(7, 6), bread)
	hunt.close_round(_pf.run, [pile] as Array[Entity])
	assert_not_null(hunt.markers.of_entity(pile.id))
	hunt.note_despawned(_pf.run, pile)
	assert_null(hunt.markers.of_entity(pile.id), "a pile picked up in view")


func test_the_lair_is_marked_when_seen() -> void:
	var hunt := _hunt()
	assert_false(hunt.intel.lair_marked)
	_pf.move_hero(Vector2i(24, 6))
	hunt.close_round(_pf.run, [] as Array[Entity])
	assert_true(_pf.world.map.is_visible(PoisFixture.LAIR))
	assert_true(hunt.intel.lair_marked, "seeing the lair marks it at any Intel")
	assert_eq(hunt.intel.level, 1, "and the step into the Necropolis set Intel 1")
	assert_eq(hunt.markers.of_kind(MapMarker.Kind.LAIR).size(), 1)


# A text of everything the build rolled: traders, their stocks, the names of the POIs.
static func _print(hunt: PoiWorld) -> String:
	var lines := PackedStringArray()
	for state: PoiSite in hunt.pois.all():
		lines.append("%s %s %d" % [state.display_name, state.cell, state.index])
	for trader: TraderState in hunt.pois.traders():
		for ware: TraderWare in trader.stock.wares:
			lines.append("%s %s %d %d %d %d" % [trader.trader_name, ware.base.id, ware.rarity, ware.max_level,
				ware.jitter, ware.affix_seed])
	return "\n".join(lines)
