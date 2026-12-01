extends TestCase
## The bosses module's content (GDD §12.2, §12.3, §12.7; docs/build/CONTRACTS.md §10.7): Morvath's BossDef with his
## kit in AI order, his `when` conditions, his phase and his Expert rule; the BE Boss rank's numbers (967 HP and a
## damage factor of 2.771 at level 15); his skills' numbers; the Cursed Graveyard (573 HP at 13, Armor 2, Grave Rot,
## its guardians and rubble); Undead Rising's values; the three locked bosses of the Boss Selection; and the bosses
## module's content checks (ChecksBosses) on the shipped content and on broken definitions.


func _morvath() -> BossDef:
	return DB.hunt_boss(&"boss.morvath")


func _skill(id: StringName) -> SkillDef:
	return DB.skill(id)


func _damage(skill: SkillDef) -> DealDamageEffect:
	for effect: SkillEffect in skill.effects:
		if effect is DealDamageEffect:
			return effect as DealDamageEffect
	return null


func test_morvath_is_the_hunts_boss_with_his_lines() -> void:
	var boss := _morvath()
	assert_not_null(boss)
	assert_eq(boss.full_name(), "Morvath, the Lich King")
	assert_true(boss.selectable)
	assert_eq(boss.level_for(Enums.Mode.STANDARD), 15)
	assert_eq(boss.level_for(Enums.Mode.EXPERT), 20)
	assert_eq(boss.rank, Enums.Rank.BOSS)
	assert_eq(boss.gate, Enums.Gate.NONE, "Morvath can be fought at any time")
	assert_eq(boss.structure_count_for(Enums.Mode.STANDARD), 3)
	assert_eq(boss.structure_count_for(Enums.Mode.EXPERT), 4)
	assert_eq(boss.aggro_range, 8)
	assert_eq(boss.wake_rule, Enums.WakeRule.ON_SIGHT)
	assert_eq(boss.hunt_style, Enums.HuntStyle.SWARM)
	assert_true(boss.color.is_equal_approx(Color("#3BA7B5")), "necrotic teal-blue")
	assert_eq(boss.stage_lines.size(), 6)
	assert_eq(boss.stage_lines[3], "The dead hunt you now.")
	assert_eq(boss.victory_banner, "MORVATH FALLS")
	assert_eq(boss.victory_line, "The dead lie down again.")
	assert_true(boss.lore_line.length() <= 90)
	assert_true(boss.behavior is HuntBossBehavior)
	assert_eq(boss.template.id, &"enemy.morvath")
	assert_true(boss.template.boss_only, "his name takes no article in the log")
	assert_eq(boss.basic_skill.id, &"skill.morvath.grave_touch")
	assert_eq(boss.director_rules.size(), 1)
	assert_true(boss.director_rules[0] is UndeadRisingRule)


func test_his_resistances_are_poison_and_shadow_immune() -> void:
	var block := _morvath().template.stat_block
	var by_element := {}
	for entry: ResistanceEntry in block.resistances:
		by_element[entry.element.id] = entry.value
	assert_eq(by_element.get(&"element.poison"), 1.0)
	assert_eq(by_element.get(&"element.shadow"), 1.0)
	assert_eq(by_element.get(&"element.cold"), 0.5)
	assert_eq(by_element.get(&"element.holy"), -0.5)


func test_the_kit_runs_in_ai_order_with_its_when() -> void:
	var boss := _morvath()
	var ids: Array[StringName] = []
	for entry: BossKitEntry in boss.kit_for_phase(1):
		ids.append(entry.skill.id)
	assert_eq(ids, [&"skill.morvath.dark_ascension", &"skill.morvath.raise_skeletons", &"skill.morvath.necrotic_bolt",
			&"skill.morvath.grave_step"] as Array[StringName], "phase 1 has no Dark Blast")
	ids.clear()
	for entry: BossKitEntry in boss.kit_for_phase(2):
		ids.append(entry.skill.id)
	assert_eq(ids, [&"skill.morvath.dark_ascension", &"skill.morvath.raise_skeletons", &"skill.morvath.necrotic_bolt",
			&"skill.morvath.dark_blast", &"skill.morvath.grave_step"] as Array[StringName], "phase 2 adds Dark Blast")
	var kit := boss.kit_for_phase(2)
	assert_eq(kit[0].hero_within, 2, "Dark Ascension when the hero is within 2")
	assert_eq(kit[1].cooldown_for(1), 8, "Raise Skeletons cd 8")
	assert_eq(kit[1].cooldown_for(2), 5, "and 5 in phase 2")
	assert_eq(kit[1].max_summons, 4)
	assert_eq(kit[2].hero_at_least, 2, "the bolt is never point-blank")
	assert_true(kit[4].landing_in_leash, "Grave Step lands inside the Necropolis")
	assert_false(kit[2].when_holds(1))
	assert_true(kit[2].when_holds(2))
	assert_true(kit[0].when_holds(2))
	assert_false(kit[0].when_holds(3))


func test_his_phase_two_and_expert_rule() -> void:
	var boss := _morvath()
	assert_eq(boss.phases.size(), 1)
	var phase := boss.phase_def(2)
	assert_eq(phase.phase_name, "Lord of the Dead")
	assert_eq(phase.hp_at_or_below, 0.5)
	assert_eq(phase.banner, "THE DEAD ANSWER HIM")
	assert_eq(phase.on_enter, UndeadRising.GRAVEYARDS_RAISE)
	assert_eq(phase.on_enter_count, 3)
	assert_eq(boss.expert_rule, "Undying")
	assert_eq(boss.expert_passives.size(), 1)
	var undying := boss.expert_passives[0] as DeathWardPassive
	assert_not_null(undying)
	assert_eq(undying.revive_fraction, 0.5)
	assert_true(undying.requires_structure)
	assert_true(undying.cleanse_on_save)
	assert_eq(undying.recharge, Enums.WardRecharge.NEVER, "once per hunt")
	assert_eq(undying.popup_text, "MORVATH RISES AGAIN")


func test_the_boss_rank_gives_967_hp_and_a_boss_hit_of_27_7() -> void:
	var boss := _morvath()
	assert_eq(boss.max_health_at(15, DB.config), 967, "GDD §6.10: 161.2 × 6")
	assert_eq(boss.max_health_at(20, DB.config), 1264)
	assert_near(boss.damage_factor_at(15, DB.config), 2.771, 0.005, "one boss hit ÷ 10")
	assert_near(boss.damage_factor_at(20, DB.config), 3.469, 0.005)
	assert_near(boss.damage_factor_at(15, DB.config) * 10.0, 27.7, 0.05, "base 10 = one boss hit")


func test_his_skills_carry_the_gdd_numbers() -> void:
	var ascension := _skill(&"skill.morvath.dark_ascension")
	assert_eq(ascension.cooldown_turns, 8)
	assert_eq((ascension.effects[0] as ApplyConditionEffect).stacks, 6)
	assert_eq((ascension.effects[0] as ApplyConditionEffect).condition.id, &"cond.might")
	var raise := _skill(&"skill.morvath.raise_skeletons")
	assert_eq(raise.cooldown_turns, 8)
	var spawn := raise.effects[0] as SpawnMinionEffect
	assert_eq(spawn.count, 2)
	assert_eq(spawn.template.id, &"enemy.skeleton_spearman")
	var bolt := _skill(&"skill.morvath.necrotic_bolt")
	assert_eq(bolt.cooldown_turns, 2)
	assert_eq(bolt.all_steps()[0].max_range, 6)
	assert_true(bolt.all_steps()[0].requires_los)
	assert_eq(_damage(bolt).base_damage, 10.0)
	assert_eq(_damage(bolt).heal_fraction, 0.5, "drains 50 % of the HP removed")
	assert_eq(_damage(bolt).element.id, &"element.shadow")
	var blast := _skill(&"skill.morvath.dark_blast")
	assert_eq(blast.cooldown_turns, 3)
	assert_eq(_damage(blast).base_damage, 9.0)
	assert_true(blast.is_area(), "3×3")
	var step := _skill(&"skill.morvath.grave_step")
	assert_eq(step.cooldown_turns, 4)
	assert_eq(step.all_steps()[0].max_range, 10)
	assert_false(step.all_steps()[0].requires_los, "no line of sight needed")
	assert_true(HuntBossBehavior.is_blink(step))
	var touch := _skill(&"skill.morvath.grave_touch")
	assert_true(touch.is_basic)
	assert_eq(_damage(touch).base_damage, 6.0)
	assert_eq(_damage(touch).heal_fraction, 0.0, "the drain is removed")


func test_the_cursed_graveyard() -> void:
	var def := _morvath().structure
	assert_eq(def.id, &"structure.cursed_graveyard")
	assert_eq(def.hunt_for, [&"boss.morvath"] as Array[StringName])
	assert_eq(def.hp_factor, 4.0)
	assert_eq(Structures.health_at(def, 13, DB.config), 573, "GDD §12.3: 573 at 13")
	assert_eq(Structures.health_at(def, 15, DB.config), 645)
	var template := def.template
	assert_false(template.can_move)
	assert_false(template.pushable)
	assert_null(template.behavior, "a turn taker that never acts")
	assert_eq(template.rank, Enums.Rank.STRONG)
	var armor := 0.0
	for entry: StatEntry in template.stat_block.stats:
		if entry.stat.id == &"stat.armor":
			armor = entry.value
	assert_eq(armor, 2.0)
	var aura := def.aura as AuraPassive
	assert_not_null(aura)
	assert_eq(aura.radius, 2)
	assert_eq(aura.condition.id, &"cond.weakened")
	assert_eq(aura.stacks, 1)
	assert_eq(def.guardians.size(), 2)
	assert_eq(def.guardians[0].template.id, &"enemy.skeleton_spearman")
	assert_eq(def.guardians[1].template.id, &"enemy.zombie")
	assert_false(def.rubble.blocks_movement, "the rubble is walkable")
	assert_eq(Structures.banner_text(def, 2, 3), "Cursed Graveyard destroyed (2/3)")
	assert_eq(template.drop_table.gold_kills, 2.0, "2 × Strong-kill gold")
	assert_eq(template.drop_table.gear_set, &"elite")


func test_undead_rising_values() -> void:
	# BE phase E1 (docs/build/status/e1_balance.md, GDD §12.7): the stage-4-6 waves were a wall for an on-curve hero
	# (19-37 of 50 balance-bot hunts died in stage 4), so the late periods grew (40 / 35 / 30 / 25 -> 45 / 45 / 40 / 40),
	# the sizes shrank (4 / 5 / 6 / 8 -> 3 / 3 / 4 / 5), the level offsets fell (+1 / +2 / +3 / +4 -> 0 / +1 / +1 / +2) and
	# at most 6 hunt at once (16).
	var rule := _morvath().director_rules[0] as UndeadRisingRule
	assert_eq(rule.period_at(1), 60)
	assert_eq(rule.period_at(6), 40)
	assert_eq(rule.period_at(1, 1.25), 48, "Expert: × 0.8, rounded down")
	assert_eq(rule.period_at(3, 1.25), 36)
	assert_eq(rule.size_at(1), 2)
	assert_eq(rule.size_at(4), 3)
	assert_eq(rule.size_at(6), 5)
	assert_eq(rule.cap_at(1), 28)
	assert_eq(rule.cap_at(6), 68)
	assert_eq(rule.level_offset_at(1), -1)
	assert_eq(rule.level_offset_at(3), 0)
	assert_eq(rule.level_offset_at(4), 1)
	assert_eq(rule.level_offset_at(6), 2)
	assert_eq(rule.kind_for(0, 1).id, &"enemy.skeleton_spearman")
	assert_eq(rule.kind_for(2, 1).id, &"enemy.zombie", "c % 3 == 2")
	assert_eq(rule.kind_for(4, 2).id, &"enemy.skeleton_spearman", "no wraith before stage 3")
	assert_eq(rule.kind_for(4, 3).id, &"enemy.shadow_wraith_be", "every fifth from stage 3")
	assert_eq(rule.kind_for(14, 3).id, &"enemy.shadow_wraith_be", "the wraith wins over the zombie")
	assert_false(rule.hunts_at(3))
	assert_true(rule.hunts_at(4))
	assert_eq(rule.hunt_cap, 6, "E1: 16 -> 6")
	assert_eq(rule.hunt_radius, 30)
	assert_eq(rule.repick_every, 10)
	assert_eq(rule.far_step_beyond, 7)


func test_the_other_bosses_are_locked_cards() -> void:
	for id: StringName in [&"boss.glacius", &"boss.pyraxis", &"boss.gleaming_one"]:
		var boss := DB.hunt_boss(id)
		assert_not_null(boss, String(id))
		if boss == null:
			continue
		assert_false(boss.selectable, "%s is shown but locked" % id)
		assert_false(boss.lore_line.is_empty())
		assert_false(boss.blurb.is_empty())
		assert_eq(boss.card_rule_lines.size(), 3)
		assert_false(boss.gate_chip.is_empty())
		assert_not_null(boss.portrait)
		assert_true(boss.kit.is_empty(), "no rules ship for a locked boss")
	assert_eq(DB.hunt_boss(&"boss.glacius").gate, Enums.Gate.INVULNERABLE_UNTIL)
	assert_eq(DB.hunt_boss(&"boss.gleaming_one").gate, Enums.Gate.ABSENT_UNTIL)


func test_the_shipped_content_passes_the_bosses_checks() -> void:
	var checks := ChecksBosses.new()
	var checked := 0
	for type_name: StringName in [&"BossDef", &"StructureDef", &"DirectorRule", &"PassiveDef"]:
		for def: Definition in DB.all(type_name):
			assert_eq(checks.check(def), PackedStringArray(), String(def.id))
			checked += 1
	assert_true(checked >= 7, "the bosses, the graveyard, the rule and the passives: %d" % checked)
	assert_eq(checks.check_content(DB), PackedStringArray())
	assert_eq(DB.check(_morvath()), PackedStringArray(), "DB's own rules too")


func test_the_checks_catch_broken_bosses() -> void:
	var checks := ChecksBosses.new()
	var broken := BossDef.new()
	broken.id = &"boss.test_broken"
	broken.display_name = "Broken"
	broken.title = "the Broken"
	broken.lore_line = "x".repeat(91)
	broken.blurb = "A test boss."
	broken.structure_count = 3
	var problems := checks.check(broken)
	for expected: String in ["boss.test_broken: its card lore line must have 1-90 characters",
			"boss.test_broken needs its sprite and portrait", "boss.test_broken has no template",
			"boss.test_broken has no behaviour", "boss.test_broken does not resolve its exclusive biome",
			"boss.test_broken needs 6 stage lines", "boss.test_broken does not resolve its structure",
			"boss.test_broken has an empty kit"]:
		assert_true(problems.has(expected), "expected <%s> in %s" % [expected, problems])
	var locked := BossDef.new()
	locked.id = &"boss.test_locked"
	locked.display_name = "Locked"
	locked.lore_line = "A locked card."
	locked.blurb = "Shown, not played."
	locked.selectable = false
	locked.sprite = _morvath().sprite
	locked.portrait = _morvath().portrait
	assert_eq(checks.check(locked), PackedStringArray(), "a locked card needs only its card")
	var phase := BossPhase.new()
	phase.hp_at_or_below = 1.5
	var phased := _morvath().duplicate() as BossDef
	phased.phases = [phase] as Array[BossPhase]
	assert_true(checks.check(phased).has("boss.morvath: phase thresholds must fall within 0..1, each below the last"))


func test_the_checks_catch_broken_structures_and_rules() -> void:
	var checks := ChecksBosses.new()
	var def := StructureDef.new()
	def.id = &"structure.test_broken"
	def.display_name = "Broken"
	var problems := checks.check(def)
	for expected: String in ["structure.test_broken has no template", "structure.test_broken has no rubble",
			"structure.test_broken hunts for no boss", "structure.test_broken has no banner"]:
		assert_true(problems.has(expected), "expected <%s> in %s" % [expected, problems])
	var walker := _morvath().structure.duplicate() as StructureDef
	walker.rubble = _morvath().template
	assert_true(checks.check(walker).has("structure.cursed_graveyard: its rubble must be a walkable prop"))
	var rule := UndeadRisingRule.new()
	rule.id = &"director.test_broken"
	rule.display_name = "Broken"
	rule.periods = PackedInt32Array([60, 0])
	problems = checks.check(rule)
	assert_true(problems.has("director.test_broken: periods, sizes and level offsets need 6 values"), str(problems))
	assert_true(problems.has("director.test_broken: a wave period below 1"), str(problems))
	assert_true(problems.has("director.test_broken does not resolve its kinds"), str(problems))
	var ward := DeathWardPassive.new()
	ward.id = &"passive.test_ward"
	ward.charges = 0
	ward.revive_fraction = 1.0
	assert_eq(checks.check(ward).size(), 2)
	var aura := AuraPassive.new()
	aura.id = &"passive.test_aura"
	assert_true(checks.check(aura).has("an aura needs a condition or damage"))
