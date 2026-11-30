extends TestCase
## Stances, the third slot and Wait for the party in the core (roadmap milestone 1, phase 3, slice 2; DECISIONS GU19,
## GU21 with its phase-3 note; UI_DESIGN 13.12): Aggressive, Defensive and Passive choosing whom a member fights, the
## Passive stance answering only its own attackers, the record's default stance and order at the run start, three
## slots at hero level 8, and the queries Wait for the party reads.

var _fx: RunFixture
var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _record(uid: String, member_name: String) -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype("archetype.guardian"), null, null, "body.human_m", member_name, 3,
			uid)


func _party_run(records: Array[CompanionRecord], hero_level: int = 6) -> RunFixture:
	var profile := RunFixture.kit_profile()
	profile.level = hero_level
	var uids := PackedStringArray()
	for record: CompanionRecord in records:
		profile.companions.append(record)
		uids.append(record.uid)
	var fx := RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	fx.run.selection.party = uids
	fx.opening = fx.run.start()
	return fx


# Moves the run to an open arena keeping the living members: the hero on [param hero_cell], the members on
# [param member_cells] in slot order (as tests/test_party_run.gd's helper).
func _arena(width: int, height: int, hero_cell: Vector2i, member_cells: Array[Vector2i]) -> DungeonFloor:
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
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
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


func test_each_stance_chooses_whom_to_fight() -> void:
	var records: Array[CompanionRecord] = [_record("m1", "Brannoc")]
	_fx = _party_run(records)
	_arena(20, 9, Vector2i(3, 4), [Vector2i(4, 4)] as Array[Vector2i])
	var brannoc := _fx.run.party.members[0]
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(9, 4))
	_fx.run.update_fov()
	var brain := brannoc.companion
	brain.refresh()
	assert_false(brain.fight_targets().has(goblin), "Defensive: 5 cells from the party is too far (GU21)")
	assert_eq(_fx.run.set_stance(brannoc.id, Enums.Stance.AGGRESSIVE), "")
	brain.refresh()
	assert_true(brain.fight_targets().has(goblin), "Aggressive: any enemy within 6 cells")
	assert_eq(_fx.run.set_stance(brannoc.id, Enums.Stance.PASSIVE), "")
	_fx.run.current_floor.occupancy.move(goblin, Vector2i(5, 4))
	brain.refresh()
	assert_false(brain.fight_targets().has(goblin), "Passive: adjacent, but it has not hit Brannoc")
	_fx.run.party.note_hit(goblin, _fx.run.player)
	brain.refresh()
	assert_false(brain.fight_targets().has(goblin), "a hit on the hero is not a hit on Brannoc")
	_fx.run.party.note_hit(goblin, brannoc)
	brain.refresh()
	assert_true(brain.fight_targets().has(goblin), "Passive: it hit Brannoc and stands beside him")
	assert_true(_fx.run.party.hit_member_recently(goblin, brannoc))


func test_a_run_starts_with_the_records_default_stance_and_order() -> void:
	var holder := _record("m1", "Brannoc")
	holder.behaviour["order"] = "hold"
	holder.behaviour["stance"] = "aggressive"
	var passive := _record("m2", "Grusk")
	passive.behaviour["stance"] = "passive"
	var records: Array[CompanionRecord] = [holder, passive]
	_fx = _party_run(records)
	var orders := _fx.run.party.orders
	var first := _fx.run.party.members[0]
	var second := _fx.run.party.members[1]
	assert_eq(orders.order_of(first.id), Enums.CompanionOrder.HOLD, "a default Hold (GU21)")
	assert_eq(orders.anchor_of(first.id), first.cell, "holding the cell it arrived on")
	assert_eq(orders.stance_of(first.id), Enums.Stance.AGGRESSIVE)
	assert_eq(orders.order_of(second.id), Enums.CompanionOrder.FOLLOW)
	assert_eq(orders.stance_of(second.id), Enums.Stance.PASSIVE)


func test_three_slots_open_at_level_eight() -> void:
	assert_eq(_guild.max_party, 3, "the third slot (GU19)")
	assert_eq(_guild.slots_for_level(7), 2)
	assert_eq(_guild.slots_for_level(8), 3)
	var records: Array[CompanionRecord] = [_record("m1", "A"), _record("m2", "B"), _record("m3", "C")]
	_fx = _party_run(records, 8)
	assert_eq(_fx.run.party.members.size(), 3, "three members come")


func test_the_party_gathers_within_two_cells() -> void:
	var records: Array[CompanionRecord] = [_record("m1", "Brannoc")]
	_fx = _party_run(records)
	_arena(20, 9, Vector2i(3, 4), [Vector2i(4, 4)] as Array[Vector2i])
	var queries := _fx.run.queries
	assert_true(queries.party_gathered())
	assert_eq(queries.wait_party_reason(), RunQueries.WAIT_PARTY_HERE_REASON)
	_fx.run.current_floor.occupancy.move(_fx.run.party.members[0], Vector2i(9, 4))
	assert_false(queries.party_gathered(), "6 cells away")
	assert_eq(queries.wait_party_reason(), "")
	_fx.spawn(&"enemy.goblin", Vector2i(6, 6))
	_fx.run.update_fov()
	assert_eq(queries.wait_party_reason(), RunQueries.WAIT_PARTY_ENEMY_REASON)
	_fx.dispose()
	_fx = RunFixture.make()
	assert_eq(_fx.run.queries.wait_party_reason(), RunQueries.WAIT_PARTY_NOBODY_REASON, "a solo run")
