extends TestCase
## The quests in a real run (BE phase B5; GDD §13.3-13.5): AVAILABLE → Accept (1 turn) → ACTIVE ⇄ READY → Complete (1
## turn) → DONE; kill credit through the run's ENTITY_DIED hook exactly like kill XP (the hero's kills, never a summon's
## death or someone else's kill); COLLECT live from the bag; SCOUT within Chebyshev 2 with line of sight; the rewards
## (6 kills of XP and gold at the giver ring's level, the item on `quest:<id>`), the turn-in's log line, the clue
## quests' Lair Intel, the quest items that drop only while needed, the map glyphs and circles, the tracker and the views.

var _pf: PoisFixture
var _giver: Entity


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null
	_giver = null


# The fixture with a Huntmaster ("Kessa") on (6, 6), next to the hero on (5, 6), offering [param quest].
func _stage(quest: QuestDef, site_cell: Vector2i = Vector2i(-1, -1), site_id: int = 0) -> QuestState:
	_pf = PoisFixture.make(Vector2i(5, 6))
	_giver = _pf.add_poi(&"poi.giver_huntmaster", Vector2i(6, 6), Enums.SiteKind.QUEST_GIVER)
	_pf.add_slot(quest, _giver, "Kessa", site_cell, site_id)
	_pf.setup.gear_roller = PoisFixture.roller()
	var hunt := _pf.build()
	return hunt.quests.of_giver(_giver.id)


func _act(act: int, choice: int = -1) -> SubmitResult:
	return _pf.fx.submit(PoiAction.new(_pf.hunt, _giver.id, act, choice))


# Kills [param victim] with the hero's hit (the real damage pipeline: DeathService's hooks run).
func _kill(victim: Entity, attacker: Entity = null) -> void:
	var by := attacker if attacker != null else _pf.run.player
	_pf.run.damage.apply(DamageRequest.make(by.id, victim.id, 99999.0, DB.config.element_physical))


func _rat_quest(amount: int = 2) -> QuestDef:
	var quest := PoisFixture.quest(&"quest.test_rats", Enums.QuestGoal.KILL_KIND, amount)
	quest.target_kind = DB.get_def(&"enemy.rat2") as EntityTemplate
	quest.task = "Rats slain {n}/{N}"
	return quest


func test_accept_then_kills_then_turn_in() -> void:
	var quest := _stage(_rat_quest(2))
	assert_eq(quest.giver_name, "Huntmaster Kessa")
	assert_eq(quest.state, Enums.QuestState.AVAILABLE)
	assert_eq(_act(PoiAction.Act.COMPLETE).reason, QuestBook.NOT_DONE_REASON)
	var before := _pf.round_index()
	assert_true(_act(PoiAction.Act.ACCEPT).accepted)
	assert_eq(_pf.round_index(), before + 1, "Accept costs 1 turn")
	assert_eq(quest.state, Enums.QuestState.ACTIVE)
	assert_true(RunFixture.log_lines(_pf.fx.last_batch()).has("Quest accepted: Test quest.test_rats."))
	assert_eq(_act(PoiAction.Act.ACCEPT).reason, QuestBook.TAKEN_REASON)
	var rat := _pf.fx.spawn(&"enemy.rat2", Vector2i(9, 6))
	_kill(rat)
	assert_eq(quest.progress, 1)
	assert_eq(_pf.hunt.quests.task_line(quest), "Rats slain 1/2")
	assert_eq(quest.state, Enums.QuestState.ACTIVE)
	_pf.take_lines()
	_kill(_pf.fx.spawn(&"enemy.rat2", Vector2i(9, 7)))
	assert_eq(quest.state, Enums.QuestState.READY)
	var batch := _pf.run.recorder.take_batch()
	var announce := RunFixture.events_of(batch, Enums.VisualKind.ANNOUNCE)
	assert_eq(announce.size(), 1)
	assert_eq(announce[0].tag, QuestBook.ANNOUNCE_READY)
	assert_eq(announce[0].text, "Quest complete: return to Huntmaster Kessa.")
	_kill(_pf.fx.spawn(&"enemy.rat2", Vector2i(9, 8)))
	assert_eq(quest.progress, 2, "capped at N")
	var purse := _pf.run.player.purse
	before = _pf.round_index()
	var result := _act(PoiAction.Act.COMPLETE)
	assert_true(result.accepted, result.reason)
	assert_eq(_pf.round_index(), before + 1, "Complete costs 1 turn")
	assert_eq(quest.state, Enums.QuestState.DONE)
	assert_eq(_pf.run.player.purse, purse + quest.gold, "the gold, no Gold Find")
	assert_eq(quest.gold, 48, "camp/R1: 6 × kill gold at level 3")
	assert_eq(quest.base_xp, 42, "camp/R1: 6 × kill XP at level 3")
	var lines := RunFixture.log_lines(_pf.fx.last_batch())
	var item := _pf.hunt.quests.reward_items(_pf.run, quest)
	assert_eq(item.size(), 1, "RARE_PLUS: one item")
	var line := lines[lines.size() - 1] if not lines.is_empty() else ""
	for candidate: String in lines:
		if candidate.begins_with("Quest complete: Test quest.test_rats."):
			line = candidate
	assert_true(line.begins_with("Quest complete: Test quest.test_rats. +"), str(lines))
	assert_true(line.contains("+48 gold"), line)
	assert_eq(_act(PoiAction.Act.COMPLETE).reason, QuestBook.DONE_REASON)
	assert_eq(_pf.hunt.quests.view(_pf.run, _giver.id)["view"], &"done")


func test_kill_credit_follows_kill_xp() -> void:
	var quest := _stage(_rat_quest(5))
	_act(PoiAction.Act.ACCEPT)
	var other := _pf.fx.spawn(&"enemy.rat2", Vector2i(12, 6))
	_kill(_pf.fx.spawn(&"enemy.rat2", Vector2i(9, 6)), other)
	assert_eq(quest.progress, 0, "a monster's kill is no credit")
	var summon := _pf.fx.spawn(&"enemy.rat2", Vector2i(9, 7), {"summoner_id": other.id})
	_kill(summon)
	assert_eq(quest.progress, 0, "summons never count")
	var ctx := DeathContext.new()
	ctx.run = _pf.run
	ctx.victim = _pf.fx.spawn(&"enemy.rat2", Vector2i(9, 8))
	ctx.killer = _pf.run.player
	ctx.quest_credit = false
	_pf.run.hooks.dispatch(HookRegistry.ENTITY_DIED, ctx)
	assert_eq(quest.progress, 0, "a rule that clears quest_credit wins")
	ctx.quest_credit = true
	_pf.run.hooks.dispatch(HookRegistry.ENTITY_DIED, ctx)
	assert_eq(quest.progress, 1)
	_kill(_pf.fx.spawn(&"enemy.bat", Vector2i(9, 9)))
	assert_eq(quest.progress, 1, "another kind")


func test_a_family_counts_every_kind_of_it() -> void:
	var quest := PoisFixture.quest(&"quest.test_vermin", Enums.QuestGoal.KILL_FAMILY, 2)
	quest.target_family = &"vermin"
	var state := _stage(quest)
	_act(PoiAction.Act.ACCEPT)
	_kill(_pf.fx.spawn(&"enemy.rat2", Vector2i(9, 6)))
	_kill(_pf.fx.spawn(&"enemy.bat", Vector2i(9, 7)))
	assert_eq(state.state, Enums.QuestState.READY)


func test_collect_is_live_and_turn_in_takes_n() -> void:
	var quest := PoisFixture.quest(&"quest.test_bread", Enums.QuestGoal.COLLECT, 5)
	quest.target_item = DB.item(&"it.bread")
	quest.reward_item = Enums.QuestReward.CHOICE_OF_THREE
	var state := _stage(quest)
	var bag := _pf.run.player.inventory
	bag.clear()
	bag.add(DB.item(&"it.bread"), 3)
	assert_eq(state.progress, 0, "nothing counts before Accept")
	_act(PoiAction.Act.ACCEPT)
	assert_eq(state.progress, 3, "Accept counts the bag at once")
	assert_eq(_act(PoiAction.Act.COMPLETE, 0).reason, "Bring 5 Stale Bread: you have 3.")
	bag.add(DB.item(&"it.bread"), 3)
	assert_eq(state.state, Enums.QuestState.READY, "the bag watch: READY at N")
	assert_eq(state.progress, 5)
	bag.remove_def(DB.item(&"it.bread"), 2)
	assert_eq(state.state, Enums.QuestState.ACTIVE, "back to ACTIVE below N")
	bag.add(DB.item(&"it.bread"), 2)
	assert_eq(_act(PoiAction.Act.COMPLETE).reason, QuestBook.CHOOSE_REASON, "a choice of three needs a pick")
	var offered := _pf.hunt.quests.reward_items(_pf.run, state)
	assert_eq(offered.size(), 3)
	var result := _act(PoiAction.Act.COMPLETE, 2)
	assert_true(result.accepted, result.reason)
	assert_eq(bag.count_of(DB.item(&"it.bread")), 1, "N leave the bag, the extra stays")
	assert_eq(bag.count_of(offered[2]), 1, "the chosen item")


func test_quest_items_vanish_at_turn_in_and_drop_only_while_needed() -> void:
	var dust := ItemDef.new()
	dust.id = &"questitem.test_dust"
	dust.display_name = "Grave Dust"
	dust.category = Enums.ItemCategory.VALUABLE
	dust.icon = DB.item(&"it.bread").icon
	var quest := PoisFixture.quest(&"quest.test_proof", Enums.QuestGoal.COLLECT, 3)
	quest.target_item = dust
	quest.is_clue = true
	var drop := QuestDrop.new()
	drop.item = dust
	drop.chance = 0.35
	drop.min_ring = 1
	quest.quest_drop = drop
	var state := _stage(quest)
	var hunt := _pf.hunt
	var rat := _pf.fx.spawn(&"enemy.rat2", Vector2i(12, 6))
	assert_eq(hunt.quests.quest_drop_entries(_pf.run, rat).size(), 0, "only while ACTIVE")
	_act(PoiAction.Act.ACCEPT)
	assert_eq(hunt.quests.quest_drop_entries(_pf.run, rat).size(), 1, "a Hostile creature in R1")
	var near := _pf.fx.spawn(&"enemy.rat2", Vector2i(7, 8))
	assert_eq(hunt.quests.quest_drop_entries(_pf.run, near).size(), 0, "R0 is below the min ring")
	var bag := _pf.run.player.inventory
	bag.add(dust, 3)
	assert_eq(hunt.quests.quest_drop_entries(_pf.run, rat).size(), 0, "not once the bag holds N")
	bag.add(dust, 1)
	assert_eq(state.state, Enums.QuestState.READY)
	var intel_before := hunt.intel.level
	assert_true(_act(PoiAction.Act.COMPLETE).accepted)
	assert_eq(bag.count_of(dust), 0, "all copies vanish at turn-in")
	assert_eq(hunt.intel.level, intel_before + 1, "a clue quest adds Lair Intel at turn-in")
	assert_eq(hunt.intel.uses_of(LairIntel.SOURCE_CLUE_QUEST), 1)


func test_quest_drops_roll_on_their_own_stream() -> void:
	var dust := ItemDef.new()
	dust.id = &"questitem.test_dust"
	dust.display_name = "Grave Dust"
	dust.category = Enums.ItemCategory.VALUABLE
	var quest := PoisFixture.quest(&"quest.test_proof", Enums.QuestGoal.COLLECT, 3)
	quest.target_item = dust
	var drop := QuestDrop.new()
	drop.item = dust
	drop.chance = 1.0
	quest.quest_drop = drop
	_stage(quest)
	_act(PoiAction.Act.ACCEPT)
	var rat := _pf.fx.spawn(&"enemy.rat2", Vector2i(12, 6))
	var cell := rat.cell
	_kill(rat)
	var pile := _pf.world.map.occupancy.pile_at(cell)
	assert_not_null(pile, "a sure drop lands on the victim's cell")
	var found := false
	if pile != null:
		for stack: ItemStack in pile.pile:
			found = found or stack.def == dust
	assert_true(found)


func test_scout_needs_range_and_line_of_sight() -> void:
	var quest := PoisFixture.quest(&"quest.test_scout", Enums.QuestGoal.SCOUT)
	quest.target_landmark = DB.get_def(&"poi.landmark_tamsins_camp") as PoiDef
	quest.is_clue = true
	_pf = PoisFixture.make(Vector2i(5, 6))
	_giver = _pf.add_poi(&"poi.giver_huntmaster", Vector2i(6, 6), Enums.SiteKind.QUEST_GIVER)
	var landmark := _pf.add_poi(&"poi.landmark_tamsins_camp", Vector2i(16, 6), Enums.SiteKind.QUEST_SITE)
	_pf.add_slot(quest, _giver, "Kessa", landmark.cell, landmark.id)
	var hunt := _pf.build()
	var state := hunt.quests.of_giver(_giver.id)
	_pf.move_hero(Vector2i(14, 6))
	hunt.close_round(_pf.run, [] as Array[Entity])
	assert_eq(state.state, Enums.QuestState.AVAILABLE, "before Accept it is a plain prop")
	_pf.move_hero(Vector2i(5, 6))
	_act(PoiAction.Act.ACCEPT)
	var circle := hunt.markers.get_marker(state.site_marker)
	assert_not_null(circle, "a radius-3 circle on the maps")
	assert_eq(circle.radius, 3)
	assert_eq(circle.cell, landmark.cell)
	_pf.move_hero(Vector2i(13, 6))
	hunt.close_round(_pf.run, [] as Array[Entity])
	assert_eq(state.state, Enums.QuestState.ACTIVE, "3 cells away")
	_pf.world.map.set_terrain(Vector2i(15, 6), Enums.Terrain.ROCK)
	_pf.move_hero(Vector2i(14, 6))
	hunt.close_round(_pf.run, [] as Array[Entity])
	assert_eq(state.state, Enums.QuestState.ACTIVE, "a rock hides it")
	_pf.world.map.set_terrain(Vector2i(15, 6), Enums.Terrain.GROUND)
	_pf.take_lines()
	hunt.close_round(_pf.run, [] as Array[Entity])
	assert_eq(state.state, Enums.QuestState.READY)
	var lines := _pf.take_lines()
	assert_true(lines.has("Tamsin's camp is cold. Her journal ends mid-word: '...The Necropolis is closer than we th—'"),
			str(lines))
	assert_true(lines.has("Quest complete: return to Huntmaster Kessa."))
	_pf.move_hero(Vector2i(5, 6))
	assert_true(_act(PoiAction.Act.COMPLETE).accepted)
	assert_null(hunt.markers.get_marker(circle.id), "the circle goes when the quest is done")
	assert_eq(hunt.intel.level, 1)


func test_rewards_by_ring() -> void:
	var rules := DB.get_def(&"quest.rules") as QuestRules
	var levels := DB.config.levels
	var expected := {0: [3, 5, 42, 48], 1: [3, 5, 42, 48], 2: [7, 9, 54, 60], 3: [11, 13, 66, 72]}
	var quest := PoisFixture.quest(&"quest.test_any", Enums.QuestGoal.KILL_KIND)
	for ring: int in expected:
		var row: Array = expected[ring]
		var level := QuestRewards.ring_level(rules, ring)
		assert_eq(level, row[0], "ring %d level" % ring)
		assert_eq(QuestRewards.item_level_cap(rules, ring), row[1], "ring %d cap" % ring)
		assert_eq(QuestRewards.base_xp(quest, level, levels), row[2], "ring %d XP (GDD §13.3)" % ring)
		assert_eq(QuestRewards.base_gold(quest, level, levels), row[3], "ring %d gold" % ring)
	assert_eq(QuestRewards.ring_level(rules, 3, Enums.Mode.EXPERT), 12)
	assert_eq(QuestRewards.item_level_cap(rules, 2, Enums.Mode.EXPERT), 10)
	assert_eq(QuestRewards.item_level(5, 1), 3, "min(cap, hero level + 2)")
	assert_eq(QuestRewards.item_level(5, 9), 5)


func test_reward_items_are_seeded_and_a_choice_spans_three_slots() -> void:
	var rules := DB.get_def(&"quest.rules") as QuestRules
	var quest := PoisFixture.quest(&"quest.test_choice", Enums.QuestGoal.COLLECT)
	quest.reward_item = Enums.QuestReward.CHOICE_OF_THREE
	var favored: Array[ItemDef] = [DB.item(&"it.longsword"), DB.item(&"it.dagger")]
	var bases := PoisFixture.gear_bases()
	for k: int in 20:
		var stream := SeedService.new(k).stream(QuestRewards.stream_name(quest.id))
		var items := QuestRewards.roll_items(stream, quest, rules, 5, favored, bases, PoisFixture.roller())
		assert_eq(items.size(), 3)
		assert_true(items[0].display_name.begins_with("Long Sword") or items[0].display_name.begins_with("Iron Dagger"),
				"the first from the favored types: %s" % items[0].display_name)
		var slots := {}
		for item: ItemDef in items:
			var slot := int(item.equippable().category)
			assert_false(slots.has(slot), "three different equipment slots")
			slots[slot] = true
			assert_true(item.rarity == Enums.Rarity.RARE or item.rarity == Enums.Rarity.EPIC, "0/0/85/15/0")
			assert_true(item.display_name.contains("L5"), "at the reward level")
		var again := QuestRewards.roll_items(SeedService.new(k).stream(QuestRewards.stream_name(quest.id)), quest,
				rules, 5, favored, bases, PoisFixture.roller())
		for i: int in 3:
			assert_eq(again[i].display_name, items[i].display_name, "the same stream rolls the same items")
	quest.reward_item = Enums.QuestReward.RARE_PLUS
	for k: int in 20:
		var items := QuestRewards.roll_items(SeedService.new(k).stream("quest:x"), quest, rules, 3, favored, bases,
				PoisFixture.roller())
		assert_eq(items.size(), 1)
		assert_true(items[0].rarity >= Enums.Rarity.RARE, "Rare or better")


func test_the_tracker_puts_ready_quests_first() -> void:
	_pf = PoisFixture.make(Vector2i(5, 6))
	var givers: Array[Entity] = []
	for i: int in 4:
		var giver := _pf.add_poi(&"poi.giver_huntmaster", Vector2i(3 + i * 2, 3), Enums.SiteKind.QUEST_GIVER)
		givers.append(giver)
		_pf.add_slot(_rat_quest(1 + i), giver, "Kessa")
	var hunt := _pf.build()
	for quest: QuestState in hunt.quests.states:
		quest.state = Enums.QuestState.ACTIVE
		quest.accepted_round = quest.slot
	hunt.quests.states[2].state = Enums.QuestState.READY
	var tracked := hunt.quests.tracked()
	assert_eq(tracked.size(), 3, "at most 3 quest lines")
	assert_eq(tracked[0], hunt.quests.states[2], "READY first")
	assert_eq(tracked[1], hunt.quests.states[3], "then the most recent")


func test_views_and_glyphs_follow_the_state() -> void:
	var state := _stage(_rat_quest(1))
	var hunt := _pf.hunt
	hunt.close_round(_pf.run, [_giver] as Array[Entity])
	var marker := hunt.markers.of_entity(_giver.id)
	assert_eq(marker.state, MapMarker.STATE_OFFERED, "! once the giver was seen")
	assert_eq(marker.label, "Huntmaster Kessa")
	var lines := _pf.take_lines()
	assert_true(lines.has("Huntmaster Kessa waits here, scanning the treeline."), str(lines))
	var view := hunt.quests.view(_pf.run, _giver.id)
	assert_eq(view["view"], &"offer")
	assert_eq(view["story"], "Do it for Huntmaster Kessa.")
	assert_eq(view["gold"], 48)
	assert_eq(view["xp"], _pf.run.experience.gain_for(42), "the XP granted, the run's multiplier included")
	_act(PoiAction.Act.ACCEPT)
	assert_eq(marker.state, MapMarker.STATE_ACCEPTED)
	assert_eq(hunt.quests.view(_pf.run, _giver.id)["view"], &"progress")
	_kill(_pf.fx.spawn(&"enemy.rat2", Vector2i(9, 6)))
	assert_eq(marker.state, MapMarker.STATE_TURN_IN)
	assert_eq(hunt.quests.view(_pf.run, _giver.id)["view"], &"ready")
	_act(PoiAction.Act.COMPLETE)
	assert_eq(marker.state, MapMarker.STATE_DONE)
	assert_eq(state.state, Enums.QuestState.DONE)


func test_a_clue_quest_giver_joins_the_hunt() -> void:
	var quest := _rat_quest(1)
	quest.is_clue = true
	_stage(quest)
	_pf.hunt.close_round(_pf.run, [_giver] as Array[Entity])
	var marker := _pf.hunt.markers.of_entity(_giver.id)
	assert_true(marker.hunt, "drawn in the boss colour")
	assert_eq(marker.category, Enums.MapCategory.HUNT)
