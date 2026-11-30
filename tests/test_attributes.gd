extends TestCase
## Milestone 17's attributes and stats (DECISIONS AT2 to AT13, AT20; ARCHITECTURE §36.9): the derivations, the formula
## by attribute, Spell Power, Crit Chance and Crit Damage, Armour's floor and order, the regeneration stores and
## resting, Gold Find's rounding, Sneak Damage, two points a level over five attributes and the respec, and the
## members' five-way allocator.

const STR := &"stat.str"
const VIT := &"stat.vit"

var _fx: CombatFixture


func before_each() -> void:
	_fx = CombatFixture.make()


func after_each() -> void:
	_fx.dispose()
	_fx = null


func _game() -> GameConfig:
	return DB.config


func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


# A flat modifier of [param amount] on [param def] of [param e] (created at 0 when the block lacks it).
static func _give(e: Entity, def: StatDef, amount: float) -> StatModifier:
	var modifier := StatModifier.new(amount)
	e.stats.stat(def).add_modifier(modifier)
	return modifier


# A monster whose block also lists [param extra] ({StatDef: value}).
func _monster_with(extra: Dictionary, max_hp: float = 100.0) -> Entity:
	var template := _fx.monster_template(max_hp, {}, "Brute")
	for def: StatDef in extra:
		var entry := StatEntry.new()
		entry.stat = def
		entry.value = float(extra[def])
		template.stat_block.stats.append(entry)
	return _fx.run.factory.spawn(template, Vector2i(5, 5))


# --- Derivations (AT2, AT4) -------------------------------------------------------------------------------------------

func test_the_player_block_derives_health_mana_and_regen() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	for def: StatDef in [game.stat_strength, game.stat_dexterity, game.stat_intellect, game.stat_willpower,
			game.stat_vitality]:
		assert_near(hero.stats.value(def), 5.0, 0.0001, "%s starts at 5 (AT18)" % def.display_name)
	assert_near(hero.stats.hp.maximum(), 50.0, 0.0001, "30 + STR 5 x 1 + VIT 5 x 3 (the block's 30 since AT27)")
	assert_near(hero.stats.hp.current, 50.0, 0.0001, "full")
	assert_near(hero.stats.mana.maximum(), 15.0, 0.0001, "10 + INT 5 x 1 (step 4)")
	assert_near(hero.stats.value(game.stat_mana_regen), 2.5, 0.0001, "1.25 + WIL 5 x 0.25 (step 4)")
	assert_near(hero.stats.derived_amount(game.stat_max_health), 20.0)
	assert_near(hero.stats.derived_amount(game.stat_max_mana), 5.0)
	assert_near(hero.stats.value(game.stat_attack), 4.0)


func test_the_derivations_are_data() -> void:
	var rates := {}
	for derivation: StatDerivation in _game().rules.derivations:
		rates[String(derivation.source.id) + ">" + String(derivation.target.id)] = derivation.per_point
	assert_eq(rates, {"stat.str>stat.maxhp": 1.0, "stat.vit>stat.maxhp": 3.0, "stat.int>stat.maxmana": 1.0,
			"stat.wil>stat.mana_regen": 0.25})
	var rules := _game().rules
	# Milestone 22 step 5 (DECISIONS LV22): spells 5 % a point of Intellect, heals 5 % of Willpower.
	assert_eq([rules.str_pct, rules.dex_pct, rules.int_pct, rules.wil_heal_pct, rules.dex_crit_pct],
			[0.04, 0.04, 0.05, 0.05, 0.01])
	assert_eq(_game().progression.skill_points_per_level, 2, "two points a level (AT3)")
	assert_near((_game().stat_evasion).max_value, 0.5, 0.0001, "Evasion's cap (AT9)")


func test_a_derivation_follows_its_source_and_heals_the_rise() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	hero.stats.hp.set_current(10.0)
	var bonus := _give(hero, game.stat_vitality, 2.0)
	assert_near(hero.stats.hp.maximum(), 56.0, 0.0001, "+2 Vitality = +6 Max Health")
	assert_near(hero.stats.hp.current, 16.0, 0.0001, "the rise heals as much (G10)")
	hero.stats.stat(game.stat_vitality).remove_modifier(bonus)
	assert_near(hero.stats.hp.maximum(), 50.0)
	hero.stats.stat(game.stat_willpower).base_value += 4.0
	assert_near(hero.stats.value(game.stat_mana_regen), 3.5, 0.0001, "WIL 9 x 0.25 + 1.25")
	hero.stats.stat(game.stat_strength).add_modifier(StatModifier.new(-10.0))
	assert_near(hero.stats.value(game.stat_strength), 0.0, 0.0001, "clamped at 0")
	assert_near(hero.stats.hp.maximum(), 45.0, 0.0001, "the clamped value derives: STR 0 adds nothing")


func test_an_enemy_without_attributes_gets_no_derivation() -> void:
	var brute := _monster_with({})
	var game := _game()
	assert_near(brute.stats.hp.maximum(), 100.0)
	_give(brute, game.stat_vitality, 5.0)
	assert_near(brute.stats.hp.maximum(), 100.0, 0.0001, "a stat its block never listed derives nothing (AT4)")
	assert_near(brute.stats.derived_amount(game.stat_max_health), 0.0)


# --- What scales with what (AT6, AT7, AT10) ---------------------------------------------------------------------------

func test_a_basic_attack_scales_with_its_weapon() -> void:
	var hero := _fx.spawn_player()
	hero.equipment = Equipment.new(hero)
	var fists := _skill(&"skill.fists")
	assert_eq(CombatFormulas.weapon_attribute(hero), Enums.Scaling.STRENGTH, "nothing in hand: Strength")
	assert_eq(CombatFormulas.resolve(hero, fists), Enums.Scaling.STRENGTH)
	hero.equipment.equip(DB.item(&"item.shortbow"), Enums.EquipSlot.RIGHT_HAND)
	assert_eq(CombatFormulas.weapon_attribute(hero), Enums.Scaling.DEXTERITY, "a bow is a Dexterity weapon")
	assert_eq(CombatFormulas.resolve(hero, hero.skills.basic_attack()), Enums.Scaling.DEXTERITY)
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.shoot")), Enums.Scaling.DEXTERITY,
			"the bow's shot (not a basic attack) names Dexterity in the data")
	hero.equipment.equip(DB.item(&"item.sword"), Enums.EquipSlot.RIGHT_HAND)
	assert_eq(CombatFormulas.resolve(hero, hero.skills.basic_attack()), Enums.Scaling.STRENGTH)
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.fireball")), Enums.Scaling.INTELLECT, "a spell")
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.heal"), true), Enums.Scaling.WILLPOWER, "a heal")
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.aimedshot")), Enums.Scaling.DEXTERITY, "named in the data")
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.shieldbash")), Enums.Scaling.STRENGTH)
	assert_eq(CombatFormulas.resolve(hero, _skill(&"skill.sting")), Enums.Scaling.DEXTERITY, "from spells.tsv")
	assert_eq(CombatFormulas.resolve(hero, null), Enums.Scaling.NONE)
	hero.equipment.clear()


func test_the_formula_by_attribute_with_spell_power() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	hero.stats.stat(game.stat_dexterity).base_value = 10.0
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.DEXTERITY, true), 14.0, 0.0001, "(6 + 4) x 1.4")
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.STRENGTH, true), 12.0, 0.0001, "(6 + 4) x 1.2")
	_give(hero, game.stat_spell_power, 3.0)
	var fireball := _skill(&"skill.fireball")
	# Milestone 22 step 5 (DECISIONS LV22): spells scale 5 % a point of Intellect (Intellect 5: x1.25).
	assert_near(CombatFormulas.outgoing(hero, 8.0, fireball, false), 13.75, 0.0001, "(8 + 3 Spell Power) x 1.25")
	assert_near(CombatFormulas.outgoing(hero, 8.0, fireball, false, false), 10.0, 0.0001, "no Spell Power off a cast")
	assert_near(CombatFormulas.outgoing(hero, 8.0, Enums.Scaling.STRENGTH, false), 9.6, 0.0001,
			"Spell Power adds to spells only")
	assert_near(CombatFormulas.outgoing(hero, 8.0, Enums.Scaling.NONE, false), 8.0, 0.0001, "NONE never scales")


func test_crit_chance_and_crit_damage_add_to_the_skill() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	var sword := _skill(&"skill.swordbasic")
	assert_near(CombatFormulas.crit_chance(hero, sword), 0.1, 0.0001, "5 % + DEX 5 x 1 %")
	assert_near(CombatFormulas.crit_multiplier(hero, sword), 2.0)
	_give(hero, game.stat_crit, 0.05)
	_give(hero, game.stat_crit_damage, 0.5)
	assert_near(CombatFormulas.crit_chance(hero, sword), 0.15, 0.0001, "+ Crit Chance 5 %")
	assert_near(CombatFormulas.crit_multiplier(hero, sword), 2.5, 0.0001, "x2 + 0.5")
	_give(hero, game.stat_crit_damage, -5.0)
	assert_near(CombatFormulas.crit_multiplier(hero, sword), 1.0, 0.0001, "never below x1")


func test_a_crit_lands_with_crit_damage() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	_give(hero, game.stat_crit, 1.0)
	_give(hero, game.stat_crit_damage, 0.5)
	var dummy := _fx.spawn_monster(Vector2i(3, 2))
	var sword := _skill(&"skill.swordbasic")
	hero.skills.default_basic = sword
	CastExecutor.execute(_fx.run, hero, CastPlan.at_entity(sword, dummy), false)
	var hit := CombatFormulas.outgoing(hero, 6.0, sword, true)
	assert_near(dummy.stats.hp.current, 100.0 - hit * 2.5, 0.0001, "a sure crit at x2.5")
	var preview := _fx.run.damage.preview(hero, sword, dummy)
	assert_near(preview.y, hit * 2.5, 0.0001, "the preview's crit uses Crit Damage")


func test_heals_scale_with_willpower_and_items_do_not() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	hero.stats.stat(game.stat_willpower).base_value = 10.0
	var heal := _skill(&"skill.heal")
	var ctx := EffectContext.new(_fx.run, hero, heal, null, false)
	# Milestone 22 step 5 (DECISIONS LV22): heals 5 % a point of Willpower.
	assert_near(HealEffect.scaled_amount(ctx, 15.0), 22.5, 0.0001, "15 x (1 + WIL 10 x 5 %)")
	ctx.from_item = true
	assert_near(HealEffect.scaled_amount(ctx, 15.0), 15.0, 0.0001, "an item use does not scale (GU29)")


func test_a_burn_scales_with_the_attribute_that_applied_it() -> void:
	var hero := _fx.spawn_player()
	var target := _fx.spawn_monster(Vector2i(5, 2))
	hero.stats.stat(_game().stat_dexterity).base_value = 10.0
	_fx.condition(target, &"cond.burn", 1, hero, Enums.Scaling.DEXTERITY)
	target.conditions.tick()
	assert_near(target.stats.hp.current, 100.0 - 2.0 * 1.4, 0.0001, "2 Fire x (1 + DEX 10 x 4 %)")
	var plain := _fx.spawn_monster(Vector2i(6, 2))
	_fx.condition(plain, &"cond.burn", 1, hero)
	plain.conditions.tick()
	assert_near(plain.stats.hp.current, 98.0, 0.0001, "applied by nothing that scales: unscaled")


# --- Armour (AT8) -----------------------------------------------------------------------------------------------------

func test_armour_cuts_a_share_of_physical_hits() -> void:
	# Milestone 17 step 4 (AT8 as tuned): each point takes 5 % of a physical hit (GameRules.armour_pct).
	var brute := _monster_with({_game().stat_armour: 3.0})
	var slashing := _element(&"element.slashing")
	assert_near(CombatFormulas.armour_cut(brute), 0.15, 0.0001, "3 points x 5 %")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 10.0, slashing))
	assert_near(brute.stats.hp.current, 91.5, 0.0001, "10 less 15 %")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 0.5, slashing))
	assert_near(brute.stats.hp.current, 91.0, 0.0001, "a hit below 1 is untouched")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 10.0, _element(&"element.fire")))
	assert_near(brute.stats.hp.current, 81.0, 0.0001, "fire is not physical")
	var tick := CombatFixture.hit(null, brute, 10.0, slashing)
	tick.is_dot = true
	_fx.run.damage.apply(tick)
	assert_near(brute.stats.hp.current, 71.0, 0.0001, "damage over time ignores Armour")
	var sure := CombatFixture.hit(null, brute, 10.0, slashing)
	sure.true_damage = true
	_fx.run.damage.apply(sure)
	assert_near(brute.stats.hp.current, 61.0, 0.0001, "true damage ignores Armour")


func test_armour_takes_at_most_half_a_hit_and_never_its_last_point() -> void:
	var brute := _monster_with({_game().stat_armour: 20.0})
	var slashing := _element(&"element.slashing")
	assert_near(CombatFormulas.armour_cut(brute), 0.5, 0.0001, "capped at half (GameRules.armour_cap)")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 10.0, slashing))
	assert_near(brute.stats.hp.current, 95.0, 0.0001, "10 less half")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 1.5, slashing))
	assert_near(brute.stats.hp.current, 94.0, 0.0001, "1.5 keeps its last point")


func test_armour_comes_after_the_guard_and_before_the_resistance() -> void:
	var brute := _monster_with({_game().stat_armour: 3.0})
	var slashing := _element(&"element.slashing")
	brute.stats.resistance_stat(slashing).add_modifier(StatModifier.new(0.5))
	_fx.condition(brute, &"cond.shield", 2)
	var guard := DamageService.guard_reduction(brute)
	assert_true(guard > 0.0, "Guarded cuts the hit")
	_fx.run.damage.apply(CombatFixture.hit(null, brute, 20.0, slashing))
	assert_near(brute.stats.hp.current, 100.0 - (20.0 - guard) * 0.85 * 0.5, 0.0001, "(20 - guard) less 15 %, x 50 %")
	var hero := _fx.spawn_player()
	var sword := _skill(&"skill.swordbasic")
	var preview := _fx.run.damage.preview(hero, sword, brute)
	var hit := CombatFormulas.outgoing(hero, 6.0, sword, true)
	assert_near(preview.x, (hit - guard) * 0.85 * 0.5, 0.0001, "the preview includes Armour (AT8)")


# --- Regeneration and resting (AT11) ----------------------------------------------------------------------------------

func test_health_regen_ticks_into_a_store_and_resting_follows_it() -> void:
	var fx := RunFixture.make()
	fx.open_arena(9, 9, Vector2i(4, 4))
	var hero := fx.run.player
	var game := _game()
	hero.stats.hp.set_current(hero.stats.hp.maximum() - 3.0)
	assert_eq(fx.run.queries.rest_reason(), RunQueries.REST_FULL_REASON, "only mana regenerates, and it is full")
	assert_false(fx.run.queries.rest_wanted())
	_give(hero, game.stat_hp_regen, 4.0)
	assert_true(fx.run.queries.rest_wanted(), "health is below its maximum and regenerates")
	assert_eq(fx.run.queries.rest_reason(), "")
	var hp := hero.stats.hp.current
	fx.wait_rounds(2)
	assert_near(hero.stats.hp.current, hp, 0.0001, "0.8 gathered")
	fx.wait_rounds(1)
	assert_near(hero.stats.hp.current, hp + 1.0, 0.0001, "+1 at 1.2")
	fx.wait_rounds(7)
	assert_near(hero.stats.hp.current, hp + 3.0, 0.0001, "never above the maximum")
	assert_eq(fx.run.queries.rest_reason(), RunQueries.REST_FULL_BOTH_REASON)
	hero.stats.stat(game.stat_mana_regen).add_modifier(StatModifier.new(-50.0))
	assert_eq(fx.run.queries.rest_reason(), RunQueries.REST_FULL_HEALTH_REASON)
	hero.stats.stat(game.stat_hp_regen).add_modifier(StatModifier.new(-50.0))
	assert_eq(fx.run.queries.rest_reason(), RunQueries.REST_NO_REGEN_REASON, "Nothing regenerates.")
	assert_eq(RunQueries.REST_NO_REGEN_REASON, "Nothing regenerates.")
	fx.dispose()


# --- Gold Find (AT13) and Sneak Damage (AT12) -------------------------------------------------------------------------

func test_gold_find_rounds_half_to_even_after_the_roll() -> void:
	var hero := _fx.spawn_player()
	var game := _game()
	assert_eq(_fx.run.found_gold(15), 15, "no Gold Find")
	_give(hero, game.stat_gold_find, 0.1)
	assert_eq(_fx.run.found_gold(5), 6, "5.5 -> 6")
	assert_eq(_fx.run.found_gold(15), 16, "16.5 -> 16")
	assert_eq(_fx.run.found_gold(25), 28, "27.5 -> 28")
	assert_eq(_fx.run.add_found_gold(0), 0)
	var purse := hero.purse
	var stacks: Array[ItemStack] = [ItemStack.new(game.gold_item, 20)]
	var result := ItemPiles.take_into_bag(_fx.run, hero, stacks, 0, hero.cell)
	assert_eq(hero.purse, purse + 22, "a pickup's gold is found gold")
	assert_eq(int((result["taken"] as Array)[0]["count"]), 22, "the line counts what reached the purse")
	assert_true((result["left"] as Array).is_empty(), "the pile is gone")
	assert_eq(_fx.run.add_gold(20), 20, "add_gold stays plain (withdrawals, rewards)")


func test_sneak_damage_adds_to_the_sneak_factor() -> void:
	var hero := _fx.spawn_player()
	var rules := StealthRules.new()
	assert_near(Stealth.sneak_factor(rules, hero), 2.0)
	_give(hero, _game().stat_sneak, 0.25)
	assert_near(Stealth.sneak_factor(rules, hero), 2.25, 0.0001, "x2 + 0.25")
	assert_near(Stealth.sneak_factor(rules, null), 2.0)


# --- Points (AT3, AT20) -----------------------------------------------------------------------------------------------

func test_two_points_a_level_over_five_attributes_and_the_respec() -> void:
	var fx := RunFixture.make()
	var hero := fx.run.player
	var game := _game()
	var profile := fx.run.profile
	var before := profile.skill_points
	var level := profile.level
	while profile.level == level:
		fx.run.experience.grant(10)
	assert_eq(profile.skill_points - before, 2 * (profile.level - level), "a level gives two points (AT3)")
	profile.skill_points = 5
	var hp_max := hero.stats.hp.maximum()
	var regen := hero.stats.value(game.stat_mana_regen)
	assert_eq(fx.run.points.allocate({&"willpower": 2, &"vitality": 3}), "")
	assert_eq([profile.willpower, profile.vitality, profile.skill_points], [2, 3, 0])
	assert_near(hero.stats.hp.maximum(), hp_max + 9.0, 0.0001, "VIT +3 = +9 Max Health")
	assert_near(hero.stats.value(game.stat_mana_regen), regen + 0.5, 0.0001, "WIL +2 = +0.5 Mana Regen")
	assert_eq(fx.run.points.check({&"luck": 1}), "Unknown attribute: luck.")
	assert_eq(fx.run.points.refundable(), 5)
	assert_eq(fx.run.points.respec(), 5)
	assert_eq([profile.willpower, profile.vitality, profile.skill_points], [0, 0, 5])
	assert_near(hero.stats.hp.maximum(), hp_max, 0.0001, "the respec takes the derived Max Health back")
	fx.dispose()


func test_a_rebuilt_hero_keeps_its_five_allocations() -> void:
	var profile := RunFixture.kit_profile()
	profile.strength = 1
	profile.dexterity = 2
	profile.intellect = 3
	profile.willpower = 4
	profile.vitality = 5
	var fx := RunFixture.make(RunFixture.SEED, profile)
	var hero := fx.run.player
	var game := _game()
	var bases: Array[float] = []
	for def: StatDef in [game.stat_strength, game.stat_dexterity, game.stat_intellect, game.stat_willpower,
			game.stat_vitality]:
		bases.append(hero.stats.stat(def).base_value)
	assert_eq(bases, [7.0, 8.0, 9.0, 10.0, 11.0] as Array[float],
			"5 + the Human's 1 + each allocation (gear adds its modifiers)")
	assert_near(hero.stats.hp.current, hero.stats.hp.maximum(), 0.0001, "built full")
	var restored := PlayerProfile.from_dict(profile.to_dict())
	assert_eq([restored.willpower, restored.vitality], [4, 5], "the save keeps them")
	fx.dispose()


func test_the_members_allocator_spreads_over_five_attributes() -> void:
	var focus := FocusBuildDef.new()
	focus.strength = 2
	focus.vitality = 2
	focus.dexterity = 1
	assert_eq(focus.main_attribute(), &"strength", "ties keep STR first")
	assert_eq(focus.ratio_text(), "STR 2 : VIT 2 : DEX 1", "the shares' order (UI_DESIGN 29.4)")
	var member := CompanionRecord.new()
	member.level = 4
	var spent := PointAllocator.spend(member, focus, 5)
	assert_eq(spent, [&"strength", &"vitality", &"dexterity", &"strength", &"vitality"] as Array[StringName])
	assert_eq(member.points_spent(), 5)
	assert_true(PointAllocator.reset_if_off(member, focus, 2), "level 4 owes 6 points at two a level")
	assert_eq([member.strength, member.dexterity, member.vitality], [3, 1, 2], "re-spread: STR 3 : DEX 1 : VIT 2")
	assert_false(PointAllocator.reset_if_off(member, focus, 2), "nothing to do the second time")
	var rookie := CompanionRecord.new()
	assert_false(PointAllocator.reset_if_off(rookie, focus, 2), "a level-1 member owes nothing")
	assert_eq(MemberBuilder.points_text([&"strength", &"strength"] as Array[StringName]), " (Strength +2)")
	assert_eq(MemberBuilder.points_text([&"willpower", &"vitality"] as Array[StringName]),
			" (Willpower +1, Vitality +1)")
	assert_eq(MemberBuilder.points_text([] as Array[StringName]), "")
