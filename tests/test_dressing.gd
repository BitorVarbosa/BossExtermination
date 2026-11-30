extends TestCase
## The content update's dressing (roadmap milestone 16, step 7 slice 2; DECISIONS CU26, CU30 to CU32, CU69) and the
## furnished rooms (milestone 19, step 1; DECISIONS FR2 to FR6): every row of decorations.tsv is a neutral, blocking,
## still prop with its own kind and drawing, in its biomes' lists; each biome has its tier's clutter share and its
## layout; the floor builder places them last on dressing:<f>, a room's area x its biome's share x 0.5 to 1.5 in every
## room but the entrance, scattered, in clumps or as colonnades, never in a corridor, on a doorway or a reserved cell,
## beside a feature, or where it would cut its room apart; a floor whose biomes list no decoration is the floor with its
## decorations left out; the run configs list the step's biomes; the Abyss's depth table reads the biomes that fit each
## floor; gold piles grow with their amount; living kinds leave blood, presentation only.

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## Seeds the placement checks walk.
const SEEDS := 40
## DECISIONS FR2 and FR3: each biome's clutter share and layout (the arena: none).
const TIERS := {
	&"biome.slime": [0.02, BiomeDef.Layout.CLUMPS], &"biome.ice": [0.02, BiomeDef.Layout.SCATTER],
	&"biome.cocytus": [0.02, BiomeDef.Layout.SCATTER],
	&"biome.shoals": [0.06, BiomeDef.Layout.SCATTER], &"biome.hive": [0.06, BiomeDef.Layout.CLUMPS],
	&"biome.ossuary": [0.06, BiomeDef.Layout.SCATTER], &"biome.volcano": [0.06, BiomeDef.Layout.SCATTER],
	&"biome.snake": [0.06, BiomeDef.Layout.SCATTER], &"biome.gehenna": [0.06, BiomeDef.Layout.SCATTER],
	&"biome.tartarus": [0.06, BiomeDef.Layout.SCATTER], &"biome.abyss": [0.06, BiomeDef.Layout.SCATTER],
	&"biome.ruins": [0.10, BiomeDef.Layout.SCATTER], &"biome.catacombs": [0.10, BiomeDef.Layout.COLONNADE],
	&"biome.crypt": [0.10, BiomeDef.Layout.COLONNADE], &"biome.orc": [0.10, BiomeDef.Layout.SCATTER],
	&"biome.temple": [0.10, BiomeDef.Layout.COLONNADE], &"biome.elf": [0.10, BiomeDef.Layout.COLONNADE],
	&"biome.vaults": [0.10, BiomeDef.Layout.COLONNADE], &"biome.tomb": [0.10, BiomeDef.Layout.COLONNADE],
	&"biome.depths": [0.10, BiomeDef.Layout.SCATTER], &"biome.dis": [0.10, BiomeDef.Layout.COLONNADE],
	&"biome.pandemonium": [0.10, BiomeDef.Layout.SCATTER], &"biome.zot": [0.10, BiomeDef.Layout.COLONNADE],
	&"biome.lair": [0.15, BiomeDef.Layout.CLUMPS], &"biome.spider": [0.15, BiomeDef.Layout.CLUMPS],
	&"biome.swamp": [0.15, BiomeDef.Layout.CLUMPS], &"biome.labyrinth": [0.15, BiomeDef.Layout.SCATTER],
	&"biome.grove": [0.22, BiomeDef.Layout.CLUMPS], &"biome.mire": [0.22, BiomeDef.Layout.CLUMPS],
	&"biome.arena": [0.0, BiomeDef.Layout.SCATTER],
}

var _stage: WorldViewStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func test_every_row_is_a_still_neutral_prop_in_its_biomes() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("decorations.tsv", problems)
	assert_eq(problems.size(), 0, "decorations.tsv reads cleanly: %s" % "; ".join(problems))
	assert_true(rows.size() >= 80, "about eighty decorations or more (%d)" % rows.size())
	var drawings := {}
	for row: Dictionary in rows:
		var id := StringName(Reader.cell(row, "id"))
		var deco := DB.get_def(id) as EntityTemplate
		assert_not_null(deco, "%s is content" % id)
		if deco == null:
			continue
		assert_eq(deco.kind.kind_tag, Dressing.KIND_TAG, "%s's kind" % id)
		assert_eq(deco.kind.description, deco.description, "%s's kind has its text" % id)
		assert_eq(deco.faction, Enums.Faction.NEUTRAL, "%s is neutral" % id)
		assert_true(deco.blocks_movement and not deco.can_move and not deco.pushable, "%s stands still" % id)
		assert_eq(deco.blocks_sight, Reader.cell(row, "sight") == "yes", "%s's sight" % id)
		assert_true(deco.stat_block == null and deco.behavior == null and deco.loot_pool.is_empty()
			and deco.interact == Enums.InteractKind.NONE and deco.xp_reward == 0, "%s is never a target, gives nothing"
			% id)
		assert_eq(Vector2i(deco.texture.get_width(), deco.texture.get_height()), Vector2i(32, 32))
		assert_false(drawings.has(deco.texture), "%s's drawing is its own" % id)
		drawings[deco.texture] = true
		for biome_id: String in Reader.cell(row, "biomes").split(","):
			var biome := DB.get_def(StringName(biome_id.strip_edges())) as BiomeDef
			assert_true(biome != null and biome.decorations.has(deco), "%s stands in %s" % [id, biome_id])
	for def: Variant in DB.all(&"BiomeDef"):
		var biome := def as BiomeDef
		if biome.id != &"biome.arena":
			assert_false(biome.decorations.is_empty(), "%s has decorations" % biome.id)


func test_the_run_configs_list_the_step_s_biomes() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("biomes.tsv", problems)
	var dungeon := DB.config.default_run
	var abyss := DB.config.abyss.run_config
	for row: Dictionary in rows:
		var id := StringName(Reader.cell(row, "id"))
		_assert_listed(dungeon.biomes, id, Reader.cell(row, "dungeon"), 0, "the dungeon's biomes")
		_assert_listed(dungeon.room_biomes, id, Reader.cell(row, "rooms"), 0, "the dungeon's rooms")
		var from := int(Reader.cell(row, "min_floor")) if not Reader.cell(row, "min_floor").is_empty() else 0
		_assert_listed(abyss.biomes, id, Reader.cell(row, "abyss"), from, "the Abyss's biomes")
		_assert_listed(abyss.room_biomes, id, Reader.cell(row, "abyss_rooms"), from, "the Abyss's rooms")
	assert_eq(dungeon.biomes[0].biome.id, &"biome.ruins", "the port's entries stay first (CU17)")
	assert_eq(dungeon.biomes.size(), 3 + 14)
	assert_eq(dungeon.room_biomes.size(), 2 + 7)
	assert_eq(abyss.biomes.size(), 3 + 19)
	assert_eq(abyss.room_biomes.size(), 2 + 2)


func test_every_biome_has_its_tier_s_clutter_and_layout() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("biomes.tsv", problems)
	assert_eq(problems.size(), 0, "biomes.tsv reads cleanly")
	for row: Dictionary in rows:
		var biome := DB.get_def(StringName(Reader.cell(row, "id"))) as BiomeDef
		assert_near(biome.clutter, float(Reader.cell(row, "clutter")), 0.0001, "%s's clutter from its row" % biome.id)
	var seen := 0
	for def: Variant in DB.all(&"BiomeDef"):
		var biome := def as BiomeDef
		assert_true(TIERS.has(biome.id), "%s has a tier (FR2)" % biome.id)
		if not TIERS.has(biome.id):
			continue
		seen += 1
		var tier: Array = TIERS[biome.id]
		assert_near(biome.clutter, float(tier[0]), 0.0001, "%s's clutter share" % biome.id)
		assert_eq(int(biome.layout), int(tier[1]), "%s's layout" % biome.id)
		if biome.layout == BiomeDef.Layout.COLONNADE:
			var tall := biome.decorations.filter(func(t: EntityTemplate) -> bool: return t.blocks_sight)
			assert_false(tall.is_empty(), "%s has a tall decoration for its pillars" % biome.id)
	assert_eq(seen, TIERS.size(), "every tier's biome is content")


func test_decorations_keep_clear_of_doorways_features_corridors_and_paths() -> void:
	var placed := 0
	var dungeon_floors := 0
	var goal_rooms := 0
	for s: int in SEEDS:
		for f: int in 2:
			var run := DungeonAiWorld.make_build_run(8100 + s)
			var dfloor := FloorBuilder.build(run, f)
			var goal_room := dfloor.room_at(FloorBuilder.goal_cell(dfloor))
			var in_goal := false
			for e: Entity in DungeonAiWorld.spawned(run):
				if not Dressing.is_decoration(e):
					continue
				placed += 1
				var room := dfloor.room_at(e.cell)
				var where := "seed %d floor %d: %s at %s" % [8100 + s, f, e.template.id, e.cell]
				assert_true(room > 0, "%s: in a room but the entrance" % where)
				if room <= 0:
					continue
				in_goal = in_goal or room == goal_room
				assert_false(dfloor.is_corridor(e.cell), "%s: not in a corridor" % where)
				assert_false(Dressing.is_doorway(dfloor, dfloor.rooms[room], e.cell), "%s: not on a doorway" % where)
				assert_false(Spawner.is_reserved(dfloor, e.cell), "%s: not on a reserved cell" % where)
				for d: Vector2i in Dir8.ALL8:
					for other: Entity in dfloor.occupancy.at(e.cell + d):
						assert_true(other.interact == Enums.InteractKind.NONE, "%s: beside %s" % [where,
							other.template.id])
				assert_true(dfloor.biome_at(RawMap.room_center(dfloor.rooms[room])).decorations.has(e.template),
					"%s: one of its room's biome's" % where)
			goal_rooms += int(in_goal)
			_assert_open(dfloor, "seed %d floor %d" % [8100 + s, f])
			dungeon_floors += 1
			DungeonAiWorld.teardown(run)
	assert_true(placed > 20 * dungeon_floors, "the floors were dressed (%d props on %d floors)" % [placed,
		dungeon_floors])
	assert_true(goal_rooms > 0, "the goal room is furnished too (FR4)")


func test_rooms_take_their_biome_s_share() -> void:
	# FR2: over many rooms a biome's props cover about its share of their cells (the factor averages 1; a refused cell
	# or a crowded room takes a little less), and the tiers stay in their order.
	var cells := {}
	var props := {}
	for s: int in SEEDS:
		for f: int in 2:
			var run := DungeonAiWorld.make_build_run(8400 + s)
			var dfloor := FloorBuilder.build(run, f)
			var per_room := {}
			for e: Entity in DungeonAiWorld.spawned(run):
				if Dressing.is_decoration(e):
					var room := dfloor.room_at(e.cell)
					per_room[room] = int(per_room.get(room, 0)) + 1
			for i in range(1, dfloor.rooms.size()):
				var biome := dfloor.biome_at(RawMap.room_center(dfloor.rooms[i]))
				var area := dfloor.rooms[i].size.x * dfloor.rooms[i].size.y
				cells[biome.id] = int(cells.get(biome.id, 0)) + area
				props[biome.id] = int(props.get(biome.id, 0)) + int(per_room.get(i, 0))
			DungeonAiWorld.teardown(run)
	var by_tier := {}
	var measured := PackedStringArray()
	for id: StringName in cells:
		if int(cells[id]) < 300:
			continue
		var share := float(props[id]) / float(cells[id])
		var target := float((TIERS[id] as Array)[0])
		measured.append("%s %.3f" % [id, share])
		assert_true(share >= target * 0.6 and share <= target * 1.25, "%s covers %.3f of its rooms' cells (share %.2f)"
			% [id, share, target])
		var tier: Array = by_tier.get(target, [0, 0])
		by_tier[target] = [int(tier[0]) + int(props[id]), int(tier[1]) + int(cells[id])]
	var tiers := by_tier.keys()
	tiers.sort()
	var last := -1.0
	for target: float in tiers:
		var share := float(by_tier[target][0]) / float(by_tier[target][1])
		assert_true(share > last, "the %.2f tier (%.3f) is fuller than the tier before (%s)" % [target, share,
			", ".join(measured)])
		last = share
	assert_true(tiers.size() >= 4, "the dailies show at least four tiers (%d)" % tiers.size())


func test_a_floor_without_decorations_is_the_floor_with_them_left_out() -> void:
	var bare := _undecorated(DB.config.default_run)
	var compared := 0
	for s: int in 12:
		for f: int in 2:
			var a_run := DungeonAiWorld.make_build_run(8200 + s)
			var b_run := DungeonAiWorld.make_build_run(8200 + s, bare)
			var a := FloorBuilder.build(a_run, f)
			var b := FloorBuilder.build(b_run, f)
			var dressed := _entities_text(a_run, true)
			assert_eq(dressed, _entities_text(b_run, false), "seed %d floor %d: every other entity, id and loot"
				% [8200 + s, f])
			assert_eq(b.terrain, a.terrain)
			compared += int(_entities_text(a_run, false) != dressed)
			DungeonAiWorld.teardown(a_run)
			DungeonAiWorld.teardown(b_run)
	assert_true(compared > 0, "some floors had decorations")


func test_the_scatter_draws_a_factor_then_a_cell_and_a_prop_each() -> void:
	# Every biome scattered, so the draws of FR3's scatter can be replayed: a factor a room, then for each prop cell
	# draws (a refused cell costs one) and a decoration draw.
	var scattered := _scattered(DB.config.default_run)
	var run := DungeonAiWorld.make_build_run(8300, scattered)
	var dfloor := FloorBuilder.build(run, 0)
	var actual := PackedStringArray()
	for e: Entity in DungeonAiWorld.spawned(run):
		if Traps.is_trap(e):
			# DECISIONS FR6: the traps come after the dressing; lifted off so the replay sees the floor it dressed.
			dfloor.occupancy.remove(e)
			run.factory.despawn(e, true)
		elif Dressing.is_decoration(e):
			actual.append("%s %s" % [e.template.id, e.cell])
			# A build run has no current floor, so the floor's occupancy is left by hand.
			dfloor.occupancy.remove(e)
			run.factory.despawn(e, true)
	var rng := run.seeds.floor_stream(SeedService.DRESSING, 0)
	var expected := PackedStringArray()
	for i in range(1, dfloor.rooms.size()):
		var room := dfloor.rooms[i]
		var biome := dfloor.biome_at(RawMap.room_center(room))
		if biome.decorations.is_empty() or biome.clutter <= 0.0:
			continue
		var count := roundi(float(room.size.x * room.size.y) * biome.clutter * (0.5 + rng.next_float()))
		var cells := Dressing.placement_cells(dfloor, room)
		for _prop in count:
			var cell := Dressing.NO_CELL
			while not cells.is_empty():
				var drawn: Vector2i = cells.pop_at(rng.next_int(0, cells.size()))
				if Dressing.keeps_room_open(dfloor, room, drawn):
					cell = drawn
					break
			if cell == Dressing.NO_CELL:
				break
			var template := biome.decorations[rng.next_int(0, biome.decorations.size())]
			expected.append("%s %s" % [template.id, cell])
			run.factory.spawn(template, cell, {"dfloor": dfloor})
	assert_eq(actual, expected, "dressing:0 draws a factor a room, then cells and a prop for each")
	assert_true(actual.size() > 10)
	DungeonAiWorld.teardown(run)


func test_pillars_line_a_room_s_longer_sides() -> void:
	assert_eq(Dressing.pillar_cells(Rect2i(10, 20, 7, 5)), [Vector2i(11, 21), Vector2i(13, 21), Vector2i(15, 21),
		Vector2i(11, 23), Vector2i(13, 23), Vector2i(15, 23)] as Array[Vector2i], "a wide room: two rows")
	assert_eq(Dressing.pillar_cells(Rect2i(0, 0, 5, 6)), [Vector2i(1, 1), Vector2i(3, 1), Vector2i(1, 3),
		Vector2i(3, 3)] as Array[Vector2i], "a tall room: two columns, every other cell from the second")
	assert_eq(Dressing.pillar_cells(Rect2i(0, 0, 5, 5)).size(), 4)


func test_a_prop_never_cuts_a_room_apart() -> void:
	# A room 3 cells tall with doorways on both ends: closing a whole column would split it, a single cell does not.
	var rows: Array[String] = [
		"#########",
		"#.......#",
		"........#",
		"#.......#",
		"#########",
	]
	var run := DungeonAiWorld.make_run(DungeonAiWorld.floor_from_rows(rows))
	var dfloor := run.current_floor
	var room := Rect2i(1, 1, 7, 3)
	dfloor.spawn = Vector2i(0, 2)
	assert_true(Dressing.is_doorway(dfloor, room, Vector2i(1, 2)), "the cell inside the opening is a doorway")
	assert_false(Dressing.is_doorway(dfloor, room, Vector2i(4, 2)))
	assert_true(Dressing.keeps_room_open(dfloor, room, Vector2i(4, 1)))
	DungeonAiWorld.add_blocker(run, Vector2i(4, 1))
	assert_true(Dressing.keeps_room_open(dfloor, room, Vector2i(4, 3)), "the middle row still passes")
	DungeonAiWorld.add_blocker(run, Vector2i(4, 3))
	assert_false(Dressing.keeps_room_open(dfloor, room, Vector2i(4, 2)), "the last gap of the column is kept")
	DungeonAiWorld.teardown(run)


func test_clumps_grow_beside_their_seed_and_colonnades_stand_in_rows() -> void:
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"#.........#",
		"###########",
	]
	var tall := DB.get_def(&"deco.crumbled_column_1") as EntityTemplate
	var low := DB.get_def(&"deco.altar_new") as EntityTemplate
	var clumped := 0
	var clump_props := 0
	var colonnades := 0
	for s: int in 12:
		for layout: int in [BiomeDef.Layout.CLUMPS, BiomeDef.Layout.COLONNADE]:
			var run := DungeonAiWorld.make_run(DungeonAiWorld.floor_from_rows(rows), 8500 + s)
			var dfloor := run.current_floor
			var biome := BiomeDef.new()
			biome.clutter = 0.2
			biome.layout = layout as BiomeDef.Layout
			biome.decorations.assign([tall, low])
			dfloor.biomes.assign([biome])
			dfloor.rooms.assign([Rect2i(0, 0, 1, 1), Rect2i(1, 1, 9, 7)])
			dfloor.spawn = Vector2i(0, 0)
			dfloor.exit = Vector2i(0, 0)
			var placed := Dressing.place(run, dfloor, run.seeds.floor_stream(SeedService.DRESSING, 0))
			var at := {}
			for e: Entity in placed:
				at[e.cell] = e.template
			if layout == BiomeDef.Layout.CLUMPS:
				for e: Entity in placed:
					clump_props += 1
					for d: Vector2i in Dir8.CARDINAL4:
						if at.get(e.cell + d) == e.template:
							clumped += 1
							break
			else:
				var pillars := Dressing.pillar_cells(dfloor.rooms[1])
				var standing := pillars.filter(func(c: Vector2i) -> bool: return at.get(c) == tall)
				if standing.size() == pillars.size():
					colonnades += 1
			DungeonAiWorld.teardown(run)
	assert_true(clump_props > 0 and clumped * 10 >= clump_props * 7, ("props stand in clumps (%d of %d beside one of"
		+ " their kind)") % [clumped, clump_props])
	assert_true(colonnades > 0 and colonnades < 12, "about one room in two is a colonnade (%d of 12)" % colonnades)


func test_the_abyss_s_depth_table_reads_the_biomes_of_each_floor() -> void:
	var rules := DB.config.abyss
	var problems := PackedStringArray()
	var demon: EntityTemplate = null
	for row: Dictionary in Reader.read("enemies.tsv", problems):
		var template := DB.get_def(StringName(Reader.cell(row, "id"))) as EntityTemplate
		if template.kind.family == &"demons":
			demon = template
			break
	assert_not_null(demon)
	assert_false(rules.kinds_at(10).has(demon), "%s lives only in the deep biomes" % demon.id)
	assert_true(rules.kinds_at(11).has(demon), "the Hells start on floor 11")
	assert_true(rules.kinds_at(1).has(DB.get_def(&"enemy.rat2") as EntityTemplate), "the Ruins from floor 1")
	var kinds: Array[EntityTemplate] = []
	for template: EntityTemplate in rules.kinds_at(400):
		kinds.append(template)
	kinds.sort_custom(func(a: EntityTemplate, b: EntityTemplate) -> bool: return a.xp_reward < b.xp_reward)
	var row_before := AbyssText.depth_row(rules, 10, 7, kinds)
	assert_false(row_before[2].contains(demon.display_name), "no deep demon joins before its biomes")


func test_gold_piles_grow_with_their_amount() -> void:
	# DECISIONS CU75: every numbered drawing of item/gold in turn.
	var bands := {1: "gold_pile_1", 2: "gold_pile_2", 3: "gold_pile_3", 4: "gold_pile_4", 5: "gold_pile_5",
		6: "gold_pile_5", 7: "gold_pile_6", 9: "gold_pile_6", 10: "gold_pile_7", 14: "gold_pile_7", 15: "gold_pile_8",
		19: "gold_pile_8", 20: "gold_pile_9", 29: "gold_pile_9", 30: "gold_pile_10", 49: "gold_pile_10",
		50: "gold_pile_16", 99: "gold_pile_16", 100: "gold_pile_19", 199: "gold_pile_19", 200: "gold_pile_23",
		900: "gold_pile_23"}
	for amount: int in bands:
		assert_eq(EntityView.gold_pile_texture(amount).resource_path.get_file().get_basename(), bands[amount],
			"%d gold" % amount)
	var fixture := RunFixture.make()
	fixture.open_arena(9, 7, Vector2i(2, 3))
	var pile := fixture.spawn(&"prop.pile", Vector2i(5, 3))
	pile.pile.append(ItemStack.new(DB.item(&"item.gold"), 37))
	assert_eq(EntityView.pile_texture(pile), EntityView.gold_pile_texture(37), "a pile of coins shows its amount")
	pile.pile.append(ItemStack.new(DB.item(&"item.healthpotion"), 1))
	assert_eq(EntityView.pile_texture(pile), pile.template.texture, "a mixed pile keeps the pile's drawing")
	fixture.dispose()


func test_living_kinds_leave_blood_on_their_cell_until_the_floor_changes() -> void:
	var fixture := RunFixture.make()
	var dfloor := fixture.open_arena(9, 7, Vector2i(2, 3))
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(4, 3))
	var walled := fixture.spawn(&"enemy.goblin", Vector2i(7, 1))
	_stage = WorldViewStage.make(tree, fixture)
	var world := _stage.world
	ReplayWorldStage.new(world).blood(goblin.id)
	world.add_blood(walled.id)
	assert_eq(world.blood().cells().size(), 2)
	var open := world.blood().drawings_at(goblin.cell)
	assert_eq(open.size(), 1, "a splatter in the open, no splash")
	assert_true(BloodView.RED.has(open[0].resource_path), "red blood")
	var corner := world.blood().drawings_at(walled.cell)
	assert_eq(corner.size(), 2, "beside a wall: a splatter and a splash")
	assert_true(corner[1].resource_path.contains("wall_blood_"))
	# Milestone 21 step 4: at Blood Full (the default) a corpse's splatter is one of the wide pools.
	assert_eq(BloodView.drawings_for(goblin.cell, dfloor, false, true), open, "picked by the cell's hash, every time")
	assert_true(BloodView.POOLS.has(open[0].resource_path), "a pool")
	var green := BloodView.drawings_for(goblin.cell, dfloor, true)
	assert_true(BloodView.GREEN.has(green[0].resource_path) and green.size() == 1, "green blood splashes no wall")
	assert_true(BloodView.bleeds_green((DB.get_def(&"kind.cave_spider") as EntityKindDef)), "a spider bleeds green")
	assert_false(BloodView.bleeds_green(goblin.kind), "a goblin bleeds red")
	world.rebuild(fixture.run.current_floor)
	assert_eq(world.blood().cells().size(), 0, "a new floor starts clean")


# CU17, CU69: [param entries] holds [param id] with the weight [param weight] (empty: not at all) and min_floor
# [param from].
func _assert_listed(entries: Array[BiomeEntry], id: StringName, weight: String, from: int, what: String) -> void:
	var found: BiomeEntry = null
	for entry: BiomeEntry in entries:
		if entry.biome.id == id:
			found = entry
	if weight.is_empty():
		assert_null(found, "%s: not in %s" % [id, what])
		return
	assert_not_null(found, "%s: in %s" % [id, what])
	if found != null:
		assert_near(found.weight, float(weight), 0.0001, "%s's weight in %s" % [id, what])
		assert_eq(found.min_floor, from, "%s's first floor in %s" % [id, what])


# The floor's cells a walker reaches from the spawn (8-way, no corner cutting) over walkable cells no fixed blocker
# holds (a creature that never moves is one): the stairs, every feature and every creature (from a neighbour) and every
# walkable cell free of fixed blockers anywhere on the floor stay reachable (FR4: a decoration inside a clump may have
# no free neighbour, but no free cell is ever sealed, and a plant is never walled in).
func _assert_open(dfloor: DungeonFloor, where: String) -> void:
	var seen := {dfloor.spawn: true}
	var queue: Array[Vector2i] = [dfloor.spawn]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			var blocker := dfloor.occupancy.blocker_at(n)
			if blocker != null and not blocker.can_move:
				continue
			seen[n] = true
			queue.append(n)
	if dfloor.has_stairs:
		assert_true(seen.has(dfloor.stairs), "%s: the stairs stay reachable" % where)
	for e: Entity in dfloor.occupancy.entities():
		if e.interact == Enums.InteractKind.NONE and e.stats == null:
			continue
		var reached := false
		for d: Vector2i in Dir8.ALL8:
			reached = reached or seen.has(e.cell + d)
		reached = reached or seen.has(e.cell)
		assert_true(reached, "%s: %s at %s stays reachable" % [where, e.template.id, e.cell])
	var sealed := PackedStringArray()
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			var blocker := dfloor.occupancy.blocker_at(c)
			var open := blocker == null or blocker.can_move
			if dfloor.is_walkable(c) and open and not seen.has(c):
				sealed.append(str(c))
	assert_eq(sealed.size(), 0, "%s: no free cell is sealed (%s)" % [where, ", ".join(sealed)])


# A copy of [param config] whose biome entries point to copies of their biomes without decorations.
static func _undecorated(config: DungeonRunConfig) -> DungeonRunConfig:
	var copy := config.duplicate() as DungeonRunConfig
	var biomes: Array[BiomeEntry] = []
	for entry: BiomeEntry in config.biomes:
		biomes.append(_bare_entry(entry))
	copy.biomes = biomes
	var rooms: Array[BiomeEntry] = []
	for entry: BiomeEntry in config.room_biomes:
		rooms.append(_bare_entry(entry))
	copy.room_biomes = rooms
	return copy


# A copy of [param config] whose biome entries point to copies of their biomes laid out by scattering (FR3).
static func _scattered(config: DungeonRunConfig) -> DungeonRunConfig:
	var copy := config.duplicate() as DungeonRunConfig
	var biomes: Array[BiomeEntry] = []
	for entry: BiomeEntry in config.biomes:
		biomes.append(_scattered_entry(entry))
	copy.biomes = biomes
	var rooms: Array[BiomeEntry] = []
	for entry: BiomeEntry in config.room_biomes:
		rooms.append(_scattered_entry(entry))
	copy.room_biomes = rooms
	return copy


static func _scattered_entry(entry: BiomeEntry) -> BiomeEntry:
	var copy := entry.duplicate() as BiomeEntry
	copy.biome = entry.biome.duplicate() as BiomeDef
	copy.biome.layout = BiomeDef.Layout.SCATTER
	return copy


static func _bare_entry(entry: BiomeEntry) -> BiomeEntry:
	var copy := entry.duplicate() as BiomeEntry
	copy.biome = entry.biome.duplicate() as BiomeDef
	var none: Array[EntityTemplate] = []
	copy.biome.decorations = none
	return copy


# Every live entity but the decorations (when [param skip]) and the traps: id, template, cell and loot. The traps
# (DECISIONS FR6, FR8) come after the dressing, on lanes the decorations shape, so they are left out of both sides.
static func _entities_text(run: RunSession, skip: bool) -> String:
	var lines := PackedStringArray()
	for e: Entity in DungeonAiWorld.spawned(run):
		if (skip and Dressing.is_decoration(e)) or Traps.is_trap(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append(String(stack.def.id))
		lines.append("%d %s %s %s" % [e.id, e.template.id, e.cell, ",".join(loot)])
	return "\n".join(lines)
