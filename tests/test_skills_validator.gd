extends TestCase
## CastValidator (ARCHITECTURE §7.6; DECISIONS G4, G11, G12, G13, G14, G16, G18; skills spec §8.2 items 4-11): every
## refusal and its player-facing wording (UI_DESIGN 6.12), the rule order, item casts, the pre-targeting check, the
## per-step check the targeting preview uses, the effects' own checks, and purity (no RNG draw, nothing recorded).

var _world: SkillsWorld


func before_each() -> void:
	_world = SkillsWorld.create()


func after_each() -> void:
	_world.dispose()
	_world = null


func _validate(caster: Entity, skill: SkillDef, aim: Vector2i, from_item: bool = false) -> String:
	return CastValidator.validate(_world.run, caster, CastPlan.single(skill, aim), from_item)


func _fireball() -> SkillDef:
	return SkillsWorld.blast("Fireball", 8.0, _world.fire, 1, 6)


func test_check_ready_reasons() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 3.0)
	var fireball := _fireball()
	fireball.mana_cost = 5
	fireball.cooldown_turns = 2
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "Fireball is not available.")
	player.skills.add_available(fireball)
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "Not enough mana: Fireball needs 5, you have 3.")
	player.stats.mana.max_value = 10.0
	player.stats.mana.current = 5.0
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "", "exactly enough mana passes")
	_world.set_round(4)
	player.skills.start_cooldown(fireball, 4)
	_world.set_round(5)
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "Fireball is cooling down: 2 more turns.")
	_world.set_round(6)
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "Fireball is cooling down: 1 more turn.")
	_world.set_round(7)
	assert_eq(CastValidator.check_ready(_world.run, player, fireball), "", "ready on 4 + 2 + 1")


func test_unavailable_names_the_bag_item_that_grants_the_skill() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var fireball := _fireball()
	var staff := ItemDef.new()
	staff.id = &"item.test.staff"
	staff.display_name = "Fire Staff"
	var equip := EquippableFacet.new()
	equip.granted_skills.append(fireball)
	staff.facets.append(equip)
	player.inventory = Inventory.new()
	player.inventory.slots.append(ItemStack.new(staff, 1))
	assert_eq(CastValidator.check_ready(_world.run, player, fireball),
		"Fireball is not available: equip the Fire Staff.")


func test_the_basic_attack_is_always_available() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	player.skills.set_basic_override(sword)
	_world.add_monster("Goblin", Vector2i(3, 2))
	assert_eq(_validate(player, sword, Vector2i(3, 2)), "", "the weapon's basic is never in available()")


func test_cooldown_is_reported_before_range() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var fireball := _fireball()
	fireball.cooldown_turns = 3
	player.skills.add_available(fireball)
	player.skills.start_cooldown(fireball, 0)
	assert_eq(_validate(player, fireball, Vector2i(7, 7)), "Fireball is cooling down: 4 more turns.",
		"the readiness rules come first")


func test_range_is_chebyshev_from_the_caster() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var fireball := _fireball()
	fireball.targeting.max_range = 3
	fireball.targeting.requires_los = false
	player.skills.add_available(fireball)
	assert_eq(_validate(player, fireball, Vector2i(4, 4)), "", "(3, 3) away with range 3")
	assert_eq(_validate(player, fireball, Vector2i(5, 1)), "Out of range (4, max 3).")
	var wide := SkillsWorld.create(["##########", "#........#", "##########"])
	var hero := wide.add_player(Vector2i(1, 1))
	var long_bolt := SkillsWorld.blast("Fireball", 8.0, wide.fire, 1, 6)
	hero.skills.add_available(long_bolt)
	assert_eq(CastValidator.validate(wide.run, hero, CastPlan.single(long_bolt, Vector2i(8, 1)), false),
		"Out of range (7, max 6).")
	wide.dispose()


func test_line_of_sight_walls_and_sight_blockers() -> void:
	var rows: Array[String] = [
		"#########",
		"#...#...#",
		"#.......#",
		"#########",
	]
	var world := SkillsWorld.create(rows)
	var player := world.add_player(Vector2i(1, 1))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, world.fire)
	player.skills.add_available(bolt)
	world.add_monster("Goblin", Vector2i(7, 1))
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(bolt, Vector2i(7, 1)), false),
		"No line of sight.", "the wall at (4, 1) blocks")
	world.dfloor.occupancy.move(player, Vector2i(1, 2))
	var cyclops := world.add_monster("Cyclops", Vector2i(3, 2))
	cyclops.blocks_sight = true
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(bolt, Vector2i(3, 2)), false), "",
		"a sight blocker can be aimed at")
	world.add_monster("Rat", Vector2i(5, 2))
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(bolt, Vector2i(5, 2)), false),
		"No line of sight.", "but nothing behind it")
	world.dfloor.occupancy.move(player, Vector2i(1, 1))
	var through := SkillsWorld.make_skill("Mind Spike", Enums.TargetMode.ENTITY, 6, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.hit(3.0, world.fire)]))
	player.skills.add_available(through)
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(through, Vector2i(7, 1)), false), "",
		"a step without the rule ignores walls")
	world.dispose()


func test_single_target_steps_need_a_target_and_blasts_do_not() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, _world.fire)
	var fireball := _fireball()
	player.skills.add_available(bolt)
	player.skills.add_available(fireball)
	assert_eq(_validate(player, bolt, Vector2i(5, 5)), "Needs a target.", "an empty cell (G18)")
	assert_eq(_validate(player, fireball, Vector2i(5, 5)), "", "a blast may be aimed at any visible cell")
	var ally := _world.add_combatant("Squire", Enums.Faction.PLAYER, Vector2i(4, 4), 10.0, 0.0)
	assert_eq(_validate(player, bolt, ally.cell), "Needs a target.", "an ally is not a target of an attack")
	_world.add_corpse("Rat", Vector2i(5, 2))
	assert_eq(_validate(player, bolt, Vector2i(5, 2)), "Needs a target.", "a corpse is not either")
	_world.add_monster("Goblin", Vector2i(6, 2))
	assert_eq(_validate(player, bolt, Vector2i(6, 2)), "")


func test_support_steps_need_an_ally() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(4, 2))
	goblin.stats.hp.current = 3.0
	var player := _world.add_player(Vector2i(2, 4))
	var mend := SkillsWorld.make_skill("Mend Ally", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.heal(8.0, false)]))
	priest.skills.add_available(mend)
	assert_eq(_validate(priest, mend, player.cell), "Needs an ally.", "the default rule of a support skill")
	assert_eq(_validate(priest, mend, goblin.cell), "")
	var any := SkillsWorld.make_skill("Mend Anyone", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.heal(8.0, false)]))
	any.targeting.predicate = LivingPredicate.new()
	priest.skills.add_available(any)
	player.stats.hp.current = 20.0
	assert_eq(_validate(priest, any, player.cell), "", "a predicate overrides the faction rule")


func test_melee_reach_never_cuts_corners() -> void:
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	var squeeze := SkillsWorld.create(["#####", "#.#.#", "##..#", "#####"])
	var hero := squeeze.add_player(Vector2i(1, 1))
	hero.skills.set_basic_override(sword)
	squeeze.add_monster("Rat", Vector2i(2, 2))
	assert_eq(CastValidator.validate(squeeze.run, hero, CastPlan.single(sword, Vector2i(2, 2)), false),
		"You can't reach around the corner.", "both side cells are walls (G13)")
	squeeze.dispose()
	var open := SkillsWorld.create()
	var knight := open.add_player(Vector2i(2, 2))
	knight.skills.set_basic_override(sword)
	open.add_monster("Rat", Vector2i(3, 3))
	assert_eq(CastValidator.validate(open.run, knight, CastPlan.single(sword, Vector2i(3, 3)), false), "",
		"an open diagonal is fine")
	open.dispose()


func test_a_half_open_corner_blocks_melee_too() -> void:
	var world := SkillsWorld.create(["#####", "#..##", "##..#", "#####"])
	var player := world.add_player(Vector2i(2, 1))
	var sword := SkillsWorld.melee("Sword Strike", 6.0, world.slashing)
	player.skills.set_basic_override(sword)
	world.add_monster("Rat", Vector2i(3, 2))
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(sword, Vector2i(3, 2)), false),
		"You can't reach around the corner.", "one side cell is a wall")
	world.dispose()


func test_item_casts_skip_availability_mana_and_cooldown() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 0.0)
	var fireball := _fireball()
	fireball.mana_cost = 5
	fireball.cooldown_turns = 2
	player.skills.start_cooldown(fireball, 0)
	assert_eq(_validate(player, fireball, Vector2i(4, 4), true), "", "a scroll needs neither (G11)")
	assert_eq(_validate(player, fireball, Vector2i(4, 4), false), "Fireball is not available.")
	assert_eq(_validate(player, fireball, Vector2i(9, 9), true), "You can't aim there.",
		"the targeting rules still apply")


func test_self_skills_ignore_the_aim_and_need_no_selection() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var rage := SkillsWorld.self_skill("Rage",
		SkillsWorld.chain([SkillsWorld.apply_condition(SkillsWorld.condition("Enraged", 1, false), 1, true)]))
	player.skills.add_available(rage)
	assert_eq(_validate(player, rage, Vector2i(40, 40)), "", "the aim of a SELF step is the caster's cell")
	var bare := CastPlan.new()
	bare.skill = rage
	assert_eq(CastValidator.validate(_world.run, player, bare, false), "", "a SELF step needs no selection")
	var action := UseSkillAction.new(rage, null)
	assert_eq(action.validate(_world.run, player), "", "a plan-less SELF cast")


func test_selection_count_rules() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, _world.fire)
	player.skills.add_available(bolt)
	_world.add_monster("Goblin", Vector2i(4, 2))
	var none := CastPlan.new()
	none.skill = bolt
	assert_eq(CastValidator.validate(_world.run, player, none, false), "Needs a target.",
		"an aimed cast without an aim is refused, never self-centred (G18)")
	var two := CastPlan.single(bolt, Vector2i(4, 2))
	two.selections.append(TargetSelection.make(Vector2i(4, 2)))
	assert_eq(CastValidator.validate(_world.run, player, two, false), "Too many targets.")
	assert_eq(CastValidator.validate(_world.run, player, null, false), "Nothing to cast.")
	assert_eq(CastValidator.validate(_world.run, null, CastPlan.single(bolt, Vector2i(4, 2)), false),
		"Nobody can cast that.")


func test_multi_step_plans_check_every_step_from_the_caster() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var swap := SkillsWorld.make_skill("Swap", Enums.TargetMode.ENTITY, 3, false, SingleCellAoe.new(),
		SkillsWorld.chain([SwapPositionsEffect.new()]))
	swap.targeting.predicate = LivingPredicate.new()
	var second := TargetStep.new()
	second.mode = Enums.TargetMode.ENTITY
	second.max_range = 3
	second.predicate = LivingPredicate.new()
	swap.extra_steps.append(second)
	player.skills.add_available(swap)
	var a := _world.add_monster("Goblin", Vector2i(3, 1))
	var b := _world.add_monster("Rat", Vector2i(1, 4))
	var plan := CastPlan.single(swap, a.cell)
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "Needs a target.", "step 1 has no selection")
	plan.selections.append(TargetSelection.make(b.cell))
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "")
	plan.selections[1] = TargetSelection.make(Vector2i(1, 5))
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "Out of range (4, max 3).",
		"each step is measured from the caster")
	plan.selections[1] = TargetSelection.make(a.cell)
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "Needs two different targets.")


func test_a_picked_target_must_still_be_there() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, _world.fire)
	player.skills.add_available(bolt)
	var goblin := _world.add_monster("Goblin", Vector2i(5, 2))
	var plan := CastPlan.at_entity(bolt, goblin)
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "")
	_world.dfloor.occupancy.move(goblin, Vector2i(5, 4))
	_world.add_monster("Rat", Vector2i(5, 2))
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "The Goblin is out of reach.",
		"another creature in the aimed cell is not the one picked")
	goblin.life = Enums.LifeState.CORPSE
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "Needs a target.")


func test_a_picked_target_that_walked_off_is_out_of_reach() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, _world.fire)
	player.skills.add_available(bolt)
	var goblin := _world.add_monster("Goblin", Vector2i(5, 2))
	var plan := CastPlan.at_entity(bolt, goblin)
	_world.dfloor.occupancy.move(goblin, Vector2i(6, 3))
	assert_eq(CastValidator.validate(_world.run, player, plan, false), "The Goblin is out of reach.",
		"the aimed cell is empty now: the buffered cast names the target that left (UI_DESIGN 6.12)")
	var imp := _world.add_monster("Imp", Vector2i(3, 3))
	var claw := SkillsWorld.melee("Claw", 3.0, _world.slashing)
	imp.skills.set_basic_override(claw)
	var at_player := CastPlan.at_entity(claw, player)
	_world.dfloor.occupancy.move(player, Vector2i(1, 1))
	assert_eq(CastValidator.validate(_world.run, imp, at_player, false), "You are out of reach.")
	assert_eq(CastValidator.validate(_world.run, player, CastPlan.at_entity(bolt, null), false), "Needs a target.",
		"no target at all: no selection")


func test_aims_on_walls_are_refused() -> void:
	var rows: Array[String] = [
		"#########",
		"#...#...#",
		"#.......#",
		"#########",
	]
	var world := SkillsWorld.create(rows)
	var player := world.add_player(Vector2i(1, 1))
	var fireball := SkillsWorld.blast("Fireball", 8.0, world.fire, 1, 6)
	player.skills.add_available(fireball)
	world.add_monster("Goblin", Vector2i(5, 1))
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(fireball, Vector2i(4, 1)), false),
		"You can't aim at a wall.", "in range and in sight, but a blast centred there would reach behind it")
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(fireball, Vector2i(3, 1)), false), "")
	var flare := SkillsWorld.make_skill("Flare", Enums.TargetMode.CELL, 4, false, null,
		SkillsWorld.chain([SkillsWorld.hit(1.0)]))
	player.skills.add_available(flare)
	assert_eq(CastValidator.validate(world.run, player, CastPlan.single(flare, Vector2i(0, 0)), false),
		"You can't aim at a wall.", "a CELL step neither")
	assert_eq(CastValidator.check_step(world.run, player, fireball, 0, TargetSelection.make(Vector2i(8, 3))),
		"Out of range (7, max 6).", "a far wall reports its range first")
	assert_eq(CastValidator.check_step(world.run, player, fireball, 0, TargetSelection.make(Vector2i(9, 1))),
		"You can't aim there.", "off the floor")
	world.dispose()


func test_cell_steps_ask_their_predicate() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var anywhere := SkillsWorld.make_skill("Flare", Enums.TargetMode.CELL, 4, false, null,
		SkillsWorld.chain([SkillsWorld.hit(1.0)]))
	player.skills.add_available(anywhere)
	_world.add_monster("Goblin", Vector2i(4, 4))
	assert_eq(_validate(player, anywhere, Vector2i(4, 4)), "", "a CELL step without a predicate takes any cell")
	var place := SkillsWorld.make_skill("Ward", Enums.TargetMode.CELL, 4, false, null,
		SkillsWorld.chain([SkillsWorld.hit(1.0)]))
	place.targeting.predicate = EmptyCellPredicate.new()
	player.skills.add_available(place)
	assert_eq(_validate(player, place, Vector2i(4, 4)), "Needs an empty cell.")
	assert_eq(_validate(player, place, Vector2i(4, 5)), "")


func test_dead_casters_cannot_cast() -> void:
	var goblin := _world.add_monster("Goblin", Vector2i(2, 2))
	var rage := SkillsWorld.self_skill("Rage", SkillsWorld.chain([SkillsWorld.heal(1.0)]))
	goblin.skills.add_available(rage)
	goblin.life = Enums.LifeState.CORPSE
	assert_eq(_validate(goblin, rage, goblin.cell), "You can't act now.")


func test_heals_are_refused_at_full_health() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	var heal := SkillsWorld.self_skill("Heal", SkillsWorld.chain([SkillsWorld.heal(15.0)]))
	player.skills.add_available(heal)
	assert_eq(_validate(player, heal, player.cell), "Already at full health.", "G12")
	assert_eq(_validate(player, heal, player.cell, true), "Already at full health.", "a potion too")
	player.stats.hp.current = 29.5
	assert_eq(_validate(player, heal, player.cell), "")
	player.stats.hp.current = 30.0
	var drain := SkillsWorld.self_skill("Drain", SkillsWorld.chain([SkillsWorld.heal(5.0), SkillsWorld.apply_condition(
		SkillsWorld.condition("Guarded", 5, false), 2, true)]))
	player.skills.add_available(drain)
	assert_eq(_validate(player, drain, player.cell), "", "a skill that also does something else still works")


func test_ally_heals_are_refused_when_the_ally_is_unhurt() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var mend := SkillsWorld.make_skill("Mend Ally", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.heal(8.0, false)]))
	mend.targeting.predicate = AllyPredicate.new()
	priest.skills.add_available(mend)
	priest.stats.hp.current = 1.0
	assert_eq(_validate(priest, mend, goblin.cell), "Already at full health.", "the caster's own wounds do not count")
	goblin.stats.hp.current = 9.0
	assert_eq(_validate(priest, mend, goblin.cell), "")


func test_blink_and_summon_need_room() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	var world := SkillsWorld.create(rows)
	var imp := world.add_monster("Imp", Vector2i(1, 1))
	var player := world.add_player(Vector2i(3, 1))
	var blink := SkillsWorld.make_skill("Blink", Enums.TargetMode.ENTITY, 10, false, SingleCellAoe.new(),
		SkillsWorld.chain([BlinkEffect.new()]))
	blink.targeting.predicate = HostilePredicate.new()
	imp.skills.add_available(blink)
	assert_eq(CastValidator.validate(world.run, imp, CastPlan.single(blink, player.cell), false), "",
		"(2, 1) is free")
	var rat := world.add_monster("Rat", Vector2i(2, 1))
	assert_eq(CastValidator.validate(world.run, imp, CastPlan.single(blink, player.cell), false),
		"No room to land there.", "the only neighbour is taken, the start never counts")
	var summon := SpawnMinionEffect.new()
	summon.template = rat.template
	var raise := SkillsWorld.self_skill("Raise Dead", SkillsWorld.chain([summon]))
	imp.skills.add_available(raise)
	assert_eq(CastValidator.validate(world.run, imp, CastPlan.single(raise, imp.cell), false), "No room to summon.",
		"a boxed-in summoner never wastes its turn (G27)")
	rat.life = Enums.LifeState.CORPSE
	assert_eq(CastValidator.validate(world.run, imp, CastPlan.single(raise, imp.cell), false), "",
		"a corpse leaves the cell free (G17)")
	imp.can_move = false
	assert_eq(CastValidator.validate(world.run, imp, CastPlan.single(blink, player.cell), false), "Can't move.")
	world.dispose()


func test_corpse_skills_need_a_corpse() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(2, 2))
	var feast := SkillsWorld.make_skill("Feast", Enums.TargetMode.ENTITY, 3, false, SkillsWorld.radius(1),
		SkillsWorld.chain([ConsumeCorpseHealEffect.new()]))
	feast.targeting.predicate = CorpsePredicate.new()
	necro.skills.add_available(feast)
	assert_eq(_validate(necro, feast, Vector2i(4, 4)), "Needs a corpse.", "a blast-shaped step: the effect refuses")
	_world.add_corpse("Rat", Vector2i(5, 5))
	assert_eq(_validate(necro, feast, Vector2i(4, 4)), "")
	var single := SkillsWorld.make_skill("Bite Corpse", Enums.TargetMode.ENTITY, 3, false, SingleCellAoe.new(),
		SkillsWorld.chain([ExplodeCorpseEffect.new()]))
	single.targeting.predicate = CorpsePredicate.new()
	necro.skills.add_available(single)
	assert_eq(_validate(necro, single, Vector2i(3, 3)), "Needs a corpse.", "the predicate's refusal")


func test_check_step_marks_valid_targets() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var bolt := SkillsWorld.bolt("Frost Bolt", 7.0, _world.fire, 3)
	var near := _world.add_monster("Goblin", Vector2i(4, 2))
	var far := _world.add_monster("Rat", Vector2i(7, 2))
	var check := func(e: Entity) -> String:
		return CastValidator.check_step(_world.run, player, bolt, 0, TargetSelection.make(e.cell,
			PackedInt32Array([e.id])))
	assert_eq(check.call(near), "")
	assert_eq(check.call(far), "Out of range (5, max 3).")
	assert_eq(CastValidator.check_step(_world.run, player, bolt, 1, TargetSelection.make(near.cell)),
		"Too many targets.", "no step 1")
	assert_eq(CastValidator.check_step(_world.run, player, bolt, 0, null), "Needs a target.")


func test_validation_is_pure() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	var fireball := _fireball()
	fireball.mana_cost = 5
	fireball.cooldown_turns = 2
	fireball.crit_chance = 0.5
	player.skills.add_available(fireball)
	_world.add_monster("Goblin", Vector2i(4, 4))
	var state := _world.run.combat_rng.get_state()
	for _i in 3:
		assert_eq(_validate(player, fireball, Vector2i(4, 4)), "")
	assert_eq(_world.run.combat_rng.get_state(), state, "no RNG draw")
	assert_near(player.stats.mana.current, 20.0, 0.0001, "no mana spent")
	assert_eq(player.skills.cooldown_left(fireball, 0), 0, "no cooldown started")
	assert_true(_world.take().is_empty(), "nothing recorded")
	assert_true(_world.damage.requests.is_empty(), "no damage")
