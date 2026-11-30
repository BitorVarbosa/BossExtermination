extends TestCase
## The skill system against its real wave-2 neighbours (SkillsRealWorld: M5's factory, registry, recorder and floor,
## M6's damage, death and condition pipeline, M8's UseItemAction, the shipped content): what a cast really records
## and changes, end to end. The unit tests (test_skills_*.gd on SkillsWorld fakes) pin the skill rules themselves;
## these pin the contracts between the modules: the golden crit draw order on the run's combat stream (skills spec
## §3.7, §8.2 item 21), feedback nesting under the cast's motion (§3.9), summons through the factory (G28), corpses
## from DeathService, item casts (G11, G12), one log line per cast, and walls that no blast can be centred on.

var _world: SkillsRealWorld


func before_each() -> void:
	_world = SkillsRealWorld.create()


func after_each() -> void:
	_world.dispose()
	_world = null


func test_fireball_rolls_one_crit_per_target_in_row_major_order() -> void:
	var fireball := DB.skill(&"skill.fireball")
	var hero := _world.spawn_player(Vector2i(1, 4))
	hero.skills.add_available(fireball)
	var north := _world.monster("Bat", Vector2i(4, 3))
	var east := _world.monster("Goblin", Vector2i(5, 4))
	var south := _world.monster("Rat", Vector2i(4, 5))
	var chance := CombatFormulas.crit_chance(hero, fireball)
	assert_near(chance, 0.15, 0.0001, "0.1 + Dexterity 5 x 1 % (G7)")
	# The golden combat stream of run seed 12345 (skills spec §3.7): 0.522, 0.795, 0.096, one draw per hit.
	var probe := SeededRng.new(SeedService.stream_hash(12345, SeedService.COMBAT))
	var expected_crits: Array[bool] = []
	for _i in 3:
		expected_crits.append(probe.next_float() < chance)
	assert_eq(expected_crits, [false, false, true], "the third draw (0.0956) is the crit")
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, fireball, Vector2i(4, 4)), "")
	var batch := _world.run.recorder.take_batch()
	var top := batch.events
	assert_eq(top.size(), 2, "the cast records its CAST marker, then one motion, at the top level")
	var marker := top[0]
	assert_eq([marker.kind, marker.entity_id, marker.from, marker.to, marker.tag, marker.int_value],
		[Enums.VisualKind.CAST, hero.id, hero.cell, Vector2i(4, 4), &"skill.fireball", 0],
		"the cast pulse and blast burst of UI_DESIGN 8.2 (integration review addition)")
	assert_eq(marker.color, fireball.cast_color)
	var missile := top[1]
	assert_eq(missile.kind, Enums.VisualKind.PROJECTILE)
	var hits := SkillsWorld.of_kind(missile.impacts, Enums.VisualKind.NUMBER)
	assert_eq([hits[0].entity_id, hits[1].entity_id, hits[2].entity_id], [north.id, east.id, south.id],
		"row-major: y, then x")
	assert_eq([hits[0].int_value, hits[1].int_value, hits[2].int_value], [0, 0, 1], "the crit pattern of the stream")
	# Milestone 22 step 5 (DECISIONS LV22): an area spell deals 70 % of its damage to each target, at 5 % a point of
	# Intellect.
	var base := CombatFormulas.outgoing(hero, 8.0, fireball, false) * 0.7
	assert_near(hits[0].amount, base, 0.0001, "8 x (1 + Intellect 5 x 5 %) x 70 %")
	assert_near(hits[2].amount, base * 2.0, 0.0001, "a crit doubles it")
	assert_near(south.stats.hp.current, 50.0 - base * 2.0, 0.0001)
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	for e: Entity in [north, east, south]:
		assert_eq(e.conditions.stacks_of(burn), 2, "%s burns" % e.display_name())
	assert_eq(_world.run.combat_rng.get_state(), probe.get_state(), "exactly one draw per hit")
	var lines := SkillsRealWorld.log_texts(missile.impacts)
	assert_true(lines.size() >= 1 and lines[0].begins_with("Your Fireball hits"), "the hits' line plays on arrival")
	assert_false(SkillsRealWorld.has_central_kinds(batch.flattened()), "HP, MANA and CONDITIONS are the run's")
	assert_near(hero.stats.mana.current, 10.0)
	assert_eq(hero.skills.ready_round(fireball), 3, "cast on round 0 with cooldown 2 (G3)")


func test_a_kill_nests_its_death_xp_and_drop_under_the_lunge() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var sword := DB.skill(&"skill.swordbasic")
	hero.skills.set_basic_override(sword)
	var goblin := _world.spawn(&"enemy.goblin", Vector2i(3, 2))
	goblin.stats.hp.current = 1.0
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, sword, goblin.cell), "")
	var top := _world.events()
	assert_eq(SkillsWorld.kinds(top), [Enums.VisualKind.LUNGE])
	var impact_kinds := SkillsWorld.kinds(top[0].impacts)
	for kind: Enums.VisualKind in [Enums.VisualKind.NUMBER, Enums.VisualKind.DEATH, Enums.VisualKind.SPAWN]:
		assert_true(kind in impact_kinds, "%s plays at the lunge's apex" % Enums.VisualKind.keys()[kind])
	assert_true(impact_kinds.find(Enums.VisualKind.NUMBER) < impact_kinds.find(Enums.VisualKind.DEATH))
	assert_true(goblin.is_corpse(), "a goblin leaves a corpse")
	assert_true(_world.run.profile.xp > 0, "the kill pays XP")
	assert_not_null(_world.dfloor.occupancy.pile_at(goblin.cell), "and drops its gold")
	var line := SkillsRealWorld.log_texts(top[0].impacts)
	assert_true(line.size() >= 2 and line[0].begins_with("You hit the Goblin"), "a basic attack's line (UI_DESIGN 8.5)")


func test_raise_dead_summons_a_minion_that_acts_and_pays_nothing() -> void:
	var raise := DB.skill(&"skill.e.summon")
	var necro := _world.spawn(&"enemy.necro", Vector2i(2, 4))
	var hero := _world.spawn_player(Vector2i(6, 4))
	var acting := _world.run.turns.scheduler.ordered()
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(necro, raise, necro.cell), "")
	var spawns := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.SPAWN)
	assert_eq(spawns.size(), 1, "the summon appears at its beat (S-20)")
	var minion := _world.run.registry.get_entity(spawns[0].entity_id)
	assert_not_null(minion)
	assert_eq(minion.template.id, &"enemy.corpse")
	assert_eq(minion.cell, Vector2i(3, 4), "E of the caster comes first (Dir8.ALL8)")
	assert_true(minion.is_summon)
	assert_eq(minion.summoner_id, necro.id)
	assert_eq(minion.faction, necro.faction)
	assert_not_null(minion.brain, "the factory gave it a brain")
	assert_true(_world.run.turns.scheduler.has(minion), "it takes turns")
	assert_false(minion in acting, "from the next round: the acting order was taken before it existed (G28)")
	assert_eq(necro.skills.ready_round(raise), 5, "the enemy cooldown 4 from round 0 (G3)")
	# The hero kills it: no XP and no gold for a summon (G28).
	var sword := DB.skill(&"skill.swordbasic")
	hero.skills.set_basic_override(sword)
	_world.dfloor.occupancy.move(hero, Vector2i(4, 4))
	minion.stats.hp.current = 1.0
	var xp_before := _world.run.profile.xp
	assert_eq(_world.cast(hero, sword, minion.cell), "")
	var flat := _world.flat()
	assert_true(minion.is_corpse())
	assert_eq(_world.run.profile.xp, xp_before, "no XP")
	assert_null(_world.dfloor.occupancy.pile_at(minion.cell), "no drop")
	assert_true(SkillsWorld.of_kind(flat, Enums.VisualKind.SPAWN).is_empty())


func test_guard_and_heal_through_the_real_components() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var guard := DB.skill(&"skill.guard")
	var heal := DB.skill(&"skill.heal")
	hero.skills.learn(guard)
	hero.skills.learn(heal)
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, guard, hero.cell), "")
	var shield := DB.get_def(&"cond.shield") as ConditionDef
	assert_eq(hero.conditions.stacks_of(shield), 5)
	var events := _world.events()
	assert_eq(SkillsWorld.of_kind(events, Enums.VisualKind.ATTACH).size(), 1, "the shield aura")
	assert_eq(SkillsWorld.of_kind(events, Enums.VisualKind.POPUP).size(), 1, "Guarded ×5")
	assert_false(SkillsRealWorld.has_central_kinds(events))
	# Milestone 22 step 5 (DECISIONS LV23): Guard is a circle-1 technique, 2 MP (3 before).
	assert_near(hero.stats.mana.current, 13.0)
	assert_eq(_world.cast(hero, heal, hero.cell), "Already at full health.", "G12")
	hero.stats.hp.current = 5.0
	assert_eq(_world.cast(hero, heal, hero.cell), "")
	var healed := 15.0 * (1.0 + hero.stats.value(DB.config.stat_willpower) * DB.config.rules.wil_heal_pct)
	assert_near(hero.stats.hp.current, 5.0 + healed, 0.0001, "15 scaled by Willpower (GU29, AT6)")
	events = _world.events()
	assert_eq(SkillsRealWorld.numbers(events), PackedFloat64Array([healed]))
	assert_eq(SkillsRealWorld.log_texts(events), PackedStringArray(["You heal %s." % SkillText.amount(healed)]))
	assert_false(SkillsRealWorld.has_central_kinds(events))


func test_mend_ally_and_blink_with_the_shipped_enemies() -> void:
	var hero := _world.spawn_player(Vector2i(6, 4))
	var priest := _world.spawn(&"enemy.priest", Vector2i(2, 2))
	var goblin := _world.spawn(&"enemy.goblin", Vector2i(4, 2))
	var mend := DB.skill(&"skill.e.healally")
	assert_eq(_world.cast(priest, mend, goblin.cell), "Already at full health.")
	assert_eq(_world.cast(priest, mend, hero.cell), "Needs an ally.", "healers heal their own faction (G16)")
	var top := goblin.stats.hp.maximum()
	goblin.stats.hp.current = top - 3.0
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(priest, mend, goblin.cell), "")
	assert_near(goblin.stats.hp.current, top, 0.0001, "8 configured, 3 gained")
	var events := _world.events()
	assert_eq(SkillsRealWorld.numbers(events), PackedFloat64Array([3.0]))
	assert_eq(SkillsRealWorld.log_texts(events), PackedStringArray(["The Goblin heals 3."]))
	var imp := _world.spawn(&"enemy.imp", Vector2i(1, 7))
	var blink := DB.skill(&"skill.e.blink")
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(imp, blink, hero.cell), "")
	assert_eq(imp.cell, Vector2i(5, 3), "the free neighbour of the hero nearest the Imp: NW, W and SW are 4 away")
	assert_eq(SkillsWorld.kinds(_world.events()), [Enums.VisualKind.TELEPORT])


func test_push_collisions_go_through_the_real_pipeline() -> void:
	var hero := _world.spawn_player(Vector2i(1, 4))
	var goblin := _world.monster("Goblin", Vector2i(2, 4))
	var rat := _world.monster("Rat", Vector2i(4, 4))
	var push := PushEffect.new()
	push.distance = 3
	push.collision_damage = 5.0
	var shove := SkillsWorld.make_skill("Shove", Enums.TargetMode.ENTITY, 1, false, SingleCellAoe.new(),
		SkillsWorld.chain([push]))
	hero.skills.add_available(shove)
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, shove, goblin.cell), "")
	var amount := CombatFormulas.outgoing(hero, 5.0, shove, false)
	assert_near(goblin.stats.hp.current, 50.0 - amount, 0.0001, "the victim takes the collision (S-24)")
	assert_near(rat.stats.hp.current, 50.0 - amount, 0.0001, "and so does the creature it hit")
	assert_eq(goblin.cell, Vector2i(3, 4), "it still moves the free cell")
	var flat := _world.flat()
	var kinds := SkillsWorld.kinds(flat)
	var move_at := kinds.find(Enums.VisualKind.MOVE)
	assert_true(move_at > kinds.rfind(Enums.VisualKind.NUMBER), "the collision feedback comes before the move")
	assert_eq(flat[move_at].tag, PushEffect.PUSHED_TAG)
	assert_eq(SkillsRealWorld.log_texts(flat).size(), 2, "a collision logs its own line, one per creature")


func test_the_push_tooltip_shows_the_damage_the_collision_deals() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var push := PushEffect.new()
	push.collision_damage = 5.0
	var physical := _world.game.element_physical
	assert_true(push.collision_element_of(_world.game) == physical, "no element: the physical one")
	# DECISIONS AT6: the collision scales with the attribute of the skill that pushes (a spell's Intellect here).
	var shove := SkillDef.new()
	var expected := CombatFormulas.outgoing(hero, 5.0, shove, false)
	assert_true(expected > 5.0, "the skill's attribute scales the collision (AT6)")
	assert_eq(push.describe_for(shove, hero), "Pushes 1 cell away (%s damage on impact)." % SkillText.amount(expected),
		"the tooltip scales like the collision")
	push.element = DB.get_def(&"element.fire") as ElementDef
	assert_true(push.collision_element_of(_world.game) == push.element)
	assert_null(PushEffect.new().collision_element_of(null))


func test_corpse_skills_use_the_corpses_death_leaves() -> void:
	var hero := _world.spawn_player(Vector2i(1, 1))
	var goblin := _world.monster("Goblin", Vector2i(4, 4), 5.0)
	var rat := _world.monster("Rat", Vector2i(5, 4))
	var bat := _world.monster("Bat", Vector2i(3, 3))
	_world.run.damage.apply(DamageRequest.make(hero.id, goblin.id, 99.0, null))
	assert_true(goblin.is_corpse(), "DeathService leaves the corpse")
	var blast := ExplodeCorpseEffect.new()
	var detonate := SkillsWorld.make_skill("Detonate", Enums.TargetMode.ENTITY, 6, false, SingleCellAoe.new(),
		SkillsWorld.chain([blast]))
	detonate.targeting.predicate = CorpsePredicate.new()
	hero.skills.add_available(detonate)
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, detonate, Vector2i(4, 4)), "")
	assert_eq(goblin.life, Enums.LifeState.REMOVED, "the corpse is consumed")
	assert_true(_world.dfloor.occupancy.at(Vector2i(4, 4)).is_empty())
	var amount := CombatFormulas.outgoing(hero, 12.0, detonate, false)
	assert_near(rat.stats.hp.current, 50.0 - amount, 0.0001)
	assert_near(bat.stats.hp.current, 50.0 - amount, 0.0001)
	var flat := _world.flat()
	assert_eq(SkillsWorld.of_kind(flat, Enums.VisualKind.DESPAWN).size(), 1)
	assert_eq(SkillsWorld.of_kind(flat, Enums.VisualKind.NUMBER).size(), 2)
	assert_eq(_world.cast(hero, detonate, Vector2i(4, 4)), "Needs a corpse.", "nothing left to detonate")


func test_two_casts_of_one_skill_in_one_round_log_their_own_lines() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var sword := DB.skill(&"skill.swordbasic")
	hero.skills.set_basic_override(sword)
	var dummy := _world.monster("Dummy", Vector2i(3, 2), 99.0)
	_world.run.recorder.take_batch()
	assert_eq(_world.cast(hero, sword, dummy.cell), "")
	assert_eq(SkillsRealWorld.log_texts(_world.flat()).size(), 1)
	assert_eq(_world.cast(hero, sword, dummy.cell), "")
	assert_eq(SkillsRealWorld.log_texts(_world.flat()).size(), 1,
		"the second cast's hit is not merged into the first cast's line")


func test_item_casts_go_through_use_item_action() -> void:
	var hero := _world.spawn_player(Vector2i(2, 4))
	hero.inventory = Inventory.new(_world.game.limits.bag_slots)
	hero.equipment = Equipment.new(hero)
	hero.inventory.add(DB.item(&"item.healthpotion"), 1)
	hero.inventory.add(DB.item(&"item.scrollfireball"), 1)
	var potion_uid := hero.inventory.slots[0].uid
	var scroll_uid := hero.inventory.slots[1].uid
	assert_eq(UseItemAction.new(potion_uid).validate(_world.run, hero), "Already at full health.", "G12")
	hero.stats.hp.current = 15.0
	var drink := UseItemAction.new(potion_uid)
	assert_eq(drink.validate(_world.run, hero), "")
	_world.run.recorder.take_batch()
	drink.execute(_world.run, hero)
	assert_near(hero.stats.hp.current, 30.0, 0.0001, "the potion's 15 (the hero's 50 since AT27 caps nothing)")
	assert_eq(SkillsRealWorld.numbers(_world.events()), PackedFloat64Array([15.0]), "the HP gained (G12)")
	var goblin := _world.monster("Goblin", Vector2i(5, 4))
	var fireball := DB.skill(&"skill.fireball")
	var read := UseItemAction.new(scroll_uid, CastPlan.at_entity(fireball, goblin))
	assert_eq(read.validate(_world.run, hero), "", "no availability, mana or cooldown needed (G11)")
	read.execute(_world.run, hero)
	assert_near(hero.stats.mana.current, 15.0, 0.0001, "a scroll costs no mana")
	assert_eq(hero.skills.cooldown_left(fireball, 0), 0, "and starts no cooldown")
	assert_true(goblin.stats.hp.current < 50.0)
	assert_eq(hero.inventory.find_uid(scroll_uid), -1, "the scroll is used up")
	assert_eq(_world.run.recorder.cast_depth(), 0)


func test_no_blast_reaches_through_a_wall() -> void:
	var rows: Array[String] = [
		"#########",
		"#...#...#",
		"#...#...#",
		"#########",
	]
	var world := SkillsRealWorld.create(rows)
	var hero := world.spawn_player(Vector2i(1, 1))
	var fireball := DB.skill(&"skill.fireball")
	hero.skills.add_available(fireball)
	var hidden := world.monster("Goblin", Vector2i(5, 1))
	assert_eq(world.cast(hero, fireball, Vector2i(4, 1)), "You can't aim at a wall.",
		"centred on the wall, the blast would hit the unseen Goblin behind it")
	assert_eq(world.cast(hero, fireball, Vector2i(3, 1)), "", "the floor in front of the wall is a fine aim")
	assert_near(hidden.stats.hp.current, 50.0, 0.0001, "and its 3×3 area stops at the wall")
	world.dispose()
