extends TestCase
## The content update's biomes (roadmap milestone 16, step 7 slice 1; DECISIONS CU30, CU68): every row of biomes.tsv
## is a biome with its tiles, tint, stairs and exit drawings and its word's spawn table; no two biomes share a tile; a
## word's table holds the kinds of the families living in it (the port's first) weighed by the tier shares, and fills
## every window of the lists its rows join; a biome entry waits for its min_floor; shifting walls draw one set a
## floor; the stairs and the exit wear the floor's biome's drawings; the biome never moves the terrain.

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The pools' builder (BIOME_TABLES, the shares, the windows and the rows' appearances).
const Spawns := preload("res://tools/content/tables_spawns.gd")
## The biomes' builder (its list syntax).
const Biomes := preload("res://tools/content/tables_biomes.gd")

var _stage: WorldViewStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func test_every_row_is_a_biome_with_its_tiles_landmarks_and_table() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("biomes.tsv", problems)
	assert_eq(problems.size(), 0, "biomes.tsv reads cleanly: %s" % "; ".join(problems))
	assert_true(rows.size() >= 15, "about fifteen biomes or more (%d)" % rows.size())
	for row: Dictionary in rows:
		var id := StringName(Reader.cell(row, "id"))
		var biome := DB.get_def(id) as BiomeDef
		assert_not_null(biome, "%s is content" % id)
		if biome == null:
			continue
		assert_eq(biome.display_name, Reader.cell(row, "name"), "%s's name" % id)
		assert_false(biome.description.is_empty(), "%s has a description" % id)
		assert_eq(biome.tiles.floor_textures.size(), Biomes.expand(Reader.cell(row, "floor")).size(), "%s's floors" % id)
		assert_eq(biome.tiles.wall_textures.size(), Biomes.expand(Reader.cell(row, "wall")).size(), "%s's walls" % id)
		for texture: Texture2D in biome.tiles.floor_textures + biome.tiles.wall_textures:
			assert_eq(Vector2i(texture.get_width(), texture.get_height()), Vector2i(32, 32), "%s's tiles" % id)
		_assert_landmark(biome.stairs_texture, Reader.cell(row, "stairs"), "%s's stairs" % id)
		_assert_landmark(biome.exit_texture, Reader.cell(row, "exit"), "%s's exit" % id)
		var word := Reader.cell(row, "word")
		assert_eq(biome.spawn_table.resource_path, String(Spawns.BIOME_TABLES[word]), "%s draws its word's table" % id)
		assert_false(biome.spawn_table.enemies.is_empty(), "%s's table has kinds" % id)
		var ruins := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
		assert_eq([biome.spawn_table.min_enemies, biome.spawn_table.max_enemies, biome.spawn_table.chests_per_floor],
			[ruins.min_enemies, ruins.max_enemies, ruins.chests_per_floor], "%s keeps the Ruins' counts" % id)
		assert_eq(biome.spawn_table.chest_template, ruins.chest_template, "%s's chest" % id)
		assert_eq(biome.spawn_table.structures[0].structure, ruins.structures[0].structure, "%s's shrine" % id)


func test_no_two_biomes_share_a_tile() -> void:
	var owner := {}
	for def: Variant in DB.all(&"BiomeDef"):
		var biome := def as BiomeDef
		for texture: Texture2D in biome.tiles.floor_textures + biome.tiles.wall_textures:
			var path := texture.resource_path
			assert_false(owner.has(path) and owner[path] != biome.id, "%s is %s's and %s's" % [path,
				owner.get(path, ""), biome.id])
			owner[path] = biome.id
	assert_true(owner.size() > 600, "the biomes draw hundreds of tiles (%d)" % owner.size())


func test_each_table_holds_its_word_s_families_and_weighs_the_shares() -> void:
	var problems := PackedStringArray()
	var families := {}
	for row: Dictionary in Reader.read("families.tsv", problems):
		var words := PackedStringArray()
		for word: String in Reader.cell(row, "biomes").split(","):
			words.append(word.strip_edges())
		families[Reader.cell(row, "id")] = words
	var rows := {}
	var kinds: Array[EntityTemplate] = []
	for row: Dictionary in Reader.read("enemies.tsv", problems):
		var template := DB.get_def(StringName(Reader.cell(row, "id"))) as EntityTemplate
		kinds.append(template)
		rows[template.id] = true
	var candidates: Array[EntityTemplate] = []
	for template: EntityTemplate in DB.config.library.beasts:
		if not rows.has(template.id):
			candidates.append(template)
	assert_eq(candidates.size(), 24, "the port's kinds lead the bestiary")
	candidates.append_array(kinds)
	for word: String in Spawns.BIOME_TABLES:
		if word in Spawns.PORT_WORDS:
			continue
		var table := load(String(Spawns.BIOME_TABLES[word])) as SpawnTable
		var expected: Array[EntityTemplate] = []
		for template: EntityTemplate in candidates:
			# Roadmap milestone 24 (DECISIONS TB1): a boss-only kind sits in no table.
			if not template.boss_only and word in (families[String(template.kind.family)] as PackedStringArray):
				expected.append(template)
		var listed: Array[EntityTemplate] = []
		for entry: SpawnEntry in table.enemies:
			listed.append(entry.template)
		assert_eq(listed, expected, "%s: its families' kinds, the port's first" % word)
		var counts := Spawns.tier_counts(table.enemies)
		var sums: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for entry: SpawnEntry in table.enemies:
			sums[entry.template.kind.tier - 1] += entry.weight
		for t: int in 6:
			assert_near(sums[t], Spawns.TIER_SHARES[t] if counts[t] > 0 else 0.0, 0.0001,
				"%s: tier %d weighs its share" % [word, t + 1])


func test_no_window_is_empty_where_a_biome_is_drawn() -> void:
	var problems := PackedStringArray()
	var drawn := Spawns.appearances(problems)
	assert_eq(problems.size(), 0)
	var checked := 0
	for word: String in drawn:
		var seen: Dictionary = drawn[word]
		var asked := Spawns.windows_for(DB.config.default_run, DB.config.abyss, bool(seen["dungeon"]),
			int(seen["abyss_from"]))
		# Milestone 22 step 2 (DECISIONS LV7, LV9, CU6 as amended): the dungeon run's caps retired with its bands, so a
		# biome drawn only in dungeon runs is asked for no window: its bands are checked instead (FloorBands.covers,
		# tests/test_levels_ladder.gd).
		if asked.is_empty():
			assert_true(bool(seen["dungeon"]), "%s is drawn somewhere" % word)
			var covered := false
			var table_of := load(String(Spawns.BIOME_TABLES[word])) as SpawnTable
			for band: Vector2i in DB.config.default_run.floor_bands:
				covered = covered or FloorBands.covers(table_of, band)
			assert_true(covered, "%s covers a band of the ladder" % word)
			continue
		var table := load(String(Spawns.BIOME_TABLES[word])) as SpawnTable
		for window: Vector2i in asked:
			var hit := false
			for entry: SpawnEntry in table.enemies:
				var threat := AbyssDepth.threat_of(entry.template)
				hit = hit or (threat >= window.x and threat <= window.y)
			assert_true(hit, "the %s table holds a kind of threat %d to %d" % [word, window.x, window.y])
			checked += 1
	assert_true(checked > 300, "the windows were checked (%d)" % checked)
	var deep := Spawns.windows_for(DB.config.default_run, DB.config.abyss, false, 26)
	assert_eq(deep[0], Vector2i(DB.config.abyss.depth(26).min_threat, DB.config.abyss.depth(26).max_threat),
		"an Abyss entry is asked from its own floor")
	assert_eq(deep[-1].x, 81, "and until the floor stops rising")


func test_the_deep_biomes_are_the_abyss_s_alone_and_start_deep() -> void:
	var problems := PackedStringArray()
	var deep := 0
	for row: Dictionary in Reader.read("biomes.tsv", problems):
		var in_dungeon := not Reader.cell(row, "dungeon").is_empty() or not Reader.cell(row, "rooms").is_empty()
		var in_abyss := not Reader.cell(row, "abyss").is_empty() or not Reader.cell(row, "abyss_rooms").is_empty()
		assert_true(in_dungeon or in_abyss, "%s is drawn somewhere" % Reader.cell(row, "id"))
		var from := Reader.cell(row, "min_floor")
		if not from.is_empty():
			assert_true(in_abyss and int(from) > Spawns.DUNGEON_FLOORS, "%s starts below the dungeon's floors"
				% Reader.cell(row, "id"))
		if not in_dungeon:
			deep += 1
			assert_true(int(from) > Spawns.DUNGEON_FLOORS, "%s, the Abyss's alone, starts deep"
				% Reader.cell(row, "id"))
	assert_true(deep >= 6, "the deep biomes: the Tomb, the Depths, the four Hells, Pandemonium, Zot, the Abyss")


func test_fitting_keeps_the_order_and_the_whole_list_when_every_entry_fits() -> void:
	var a := _entry(&"biome.ruins", 1.0, 0)
	var b := _entry(&"biome.lair", 0.5, 3)
	var c := _entry(&"biome.orc", 0.5, 1)
	var list: Array[BiomeEntry] = [a, b, c]
	var early: Array[BiomeEntry] = [a, c]
	assert_eq(BiomeEntry.fitting(list, 1), early, "floor 1: the lair waits")
	assert_eq(BiomeEntry.fitting(list, 2), early)
	assert_eq(BiomeEntry.fitting(list, 3), list, "from its floor on it joins, in its place")
	var plain: Array[BiomeEntry] = [_entry(&"biome.ruins", 1.0, 0), _entry(&"biome.mire", 0.55, 0)]
	assert_eq(BiomeEntry.fitting(plain, 1), plain, "a list with no min_floor is the whole list")


func test_an_entry_waits_for_its_floor() -> void:
	var config := DB.config.default_run.duplicate() as DungeonRunConfig
	config.floor_count = 4
	var biomes: Array[BiomeEntry] = [_entry(&"biome.ruins", 1.0, 0), _entry(&"biome.lair", 1000.0, 3)]
	config.biomes = biomes
	var rooms: Array[BiomeEntry] = [_entry(&"biome.ossuary", 1.0, 3)]
	config.room_biomes = rooms
	config.room_biome_chance = 1.0
	var ruins := DB.get_def(&"biome.ruins") as BiomeDef
	var lair := DB.get_def(&"biome.lair") as BiomeDef
	var ossuary := DB.get_def(&"biome.ossuary") as BiomeDef
	var rooms_stamped := 0
	for s: int in 6:
		for f: int in 4:
			var run := DungeonAiWorld.make_build_run(7100 + s, config)
			var dfloor := FloorBuilder.build(run, f)
			if f < 2:
				assert_eq(dfloor.biomes[0], ruins, "floor %d: the lair waits for floor 3" % (f + 1))
				assert_false(dfloor.biomes.has(ossuary), "floor %d: the ossuary rooms wait too" % (f + 1))
			else:
				assert_eq(dfloor.biomes[0], lair, "floor %d: the heavy lair is drawn" % (f + 1))
				rooms_stamped += int(dfloor.biomes.has(ossuary))
			DungeonAiWorld.teardown(run)
	assert_true(rooms_stamped > 0, "the ossuary stamps rooms from floor 3")


## DECISIONS CU72: an Abyss descent draws its default biome a stretch: the first five floors on "biome" (as before),
## each later stretch on its own "biome.s<n>"; the floors of a stretch share it.
# Amended (milestone 22 step 6, DECISIONS LV9, LV26): CU72's biome a stretch holds without level rules; with them each
# Abyss floor draws its own among those covering its band, as a daily's floor does (the second half).
func test_an_abyss_descent_draws_a_default_biome_a_stretch() -> void:
	var rules := DB.config.abyss
	var config := rules.run_config
	var changed := 0
	var no_levels := RunFixture.level_free()
	for s: int in 8:
		var picks: Array[BiomeDef] = []
		for f: int in [1, 5, 6, 10, 11, 16]:
			var run := DungeonAiWorld.make_build_run(7300 + s, config)
			run.game = no_levels
			run.selection = RunSelection.make_abyss("Tester", 7300 + s, rules)
			var dfloor := FloorBuilder.build(run, f - 1)
			var expected := Weighted.pick_entry(run.seeds.stretch_biome_stream(rules.stretch_of(f)),
					BiomeEntry.fitting(config.biomes, f)) as BiomeEntry
			assert_eq(dfloor.biomes[0], expected.biome, "seed %d floor %d: its stretch's draw" % [s, f])
			if f == 1:
				var first := Weighted.pick_entry(run.seeds.stream(SeedService.BIOME),
						BiomeEntry.fitting(config.biomes, 1)) as BiomeEntry
				assert_eq(dfloor.biomes[0], first.biome, "the first stretch draws on \"biome\" as before")
			picks.append(dfloor.biomes[0])
			DungeonAiWorld.teardown(run)
		assert_eq(picks[0], picks[1], "seed %d: floors 1 and 5 share the first stretch's biome" % s)
		assert_eq(picks[2], picks[3], "seed %d: floors 6 and 10 share the second's" % s)
		changed += int(picks[2] != picks[0]) + int(picks[4] != picks[2])
	assert_true(changed > 4, "the stretches change biome (%d of 16)" % changed)
	assert_eq(SeedService.stretch_biome_name(1), "biome")
	assert_eq(SeedService.stretch_biome_name(3), "biome.s3")
	# With level rules: floors 1 to 9 draw a biome covering their band (the weekend's ladder); floor 9, a boss floor, is
	# its boss's lair, laid in its theme's biome (DECISIONS BL2, BL3).
	for s: int in 4:
		for f: int in range(1, 10):
			var run := DungeonAiWorld.make_build_run(7400 + s, config)
			run.selection = RunSelection.make_abyss("Tester", 7400 + s, rules)
			var dfloor := FloorBuilder.build(run, f - 1)
			var band := FloorBands.abyss_band(DB.config, f)
			if dfloor.boss != null:
				assert_true(BossLair.is_lair(dfloor), "seed %d floor %d: the boss's lair" % [s, f])
				assert_eq(dfloor.biomes[0], dfloor.boss.theme.biome, "seed %d floor %d: its theme's biome" % [s, f])
			else:
				assert_true(FloorBands.covers(dfloor.biomes[0].spawn_table, band), "seed %d floor %d: %s covers %s"
						% [s, f, dfloor.biomes[0].id, band])
			DungeonAiWorld.teardown(run)


func test_the_biome_never_moves_the_terrain() -> void:
	var plain := DB.config.default_run.duplicate() as DungeonRunConfig
	var one: Array[BiomeEntry] = [_entry(&"biome.ruins", 1.0, 0)]
	plain.biomes = one
	var abyssal := DB.config.default_run.duplicate() as DungeonRunConfig
	var other: Array[BiomeEntry] = [_entry(&"biome.abyss", 1.0, 0)]
	abyssal.biomes = other
	var rooms: Array[BiomeEntry] = [_entry(&"biome.crypt", 1.0, 0), _entry(&"biome.hive", 1.0, 0)]
	abyssal.room_biomes = rooms
	for s: int in 4:
		for f: int in 2:
			var a_run := DungeonAiWorld.make_build_run(7200 + s, plain)
			var b_run := DungeonAiWorld.make_build_run(7200 + s, abyssal)
			var a := FloorBuilder.build(a_run, f)
			var b := FloorBuilder.build(b_run, f)
			assert_eq(b.terrain, a.terrain, "seed %d floor %d: the cells" % [s, f])
			assert_eq(b.rooms, a.rooms, "the rooms")
			assert_eq([b.spawn, b.exit, b.stairs], [a.spawn, a.exit, a.stairs], "the spawn, exit and stairs")
			DungeonAiWorld.teardown(a_run)
			DungeonAiWorld.teardown(b_run)


## DECISIONS CU71: a biome that mixes two tile families gives its main family 80 % of the cells; a list of one
## family draws exactly as before (TerrainView.variant_index).
func test_a_mixed_biome_s_main_family_takes_most_cells() -> void:
	var mains := {&"biome.vaults": [4, 4], &"biome.tomb": [4, 4], &"biome.grove": [3, 0],
		&"biome.labyrinth": [4, 6], &"biome.volcano": [7, 7]}
	for biome: BiomeDef in DB.all(&"BiomeDef"):
		var expected: Array = mains.get(biome.id, [0, 0])
		assert_eq([biome.tiles.floor_main, biome.tiles.wall_main], expected, "%s's main families" % biome.id)
	for main: int in [1, 3, 4, 7]:
		var counts: Array[int] = []
		counts.resize(14)
		counts.fill(0)
		for y in 40:
			for x in 40:
				var c := Vector2i(x, y)
				var v := TerrainView.family_variant_index(c, 14, main)
				assert_true(v >= 0 and v < 14, "in range")
				counts[v] += 1
		var in_main := 0
		for i in main:
			in_main += counts[i]
		assert_true(in_main > 1600 * 0.74 and in_main < 1600 * 0.86, "main family %d: %d of 1600" % [main, in_main])
		for i in range(main, 14):
			assert_true(counts[i] > 0, "the other family's variant %d shows (main %d)" % [i, main])
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-3, 4), Vector2i(13, 21)]:
		for size: int in [1, 4, 8, 12]:
			assert_eq(TerrainView.family_variant_index(c, size, 0), TerrainView.variant_index(c, size), "one family")
			assert_eq(TerrainView.family_variant_index(c, size, size), TerrainView.variant_index(c, size))
	var vaults := (DB.get_def(&"biome.vaults") as BiomeDef).tiles
	var view := TerrainView.new()
	var rows: Array[String] = []
	for y in 30:
		rows.append("#" + ".".repeat(28) + "#" if y > 0 and y < 29 else "#".repeat(30))
	var dfloor := DungeonFloor.from_text(rows, 0)
	dfloor.biomes.clear()
	dfloor.biomes.append(DB.get_def(&"biome.vaults") as BiomeDef)
	view.build(dfloor)
	var grey := 0
	var floors := 0
	for y in 30:
		for x in 30:
			var c := Vector2i(x, y)
			if not dfloor.is_walkable(c):
				continue
			floors += 1
			var index := TerrainView.family_variant_index(c, vaults.floor_textures.size(), vaults.floor_main)
			if index < vaults.floor_main:
				grey += 1
	assert_true(grey > floors * 0.74, "the Vaults' grey slabs take most of the floor (%d of %d)" % [grey, floors])
	for texture: Texture2D in vaults.floor_textures.slice(0, vaults.floor_main):
		assert_true(view.drawn_textures().has(texture), "every main variant is drawn")
	view.free()


## DECISIONS CU75: a biome's marks (sigils, a torch, a banner, glowing mould) lie over about 5 % of its floor (wall)
## cells, over their tiles, never in their place; a biome without marks draws none.
func test_marks_lie_over_a_few_cells() -> void:
	var marked := {&"biome.orc": [0, 1], &"biome.elf": [1, 1], &"biome.temple": [1, 0], &"biome.vaults": [1, 0],
		&"biome.pandemonium": [2, 0], &"biome.swamp": [4, 0]}
	for biome: BiomeDef in DB.all(&"BiomeDef"):
		var expected: Array = marked.get(biome.id, [0, 0])
		assert_eq([biome.tiles.floor_marks.size(), biome.tiles.wall_marks.size()], expected, "%s's marks" % biome.id)
	assert_eq(TerrainView.mark_index(Vector2i(3, 3), 0), -1, "no marks, no mark")
	var hits := 0
	for y in 40:
		for x in 40:
			var mark := TerrainView.mark_index(Vector2i(x, y), 2)
			assert_true(mark >= -1 and mark < 2, "in range")
			hits += int(mark >= 0)
	assert_true(hits > 1600 * 0.03 and hits < 1600 * 0.07, "about 5 %% of the cells: %d of 1600" % hits)
	var pandemonium := DB.get_def(&"biome.pandemonium") as BiomeDef
	var view := TerrainView.new()
	var rows: Array[String] = []
	for y in 30:
		rows.append("#" + ".".repeat(28) + "#" if y > 0 and y < 29 else "#".repeat(30))
	var dfloor := DungeonFloor.from_text(rows, 0)
	dfloor.biomes.clear()
	dfloor.biomes.append(pandemonium)
	view.build(dfloor)
	assert_eq(view.cell_count(), 900, "every cell keeps its tile under a mark")
	var marks := view.drawn_marks()
	var total := 0
	for texture: Texture2D in marks:
		assert_true(pandemonium.tiles.floor_marks.has(texture), "only the biome's floor marks")
		total += int(marks[texture])
	assert_true(total > 0 and total < 28 * 28 * 0.1, "a few sigils on the floor: %d" % total)
	for texture: Texture2D in view.drawn_textures():
		assert_false(pandemonium.tiles.floor_marks.has(texture), "a mark is never a tile")
	view.free()


func test_shifting_walls_take_one_set_a_floor() -> void:
	var abyss := (DB.get_def(&"biome.abyss") as BiomeDef).tiles
	assert_eq(abyss.wall_set_size, 8)
	assert_eq(abyss.wall_textures.size(), 120, "fifteen colours of eight walls")
	assert_eq(abyss.walls_for(0), abyss.wall_textures.slice(0, 8), "floor 1: the first set")
	assert_eq(abyss.walls_for(1), abyss.wall_textures.slice(8, 16), "floor 2: the next colour")
	assert_eq(abyss.walls_for(15), abyss.walls_for(0), "the colours come round again")
	var zot := (DB.get_def(&"biome.zot") as BiomeDef).tiles
	var colours := {}
	for f: int in zot.wall_textures.size():
		assert_eq(zot.walls_for(f).size(), 1, "Zot: one crystal a floor")
		colours[zot.walls_for(f)[0]] = true
	assert_eq(colours.size(), zot.wall_textures.size(), "every crystal colour in turn")
	var lair := (DB.get_def(&"biome.lair") as BiomeDef).tiles
	assert_eq(lair.walls_for(3), lair.wall_textures, "walls without sets are the whole list")
	var view := TerrainView.new()
	var rows: Array[String] = ["#####", "#...#", "#####"]
	for f: int in 2:
		var dfloor := DungeonFloor.from_text(rows, f)
		dfloor.biomes.clear()
		dfloor.biomes.append(DB.get_def(&"biome.abyss") as BiomeDef)
		view.build(dfloor)
		for texture: Texture2D in view.drawn_textures():
			assert_true(abyss.floor_textures.has(texture) or abyss.walls_for(f).has(texture),
				"floor %d draws its own set's walls" % (f + 1))
	view.free()


func test_the_stairs_and_the_exit_wear_the_biome_s_drawings() -> void:
	var fixture := RunFixture.make()
	var dfloor := fixture.open_arena(12, 9, Vector2i(5, 4))
	var lair := DB.get_def(&"biome.lair") as BiomeDef
	dfloor.biomes.clear()
	dfloor.biomes.append(lair)
	var stairs := fixture.spawn(&"prop.stairs", Vector2i(8, 4))
	var door := fixture.spawn(&"prop.exit", Vector2i(2, 4))
	var chest := fixture.spawn(&"prop.chest", Vector2i(2, 2))
	assert_eq(DungeonView.biome_look(stairs, dfloor), lair.stairs_texture)
	assert_eq(DungeonView.biome_look(door, dfloor), lair.exit_texture)
	assert_null(DungeonView.biome_look(chest, dfloor), "a chest keeps its own drawing")
	_stage = WorldViewStage.make(tree, fixture)
	assert_eq(_stage.world.view_of(stairs.id).shown_texture(), lair.stairs_texture, "the Lair's way down")
	assert_eq(_stage.world.view_of(door.id).shown_texture(), lair.exit_texture, "the Lair's way out")
	assert_eq(_stage.world.view_of(chest.id).shown_texture(), chest.template.texture)
	var ruins := DB.get_def(&"biome.ruins") as BiomeDef
	dfloor.biomes[0] = ruins
	assert_null(DungeonView.biome_look(stairs, dfloor), "the Ruins keep the templates' drawings")


static func _entry(biome_id: StringName, weight: float, min_floor: int) -> BiomeEntry:
	var entry := BiomeEntry.new()
	entry.biome = DB.get_def(biome_id) as BiomeDef
	entry.weight = weight
	entry.min_floor = min_floor
	return entry


func _assert_landmark(texture: Texture2D, rel: String, what: String) -> void:
	if rel.is_empty():
		assert_null(texture, "%s: the template's" % what)
	else:
		assert_eq(texture.resource_path if texture != null else "", "res://assets/dcss/" + rel, what)
