extends TestCase
## DeathService (ARCHITECTURE §7.3; entities spec §3.4; turns_run spec §2.21; DECISIONS G22, G28; README B12, D6):
## the DEATH visual, the cleanup of conditions, passives and hooks, the turn, XP and the drop pile, corpse or vanish,
## summons without rewards, and the player's death with its cause.

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _gold() -> ItemDef:
	return DB.get_def(&"item.gold") as ItemDef


func _kill(victim: Entity, attacker: Entity = null) -> void:
	_fx.run.damage.apply(CombatFixture.hit(attacker if attacker != null else _hero, victim, 1000.0, null))


# DECISIONS LV5 (milestone 22 step 1): the Giant Rat's XP and gold come from its level and rank (level 1, a minion)
# against the party's level (the fixture's hero has none, so its profile's 1).
func _rat_xp() -> int:
	return Levels.kill_xp(1, Enums.Rank.MINION, 1, DB.config.levels)


func _rat_gold() -> int:
	return Levels.gold_for(1, Enums.Rank.MINION, DB.config.levels)


func test_a_monster_becomes_a_corpse_and_pays_its_rewards() -> void:
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	assert_true(_fx.run.turns.scheduler.has(rat), "the rat takes turns")
	_fx.events()
	_kill(rat)
	assert_true(rat.is_corpse())
	assert_eq(_fx.run.registry.get_entity(rat.id), rat, "a corpse stays registered")
	assert_true(_fx.run.current_floor.occupancy.at(rat.cell).has(rat), "and on its cell")
	assert_true(_fx.run.current_floor.is_free(rat.cell), "without blocking it")
	assert_false(_fx.run.turns.scheduler.has(rat), "its turn is unregistered")
	assert_eq(_fx.run.profile.xp, _rat_xp())
	assert_eq(_fx.run.tracker.kills, 1)
	var events := _fx.events()
	var kinds := CombatFixture.kinds(events)
	var death_at := kinds.find(Enums.VisualKind.DEATH)
	assert_true(death_at > kinds.find(Enums.VisualKind.NUMBER), "the death follows the hit")
	assert_eq(events[death_at].int_value, 1, "a corpse")
	var tail := events.slice(death_at + 1)
	assert_eq(PackedInt32Array(CombatFixture.kinds(tail)), PackedInt32Array([Enums.VisualKind.LOG,
			Enums.VisualKind.POPUP, Enums.VisualKind.SPAWN]), "the kill line, the XP popup, then the drop")
	assert_eq(tail[0].text, "The Giant Rat dies. (+%d XP)" % _rat_xp())
	assert_eq(tail[1].text, "+%d XP" % _rat_xp())
	assert_eq(tail[1].tag, CombatText.POPUP_XP)
	var pile := _fx.run.current_floor.occupancy.pile_at(rat.cell)
	assert_not_null(pile, "the gold lies on the rat's cell")
	assert_eq(tail[2].entity_id, pile.id)
	assert_eq(pile.pile.size(), 1)
	assert_eq(pile.pile[0].def, _gold())
	assert_eq(pile.pile[0].count, _rat_gold())


func test_the_kill_xp_is_multiplied_and_rounded_half_to_even() -> void:
	_fx.run.experience.multiplier = 10.0
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	_fx.events()
	_kill(rat)
	assert_eq(_fx.run.profile.xp, _rat_xp() * 10)
	assert_true(CombatFixture.log_texts(_fx.events()).has("The Giant Rat dies. (+%d XP)" % (_rat_xp() * 10)),
			"XP already multiplied")


func test_death_clears_conditions_passives_and_hooks() -> void:
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	var trail: Array[String] = []
	rat.passives.grant(CombatRecordingPassive.make(&"passive.test_rat", trail), 3)
	_fx.condition(rat, &"cond.shield", 2, rat)
	_fx.condition(rat, &"cond.burn", 2, _hero)
	_fx.events()
	_kill(rat)
	assert_eq(rat.conditions.instances().size(), 0)
	assert_eq(rat.passives.granted().size(), 0)
	assert_eq(trail[trail.size() - 1], "revoke passive.test_rat 3")
	for kind: StringName in [HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.WILL_TAKE_DAMAGE,
			HookRegistry.DID_TAKE_DAMAGE]:
		assert_eq(rat.hooks.handler_count(kind), 0, "no hook survives the death (README D6)")
	var kinds := CombatFixture.kinds(_fx.events())
	assert_true(kinds.find(Enums.VisualKind.DETACH) > kinds.find(Enums.VisualKind.DEATH), "the aura detaches")


func test_a_kind_without_a_corpse_vanishes() -> void:
	var wisp := _fx.run.factory.spawn(_fx.monster_template(5.0, {}, "Wisp", false), Vector2i(6, 6))
	var cell := wisp.cell
	_fx.events()
	_kill(wisp)
	assert_eq(wisp.life, Enums.LifeState.REMOVED)
	assert_null(_fx.run.registry.get_entity(wisp.id))
	assert_false(_fx.run.current_floor.occupancy.at(cell).has(wisp))
	var events := _fx.events()
	var deaths := CombatFixture.of_kind(events, Enums.VisualKind.DEATH)
	assert_eq(deaths.size(), 1)
	assert_eq(deaths[0].int_value, 0, "vanish")
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.DESPAWN).size(), 0, "the DEATH beat frees the view")


func test_drops_avoid_the_stairs_and_join_a_pile_already_there() -> void:
	var dfloor := _fx.run.current_floor
	_fx.spawn_id(&"prop.stairs", Vector2i(5, 5))
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	_kill(rat)
	assert_null(dfloor.occupancy.pile_at(Vector2i(5, 5)), "never under the stairs (DECISIONS G22)")
	assert_not_null(dfloor.occupancy.pile_at(Vector2i(6, 5)),
			"the nearest free cell by ItemPiles' walk, Dir8.ALL8 order (E first): every drop lands by one rule")
	assert_eq(DeathService.drop_cell(dfloor, Vector2i(5, 5)), ItemPiles.landing_cell(dfloor, Vector2i(5, 5)))
	assert_eq(DeathService.drop_cell(dfloor, Vector2i(3, 3)), Vector2i(3, 3))
	var second := _fx.spawn_id(&"enemy.rat2", Vector2i(8, 8))
	_kill(second)
	var first_pile := dfloor.occupancy.pile_at(Vector2i(8, 8))
	var third := _fx.spawn_id(&"enemy.rat2", Vector2i(8, 8))
	_fx.events()
	_kill(third)
	var pile := dfloor.occupancy.pile_at(Vector2i(8, 8))
	assert_eq(pile.pile.size(), 1, "one pile, one stack")
	assert_eq(pile.pile[0].count, _rat_gold() * 2, "the second drop joined the first")
	assert_ne(pile, first_pile, "the merged pile replaces the old one, so its view shows the new contents")
	assert_eq(first_pile.life, Enums.LifeState.REMOVED)
	var events := _fx.events()
	var despawns := CombatFixture.of_kind(events, Enums.VisualKind.DESPAWN)
	var spawns := CombatFixture.of_kind(events, Enums.VisualKind.SPAWN)
	assert_eq(despawns.size(), 1)
	assert_eq(despawns[0].entity_id, first_pile.id)
	assert_eq(spawns.size(), 1)
	assert_eq(spawns[0].entity_id, pile.id)
	assert_true(events.find(despawns[0]) < events.find(spawns[0]), "DESPAWN of the old pile, then SPAWN of the merged")


func test_the_kill_line_shows_only_the_xp_that_counts() -> void:
	var profile := _fx.run.profile
	profile.level = 98
	profile.xp = _fx.run.experience.xp_for_next() - 3
	# A rat of the hero's level (LV5: a kill 10 levels below the party gives nothing).
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5), {"level": 98})
	_fx.events()
	_kill(rat)
	assert_eq(profile.level, 99, "the level cap")
	assert_eq(profile.xp, 0, "the rest is dropped (README E18)")
	var events := _fx.events()
	assert_true(CombatFixture.log_texts(events).has("The Giant Rat dies. (+3 XP)"), "3 of its XP count")
	assert_true(CombatFixture.popup_texts(events).has("+3 XP"))
	assert_eq(_fx.run.tracker.xp_gained, 3)
	var another := _fx.spawn_id(&"enemy.rat2", Vector2i(7, 7), {"level": 98})
	_fx.events()
	_kill(another)
	var at_cap := _fx.events()
	assert_true(CombatFixture.log_texts(at_cap).has("The Giant Rat dies."), "no XP at the cap")
	assert_false(CombatFixture.popup_texts(at_cap).has("+0 XP"))
	assert_eq(_fx.run.tracker.kills, 2, "still a kill")


func test_summons_give_no_rewards() -> void:
	var minion := _fx.spawn_id(&"enemy.corpse", Vector2i(5, 5), {"summoner_id": 999})
	assert_true(minion.is_summon)
	_fx.events()
	_kill(minion)
	assert_true(minion.is_corpse(), "its kind still leaves a corpse")
	assert_eq(_fx.run.profile.xp, 0, "no XP (DECISIONS G28)")
	assert_eq(_fx.run.tracker.kills, 0)
	assert_null(_fx.run.current_floor.occupancy.pile_at(Vector2i(5, 5)), "no gold")
	assert_true(CombatFixture.log_texts(_fx.events()).has("The Crawling Corpse crumbles."))


func test_the_players_death() -> void:
	var goblin := _fx.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	_fx.condition(_hero, &"cond.shield", 1, _hero)
	_fx.events()
	var claw := DB.get_def(&"skill.e.claw") as SkillDef
	var req := CombatFixture.hit(goblin, _hero, 100.0, DB.get_def(&"element.slashing") as ElementDef)
	req.source_skill = claw
	req.is_basic = true
	_fx.run.damage.apply(req)
	assert_false(_hero.is_alive(), "the turn system reads this to end the run after the round")
	assert_true(_hero.is_corpse(), "the Adventurer kind leaves a corpse")
	assert_eq(_fx.run.profile.xp, 0, "no reward for the player's death")
	assert_eq(_fx.run.tracker.kills, 0)
	assert_eq(_fx.run.tracker.cause_of_death, "the Goblin's Claw")
	assert_eq(_hero.conditions.instances().size(), 0)
	var events := _fx.events()
	var line := CombatFixture.of_kind(events, Enums.VisualKind.LOG)
	assert_eq(line[line.size() - 1].text, "You die: the Goblin's Claw on floor 1.")
	assert_eq(line[line.size() - 1].tag, VisualEvent.TONE_DANGER)
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.DEATH)[0].int_value, 1)


func test_the_player_stays_a_corpse_whatever_its_kind_says() -> void:
	# Integration review: a player kind without a corpse used to vanish the hero (factory despawn) in the middle of the
	# round the turn system still resolves. The kind here is a runtime stand-in; content is never mutated.
	var kind := EntityKindDef.new()
	kind.id = &"kind.test_no_corpse"
	kind.leaves_corpse = false
	_hero.kind = kind
	var goblin := _fx.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	_fx.events()
	_fx.run.damage.apply(CombatFixture.hit(goblin, _hero, 100.0, DB.get_def(&"element.slashing") as ElementDef))
	assert_true(_hero.is_corpse(), "the player stays")
	assert_true(_fx.run.current_floor.occupancy.has(_hero), "on its floor")
	assert_eq(_fx.run.registry.get_entity(_hero.id), _hero, "and in the registry")
	assert_eq(CombatFixture.of_kind(_fx.events(), Enums.VisualKind.DEATH)[0].int_value, 1, "a corpse, not a vanish")


func test_a_damage_over_time_death_names_its_element_and_applier() -> void:
	var adder := _fx.spawn_id(&"enemy.adder", Vector2i(3, 2))
	_hero.stats.hp.damage(54.0)  # to 1 of the bare hero's 55 since AT27
	_fx.condition(_hero, &"cond.poisoned", 2, adder)
	_fx.events()
	_hero.conditions.tick()
	assert_false(_hero.is_alive())
	assert_eq(_fx.run.tracker.cause_of_death, "poison from the Adder",
			"reads after \"Killed by\" in the run summary (UI_DESIGN 4.20)")
	assert_true(CombatFixture.log_texts(_fx.events()).has("You die: poison from the Adder on floor 1."))


func test_causes_of_death() -> void:
	var goblin := _fx.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	var run := _fx.run
	var bare := CombatFixture.hit(goblin, _hero, 5.0, null)
	assert_eq(CombatText.cause_of_death(bare, run), "the Goblin", "a hit without a skill")
	var own := CombatFixture.hit(_hero, _hero, 5.0, null)
	own.source_skill = DB.get_def(&"skill.fireball") as SkillDef
	assert_eq(CombatText.cause_of_death(own, run), "your own Fireball")
	var tick := CombatFixture.hit(null, _hero, 2.0, DB.get_def(&"element.fire") as ElementDef)
	tick.is_dot = true
	tick.source_condition = DB.get_def(&"cond.burn") as ConditionDef
	assert_eq(CombatText.cause_of_death(tick, run), "fire", "a tick whose applier is unknown")
	var nameless := CombatFixture.hit(null, _hero, 2.0, null)
	nameless.is_dot = true
	nameless.source_condition = tick.source_condition
	assert_eq(CombatText.cause_of_death(nameless, run), "Burn", "no element: the condition's name")
	assert_eq(CombatText.cause_of_death(CombatFixture.hit(null, _hero, 2.0, null), run), "your wounds")
	assert_eq(CombatText.cause_of_death(null, run), "your wounds")
	_kill(goblin)
	_fx.run.factory.despawn(goblin)
	var late := CombatFixture.hit(goblin, _hero, 2.0, DB.get_def(&"element.poison") as ElementDef)
	late.is_dot = true
	assert_eq(CombatText.cause_of_death(late, run), "poison from the Goblin", "an applier removed since still counts")


func test_on_lethal_is_idempotent() -> void:
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	_kill(rat)
	_fx.events()
	_fx.run.deaths.on_lethal(rat, null)
	_fx.run.deaths.on_lethal(null, null)
	assert_eq(_fx.events().size(), 0, "a dead victim is ignored")
	assert_eq(_fx.run.profile.xp, _rat_xp(), "paid once")


func test_a_kill_can_level_the_player_up() -> void:
	_fx.run.profile.xp = 1001 - _rat_xp()  # level 2 costs 1,000 since milestone 22 step 2 (LV5, AT27 as amended)
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(5, 5))
	_fx.events()
	_kill(rat)
	assert_eq(_fx.run.profile.level, 2)
	assert_eq(_fx.run.profile.xp, 1, "1001 - 1000")
	var events := _fx.events()
	var kinds := CombatFixture.kinds(events)
	var kill_line := CombatFixture.log_texts(events).find("The Giant Rat dies. (+%d XP)" % _rat_xp())
	assert_true(kill_line >= 0)
	assert_true(kinds.find(Enums.VisualKind.LEVEL_UP) > kinds.find(Enums.VisualKind.DEATH))
	assert_eq(CombatFixture.log_texts(events)[kill_line + 1], "You reach level 2. (+2 attribute points)",
			"the level-up follows the kill line")
