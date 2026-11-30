extends TestCase
## A hunt played through WorldSession (BE phase B7a; GDD §18.3, §3, §4.2, §10.2, §13.6): determinism (the same inputs
## play the same hunt), a hunt from its creation to an ending with its Run Summary, the free commands, the trade
## session's close, the POI bumps, region discovery, the Coin Sack, the Scroll of Recall's answers. Real content on the
## real island (HuntFixture).

var _fx: HuntFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_the_same_inputs_play_the_same_hunt() -> void:
	_fx = HuntFixture.make()
	_fx.play_bot(40)
	var digest := _fx.state_digest()
	var visual := _fx.visual_log()
	var rounds := _fx.session.turns_spent()
	_fx.dispose()
	_fx = HuntFixture.make()
	_fx.play_bot(40)
	assert_eq(_fx.session.turns_spent(), rounds)
	assert_eq(_fx.state_digest(), digest, "same seed, boss, mode, character and inputs: the same state")
	assert_eq(_fx.visual_log(), visual, "and the same visual log, seen stamps included")
	assert_true(_fx.hero().cell != _fx.session.world.hero_start, "the bot went somewhere")


func test_another_seed_builds_another_island() -> void:
	_fx = HuntFixture.make()
	var hash_a := _fx.session.world.world_hash
	_fx.dispose()
	_fx = HuntFixture.make(777)
	assert_ne(_fx.session.world.world_hash, hash_a)
	assert_eq(_fx.session.run_seed, _fx.session.world.run_seed)


func test_a_hunt_from_creation_to_the_boss_slain() -> void:
	_fx = HuntFixture.make()
	_fx.play_bot(30)
	assert_false(_fx.session.ended, "thirty rounds of hunting")
	var spent := _fx.session.turns_spent()
	var boss := _fx.session.boss_spawn.boss()
	_fx.put_hero(_fx.free_cell_near(boss.cell, 1))
	var fx := _fx
	var slay := HuntFixture.scripted(func(_run: RunSession, actor: Entity) -> void:
		fx.hit(actor, fx.session.boss_spawn.boss(), 999999.0))
	assert_true(_fx.submit(slay).accepted)
	assert_true(_fx.session.ended)
	assert_eq(_fx.results.size(), 1)
	var result := _fx.results[0]
	assert_true(result.hunt)
	assert_eq(result.end, Enums.RunEnd.BOSS_SLAIN)
	assert_eq(result.headline, "MORVATH FALLS")
	assert_eq(result.turns_spent, spent + 1)
	assert_eq(result.turns_to_spare, 1200 - spent - 1)
	assert_eq(result.max_turns, 1200)
	assert_eq(result.boss_id, &"boss.morvath")
	assert_eq(result.boss_name, "Morvath, the Lich King")
	assert_eq(result.character_id, &"character.warden")
	assert_eq(result.mode, Enums.Mode.STANDARD)
	assert_eq(result.seed_text, RunSelection.seed_text(_fx.session.run_seed))
	assert_eq(result.stage_reached, 1)
	assert_true(result.regions_discovered >= 1)
	assert_eq(result.regions_total, _fx.map().regions.size())
	assert_true(result.explored_share > 0.0 and result.explored_share < 1.0)
	assert_eq(result.structures_total, 3)
	assert_eq(result.boss_line, "", "the boss was met")
	assert_true(result.boss_damage > 0.0, "the damage dealt to the boss")
	assert_true(result.abilities_learned.has(&"skill.warden.shield_bash"))
	assert_eq(result.abilities_total.size(), 5)
	assert_eq(result.attributes.size(), 5)
	assert_not_null(result.map)
	var kinds: Array[StringName] = []
	for mark: Dictionary in result.clock_marks:
		kinds.append(mark["kind"])
	assert_true(kinds.has(&"boss_seen"), "the clock strip marks the boss's first sight: %s" % [kinds])
	assert_eq(kinds.back(), &"ending")


func test_a_hunt_that_never_met_the_boss() -> void:
	_fx = HuntFixture.make()
	_fx.play_bot(5)
	var result := _fx.session.abandon()
	assert_eq(result.boss_line, WorldSession.LAIR_NEVER_FOUND)
	assert_near(result.boss_hp_left, result.boss_hp_max, 0.0001, "his HP left")


func test_free_commands_cost_no_turn() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	var bash := session.hero_state.hotbar_entry(0)
	assert_eq(StringName(bash.get("id", &"")), &"skill.warden.shield_bash", "slot 1 holds the level-1 ability")
	assert_eq(session.hotbar_bind(4, HeroState.KIND_SKILL, &"skill.warden.shield_bash"), "")
	assert_eq(StringName(session.hero_state.hotbar_entry(4).get("id", &"")), &"skill.warden.shield_bash")
	assert_eq(session.hotbar_bind(99, HeroState.KIND_SKILL, &"skill.warden.shield_bash"), WorldSession.HOTBAR_REASON)
	assert_eq(session.hotbar_unbind(4), "")
	assert_true(session.hero_state.hotbar_entry(4).is_empty())
	assert_eq(session.set_auto_assign(false), "")
	assert_false(session.hero_state.auto_allocate)
	assert_eq(session.set_auto_assign(true), "")
	assert_true(session.hero_state.auto_allocate)
	session.bag_sort()
	assert_eq(session.turns_spent(), 0, "no round passed")
	assert_eq(_fx.batches.size(), 0)


func test_the_trade_session_ends_when_a_round_ends_away_from_the_trader() -> void:
	_fx = HuntFixture.make()
	_fx.clear_creatures(40)
	var session := _fx.session
	var trader: TraderState = session.hunt.pois.traders()[0]
	_fx.put_hero(_fx.free_cell_near(trader.cell, 1))
	assert_eq(session.trade_buy_supply(0), WorldSession.NO_TRADE_REASON, "no session yet")
	assert_eq(session.queries.bump_hint(trader.cell), RunQueries.HINT_INTERACT)
	var open := session.queries.bump_action(trader.cell)
	assert_true(open is PoiAction, "opening the stall costs a turn")
	assert_true(_fx.submit(open).accepted)
	assert_true(session.hunt.trade.is_active())
	assert_eq(session.turns_spent(), 1)
	assert_null(session.queries.bump_action(trader.cell), "reopening while the session lasts is free")
	assert_ne(session.trade_buy_supply(0), WorldSession.NO_TRADE_REASON, "trading is free inside the session")
	session.trade_close_window()
	assert_true(session.hunt.trade.is_active(), "Esc closes the window, not the session")
	assert_eq(session.trade_reopen(), "")
	_fx.wait_rounds(1)
	assert_true(session.hunt.trade.is_active(), "a round ending beside the trader keeps it")
	var away := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		var c := _fx.hero().cell + d
		if Dir8.chebyshev(c, trader.cell) >= 2 and MoveAction.new(c).validate(session, _fx.hero()).is_empty():
			away = c
			break
	assert_ne(away, Vector2i(-1, -1), "a step away from the trader")
	assert_true(_fx.submit(MoveAction.new(away)).accepted)
	assert_false(session.hunt.trade.is_active(), "the round ended away from the trader: the session ends")
	assert_eq(session.trade_buy_supply(0), WorldSession.NO_TRADE_REASON)
	assert_eq(session.turns_spent(), 3, "only the opening and the rounds cost turns")


func test_a_quest_givers_dialog_is_a_free_bump() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	var giver_id := session.world.quest_slots[0].giver_id
	var giver := session.registry.get_entity(giver_id)
	_fx.put_hero(_fx.free_cell_near(giver.cell, 1))
	assert_eq(session.queries.poi_at(giver.cell), giver)
	var how := session.queries.poi_bump(giver.cell)
	assert_eq(how["window"], &"quest")
	assert_true(how["free"])
	assert_null(session.queries.bump_action(giver.cell), "no turn: the UI opens the dialog")
	assert_eq(session.queries.bump_hint(giver.cell), RunQueries.HINT_INTERACT)
	assert_eq(session.poi_interaction(giver_id)["window"], &"quest")


func test_entering_a_new_region_discovers_it() -> void:
	_fx = HuntFixture.make()
	var map := _fx.map()
	var target := Vector2i(-1, -1)
	for y: int in map.height:
		for x: int in map.width:
			var c := Vector2i(x, y)
			var at := map.region_of(c)
			if at != null and at.ring == 1 and not at.discovered and map.is_walkable(c) and map.is_free(c):
				target = c
				break
		if target != Vector2i(-1, -1):
			break
	assert_ne(target, Vector2i(-1, -1))
	var region := map.region_of(target)
	var xp := _fx.session.hero_state.xp
	_fx.put_hero(target)
	_fx.clear_creatures(30)
	_fx.wait_rounds(1)
	assert_true(region.discovered)
	var banners := HuntFixture.announces(_fx.last_batch(), WorldSession.REGION_ID)
	assert_eq(banners.size(), 1)
	assert_true(banners[0].text.begins_with("Discovered: %s\n" % region.display_name), banners[0].text)
	assert_true(_fx.session.hero_state.xp > xp, "a kill's worth of XP")
	var found := false
	for line: String in HuntFixture.log_lines(_fx.last_batch()):
		found = found or line.begins_with("You discover %s." % region.display_name)
	assert_true(found)
	_fx.wait_rounds(1)
	assert_eq(HuntFixture.announces(_fx.last_batch(), WorldSession.REGION_ID).size(), 0, "once")


func test_a_coin_sack_opens_into_the_purse() -> void:
	_fx = HuntFixture.make()
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var sack := DB.get_def(&"valuable.coin_sack") as ItemDef
	assert_eq(hero.inventory.add(sack, 1), 0, "it fits")
	var uid := 0
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def == sack:
			uid = stack.uid
	var purse := hero.purse
	var gold := BoxFacet.gold_of(sack)
	assert_true(gold > 0)
	assert_true(_fx.submit(UseItemAction.new(uid)).accepted)
	assert_eq(hero.purse, purse + gold, "its gold, found")
	assert_eq(hero.inventory.count_of(sack), 0)
	assert_true(HuntFixture.log_lines(_fx.last_batch()).has("You open the Coin Sack: +%d gold." % gold))


func test_the_session_answers_the_recall_scroll() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	assert_true(session.recall_destinations().has(session.world.camp_cell), "the Hunter's Camp")
	_fx.clear_creatures(40)
	assert_eq(session.recall_refusal(), "", "no enemy watching")
	var rat := _fx.spawn(&"enemy.giant_rat", _fx.free_cell_near(_fx.hero().cell, 2))
	rat.brain.alert_to(_fx.hero().cell, _fx.hero())
	session.update_fov()
	assert_eq(session.recall_refusal(), WorldSession.RECALL_WATCHED_REASON)


func test_the_hunts_piles_are_loot_piles() -> void:
	_fx = HuntFixture.make()
	assert_eq(_fx.session.pile_template().id, &"pile.loot")
	assert_eq(_fx.session.floor_count(), 1)


func test_dispose_breaks_the_hunt() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	session.dispose()
	assert_null(session.registry)
	assert_null(session.director)
	session.dispose()
	_fx.session = null
