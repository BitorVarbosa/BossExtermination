extends TestCase
## What the damage pipeline shows and writes (UI_DESIGN 8.3, 8.5; README E3, E16; ARCHITECTURE §6.2): numbers,
## shakes and flashes only for committed damage, crits flagged, the "Immune", "Resist", "Guard" and "Blocked" popups,
## the log lines of hits, ticks and multi-target casts, Guarded (DECISIONS G8), the damage preview and the tracker.
## The HP, MANA and CONDITIONS events belong to the run (M10): the pipeline must never record them itself.

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


# A hit of [param skill_id] (its element and basic flag) by [param attacker] on [param victim].
func _skill_hit(attacker: Entity, victim: Entity, amount: float, skill_id: StringName,
		element_id: StringName = &"element.slashing") -> DamageRequest:
	var skill := _skill(skill_id)
	var req := CombatFixture.hit(attacker, victim, amount, _element(element_id))
	req.source_skill = skill
	req.is_basic = skill.is_basic
	return req


func _tones(list: Array[VisualEvent]) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in CombatFixture.of_kind(list, Enums.VisualKind.LOG):
		out.append(String(ev.tag))
	return out


func test_a_hit_records_number_shake_flash_and_its_line() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 6.0, &"skill.swordbasic"))
	var events := _fx.events()
	var kinds := CombatFixture.kinds(events)
	assert_eq(PackedInt32Array(kinds), PackedInt32Array([Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE,
			Enums.VisualKind.FLASH, Enums.VisualKind.LOG]))
	var number := events[0]
	assert_eq(number.entity_id, dummy.id)
	assert_eq(number.to, dummy.cell)
	assert_near(number.amount, 6.0)
	assert_eq(number.tag, &"element.slashing")
	assert_eq(number.color, _element(&"element.slashing").number_color)
	assert_eq(number.int_value, 0, "not a crit")
	var shake := events[1]
	assert_eq(shake.from, _hero.cell, "the shake knows where the hit came from")
	assert_eq(shake.to, dummy.cell)
	assert_eq(events[2].color, Color.WHITE)
	assert_eq(events[3].text, "You hit the Dummy for 6.")
	assert_eq(events[3].tag, VisualEvent.TONE_COMBAT)


func test_the_pipeline_never_records_hp_mana_or_condition_events() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 10.0)
	_fx.events()
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	dummy.conditions.apply(burn, 2, _hero.id)
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 6.0, &"skill.swordbasic"))
	dummy.conditions.tick()
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 50.0, &"skill.swordbasic"))
	for ev: VisualEvent in _fx.events():
		assert_false(ev.kind in [Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS],
				"kind %d is the run's to record" % ev.kind)


func test_a_crit_is_flagged_and_logged() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	var req := _skill_hit(_hero, dummy, 6.0, &"skill.swordbasic")
	req.can_crit = true
	req.crit_chance = 1.0
	_fx.events()
	_fx.run.damage.apply(req)
	var events := _fx.events()
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.NUMBER)[0].int_value, 1)
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.SHAKE)[0].int_value, 1, "the bigger shake")
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["You crit the Dummy for 12!"]))


func test_skill_lines_and_enemy_lines() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	var goblin := _fx.spawn_monster(Vector2i(2, 3), 50.0, {}, "Goblin")
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 8.0, &"skill.fireball", &"element.fire"))
	_fx.run.damage.apply(_skill_hit(goblin, _hero, 5.0, &"skill.e.claw"))
	var events := _fx.events()
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["Your Fireball hits the Dummy for 8.",
			"The Goblin's Claw hits you for 5."]))
	assert_eq(_tones(events), PackedStringArray([VisualEvent.TONE_COMBAT, VisualEvent.TONE_DANGER]),
			"damage to you is danger")


func test_the_tracker_counts_hp_actually_removed() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 3.0)
	var goblin := _fx.spawn_monster(Vector2i(2, 3), 50.0, {}, "Goblin")
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 10.0, &"skill.swordbasic"))
	_fx.run.damage.apply(_skill_hit(goblin, _hero, 5.0, &"skill.e.claw"))
	_fx.run.damage.apply(_skill_hit(goblin, dummy, 5.0, &"skill.e.claw"))
	assert_near(_fx.run.tracker.damage_dealt, 3.0, 0.001, "the overkill is not counted")
	assert_near(_fx.run.tracker.damage_taken, 5.0, 0.001)


func test_immune_and_partly_resisted_hits() -> void:
	var cold := _element(&"element.cold")
	var wraith := _fx.spawn_monster(Vector2i(3, 2), 100.0, {cold: 1.0}, "Wraith")
	var ooze := _fx.spawn_id(&"enemy.ooze", Vector2i(4, 2))
	ooze.brain.noticed = true  # already aware: the hit adds no "!" (test_a_hit_alerts_an_unaware_enemy)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, wraith, 7.0, &"skill.frostbolt", &"element.cold"))
	var immune := _fx.events()
	assert_eq(CombatFixture.of_kind(immune, Enums.VisualKind.NUMBER).size(), 0)
	var popups := CombatFixture.of_kind(immune, Enums.VisualKind.POPUP)
	assert_eq(popups.size(), 1)
	assert_eq(popups[0].text, "Immune")
	assert_eq(popups[0].tag, CombatText.POPUP_WORD)
	assert_eq(CombatFixture.log_texts(immune), PackedStringArray(["The Wraith is immune to Cold."]))
	_fx.run.damage.apply(_skill_hit(_hero, ooze, 10.0, &"skill.swordbasic"))
	var resisted := _fx.events()
	assert_near(CombatFixture.of_kind(resisted, Enums.VisualKind.NUMBER)[0].amount, 6.0, 0.001, "slashing 0.4")
	assert_eq(CombatFixture.popup_texts(resisted), PackedStringArray(["Resist"]))
	assert_eq(CombatFixture.of_kind(resisted, Enums.VisualKind.POPUP)[0].tag, CombatText.POPUP_TAG)
	assert_eq(CombatFixture.log_texts(resisted), PackedStringArray(["The Brown Ooze resists: 6 damage."]))


# Wave 5 (parity_dungeon_turns): an enemy the hero hurts notices the hero (EnemyBrain.alert_to): after the hit's own
# events, the "!" popup and "The {enemy} notices you!", once; its memory points at the hero. A second hit adds no
# alert, a hit by another monster alerts nobody, and a lethal hit leaves no alert behind.
func test_a_hit_alerts_an_unaware_enemy() -> void:
	var slashing := &"element.slashing"
	var ooze := _fx.spawn_id(&"enemy.ooze", Vector2i(5, 4))
	assert_false(ooze.brain.noticed)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, ooze, 4.0, &"skill.swordbasic", slashing))
	var events := _fx.events()
	assert_true(ooze.brain.noticed, "hurt: it noticed the hero")
	assert_eq(ooze.brain.last_seen, _hero.cell)
	assert_eq(ooze.brain.turns_unseen, 0)
	var texts := CombatFixture.log_texts(events)
	assert_eq(texts.size(), 2, "%s" % [texts])
	assert_eq(texts[1], "The Brown Ooze notices you!", "after the hit's line")
	assert_eq(CombatFixture.popup_texts(events).count(EnemyBrain.NOTICED_TEXT), 1)
	_fx.run.damage.apply(_skill_hit(_hero, ooze, 4.0, &"skill.swordbasic", slashing))
	assert_eq(CombatFixture.popup_texts(_fx.events()).count(EnemyBrain.NOTICED_TEXT), 0, "noticed once")
	var other := _fx.spawn_id(&"enemy.ooze", Vector2i(7, 4))
	_fx.events()
	_fx.run.damage.apply(_skill_hit(ooze, other, 4.0, &"skill.swordbasic", slashing))
	assert_false(other.brain.noticed, "only the hero's hits alert")
	var doomed := _fx.spawn_id(&"enemy.ooze", Vector2i(8, 6))
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, doomed, 999.0, &"skill.swordbasic", slashing))
	assert_false(CombatFixture.popup_texts(_fx.events()).has(EnemyBrain.NOTICED_TEXT), "a lethal hit alerts nobody")


func test_tick_lines_name_their_condition() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	_fx.events()
	var burn := CombatFixture.hit(_hero, dummy, 4.0, _element(&"element.fire"))
	burn.is_dot = true
	burn.source_condition = DB.get_def(&"cond.burn") as ConditionDef
	_fx.run.damage.apply(burn)
	var poison := CombatFixture.hit(null, _hero, 2.0, _element(&"element.poison"))
	poison.is_dot = true
	poison.source_condition = DB.get_def(&"cond.poisoned") as ConditionDef
	_fx.run.damage.apply(poison)
	var events := _fx.events()
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["The Dummy takes 4 Fire damage (Burn).",
			"You take 2 Poison damage (Poisoned)."]))
	assert_near(_fx.run.tracker.damage_dealt, 4.0, 0.001, "a tick counts for its applier")


func test_a_tick_line_names_its_enemy_for_the_fog_rule() -> void:
	# Wave-4 integration (G15, M12's request): the log drops the line of an enemy the player does not see during the
	# replay (it reads the LOG event's entity_id, like an alert's line), so a burn ticking in the fog must name its
	# victim. The hero's own tick and a plain hit keep 0.
	var dummy := _fx.spawn_monster(Vector2i(6, 6), 100.0)
	_fx.condition(dummy, &"cond.burn", 2, _hero)
	_fx.events()
	dummy.conditions.tick()
	var lines: Array[VisualEvent] = []
	for ev: VisualEvent in CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG):
		if ev.text.ends_with("(Burn)."):
			lines.append(ev)
	assert_eq(lines.size(), 1, "one tick line")
	if lines.is_empty():
		return
	assert_eq(lines[0].entity_id, dummy.id, "the tick's line names its enemy")
	var poison := CombatFixture.hit(null, _hero, 2.0, _element(&"element.poison"))
	poison.is_dot = true
	poison.source_condition = DB.get_def(&"cond.poisoned") as ConditionDef
	_fx.run.damage.apply(poison)
	var own := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	assert_eq(own.size(), 1)
	assert_eq(own[0].entity_id, 0, "the hero's own tick is always shown")
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 6.0, &"skill.swordbasic"))
	var hit := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	assert_eq(hit[hit.size() - 1].entity_id, 0, "a hit's line keeps 0 (the hero struck it)")


func test_hits_of_one_cast_share_one_line() -> void:
	var names: Array[String] = ["Goblin", "Rat", "Bat", "Imp", "Ogre"]
	var targets: Array[Entity] = []
	for i in names.size():
		targets.append(_fx.spawn_monster(Vector2i(3 + i, 4), 100.0, {}, names[i]))
	_fx.events()
	for i in 2:
		_fx.run.damage.apply(_skill_hit(_hero, targets[i], 8.0, &"skill.fireball", &"element.fire"))
	assert_eq(CombatFixture.log_texts(_fx.events()),
			PackedStringArray(["Your Fireball hits the Goblin for 8 and the Rat for 8."]))
	_fx.run.turns.round_index += 1
	for i in names.size():
		var req := _skill_hit(_hero, targets[i], 8.0, &"skill.fireball", &"element.fire")
		if i == 1:
			req.can_crit = true
			req.crit_chance = 1.0
		_fx.run.damage.apply(req)
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray([
			"Your Fireball hits the Goblin for 8, the Rat for 16 (critical), the Bat for 8 and 2 others."]),
			"a new round starts a new line; three targets are listed")
	_fx.run.turns.round_index += 1
	_fx.run.damage.apply(_skill_hit(_hero, targets[0], 8.0, &"skill.fireball", &"element.fire"))
	_fx.run.damage.end_log_group()
	_fx.run.damage.apply(_skill_hit(_hero, targets[1], 8.0, &"skill.fireball", &"element.fire"))
	assert_eq(CombatFixture.log_texts(_fx.events()).size(), 2, "end_log_group() starts a new line")


func test_guarded_reduces_every_hit_before_resistance() -> void:
	var fire := _element(&"element.fire")
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0, {fire: 0.5})
	var goblin := _fx.spawn_monster(Vector2i(4, 3), 50.0, {}, "Goblin")
	_fx.condition(dummy, &"cond.shield", 3, dummy)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(goblin, dummy, 10.0, &"skill.e.firebreath", &"element.fire"))
	assert_near(dummy.stats.hp.current, 96.5, 0.001, "(10 - 3) x 0.5")
	var events := _fx.events()
	assert_true(CombatFixture.popup_texts(events).has("Guard -3"), "the guard caption")
	assert_true(CombatFixture.log_texts(events)[0].ends_with(" The Dummy's guard absorbs 3."))
	_fx.condition(_hero, &"cond.shield", 3, _hero)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(goblin, _hero, 5.0, &"skill.e.claw"))
	assert_near(_hero.stats.hp.current, 48.0, 0.001)
	assert_eq(CombatFixture.log_texts(_fx.events()),
			PackedStringArray(["The Goblin's Claw hits you for 2. Your guard absorbs 3."]))


func test_guard_blocks_a_hit_it_takes_to_zero() -> void:
	var goblin := _fx.spawn_monster(Vector2i(2, 3), 50.0, {}, "Goblin")
	_fx.condition(_hero, &"cond.shield", 5, _hero)
	var absorbed: Array[float] = []
	var watch := func(ctx: Object) -> void:
		absorbed.append((ctx as DamageContext).absorbed)
	_hero.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, watch)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(goblin, _hero, 3.0, &"skill.e.claw"))
	var events := _fx.events()
	assert_near(_hero.stats.hp.current, 50.0, 0.001)
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.NUMBER).size(), 0, "no number for a blocked hit")
	assert_eq(CombatFixture.popup_texts(events), PackedStringArray(["Blocked"]))
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["Your guard blocks the Goblin's Claw."]))
	assert_eq(PackedFloat64Array(absorbed), PackedFloat64Array([3.0]), "the guard took exactly the hit, never below 0")
	var tick := CombatFixture.hit(goblin, _hero, 2.0, _element(&"element.poison"))
	tick.is_dot = true
	tick.source_condition = DB.get_def(&"cond.poisoned") as ConditionDef
	_fx.run.damage.apply(tick)
	assert_eq(CombatFixture.log_texts(_fx.events()),
			PackedStringArray(["Your guard blocks the poison damage (Poisoned)."]))


func test_a_cancel_shows_its_popup_and_line() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	var dodge := func(ctx: Object) -> void:
		(ctx as DamageContext).cancel("Dodged", "The Dummy dodges.", "-1 Luck", CombatText.COLOR_GOLD)
	dummy.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, dodge)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, dummy, 6.0, &"skill.swordbasic"))
	var events := _fx.events()
	assert_eq(CombatFixture.popup_texts(events), PackedStringArray(["Dodged", "-1 Luck"]))
	var popups := CombatFixture.of_kind(events, Enums.VisualKind.POPUP)
	assert_eq(popups[0].tag, CombatText.POPUP_WORD)
	assert_eq(popups[1].tag, CombatText.POPUP_TAG)
	assert_eq(popups[0].color, CombatText.COLOR_GOLD)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["The Dummy dodges."]))
	var silent := _fx.spawn_monster(Vector2i(4, 2), 100.0, {}, "Golem")
	var block := func(ctx: Object) -> void:
		(ctx as DamageContext).cancel()
	silent.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, block)
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, silent, 6.0, &"skill.swordbasic"))
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["The hit on the Golem is prevented."]))


func test_preview_includes_the_crit_and_guarded_without_rng_or_hooks() -> void:
	var slashing := _element(&"element.slashing")
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0, {slashing: 0.5})
	_fx.condition(dummy, &"cond.shield", 2, dummy)
	var calls: Array[int] = [0]
	var count := func(_ctx: Object) -> void:
		calls[0] += 1
	dummy.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.OBSERVE, count)
	_hero.hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.OBSERVE, count)
	var state := _fx.run.combat_rng.get_state()
	# Sword Strike: (6 + Attack 4) x (1 + Strength 5 x 4 %) = 12; Guarded -2, then slashing 0.5 (DECISIONS AT7).
	var sword := _fx.run.damage.preview(_hero, _skill(&"skill.swordbasic"), dummy)
	assert_near(sword.x, 5.0, 0.0001, "(12 - 2) x 0.5")
	assert_near(sword.y, 11.0, 0.0001, "(24 - 2) x 0.5")
	# Fireball: 8 x (1 + Intellect 5 x 5 %) = 10, an area spell's 70 % = 7, crit x2 (milestone 22 step 5, DECISIONS LV22).
	var fireball := _fx.run.damage.preview(_hero, _skill(&"skill.fireball"), _fx.spawn_monster(Vector2i(5, 5)))
	assert_near(fireball.x, 7.0, 0.0001)
	assert_near(fireball.y, 14.0, 0.0001)
	assert_eq(_fx.run.damage.preview(_hero, _skill(&"skill.guard"), dummy), Vector2.ZERO, "no damage effect")
	assert_eq(_fx.run.combat_rng.get_state(), state, "no draw")
	assert_eq(calls[0], 0, "no hook dispatch")
	assert_near(DamageService.guard_reduction(dummy), 2.0, 0.0001)


func test_the_hero_keeps_its_last_three_hits() -> void:
	var goblin := _fx.spawn_monster(Vector2i(2, 3), 50.0, {}, "Goblin")
	for amount: float in [1.0, 2.0, 3.0, 4.0]:
		_fx.run.damage.apply(_skill_hit(goblin, _hero, amount, &"skill.e.claw"))
	assert_eq(_fx.run.tracker.recent_hits, ["Goblin's Claw 2", "Goblin's Claw 3", "Goblin's Claw 4"] as Array[String],
			"the death recap's compact entries (UI_DESIGN 4.20)")


func test_recap_entries_name_what_hit_the_hero() -> void:
	var goblin := _fx.spawn_monster(Vector2i(2, 3), 50.0, {}, "Goblin")
	var claw := _skill_hit(goblin, _hero, 5.0, &"skill.e.claw")
	assert_eq(CombatText.recap_entry(claw, goblin, 5.0, _fx.run), "Goblin's Claw 5")
	var burn := CombatFixture.hit(goblin, _hero, 2.0, _element(&"element.fire"))
	burn.is_dot = true
	burn.source_condition = DB.get_def(&"cond.burn") as ConditionDef
	assert_eq(CombatText.recap_entry(burn, goblin, 2.0, _fx.run), "Burn 2", "a tick names its condition")
	var bite := CombatFixture.hit(goblin, _hero, 3.4, null)
	assert_eq(CombatText.recap_entry(bite, goblin, 3.4, _fx.run), "Goblin 3", "no skill: the attacker")
	var fire := CombatFixture.hit(null, _hero, 2.0, _element(&"element.fire"))
	assert_eq(CombatText.recap_entry(fire, null, 2.0, _fx.run), "Fire 2", "no source: the element")
	var own := _skill_hit(_hero, _hero, 4.0, &"skill.fireball", &"element.fire")
	assert_eq(CombatText.recap_entry(own, _hero, 4.0, _fx.run), "Fireball 4", "the hero's own skill")
	assert_eq(CombatText.recap_entry(CombatFixture.hit(null, _hero, 1.0, null), null, 1.0, _fx.run), "Hit 1")


func test_a_tick_shakes_without_a_direction() -> void:
	var dummy := _fx.spawn_monster(Vector2i(6, 6), 100.0)
	_fx.condition(dummy, &"cond.burn", 2, _hero)
	_fx.events()
	dummy.conditions.tick()
	var shakes := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.SHAKE)
	assert_eq(shakes.size(), 1)
	assert_eq(shakes[0].from, dummy.cell, "no direction: the applier stands four cells away")
	assert_eq(shakes[0].to, dummy.cell)
	assert_eq(shakes[0].target_id, 0, "nobody struck it")
	var goblin := _fx.spawn_monster(Vector2i(7, 6), 50.0, {}, "Goblin")
	_fx.run.damage.apply(_skill_hit(goblin, dummy, 3.0, &"skill.e.claw"))
	shakes = CombatFixture.of_kind(_fx.events(), Enums.VisualKind.SHAKE)
	assert_eq(shakes[0].from, goblin.cell, "a blow still shakes away from its attacker")
	assert_eq(shakes[0].target_id, goblin.id)


func test_a_merged_target_keeps_its_guard_and_crit() -> void:
	var goblin := _fx.spawn_monster(Vector2i(3, 4), 100.0, {}, "Goblin")
	var rat := _fx.spawn_monster(Vector2i(4, 4), 100.0, {}, "Rat")
	_fx.condition(goblin, &"cond.shield", 3, goblin)
	_fx.events()
	var first := _skill_hit(_hero, goblin, 8.0, &"skill.fireball", &"element.fire")
	first.can_crit = true
	first.crit_chance = 1.0
	_fx.run.damage.apply(first)
	_fx.run.damage.apply(_skill_hit(_hero, rat, 8.0, &"skill.fireball", &"element.fire"))
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray([
			"Your Fireball hits the Goblin for 13 (critical, guard -3) and the Rat for 8."]),
			"(16 - 3) for the Goblin: the merged line keeps what its own line said")


func test_the_number_format_shared_with_the_floating_numbers() -> void:
	assert_eq(CombatText.number_text(3.6), "4")
	assert_eq(CombatText.number_text(2.5), "3", "half up (UI_DESIGN 5.5), like the floating number")
	assert_eq(CombatText.number_text(3.5), "4")
	assert_eq(CombatText.number_text(3.4), "3")
	assert_eq(CombatText.number_text(0.4), "<1", "a tiny hit never reads 0")
	assert_eq(CombatText.number_text(0.5), "1")
	assert_eq(CombatText.number_text(12.0), "12")
	assert_eq(CombatText.number_text(0.0), "0")
	assert_eq(CombatText.number_text(-2.0), "0")
	assert_eq(CombatText.number_text(NAN), "0")
	for x: float in [0.2, 0.5, 2.5, 3.6, 7.49, 12.0]:
		assert_eq(CombatText.number_text(x), SkillText.amount(x), "the heal lines' rule (M7) for %s" % x)


func test_condition_states_and_names() -> void:
	var freeze := ConditionDef.new()
	freeze.display_name = "Freeze"
	assert_eq(CombatText.condition_state(freeze), "freezing", "a final e gives way to -ing")
	assert_eq(CombatText.condition_state(DB.get_def(&"cond.burn") as ConditionDef), "burning")
	assert_eq(CombatText.condition_state(DB.get_def(&"cond.poisoned") as ConditionDef), "poisoned")
	var nameless := ConditionDef.new()
	nameless.id = &"cond.test_nameless"
	assert_eq(CombatText.def_name(nameless), "cond.test_nameless", "the id when there is no name")
	assert_eq(CombatText.def_name(null), "")
	assert_eq(CombatText.capitalized("the goblin"), "The goblin", "only the first letter")
	assert_eq(CombatText.possessive(_hero, _fx.run, true), "Your")
	assert_eq(CombatText.the_name(null, _fx.run), "something")


func test_every_condition_reads_in_the_log() -> void:
	# 2026-11-14 (the user's report "The Ereshkigal is stoneskining."): a condition whose name reads neither as it is
	# nor with -ing gives its own word (ConditionDef.state).
	var words := {&"cond.stoneskin": "stone-skinned", &"cond.might": "mighty", &"cond.resist_fire": "resistant to fire",
		&"cond.agility": "nimble", &"cond.frozen": "frozen", &"cond.hidden": "hidden", &"cond.asleep": "asleep",
		&"cond.regenerating": "regenerating", &"cond.vulnerable": "vulnerable", &"cond.fire_brand": "wielding a fire brand",
		&"cond.burn": "burning", &"cond.poisoned": "poisoned", &"cond.shield": "guarded"}
	for id: StringName in words:
		var def := DB.get_def(id) as ConditionDef
		assert_not_null(def, "%s exists" % id)
		if def != null:
			assert_eq(CombatText.condition_state(def), words[id], String(id))
	var line := CombatText.condition_on_line(_hero, DB.get_def(&"cond.might") as ConditionDef, 3, _fx.run)
	assert_eq(line, "You are mighty (Might ×3).")
	# Every condition without a word of its own has a name the rule turns into one: a participle ("Poisoned") or a verb
	# whose -ing reads (Burn).
	var conditions := _all_conditions()
	assert_true(conditions.size() >= 36, "every condition (%d)" % conditions.size())
	for def: ConditionDef in conditions:
		if def.state.is_empty():
			var name := def.display_name.to_lower()
			assert_true(name.ends_with("ed") or ["burn"].has(name),
					"%s: \"%s\" needs a word of its own (ConditionDef.state)" % [def.id, CombatText.condition_state(def)])
	var stoneskin := DB.get_def(&"cond.stoneskin") as ConditionDef
	var plain := _fx.spawn_monster(Vector2i(3, 3), 100.0, {}, "Goblin")
	assert_eq(CombatText.condition_on_line(plain, stoneskin, 1, _fx.run), "The Goblin is stone-skinned.")


func test_a_name_of_its_own_takes_no_article() -> void:
	# 2026-11-14: a unique boss, a named boss and a named champion are names of their own (Entity.has_own_name), in
	# every log line as Entity.the_name already wrote them.
	var stoneskin := DB.get_def(&"cond.stoneskin") as ConditionDef
	var unique := _fx.run.factory.spawn(DB.get_def(&"enemy.ereshkigal") as EntityTemplate, Vector2i(3, 3))
	assert_not_null(unique)
	assert_true(unique.has_own_name())
	assert_eq(CombatText.condition_on_line(unique, stoneskin, 1, _fx.run), "Ereshkigal is stone-skinned.")
	assert_eq(CombatText.the_name(unique, _fx.run), "Ereshkigal")
	assert_eq(CombatText.possessive(unique, _fx.run, true), "Ereshkigal's")
	var named := DB.get_def(&"named.tiamat_red") as ChampionNameDef
	var boss := _fx.spawn_monster(Vector2i(4, 3), 100.0, {}, "Shadow Dragon")
	boss.boss = BossRoom.new()
	boss.boss.named = named
	assert_eq(CombatText.subject(boss, _fx.run), named.display_name, "a named boss")
	assert_eq(boss.the_name(true), named.display_name)
	var champion := _fx.spawn_monster(Vector2i(5, 3), 100.0, {}, "Ogre")
	champion.champion = ChampionRoom.new()
	champion.champion.named = named
	assert_eq(CombatText.the_name(champion, _fx.run), named.display_name, "a named champion")
	assert_eq(champion.the_name(), named.display_name)
	var unnamed := _fx.spawn_monster(Vector2i(6, 3), 100.0, {}, "Troll")
	unnamed.champion = ChampionRoom.new()
	assert_false(unnamed.has_own_name())
	assert_true(CombatText.subject(unnamed, _fx.run).begins_with("The "), "a champion without a form keeps it")


# Every ConditionDef of the content.
func _all_conditions() -> Array[ConditionDef]:
	var out: Array[ConditionDef] = []
	for file: String in ResourceLoader.list_directory("res://data/conditions"):
		if file.ends_with(".tres"):
			var def := load("res://data/conditions/" + file) as ConditionDef
			if def != null:
				out.append(def)
	return out


func test_a_tiny_hit_reads_less_than_one_in_the_log() -> void:
	var cold := _element(&"element.cold")
	var wraith := _fx.spawn_monster(Vector2i(3, 2), 100.0, {cold: 0.95}, "Wraith")
	_fx.events()
	_fx.run.damage.apply(_skill_hit(_hero, wraith, 7.0, &"skill.frostbolt", &"element.cold"))
	var events := _fx.events()
	assert_near(CombatFixture.of_kind(events, Enums.VisualKind.NUMBER)[0].amount, 0.35, 0.0001)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["The Wraith resists: <1 damage."]))
