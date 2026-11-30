extends TestCase
## Go to and Scout in the core (roadmap milestone 1, phase 3, slice 3; DECISIONS GU21 with its phase-3 note; UI_DESIGN
## 13.18): Go to walking to an explored cell and holding there, refused for an unexplored cell, holding in place when
## the cell cannot be reached; Scout reporting a new enemy and regrouping, and reporting that nothing is left; the
## frames' distance.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _run_with_member() -> Entity:
	var profile := RunFixture.kit_profile()
	profile.level = 6
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.ranger"), null, null,
			"body.halfling_m", "Pip", 3, "m1"))
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = PackedStringArray(["m1"])
	_fx.opening = _fx.run.start()
	return _fx.run.party.members[0]


# An arena of [param rows] keeping the member: the hero on [param hero_cell], the member on [param member_cell].
func _arena(rows: Array[String], hero_cell: Vector2i, member_cell: Vector2i) -> DungeonFloor:
	var run := _fx.run
	var member := run.party.members[0]
	for e: Entity in run.registry.live():
		if e != run.player and e != member:
			run.factory.despawn(e, true)
	run.turns.scheduler.clear()
	run.registry.clear_except_all([run.player, member] as Array[Entity])
	run.current_floor.occupancy.remove(run.player)
	run.current_floor.occupancy.remove(member)
	run.close_stash()
	var dfloor := DungeonFloor.from_text(rows)
	dfloor.spawn = hero_cell
	run.current_floor = dfloor
	dfloor.occupancy.move(run.player, hero_cell)
	dfloor.occupancy.move(member, member_cell)
	run.recorder.take_batch()
	run.update_fov()
	return dfloor


# True when a round batch of the run logged [param line].
func _logged(line: String) -> bool:
	for batch: VisualBatch in _fx.batches:
		if RunFixture.log_lines(batch).has(line):
			return true
	return false


func _open_rows(width: int, height: int) -> Array[String]:
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	return rows


func test_go_to_walks_there_and_holds() -> void:
	var pip := _run_with_member()
	_arena(_open_rows(16, 7), Vector2i(2, 3), Vector2i(3, 3))
	var goal := Vector2i(9, 3)
	assert_eq(_fx.run.order(pip.id, Enums.CompanionOrder.GO_TO, 0, goal), "")
	assert_eq(_fx.run.party.orders.order_of(pip.id), Enums.CompanionOrder.GO_TO)
	_fx.wait_rounds(10)
	assert_eq(pip.cell, goal, "it walked there (GU21)")
	assert_eq(_fx.run.party.orders.order_of(pip.id), Enums.CompanionOrder.HOLD, "Go to becomes Hold")
	assert_eq(_fx.run.party.orders.anchor_of(pip.id), goal)
	assert_eq(_fx.run.queries.party_status()[0]["distance"], 7, "the frames' distance")


func test_go_to_needs_an_explored_cell_and_holds_when_it_cannot_get_there() -> void:
	var pip := _run_with_member()
	var rows := _open_rows(20, 7)
	for y: int in range(1, 6):
		rows[y][10] = "#"
	var dfloor := _arena(rows, Vector2i(2, 3), Vector2i(3, 3))
	var far := Vector2i(15, 3)
	assert_eq(_fx.run.order(pip.id, Enums.CompanionOrder.GO_TO, 0, far), RunSession.GO_TO_CELL_REASON,
			"behind the wall, never seen")
	dfloor.explored[dfloor.cell_index(far)] = 1
	assert_eq(_fx.run.order(pip.id, Enums.CompanionOrder.GO_TO, 0, far), "", "explored now")
	var start := pip.cell
	_fx.wait_rounds(1)
	assert_eq(_fx.run.party.orders.order_of(pip.id), Enums.CompanionOrder.HOLD, "no explored way there: it holds")
	assert_eq(pip.cell, start, "where it stands")


func test_scout_reports_a_new_enemy_then_regroups() -> void:
	var pip := _run_with_member()
	var rows: Array[String] = ["################", "#.....#........#", "#.....#........#", "#.....#........#",
		"#.....#........#", "#..............#", "################"]
	_arena(rows, Vector2i(2, 3), Vector2i(3, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 2))
	_fx.run.update_fov()
	assert_false(_fx.run.current_floor.is_visible(goblin.cell), "out of the party's sight")
	assert_eq(_fx.run.order(pip.id, Enums.CompanionOrder.SCOUT), "")
	var reported := false
	for i: int in 16:
		_fx.wait_rounds(1)
		if _logged("Pip spots a Goblin!"):
			reported = true
			break
	assert_true(reported, "the sighting is reported (GU21)")
	assert_eq(_fx.run.party.orders.order_of(pip.id), Enums.CompanionOrder.REGROUP, "then it regroups")
	var reports := _fx.run.party.take_reports()
	assert_eq(reports.size(), 1)
	var pinged: Vector2i = reports[0]["cell"]
	assert_true(pinged != PartyOrders.NO_CELL and Dir8.chebyshev(pinged, goblin.cell) <= 2,
			"the minimap pings where the enemy was seen (it moved since)")


func test_scout_with_nothing_left_says_so() -> void:
	var pip := _run_with_member()
	_arena(_open_rows(8, 6), Vector2i(2, 2), Vector2i(3, 2))
	assert_eq(_fx.run.order(pip.id, Enums.CompanionOrder.SCOUT), "")
	_fx.wait_rounds(1)
	assert_true(_logged("Pip finds nothing more to scout."))
	var order := _fx.run.party.orders.order_of(pip.id)
	assert_true(order == Enums.CompanionOrder.REGROUP or order == Enums.CompanionOrder.FOLLOW, "it regroups")
