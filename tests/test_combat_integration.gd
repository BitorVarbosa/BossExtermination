extends TestCase
## The combat module against its real neighbours (no fakes but M10's hand-built run): a Fireball cast through M7's
## UseSkillAction, CastValidator and CastExecutor; the Fire Staff and a Max Health ring through M8's Equipment
## (DECISIONS G10, G23); an enemy turn decided by M9's EnemyBrain; a kill's drop picked up by M5's MoveAction; and a
## Respec Potion through M8's UseItemAction. They pin the contracts between the modules: what a request carries, where
## the feedback nests (ARCHITECTURE §6.2), and what each side leaves to the other.

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 5))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


func _equip_the_hero() -> void:
	_hero.inventory = Inventory.new(25)
	_hero.equipment = Equipment.new(_hero)


# The kinds of [param list], for readable failures.
static func _kind_names(list: Array[VisualEvent]) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in list:
		out.append(ev.kind_name())
	return out


func test_a_fireball_cast_nests_its_hits_under_the_projectile() -> void:
	var fireball := _skill(&"skill.fireball")
	_hero.skills.add_available(fireball)
	var goblin := _fx.spawn_monster(Vector2i(6, 5), 100.0, {}, "Goblin")
	var rat := _fx.spawn_monster(Vector2i(6, 6), 100.0, {}, "Rat")
	_fx.events()
	var chance := CombatFormulas.crit_chance(_hero, fireball)
	assert_near(chance, 0.15, 0.0001, "10 % + Dexterity 5 x 1 % (G7)")
	var shadow := SeededRng.new(_fx.run.combat_rng.get_state())
	var goblin_crit := shadow.chance(chance)
	var rat_crit := shadow.chance(chance)
	var action := UseSkillAction.new(fireball, CastPlan.single(fireball, goblin.cell))
	assert_eq(action.validate(_fx.run, _hero), "")
	action.execute(_fx.run, _hero)
	assert_eq(_fx.run.recorder.cast_depth(), 0, "the cast scope closed")
	assert_eq(_fx.run.combat_rng.get_state(), shadow.get_state(), "one crit draw per target, in target order")
	assert_near(_hero.stats.mana.current, 10.0, 0.0001, "5 mana spent")
	var batch := _fx.run.recorder.take_batch()
	assert_eq(_kind_names(batch.events), PackedStringArray(["CAST", "PROJECTILE"]),
		"the cast's marker, then everything nests under the projectile")
	var missile := batch.events[batch.events.size() - 1]
	assert_eq(missile.kind, Enums.VisualKind.PROJECTILE)
	var numbers := CombatFixture.of_kind(missile.impacts, Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 2)
	# Milestone 22 step 5 (DECISIONS LV22): 8 x (1 + Intellect 5 x 5 %) = 10, an area spell's 70 % to each target.
	var goblin_hit := 7.0 * (2.0 if goblin_crit else 1.0)
	var rat_hit := 7.0 * (2.0 if rat_crit else 1.0)
	assert_eq(numbers[0].entity_id, goblin.id, "the aim cell first (y then x)")
	assert_near(numbers[0].amount, goblin_hit, 0.0001, "8 x (1 + Intellect 5 x 5 %) x 70 %, crit x2")
	assert_eq(numbers[0].int_value, 1 if goblin_crit else 0)
	assert_near(numbers[1].amount, rat_hit, 0.0001)
	assert_near(goblin.stats.hp.current, 100.0 - goblin_hit, 0.0001)
	assert_near(rat.stats.hp.current, 100.0 - rat_hit, 0.0001)
	var logs := CombatFixture.log_texts(missile.impacts)
	var goblin_part := "the Goblin for %s%s" % [CombatText.number_text(goblin_hit), " (critical)" if goblin_crit else ""]
	var rat_part := "the Rat for %s%s" % [CombatText.number_text(rat_hit), " (critical)" if rat_crit else ""]
	assert_eq(logs, PackedStringArray(["Your Fireball hits %s and %s." % [goblin_part, rat_part],
			"The Goblin is burning (Burn ×2).", "The Rat is burning (Burn ×2)."]),
			"one line for the blast (UI_DESIGN 8.5 rule 5), then M6's condition lines (M7 writes none)")
	assert_eq(CombatFixture.popup_texts(missile.impacts), PackedStringArray(["Burn ×2", "Burn ×2"]))
	assert_eq(goblin.conditions.stacks_of(DB.get_def(&"cond.burn") as ConditionDef), 2)
	assert_eq(goblin.conditions.instances()[0].source_id, _hero.id, "the caster is the applier (E13)")


func test_a_burn_from_the_cast_ticks_for_its_applier() -> void:
	var fireball := _skill(&"skill.fireball")
	_hero.skills.add_available(fireball)
	var goblin := _fx.spawn_monster(Vector2i(6, 5), 100.0, {}, "Goblin")
	CastExecutor.execute(_fx.run, _hero, CastPlan.single(fireball, goblin.cell), false)
	var after_cast := goblin.stats.hp.current
	var dealt := _fx.run.tracker.damage_dealt
	_fx.events()
	goblin.conditions.tick()
	# DECISIONS AT6: the hero's Intellect scales its burn like its Fireball (here +20 %: 4.8, logged as 5).
	var scale := 1.0 + CombatFormulas.scaling(_hero, Enums.Scaling.INTELLECT)
	assert_near(scale, 1.25, 0.0001, "Intellect 5 x 5 % (milestone 22 step 5, LV22)")
	assert_near(goblin.stats.hp.current, after_cast - 4.0 * scale, 0.0001, "2 Fire x 2 stacks (Burn), scaled")
	assert_near(_fx.run.tracker.damage_dealt, dealt + 4.0 * scale, 0.0001, "the hero's damage (README E13)")
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["The Goblin takes 5 Fire damage (Burn)."]))


func test_the_fire_staff_grants_the_ward_and_takes_it_back() -> void:
	_equip_the_hero()
	var staff := DB.item(&"item.firestaff")
	var fireball := _skill(&"skill.fireball")
	_hero.purse += 2
	var handlers := _hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE)
	_hero.equipment.equip(staff, Enums.EquipSlot.LEFT_HAND)
	assert_eq(_hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), handlers + 1, "the Gold Fire Ward's handler")
	assert_eq(_hero.passives.granted().size(), 1)
	assert_near(_hero.stats.value(DB.config.stat_intellect), 8.0, 0.0001, "+3 Intellect")
	assert_true(_hero.skills.is_available(fireball), "the staff grants Fireball")
	assert_near(CombatFormulas.outgoing(_hero, 8.0, Enums.Scaling.INTELLECT, false), (8.0 + 3.0) * 1.4, 0.0001,
			"Intellect 8 x 5 % and the staff's Spell Power 3 (milestone 22 step 5, LV22: a staff's is its quality's Attack)")
	var drake := _fx.spawn_monster(Vector2i(4, 5), 40.0, {}, "Fire Drake")
	_fx.events()
	_fx.run.damage.apply(CombatFixture.hit(drake, _hero, 8.0, _element(&"element.fire")))
	assert_near(_hero.stats.hp.current, 50.0, 0.0001, "warded")
	assert_eq(_hero.purse, 1, "for one gold")
	assert_eq(CombatFixture.popup_texts(_fx.events()), PackedStringArray(["Warded", "-1 Gold"]))
	_hero.equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	assert_eq(_hero.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), handlers, "revoked exactly (G23)")
	assert_eq(_hero.passives.granted().size(), 0)
	assert_near(_hero.stats.value(DB.config.stat_intellect), 5.0, 0.0001)
	_fx.run.damage.apply(CombatFixture.hit(drake, _hero, 8.0, _element(&"element.fire")))
	assert_near(_hero.stats.hp.current, 42.0, 0.0001, "unequipped: the fire lands")
	assert_eq(_hero.purse, 1)


func test_a_max_health_ring_heals_its_bonus_and_clamps_on_removal() -> void:
	_equip_the_hero()
	var hp := _hero.stats.hp
	hp.damage(2.0)
	var changes: Array[int] = [0]
	var count := func() -> void:
		changes[0] += 1
	hp.changed.connect(count)
	_hero.equipment.equip(DB.item(&"it.ringhp"), Enums.EquipSlot.LEFT_RING)
	assert_near(hp.maximum(), 58.0, 0.0001, "the ring's Max Health 8 beside its Armour 1 (AT16)")
	assert_near(hp.current, 56.0, 0.0001, "+8 max HP heals 8 (G10)")
	assert_eq(changes[0], 1, "one HP change for the equip (the run records one HP event)")
	_hero.equipment.unequip(Enums.EquipSlot.LEFT_RING)
	assert_near(hp.maximum(), 50.0)
	assert_near(hp.current, 50.0, 0.0001, "a falling maximum clamps")
	hp.changed.disconnect(count)


func test_an_enemy_turn_from_the_real_brain_hits_through_the_pipeline() -> void:
	var goblin := _fx.spawn_id(&"enemy.goblin", Vector2i(3, 5))
	_fx.events()
	var action := goblin.brain.decide()
	assert_not_null(action)
	assert_eq(action.validate(_fx.run, goblin), "", "the brain's decision validates")
	action.execute(_fx.run, goblin)
	# DECISIONS LV2 (milestone 22 step 1): the Claw's 5 × the Goblin's level factor (the fixture's hero has no level,
	# so no gap).
	var hit := 5.0 * DamageFactorPassive.total_factor(goblin)
	assert_near(_hero.stats.hp.current, 50.0 - hit, 0.0001, "Claw 5, no Attack bonus for enemies (G7)")
	var batch := _fx.run.recorder.take_batch()
	var lunges := CombatFixture.of_kind(batch.events, Enums.VisualKind.LUNGE)
	assert_eq(lunges.size(), 1, "a melee lunge: %s" % [_kind_names(batch.events)])
	var impacts := lunges[0].impacts
	assert_eq(PackedInt32Array(CombatFixture.kinds(impacts)), PackedInt32Array([Enums.VisualKind.NUMBER,
			Enums.VisualKind.SHAKE, Enums.VisualKind.FLASH, Enums.VisualKind.LOG]), "the hit plays at the apex")
	assert_eq(impacts[1].from, goblin.cell, "the hero shakes away from the goblin")
	assert_eq(impacts[3].text, "The Goblin's Claw hits you for %s." % CombatText.number_text(hit))
	assert_eq(impacts[3].tag, VisualEvent.TONE_DANGER)
	assert_near(_fx.run.tracker.damage_taken, hit, 0.0001)


func test_a_kill_drop_is_picked_up_by_the_next_step() -> void:
	_equip_the_hero()
	var rat := _fx.spawn_id(&"enemy.rat2", Vector2i(3, 5))
	# DECISIONS LV5 (milestone 22 step 1): its level's gold.
	var gold := MonsterLevels.gold_of(_fx.run, rat)
	_fx.run.damage.apply(CombatFixture.hit(_hero, rat, 100.0, null))
	assert_true(rat.is_corpse())
	var step := MoveAction.new(Vector2i(3, 5))
	assert_eq(step.validate(_fx.run, _hero), "", "neither the corpse nor the pile blocks (G17)")
	_fx.events()
	step.execute(_fx.run, _hero)
	assert_eq(_hero.purse, gold, "the rat's gold, into the purse (GU2)")
	assert_null(_fx.run.current_floor.occupancy.pile_at(Vector2i(3, 5)), "the emptied pile is gone")
	assert_true(CombatFixture.log_texts(_fx.events()).has("You pick up: %s." % ItemPiles.entry_text(DB.config.gold_item,
			gold)))


func test_a_respec_potion_refunds_through_skill_points() -> void:
	_equip_the_hero()
	var profile := _fx.run.profile
	var potion := DB.item(&"item.respec")
	_hero.inventory.add(potion, 1)
	var uid := _hero.inventory.stack_at(0).uid
	assert_eq(UseItemAction.new(uid).validate(_fx.run, _hero), "Nothing to refund.", "refused, never wasted (G4)")
	profile.skill_points = 2
	assert_eq(_fx.run.points.allocate({&"strength": 2}), "")
	assert_near(_hero.stats.value(DB.config.stat_strength), 7.0)
	var use := UseItemAction.new(uid)
	assert_eq(use.validate(_fx.run, _hero), "")
	use.execute(_fx.run, _hero)
	assert_eq(profile.skill_points, 2, "refunded")
	assert_eq(profile.strength, 0)
	assert_near(_hero.stats.value(DB.config.stat_strength), 5.0, 0.0001, "the live base too")
	assert_eq(_hero.inventory.count_of(potion), 0, "consumed")
