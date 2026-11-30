extends TestCase
## RunSession creation and start (M10 run; ARCHITECTURE §7.1, §16): the services, the working copy, the opening batch,
## the player built from the profile by PlayerBuilder (DECISIONS S2, C5, C6 of README), the stash built from the
## shared records, the central HP, MANA and CONDITIONS feedback, and dispose().

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_start_builds_floor_zero_and_the_player() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	assert_not_null(run.player, "the player exists")
	assert_not_null(run.current_floor, "floor 0 exists")
	assert_eq(run.floor_index, 0)
	assert_true(run.player.is_alive())
	assert_eq(run.player.faction, Enums.Faction.PLAYER)
	assert_eq(run.player.cell, run.current_floor.spawn, "the player stands on the spawn")
	assert_true(run.current_floor.occupancy.has(run.player), "the player is on the floor")
	assert_eq(run.registry.get_entity(run.player.id), run.player, "the player is registered")
	assert_eq(run.player.body, DB.config.find_body(&"body.human_m"), "the profile's body")
	assert_eq(run.tracker.floors_reached, 1)
	assert_eq(run.turns.round_index, 0)
	assert_eq(run.turns.phase, Enums.TurnPhase.AWAITING_PLAYER)
	assert_false(run.ended)


func test_the_opening_batch_spawns_everything_once() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var batch := _fx.opening
	assert_not_null(batch)
	var spawned := {}
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.SPAWN):
		assert_false(spawned.has(ev.entity_id), "one SPAWN per entity (#%d)" % ev.entity_id)
		spawned[ev.entity_id] = ev.to
	for e: Entity in run.registry.live():
		assert_true(spawned.has(e.id), "%s has its SPAWN" % e.display_name())
		assert_eq(spawned.get(e.id), e.cell, "%s spawns on its cell" % e.display_name())
	assert_eq(batch.turn_count(), 0, "the opening batch has no turns")
	assert_eq(batch.floor_index, 0)
	assert_false(batch.floor_changed)
	for kind: Enums.VisualKind in [Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS]:
		var kind_name: String = Enums.VisualKind.keys()[kind]
		assert_eq(RunFixture.events_of(batch, kind).size(), 0, "the build records no %s" % kind_name)
	var lines := RunFixture.log_lines(batch)
	assert_eq(lines[lines.size() - 1], "You enter Basic Ruins, floor 1 of 2.")


func test_the_field_of_view_is_computed_at_start() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	assert_true(run.current_floor.is_visible(run.player.cell), "the player sees its own cell")
	assert_true(run.current_floor.is_explored(run.player.cell))
	assert_true(run.player.seen, "Entity.seen is set by apply_view")
	var stash_chest := _fx.interactable(Enums.InteractKind.STASH)
	assert_not_null(stash_chest, "floor 0 has the stash chest")
	assert_true(stash_chest.seen, "the stash chest beside the spawn is seen at once")
	var visible_count := 0
	for y in run.current_floor.height:
		for x in run.current_floor.width:
			if run.current_floor.is_visible(Vector2i(x, y)):
				visible_count += 1
				assert_true(run.current_floor.is_explored(Vector2i(x, y)), "visible cells are explored")
	assert_true(visible_count > 1, "more than the player's cell is visible")


func test_the_player_wears_the_starting_kit() -> void:
	_fx = RunFixture.make()
	var hero := _fx.run.player
	assert_eq(_item_id(hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)), &"item.sword")
	assert_eq(_item_id(hero.equipment.item_in(Enums.EquipSlot.LEFT_HAND)), &"item.firestaff")
	assert_eq(_item_id(hero.equipment.item_in(Enums.EquipSlot.CHEST)), &"item.armor")
	var bag_ids: Array[StringName] = []
	for stack: ItemStack in hero.inventory.stacks():
		bag_ids.append(stack.def.id)
	assert_eq(bag_ids, [&"item.healthpotion", &"item.scrollfireball", &"item.wandfireball", &"item.bookheal",
		&"item.respec"] as Array[StringName], "the five bag stacks, nothing equipped twice (the coin: treasury)")
	assert_eq(hero.inventory.capacity, DB.config.limits.bag_slots)
	assert_true(hero.skills.knows(DB.skill(&"skill.guard")), "Guard is learned")
	assert_true(hero.skills.is_available(DB.skill(&"skill.fireball")), "the staff grants Fireball")
	assert_eq(hero.skills.basic_attack(), DB.skill(&"skill.swordbasic"), "the sword's basic attack")
	assert_eq(hero.skills.default_basic, DB.config.loadout.default_basic, "Fists stays the default basic")
	assert_eq(hero.passives.granted().size(), 1, "the staff's Gold Fire Ward")
	assert_near(hero.stats.hp.current, hero.stats.hp.maximum(), 0.0001, "full HP")
	assert_near(hero.stats.mana.current, hero.stats.mana.maximum(), 0.0001, "full mana")
	assert_true(_fx.run.profile.unknown.is_empty(), "nothing set aside")


func test_allocated_attributes_add_to_the_base_stats() -> void:
	var profile := RunFixture.kit_profile()
	profile.strength = 2
	profile.dexterity = 1
	profile.intellect = 3
	_fx = RunFixture.make(RunFixture.SEED, profile)
	var stats := _fx.run.player.stats
	var game := DB.config
	assert_near(stats.stat(game.stat_strength).base_value, 8.0, 0.0001, "5 + the Human's 1 + 2")
	assert_near(stats.stat(game.stat_dexterity).base_value, 7.0, 0.0001, "5 + 1 + 1")
	assert_near(stats.stat(game.stat_intellect).base_value, 9.0, 0.0001, "5 + 1 + 3")
	assert_near(stats.value(game.stat_intellect), 12.0, 0.0001, "the staff's +3 Intellect on top")


func test_unknown_ids_are_kept_in_the_profile() -> void:
	var profile := RunFixture.kit_profile()
	profile.bag.append({"slot": 20, "item": "it.removed_item", "count": 2})
	profile.equipment.append({"slot": "head", "item": "it.removed_helm"})
	profile.known_skills.append("skill.removed")
	_fx = RunFixture.make(RunFixture.SEED, profile)
	var unknown := _fx.run.profile.unknown
	assert_eq(unknown.size(), 3, "three records set aside")
	assert_true(unknown.has({"list": "bag", "record": {"slot": 20, "item": "it.removed_item", "count": 2}}))
	assert_true(unknown.has({"list": "equipment", "record": {"slot": "head", "item": "it.removed_helm"}}))
	assert_true(unknown.has({"list": "known_skills", "record": "skill.removed"}))
	assert_false(_fx.run.profile.known_skills.has("skill.removed"), "the known skills keep resolvable ids only")
	assert_true(_fx.run.profile.known_skills.has("skill.guard"))
	assert_true(_fx.stored.unknown.is_empty() and _fx.stored.known_skills.has("skill.removed"),
		"the stored profile is untouched")
	# A first-visit leave writes them back unchanged.
	_fx.teleport_player(_fx.run.current_floor.exit)
	assert_eq(_fx.run.request_leave(), "")
	assert_true(_fx.run.confirm_leave().ok)
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.unknown.size(), 3, "the commit keeps the unknown records")
	assert_false(committed.known_skills.has("skill.removed"))


func test_equipment_is_restored_without_a_bag_round_trip() -> void:
	var profile := RunFixture.kit_profile()
	profile.bag.clear()
	for slot in DB.config.limits.bag_slots:
		profile.bag.append({"slot": slot, "item": "it.dagger", "count": 1})
	_fx = RunFixture.make(RunFixture.SEED, profile)
	var hero := _fx.run.player
	assert_eq(hero.inventory.used_slots(), DB.config.limits.bag_slots, "every dagger is in the bag")
	assert_eq(hero.inventory.count_of(DB.item(&"it.dagger")), DB.config.limits.bag_slots, "no dagger was consumed")
	assert_eq(_item_id(hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)), &"item.sword", "equipped as saved")
	assert_eq(_item_id(hero.equipment.item_in(Enums.EquipSlot.CHEST)), &"item.armor")
	assert_true(_fx.run.profile.unknown.is_empty(), "nothing lost or set aside")


func test_gear_that_cannot_be_worn_goes_to_the_bag_or_is_kept() -> void:
	var profile := RunFixture.kit_profile()
	profile.equipment.append({"slot": "head", "item": "it.ringhp"})
	_fx = RunFixture.make(RunFixture.SEED, profile)
	assert_eq(_fx.run.player.inventory.count_of(DB.item(&"it.ringhp")), 1, "a ring saved on the head goes to the bag")
	_fx.dispose()
	var full := RunFixture.kit_profile()
	full.bag.clear()
	for slot in DB.config.limits.bag_slots:
		full.bag.append({"slot": slot, "item": "it.dagger", "count": 1})
	full.equipment.append({"slot": "head", "item": "it.ringhp"})
	_fx = RunFixture.make(RunFixture.SEED, full)
	assert_eq(_fx.run.player.inventory.count_of(DB.item(&"it.ringhp")), 0, "no room in the bag")
	assert_true(_fx.run.profile.unknown.has({"list": "equipment", "record": {"slot": "head", "item": "it.ringhp"}}),
		"the record is kept, never destroyed (G21)")


func test_the_stash_is_built_from_the_records() -> void:
	var records := [{"slot": 0, "item": "item.gold", "count": 12}, {"slot": 3, "item": "it.removed", "count": 1},
		{"slot": 7, "item": "it.dagger", "count": 1}]
	_fx = RunFixture.make(RunFixture.SEED, null, records)
	var stash := _fx.run.stash
	assert_eq(stash.capacity, DB.config.limits.stash_slots)
	assert_eq(stash.stack_at(0).def.id, &"item.gold")
	assert_eq(stash.stack_at(0).count, 12)
	assert_eq(stash.stack_at(7).def.id, &"it.dagger")
	assert_null(stash.stack_at(3), "an unknown id is not placed")
	var commit := _fx.run.stash_commit_records()
	assert_true(commit.has({"slot": 3, "item": "it.removed", "count": 1}), "but written back with a commit (S1)")
	assert_eq(commit.size(), 3)


func test_create_resolves_the_selection() -> void:
	_fx = RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, false)
	assert_eq(_fx.run.dungeon_id, "dungeon.basicruins#12345")
	assert_near(_fx.run.experience.multiplier, 1.0)
	assert_eq(_fx.run.config, DB.config.default_run)
	assert_eq(_fx.run.stored_profile_name, RunFixture.PROFILE_NAME)
	_fx.run.profile.level = 9
	assert_eq(_fx.stored.level, 1, "the run plays a deep copy")
	_fx.dispose()
	_fx = RunFixture.make(20261023, null, [], Enums.DungeonKind.DAILY, true, false)
	assert_eq(_fx.run.dungeon_id, "dungeon.basicruins#20261023")
	assert_near(_fx.run.experience.multiplier, 10.0, 0.0001, "online daily x10")
	_fx.dispose()
	_fx = RunFixture.make(20261023, null, [], Enums.DungeonKind.DAILY, false, false)
	assert_eq(_fx.run.dungeon_id, "dungeon.basicruins#20261023@offline", "an offline daily has its own id (S6)")
	assert_near(_fx.run.experience.multiplier, 1.0, 0.0001, "offline daily x1")


func test_an_unknown_dungeon_plays_the_default_run() -> void:
	var selection := RunSelection.make("Tester", &"dungeon.nowhere", 7, Enums.DungeonKind.RANDOM)
	var run := RunSession.create(DB.config, selection, RunFixture.kit_profile(), [])
	assert_eq(run.config, DB.config.default_run)
	run.dispose()


func test_create_without_content_is_refused() -> void:
	expect_errors(1)
	assert_null(RunSession.create(null, RunSelection.new(), PlayerProfile.new(), []))


func test_start_twice_is_refused() -> void:
	_fx = RunFixture.make()
	expect_errors(1)
	var again := _fx.run.start()
	assert_true(again.is_empty(), "a second start builds nothing")
	assert_eq(_fx.run.floor_index, 0)


func test_submit_before_start_is_rejected() -> void:
	_fx = RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, false)
	var result := _fx.run.submit(WaitAction.new())
	assert_false(result.accepted)
	assert_eq(result.reason, TurnSystem.UNABLE_REASON)


func test_the_central_feedback_records_hp_mana_and_conditions() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(7, 7, Vector2i(3, 3))
	var hero := _fx.run.player
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 5))
	_fx.run.recorder.take_batch()
	_fx.run.damage.apply(DamageRequest.make(goblin.id, hero.id, 3.0, DB.config.element_physical))
	hero.stats.mana.try_spend(2.0)
	hero.conditions.apply(DB.get_def(&"cond.poisoned") as ConditionDef, 1, goblin.id)
	var batch := _fx.run.recorder.take_batch()
	var hp_events := RunFixture.events_of(batch, Enums.VisualKind.HP)
	assert_eq(hp_events.size(), 1, "one HP event for one change")
	assert_eq(hp_events[0].entity_id, hero.id)
	assert_near(hp_events[0].amount, hero.stats.hp.current)
	assert_eq(hp_events[0].int_value, Num.round_to_int(hero.stats.hp.maximum()))
	var mana_events := RunFixture.events_of(batch, Enums.VisualKind.MANA)
	assert_eq(mana_events.size(), 1)
	assert_near(mana_events[0].amount, hero.stats.mana.current)
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.CONDITIONS).size(), 1)
	# A despawned entity is no longer followed (its pools change after it left, nothing is recorded).
	var pool := goblin.stats.hp
	_fx.run.factory.despawn(goblin)
	_fx.run.recorder.take_batch()
	pool.damage(1.0)
	assert_eq(RunFixture.events_of(_fx.run.recorder.take_batch(), Enums.VisualKind.HP).size(), 0)


func test_hp_events_nest_inside_the_cast_that_changed_them() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(7, 7, Vector2i(3, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	_fx.run.update_fov()
	var basic := _fx.run.player.skills.basic_attack()
	assert_true(_fx.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin))).accepted)
	var lunge: VisualEvent = null
	for ev: VisualEvent in _fx.last_batch().turn_events(0):
		if ev.kind == Enums.VisualKind.LUNGE:
			lunge = ev
	assert_not_null(lunge, "the sword strike lunges")
	var nested_hp := false
	for ev: VisualEvent in lunge.impacts:
		if ev.kind == Enums.VisualKind.HP and ev.entity_id == goblin.id:
			nested_hp = true
	assert_true(nested_hp, "the goblin's HP event plays at the lunge's impact")


func test_dispose_breaks_the_graph() -> void:
	_fx = RunFixture.make()
	var hero := _fx.run.player
	var run := _fx.run
	_fx.dispose()
	_fx = null
	assert_null(run.player)
	assert_null(run.registry)
	assert_null(run.turns)
	assert_null(hero.stats, "the player was disposed")
	run.dispose()


func test_a_disposed_run_is_freed_even_when_a_service_was_kept() -> void:
	_fx = RunFixture.make()
	_fx.wait_rounds(3)
	var run_ref: WeakRef = weakref(_fx.run)
	var hero_ref: WeakRef = weakref(_fx.run.player)
	# The presentation may keep a service (the HUD reads the queries, the sheet the damage previews): each holds the
	# run, so before the review a kept service kept the whole run alive after dispose().
	var kept_damage := _fx.run.damage
	var kept_queries := _fx.run.queries
	var kept_turns := _fx.run.turns
	_fx.dispose()
	_fx = null
	assert_null(run_ref.get_ref(), "nothing keeps the run alive after dispose (M6's request)")
	assert_null(hero_ref.get_ref(), "nor the player")
	assert_null(kept_queries.bump_action(Vector2i.ZERO), "a disposed RunQueries answers like one without a player")
	assert_eq(kept_turns.gate_reason(), TurnSystem.UNABLE_REASON, "a disposed turn system refuses every submit")
	assert_eq(kept_damage.pending(), 0)


static func _item_id(def: ItemDef) -> StringName:
	return def.id if def != null else &""
