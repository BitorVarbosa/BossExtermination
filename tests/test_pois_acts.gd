extends TestCase
## The POIs in a real run (BE phase B5; GDD §13.1, §13.7-13.9, §18.4: DD's encounter skeleton became Pois and
## PoiAction): reach (next to it, never across a corner), the fountain's drink, cooldown and refusals, the clue site's
## one inspection (Intel, XP, story), the landmark's refusal, the free windows, the discovery lines, the fountain names,
## the campfire's rest heal and summary, the Recall destinations and the scorch target.

var _pf: PoisFixture


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null


func _act(prop: Entity, act: int) -> SubmitResult:
	return _pf.fx.submit(PoiAction.new(_pf.hunt, prop.id, act))


func test_a_drink_restores_cleanses_and_cools() -> void:
	_pf = PoisFixture.make(Vector2i(15, 6))
	var fountain := _pf.add_poi(&"poi.fountain", Vector2i(16, 6), Enums.SiteKind.FOUNTAIN)
	var hunt := _pf.build()
	var hero := _pf.run.player
	var state := hunt.pois.state_of(fountain.id) as FountainState
	assert_eq(state.display_name, "Elmbrook Spring", "<region prefix> Spring")
	assert_eq(_act(fountain, PoiAction.Act.DRINK).reason, Pois.WHOLE_REASON, "refused, no turn")
	hero.stats.hp.damage(5.0)
	hero.conditions.apply(DB.get_def(&"cond.weakened") as ConditionDef, 2)
	assert_eq(hero.conditions.stacks_of(DB.get_def(&"cond.weakened") as ConditionDef), 2)
	var drink_round := _pf.round_index()
	var result := _act(fountain, PoiAction.Act.DRINK)
	assert_true(result.accepted, result.reason)
	assert_eq(_pf.round_index(), drink_round + 1, "1 turn")
	assert_eq(hero.stats.hp.current, hero.stats.hp.maximum(), "HP to max")
	assert_eq(hero.conditions.stacks_of(DB.get_def(&"cond.weakened") as ConditionDef), 0, "harmful conditions cleansed")
	assert_eq(state.ready_round, drink_round + 150, "ready again on round r + 150")
	assert_eq(state.state_at(_pf.round_index()), Enums.FountainState.COOLING)
	var lines := RunFixture.log_lines(_pf.fx.last_batch())
	assert_true(lines.has("You drink from Elmbrook Spring: fully restored."), str(lines))
	hero.stats.hp.damage(5.0)
	assert_eq(_act(fountain, PoiAction.Act.DRINK).reason, "The water is still: it flows again in 149 turns.")
	assert_eq(state.state_at(drink_round + 150), Enums.FountainState.READY)
	var view := hunt.pois.view(_pf.run, fountain.id)
	assert_eq(view["title"], "Elmbrook Spring")
	assert_eq(view["state"], Enums.FountainState.COOLING)
	assert_eq(view["turns_left"], 149)
	assert_eq(hunt.pois.look_of(fountain.id, _pf.round_index()), state.def.cooling_texture)


func test_whole_counts_the_pool_and_conditions() -> void:
	_pf = PoisFixture.make()
	var hero := _pf.run.player
	assert_true(Pois.is_whole(hero))
	if hero.stats.mana.maximum() > 0.0:
		hero.stats.mana.set_current(0.0)
		assert_false(Pois.is_whole(hero), "an empty pool needs the water")
		hero.stats.mana.refill()
	hero.conditions.apply(DB.get_def(&"cond.weakened") as ConditionDef, 1)
	assert_false(Pois.is_whole(hero), "a harmful condition needs the water")
	var still := PoiDef.new()
	still.cleanse = false
	assert_true(Pois.is_whole(hero, still), "unless the fountain does not cleanse")


func test_a_scorched_fountain_refuses_and_leaves_the_recall_list() -> void:
	_pf = PoisFixture.make(Vector2i(15, 6))
	var camp_spring := _pf.add_poi(&"poi.fountain", Vector2i(3, 3), Enums.SiteKind.FOUNTAIN, 0)
	var spring := _pf.add_poi(&"poi.fountain", Vector2i(16, 6), Enums.SiteKind.FOUNTAIN, 1)
	var well := _pf.add_poi(&"poi.fountain", Vector2i(12, 11), Enums.SiteKind.FOUNTAIN, 2)
	var hunt := _pf.build()
	assert_eq(hunt.pois.state_of(camp_spring.id).display_name, "Hunter's Spring")
	assert_eq(hunt.pois.state_of(well.id).display_name, "Elmbrook Well", "a second one in the region is a Well")
	assert_eq(hunt.pois.scorch_target(Vector2i(15, 6)), 0, "only known fountains are scorched")
	for e: Entity in [camp_spring, spring, well]:
		hunt.pois.state_of(e.id).discovered = true
	assert_eq(hunt.pois.recall_destinations(0).size(), 4, "the camp and three fountains")
	assert_eq(hunt.pois.scorch_target(Vector2i(15, 6)), spring.id, "the nearest")
	hunt.pois.scorch(_pf.run, spring.id, "Pyraxis")
	assert_eq(_act(spring, PoiAction.Act.DRINK).reason, "Pyraxis boiled this spring dry.")
	assert_eq(hunt.pois.scorch_target(Vector2i(15, 6)), well.id)
	hunt.pois.scorch(_pf.run, well.id, "Pyraxis")
	assert_eq(hunt.pois.scorch_target(Vector2i(15, 6)), camp_spring.id, "the Hunter's Spring goes last")
	var destinations := hunt.pois.recall_destinations(0)
	assert_eq(destinations.size(), 2, "the camp and the Hunter's Spring")
	assert_eq(destinations[0]["name"], "Hunter's Camp")
	assert_eq(destinations[0]["cell"], PoisFixture.CAMP)


func test_inspecting_a_clue_site_once() -> void:
	_pf = PoisFixture.make(Vector2i(15, 6))
	var clue := _pf.add_poi(&"poi.clue_open_grave", Vector2i(16, 6), Enums.SiteKind.CLUE_SITE)
	var hunt := _pf.build()
	var state := hunt.pois.state_of(clue.id) as ClueSiteState
	assert_eq(state.xp, QuestRewards.kill_xp(1, DB.config.levels), "1 kill at the ring's low level")
	assert_eq(state.xp, 6, "R1: K(1) = 6")
	var xp_before := _pf.run.profile.xp + _pf.run.profile.level * 100000
	var result := _act(clue, PoiAction.Act.INSPECT)
	assert_true(result.accepted, result.reason)
	assert_true(state.inspected)
	assert_eq(hunt.intel.level, 1, "+1 Lair Intel")
	assert_eq(hunt.intel.uses_of(LairIntel.SOURCE_CLUE_SITE), 1)
	assert_true(_pf.run.profile.xp + _pf.run.profile.level * 100000 > xp_before, "XP paid")
	var batch := _pf.fx.last_batch()
	var lines := RunFixture.log_lines(batch)
	assert_true(lines[0].begins_with("The earth was opened from below. Bony tracks lead east."), str(lines))
	assert_true(lines[0].contains("XP)"))
	assert_true(lines.has("Lair Intel 1/3: the Necropolis is marked on your map."), str(lines))
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.OPEN).size(), 1, "the prop dims")
	assert_eq(_act(clue, PoiAction.Act.INSPECT).reason, Pois.INSPECTED_REASON, "once")
	var view := hunt.pois.view(_pf.run, clue.id)
	assert_true(view["inspected"])
	assert_eq(view["story"], "The earth was opened from below. Bony tracks lead east.")


func test_an_inspection_at_intel_three_still_pays() -> void:
	_pf = PoisFixture.make(Vector2i(15, 6))
	var clue := _pf.add_poi(&"poi.clue_desecrated_shrine", Vector2i(16, 6), Enums.SiteKind.CLUE_SITE)
	var hunt := _pf.build()
	for i: int in 3:
		hunt.intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, i)
	_pf.take_lines()
	assert_true(_act(clue, PoiAction.Act.INSPECT).accepted)
	assert_eq(hunt.intel.level, 3)
	assert_eq(hunt.intel.uses_of(LairIntel.SOURCE_CLUE_SITE), 1, "the source counts")
	assert_true(RunFixture.log_lines(_pf.fx.last_batch())[0].contains("XP)"), "the XP is still paid")


func test_reach_never_crosses_a_corner() -> void:
	_pf = PoisFixture.make(Vector2i(5, 6))
	var fountain := _pf.add_poi(&"poi.fountain", Vector2i(6, 5), Enums.SiteKind.FOUNTAIN)
	_pf.world.map.set_terrain(Vector2i(6, 6), Enums.Terrain.ROCK)
	_pf.world.map.set_terrain(Vector2i(5, 5), Enums.Terrain.ROCK)
	var hunt := _pf.build()
	_pf.run.player.stats.hp.damage(3.0)
	assert_eq(_act(fountain, PoiAction.Act.DRINK).reason, InteractAction.CORNER_REASON)
	assert_eq(hunt.pois.near(_pf.run).size(), 0, "[E] never reaches across a corner")


func test_windows_open_free_and_landmarks_refuse() -> void:
	_pf = PoisFixture.make(Vector2i(5, 6))
	var fire := _pf.add_poi(&"poi.campfire", Vector2i(4, 6), Enums.SiteKind.CAMP)
	var mark := _pf.add_poi(&"poi.landmark_tamsins_camp", Vector2i(6, 6), Enums.SiteKind.QUEST_SITE)
	var clue := _pf.add_poi(&"poi.clue_bone_cairn", Vector2i(5, 5), Enums.SiteKind.CLUE_SITE)
	var hunt := _pf.build()
	var camp := hunt.interact(_pf.run, fire)
	assert_eq(camp["window"], &"camp")
	assert_true(camp["free"])
	assert_eq(camp["reason"], "")
	var landmark := hunt.interact(_pf.run, mark)
	assert_eq(landmark["window"], &"", "a SCOUT landmark refuses a bump")
	assert_eq(landmark["reason"], "Tamsin's camp lies cold and silent.")
	assert_eq(hunt.interact(_pf.run, clue)["window"], &"clue")
	assert_eq(hunt.interact(_pf.run, _pf.run.player), {}, "the hero is no POI")
	assert_eq(hunt.pois.near(_pf.run).size(), 3, "[E] sees every POI in reach")
	assert_eq(_act(mark, PoiAction.Act.DRINK).reason, Pois.NOWHERE_REASON, "an act the POI has not")
	assert_eq(hunt.pois.rest_heal_fraction(Vector2i(6, 8)), 0.02, "within Chebyshev 2 of the campfire")
	assert_eq(hunt.pois.rest_heal_fraction(Vector2i(7, 6)), 0.0)
	var view := hunt.pois.view(_pf.run, fire.id)
	assert_eq(view["title"], "Hunter's Camp")
	assert_true(view.has("summary"))
	assert_eq(hunt.pois.chip_text(clue.id), "[E] Inspect the Bone Cairn", "the HUD chip")
	assert_eq(hunt.pois.chip_text(fire.id), "[E] Camp summary")


func test_first_sight_logs_each_discovery_line_once() -> void:
	_pf = PoisFixture.make(Vector2i(5, 6))
	var trader := _pf.add_poi(&"poi.trader", Vector2i(7, 3), Enums.SiteKind.TRADER)
	var fountain := _pf.add_poi(&"poi.fountain", Vector2i(12, 3), Enums.SiteKind.FOUNTAIN)
	var clue := _pf.add_poi(&"poi.clue_open_grave", Vector2i(14, 9), Enums.SiteKind.CLUE_SITE)
	var hunt := _pf.build()
	var seen: Array[Entity] = [trader, fountain, clue]
	hunt.close_round(_pf.run, seen)
	var lines := _pf.take_lines()
	var state := hunt.pois.state_of(trader.id) as TraderState
	assert_true(lines.has("%s the trader has set out %s wares here." % [state.trader_name, state.possessive]),
			str(lines))
	assert_true(lines.has("A spring bubbles among the stones: Elmbrook Spring."), str(lines))
	assert_true(lines.has("Something here bears Morvath's mark: an Open Grave."), str(lines))
	assert_eq(hunt.markers.of_entity(fountain.id).label, "Elmbrook Spring", "the marker takes the POI's name")
	assert_eq(hunt.markers.of_entity(trader.id).label, state.trader_name)
	hunt.close_round(_pf.run, seen)
	assert_eq(_pf.take_lines().size(), 0, "once")


func test_markers_follow_the_fountain_and_the_clue_site() -> void:
	_pf = PoisFixture.make(Vector2i(15, 6))
	var fountain := _pf.add_poi(&"poi.fountain", Vector2i(16, 6), Enums.SiteKind.FOUNTAIN)
	var clue := _pf.add_poi(&"poi.clue_open_grave", Vector2i(14, 6), Enums.SiteKind.CLUE_SITE)
	var hunt := _pf.build()
	hunt.close_round(_pf.run, [fountain, clue] as Array[Entity])
	_pf.run.player.stats.hp.damage(4.0)
	_act(fountain, PoiAction.Act.DRINK)
	var drop := hunt.markers.of_entity(fountain.id)
	assert_eq(drop.state, MapMarker.STATE_COOLING)
	assert_eq(drop.ready_round, hunt.pois.state_of(fountain.id).ready_round)
	_act(clue, PoiAction.Act.INSPECT)
	assert_eq(hunt.markers.of_entity(clue.id).state, MapMarker.STATE_INSPECTED)
	hunt.pois.refresh_fountains(drop.ready_round)
	assert_eq(drop.state, MapMarker.STATE_READY, "it flows again on the maps")
