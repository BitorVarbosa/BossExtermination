extends TestCase
## Traps in a real run (roadmap milestone 19, step 2 slice 1; DECISIONS FR9 to FR12; ARCHITECTURE §37.4): a hidden trap
## fires on the hero who steps on it, a found one is safe for the party; a sneaking party spots traps within two cells
## in sight, a walking one never; an unaware enemy refuses trap cells, a hunting one sets off what it steps on (the
## lure); each kind's effect; one use; a trap's kill is the hero's (XP, kills, the bestiary) and is no attack; a blade
## trap names the hero's death; a guild member steps over a found trap and sets off a hidden one.

## A corridor: the hero on the west end, a goblin on the east end.
const CORRIDOR: Array[String] = [
	"############",
	"#..........#",
	"############",
]
## Two pockets apart: the west one holds a goblin and a trap, the hero stands in the east one, out of sight.
const POCKETS: Array[String] = [
	"##########",
	"#..#.....#",
	"##########",
]
## The guild member's id in the profile.
const GUARDIAN := "m1"

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> TrapRules:
	return DB.config.traps


func _arena(rows: Array[String], hero_cell: Vector2i) -> DungeonFloor:
	_fx = RunFixture.make(RunFixture.SEED)
	return _fx.arena(rows, hero_cell)


# A hidden trap of [param effect] on [param cell] of the current floor (its teleport [param pair]).
func _trap(effect: TrapDef.Effect, cell: Vector2i, pair: Vector2i = Trap.NO_CELL) -> Trap:
	var trap := TrapRoll.put(_fx.run, _fx.run.current_floor, _rules().kind_of(effect), cell, pair)
	_fx.run.recorder.take_batch()
	return trap


func _goblin(cell: Vector2i) -> Entity:
	return _fx.spawn(&"enemy.goblin", cell)


func _step(to_cell: Vector2i) -> SubmitResult:
	return _fx.submit(MoveAction.new(to_cell))


func _popups(batch: VisualBatch, tag: StringName) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.POPUP):
		if ev.tag == tag:
			out.append(ev)
	return out


func _lines(batch: VisualBatch) -> String:
	return "\n".join(RunFixture.log_lines(batch))


# --- the hero ------------------------------------------------------------------------------------------------------


func test_a_hidden_trap_fires_on_the_hero_once() -> void:
	_arena(CORRIDOR, Vector2i(1, 1))
	var trap := _trap(TrapDef.Effect.BLADE, Vector2i(2, 1))
	var prop_id := trap.entity_id
	var hero := _fx.run.player
	var before := hero.stats.hp.current
	var cut := ceilf(hero.stats.hp.maximum() * 0.25)
	assert_true(_step(Vector2i(2, 1)).accepted)
	var batch := _fx.last_batch()
	assert_near(hero.stats.hp.current, before - cut, 0.001, "a quarter of the hero's Max Health, rounded up")
	var fired := _popups(batch, Traps.FIRED_TAG)
	assert_eq(fired.size(), 1, "the trap's popup")
	assert_eq(fired[0].text, "Blade trap")
	assert_eq(fired[0].entity_id, hero.id, "over its victim")
	assert_true(_lines(batch).contains("You step on a blade trap."), _lines(batch))
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.DESPAWN).filter(
		func(ev: VisualEvent) -> bool: return ev.entity_id == prop_id).size(), 1, "its prop leaves (one use)")
	assert_true(trap.fired)
	assert_true(_fx.run.current_floor.traps.is_empty(), "the floor has no trap left")
	assert_true(_fx.run.tracker.recent_hits.back().begins_with("Blade trap"), "the death recap names it")
	# One use: back and forth over the cell sets nothing off.
	var after := hero.stats.hp.current
	assert_true(_step(Vector2i(1, 1)).accepted)
	assert_true(_step(Vector2i(2, 1)).accepted)
	assert_near(hero.stats.hp.current, after, 0.001, "the cell is a floor cell again")


func test_a_found_trap_is_safe_for_the_party() -> void:
	var dfloor := _arena(CORRIDOR, Vector2i(1, 1))
	var trap := _trap(TrapDef.Effect.BLADE, Vector2i(2, 1))
	Traps.find(_fx.run, dfloor, trap)
	var before := _fx.run.player.stats.hp.current
	assert_true(_step(Vector2i(2, 1)).accepted)
	assert_true(_step(Vector2i(3, 1)).accepted)
	assert_near(_fx.run.player.stats.hp.current, before, 0.001, "FR10: the party steps over a found trap")
	assert_false(trap.fired)
	assert_eq(dfloor.traps.at(Vector2i(2, 1)), trap, "it still lies there")


func test_a_blade_trap_names_the_hero_s_death() -> void:
	_arena(CORRIDOR, Vector2i(1, 1))
	_trap(TrapDef.Effect.BLADE, Vector2i(2, 1))
	_fx.run.player.stats.hp.set_current(1.0)
	_step(Vector2i(2, 1))
	assert_false(_fx.run.player.is_alive(), "the cut kills a hero at 1 HP")
	assert_eq(_fx.run.tracker.cause_of_death, "a blade trap")


# --- finding -------------------------------------------------------------------------------------------------------


func test_a_sneaking_party_spots_traps_within_two_cells_in_sight() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.....#...#",
		"#.........#",
		"###########",
	]
	var dfloor := _arena(rows, Vector2i(3, 2))
	var near := _trap(TrapDef.Effect.BLADE, Vector2i(5, 1))
	var far := _trap(TrapDef.Effect.NET, Vector2i(6, 3))
	var walled := _trap(TrapDef.Effect.DART, Vector2i(7, 2))
	_fx.wait_rounds(1)
	assert_false(near.found, "FR9: a walking party never spots one, even this near")
	assert_eq(_fx.run.set_sneaking(true), "")
	_fx.wait_rounds(1)
	var batch := _fx.last_batch()
	assert_true(near.found, "two cells away, in sight")
	assert_false(far.found, "three cells away")
	var prop := _fx.run.registry.get_entity(near.entity_id)
	assert_false(prop.lurking, "a found trap is shown and named")
	assert_true(prop.seen)
	assert_true(_lines(batch).contains("You spot a blade trap."), _lines(batch))
	var found := _popups(batch, Traps.FOUND_TAG)
	assert_eq(found.size(), 1, "a \"!\" over the trap")
	assert_eq(found[0].entity_id, near.entity_id)
	assert_eq(found[0].text, Traps.FOUND_TEXT)
	_fx.teleport_player(Vector2i(5, 2))
	assert_false(walled.found, "the pillar at (6, 2) hides the trap behind it")
	assert_true(far.found, "two cells from (5, 2), in sight: found as the view updates")
	assert_true(_fx.run.registry.get_entity(walled.entity_id).lurking)
	assert_eq(dfloor.traps.found().size(), 2)


# --- enemies -------------------------------------------------------------------------------------------------------


func test_an_unaware_enemy_never_steps_onto_a_trap() -> void:
	_arena(POCKETS, Vector2i(8, 1))
	var goblin := _goblin(Vector2i(1, 1))
	_trap(TrapDef.Effect.BLADE, Vector2i(2, 1))
	goblin.brain.refresh()
	assert_false(goblin.brain.noticed, "the hero is out of sight and out of hearing")
	assert_true(goblin.brain.wander() is WaitAction, "FR10: its only step is the trap's cell, so it waits")
	_fx.wait_rounds(4)
	assert_eq(goblin.cell, Vector2i(1, 1), "it keeps off the trap round after round")
	assert_eq(_fx.run.current_floor.traps.size(), 1)
	goblin.brain.notice_silently(_fx.run.player.cell)
	var step := goblin.brain.wander() as MoveAction
	assert_true(step != null and step.to == Vector2i(2, 1), "a hunting enemy no longer avoids it")


func test_a_hunting_enemy_sets_off_a_found_trap_it_chases_across() -> void:
	var dfloor := _arena(CORRIDOR, Vector2i(1, 1))
	var goblin := _goblin(Vector2i(8, 1))
	var trap := _trap(TrapDef.Effect.BLADE, Vector2i(4, 1))
	Traps.find(_fx.run, dfloor, trap)
	var full := goblin.stats.hp.maximum()
	var text := ""
	for _i in 4:
		_fx.wait_rounds(1)
		text += _lines(_fx.last_batch()) + "\n"
		if trap.fired:
			break
	assert_true(trap.fired, "the lure: it chased the hero across the trap\n%s" % text)
	assert_true(goblin.brain.noticed)
	assert_near(goblin.stats.hp.current, full - ceilf(full * 0.25), 0.001, "a quarter of its own Max Health")
	assert_true(text.contains("The Goblin steps on a blade trap."), text)
	assert_true(dfloor.traps.is_empty())


func test_a_trap_s_kill_is_the_hero_s_and_no_attack() -> void:
	var dfloor := _arena(CORRIDOR, Vector2i(1, 1))
	_fx.run.feats.setup({}, DB.config.feats)
	var goblin := _goblin(Vector2i(5, 1))
	goblin.brain.notice_silently(_fx.run.player.cell)
	_trap(TrapDef.Effect.BLADE, Vector2i(4, 1))
	goblin.stats.hp.set_current(1.0)
	var kills := _fx.run.tracker.kills
	var xp := _fx.run.tracker.xp_gained
	var pages := _fx.run.codex.kills("enemy.goblin") if _fx.run.codex != null else -1
	_fx.wait_rounds(1)
	assert_false(goblin.is_alive(), "FR12: the cut killed it")
	assert_eq(_fx.run.tracker.kills, kills + 1, "the run's kills")
	assert_true(_fx.run.tracker.xp_gained > xp, "its XP")
	if pages >= 0:
		assert_eq(_fx.run.codex.kills("enemy.goblin"), pages + 1, "the bestiary's count")
	assert_true(_lines(_fx.last_batch()).contains("XP"), _lines(_fx.last_batch()))
	assert_false(_fx.run.feats.attacked_here(), "not an attack: Hands Off holds")
	assert_true(dfloor.traps.is_empty())


# --- the kinds -----------------------------------------------------------------------------------------------------


func test_a_net_entangles_an_enemy_for_two_rounds_and_never_the_party() -> void:
	_arena(CORRIDOR, Vector2i(1, 1))
	var goblin := _goblin(Vector2i(8, 1))
	goblin.brain.notice_silently(_fx.run.player.cell)
	_trap(TrapDef.Effect.NET, Vector2i(7, 1))
	_fx.wait_rounds(1)
	assert_eq(goblin.cell, Vector2i(7, 1))
	var entangled := DB.get_def(&"cond.entangled") as ConditionDef
	assert_eq(goblin.conditions.stacks_of(entangled), 2, "Entangled for 2 rounds")
	_fx.wait_rounds(2)
	assert_eq(goblin.cell, Vector2i(7, 1), "it lost its next two turns")
	_fx.wait_rounds(1)
	assert_eq(goblin.cell, Vector2i(6, 1), "then it walks on")
	_trap(TrapDef.Effect.NET, Vector2i(2, 1))
	_step(Vector2i(2, 1))
	assert_eq(_fx.run.player.conditions.stacks_of(entangled), 0, "X12: a stun never holds the party")
	assert_eq(_popups(_fx.last_batch(), Traps.FIRED_TAG).size(), 1, "the trap still fired (one use)")


func test_a_dart_poisons_its_victim() -> void:
	_arena(CORRIDOR, Vector2i(1, 1))
	_trap(TrapDef.Effect.DART, Vector2i(2, 1))
	_step(Vector2i(2, 1))
	var poisoned := DB.get_def(&"cond.poisoned") as ConditionDef
	var applied := _popups(_fx.last_batch(), CombatText.POPUP_CONDITION)
	assert_eq(applied.size(), 1)
	assert_eq(applied[0].text, CombatText.condition_popup(poisoned, 3), "Poisoned, 3 stacks")
	assert_eq(_fx.run.player.conditions.stacks_of(poisoned), 2, "less the stack the hero's own tick took at the round's end")
	assert_true(_lines(_fx.last_batch()).contains("You step on a dart trap."))


func test_a_teleport_trap_sends_its_victim_to_its_pair() -> void:
	_arena(CORRIDOR, Vector2i(1, 1))
	_trap(TrapDef.Effect.TELEPORT, Vector2i(2, 1), Vector2i(9, 1))
	assert_true(_step(Vector2i(2, 1)).accepted)
	var batch := _fx.last_batch()
	assert_eq(_fx.run.player.cell, Vector2i(9, 1), "moved to the paired cell")
	var moves := RunFixture.events_of(batch, Enums.VisualKind.TELEPORT)
	assert_eq(moves.size(), 1)
	assert_eq(moves[0].to, Vector2i(9, 1))
	var text := _lines(batch)
	assert_true(text.contains("You vanish.") and text.contains("You reappear."), text)
	# A taken pair: the nearest free cell.
	var goblin := _goblin(Vector2i(5, 1))
	goblin.brain.notice_silently(_fx.run.player.cell)
	_trap(TrapDef.Effect.TELEPORT, Vector2i(6, 1), Vector2i(10, 1))
	_fx.teleport_player(Vector2i(10, 1))
	_fx.wait_rounds(1)
	assert_eq(goblin.cell, Vector2i(9, 1), "the hero stands on the pair: the goblin lands beside it")
	assert_true(_lines(_fx.last_batch()).contains("The Goblin vanishes."))


func test_an_alarm_wakes_every_enemy_within_twelve_cells() -> void:
	var rows: Array[String] = []
	for y in 3:
		rows.append("#".repeat(30) if y != 1 else "#" + ".".repeat(28) + "#")
	var dfloor := _arena(rows, Vector2i(1, 1))
	_fx.run.set_sneaking(true)
	var near := _goblin(Vector2i(14, 1))
	var far := _goblin(Vector2i(28, 1))
	near.brain.refresh()
	assert_false(near.brain.noticed)
	_trap(TrapDef.Effect.ALARM, Vector2i(2, 1))
	_fx.run.set_sneaking(false)
	_step(Vector2i(2, 1))
	var text := _lines(_fx.last_batch())
	assert_true(text.contains(Traps.ALARM_LINE), text)
	assert_true(near.brain.noticed, "12 cells from the alarm: it heard it")
	assert_eq(near.brain.last_seen, Vector2i(2, 1), "its memory on the alarm")
	assert_false(far.brain.noticed, "26 cells away: it did not")
	assert_true(dfloor.traps.is_empty())


# --- the party -----------------------------------------------------------------------------------------------------


func test_a_member_steps_over_a_found_trap_and_sets_off_a_hidden_one() -> void:
	var profile := RunFixture.kit_profile()
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = PackedStringArray([GUARDIAN])
	_fx.opening = _fx.run.start()
	var run := _fx.run
	var member := run.party.members[0]
	var dfloor := run.current_floor
	assert_true(Traps.is_party(run, member), "a guild member is of the party")
	for trap: Trap in dfloor.traps.all():
		dfloor.traps.remove(trap)
	var found := TrapRoll.put(run, dfloor, _rules().kind_of(TrapDef.Effect.BLADE), dfloor.spawn + Vector2i(9, 9))
	assert_not_null(found)
	Traps.find(run, dfloor, found)
	var hp := member.stats.hp.current
	dfloor.occupancy.move(member, found.cell)
	Traps.step_on(run, member)
	assert_false(found.fired, "FR10: a member steps over a found trap")
	assert_near(member.stats.hp.current, hp, 0.001)
	dfloor.occupancy.move(member, found.cell + Vector2i(1, 0))
	var hidden := TrapRoll.put(run, dfloor, _rules().kind_of(TrapDef.Effect.DART), found.cell + Vector2i(2, 0))
	dfloor.occupancy.move(member, hidden.cell)
	Traps.step_on(run, member)
	assert_true(hidden.fired, "a hidden trap fires on a member")
	assert_eq(member.conditions.stacks_of(DB.get_def(&"cond.poisoned") as ConditionDef), 3)
