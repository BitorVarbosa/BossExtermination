extends TestCase
## The party in the run (roadmap milestone 1, slice 4; DECISIONS GU19-GU28, GU30; ARCHITECTURE §20.6): members built
## next to the hero, the party phase after the hero's action, swapping places, the orders, enemy targeting and the
## Taunted rule, shared vision, descending with the party, falls and ironman deaths, member XP and level-ups, the leave
## commit and record_party. A solo run keeps everything as before (the golden simulation pins it).

const GUARDIAN := "m1"
const RANGER := "m2"

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


# A kit profile with a level-3 Guardian ("Brannoc", m1) and a level-3 Ranger ("Maelis", m2) on its roster.
func _profile(ironman: bool = false) -> PlayerProfile:
	var profile := RunFixture.kit_profile(ironman)
	var guild := DB.config.guild
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null,
			"body.elf_f", "Maelis", 3, RANGER))
	return profile


# A started run of [param profile] with the party [param uids].
func _party_run(uids: PackedStringArray, profile: PlayerProfile = null) -> RunFixture:
	var fx := RunFixture.make(RunFixture.SEED, profile if profile != null else _profile(), [], Enums.DungeonKind.RANDOM,
			false, false)
	fx.run.selection.party = uids
	fx.opening = fx.run.start()
	return fx


# Moves the run to an open [param width] x [param height] arena keeping the living members: the hero on
# [param hero_cell], the members on [param member_cells] in slot order.
func _arena(width: int, height: int, hero_cell: Vector2i, member_cells: Array[Vector2i],
		walls: Array[Vector2i] = []) -> DungeonFloor:
	var run := _fx.run
	var travellers: Array[Entity] = [run.player]
	travellers.append_array(run.party.living())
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
			var wall := x == 0 or y == 0 or x == width - 1 or y == height - 1 or walls.has(Vector2i(x, y))
			row += "#" if wall else "."
		rows.append(row)
	var dfloor := DungeonFloor.from_text(rows)
	dfloor.spawn = hero_cell
	run.current_floor = dfloor
	dfloor.occupancy.move(run.player, hero_cell)
	var members := run.party.living()
	for i: int in members.size():
		dfloor.occupancy.move(members[i], member_cells[i])
	run.recorder.take_batch()
	run.update_fov()
	return dfloor


func _member(uid: String) -> Entity:
	for e: Entity in _fx.run.party.members:
		if e.member_uid == uid:
			return e
	return null


func _log_lines(batch: VisualBatch) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.LOG):
		out.append(ev.text)
	return out


# --- building the party --------------------------------------------------------------------------------------------


func test_a_solo_run_has_an_empty_party_and_the_hero_s_view() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	assert_true(run.party.is_empty())
	var radius := DB.config.rules.fov_radius
	var alone := Fov.compute(run.current_floor, run.player.cell, radius, RunSession.REVEAL_WALLS)
	assert_eq(PartyVision.compute(run), alone, "a solo run sees exactly what the hero sees")
	assert_eq(run.queries.party_status(), [] as Array[Dictionary])


func test_members_arrive_next_to_the_hero_with_their_kit() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN, RANGER]))
	var run := _fx.run
	assert_eq(run.party.members.size(), 2)
	var brannoc := _member(GUARDIAN)
	var maelis := _member(RANGER)
	assert_eq(run.party.slot_of(brannoc), 0)
	assert_eq(run.party.slot_of(maelis), 1)
	for member: Entity in run.party.members:
		assert_eq(Dir8.chebyshev(member.cell, run.player.cell), 1, "%s arrives beside the hero" % member.member_name)
		assert_eq(member.faction, Enums.Faction.PLAYER)
		assert_true(member.is_member())
		assert_near(member.stats.hp.current, member.stats.hp.maximum())
	assert_eq(brannoc.display_name(), "Brannoc")
	assert_eq(CombatText.the_name(brannoc, run), "Brannoc", "a member is never \"the Brannoc\"")
	assert_near(brannoc.stats.stat(DB.config.stat_max_health).base_value, 18.0 + 1.5 * 2, 0.01,
			"the Guardian's block (18, AT20) plus two levels of growth (1.5 since step 4; gear adds on top)")
	assert_true(brannoc.skills.knows(DB.get_def(&"skill.challenge") as SkillDef), "Challenge comes at level 3")
	assert_true(brannoc.companion.holds_shield(), "the Guardian's kit shield")
	assert_eq(brannoc.inventory.capacity, DB.config.guild.belt_slots, "the belt is its inventory")
	assert_not_null(maelis.equipment.item_in(Enums.EquipSlot.RIGHT_HAND), "the Ranger's bow")
	assert_true(maelis.skills.is_available(DB.get_def(&"skill.shoot") as SkillDef), "the bow grants Shoot")
	var spawned: Array[int] = []
	for ev: VisualEvent in RunFixture.events_of(_fx.opening, Enums.VisualKind.SPAWN):
		spawned.append(ev.entity_id)
	assert_true(spawned.has(brannoc.id) and spawned.has(maelis.id), "the opening batch spawns the members")
	assert_eq(run.queries.party_status().size(), 2)
	assert_eq(run.queries.party_status()[0]["order"], &"follow")


func test_a_wounded_or_unknown_member_stays_home() -> void:
	var profile := _profile()
	profile.companion(RANGER).state = &"wounded"
	_fx = _party_run(PackedStringArray([GUARDIAN, RANGER, "nobody"]), profile)
	assert_eq(_fx.run.party.uids(), PackedStringArray([GUARDIAN]))


# --- the party phase -----------------------------------------------------------------------------------------------


func test_members_act_after_the_hero_and_before_the_enemies() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN, RANGER]))
	_arena(16, 9, Vector2i(3, 4), [Vector2i(2, 4), Vector2i(2, 3)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(12, 4))
	assert_true(_fx.submit(MoveAction.new(Vector2i(4, 4))).accepted)
	var batch := _fx.last_batch()
	var actors := Array(batch.turn_actors)
	var hero_at := actors.find(_fx.run.player.id)
	var brannoc_at := actors.find(_member(GUARDIAN).id)
	var maelis_at := actors.find(_member(RANGER).id)
	var goblin_at := actors.find(goblin.id)
	assert_eq(hero_at, 0, "the hero acts first")
	assert_true(brannoc_at > hero_at and maelis_at > brannoc_at, "then the members in slot order")
	assert_true(goblin_at > maelis_at, "then the other actors")


func test_a_following_member_keeps_up_with_the_hero() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(20, 7, Vector2i(2, 3), [Vector2i(1, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	for x: int in range(3, 15):
		assert_true(_fx.submit(MoveAction.new(Vector2i(x, 3))).accepted)
		assert_true(Dir8.chebyshev(brannoc.cell, _fx.run.player.cell) <= DB.config.guild.follow_radius,
				"within the follow radius after step %d" % x)
	assert_ne(brannoc.cell, _fx.run.player.cell + Vector2i(1, 0), "never on the cell ahead of the hero")


func test_moving_into_a_member_swaps_places() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(10, 7, Vector2i(3, 3), [Vector2i(4, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	_fx.run.order(brannoc.id, Enums.CompanionOrder.HOLD)
	var bump := _fx.run.queries.bump_action(Vector2i(4, 3))
	assert_true(bump is SwapAction)
	assert_eq(_fx.run.queries.bump_hint(Vector2i(4, 3)), RunQueries.HINT_SWAP)
	assert_true(_fx.submit(bump).accepted)
	assert_eq(_fx.run.player.cell, Vector2i(4, 3))
	assert_eq(brannoc.cell, Vector2i(3, 3), "the member takes the hero's cell, whatever its order")
	var moves := RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.MOVE)
	assert_eq(moves.size(), 2, "both MOVE events, in the hero's turn")
	assert_eq(_fx.run.party.orders.anchor_of(brannoc.id), Vector2i(4, 3), "Hold keeps its cell")
	assert_true(_fx.submit(MoveAction.new(Vector2i(5, 3))).accepted)
	assert_eq(brannoc.cell, Vector2i(4, 3), "a holding member walks back to its cell once the hero left it")


# --- orders --------------------------------------------------------------------------------------------------------


func test_hold_stays_and_regroup_comes_back_then_follows() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(20, 7, Vector2i(3, 3), [Vector2i(2, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	assert_eq(_fx.run.order(brannoc.id, Enums.CompanionOrder.HOLD), "")
	for x: int in range(4, 12):
		_fx.submit(MoveAction.new(Vector2i(x, 3)))
	assert_eq(brannoc.cell, Vector2i(2, 3), "Hold never leaves its cell")
	assert_eq(_fx.run.order(0, Enums.CompanionOrder.REGROUP), "", "0 orders everyone")
	assert_eq(_fx.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.REGROUP)
	_fx.wait_rounds(12)
	assert_true(Dir8.chebyshev(brannoc.cell, _fx.run.player.cell) <= 1, "back beside the hero")
	_fx.wait_rounds(1)
	assert_eq(_fx.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.FOLLOW, "Regroup becomes Follow")
	var guild := _fx.run.game.guild
	guild.phase = 2
	assert_eq(_fx.run.order(brannoc.id, Enums.CompanionOrder.GO_TO), RunSession.NOT_YET_REASON, "Go to is phase 3")
	guild.phase = 3
	assert_eq(_fx.run.order(brannoc.id, Enums.CompanionOrder.ATTACK, 0), RunSession.NO_ENEMY_REASON)
	assert_eq(_fx.run.order(9999, Enums.CompanionOrder.HOLD), RunSession.NO_MEMBER_REASON)


func test_an_attack_order_hunts_its_target_and_the_previous_order_returns() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(16, 7, Vector2i(2, 3), [Vector2i(3, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(9, 3))
	_fx.run.order(brannoc.id, Enums.CompanionOrder.HOLD)
	assert_eq(_fx.run.order(brannoc.id, Enums.CompanionOrder.ATTACK, goblin.id), "")
	var hp_before := goblin.stats.hp.current
	for i: int in 30:
		if not goblin.is_alive():
			break
		_fx.wait_rounds(1)
	assert_true(not goblin.is_alive() or goblin.stats.hp.current < hp_before, "the member went for its target")
	if not goblin.is_alive():
		_fx.wait_rounds(1)
		assert_eq(_fx.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.HOLD, "the previous order returns")


# --- enemies and the party ------------------------------------------------------------------------------------------


func test_enemies_target_the_nearest_member_and_a_taunted_one_its_taunter() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(20, 7, Vector2i(2, 3), [Vector2i(12, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(15, 3))
	goblin.brain.refresh()
	assert_eq(goblin.brain.target, brannoc, "the nearest party member it perceives")
	assert_eq(goblin.brain.player, goblin.brain.target, "behaviours aim at the target")
	goblin.conditions.apply(DB.config.guild.taunt_condition, 3, _fx.run.player.id)
	goblin.brain.refresh()
	assert_eq(goblin.brain.target, _fx.run.player, "a Taunted enemy targets its taunter")


func test_a_tie_goes_to_the_hero() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(20, 9, Vector2i(5, 4), [Vector2i(9, 4)] as Array[Vector2i])
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	goblin.brain.refresh()
	assert_eq(goblin.brain.target, _fx.run.player)


func test_a_member_s_hit_alerts_the_enemy() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	_arena(20, 7, Vector2i(2, 3), [Vector2i(14, 3)] as Array[Vector2i], [Vector2i(13, 2), Vector2i(13, 4)])
	var brannoc := _member(GUARDIAN)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(15, 3))
	goblin.stats.stat(DB.config.stat_max_health).base_value += 100.0
	goblin.stats.hp.refill()
	assert_false(goblin.brain.noticed)
	var basic := brannoc.skills.basic_attack()
	_fx.run.recorder.begin_round()
	CastExecutor.execute(_fx.run, brannoc, CastPlan.at_entity(basic, goblin), false)
	assert_true(goblin.brain.noticed, "a hit by a member alerts it as the hero's does")
	assert_true(_log_lines(_fx.run.recorder.take_batch()).has("The Goblin notices Brannoc!"))


func test_the_party_shares_its_sight() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	var walls: Array[Vector2i] = []
	for y: int in range(1, 8):
		walls.append(Vector2i(10, y))
	var dfloor := _arena(22, 9, Vector2i(3, 4), [Vector2i(16, 4)] as Array[Vector2i], walls)
	assert_true(dfloor.is_visible(Vector2i(18, 4)), "what the member sees, the party sees")
	assert_true(dfloor.is_visible(Vector2i(3, 4)))


# --- falls, deaths and the run's end ---------------------------------------------------------------------------------


func test_a_member_falls_on_a_normal_profile_and_is_wounded_at_the_end() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN, RANGER]))
	_arena(12, 7, Vector2i(3, 3), [Vector2i(4, 3), Vector2i(2, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	_fx.run.recorder.begin_round()
	brannoc.stats.hp.damage(9999.0)
	_fx.run.deaths.on_lethal(brannoc, null)
	assert_eq(brannoc.life, Enums.LifeState.REMOVED, "it is carried out")
	assert_true(_fx.run.party.fallen.has(GUARDIAN))
	assert_eq(_fx.run.party.living().size(), 1)
	assert_true(_log_lines(_fx.run.recorder.take_batch()).has("Brannoc falls and is carried out."))
	assert_false(_fx.run.ended, "only the hero's death ends the run")
	assert_eq(_fx.run.party.record_of(brannoc).equipment.size(), 3, "it keeps its gear")
	_fx.run.abandon()
	assert_eq(_fx.sink.party_records.size(), 1, "the fall is written at the run's end, whatever the outcome")
	var outcome: Dictionary = _fx.sink.party_records[0]["outcome"]
	assert_eq(PackedStringArray(outcome["fallen"]), PackedStringArray([GUARDIAN]))
	assert_eq(PackedStringArray(outcome["party"]), PackedStringArray([GUARDIAN, RANGER]))
	var members := _fx.results[0].members
	assert_eq(members.size(), 2)
	assert_true(bool(members[0]["fell"]))


func test_an_ironman_member_dies_and_drops_its_gear() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]), _profile(true))
	_arena(12, 7, Vector2i(3, 3), [Vector2i(6, 3)] as Array[Vector2i])
	var brannoc := _member(GUARDIAN)
	_fx.run.recorder.begin_round()
	brannoc.stats.hp.damage(9999.0)
	_fx.run.deaths.on_lethal(brannoc, null)
	assert_eq(brannoc.life, Enums.LifeState.CORPSE)
	assert_true(_fx.run.party.dead.has(GUARDIAN))
	var pile := _fx.run.current_floor.occupancy.pile_at(Vector2i(6, 3))
	assert_not_null(pile, "its equipment and belt drop on its cell")
	var ids: Array[String] = []
	for stack: ItemStack in pile.pile:
		ids.append(String(stack.def.id))
	ids.sort()
	assert_eq(ids, ["it.leather", "it.mace", "it.shield", "item.healthpotion"] as Array[String])
	assert_true(_log_lines(_fx.run.recorder.take_batch()).has("Brannoc dies."))


func test_members_gain_xp_and_level_up_by_their_focus() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	var brannoc := _member(GUARDIAN)
	var record := _fx.run.party.record_of(brannoc)
	var hp_max := brannoc.stats.hp.maximum()
	var points := record.points_spent()
	var strength := record.strength
	var vitality := record.vitality
	_fx.run.recorder.begin_round()
	_fx.run.experience.grant(1050)
	assert_eq(record.level, 4, "1,145 XP takes level 3 to 4 on LV5's curve (1,050 x a Human's 1.1 = 1,155, AT17)")
	assert_eq(record.xp, 10)
	assert_eq(record.points_spent(), points + 2, "the level's two points are spent by the focus (AT20)")
	assert_near(brannoc.stats.hp.maximum(), hp_max + 1.5 + float(record.strength - strength)
			+ 3.0 * float(record.vitality - vitality), 0.01,
			"the Guardian's growth and the Max Health its new Strength and Vitality derive (AT4)")
	var batch := _fx.run.recorder.take_batch()
	var ups := RunFixture.events_of(batch, Enums.VisualKind.LEVEL_UP)
	var mine := ups.filter(func(ev: VisualEvent) -> bool: return ev.entity_id == brannoc.id)
	assert_eq(mine.size(), 1, "LEVEL_UP carries the member's id")
	var found := false
	for line: String in _log_lines(batch):
		if line.begins_with("Brannoc reaches level 4. ("):
			found = true
	assert_true(found)


func test_a_saved_leave_commits_the_members_progress() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN]))
	var brannoc := _member(GUARDIAN)
	var xp_before := _fx.run.party.record_of(brannoc).xp
	var exit_door := _fx.interactable(Enums.InteractKind.EXIT)
	_fx.teleport_player(exit_door.cell)
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	var committed := _fx.sink.last_committed_profile()
	# Milestone 22 step 2 (DECISIONS LV12, LV13): the leave XP of the random run's band (the party's level), then the
	# Human member's 1.1.
	var base := FloorBands.leave_xp(_fx.run.band(0), DB.config.levels, DB.config.progression.leave_xp)
	var gained := MemberProgress.race_gain(MemberProgress.gain_for(base, _fx.run.experience.multiplier),
			committed.companion(GUARDIAN), DB.config)
	assert_eq(committed.companion(GUARDIAN).xp, xp_before + gained, "the leave XP (a Human member's 1.1), in the commit")
	assert_eq(_fx.run.party.record_of(brannoc).xp, xp_before + gained, "and in the run after it")
	assert_eq(committed.companion(GUARDIAN).equipment.size(), 3)
	assert_eq(_fx.sink.party_records.size(), 1, "the run counts for the member")


func test_descending_takes_the_whole_living_party() -> void:
	_fx = _party_run(PackedStringArray([GUARDIAN, RANGER]))
	var run := _fx.run
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	_fx.teleport_player(stairs.cell)
	var far := _member(RANGER)
	assert_true(_fx.submit(DescendAction.new()).accepted)
	assert_eq(run.floor_index, 1)
	for member: Entity in run.party.members:
		assert_true(member.is_alive())
		assert_true(run.registry.has(member), "%s stays registered" % member.member_name)
		assert_true(run.current_floor.occupancy.has(member))
		assert_true(Dir8.chebyshev(member.cell, run.player.cell) <= 2, "on the free cells nearest the hero")
	assert_true(far.is_alive())


func test_a_party_run_keeps_every_round_consistent() -> void:
	var dealt := 0.0
	for run_seed: int in [RunFixture.SEED, 777]:
		# Milestone 22 step 1 played this on the level-free rules (RunFixture.level_free); step 2's bands (floor 1 at
		# levels 1 to 5, DECISIONS LV7) give it back the shipped ones.
		_fx = RunFixture.make(run_seed, _profile(), [], Enums.DungeonKind.RANDOM, false, false)
		_fx.run.selection.party = PackedStringArray([GUARDIAN, RANGER])
		_fx.opening = _fx.run.start()
		var run := _fx.run
		var problems := PackedStringArray()
		var model := RunReplayModel.new()
		model.apply_batch(_fx.opening, problems, "opening")
		model.check_against(run, problems, "opening")
		var accepted := 0
		for i: int in 250:
			if run.ended:
				break
			var action := RunBot.next_action(run)
			var move := action as MoveAction
			if move != null and run.queries.bump_action(move.to) is SwapAction:
				action = run.queries.bump_action(move.to)
			var result := run.submit(action)
			if not result.accepted:
				result = run.submit(WaitAction.new())
			if not result.accepted:
				continue
			accepted += 1
			var batch := _fx.last_batch()
			var where := "seed %d round %d" % [run_seed, batch.round_index]
			RunInvariants.check_batch(run, batch, problems, where)
			RunInvariants.check_state(run, problems, where)
			model.apply_batch(batch, problems, where)
			model.check_against(run, problems, where)
		assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 20)))
		assert_true(accepted > 30, "seed %d played %d rounds" % [run_seed, accepted])
		for line: Dictionary in run.party.summary():
			dealt += float(line["damage"])
		_fx.dispose()
		_fx = null
	assert_true(dealt > 0.0, "the members fought beside the bot")


# --- saves ---------------------------------------------------------------------------------------------------------


func test_the_save_records_falls_runs_and_deaths() -> void:
	var store := MemoryFileStore.new()
	var service := SaveService.new(store)
	service.reload()
	assert_eq(service.create_profile(_profile()), "")
	var outcome := {"party": PackedStringArray([GUARDIAN, RANGER]), "fallen": PackedStringArray([GUARDIAN]),
			"dead": PackedStringArray()}
	assert_eq(service.record_party(RunFixture.PROFILE_NAME, outcome), "")
	var stored := service.get_profile(RunFixture.PROFILE_NAME)
	assert_true(stored.companion(GUARDIAN).is_wounded())
	assert_eq(int(stored.companion(GUARDIAN).record["falls"]), 1)
	assert_eq(int(stored.companion(RANGER).record["runs"]), 1)
	assert_false(stored.companion(RANGER).is_wounded())
	var deaths := {"party": PackedStringArray([RANGER]), "fallen": PackedStringArray(),
			"dead": PackedStringArray([RANGER])}
	assert_eq(service.record_party(RunFixture.PROFILE_NAME, deaths), "")
	assert_null(service.get_profile(RunFixture.PROFILE_NAME).companion(RANGER), "an ironman death leaves the roster")
	assert_ne(service.record_party("nobody", outcome), "")
