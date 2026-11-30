extends TestCase
## Stuns (DECISIONS CU22, CU35, X12; ARCHITECTURE §35.4; UI_DESIGN 28.1): a stunned monster loses its turn (the stack
## its tick takes is that turn), its awareness still updates and hurting it does not end the stun; applied to the
## player's faction a stun is refused with "Unaffected" and nothing is applied, so no player turn is ever skipped.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_a_stunned_monster_loses_its_turn_then_acts() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(3, 3))
	var hero := _fx.run.player
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.alert_to(hero.cell, hero)
	var stun := _stun("Frozen")
	assert_eq(goblin.conditions.apply(stun, 1, hero.id), 1)
	assert_true(StunConditionEffect.holds(goblin))
	var hp := hero.stats.hp.current
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(hero.stats.hp.current, hp, "the frozen goblin did not attack")
	assert_eq(goblin.cell, Vector2i(4, 3), "nor move")
	assert_false(StunConditionEffect.holds(goblin), "its tick took the one stack")
	assert_true(goblin.brain.noticed, "its awareness still updates")
	var hit := false
	for _i in 3:
		_fx.submit(WaitAction.new())
		if hero.stats.hp.current < hp:
			hit = true
			break
	assert_true(hit, "free again, it attacks")


func test_two_stacks_are_two_turns_and_a_hit_does_not_end_it() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(3, 3))
	var hero := _fx.run.player
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.alert_to(hero.cell, hero)
	goblin.conditions.apply(_stun("Asleep"), 2, hero.id)
	var hp := hero.stats.hp.current
	var fists := hero.skills.basic_attack()
	assert_true(_fx.submit(UseSkillAction.new(fists, CastPlan.at_entity(fists, goblin))).accepted)
	assert_true(StunConditionEffect.holds(goblin), "still asleep after a hit and its first lost turn")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(hero.stats.hp.current, hp, "two turns lost")
	assert_false(StunConditionEffect.holds(goblin))


func test_a_stun_never_holds_the_party() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 7, Vector2i(3, 3))
	var hero := _fx.run.player
	_fx.run.recorder.take_batch()
	var stun := _stun("Stunned")
	assert_eq(hero.conditions.refusal_of(stun), StunConditionEffect.UNAFFECTED)
	assert_eq(hero.conditions.apply(stun, 2), 0, "refused")
	assert_eq(hero.conditions.stacks_of(stun), 0)
	var popups: Array[VisualEvent] = []
	for ev: VisualEvent in _fx.run.recorder.take_batch().flattened():
		if ev.kind == Enums.VisualKind.POPUP:
			popups.append(ev)
	assert_eq(popups.size(), 1)
	if popups.is_empty():
		return
	assert_eq(popups[0].text, "Unaffected")
	assert_eq(popups[0].tag, CombatText.POPUP_WORD, "the immune popup's style")
	assert_eq(popups[0].color, CombatText.COLOR_MUTED)
	var line := SkillsWorld.apply_condition(stun, 2).describe()
	assert_eq(line, "Stunned 2 turns (monsters only).")


static func _stun(label: String) -> ConditionDef:
	var condition := SkillsWorld.condition(label, 5, true)
	var effects: Array[ConditionEffect] = [StunConditionEffect.new()]
	condition.effects = effects
	return condition
