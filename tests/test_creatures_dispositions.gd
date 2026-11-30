extends TestCase
## BE phase B3 (GDD §11.1, §11.2, §11.4, §11.5, §11.11): the disposition layer on small arenas of a real run with the
## shipped creatures. A Hostile notices the hero and its pack closes in; a Passive creature perceives the hero without
## noticing it and never attacks first, until the hero's hit provokes it and its herd; group alerts stop at 8 cells
## and at the activity bubble; a Timid creature flees once provoked and bites when cornered; a Skittish one flees
## inside 4 cells, 7 once provoked; a provoked creature calms down after 10 turns without the hero; guardians answer
## their ward; the header words and threat rules follow §11.11.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_spawning_makes_an_island_creature() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(10, 5))
	assert_eq(boar.home, Vector2i(10, 5), "home is the spawn cell")
	assert_eq(boar.roam_radius, 6)
	assert_eq(boar.leash, 14)
	assert_eq(boar.disposition, Enums.Disposition.PASSIVE)
	assert_true(boar.brain.is_be())
	var stag := _fx.spawn(&"enemy.stag", Vector2i(14, 5))
	assert_eq(stag.disposition, Enums.Disposition.SKITTISH)
	assert_eq(stag.leash, -1, "Skittish kinds have no leash")
	var wraith := _fx.spawn(&"enemy.shadow_wraith_be", Vector2i(16, 9))
	assert_true(wraith.lurking, "the Shadow Wraith spawns lurking")
	assert_eq(wraith.roam_radius, 0)
	var dd := _fx.spawn(&"enemy.skeleton", Vector2i(17, 2))
	assert_false(dd.brain.is_be(), "DD's monsters keep DD's rules")
	assert_eq(dd.home, Entity.NO_CELL)


func test_a_hostile_notices_the_hero_and_its_pack_closes_in() -> void:
	_arena(24, 12, Vector2i(3, 5))
	var rat := _fx.spawn(&"enemy.giant_rat", Vector2i(9, 5))
	var mate := _fx.spawn(&"enemy.giant_rat", Vector2i(13, 5))
	CreatureSpawns.join_group(rat, [mate] as Array[Entity])
	_fx.run.recorder.take_batch()
	var action := rat.brain.decide()
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	assert_true(rat.brain.noticed)
	assert_true(lines.has("The Giant Rat notices you!"), str(lines))
	assert_true(lines.has("The pack closes in!"), str(lines))
	assert_true(mate.brain.noticed, "its pack mate (10 cells from the hero) noticed with it")
	assert_eq(mate.brain.last_seen, _fx.run.player.cell)
	var move := action as MoveAction
	assert_not_null(move, "it closes in")
	if move != null:
		assert_true(Dir8.chebyshev(move.to, _fx.run.player.cell) < 6)


func test_a_passive_creature_perceives_without_noticing_and_never_attacks_first() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(4, 5), {"level": 8})
	_fx.run.recorder.take_batch()
	for _i in 3:
		var action := boar.brain.decide()
		assert_false(action is UseSkillAction, "a calm boar never attacks")
	assert_false(boar.brain.noticed, "no notice: no \"!\"")
	assert_eq(boar.brain.last_seen, _fx.run.player.cell, "but it tracks the hero")
	assert_eq(RunFixture.log_lines(_fx.run.recorder.take_batch()).size(), 0)
	assert_eq(Dispositions.header_word(boar), "PASSIVE")


func test_the_hero_s_hit_provokes_a_passive_creature_and_its_herd_turns() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(4, 5), {"level": 8})
	var mate := _fx.spawn(&"enemy.wild_boar", Vector2i(7, 7), {"level": 8})
	var far := _fx.spawn(&"enemy.wild_boar", Vector2i(14, 9), {"level": 8})
	CreatureSpawns.join_group(boar, [mate, far] as Array[Entity])
	var result := _fx.submit(_fx.run.queries.bump_action(Vector2i(4, 5)))
	assert_true(result.accepted, result.reason)
	var lines := RunFixture.log_lines(_fx.last_batch())
	assert_true(boar.provoked, "the hit provokes it")
	assert_true(lines.has("The Wild Boar is provoked!"), str(lines))
	assert_true(lines.has("The herd turns on you!"), str(lines))
	assert_true(mate.provoked, "a herd mate within 8 cells turns too")
	assert_false(far.provoked, "a herd mate 10 cells away does not")
	assert_true(Dispositions.is_threat(boar))
	assert_false(Dispositions.is_threat(far))
	# Provoked and adjacent, it fights back with its Chaser behaviour.
	var answer := boar.brain.decide()
	assert_true(answer is UseSkillAction, "it fights back")


func test_group_alerts_reach_only_members_inside_the_bubble() -> void:
	_arena(40, 9, Vector2i(2, 4))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(22, 4))
	var inside := _fx.spawn(&"enemy.wild_boar", Vector2i(25, 4))
	var outside := _fx.spawn(&"enemy.wild_boar", Vector2i(28, 4))
	CreatureSpawns.join_group(boar, [inside, outside] as Array[Entity])
	boar.brain.last_seen = _fx.run.player.cell
	Dispositions.provoke(boar.brain, true)
	assert_true(inside.provoked, "23 cells from the hero: inside the bubble")
	assert_false(outside.provoked, "26 cells from the hero: frozen, never alerted")


func test_a_timid_creature_flees_once_provoked_and_bites_when_cornered() -> void:
	_arena(16, 9, Vector2i(3, 4))
	var goblin := _fx.spawn(&"enemy.coin_goblin", Vector2i(5, 4), {"level": 5})
	var calm := goblin.brain.decide()
	assert_false(calm is UseSkillAction)
	assert_false(goblin.brain.fleeing, "a calm goblin does not flee")
	_fx.run.recorder.take_batch()
	goblin.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	assert_true(goblin.provoked)
	assert_true(lines.has("The Coin Goblin panics and runs!"), str(lines))
	var away := goblin.brain.decide() as MoveAction
	assert_not_null(away, "it flees")
	if away != null:
		assert_eq(Dir8.chebyshev(away.to, _fx.run.player.cell), 3, "one step farther")
	assert_eq(Dispositions.header_word(goblin), "FLEEING")
	# Cornered at the end of a corridor, it bites the adjacent hero.
	var rows: Array[String] = ["#######", "#.....#", "#######"]
	_fx.arena(rows, Vector2i(4, 1))
	var cornered := _fx.spawn(&"enemy.coin_goblin", Vector2i(5, 1), {"level": 5})
	cornered.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	_fx.run.recorder.take_batch()
	var bite := cornered.brain.decide()
	assert_true(bite is UseSkillAction, "cornered and adjacent: it bites")
	assert_true(cornered.brain.cornered)
	assert_eq(Dispositions.header_word(cornered), "CORNERED")
	assert_true(RunFixture.log_lines(_fx.run.recorder.take_batch()).has("The Coin Goblin is cornered!"))
	cornered.brain.decide()
	assert_false(RunFixture.log_lines(_fx.run.recorder.take_batch()).has("The Coin Goblin is cornered!"),
			"logged once per flee")
	assert_true(Dispositions.is_threat(cornered), "cornered and adjacent: a threat")


func test_a_skittish_creature_flees_inside_its_trigger_which_widens_once_provoked() -> void:
	_arena(24, 13, Vector2i(3, 6))
	var at_five := _fx.spawn(&"enemy.stag", Vector2i(8, 6))
	at_five.brain.decide()
	assert_false(at_five.brain.fleeing, "5 cells: beyond the flee radius")
	_fx.run.factory.despawn(at_five, true)
	var at_four := _fx.spawn(&"enemy.stag", Vector2i(7, 6))
	var away := at_four.brain.decide() as MoveAction
	assert_not_null(away, "4 cells: it flees")
	assert_true(at_four.brain.fleeing)
	assert_false(at_four.brain.noticed, "unprovoked, it never notices")
	_fx.run.factory.despawn(at_four, true)
	var provoked := _fx.spawn(&"enemy.stag", Vector2i(9, 6), {"level": 5})
	provoked.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	var bolt := provoked.brain.decide() as MoveAction
	assert_not_null(bolt, "provoked, it flees from 6 cells (trigger 7)")
	assert_eq(Dispositions.disposition_line(provoked), "Skittish: flees when you come within 4 cells.")


func test_a_provoked_creature_calms_down_after_ten_turns_without_the_hero() -> void:
	var rows: Array[String] = [
		"##############################",
		"#........#...................#",
		"#........#...................#",
		"##############################",
	]
	_arena_rows(rows, Vector2i(2, 1))
	var owlbear := _fx.spawn(&"enemy.owlbear", Vector2i(20, 1), {"level": 5})
	owlbear.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	assert_true(owlbear.provoked)
	_fx.run.recorder.take_batch()
	for _i in _fx.run.game.rules.forget_turns:
		owlbear.brain.decide()
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	assert_false(owlbear.provoked, "it calmed down")
	assert_false(owlbear.brain.noticed)
	assert_true(lines.has("The Owlbear calms down."), str(lines))


func test_guardians_answer_their_ward() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var chest := _fx.spawn(&"prop.chest", Vector2i(10, 5))
	var armor := _fx.spawn(&"enemy.living_armor", Vector2i(11, 5), {"level": 9})
	Dispositions.make_guardian(armor, chest, 0, 6)
	assert_eq(armor.ward_id, chest.id)
	assert_eq(armor.group_id, chest.id)
	assert_eq(armor.roam_radius, 0)
	assert_eq(armor.leash, 6)
	_fx.run.recorder.take_batch()
	assert_eq(Dispositions.ward_disturbed(_fx.run, chest), 1, "opening its chest wakes it")
	assert_true(armor.provoked)
	assert_true(RunFixture.log_lines(_fx.run.recorder.take_batch()).has("The Living Armor is provoked!"))
	# A hit on a ward (a structure) reaches its guardians through the run's VICTIM_ALERTED observer.
	var post := _fx.spawn(&"enemy.zombie", Vector2i(15, 9), {"level": 9})
	var guard := _fx.spawn(&"enemy.wild_boar", Vector2i(17, 9), {"level": 8})
	Dispositions.make_guardian(guard, post)
	Dispositions.install(_fx.run)
	Dispositions.install(_fx.run)
	assert_eq(_fx.run.hooks.handler_count(HookRegistry.VICTIM_ALERTED) >= 1, true)
	var alert := AlertContext.new()
	alert.run = _fx.run
	alert.victim = post
	alert.source = _fx.run.player
	_fx.run.hooks.dispatch(HookRegistry.VICTIM_ALERTED, alert)
	assert_true(guard.provoked, "its ward was hit")


func test_header_words_and_lines() -> void:
	_arena(24, 12, Vector2i(3, 5))
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(18, 5), {"level": 9})
	assert_eq(Dispositions.header_word(ogre), "UNAWARE")
	assert_eq(Dispositions.threat_line(ogre), "Hasn't noticed you · notices you within 7 cells.")
	ogre.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	assert_eq(Dispositions.header_word(ogre), "SEARCHING", "noticed, but 15 cells off: not perceived")
	_fx.run.current_floor.occupancy.move(ogre, Vector2i(8, 5))
	assert_eq(Dispositions.header_word(ogre), "HUNTING YOU")
	assert_eq(Dispositions.disposition_line(ogre), "Hostile: hunts you once it notices you.")
	var goblin := _fx.spawn(&"enemy.coin_goblin", Vector2i(18, 9))
	assert_eq(Dispositions.header_word(goblin), "TIMID")
	assert_eq(Dispositions.threat_line(goblin), "Won't attack unless provoked.")
	assert_eq(Dispositions.disposition_line(goblin), "Timid: flees if attacked; bites when cornered.")
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(20, 2))
	assert_eq(Dispositions.disposition_line(boar), "Passive: fights back if attacked.")
	boar.evading = true
	assert_eq(Dispositions.header_word(boar), "EVADING")
	assert_false(Dispositions.is_threat(boar), "an evading creature is no threat")
	assert_true(Dispositions.fight_of(boar.template) is ChaserBehavior, "the boar fights as a Chaser")
	assert_true(Dispositions.fight_of(ogre.template) is BruteBehavior)
	assert_null(Dispositions.fight_of(goblin.template), "a Timid creature never fights")


func test_the_shadow_wraith_lurks_until_the_hero_comes_within_two() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var wraith := _fx.spawn(&"enemy.shadow_wraith_be", Vector2i(6, 5), {"level": 8})
	assert_true(wraith.lurking)
	assert_false(wraith.brain.decide() is MoveAction, "3 cells: it waits, hidden")
	assert_true(wraith.lurking)
	_fx.run.current_floor.occupancy.move(wraith, Vector2i(5, 5))
	_fx.run.recorder.take_batch()
	var action := wraith.brain.decide()
	assert_false(wraith.lurking, "2 cells: it rises")
	assert_true(wraith.brain.noticed)
	assert_true(RunFixture.log_lines(_fx.run.recorder.take_batch()).has("A Shadow Wraith rises from the dark!"))
	assert_true(action is MoveAction, "and acts as a Chaser that same turn")


func test_an_evading_creature_cannot_be_provoked_or_notice() -> void:
	_arena(20, 12, Vector2i(3, 5))
	var boar := _fx.spawn(&"enemy.wild_boar", Vector2i(5, 5))
	boar.evading = true
	boar.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	assert_false(boar.provoked)
	var rat := _fx.spawn(&"enemy.giant_rat", Vector2i(6, 7))
	rat.evading = true
	rat.brain.update_perception()
	assert_false(rat.brain.noticed, "an evading creature cannot notice the hero")


# A fresh run of the shipped content on an open arena.
func _arena(width: int, height: int, hero: Vector2i) -> void:
	_fx = RunFixture.make()
	_fx.open_arena(width, height, hero)
	_fx.run.recorder.take_batch()


# A fresh run on the arena drawn by [param rows].
func _arena_rows(rows: Array[String], hero: Vector2i) -> void:
	_fx = RunFixture.make()
	_fx.arena(rows, hero)
	_fx.run.recorder.take_batch()
