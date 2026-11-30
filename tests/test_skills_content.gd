extends TestCase
## The shipped skills (data/skills, docs/status/content.md) through the skill pipeline on a hand-built run: Fireball
## and the breaths (blast shape, G16 faction filtering, burn, sprite and tag), Frost Bolt, the weapon basics, Guard,
## Heal and the potions (G12), Blink (HostilePredicate), Mend Ally (AllyPredicate) and Raise Dead (G28), plus a sweep
## that every shipped effect describes itself and every shipped skill validates without engine errors.

var _world: SkillsWorld


func before_each() -> void:
	_world = SkillsWorld.create()


func after_each() -> void:
	_world.dispose()
	_world = null


func _skill(id: String) -> SkillDef:
	var skill := DB.skill(StringName(id))
	assert_not_null(skill, id)
	return skill


func test_fireball_bursts_on_the_monsters_only_and_burns_the_survivors() -> void:
	var fireball := _skill("skill.fireball")
	var player := _world.add_player(Vector2i(1, 4), 30.0, 20.0)
	var bat := _world.add_monster("Bat", Vector2i(4, 3), 99.0)
	var rat := _world.add_monster("Rat", Vector2i(4, 5), 99.0)
	var squire := _world.add_combatant("Squire", Enums.Faction.PLAYER, Vector2i(5, 4), 20.0, 0.0)
	player.skills.add_available(fireball)
	_world.set_round(3)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "")
	assert_near(player.stats.mana.current, 15.0, 0.0001, "5 mana")
	assert_eq(player.skills.cooldown_left(fireball, 4), 2, "cast on round 3 with cooldown 2: ready on round 6")
	assert_eq(player.skills.cooldown_left(fireball, 6), 0)
	assert_eq(_world.damage.victim_ids(), [bat.id, rat.id], "the allied Squire in the blast is spared (G16)")
	for e: Entity in [bat, rat]:
		var burns := (e.conditions as SkillsFakeConditions).applied
		assert_eq(burns.size(), 1)
		assert_eq([burns[0]["def"].id, burns[0]["stacks"]], [&"cond.burn", 2])
	assert_true((squire.conditions as SkillsFakeConditions).applied.is_empty())
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.PROJECTILE])
	assert_eq(events[0].tag, &"fireball")
	assert_true(events[0].texture == fireball.projectile, "the skill's projectile sprite (C2)")


func test_fireball_is_refused_while_cooling_down_and_without_mana() -> void:
	var fireball := _skill("skill.fireball")
	var player := _world.add_player(Vector2i(1, 4), 30.0, 14.0)
	player.skills.add_available(fireball)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "")
	_world.set_round(1)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "Fireball is cooling down: 2 more turns.")
	_world.set_round(3)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "", "ready on 0 + 2 + 1")
	_world.set_round(6)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "Not enough mana: Fireball needs 5, you have 4.")
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4), true), "", "a scroll of it still works (G11)")


func test_enemy_breaths_spare_the_other_monsters() -> void:
	var breath := _skill("skill.e.firebreath")
	var drake := _world.add_monster("Fire Drake", Vector2i(1, 4))
	var player := _world.add_player(Vector2i(4, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(5, 4))
	drake.skills.add_available(breath)
	assert_eq(_world.cast(drake, breath, player.cell), "")
	assert_eq(_world.damage.victim_ids(), [player.id], "G16: no friendly fire among monsters")
	assert_false(goblin.id in _world.damage.victim_ids())


func test_frost_bolt_needs_a_target_and_sight() -> void:
	var frost := _skill("skill.frostbolt")
	var player := _world.add_player(Vector2i(1, 1), 30.0, 20.0)
	player.skills.add_available(frost)
	assert_eq(_world.cast(player, frost, Vector2i(4, 4)), "Needs a target.", "single target (G18)")
	var goblin := _world.add_monster("Goblin", Vector2i(4, 4))
	assert_eq(_world.cast(player, frost, goblin.cell), "")
	assert_eq(_world.damage.requests[0].element.id, &"element.cold")
	assert_near(_world.damage.requests[0].crit_chance, CombatFormulas.crit_chance(player, frost))
	_world.set_round(1)
	assert_eq(_world.cast(player, frost, goblin.cell), "Frost Bolt is cooling down: 1 more turn.")
	_world.set_round(2)
	var far := _world.add_monster("Rat", Vector2i(7, 7))
	assert_eq(_world.cast(player, frost, far.cell), "", "6 away is in range 6, ready on 0 + 1 + 1")


func test_weapon_basics_are_basic_hits() -> void:
	for id: String in ["skill.swordbasic", "skill.daggerbasic", "skill.macebasic", "skill.axebasic",
			"skill.spearbasic", "skill.whipbasic", "skill.fists"]:
		var world := SkillsWorld.create()
		var basic := _skill(id)
		var player := world.add_player(Vector2i(2, 2))
		player.skills.default_basic = basic
		var goblin := world.add_monster("Goblin", Vector2i(3, 3), 99.0)
		assert_eq(world.cast(player, basic, goblin.cell), "", id)
		assert_eq(world.damage.requests.size(), 1, id)
		assert_true(world.damage.requests[0].is_basic, id + " (G7)")
		var events := world.events()
		assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.LUNGE], id)
		world.dispose()


func test_guard_guards_the_caster() -> void:
	var guard := _skill("skill.guard")
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	_world.add_monster("Goblin", Vector2i(3, 2))
	player.skills.learn(guard)
	assert_eq(_world.cast(player, guard, player.cell), "")
	var applied := (player.conditions as SkillsFakeConditions).applied
	assert_eq([applied[0]["def"].id, applied[0]["stacks"], applied[0]["source_id"]], [&"cond.shield", 5, player.id])
	# Milestone 22 step 5 (DECISIONS LV23): Guard is a circle-1 technique, 2 MP (3 before).
	assert_near(player.stats.mana.current, 18.0)
	assert_eq(player.skills.ready_round(guard), 5, "cooldown 4 from round 0")


func test_heal_and_potions_follow_g12() -> void:
	var heal := _skill("skill.heal")
	var potion := _skill("skill.potionheal")
	var bread := _skill("skill.eat")
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	player.skills.learn(heal)
	assert_eq(_world.cast(player, heal, player.cell), "Already at full health.")
	assert_eq(_world.cast(player, potion, player.cell, true), "Already at full health.", "a potion is not wasted")
	assert_eq(_world.cast(player, bread, player.cell, true), "Already at full health.", "nor is bread")
	player.stats.hp.current = 20.0
	assert_eq(_world.cast(player, heal, player.cell), "")
	assert_near(player.stats.hp.current, 30.0, 0.0001, "15 configured, 10 gained")
	var numbers := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.NUMBER)
	assert_near(numbers[0].amount, 10.0)


func test_the_imp_blinks_next_to_the_player() -> void:
	var blink := _skill("skill.e.blink")
	var imp := _world.add_monster("Imp", Vector2i(1, 1))
	var player := _world.add_player(Vector2i(6, 6))
	var goblin := _world.add_monster("Goblin", Vector2i(2, 2))
	imp.skills.add_available(blink)
	assert_eq(_world.cast(imp, blink, goblin.cell), "Needs an enemy.", "its predicate aims at hostiles only")
	assert_eq(_world.cast(imp, blink, player.cell), "")
	assert_eq(imp.cell, Vector2i(5, 5), "the free neighbour of the player nearest the Imp")
	assert_eq(SkillsWorld.kinds(_world.events()), [Enums.VisualKind.TELEPORT])


func test_mend_ally_heals_a_wounded_ally_only() -> void:
	var mend := _skill("skill.e.healally")
	var priest := _world.add_monster("Deep Elf Priest", Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(4, 2), 10.0)
	var player := _world.add_player(Vector2i(2, 4), 30.0)
	player.stats.hp.current = 10.0
	priest.skills.add_available(mend)
	assert_eq(_world.cast(priest, mend, player.cell), "Needs an ally.")
	assert_eq(_world.cast(priest, mend, goblin.cell), "Already at full health.")
	goblin.stats.hp.current = 1.0
	assert_eq(_world.cast(priest, mend, goblin.cell), "")
	assert_near(goblin.stats.hp.current, 9.0, 0.0001, "+8")


func test_raise_dead_summons_a_crawling_corpse_for_its_caster() -> void:
	var raise := _skill("skill.e.summon")
	var necro := _world.add_monster("Necromancer", Vector2i(4, 4))
	necro.skills.add_available(raise)
	assert_eq(_world.cast(necro, raise, necro.cell), "")
	var made := _world.factory.spawned
	assert_eq(made.size(), 1)
	assert_eq(made[0].template.id, &"enemy.corpse")
	assert_eq(made[0].cell, Vector2i(5, 4), "E is the first free neighbour")
	assert_true(made[0].is_summon and made[0].summoner_id == necro.id, "G28")
	assert_eq(necro.skills.ready_round(raise), 5, "the enemy cooldown 4 from round 0 (G3)")


func test_every_shipped_effect_describes_itself() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	for skill: SkillDef in DB.all(&"SkillDef"):
		for effect: SkillEffect in skill.effects:
			if effect is LungeEffect or effect is ProjectileTravelEffect:
				assert_eq(effect.describe(), "", "%s: motions have no line" % skill.id)
				continue
			assert_false(effect.describe().is_empty(), "%s: %s" % [skill.id, effect.get_script().get_global_name()])
			assert_false(effect.describe_for(skill, player).is_empty(), String(skill.id))


func test_shipped_descriptions_read_well() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0)
	player.stats.hp.current = 24.0
	var fireball := _skill("skill.fireball")
	assert_eq(fireball.effects[1].describe(), "8 Fire damage.")
	assert_eq(fireball.effects[1].describe_for(fireball, player),
		"%s Fire to each enemy in a 3×3 area." % SkillText.amount(CombatFormulas.outgoing(player, 8.0,
			(fireball.effects[1] as DealDamageEffect).element, false)))
	assert_eq(fireball.effects[2].describe(), "Applies Burn ×2.")
	var guard := _skill("skill.guard")
	assert_eq(guard.effects[0].describe_for(guard, player), "Guarded ×5: each hit taken is reduced by 1 per stack.",
		"a self-buff says what the condition does (UI_DESIGN 5.6.2)")
	var enrage := _skill("skill.e.enrage")
	assert_eq(enrage.effects[0].describe(), "Enraged ×1: +4 Attack.")
	var heal := _skill("skill.heal")
	assert_eq(heal.effects[0].describe_for(heal, player), "Heals you 15 HP (you would gain 6).")
	assert_eq(_skill("skill.e.summon").effects[0].describe(), "Summons a Crawling Corpse.")
	assert_eq(_skill("skill.e.blink").effects[0].describe(), "Teleports next to the target.")


func test_every_shipped_skill_validates_cleanly() -> void:
	for skill: SkillDef in DB.all(&"SkillDef"):
		var world := SkillsWorld.create()
		var caster := world.add_monster("Caster", Vector2i(4, 4), 20.0)
		caster.stats.hp.current = 10.0
		world.add_player(Vector2i(5, 4))
		caster.skills.add_available(skill)
		var reason := world.cast(caster, skill, Vector2i(5, 4))
		assert_true(reason.is_empty() or reason.ends_with("."), "%s: %s" % [skill.id, reason])
		assert_eq(world.run.recorder.cast_depth(), 0, String(skill.id))
		world.dispose()
