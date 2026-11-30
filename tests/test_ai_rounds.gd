extends TestCase
## The enemy AI against its real neighbours, round after round (ARCHITECTURE §6.1 step 5, §7.8; DECISIONS G1, G26-G28):
## brains built by the real EntityFactory (M5) from the shipped templates decide, and the real actions, skills (M7),
## combat and death services (M6) validate and execute what they decide, on built floors and on hand-made ones.
## [method _enemies_act] plays step 5 of the round itself (it predates M10's TurnSystem, which test_turns_round.gd and
## the core integration test drive): the actors of a Scheduler snapshot, each with its turn mark, start-of-turn tick,
## decision, validation and execution. Every decision must validate: the turn system should never have to replace one
## by a wait.

const ROOM: Array[String] = [
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]

var _run: RunSession


func after_each() -> void:
	DungeonAiWorld.teardown(_run)
	_run = null


func test_rounds_on_built_floors_validate_and_replay_identically() -> void:
	var tally := {}
	for run_seed in [12345, 20261022, 77, 4242]:
		for f in 2:
			var first := _play_floor(run_seed, f, 40, tally)
			var second := _play_floor(run_seed, f, 40, {})
			assert_eq(first.md5_text(), second.md5_text(), "seed %d floor %d: the same rounds replay identically" % [
					run_seed, f])
	assert_true(int(tally.get("move", 0)) > 50, "enemies walked: %s" % [tally])
	assert_true(int(tally.get("cast", 0)) > 10, "enemies attacked: %s" % [tally])
	assert_true(int(tally.get("noticed", 0)) > 5, "enemies noticed the player: %s" % [tally])


func test_the_imp_blinks_beside_the_player_then_claws() -> void:
	_make(ROOM)
	var hero := _hero(Vector2i(2, 3))
	var imp := _spawn(&"enemy.imp", Vector2i(9, 3))
	var decided := _enemies_act()
	assert_eq(_skill_of(decided[0]), &"skill.e.blink", "it perceives the player 7 cells away and blinks (G26)")
	assert_eq(Dir8.chebyshev(imp.cell, hero.cell), 1, "beside the player")
	var events := _take_events()
	assert_eq(_kinds_of(events).count(Enums.VisualKind.TELEPORT), 1)
	_next_round()
	assert_eq(_skill_of(_enemies_act()[0]), &"skill.e.claw", "then the claw")
	assert_true(hero.stats.hp.current < hero.stats.hp.maximum())


func test_the_necromancer_raises_a_minion_that_acts_from_the_next_round() -> void:
	_make(ROOM)
	_hero(Vector2i(2, 3))
	var necro := _spawn(&"enemy.necro", Vector2i(7, 3))
	var decided := _enemies_act()
	assert_eq(decided.size(), 1, "the minion did not act in the round of its summoning (G28)")
	assert_eq(_skill_of(decided[0]), &"skill.e.summon")
	var minions: Array[Entity] = []
	for e: Entity in _run.registry.live():
		if e.is_summon:
			minions.append(e)
	assert_eq(minions.size(), 1)
	var minion := minions[0]
	assert_eq(minion.template.id, &"enemy.corpse")
	assert_eq(minion.summoner_id, necro.id)
	assert_eq(minion.faction, necro.faction)
	assert_eq(Dir8.chebyshev(minion.cell, necro.cell), 1)
	assert_true(_run.turns.scheduler.has(minion))
	_next_round()
	decided = _enemies_act()
	assert_eq(decided.size(), 2, "the minion acts now")
	assert_eq(_skill_of(decided[0]), &"skill.e.shadowbolt", "Raise Dead cools down: Shadow Bolt")
	assert_true(decided[1].action is MoveAction or decided[1].action is UseSkillAction, "the minion chases or bites")


func test_the_priest_heals_the_most_wounded_ally_first() -> void:
	_make(ROOM)
	_hero(Vector2i(2, 3))
	var priest := _spawn(&"enemy.priest", Vector2i(8, 3))
	var goblin := _spawn(&"enemy.goblin", Vector2i(10, 5))
	var ogre := _spawn(&"enemy.ogre2", Vector2i(11, 1))
	goblin.stats.hp.current = 4.0
	ogre.stats.hp.current = ogre.stats.hp.maximum() - 1.0
	var decided := _enemies_act()
	assert_eq(decided[0].actor, priest)
	assert_eq(_skill_of(decided[0]), &"skill.e.healally")
	assert_eq(goblin.stats.hp.current, 12.0, "Mend Ally restores 8 to the most wounded (4 of 14)")


func test_the_troll_berserker_enrages_once() -> void:
	_make(ROOM)
	_hero(Vector2i(2, 3))
	var troll := _spawn(&"enemy.trollzerk", Vector2i(5, 3))
	troll.stats.hp.current = troll.stats.hp.maximum() * 0.4
	var enraged := DB.get_def(&"cond.enraged") as ConditionDef
	var casts: Array[StringName] = []
	for _round_index in 5:
		for turn: Dictionary in _enemies_act():
			casts.append(_skill_of(turn))
		_next_round()
	assert_eq(casts[0], &"skill.e.enrage", "wounded and in view: it rages first")
	assert_eq(casts.count(&"skill.e.enrage"), 1, "never again while Enraged is at its cap (Q-AI11)")
	assert_eq(troll.conditions.stacks_of(enraged), 1)
	assert_true(casts.has(&"skill.e.slam"), "it reached the player and slammed: %s" % [casts])


func test_the_kobold_flees_in_the_open_and_fights_when_cornered() -> void:
	_make(ROOM)
	_hero(Vector2i(5, 3))
	var kobold := _spawn(&"enemy.kobold", Vector2i(6, 3))
	var decided := _enemies_act()
	assert_true(decided[0].action is MoveAction, "adjacent in the open: it flees")
	assert_eq(kobold.cell, Vector2i(7, 3))
	DungeonAiWorld.teardown(_run)
	var dead_end: Array[String] = ["#####", "#...#", "#####"]
	_make(dead_end)
	_hero(Vector2i(2, 1))
	_spawn(&"enemy.kobold", Vector2i(3, 1))
	assert_eq(_skill_of(_enemies_act()[0]), &"skill.e.rock", "cornered with Rock Throw ready")
	_next_round()
	assert_eq(_skill_of(_enemies_act()[0]), &"skill.e.claw", "cornered while it cools down: it bites (G27, I1)")


func test_the_mage_holds_its_range_while_cooling_down() -> void:
	_make(ROOM)
	_hero(Vector2i(2, 3))
	var mage := _spawn(&"enemy.mage2", Vector2i(7, 3))
	var plan: Array[String] = []
	for _round_index in 4:
		var turn: Dictionary = _enemies_act()[0]
		plan.append("wait" if turn.action is WaitAction else String(_skill_of(turn)))
		_next_round()
	assert_eq(plan, ["skill.e.frostbolt", "wait", "skill.e.frostbolt", "wait"] as Array[String])
	assert_eq(mage.cell, Vector2i(7, 3), "it never walked into melee (G27, I4)")


# Wave 5 (parity_dungeon_turns): G27's hold covers every ranged caster. The Necromancer and the Deep Elf Priest ended
# their tables with a chase step (Unity's), so they walked one cell closer on every round their bolt cooled down
# (necro: summon, bolt, move, bolt, move...). They now hold like the Deep Elf Mage. Their summons are cleared and the
# hero healed each round, so only the caster's own choices are seen.
func test_the_necromancer_and_the_priest_hold_their_range_while_cooling_down() -> void:
	for template_id: StringName in [&"enemy.necro", &"enemy.priest"]:
		_make(ROOM)
		var hero := _hero(Vector2i(2, 3))
		var caster := _spawn(template_id, Vector2i(8, 3))
		var plan: Array[String] = []
		for _round_index in 6:
			for turn: Dictionary in _enemies_act():
				if turn.actor != caster:
					continue
				if turn.action is MoveAction:
					plan.append("move")
				elif turn.action is WaitAction:
					plan.append("wait")
				else:
					plan.append(String(_skill_of(turn)))
			hero.stats.hp.current = hero.stats.hp.maximum()
			for e: Entity in _run.registry.live():
				if e.is_summon:
					_run.factory.despawn(e, true)
			_next_round()
		assert_false(plan.has("move"), "%s never walked toward the player: %s" % [template_id, plan])
		assert_true(plan.has("wait"), "%s held while its bolt cooled down: %s" % [template_id, plan])
		assert_eq(caster.cell, Vector2i(8, 3), "%s stayed at range" % template_id)
		DungeonAiWorld.teardown(_run)
		_run = null


func test_a_cooling_caster_still_closes_in_when_out_of_range() -> void:
	# hold_or_reposition only holds within reach of a bolt: a Priest beyond its Frostbolt's range walks in.
	var wide: Array[String] = ["######################", "#....................#", "######################"]
	_make(wide)
	_hero(Vector2i(1, 1))
	var priest := _spawn(&"enemy.priest", Vector2i(13, 1))
	priest.brain.noticed = true
	priest.brain.last_seen = Vector2i(1, 1)
	var first: Dictionary = _enemies_act()[0]
	assert_true(first.action is MoveAction, "12 cells away it closes in: %s" % [first.action])
	assert_eq(priest.cell, Vector2i(12, 1))


# Wave 5 (parity_dungeon_turns): a Fireball aimed at a visible doorway (G18) hurt an Ogre round the corner that could
# neither see nor hear the hero, and the Ogre stood idle while it burned and was killed for free. Being hurt by the
# player now alerts it (EnemyBrain.alert_to, from DamageService): the "!" and its line in the hero's turn, then it
# pursues the hero's cell. Played through the real TurnSystem.
func test_an_enemy_hurt_round_a_corner_notices_and_pursues() -> void:
	var fx := RunFixture.make()
	var rows: Array[String] = ["###########", "#.........#", "#.........#", "#####.#####", "#.........#",
			"#.........#", "###########"]
	fx.arena(rows, Vector2i(1, 1))
	var hero := fx.run.player
	var ogre := fx.spawn(&"enemy.ogre2", Vector2i(6, 4))
	fx.run.update_fov()
	assert_false(ogre.brain.perceives(hero.cell), "it can neither see nor hear the hero")
	var fireball := DB.get_def(&"skill.fireball") as SkillDef
	var hp := ogre.stats.hp.current
	assert_true(fx.submit(UseSkillAction.new(fireball, CastPlan.single(fireball, Vector2i(5, 3)))).accepted,
			"the doorway is visible and in range")
	assert_true(ogre.stats.hp.current < hp, "the blast reached it")
	assert_true(ogre.brain.noticed, "being hurt alerted it")
	var batch := fx.last_batch()
	var alerts := 0
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.POPUP):
		if ev.text == EnemyBrain.NOTICED_TEXT and ev.entity_id == ogre.id:
			alerts += 1
	assert_eq(alerts, 1, "one \"!\"")
	var lines := RunFixture.log_lines(batch)
	var hit_at := -1
	var noticed_at := -1
	for i in lines.size():
		if lines[i].begins_with("Your Fireball hits") and hit_at < 0:
			hit_at = i
		if lines[i].ends_with("notices you!"):
			assert_eq(noticed_at, -1, "noticed once: %s" % [lines])
			noticed_at = i
	assert_true(hit_at >= 0 and noticed_at == hit_at + 1, "it notices right after the hit: %s" % [lines])
	var distance := Dir8.chebyshev(ogre.cell, hero.cell)
	assert_true(distance < 5, "it already stepped toward the hero in its turn (from 5 to %d)" % distance)
	fx.wait_rounds(3)
	assert_true(Dir8.chebyshev(ogre.cell, hero.cell) < distance, "it keeps coming through the doorway")
	fx.dispose()


func test_a_burn_tick_does_not_track_a_noticed_enemys_target() -> void:
	# A tick alerts only an enemy that has not noticed the player: it never tells a noticing one where the player is.
	var fx := RunFixture.make()
	fx.open_arena(12, 7, Vector2i(2, 3))
	var goblin := fx.spawn(&"enemy.goblin", Vector2i(9, 3))
	goblin.brain.noticed = true
	goblin.brain.last_seen = Vector2i(5, 5)
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 2, fx.run.player.id)
	goblin.conditions.tick()
	assert_eq(goblin.brain.last_seen, Vector2i(5, 5), "the burn changed nothing it knows")
	var unaware := fx.spawn(&"enemy.goblin", Vector2i(9, 5))
	unaware.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 2, fx.run.player.id)
	unaware.conditions.tick()
	assert_true(unaware.brain.noticed, "an unaware one notices who burns it")
	assert_eq(unaware.brain.last_seen, fx.run.player.cell)
	fx.dispose()


func test_the_oklob_never_moves() -> void:
	_make(ROOM)
	_hero(Vector2i(2, 3))
	var oklob := _spawn(&"enemy.oklob", Vector2i(10, 3))
	for _round_index in 3:
		for turn: Dictionary in _enemies_act():
			assert_false(turn.action is MoveAction)
		_next_round()
	assert_eq(oklob.cell, Vector2i(10, 3), "out of its spit's range it waits where it grew")


func test_the_bat_wanders_and_bites_when_adjacent() -> void:
	_make(ROOM)
	var hero := _hero(Vector2i(1, 1))
	var bat := _spawn(&"enemy.bat", Vector2i(8, 4))
	var cells: Array[Vector2i] = []
	for _round_index in 4:
		var turn: Dictionary = _enemies_act()[0]
		assert_true(turn.action is MoveAction, "it wanders, whatever it noticed")
		cells.append(bat.cell)
		_next_round()
	assert_true(bat.brain.noticed, "it did notice the player")
	_run.current_floor.occupancy.move(hero, bat.cell + Dir8.W)
	assert_eq(_skill_of(_enemies_act()[0]), &"skill.e.bite", "adjacent: it bites")
	DungeonAiWorld.teardown(_run)
	_make(ROOM)
	_hero(Vector2i(1, 1))
	var twin := _spawn(&"enemy.bat", Vector2i(8, 4))
	var again: Array[Vector2i] = []
	for _round_index in 4:
		_enemies_act()
		again.append(twin.cell)
		_next_round()
	assert_eq(again, cells, "the same floor gives the same wander path (no RNG)")


func test_a_caster_blast_spares_its_allies() -> void:
	# The AI never checks a blast for friendly fire (Q-AI9, kept): DECISIONS G16 makes area damage spare the caster's
	# faction, so the goblin beside the player is untouched by the Conjurer's Fire Breath.
	_make(ROOM)
	var hero := _hero(Vector2i(2, 3))
	var conjurer := _spawn(&"enemy.conjurer", Vector2i(6, 3))
	var goblin := _spawn(&"enemy.goblin", Vector2i(2, 4))
	var decided := _enemies_act()
	assert_eq(decided[0].actor, conjurer)
	assert_eq(_skill_of(decided[0]), &"skill.e.firebreath")
	assert_eq(goblin.stats.hp.current, goblin.stats.hp.maximum(), "the goblin is not burnt")
	assert_true(hero.stats.hp.current < hero.stats.hp.maximum(), "the player is")


func test_a_queue_moves_up_behind_its_leader() -> void:
	var corridor: Array[String] = ["###########", "#.........#", "###########"]
	_make(corridor)
	_hero(Vector2i(9, 1))
	var leader := _spawn(&"enemy.goblin", Vector2i(2, 1))
	var follower := _spawn(&"enemy.goblin", Vector2i(1, 1))
	_enemies_act()
	assert_eq(leader.cell, Vector2i(3, 1))
	assert_eq(follower.cell, Vector2i(2, 1), "it steps into the cell its leader just left (G27)")


# --- helpers -------------------------------------------------------------------------------------------------------

# A real run on the floor drawn by [param rows].
func _make(rows: Array[String]) -> void:
	_run = DungeonAiWorld.make_real_run(7, DungeonAiWorld.floor_from_rows(rows))


func _hero(cell: Vector2i) -> Entity:
	var hero := _run.factory.spawn(DB.config.loadout.player_template, cell)
	_run.player = hero
	return hero


func _spawn(template_id: StringName, cell: Vector2i) -> Entity:
	return _run.factory.spawn(DB.get_def(template_id) as EntityTemplate, cell)


# ARCHITECTURE §6.1 step 5 for one round: every actor of a Scheduler snapshot (summons made now act next round) that
# is alive gets its turn mark and start-of-turn tick, then, when it still lives and wants a turn, decides; the
# decision must validate, and it is executed. Returns {actor, action} per decision, in order.
func _enemies_act() -> Array[Dictionary]:
	var decided: Array[Dictionary] = []
	for actor: Entity in _run.turns.scheduler.ordered():
		if not actor.is_alive():
			continue
		_run.recorder.begin_turn(actor.id)
		if actor.conditions != null:
			actor.conditions.tick()
		if not actor.is_alive() or actor.brain == null or not actor.brain.wants_turn():
			continue
		var action := actor.brain.decide()
		var reason := action.validate(_run, actor)
		assert_eq(reason, "", "%s decided %s" % [actor.template.id, action])
		if not reason.is_empty():
			action = WaitAction.new()
		action.execute(_run, actor)
		decided.append({"actor": actor, "action": action})
		if _run.player != null and not _run.player.is_alive():
			break
	return decided


func _next_round() -> void:
	_run.turns.round_index += 1


func _take_events() -> Array[VisualEvent]:
	return _run.recorder.take_batch().flattened()


static func _skill_of(turn: Dictionary) -> StringName:
	var cast := turn.action as UseSkillAction
	return cast.skill.id if cast != null else &""


static func _kinds_of(events: Array[VisualEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: VisualEvent in events:
		out.append(ev.kind)
	return out


# Plays [param rounds] rounds of floor [param f] of [param run_seed]: the player waits, steps toward the nearest
# enemy or hits a neighbouring one with its basic attack; then the enemies act. Returns every recorded event as text
# and counts the kinds of decisions and the alerts into [param tally].
func _play_floor(run_seed: int, f: int, rounds: int, tally: Dictionary) -> String:
	_run = DungeonAiWorld.make_real_run(run_seed)
	var dfloor := FloorBuilder.build(_run, f)
	_run.current_floor = dfloor
	var hero := _hero(dfloor.spawn)
	var lines := PackedStringArray()
	for round_index in rounds:
		_run.turns.round_index = round_index
		_run.recorder.begin_round()
		_run.recorder.begin_turn(hero.id)
		var act := _hero_action(hero)
		if act.validate(_run, hero).is_empty():
			act.execute(_run, hero)
		for turn: Dictionary in _enemies_act():
			var kind := "wait" if turn.action is WaitAction else ("move" if turn.action is MoveAction else "cast")
			tally[kind] = int(tally.get(kind, 0)) + 1
		for ev: VisualEvent in _take_events():
			lines.append(str(ev))
			if ev.kind == Enums.VisualKind.POPUP and ev.text == EnemyBrain.NOTICED_TEXT:
				tally["noticed"] = int(tally.get("noticed", 0)) + 1
		if not hero.is_alive():
			break
	DungeonAiWorld.teardown(_run)
	_run = null
	return "\n".join(lines)


# The test player's move: hit a hostile neighbour, else step toward the nearest hostile, else wait.
func _hero_action(hero: Entity) -> Action:
	var dfloor := _run.current_floor
	var basic := hero.skills.basic_attack()
	for d: Vector2i in Dir8.ALL8:
		var e := dfloor.occupancy.combatant_at(hero.cell + d)
		if e != null and e.is_hostile_to(hero):
			var plan := CastPlan.at_entity(basic, e)
			if CastValidator.validate(_run, hero, plan, false).is_empty():
				return UseSkillAction.new(basic, plan)
	var nearest: Entity = null
	for e: Entity in _run.registry.live():
		if e.is_combatant() and e.is_hostile_to(hero) \
				and (nearest == null or Dir8.chebyshev(e.cell, hero.cell) < Dir8.chebyshev(nearest.cell, hero.cell)):
			nearest = e
	if nearest == null:
		return WaitAction.new()
	var path: Array[Vector2i] = []
	var blocked := func(c: Vector2i) -> bool: return dfloor.occupancy.blocker_at(c, hero) != null
	if Pathfinder.find_path(dfloor, hero.cell, nearest.cell, blocked, true, path) and not path.is_empty() \
			and dfloor.can_step(hero.cell, path[0], hero):
		return MoveAction.new(path[0])
	return WaitAction.new()
