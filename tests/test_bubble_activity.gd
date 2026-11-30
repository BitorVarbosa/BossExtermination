extends TestCase
## BE phase B3 (GDD §4.10, §11.4, §18.5, §18.8): the activity bubble and its buckets. Occupancy keeps every entity in
## an 8 × 8 bucket through every add, move and removal; the bubble's members are the turn takers within Chebyshev 24
## of the hero in Scheduler order (initiative, then spawn order); an engaged creature that leaves the bubble settles at
## the next snapshot; the director hunters' far-mover step closes in greedily, without paths.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_buckets_follow_adds_moves_and_removals() -> void:
	var occupancy := Occupancy.new()
	assert_eq(Occupancy.bucket_of(Vector2i(0, 0)), Vector2i(0, 0))
	assert_eq(Occupancy.bucket_of(Vector2i(7, 15)), Vector2i(0, 1))
	assert_eq(Occupancy.bucket_of(Vector2i(8, 16)), Vector2i(1, 2))
	assert_eq(Occupancy.bucket_of(Vector2i(-1, -9)), Vector2i(-1, -2), "negative cells floor")
	var all: Array[Entity] = []
	for i in 40:
		var e := Entity.new()
		e.id = i + 1
		e.cell = Vector2i((i * 7) % 50, (i * 11) % 50)
		occupancy.add(e)
		all.append(e)
	occupancy.move(all[0], Vector2i(30, 30))
	occupancy.move(all[1], Vector2i(31, 30))
	occupancy.remove(all[2])
	var box := Rect2i(20, 20, 17, 13)
	var expected: Array[Entity] = []
	for e: Entity in all:
		if e != all[2] and box.has_point(e.cell):
			expected.append(e)
	var found := occupancy.in_box(box)
	assert_eq(found.size(), expected.size(), "the box's entities, no more, no less")
	for e: Entity in expected:
		assert_true(found.has(e))
	assert_true(occupancy.within(Vector2i(30, 30), 1).has(all[1]))
	assert_false(occupancy.within(Vector2i(30, 30), 0).has(all[1]))
	for e: Entity in all:
		occupancy.remove(e)
	assert_eq(occupancy.bucket_count(), 0, "empty buckets are erased")


func test_members_are_the_takers_within_24_in_scheduler_order() -> void:
	_arena(60, 12, Vector2i(5, 5))
	var near := _fx.spawn(&"enemy.zombie", Vector2i(20, 5))
	var quick := _fx.spawn(&"enemy.stag", Vector2i(25, 6))
	var edge := _fx.spawn(&"enemy.zombie", Vector2i(29, 5))
	var beyond := _fx.spawn(&"enemy.zombie", Vector2i(30, 5))
	var chest := _fx.spawn(&"prop.chest", Vector2i(10, 5))
	var bubble := ActivityBubble.new()
	var members := bubble.snapshot(_fx.run.current_floor, _fx.run.turns.scheduler, _fx.run.player.cell)
	assert_eq(members, [quick, near, edge] as Array[Entity], "initiative 1 first, then spawn order; 25 is out")
	assert_true(bubble.is_inside(edge))
	assert_false(bubble.is_inside(beyond))
	assert_false(members.has(chest), "props are no turn takers")
	assert_false(members.has(_fx.run.player), "the hero is no member")
	_fx.run.factory.despawn(near, true)
	members = bubble.snapshot(_fx.run.current_floor, _fx.run.turns.scheduler, _fx.run.player.cell)
	assert_eq(members, [quick, edge] as Array[Entity], "the dead leave")


func test_an_engaged_creature_left_outside_settles_at_the_next_snapshot() -> void:
	_arena(60, 12, Vector2i(5, 5))
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(20, 5), {"level": 9})
	var bubble := ActivityBubble.new()
	bubble.snapshot(_fx.run.current_floor, _fx.run.turns.scheduler, _fx.run.player.cell)
	ogre.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	ogre.stats.hp.damage(50.0)
	_fx.teleport_player(Vector2i(55, 5))
	var members := bubble.snapshot(_fx.run.current_floor, _fx.run.turns.scheduler, _fx.run.player.cell)
	assert_false(members.has(ogre), "35 cells off: frozen")
	assert_false(ogre.brain.noticed, "it settled: unaware")
	assert_eq(ogre.stats.hp.current, ogre.stats.hp.maximum(), "HP full")


func test_the_far_mover_step_closes_in_greedily() -> void:
	_arena(40, 12, Vector2i(5, 5))
	var dfloor := _fx.run.current_floor
	var skeleton := _fx.spawn(&"enemy.skeleton_spearman", Vector2i(30, 9))
	assert_eq(FarMover.next_cell(dfloor, skeleton, Vector2i(5, 5)), Vector2i(29, 8), "the diagonal closes both gaps")
	assert_eq(FarMover.next_cell(dfloor, skeleton, Vector2i(30, 2)), Vector2i(30, 8))
	var movers: Array[Entity] = [skeleton]
	assert_eq(FarMover.advance(_fx.run, movers), 1)
	assert_eq(skeleton.cell, Vector2i(29, 8))
	# Blocked on every side that closes in: no move.
	var rows: Array[String] = ["#####", "#...#", "#####"]
	_fx.arena(rows, Vector2i(1, 1))
	var stuck := _fx.spawn(&"enemy.zombie", Vector2i(3, 1))
	_fx.spawn(&"enemy.zombie", Vector2i(2, 1))
	assert_eq(FarMover.next_cell(_fx.run.current_floor, stuck, Vector2i(1, 1)), Entity.NO_CELL)
	# A director hunter inside the bubble but beyond 7 cells takes the same step instead of a path.
	_arena(40, 12, Vector2i(5, 5))
	var hunter := _fx.spawn(&"enemy.zombie", Vector2i(20, 9))
	hunter.director_hunter = true
	hunter.brain.alert_to(_fx.run.player.cell, _fx.run.player)
	hunter.brain.refresh()
	var step := hunter.brain.chase_step() as MoveAction
	assert_not_null(step)
	if step != null:
		assert_eq(step.to, FarMover.next_cell(_fx.run.current_floor, hunter, _fx.run.player.cell))


# A fresh run of the shipped content on an open arena.
func _arena(width: int, height: int, hero: Vector2i) -> void:
	if _fx != null:
		_fx.dispose()
	_fx = RunFixture.make()
	_fx.open_arena(width, height, hero)
	_fx.run.recorder.take_batch()
