extends TestCase
## ConditionsComponent and the condition effects (ARCHITECTURE §7.4; combat_stats spec §2.24-2.27, §3.8-3.10, §8.2
## items 20-25; DECISIONS G8; README E9-E15): stacking to the cap, the lifecycle order, ticks newest first with decay
## and expiry, the DoT sums, remove / cleanse / clear, stat modifiers that never drain a max stat, auras keyed by
## instance and Guarded's hook.

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _cond(id: StringName) -> ConditionDef:
	return DB.get_def(id) as ConditionDef


# A condition made for the test, named [param display] and holding [param effects].
func _custom(id: StringName, display: String, max_stacks: int, effects: Array,
		decay: Enums.DecayMode = Enums.DecayMode.LOSE_PER_TURN, harmful: bool = true) -> ConditionDef:
	var def := ConditionDef.new()
	def.id = id
	def.display_name = display
	def.max_stacks = max_stacks
	def.decay = decay
	def.is_harmful = harmful
	for effect: ConditionEffect in effects:
		def.effects.append(effect)
	return def


static func _grant(stat_def: StatDef, amount: float, mod_type: Enums.StatModType) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = stat_def
	grant.value = amount
	grant.mod_type = mod_type
	return grant


func _strings(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: String in items:
		out.append(item)
	return out


func test_apply_stacks_up_to_the_cap_and_returns_the_result() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	var goblin := _fx.spawn_monster(Vector2i(5, 4), 50.0, {}, "Goblin")
	var burn := _cond(&"cond.burn")
	assert_eq(dummy.conditions.apply(burn, 2, _hero.id), 2)
	assert_eq(dummy.conditions.apply(burn, 2, goblin.id), 4)
	assert_eq(dummy.conditions.apply(burn, 3, goblin.id), 5, "capped at max_stacks")
	assert_eq(dummy.conditions.stacks_of(burn), 5)
	assert_eq(dummy.conditions.instances().size(), 1, "one instance per condition")
	assert_eq(dummy.conditions.instances()[0].source_id, _hero.id, "the first applier is kept")
	assert_eq(dummy.conditions.apply(null, 1), 0)
	assert_eq(dummy.conditions.apply(burn, 0), 0)
	var zero_cap := _custom(&"cond.test_zero", "Zero", 0, [])
	assert_eq(dummy.conditions.apply(zero_cap, 3), 1, "max_stacks 0 counts as 1")


func test_the_lifecycle_order() -> void:
	var trail: Array[String] = []
	var def := _custom(&"cond.test_life", "Life", 3, [CombatRecordingEffect.make("a", trail)])
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(def, 2)
	dummy.conditions.apply(def, 5)
	dummy.conditions.apply(def, 1)
	dummy.conditions.tick()
	dummy.conditions.tick()
	dummy.conditions.tick()
	assert_eq(trail, _strings(["a apply 0", "a stacks 0->2", "a stacks 2->3", "a tick 3", "a stacks 3->2",
			"a tick 2", "a stacks 2->1", "a tick 1", "a expire"]),
			"on_apply at 0 stacks, on_stacks_changed only on a change, on_tick before the decay, then the expiry")
	assert_eq(dummy.conditions.instances().size(), 0)


func test_ticks_run_newest_first_and_permanent_conditions_stay() -> void:
	var trail: Array[String] = []
	var first := _custom(&"cond.test_first", "First", 2, [CombatRecordingEffect.make("first", trail)])
	var second := _custom(&"cond.test_second", "Second", 2, [CombatRecordingEffect.make("second", trail)],
			Enums.DecayMode.NONE)
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(first, 1)
	dummy.conditions.apply(second, 1)
	trail.clear()
	dummy.conditions.tick()
	assert_eq(trail, _strings(["second tick 1", "first tick 1", "first expire"]))
	for _i in 5:
		dummy.conditions.tick()
	assert_eq(dummy.conditions.stacks_of(second), 1, "decay NONE persists")


func test_apply_records_the_popup_and_the_line() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	_fx.events()
	_fx.condition(dummy, &"cond.burn", 2, _hero)
	var events := _fx.events()
	var popups := CombatFixture.of_kind(events, Enums.VisualKind.POPUP)
	assert_eq(popups.size(), 1)
	assert_eq(popups[0].text, "Burn ×2", "the display name and the resulting stacks (README E15)")
	assert_eq(popups[0].color, _cond(&"cond.burn").color)
	assert_eq(popups[0].tag, CombatText.POPUP_CONDITION)
	assert_eq(popups[0].entity_id, dummy.id)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["The Dummy is burning (Burn ×2)."]))
	_fx.condition(_hero, &"cond.poisoned", 2, dummy)
	_fx.condition(_hero, &"cond.shield", 5, _hero)
	_fx.condition(dummy, &"cond.weakened", 1, _hero)
	events = _fx.events()
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["You are poisoned (Poisoned ×2).",
			"You are guarded (Guarded ×5).", "The Dummy is weakened."]))
	var tones := PackedStringArray()
	for ev: VisualEvent in CombatFixture.of_kind(events, Enums.VisualKind.LOG):
		tones.append(String(ev.tag))
	assert_eq(tones, PackedStringArray([VisualEvent.TONE_DANGER, VisualEvent.TONE_COMBAT,
			VisualEvent.TONE_COMBAT]), "a harmful condition on you is danger")
	assert_true(CombatFixture.popup_texts(events).has("Weakened"), "a single stack shows the name alone")


func test_burn_ticks_four_then_two_and_attributes_its_damage() -> void:
	# An applier without attributes (a monster): the plain 2 Fire per stack, 4 then 2, 6 in all (README E11).
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	var imp := _fx.spawn_monster(Vector2i(6, 6))
	_fx.condition(dummy, &"cond.burn", 2, imp)
	_fx.events()
	dummy.conditions.tick()
	assert_near(dummy.stats.hp.current, 96.0)
	assert_eq(dummy.conditions.stacks_of(_cond(&"cond.burn")), 1)
	dummy.conditions.tick()
	assert_near(dummy.stats.hp.current, 94.0, 0.0001, "6 in all")
	assert_eq(dummy.conditions.stacks_of(_cond(&"cond.burn")), 0, "expired")
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["The Dummy takes 4 Fire damage (Burn).",
			"The Dummy takes 2 Fire damage (Burn).", "The Dummy is no longer burning."]))
	# The hero's burn: its Intellect scales every tick (DECISIONS AT6: the attribute of the skill that applied it, +4 %
	# a point), and the damage is the hero's (README E13).
	var scale := 1.0 + CombatFormulas.scaling(_hero, Enums.Scaling.INTELLECT)
	assert_true(scale > 1.0, "the fixture hero has Intellect")
	var target := _fx.spawn_monster(Vector2i(5, 2))
	_fx.condition(target, &"cond.burn", 2, _hero, Enums.Scaling.INTELLECT)
	var dealt := _fx.run.tracker.damage_dealt
	target.conditions.tick()
	assert_near(target.stats.hp.current, 100.0 - 4.0 * scale, 0.0001, "4 x (1 + Intellect x 4 %)")
	target.conditions.tick()
	assert_near(target.stats.hp.current, 100.0 - 6.0 * scale, 0.0001, "then 2 x the same")
	assert_near(_fx.run.tracker.damage_dealt, dealt + 6.0 * scale, 0.0001, "the applier's damage (README E13)")
	var effect := _cond(&"cond.burn").effects[0] as TickDamageConditionEffect
	_fx.condition(target, &"cond.burn", 3, _hero, Enums.Scaling.INTELLECT)
	var inst := target.conditions.find(_cond(&"cond.burn"))
	assert_near(effect.scaling_of(inst, _fx.run), scale - 1.0)
	assert_near(effect.tick_amount(inst, target, _fx.run), 6.0 * scale, 0.0001, "the next tick, for tooltips")


func test_condition_lines_name_their_enemy_for_the_fog_rule() -> void:
	# Wave-4 integration (G15): the log drops the line of an enemy the player does not see during the replay (it reads
	# the LOG event's entity_id, like an alert's or a burn tick's line), so "is burning" and "is no longer burning" of
	# an enemy in the fog must name it. The hero's own lines keep 0 and are always shown.
	var dummy := _fx.spawn_monster(Vector2i(6, 6))
	_fx.events()
	_fx.condition(dummy, &"cond.burn", 2, _hero)
	var on := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	assert_eq(on.size(), 1, "the application's line")
	if on.size() == 1:
		assert_eq(on[0].entity_id, dummy.id, "an enemy's application names it")
	dummy.conditions.tick()
	dummy.conditions.tick()
	var lines := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	var off: Array[VisualEvent] = []
	for ev: VisualEvent in lines:
		if ev.text == "The Dummy is no longer burning.":
			off.append(ev)
	assert_eq(off.size(), 1, "the expiry's line")
	if off.size() == 1:
		assert_eq(off[0].entity_id, dummy.id, "an enemy's expiry names it")
	_fx.condition(dummy, &"cond.weakened", 1, _hero)
	_fx.events()
	dummy.conditions.remove(_cond(&"cond.weakened"))
	var removed := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	assert_eq(removed.size(), 1, "a removal logs its end")
	if removed.size() == 1:
		assert_eq(removed[0].entity_id, dummy.id, "a removal names its enemy too")
	_fx.condition(_hero, &"cond.poisoned", 2, dummy)
	_hero.conditions.remove(_cond(&"cond.poisoned"))
	var own := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.LOG)
	assert_eq(CombatFixture.log_texts(own), PackedStringArray(["You are poisoned (Poisoned ×2).",
			"You are no longer poisoned."]))
	for ev: VisualEvent in own:
		assert_eq(ev.entity_id, 0, "the hero's own line is always shown: %s" % ev.text)


func test_damage_over_time_sums_follow_n_n_plus_one_over_two() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	_fx.condition(dummy, &"cond.poisoned", 3)
	var amounts: Array[float] = []
	for _i in 4:
		var before := dummy.stats.hp.current
		dummy.conditions.tick()
		amounts.append(before - dummy.stats.hp.current)
	assert_eq(PackedFloat64Array(amounts), PackedFloat64Array([6.0, 4.0, 2.0, 0.0]), "2 x 3 x 4 / 2 = 12")


func test_a_tick_deals_its_percent_of_max_hp_without_a_crit_draw() -> void:
	var tick := TickDamageConditionEffect.new()
	tick.pct_max_hp_per_stack = 0.1
	var def := _custom(&"cond.test_rot", "Rot", 5, [tick])
	var dummy := _fx.spawn_monster(Vector2i(4, 4), 40.0)
	dummy.conditions.apply(def, 2)
	var requests: Array[DamageRequest] = []
	var watch := func(ctx: Object) -> void:
		requests.append((ctx as DamageContext).request)
	dummy.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.OBSERVE, watch)
	var state := _fx.run.combat_rng.get_state()
	dummy.conditions.tick()
	assert_near(dummy.stats.hp.current, 32.0, 0.0001, "0.1 x 40 x 2")
	assert_eq(requests.size(), 1)
	assert_true(requests[0].is_dot and not requests[0].can_crit, "a tick is a DoT that cannot crit")
	assert_eq(requests[0].source_condition, def)
	assert_eq(_fx.run.combat_rng.get_state(), state, "no draw")
	assert_near(tick.amount_for(2, 40.0), 8.0)


func test_a_host_killed_mid_tick_stops_cleanly() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4), 3.0)
	# No applier: the plain per-stack amounts (the hero's Intellect would scale them, wave 5).
	_fx.condition(dummy, &"cond.burn", 2)
	_fx.condition(dummy, &"cond.poisoned", 2)
	_fx.events()
	dummy.conditions.tick()
	assert_true(dummy.is_corpse(), "the newest condition (Poisoned) ticked first and killed it")
	assert_near(dummy.stats.hp.current, 0.0)
	assert_eq(dummy.conditions.instances().size(), 0, "death cleared the conditions")
	var logs := CombatFixture.log_texts(_fx.events())
	assert_eq(logs[0], "The Dummy takes 4 Poison damage (Poisoned).")
	assert_false(logs.has("The Dummy takes 4 Fire damage (Burn)."), "the Burn never ticked")
	assert_false(", ".join(logs).contains("no longer"), "a dead host's conditions vanish quietly")
	dummy.conditions.tick()
	assert_eq(dummy.conditions.apply(_cond(&"cond.burn"), 1), 0, "a corpse takes no new condition")


func test_remove_cleanse_and_clear() -> void:
	var trail: Array[String] = []
	var marked := _custom(&"cond.test_mark", "Marked", 3, [CombatRecordingEffect.make("mark", trail)])
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(marked, 2)
	_fx.events()
	assert_true(dummy.conditions.remove(marked))
	assert_eq(trail[trail.size() - 1], "mark expire", "remove runs on_expire")
	assert_false(dummy.conditions.remove(marked), "already gone")
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["The Dummy is no longer marked."]))
	_fx.condition(dummy, &"cond.burn", 2)
	_fx.condition(dummy, &"cond.weakened", 1)
	_fx.condition(dummy, &"cond.shield", 2)
	_fx.condition(dummy, &"cond.enraged", 1)
	assert_eq(dummy.conditions.cleanse(), 2, "the harmful Burn and Weakened")
	assert_eq(dummy.conditions.stacks_of(_cond(&"cond.shield")), 2)
	assert_eq(dummy.conditions.stacks_of(_cond(&"cond.enraged")), 1)
	assert_eq(dummy.conditions.cleanse(false), 2, "everything else")
	_fx.condition(dummy, &"cond.shield", 2)
	_fx.events()
	dummy.conditions.clear(true)
	var events := _fx.events()
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.DETACH).size(), 1, "the aura detaches")
	assert_eq(CombatFixture.log_texts(events).size(), 0, "quiet")
	assert_eq(dummy.conditions.instances().size(), 0)


func test_stat_modifiers_follow_the_stacks_and_go_with_the_condition() -> void:
	var attack := _fx.game.stat_attack
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	_fx.condition(dummy, &"cond.weakened", 3)
	assert_near(dummy.stats.value(attack), -3.0)
	assert_eq(dummy.stats.stat(attack).modifiers().size(), 1, "one modifier per instance and effect")
	dummy.conditions.tick()
	assert_near(dummy.stats.value(attack), -3.0, 0.0001, "Weakened's first tick takes no stack (skip_first_decay)")
	dummy.conditions.tick()
	assert_near(dummy.stats.value(attack), -2.0)
	assert_eq(dummy.stats.stat(attack).modifiers().size(), 1, "replaced, not added")
	dummy.conditions.tick()
	dummy.conditions.tick()
	assert_near(dummy.stats.value(attack), 0.0)
	assert_eq(dummy.stats.stat(attack).modifiers().size(), 0, "removed on expiry")


# Wave 5 (parity_combat_skills): ConditionDef.skip_first_decay spares the first tick of a new instance only. Its
# effects still tick; a re-application to the instance already there decays at the next tick as usual; any other
# condition decays at its first tick.
func test_skip_first_decay_spares_only_a_new_instances_first_tick() -> void:
	var trail: Array[String] = []
	var lasting := _custom(&"cond.test_lasting", "Lasting", 5, [CombatRecordingEffect.make("last", trail)])
	lasting.skip_first_decay = true
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(lasting, 2)
	assert_true(dummy.conditions.find(lasting).fresh, "new: fresh until its host's tick")
	dummy.conditions.tick()
	assert_eq(dummy.conditions.stacks_of(lasting), 2, "the first tick takes no stack")
	assert_true(trail.has("last tick 2"), "but its effects ticked: %s" % [trail])
	assert_false(dummy.conditions.find(lasting).fresh)
	dummy.conditions.apply(lasting, 1)
	dummy.conditions.tick()
	assert_eq(dummy.conditions.stacks_of(lasting), 2, "a re-application is not spared: 2 + 1 - 1")
	dummy.conditions.tick()
	dummy.conditions.tick()
	assert_eq(dummy.conditions.stacks_of(lasting), 0, "then one stack per tick")
	var plain := _custom(&"cond.test_plain", "Plain", 5, [])
	dummy.conditions.apply(plain, 2)
	dummy.conditions.tick()
	assert_eq(dummy.conditions.stacks_of(plain), 1, "without the flag the first tick decays (G1)")


func test_a_max_hp_condition_never_drains_hp() -> void:
	var vigor := StatModifierConditionEffect.new()
	vigor.stat = _fx.game.stat_max_health
	vigor.value_per_stack = 5.0
	var def := _custom(&"cond.test_vigor", "Vigor", 5, [vigor], Enums.DecayMode.LOSE_PER_TURN,
			false)
	var hp := _hero.stats.hp
	var changes: Array[int] = [0]
	var count := func() -> void:
		changes[0] += 1
	hp.changed.connect(count)
	_hero.conditions.apply(def, 2)
	assert_near(hp.maximum(), 60.0)
	assert_near(hp.current, 60.0, 0.0001, "a full pool stays full (README E9)")
	assert_eq(changes[0], 1, "one change for the whole application")
	hp.damage(10.0)
	_hero.conditions.apply(def, 1)
	assert_near(hp.maximum(), 65.0)
	assert_near(hp.current, 55.0, 0.0001, "the restack added only the net +5: the missing 10 HP stay missing")
	_hero.conditions.tick()
	assert_near(hp.maximum(), 60.0)
	assert_near(hp.current, 55.0, 0.0001, "a decay clamps nothing below the new maximum")


func test_two_stat_effects_on_one_stat_keep_their_own_modifiers() -> void:
	var small := StatModifierConditionEffect.new()
	small.stat = _fx.game.stat_attack
	small.value_per_stack = 1.0
	var big := StatModifierConditionEffect.new()
	big.stat = _fx.game.stat_attack
	big.value_per_stack = 2.0
	var def := _custom(&"cond.test_fury", "Fury", 5, [small, big])
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(def, 2)
	assert_near(dummy.stats.value(_fx.game.stat_attack), 6.0, 0.0001, "both effects count (README E10)")
	dummy.conditions.apply(def, 1)
	assert_near(dummy.stats.value(_fx.game.stat_attack), 9.0)
	dummy.conditions.remove(def)
	assert_near(dummy.stats.value(_fx.game.stat_attack), 0.0)


func test_auras_attach_and_detach_by_instance() -> void:
	var aura := SpawnVisualConditionEffect.new()
	aura.attachment_id = &"shield"
	var other := _custom(&"cond.test_ward", "Warded", 2, [aura], Enums.DecayMode.LOSE_PER_TURN,
			false)
	_fx.events()
	_fx.condition(_hero, &"cond.shield", 2, _hero)
	_hero.conditions.apply(other, 1)
	var attached := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.ATTACH)
	assert_eq(attached.size(), 2)
	assert_eq(attached[0].tag, &"shield")
	assert_eq(attached[0].entity_id, _hero.id)
	assert_ne(attached[0].int_value, attached[1].int_value, "two conditions never share one aura (README E14)")
	_hero.conditions.tick()
	var detached := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.DETACH)
	assert_eq(detached.size(), 1, "the 1-stack ward expired")
	assert_eq(detached[0].int_value, attached[1].int_value, "keyed by the instance uid")
	_hero.conditions.tick()
	detached = CombatFixture.of_kind(_fx.events(), Enums.VisualKind.DETACH)
	assert_eq(detached.size(), 1)
	assert_eq(detached[0].int_value, attached[0].int_value)


func test_guarded_registers_a_modify_hook_that_reads_the_live_stacks() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	_fx.condition(dummy, &"cond.shield", 3)
	assert_eq(dummy.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), 1)
	_fx.run.damage.apply(CombatFixture.hit(_hero, dummy, 10.0, null))
	assert_near(dummy.stats.hp.current, 93.0, 0.0001, "10 - 3")
	dummy.conditions.tick()
	_fx.run.damage.apply(CombatFixture.hit(_hero, dummy, 10.0, null))
	assert_near(dummy.stats.hp.current, 85.0, 0.0001, "10 - 2 after a decay")
	dummy.conditions.tick()
	dummy.conditions.tick()
	assert_eq(dummy.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE), 0, "the expiry removed exactly its hook")
	var reduce := _cond(&"cond.shield").effects[0] as DamageReductionConditionEffect
	assert_near(reduce.reduction_for(5), 5.0, 0.0001, "1 per stack (DECISIONS G8)")
	assert_near(reduce.reduction_for(0), 0.0)


func test_changed_fires_on_every_change_only() -> void:
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	var changes: Array[int] = [0]
	var count := func() -> void:
		changes[0] += 1
	dummy.conditions.changed.connect(count)
	dummy.conditions.tick()
	assert_eq(changes[0], 0, "nothing active")
	_fx.condition(dummy, &"cond.enraged", 1)
	assert_eq(changes[0], 1)
	dummy.conditions.tick()
	assert_eq(changes[0], 1, "a permanent condition does not change on a tick")
	_fx.condition(dummy, &"cond.burn", 1)
	dummy.conditions.tick()
	assert_eq(changes[0], 3, "the apply, then the tick that expired the Burn")
	dummy.conditions.remove(_cond(&"cond.enraged"))
	assert_eq(changes[0], 4)


func test_describe_lines() -> void:
	var burn := _cond(&"cond.burn").effects[0] as TickDamageConditionEffect
	assert_eq(burn.describe(2), "Takes 2 Fire per stack at the start of each turn: 4 next turn.")
	var weaken := _cond(&"cond.weakened").effects[0] as StatModifierConditionEffect
	assert_eq(weaken.describe(2), "-2 Attack")
	var guard := _cond(&"cond.shield").effects[0] as DamageReductionConditionEffect
	assert_eq(guard.describe(5), "Each hit taken is reduced by 1 per stack: -5 now.")
	assert_eq(ConditionEffect.new().describe(1), "")
	var rot := TickDamageConditionEffect.new()
	rot.pct_max_hp_per_stack = 0.05
	assert_eq(rot.describe(3), "Takes 5% of max HP per stack at the start of each turn.", "no fixed amount to state")
	assert_eq(TickDamageConditionEffect.new().describe(1), "", "a tick that deals nothing says nothing")
	var might := StatModifierConditionEffect.new()
	might.stat = _fx.game.stat_strength
	might.value_per_stack = 0.1
	might.mod_type = Enums.StatModType.PERCENT_ADD
	assert_eq(might.describe(2), "+20% Strength")
	might.mod_type = Enums.StatModType.PERCENT_MULT
	assert_eq(might.describe(2), "×1.2 Strength", "the multiplicative form of UI_DESIGN 5.5")
	assert_eq(might.describe(2), EquippableFacet.stat_grant_text(_grant(might.stat, 0.2, might.mod_type)),
			"the same text as gear")
	assert_eq(StatModifierConditionEffect.new().describe(1), "", "no stat")


func test_find_matches_by_id_and_dispose_runs_nothing() -> void:
	var trail: Array[String] = []
	var def := _custom(&"cond.test_twin", "Twin", 3, [CombatRecordingEffect.make("twin", trail)])
	var twin := _custom(&"cond.test_twin", "Twin", 3, [])
	var dummy := _fx.spawn_monster(Vector2i(4, 4))
	dummy.conditions.apply(def, 2)
	assert_eq(dummy.conditions.find(twin), dummy.conditions.instances()[0], "a definition with the same id")
	assert_null(dummy.conditions.find(null))
	assert_null(dummy.conditions.find(_cond(&"cond.burn")))
	trail.clear()
	var component := dummy.conditions
	component.dispose()
	assert_eq(component.instances().size(), 0)
	assert_eq(trail.size(), 0, "dispose runs no effect")
	component.tick()
	assert_eq(trail.size(), 0)
