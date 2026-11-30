extends TestCase
## The traps' content and placement (roadmap milestone 19, step 2 slice 1; DECISIONS FR7, FR8, FR11; ARCHITECTURE
## §37.2, §37.4): the five kinds and their numbers, Entangled, each biome's count and its scaling by area, FloorBuilder's
## step 11 on trap:<f> (lanes of rooms but the entrance, one a room, clear of doorways, features and the spawn, the
## teleport trap's pair), the draws replayed, no traps without rules or in a bout, and a floor without traps is the
## floor with them left out.

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## Seeds the placement checks walk.
const SEEDS := 24
## DECISIONS FR7: each biome's traps on a 40 x 40 floor (the arena: none).
const COUNTS := {
	&"biome.lair": 2, &"biome.grove": 2, &"biome.mire": 2, &"biome.swamp": 2, &"biome.ice": 2, &"biome.shoals": 2,
	&"biome.slime": 2, &"biome.hive": 2, &"biome.spider": 2, &"biome.volcano": 2, &"biome.snake": 2,
	&"biome.vaults": 4, &"biome.tomb": 4, &"biome.labyrinth": 4, &"biome.dis": 4, &"biome.zot": 4,
	&"biome.ruins": 3, &"biome.catacombs": 3, &"biome.crypt": 3, &"biome.orc": 3, &"biome.temple": 3,
	&"biome.elf": 3, &"biome.ossuary": 3, &"biome.depths": 3, &"biome.gehenna": 3, &"biome.cocytus": 3,
	&"biome.tartarus": 3, &"biome.pandemonium": 3, &"biome.abyss": 3,
	&"biome.arena": 0,
}
## DECISIONS FR11: each kind's id, effect, weight and drawing, in draw order.
const KINDS := [
	[&"trap.blade", TrapDef.Effect.BLADE, 3.0, "trap_blade"],
	[&"trap.net", TrapDef.Effect.NET, 2.0, "trap_net"],
	[&"trap.dart", TrapDef.Effect.DART, 2.0, "trap_dart"],
	[&"trap.teleport", TrapDef.Effect.TELEPORT, 1.0, "trap_teleport"],
	[&"trap.alarm", TrapDef.Effect.ALARM, 2.0, "trap_alarm"],
]


func _rules() -> TrapRules:
	return DB.config.traps


# A copy of the shipped content without traps (GameConfig.traps null); a new resource, never the shared one.
static func _trapless() -> GameConfig:
	var game := DB.config.duplicate() as GameConfig
	game.traps = null
	return game


# --- content -------------------------------------------------------------------------------------------------------


func test_the_five_kinds_and_their_numbers() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.traps is set")
	assert_eq(rules.id, TrapRules.ID)
	assert_eq(rules.spot_range, 2, "FR9: two cells")
	assert_eq(rules.spawn_steps, 4, "FR8: four steps from the spawn")
	assert_eq(rules.area_basis, 1600, "FR7: a 40 x 40 floor")
	assert_eq(rules.kinds.size(), KINDS.size())
	for i in KINDS.size():
		var row: Array = KINDS[i]
		var def := rules.kinds[i]
		assert_eq(def.id, row[0], "kind %d" % i)
		assert_eq(int(def.effect), int(row[1]), "%s's effect" % def.id)
		assert_near(def.weight, float(row[2]), 0.0001, "%s's weight" % def.id)
		assert_false(def.summary.is_empty(), "%s says what it does" % def.id)
		var template := def.template
		assert_not_null(template, "%s has a prop" % def.id)
		if template == null:
			continue
		assert_eq(template.texture.resource_path, "res://assets/dcss/dungeon/traps/%s.png" % row[3])
		assert_eq(template.kind.kind_tag, Traps.KIND_TAG, "%s's kind" % def.id)
		assert_eq(template.display_name, def.display_name, "%s's prop has its name" % def.id)
		assert_eq(template.faction, Enums.Faction.NEUTRAL, "%s is neutral" % def.id)
		assert_true(not template.blocks_movement and not template.blocks_sight and not template.can_move
			and not template.pushable, "%s blocks nothing and never moves" % def.id)
		assert_true(template.stat_block == null and template.behavior == null and template.loot_pool.is_empty()
			and template.interact == Enums.InteractKind.NONE and template.xp_reward == 0, "%s is never a target" % def.id)
	assert_near(rules.kind_of(TrapDef.Effect.BLADE).health_share, 0.25, 0.0001, "a quarter of Max Health")
	var net := rules.kind_of(TrapDef.Effect.NET)
	assert_eq(net.condition.id, &"cond.entangled")
	assert_eq(net.stacks, 2, "Entangled for 2 rounds")
	var dart := rules.kind_of(TrapDef.Effect.DART)
	assert_eq(dart.condition.id, &"cond.poisoned")
	assert_eq(dart.stacks, 3, "Poisoned, 3 stacks")
	assert_eq(rules.kind_of(TrapDef.Effect.TELEPORT).pair_steps, 15)
	assert_eq(rules.kind_of(TrapDef.Effect.ALARM).noise, 12)


func test_entangled_is_a_stun_of_two_rounds() -> void:
	var def := DB.get_def(&"cond.entangled") as ConditionDef
	assert_not_null(def)
	assert_eq(def.display_name, "Entangled")
	assert_eq(def.description, "Caught in a net, unable to act.")
	assert_eq(def.max_stacks, 2)
	var stun := def.effects.filter(func(e: ConditionEffect) -> bool: return e is StunConditionEffect)
	assert_eq(stun.size(), 1, "the stun effect: no move, no action (monsters only, X12)")
	assert_not_null(def.icon)
	assert_not_null(def.badge)


func test_every_biome_has_its_trap_count() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("biomes.tsv", problems)
	assert_eq(problems.size(), 0, "biomes.tsv reads cleanly")
	for row: Dictionary in rows:
		var biome := DB.get_def(StringName(Reader.cell(row, "id"))) as BiomeDef
		assert_eq(biome.traps, int(Reader.cell(row, "traps")), "%s's traps from its row" % biome.id)
	var seen := 0
	for def: Variant in DB.all(&"BiomeDef"):
		var biome := def as BiomeDef
		assert_true(COUNTS.has(biome.id), "%s has a trap count (FR7)" % biome.id)
		if COUNTS.has(biome.id):
			seen += 1
			assert_eq(biome.traps, int(COUNTS[biome.id]), "%s's traps" % biome.id)
	assert_eq(seen, COUNTS.size(), "every listed biome is content")


func test_a_floor_s_count_scales_with_its_area() -> void:
	var rules := _rules()
	for traps: int in [2, 3, 4]:
		assert_eq(rules.count_for(traps, 40 * 40), traps, "a 40 x 40 floor takes its biome's %d" % traps)
	assert_eq(rules.count_for(2, 28 * 28), 1, "FR7: the Abyss's 28 x 28, half rounded up")
	assert_eq(rules.count_for(3, 28 * 28), 2)
	assert_eq(rules.count_for(4, 28 * 28), 2)
	assert_eq(rules.count_for(0, 40 * 40), 0, "a biome without traps")
	var dfloor := DungeonFloor.new(0, 28, 28)
	dfloor.biomes.append(DB.get_def(&"biome.vaults") as BiomeDef)
	assert_eq(TrapRoll.count_for(dfloor, rules), 2, "the default biome's count")


# --- placement -----------------------------------------------------------------------------------------------------


func test_traps_lie_hidden_on_lanes_one_a_room() -> void:
	var rules := _rules()
	var placed := 0
	var full := 0
	var floors := 0
	var teleports := 0
	for s: int in SEEDS:
		for f: int in 2:
			var run := DungeonAiWorld.make_build_run(9100 + s)
			var dfloor := FloorBuilder.build(run, f)
			var bare_run := DungeonAiWorld.make_build_run(9100 + s)
			bare_run.game = _trapless()
			var bare := FloorBuilder.build(bare_run, f)
			var expected := TrapRoll.count_for(dfloor, rules)
			var traps := dfloor.traps.all()
			var where := "seed %d floor %d" % [9100 + s, f]
			assert_true(traps.size() <= expected, "%s: at most its count (%d of %d)" % [where, traps.size(), expected])
			full += int(traps.size() == expected)
			floors += 1
			var from_spawn := TrapRoll.walk_steps(bare, bare.spawn, Rect2i())
			var rooms := {}
			for trap: Trap in traps:
				placed += 1
				var at := "%s: %s at %s" % [where, trap.def.id, trap.cell]
				var prop := run.registry.get_entity(trap.entity_id)
				assert_true(prop != null and prop.trap == trap and prop.lurking and prop.cell == trap.cell,
					"%s: its prop lies there, hidden" % at)
				assert_false(trap.found, "%s: not found" % at)
				assert_true(trap.room > 0, "%s: in a room but the entrance" % at)
				assert_false(rooms.has(trap.room), "%s: one a room" % at)
				rooms[trap.room] = true
				assert_true(TrapRoll.lane_cells(bare, trap.room, rules, from_spawn).has(trap.cell), "%s: on a lane" % at)
				assert_false(Dressing.is_doorway(dfloor, dfloor.rooms[trap.room], trap.cell), "%s: no doorway" % at)
				assert_false(Spawner.is_reserved(dfloor, trap.cell), "%s: no reserved cell" % at)
				assert_true(dfloor.occupancy.blocker_at(trap.cell) == null, "%s: under no blocker" % at)
				assert_true(int(from_spawn[dfloor.cell_index(trap.cell)]) >= rules.spawn_steps, "%s: far from the spawn" % at)
				for d: Vector2i in Dir8.ALL8:
					assert_null(dfloor.occupancy.interactable_at(trap.cell + d), "%s: no feature beside" % at)
				if trap.def.effect == TrapDef.Effect.TELEPORT:
					teleports += 1
					var steps := TrapRoll.walk_steps(bare, trap.cell, Rect2i())
					assert_true(dfloor.room_at(trap.pair) > 0, "%s: its pair in a room but the entrance" % at)
					assert_true(int(steps[dfloor.cell_index(trap.pair)]) >= trap.def.pair_steps, "%s: its pair far" % at)
					assert_true(dfloor.is_free(trap.pair) and not dfloor.traps.has_cell(trap.pair), "%s: its pair free" % at)
				else:
					assert_eq(trap.pair, Trap.NO_CELL)
			DungeonAiWorld.teardown(run)
			DungeonAiWorld.teardown(bare_run)
	assert_true(placed >= 2 * floors, "the floors have their traps (%d on %d floors)" % [placed, floors])
	assert_true(full * 10 >= floors * 9, "nearly every floor takes its full count (%d of %d)" % [full, floors])
	assert_true(teleports > 0, "some teleport traps were drawn")


func test_lanes_join_the_entrances_of_a_room() -> void:
	# A 9 x 5 room (x 1..9, y 1..5) with a doorway on its west side (row 3) and one on its east side (row 3): the lane is
	# the shortest walks between them, the middle row and the cells a diagonal step can take, never the far corners.
	var rows: Array[String] = [
		"###########",
		"#.........#",
		"#.........#",
		"...........",
		"#.........#",
		"#.........#",
		"###########",
	]
	var run := DungeonAiWorld.make_run(DungeonAiWorld.floor_from_rows(rows))
	var dfloor := run.current_floor
	dfloor.rooms.assign([Rect2i(0, 0, 1, 1), Rect2i(1, 1, 9, 5)])
	dfloor.spawn = Vector2i(0, 3)
	var rules := _rules()
	var entrances := TrapRoll.entrances_of(dfloor, dfloor.rooms[1])
	assert_eq(entrances.size(), 2, "two entrances")
	var lanes := TrapRoll.lane_cells(dfloor, 1, rules)
	assert_true(lanes.has(Vector2i(5, 3)), "the middle of the straight walk")
	assert_true(lanes.has(Vector2i(5, 1)) and lanes.has(Vector2i(4, 2)), "a walk may take diagonal steps")
	assert_false(lanes.has(Vector2i(1, 3)) or lanes.has(Vector2i(9, 3)), "never a doorway")
	for corner: Vector2i in [Vector2i(1, 1), Vector2i(9, 1), Vector2i(1, 5), Vector2i(9, 5), Vector2i(2, 5)]:
		assert_false(lanes.has(corner), "%s is off every shortest walk" % corner)
	assert_false(lanes.has(Vector2i(2, 3)), "never within four steps of the spawn")
	DungeonAiWorld.teardown(run)


func test_the_draws_are_a_cell_a_kind_and_a_pair_a_trap() -> void:
	var rules := _rules()
	var compared := 0
	for s: int in 8:
		var run := DungeonAiWorld.make_build_run(9300 + s)
		var dfloor := FloorBuilder.build(run, 0)
		var actual := PackedStringArray()
		for trap: Trap in dfloor.traps.all():
			actual.append("%s %s %s" % [trap.def.id, trap.cell, trap.pair])
			var prop := run.registry.get_entity(trap.entity_id)
			dfloor.traps.remove(trap)
			# A build run has no current floor, so the floor's occupancy is left by hand.
			dfloor.occupancy.remove(prop)
			run.factory.despawn(prop, true)
		var rng := run.seeds.floor_stream(SeedService.TRAP, 0)
		var from_spawn := TrapRoll.walk_steps(dfloor, dfloor.spawn, Rect2i())
		var pool: Array[Vector2i] = []
		for i in range(1, dfloor.rooms.size()):
			pool.append_array(TrapRoll.lane_cells(dfloor, i, rules, from_spawn))
		var expected := PackedStringArray()
		var placed: Array[Vector2i] = []
		while expected.size() < TrapRoll.count_for(dfloor, rules) and not pool.is_empty():
			var cell := pool[rng.next_int(0, pool.size())]
			var room := dfloor.room_at(cell)
			var rest: Array[Vector2i] = []
			for c: Vector2i in pool:
				if dfloor.room_at(c) != room:
					rest.append(c)
			pool = rest
			var def := Weighted.pick_entry(rng, rules.kinds) as TrapDef
			var pair := Trap.NO_CELL
			if def.effect == TrapDef.Effect.TELEPORT:
				var pairs: Array[Vector2i] = []
				for c: Vector2i in TrapRoll.pair_cells(dfloor, cell, def.pair_steps):
					if not placed.has(c):
						pairs.append(c)
				if pairs.is_empty():
					continue
				pair = pairs[rng.next_int(0, pairs.size())]
				pool.erase(pair)
			placed.append(cell)
			expected.append("%s %s %s" % [def.id, cell, pair])
		assert_eq(actual, expected, "seed %d: trap:0 draws a cell, a kind and a teleport's pair a trap" % (9300 + s))
		compared += actual.size()
		DungeonAiWorld.teardown(run)
	assert_true(compared >= 16, "the draws were replayed (%d traps)" % compared)


func test_a_floor_without_traps_is_the_floor_with_them_left_out() -> void:
	var trapless := _trapless()
	var compared := 0
	for s: int in 12:
		for f: int in 2:
			var a_run := DungeonAiWorld.make_build_run(9200 + s)
			var b_run := DungeonAiWorld.make_build_run(9200 + s)
			b_run.game = trapless
			var a := FloorBuilder.build(a_run, f)
			var b := FloorBuilder.build(b_run, f)
			var with_traps := _entities_text(a_run, true)
			assert_eq(with_traps, _entities_text(b_run, false), "seed %d floor %d: every other entity, id and loot"
				% [9200 + s, f])
			assert_eq(b.terrain, a.terrain)
			assert_true(b.traps.is_empty(), "no traps without the rules")
			compared += int(_entities_text(a_run, false) != with_traps)
			DungeonAiWorld.teardown(a_run)
			DungeonAiWorld.teardown(b_run)
	assert_true(compared > 0, "some floors had traps")


func test_no_traps_without_rules_or_in_a_bout() -> void:
	var run := DungeonAiWorld.make_build_run(9400)
	run.game = _trapless()
	assert_null(TrapRoll.rules_of(run), "GameConfig.traps null: no traps (FR7)")
	DungeonAiWorld.teardown(run)
	var rules := DB.config.colosseum
	var stored := RunFixture.kit_profile()
	var selection := RunSelection.make_bout(stored.name,
			ColosseumBoard.roll(rules, 20261119, DB.config).bout(Enums.BoutTier.NOVICE), rules)
	selection.bout_paid = {"fee": rules.fee_of(Enums.BoutTier.NOVICE), "pay": 0, "lines": []}
	var bout := RunSession.create(DB.config, selection, stored, [])
	bout.save_sink = FakeSaveSink.new()
	bout.def_resolver = DB.get_def
	bout.start()
	assert_true(bout.is_bout())
	assert_null(TrapRoll.rules_of(bout), "none in a Colosseum bout (FR7)")
	assert_true(bout.current_floor.traps.is_empty(), "the arena has no traps")
	bout.dispose()


func test_the_abyss_s_floors_take_half_rounded_up() -> void:
	var abyss := DB.config.abyss.run_config
	var run := DungeonAiWorld.make_build_run(9500, abyss)
	var dfloor := FloorBuilder.build(run, 0)
	var expected := _rules().count_for(dfloor.biomes[0].traps, dfloor.width * dfloor.height)
	assert_eq(dfloor.width * dfloor.height, 28 * 28, "the Abyss's floors are 28 x 28")
	assert_true(expected <= 2, "half of 2, 3 or 4, rounded up")
	assert_true(dfloor.traps.size() <= expected)
	DungeonAiWorld.teardown(run)


# Every live entity but the traps (when [param skip]): id, template, cell and loot.
static func _entities_text(run: RunSession, skip: bool) -> String:
	var lines := PackedStringArray()
	for e: Entity in DungeonAiWorld.spawned(run):
		if skip and Traps.is_trap(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append(String(stack.def.id))
		lines.append("%d %s %s %s" % [e.id, e.template.id, e.cell, ",".join(loot)])
	return "\n".join(lines)
