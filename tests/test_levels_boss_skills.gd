extends TestCase
## The bosses' skills and their damaging ground, milestone 22 step 3 (the user's change of 2026-11-09 to DECISIONS
## LV15: "the stronger enemies are, the more skills they may have: AoE attacks, summoning minions, teleporting,
## buffing itself, placing terrains that damage the player"; ARCHITECTURE §41.4): Hellfire's ground (Hazards: it burns
## the party at a turn's start, never its caster's side, renews instead of stacking and fades with its rounds) and the
## boss's behaviour (its self-buff, its summon, its attacks, its blink, then its basic attack).

var _fx: RunFixture


func before_each() -> void:
	_fx = RunFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _kit(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


func _hellfire() -> HazardEffect:
	return _kit(&"skill.e.hellfire_ground").effects[0] as HazardEffect


# A level-50 boss of [param kind] with the whole kit (or [param skills]) on [param cell] of the current floor.
func _boss(cell: Vector2i, kind: StringName = &"enemy.storm_dragon", skills: Array[SkillDef] = []) -> Entity:
	var room := BossRoom.new()
	room.template = DB.get_def(kind) as EntityTemplate
	room.level = 50
	room.room_index = 1
	room.room = Rect2i(cell, Vector2i.ONE)
	room.skills = skills if not skills.is_empty() else DB.config.bosses.skills.duplicate()
	var boss := Bosses.make_boss(_fx.run, _fx.run.current_floor, room)
	_fx.run.current_floor.boss = room
	# DECISIONS UL16: a floor boss sleeps until the party sees it; these tests meet a boss in sight.
	if boss != null:
		boss.seen = true
	return boss


# --- damaging ground -----------------------------------------------------------------------------------------------


func test_hellfire_s_data() -> void:
	var effect := _hellfire()
	assert_not_null(effect, "Hellfire leaves a hazard")
	assert_eq(effect.template.id, &"prop.hazard_hellfire")
	assert_eq(effect.rounds, 4)
	assert_eq(effect.damage, 8.0)
	assert_eq(effect.element.id, &"element.fire")
	assert_false(effect.template.blocks_movement, "it never blocks a step")
	assert_eq(effect.template.faction, Enums.Faction.NEUTRAL)
	assert_true(_kit(&"skill.e.hellfire_ground").is_offensive(), "the AI casts it as an attack")


func test_the_ground_burns_the_party_at_a_turn_s_start_and_fades() -> void:
	var dfloor := _fx.open_arena(9, 9, Vector2i(4, 4))
	var hero := _fx.run.player
	var caster := _fx.spawn(&"enemy.goblin", Vector2i(1, 1))
	var effect := _hellfire()
	var cells: Array[Vector2i] = [Vector2i(4, 4), Vector2i(5, 4)]
	var placed := Hazards.place(_fx.run, dfloor, cells, effect.template, 2, 6.0, effect.element, caster,
			_kit(&"skill.e.hellfire_ground"))
	assert_eq(placed.size(), 2)
	# The caster goes, so only the fire hurts the hero (a gone caster's fire burns on, as a dead caster's DoT does).
	_fx.run.factory.despawn(caster, true)
	assert_eq(Hazards.of_floor(dfloor).size(), 2)
	assert_not_null(Hazards.at(dfloor, Vector2i(4, 4)))
	assert_true(dfloor.is_free(Vector2i(5, 4)), "the ground blocks nothing")
	hero.stats.hp.set_current(hero.stats.hp.maximum())
	var before := hero.stats.hp.current
	assert_eq(_fx.wait_rounds(1), 1)
	assert_true(hero.stats.hp.current < before, "the hero ended the round in the fire (%.1f)" % hero.stats.hp.current)
	assert_eq(Hazards.at(dfloor, Vector2i(4, 4)).hazard.rounds_left, 1, "a round burnt down")
	var after_one := hero.stats.hp.current
	assert_eq(_fx.wait_rounds(1), 1)
	assert_true(hero.stats.hp.current < after_one, "a second round, a second burn")
	assert_eq(Hazards.of_floor(dfloor).size(), 0, "two rounds, then gone")
	var despawns := RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.DESPAWN)
	assert_eq(despawns.size(), 2, "each prop's DESPAWN")
	var settled := hero.stats.hp.current
	_fx.wait_rounds(1)
	assert_true(hero.stats.hp.current >= settled, "no more fire")


func test_the_ground_spares_its_caster_s_side_and_renews_instead_of_stacking() -> void:
	var dfloor := _fx.open_arena(9, 9, Vector2i(1, 1))
	var caster := _fx.spawn(&"enemy.goblin", Vector2i(7, 7))
	var ally := _fx.spawn(&"enemy.goblin", Vector2i(4, 4))
	var effect := _hellfire()
	var cells: Array[Vector2i] = [Vector2i(4, 4)]
	Hazards.place(_fx.run, dfloor, cells, effect.template, 3, 6.0, effect.element, caster, null)
	var before := ally.stats.hp.current
	Hazards.on_turn_start(_fx.run, ally)
	assert_eq(ally.stats.hp.current, before, "a monster's fire spares the monsters")
	Hazards.place(_fx.run, dfloor, cells, effect.template, 2, 9.0, effect.element, caster, null)
	assert_eq(Hazards.of_floor(dfloor).size(), 1, "one prop a cell")
	var hazard := Hazards.at(dfloor, Vector2i(4, 4)).hazard
	assert_eq(hazard.rounds_left, 3, "the longer of the two")
	assert_eq(hazard.damage, 9.0, "the newer damage")
	var walls: Array[Vector2i] = [Vector2i(0, 0)]
	assert_eq(Hazards.place(_fx.run, dfloor, walls, effect.template, 2, 6.0, effect.element, caster, null).size(), 0,
			"never on a wall")


func test_a_cast_of_hellfire_sets_its_area_ablaze_with_the_caster_s_factors() -> void:
	var dfloor := _fx.open_arena(11, 11, Vector2i(5, 5))
	var boss := _boss(Vector2i(1, 1), &"enemy.juggernaut", [_kit(&"skill.e.hellfire_ground")] as Array[SkillDef])
	boss.brain.alert_to(_fx.run.player.cell)
	var action := boss.brain.cast_at(_kit(&"skill.e.hellfire_ground"), _fx.run.player.cell)
	assert_eq(action.validate(_fx.run, boss), "", "a valid cast")
	action.execute(_fx.run, boss)
	var burning := Hazards.of_floor(dfloor)
	assert_eq(burning.size(), 9, "a blast of radius 1: nine cells")
	var factor := DamageFactorPassive.total_factor(boss)
	assert_true(factor > 1.0, "a level-50 boss hits harder than its kind's base")
	assert_eq(burning[0].hazard.damage, 8.0 * factor, "8 a turn × the boss's factors")
	assert_eq(burning[0].hazard.source_id, boss.id)
	assert_eq(burning[0].hazard.rounds_left, 4)


# --- the boss's behaviour ------------------------------------------------------------------------------------------


func test_the_boss_buffs_summons_attacks_blinks_then_strikes() -> void:
	_fx.open_arena(15, 9, Vector2i(2, 4))
	var boss := _boss(Vector2i(8, 4))
	var brain := boss.brain
	brain.alert_to(_fx.run.player.cell)
	var order: Array[StringName] = []
	for _i in 4:
		var action := brain.decide()
		assert_true(action is UseSkillAction, "a skill each time (%s)" % action)
		var skill := (action as UseSkillAction).skill
		order.append(skill.id)
		boss.skills.start_cooldown(skill, _fx.run.turns.round_index)
	# The Storm Dragon's own skills (its breath, its arc) come first in its list, then the kit's.
	assert_eq(order[0], &"skill.e.dark_ascension", "first it buffs itself")
	assert_eq(order[1], &"skill.e.summon_shadows", "then it calls its minions")
	for i in [2, 3]:
		var attack := DB.get_def(order[i]) as SkillDef
		assert_true(attack.is_offensive() and not attack.is_basic, "then its attacks (%s)" % order[i])
	# Everything on cooldown, far from the hero: it blinks beside it when it can, else it closes in.
	for skill: SkillDef in boss.skills.available():
		if not skill.is_basic:
			boss.skills.start_cooldown(skill, _fx.run.turns.round_index)
	var last := brain.decide()
	assert_false(last is UseSkillAction and (last as UseSkillAction).skill.is_basic, "no basic attack from afar")
	# Beside the hero with every skill cooling down: its basic attack.
	_fx.run.current_floor.occupancy.move(boss, Vector2i(3, 4))
	brain.refresh()
	var strike := brain.decide()
	assert_true(strike is UseSkillAction and (strike as UseSkillAction).skill.is_basic, "adjacent: it strikes")


func test_the_boss_keeps_at_most_four_summons() -> void:
	_fx.open_arena(15, 9, Vector2i(2, 4))
	var summon := _kit(&"skill.e.summon_shadows")
	var boss := _boss(Vector2i(8, 4), &"enemy.juggernaut", [summon] as Array[SkillDef])
	boss.brain.alert_to(_fx.run.player.cell)
	for i in 4:
		var imp := _fx.spawn(&"enemy.shadow_imp", Vector2i(10 + i % 3, 2 + i), {"summoner_id": boss.id,
			"is_summon": true})
		imp.is_summon = true
		imp.summoner_id = boss.id
	var action := boss.brain.decide()
	assert_false(action is UseSkillAction and (action as UseSkillAction).skill == summon, "four stand: no more")
