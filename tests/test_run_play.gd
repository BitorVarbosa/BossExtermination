extends TestCase
## Playing through real actions (M10 run): walking explores the floor and marks what the player sees (RunBot's frontier
## never stops at a known blocker), a fight is won
## through bump attacks and its drop is picked up by walking onto it, and the bag's items are used, equipped, taken
## off and dropped through their actions, each costing one round (DECISIONS G20, G22, G25).

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_walking_explores_the_floor() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var dfloor := run.current_floor
	var explored_before := _count(dfloor.explored)
	var steps := 0
	for i in 12:
		var frontier := RunBot.frontier_cell(run)
		if frontier == RunBot.NO_CELL:
			break
		var path := run.queries.travel_path(frontier)
		if path.is_empty() or run.queries.bump_hint(path[0]) != RunQueries.HINT_MOVE:
			break
		var from := run.player.cell
		assert_true(_fx.submit(MoveAction.new(path[0])).accepted)
		steps += 1
		var move := _fx.last_batch().turn_events(0)[0]
		assert_eq(move.kind, Enums.VisualKind.MOVE)
		assert_eq(move.from, from)
		assert_eq(move.to, path[0])
		assert_true(dfloor.is_visible(run.player.cell), "the view follows the player")
	assert_true(steps > 0, "the player walked")
	assert_true(_count(dfloor.explored) > explored_before, "walking explores")
	for e: Entity in run.registry.live():
		if dfloor.is_visible(e.cell):
			assert_true(e.seen, "%s in view is seen" % e.display_name())


func test_the_frontier_is_never_a_cell_the_player_cannot_stand_on() -> void:
	# Wave-4 integration (autoplay, seed 12749): a pillar in the only gap to an unexplored room is no frontier: the bot
	# walked up to it and waited there for the rest of the run (371 waits in 400 rounds).
	_fx = RunFixture.make()
	var rows: Array[String] = ["##########", "#...#....#", "#........#", "#...#....#", "##########"]
	var dfloor := _fx.arena(rows, Vector2i(1, 2))
	var pillar := _fx.spawn(&"prop.pillar", Vector2i(4, 2))
	dfloor.explored.fill(0)
	_fx.run.update_fov()
	assert_true(pillar.seen, "the pillar is in view")
	assert_false(dfloor.is_explored(Vector2i(5, 2)), "the room behind it is not")
	assert_true(RunBot.known_fixed_blocker(_fx.run, pillar.cell))
	assert_eq(RunBot.frontier_cell(_fx.run), RunBot.NO_CELL, "nothing the player can reach borders the unknown")


func test_the_bot_goes_around_a_pillar_to_explore() -> void:
	# The pillar is the nearest cell bordering the unknown room; the long way round through the corridor is open.
	_fx = RunFixture.make()
	var rows: Array[String] = ["##########", "#...#....#", "#........#", "#...#....#", "#.####...#", "#........#",
			"##########"]
	var dfloor := _fx.arena(rows, Vector2i(3, 2))
	_fx.spawn(&"prop.pillar", Vector2i(4, 2))
	dfloor.explored.fill(0)
	_fx.run.update_fov()
	var behind := Vector2i(5, 2)
	assert_false(dfloor.is_explored(behind), "the room behind the pillar is unexplored")
	assert_ne(RunBot.frontier_cell(_fx.run), Vector2i(4, 2), "the pillar is no frontier")
	var rounds := 0
	while not dfloor.is_explored(behind) and rounds < 40:
		var action := RunBot.next_action(_fx.run)
		assert_false(action is WaitAction, "round %d: the bot never waits while a frontier is open" % rounds)
		if action is WaitAction or not _fx.submit(action).accepted:
			break
		rounds += 1
	assert_true(dfloor.is_explored(behind), "the room behind the pillar is explored the long way round")


func test_an_entity_is_seen_once_it_comes_into_view() -> void:
	_fx = RunFixture.make()
	var rows: Array[String] = ["##########", "#....#...#", "#........#", "#....#...#", "##########"]
	_fx.arena(rows, Vector2i(2, 2))
	var lurker := _fx.spawn(&"enemy.goblin", Vector2i(7, 1))
	_fx.run.update_fov()
	assert_false(lurker.seen, "behind the wall")
	_fx.run.current_floor.occupancy.move(_fx.run.player, Vector2i(6, 2))
	_fx.run.update_fov()
	assert_true(lurker.seen)
	_fx.run.current_floor.occupancy.move(_fx.run.player, Vector2i(2, 2))
	_fx.run.update_fov()
	assert_true(lurker.seen, "seen stays set out of view")
	assert_false(_fx.run.current_floor.is_visible(lurker.cell))


func test_a_fight_is_won_by_bumping_and_its_drop_picked_up() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var run := _fx.run
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 2))
	run.update_fov()
	# DECISIONS LV5 (milestone 22 step 1): it drops its level's gold.
	var gold := MonsterLevels.gold_of(run, goblin)
	var rounds := 0
	while goblin.is_alive() and rounds < 10 and run.player.is_alive():
		var bump := run.queries.bump_action(goblin.cell)
		assert_true(bump is UseSkillAction, "bumping the goblin attacks it")
		assert_true(_fx.submit(bump).accepted)
		rounds += 1
	assert_false(goblin.is_alive(), "the goblin died within %d rounds" % rounds)
	assert_true(run.player.is_alive())
	assert_eq(run.tracker.kills, 1)
	var pile := run.current_floor.occupancy.pile_at(goblin.cell)
	assert_not_null(pile, "its gold lies on its cell (it leaves a corpse, which never blocks)")
	var before := run.player.purse
	assert_eq(run.queries.bump_hint(goblin.cell), RunQueries.HINT_MOVE, "the corpse does not block")
	assert_true(_fx.submit(MoveAction.new(goblin.cell)).accepted)
	assert_eq(run.player.purse, before + gold, "auto-pickup (G22), into the purse (GU2)")
	assert_true(RunFixture.log_lines(_fx.last_batch()).has("You pick up: %s." % ItemPiles.entry_text(
			DB.config.gold_item, gold)))
	assert_null(run.current_floor.occupancy.pile_at(goblin.cell), "the emptied pile is gone")


func test_bag_items_are_used_through_their_actions() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var run := _fx.run
	var hero := run.player
	hero.stats.hp.damage(12.0)
	var potion := _fx.bag_stack(&"item.healthpotion")
	assert_true(_fx.submit(UseItemAction.new(potion.uid)).accepted)
	assert_near(hero.stats.hp.current, hero.stats.hp.maximum(), 0.0001, "the potion healed the 12 missing")
	assert_null(_fx.bag_stack(&"item.healthpotion"), "and was used up (G25)")
	assert_eq(run.turns.round_index, 1, "one round")
	var book := _fx.bag_stack(&"item.bookheal")
	assert_true(_fx.submit(UseItemAction.new(book.uid)).accepted)
	assert_true(hero.skills.knows(DB.skill(&"skill.heal")), "the book teaches Heal")
	hero.inventory.add(DB.item(&"it.dagger"), 1)
	var dagger := _fx.bag_stack(&"it.dagger")
	assert_true(_fx.submit(EquipAction.new(dagger.uid)).accepted)
	assert_eq(hero.skills.basic_attack(), DB.skill(&"skill.daggerbasic"), "the dagger's Stab")
	assert_not_null(_fx.bag_stack(&"item.sword"), "the sword went back to the bag")
	assert_true(_fx.submit(UnequipAction.new(Enums.EquipSlot.RIGHT_HAND)).accepted)
	assert_eq(hero.skills.basic_attack(), DB.config.loadout.default_basic, "Fists")
	var scroll := _fx.bag_stack(&"item.scrollfireball")
	assert_true(_fx.submit(DropAction.new(scroll.uid, 1)).accepted)
	assert_not_null(run.current_floor.occupancy.pile_at(hero.cell), "the scroll lies at the player's feet")
	assert_eq(run.turns.round_index, 5, "every use cost one round (G20)")
	PlayerBuilder.sync_to_profile(hero, run.profile)
	assert_true(run.profile.known_skills.has("skill.heal"), "the learned skill reaches the profile on a sync")


func test_every_cast_but_a_basic_attack_is_marked_for_the_replay() -> void:
	# Review addition: the CAST event (UI_DESIGN 8.2's cast pulse, self cast and blast burst) opens every non-basic
	# cast, before its cost and its effects; a basic attack's LUNGE is its own beat.
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(2, 3))
	var run := _fx.run
	var hero := run.player
	var far := _fx.spawn(&"enemy.goblin", Vector2i(6, 3))
	var near := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	run.update_fov()
	var fireball := DB.skill(&"skill.fireball")
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, far))).accepted)
	var turn := _fx.last_batch().turn_events(0)
	assert_eq(turn[0].kind, Enums.VisualKind.CAST, "the cast comes first")
	assert_eq([turn[0].entity_id, turn[0].from, turn[0].to, turn[0].tag, turn[0].target_id, turn[0].int_value],
		[hero.id, Vector2i(2, 3), Vector2i(6, 3), &"skill.fireball", far.id, 0])
	assert_eq(turn[0].color, fireball.cast_color)
	assert_eq(turn[1].kind, Enums.VisualKind.MANA, "then its cost")
	assert_eq(turn[2].kind, Enums.VisualKind.PROJECTILE, "then its motion")
	var guard := DB.skill(&"skill.guard")
	assert_true(_fx.submit(UseSkillAction.new(guard, null)).accepted)
	var self_cast := _fx.last_batch().turn_events(0)[0]
	assert_eq([self_cast.kind, self_cast.to, self_cast.tag, self_cast.target_id],
		[Enums.VisualKind.CAST, hero.cell, &"skill.guard", 0], "a self cast aims at the caster")
	hero.inventory.add_stack(ItemStack.new(DB.item(&"item.scrollfireball"), 1))
	# BE phase A3: the stack the bag holds (the kit's scroll takes the new one in). With DD's sneak attack (×2) the first
	# Fireball killed the Goblin, so this branch did not run there: its stale uid and its event order went unnoticed.
	var use := UseItemAction.new(_fx.bag_stack(&"item.scrollfireball").uid, CastPlan.at_entity(fireball, far))
	if far.is_alive():
		assert_true(_fx.submit(use).accepted, use.validate(run, hero))
		# The item's use line comes first (UseItemAction), then its CAST.
		var item_cast: VisualEvent = null
		for ev: VisualEvent in _fx.last_batch().turn_events(0):
			if ev.kind == Enums.VisualKind.CAST:
				item_cast = ev
				break
		assert_not_null(item_cast, "the item cast records a CAST")
		if item_cast != null:
			assert_eq(item_cast.int_value, 1, "an item cast is marked")
	assert_true(_fx.submit(run.queries.bump_action(near.cell)).accepted)
	for ev: VisualEvent in _fx.last_batch().turn_events(0):
		assert_ne(ev.kind, Enums.VisualKind.CAST, "a basic attack records no CAST")


func test_the_profile_write_back() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	hero.inventory.add(DB.item(&"it.ringhp"), 1)
	hero.skills.learn(DB.skill(&"skill.heal"))
	run.profile.prefs = {"hotbar": [{"kind": "skill", "id": "skill.guard"}]}
	PlayerBuilder.sync_to_profile(hero, run.profile)
	assert_eq(run.profile.bag, hero.inventory.to_records())
	assert_eq(run.profile.equipment, hero.equipment.to_records())
	assert_eq(run.profile.known_skills, ["skill.guard", "skill.heal"] as Array[String], "learn order")
	assert_eq(run.profile.prefs, {"hotbar": [{"kind": "skill", "id": "skill.guard"}]}, "prefs untouched")
	PlayerBuilder.sync_to_profile(null, run.profile)
	PlayerBuilder.sync_to_profile(hero, null)


func test_grant_starting_kit_delegates_to_the_starting_kit() -> void:
	var profile := PlayerProfile.create("Kit", "body.human_f", false, "2026-10-23")
	PlayerBuilder.grant_starting_kit(profile, DB.config)
	var expected := PlayerProfile.create("Kit", "body.human_f", false, "2026-10-23")
	StartingKit.grant(expected, DB.config)
	assert_eq(profile.to_dict(), expected.to_dict())
	assert_eq(profile.equipment.size(), 3)


func test_the_body_falls_back_to_the_first_body() -> void:
	assert_eq(PlayerBuilder.body_for(DB.config, "body.human_f"), DB.config.find_body(&"body.human_f"))
	assert_eq(PlayerBuilder.body_for(DB.config, "body.unknown"), DB.config.bodies[0])
	assert_eq(PlayerBuilder.body_for(DB.config, ""), DB.config.bodies[0])
	assert_null(PlayerBuilder.body_for(null, "body.human_f"))


static func _count(mask: PackedByteArray) -> int:
	var total := 0
	for value: int in mask:
		if value != 0:
			total += 1
	return total
