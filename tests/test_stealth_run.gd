extends TestCase
## Sneaking and sneak attacks in a run (roadmap milestone 10, slice 2; DECISIONS ST8 to ST12, ST18, ST20, ST21;
## ARCHITECTURE §29.3, §29.4): the free toggle and its lines and refusals, the creeping round of a step right after a
## step, members stepping every other turn and holding their fire (an Attack order excepted), and the sneak attack's
## double damage per hit, its popup, its log qualifier and its previews. Every round runs through the real TurnSystem.

const GUARDIAN := "m1"

var _fx: RunFixture
var _sneak_events: Array[bool] = []


func before_each() -> void:
	_sneak_events.clear()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _open(width: int, height: int, hero_cell: Vector2i, game: GameConfig = null) -> RunFixture:
	_fx = RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true, game)
	_fx.open_arena(width, height, hero_cell)
	_fx.run.sneak_changed.connect(func(on: bool) -> void: _sneak_events.append(on))
	return _fx


# A started run with a level-3 Guardian ("Brannoc") in the party, moved to an open arena: the hero on
# [param hero_cell], Brannoc on [param member_cell].
func _party(width: int, height: int, hero_cell: Vector2i, member_cell: Vector2i) -> Entity:
	var profile := RunFixture.kit_profile()
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = PackedStringArray([GUARDIAN])
	_fx.opening = _fx.run.start()
	var run := _fx.run
	var member := run.party.members[0]
	var travellers: Array[Entity] = [run.player, member]
	for e: Entity in run.registry.live():
		if not travellers.has(e):
			run.factory.despawn(e, true)
	run.turns.scheduler.clear()
	run.registry.clear_except_all(travellers)
	for e: Entity in travellers:
		run.current_floor.occupancy.remove(e)
	run.close_stash()
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	var dfloor := DungeonFloor.from_text(rows)
	dfloor.spawn = hero_cell
	run.current_floor = dfloor
	dfloor.occupancy.move(run.player, hero_cell)
	dfloor.occupancy.move(member, member_cell)
	run.recorder.take_batch()
	run.update_fov()
	return member


func _plain() -> GameConfig:
	var plain := DB.config.duplicate() as GameConfig
	plain.stealth = null
	return plain


func _popups(batch: VisualBatch, tag: StringName) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.POPUP):
		if ev.tag == tag:
			out.append(ev)
	return out


# The hero's MOVE events in [param batch].
func _moves_of(batch: VisualBatch, entity_id: int) -> int:
	var count := 0
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.MOVE):
		if ev.entity_id == entity_id:
			count += 1
	return count


func _lines(batches: Array[VisualBatch]) -> PackedStringArray:
	var out := PackedStringArray()
	for batch: VisualBatch in batches:
		out.append_array(RunFixture.log_lines(batch))
	return out


# --- the mode ------------------------------------------------------------------------------------------------------


func test_sneaking_is_free_logs_its_lines_and_signals() -> void:
	_open(10, 7, Vector2i(2, 3))
	var round_before := _fx.run.turns.round_index
	assert_eq(_fx.run.set_sneaking(true), "")
	assert_true(_fx.run.is_sneaking())
	assert_eq(_fx.run.turns.round_index, round_before, "free: no round passes (ST9)")
	assert_eq(_fx.messages, PackedStringArray([Stealth.LINE_ON]))
	assert_eq(_sneak_events, [true])
	assert_eq(_fx.run.set_sneaking(true), "", "asking again changes nothing")
	assert_eq(_fx.messages.size(), 1)
	assert_eq(_fx.run.set_sneaking(false), "")
	assert_false(_fx.run.is_sneaking())
	assert_eq(_fx.messages, PackedStringArray([Stealth.LINE_ON, Stealth.LINE_OFF]))
	assert_eq(_sneak_events, [true, false])


func test_sneaking_is_refused_without_the_rules() -> void:
	_open(10, 7, Vector2i(2, 3), _plain())
	assert_eq(_fx.run.set_sneaking(true), Stealth.OFF_REASON)
	assert_false(_fx.run.is_sneaking())
	assert_eq(_fx.messages.size(), 0)
	assert_eq(_fx.run.set_sneaking(false), "", "stopping is never refused")


func test_sneaking_is_refused_in_a_bout() -> void:
	var rules := DB.config.colosseum
	var stored := RunFixture.kit_profile()
	var selection := RunSelection.make_bout(stored.name,
			ColosseumBoard.roll(rules, 20261119, DB.config).bout(Enums.BoutTier.NOVICE), rules)
	selection.bout_paid = {"fee": rules.fee_of(Enums.BoutTier.NOVICE), "pay": 0, "lines": []}
	var run := RunSession.create(DB.config, selection, stored, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	run.start()
	assert_true(run.is_bout())
	assert_eq(run.set_sneaking(true), Stealth.BOUT_REASON, "ST12: nowhere to hide in the arena")
	assert_false(run.is_sneaking())
	run.dispose()


func test_sneaking_lasts_across_floors() -> void:
	_fx = RunFixture.make()
	assert_eq(_fx.run.set_sneaking(true), "")
	_fx.run.descend()
	assert_true(_fx.run.is_sneaking(), "the mode lasts until toggled off")


# --- slower --------------------------------------------------------------------------------------------------------


func test_a_step_right_after_a_step_creeps_a_turn_first() -> void:
	_open(14, 7, Vector2i(2, 3))
	_fx.run.set_sneaking(true)
	var hero := _fx.run.player
	var start := _fx.batches.size()
	var round_before := _fx.run.turns.round_index
	assert_true(_fx.submit(MoveAction.new(Vector2i(3, 3))).accepted)
	assert_eq(_fx.batches.size() - start, 1, "a step after the start: one round")
	assert_eq(hero.cell, Vector2i(3, 3))
	assert_true(_fx.submit(MoveAction.new(Vector2i(4, 3))).accepted)
	assert_eq(_fx.batches.size() - start, 3, "a step right after a step: two rounds, two batches (ST10, ST18)")
	assert_eq(_fx.run.turns.round_index - round_before, 3)
	assert_eq(_moves_of(_fx.batches[start + 1], hero.id), 0, "the creeping round: the hero stands still")
	assert_eq(_moves_of(_fx.batches[start + 2], hero.id), 1, "then the step")
	assert_eq(hero.cell, Vector2i(4, 3))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var before_step := _fx.batches.size()
	assert_true(_fx.submit(MoveAction.new(Vector2i(5, 3))).accepted)
	assert_eq(_fx.batches.size() - before_step, 1, "a step after a wait takes one round")


func test_walking_steps_take_one_round_each() -> void:
	_open(14, 7, Vector2i(2, 3))
	var start := _fx.batches.size()
	for x in [3, 4, 5]:
		assert_true(_fx.submit(MoveAction.new(Vector2i(x, 3))).accepted)
	assert_eq(_fx.batches.size() - start, 3)


func test_the_step_is_dropped_when_its_cell_is_taken_while_creeping() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(6, 3))
	goblin.brain.notice_silently(Vector2i(2, 3))
	_fx.run.set_sneaking(true)
	assert_true(_fx.submit(MoveAction.new(Vector2i(3, 3))).accepted)
	assert_eq(goblin.cell, Vector2i(5, 3), "the hunter closes in")
	var start := _fx.batches.size()
	assert_true(_fx.submit(MoveAction.new(Vector2i(4, 3))).accepted, "the step was valid when submitted")
	assert_eq(goblin.cell, Vector2i(4, 3), "the goblin took the cell during the creeping round")
	assert_eq(_fx.batches.size() - start, 1, "the step's round does not happen (ST18)")
	assert_eq(_fx.run.player.cell, Vector2i(3, 3))


func test_a_sneaking_member_never_steps_two_turns_in_a_row() -> void:
	var member := _party(20, 7, Vector2i(3, 3), Vector2i(2, 3))
	_fx.run.set_sneaking(true)
	var stepped: Array[bool] = []
	for x in range(4, 14):
		var start := _fx.batches.size()
		_fx.submit(MoveAction.new(Vector2i(x, 3)))
		for i in range(start, _fx.batches.size()):
			stepped.append(_moves_of(_fx.batches[i], member.id) > 0)
	assert_true(stepped.count(true) >= 3, "Brannoc followed: %s" % [stepped])
	for i in range(1, stepped.size()):
		assert_false(stepped[i] and stepped[i - 1], "never two steps in a row (round %d of %s)" % [i, stepped])


func test_a_sneaking_member_holds_its_fire_against_an_unaware_enemy() -> void:
	var member := _party(14, 7, Vector2i(3, 3), Vector2i(4, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	_fx.run.set_sneaking(true)
	_fx.wait_rounds(1)
	assert_near(goblin.stats.hp.current, goblin.stats.hp.maximum(), 0.001, "Brannoc beside it did not strike (ST11)")
	assert_false(goblin.brain.noticed, "the goblin only glimpsed the party")
	assert_true(goblin.brain.is_suspicious())
	assert_eq(_fx.run.order(member.id, Enums.CompanionOrder.ATTACK, goblin.id), "")
	_fx.wait_rounds(1)
	assert_true(goblin.stats.hp.current < goblin.stats.hp.maximum() or not goblin.is_alive(),
			"an Attack order strikes an unaware enemy, before its second look")
	assert_true(_sneak_line_of(member), "the order's first hit is a sneak attack: %s" % [_lines(_fx.batches)])


# --- sneak attacks -------------------------------------------------------------------------------------------------


func test_a_sneak_attack_doubles_the_hit_and_says_so() -> void:
	_open(10, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	_fx.run.set_sneaking(true)
	var basic := _fx.run.player.skills.basic_attack()
	assert_true(_fx.run.queries.sneak_attack_on(goblin.id))
	var sneaky := _fx.run.queries.predict(basic, goblin.id)
	goblin.brain.noticed = true
	var plain := _fx.run.queries.predict(basic, goblin.id)
	assert_false(_fx.run.queries.sneak_attack_on(goblin.id))
	goblin.brain.noticed = false
	assert_near(sneaky.x, plain.x * 2.0, 0.001, "the preview doubles (ST8)")
	var hp := goblin.stats.hp.current
	assert_true(_fx.submit(_fx.run.queries.bump_action(goblin.cell)).accepted)
	var lost := hp - goblin.stats.hp.current if goblin.is_alive() else hp
	var batch := _fx.batches[_fx.batches.size() - 1]
	assert_true(is_equal_approx(lost, sneaky.x) or is_equal_approx(lost, sneaky.y) or not goblin.is_alive(),
			"the hit lost %s, the preview %s" % [lost, sneaky])
	var marks := _popups(batch, Stealth.SNEAK_TAG)
	assert_eq(marks.size(), 1, "one sneak attack popup")
	assert_eq(marks[0].text, Stealth.SNEAK_TEXT)
	assert_eq(marks[0].color, Stealth.SNEAK_COLOR)
	var found := false
	for line: String in RunFixture.log_lines(batch):
		if line.contains("(sneak attack)"):
			found = true
	assert_true(found, "the hit line says it: %s" % [RunFixture.log_lines(batch)])


func test_only_the_first_hit_is_a_sneak_attack() -> void:
	_open(10, 7, Vector2i(2, 3))
	var ogre := _fx.spawn(&"enemy.ogre2", Vector2i(3, 3))
	_fx.run.set_sneaking(true)
	assert_true(_fx.submit(_fx.run.queries.bump_action(ogre.cell)).accepted)
	assert_true(ogre.brain.noticed, "the hit alerted it")
	var first := RunFixture.log_lines(_fx.last_batch())
	assert_true(_fx.submit(_fx.run.queries.bump_action(ogre.cell)).accepted)
	var second := RunFixture.log_lines(_fx.last_batch())
	assert_true(" ".join(first).contains("(sneak attack)"))
	assert_false(" ".join(second).contains("(sneak attack)"), "the second attack is a plain hit")
	assert_eq(_popups(_fx.last_batch(), Stealth.SNEAK_TAG).size(), 0)


func test_a_walking_hero_sneak_attacks_an_enemy_that_has_not_decided_yet() -> void:
	_open(10, 7, Vector2i(2, 3))
	var ogre := _fx.spawn(&"enemy.ogre2", Vector2i(3, 3))
	assert_true(_fx.submit(_fx.run.queries.bump_action(ogre.cell)).accepted)
	assert_true(" ".join(RunFixture.log_lines(_fx.last_batch())).contains("(sneak attack)"),
			"a sneak attack is about the enemy's awareness, not the mode")


func test_ticks_reactions_and_plain_hits_are_never_sneak_attacks() -> void:
	_open(10, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var stealth := _fx.run.stealth
	var hero := _fx.run.player
	var req := DamageRequest.new()
	req.attacker_id = hero.id
	req.victim_id = goblin.id
	req.amount = 5.0
	req.source_skill = hero.skills.basic_attack()
	assert_true(stealth.is_sneak_attack(_fx.run, req, hero, goblin), "a skill's hit on an unaware enemy")
	req.is_dot = true
	assert_false(stealth.is_sneak_attack(_fx.run, req, hero, goblin), "a tick never")
	req.is_dot = false
	req.source_passive = PassiveDef.new()
	assert_false(stealth.is_sneak_attack(_fx.run, req, hero, goblin), "a reaction never")
	req.source_passive = null
	req.source_skill = null
	assert_false(stealth.is_sneak_attack(_fx.run, req, hero, goblin), "a hit naming no skill never")
	req.source_skill = hero.skills.basic_attack()
	assert_false(stealth.is_sneak_attack(_fx.run, req, goblin, hero), "an enemy's hit never")
	goblin.brain.notice_silently(hero.cell)
	assert_false(stealth.is_sneak_attack(_fx.run, req, hero, goblin), "an aware enemy never")


func test_a_blast_sneak_attacks_every_unaware_victim() -> void:
	_open(14, 9, Vector2i(2, 4))
	var fireball := DB.get_def(&"skill.fireball") as SkillDef
	_fx.run.player.skills.learn(fireball)
	var unaware := _fx.spawn(&"enemy.ogre2", Vector2i(6, 4))
	var aware := _fx.spawn(&"enemy.ogre2", Vector2i(6, 5))
	aware.brain.notice_silently(Vector2i(2, 4))
	var plan := CastPlan.single(fireball, Vector2i(6, 4))
	assert_true(_fx.submit(UseSkillAction.new(fireball, plan)).accepted)
	var text := " ".join(RunFixture.log_lines(_fx.last_batch()))
	assert_eq(text.count("(sneak attack)"), 1, "only the unaware ogre: %s" % text)
	assert_eq(_popups(_fx.last_batch(), Stealth.SNEAK_TAG).size(), 1)
	assert_eq(_popups(_fx.last_batch(), Stealth.SNEAK_TAG)[0].entity_id, unaware.id)


func test_without_the_rules_there_is_no_sneak_attack() -> void:
	_open(10, 7, Vector2i(2, 3), _plain())
	var ogre := _fx.spawn(&"enemy.ogre2", Vector2i(3, 3))
	assert_false(_fx.run.queries.sneak_attack_on(ogre.id))
	assert_true(_fx.submit(_fx.run.queries.bump_action(ogre.cell)).accepted)
	assert_false(" ".join(RunFixture.log_lines(_fx.last_batch())).contains("sneak attack"))


# True when a logged line of the run is a sneak attack by [param member].
func _sneak_line_of(member: Entity) -> bool:
	for line: String in _lines(_fx.batches):
		if line.begins_with(member.member_name) and line.contains("(sneak attack)"):
			return true
	return false
