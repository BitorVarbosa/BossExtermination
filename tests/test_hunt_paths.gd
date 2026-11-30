extends TestCase
## The AI's windowed path search after B7b's speed work (GDD §18.8 "AI A*"): Pathfinder.find_path_in with its heap and
## walkability checks inlined, and the blocker mask the brains build from Occupancy's buckets
## (Pathfinder.mask_of, EnemyBrain.blocker_mask), must find exactly the paths the full search finds: on random floors
## with random dynamic blockers, a window covering the whole map, asked through the callable or through the mask, gives
## the full search's answer and path. And a roaming creature follows its cached walk (Roaming.follow) only while the next
## cell is free, and the registry's summons index (EntityRegistry.summons_of) answers what its scan answered.

## Random floors checked.
const FLOORS := 6
## Searches per floor.
const SEARCHES := 60


func test_the_windowed_search_finds_the_full_searchs_paths() -> void:
	var rng := SeededRng.new(4242)
	var checked := 0
	for floor_index in FLOORS:
		var width := 36 + floor_index * 3
		var height := 24 + floor_index
		var rows: Array[String] = []
		for y in height:
			var row := ""
			for x in width:
				var border := x == 0 or y == 0 or x == width - 1 or y == height - 1
				row += "#" if border or rng.chance(0.28) else "."
			rows.append(row)
		var dfloor := WorldMap.from_text(rows)
		var blocked_cells: Array[Vector2i] = []
		var blocked_set := {}
		for y in height:
			for x in width:
				if dfloor.is_walkable(Vector2i(x, y)) and rng.chance(0.1):
					blocked_cells.append(Vector2i(x, y))
					blocked_set[Vector2i(x, y)] = true
		var blocked := func(c: Vector2i) -> bool: return blocked_set.has(c)
		var whole := Rect2i(0, 0, width, height)
		var mask := Pathfinder.mask_of(whole, blocked_cells)
		for _i in SEARCHES:
			var from := Vector2i(rng.next_int(1, width - 1), rng.next_int(1, height - 1))
			var to := Vector2i(rng.next_int(1, width - 1), rng.next_int(1, height - 1))
			if not dfloor.is_walkable(from):
				continue
			var allow_goal := rng.chance(0.5)
			var full: Array[Vector2i] = []
			var windowed: Array[Vector2i] = []
			var masked: Array[Vector2i] = []
			var found := Pathfinder.find_path(dfloor, from, to, blocked, allow_goal, full, 100000)
			var by_call := Pathfinder.find_path_in(dfloor, from, to, blocked, allow_goal, windowed, whole, 100000)
			var by_mask := Pathfinder.find_path_in(dfloor, from, to, Callable(), allow_goal, masked, whole, 100000, mask)
			var where := "floor %d, %s -> %s, occupied goal %s" % [floor_index, from, to, allow_goal]
			assert_eq(by_call == Pathfinder.FOUND, found, where)
			assert_eq(by_mask, by_call, where + " (mask)")
			assert_eq(windowed, full, where)
			assert_eq(masked, full, where + " (mask)")
			checked += 1
	assert_true(checked * 2 > FLOORS * SEARCHES, "most draws were searched (%d)" % checked)


func test_a_mask_marks_only_its_cells_inside_the_window() -> void:
	var window := Rect2i(2, 3, 4, 2)
	var mask := Pathfinder.mask_of(window, [Vector2i(3, 3), Vector2i(5, 4), Vector2i(9, 9)] as Array[Vector2i])
	assert_eq(mask.size(), 8)
	assert_eq(mask, PackedByteArray([2, 1, 2, 2, 2, 2, 2, 1]))


func test_the_brains_mask_is_its_blocker_rule() -> void:
	var fx := RunFixture.make()
	fx.open_arena(12, 9, Vector2i(2, 2))
	var rat := fx.spawn(&"enemy.giant_rat", Vector2i(6, 4))
	var other := fx.spawn(&"enemy.giant_rat", Vector2i(7, 4))
	var window := Rect2i(0, 0, 12, 9)
	var mask := rat.brain.blocker_mask(window, false)
	for y in 9:
		for x in 12:
			var c := Vector2i(x, y)
			var want := fx.run.current_floor.occupancy.blocker_at(c, rat) != null
			assert_eq(mask[y * 12 + x] == 1, want, "%s" % c)
	assert_eq(mask[4 * 12 + 7], 1, "the other rat blocks")
	assert_eq(mask[4 * 12 + 6], 2, "never itself")
	assert_eq(mask[2 * 12 + 2], 1, "the hero blocks")
	assert_not_null(other)
	fx.dispose()


func test_a_roaming_creature_follows_its_walk_while_the_way_is_free() -> void:
	var fx := RunFixture.make()
	fx.open_arena(14, 9, Vector2i(1, 1))
	var stag := fx.spawn(&"enemy.stag", Vector2i(3, 4))
	var brain := stag.brain
	brain.roam_goal = Vector2i(8, 4)
	brain.roam_path.assign([Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4)])
	var move := Roaming.follow(brain, fx.run.current_floor, stag) as MoveAction
	assert_not_null(move)
	assert_eq(move.to, Vector2i(4, 4), "the next cell of the walk")
	assert_eq(brain.roam_path.size(), 4)
	# Something steps onto the next cell: the walk is dropped and a search runs again.
	fx.run.current_floor.occupancy.move(stag, Vector2i(4, 4))
	fx.spawn(&"enemy.giant_rat", Vector2i(5, 4))
	assert_null(Roaming.follow(brain, fx.run.current_floor, stag))
	assert_true(brain.roam_path.is_empty())
	# A walk toward another goal is never followed.
	brain.roam_path.assign([Vector2i(4, 5), Vector2i(4, 6)])
	brain.roam_goal = Vector2i(9, 9)
	assert_null(Roaming.follow(brain, fx.run.current_floor, stag))
	fx.dispose()


func test_the_registry_indexes_each_summoners_summons() -> void:
	var fx := RunFixture.make()
	fx.open_arena(12, 9, Vector2i(1, 1))
	var king := fx.spawn(&"enemy.rat_king", Vector2i(6, 4))
	var rats: Array[Entity] = []
	for i in 3:
		rats.append(fx.spawn(&"enemy.giant_rat", Vector2i(8, 2 + i), {"summoner_id": king.id}))
	var other := fx.spawn(&"enemy.giant_rat", Vector2i(3, 6))
	assert_eq(fx.run.registry.summons_of(king.id), rats, "its summons, in registration order")
	assert_eq(king.brain.summons_alive(), 3)
	fx.run.factory.despawn(rats[1], true)
	assert_eq(fx.run.registry.summons_of(king.id), [rats[0], rats[2]] as Array[Entity], "a removed one leaves")
	assert_eq(king.brain.summons_alive(), 2)
	assert_true(fx.run.registry.summons_of(other.id).is_empty())
	assert_true(fx.run.registry.summons_of(0).is_empty())
	fx.dispose()
