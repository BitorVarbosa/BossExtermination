extends TestCase
## WorldSession (BE phase B7a; GDD §18.3 "WorldSession", §3): the hunt from its creation to each ending, the opening,
## the adoption of the island, the modules' wiring, the free commands, the trade session's close, the injected rolls,
## determinism (same inputs, same hunt) and the Run Summary. Real content on the real island (HuntFixture).

var _fx: HuntFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_creation_reads_the_selection_and_builds_nothing() -> void:
	_fx = HuntFixture.make(HuntFixture.SEED, false)
	var session := _fx.session
	assert_not_null(session)
	assert_eq(session.character.id, &"character.warden")
	assert_eq(session.boss_def.id, &"boss.morvath")
	assert_eq(session.mode, Enums.Mode.STANDARD)
	assert_null(session.world, "nothing is built before start()")
	assert_null(session.current_floor)
	assert_true(session.is_hunt())
	assert_ne(session.game, DB.config, "a run-local copy of the root")
	assert_eq(session.game.levels.id, LevelRules.ID_BE, "the hunt plays BE's level rules")
	assert_eq(DB.config.levels.id, LevelRules.ID, "the shared root keeps DD's")


func test_create_without_a_root_is_refused() -> void:
	expect_errors(1)
	assert_null(WorldSession.create(HuntFixture.selection(), DB.get_def, null))


func test_the_dev_selection_is_morvath_and_the_warden_on_standard() -> void:
	var picked := App.dev_selection()
	assert_eq(picked.run_seed, 12345)
	assert_eq(picked.boss_id, &"boss.morvath")
	assert_eq(picked.character_id, &"character.warden")
	assert_eq(picked.mode, Enums.Mode.STANDARD)
	assert_true(picked.auto_assign)
	assert_false(picked.gamble)
	assert_eq(picked.config_id, DB.config.default_run.id, "DD's dungeon scene still reads its fields")
	assert_eq(RunSelection.seed_text(0x7F3A92C1), "7F3A-92C1")


func test_start_adopts_the_island_and_opens_the_hunt() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	var world := session.world
	assert_not_null(world)
	assert_true(world.valid)
	assert_eq(session.current_floor, world.map)
	assert_eq(session.registry, world.registry)
	assert_eq(session.run_seed, world.run_seed)
	assert_eq(session.seeds.run_seed, world.run_seed, "the streams follow the seed the island was built with")
	var hero := _fx.hero()
	assert_not_null(hero)
	assert_eq(hero.cell, world.hero_start)
	assert_eq(hero.faction, Enums.Faction.PLAYER)
	assert_eq(session.hero_state.level, 1)
	assert_true(session.hero_state.auto_allocate)
	var scheduled := 0
	for e: Entity in session.registry.live():
		if e.brain != null:
			assert_true(session.turns.scheduler.has(e), "every turn taker is scheduled: %s" % e.display_name())
			scheduled += 1
	assert_true(scheduled > 50, "the island's creatures: %d" % scheduled)
	assert_not_null(session.boss_spawn.boss(), "Morvath stands in his lair")
	assert_eq(session.structures.total(), 3)
	for id: int in session.structures.ids():
		assert_true(session.turns.scheduler.has(session.registry.get_entity(id)), "a structure takes turns")
	assert_not_null(session.hunt)
	assert_eq(session.hunt.quests.states.size(), 6)
	assert_eq(session.stage(), 1)
	assert_eq(session.clock.max_turns, 1200)
	assert_eq(session.turns_spent(), 0)
	assert_true(session.current_floor.is_visible(hero.cell), "the first field of view")
	# BE phase E1 (GDD §3, §6.6): the Standard hunt XP rate rose from ×0.8 to ×1.1 to put the hero on §19.12's curve.
	assert_near(session.experience.multiplier, 1.1, 0.0001, "the Standard hunt XP rate")


func test_the_opening_batch() -> void:
	_fx = HuntFixture.make()
	var batch := _fx.opening
	assert_eq(batch.round_index, 0)
	var banners := HuntFixture.announces(batch, CorruptionClock.HUNT_BEGINS_ID)
	assert_eq(banners.size(), 1)
	assert_eq(banners[0].text, "THE HUNT BEGINS\nMorvath, the Lich King\n1,200 turns before the world is lost")
	assert_eq(banners[0].int_value, 0, "no Expert, no Gamble chip")
	var lines := HuntFixture.log_lines(batch)
	assert_true(lines.has("You reach the Hunter's Camp. Beyond the Heartland, Morvath, the Lich King, raises his dead."
			+ " 1,200 turns remain."), "the arrival line: %s" % [lines])
	var spawned := false
	for ev: VisualEvent in batch.flattened():
		if ev.kind == Enums.VisualKind.SPAWN and ev.entity_id == _fx.hero().id:
			spawned = true
		assert_true(ev.seen, "the opening is seen: %s" % ev)
	assert_true(spawned, "the hero's SPAWN")


func test_chests_hold_the_rolled_contents() -> void:
	_fx = HuntFixture.make()
	var chests := 0
	for site: PlacedSite in _fx.session.world.sites_of(Enums.SiteKind.CHEST):
		var chest := _fx.session.registry.get_entity(site.entity_id)
		if chest == null:
			continue
		chests += 1
		var gear := 0
		var gold := 0
		for stack: ItemStack in chest.loot:
			if stack.def.is_currency:
				gold += stack.count
			elif stack.def.equippable() != null:
				gear += 1
				assert_true(String(stack.def.id).begins_with("gear."), "BE gear: %s" % stack.def.id)
		assert_eq(gear, 1, "a chest holds one piece of gear")
		assert_eq(gold, CreatureDrops.gold_for(chest.level, 1.0), "and a Standard kill's gold at its item level")
	assert_true(chests >= 20, "the island's chests: %d" % chests)


func test_a_rounds_basic_flow() -> void:
	_fx = HuntFixture.make()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(_fx.session.turns_spent(), 1)
	assert_eq(_fx.batches.size(), 1)
	assert_eq(_fx.last_batch().round_index, 0)
	assert_eq(_fx.session.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)
