extends TestCase
## B4's content and its validator (GDD §3, §4, §6, §10, §17.4, §18.9): the Standard WorldConfig holds the GDD's
## numbers; the three M3a biomes carry §10.4's layouts, shares, mixes, water, ring weights, POI rules and §17.4's
## looks (one per terrain id, 128-px tiles, map colours); the Hunter's Camp and the guarded shrine follow §10.9 and
## §10.7; the chests and the loot pile are neutral props; and ChecksWorld passes them and flags broken copies.


func test_world_content_the_standard_config_holds_the_gdds_numbers() -> void:
	var config := DB.world_config(&"world.standard")
	assert_not_null(config)
	if config == null:
		return
	assert_eq(config.mode, Enums.Mode.STANDARD)
	assert_eq(config.grid_size, Vector2i(96, 96))
	assert_eq(config.coast_radius, 46.0)
	assert_eq(config.coast_noise, 1.5)
	assert_eq(config.ring_bounds, PackedFloat32Array([10, 22, 34]))
	assert_eq(config.level_bands, [Vector2i(1, 2), Vector2i(1, 5), Vector2i(5, 9), Vector2i(9, 13)] as Array[Vector2i])
	assert_eq(config.sectors, PackedInt32Array([1, 3, 4, 4]))
	assert_eq(config.densities, PackedFloat32Array([0.8, 2.0, 2.2, 2.5]))
	assert_eq(config.champion_chances, PackedFloat32Array([0.0, 0.0, 0.04, 0.08]))
	assert_eq(config.traders, PackedInt32Array([1, 1, 1, 1]))
	assert_eq(config.quest_givers, PackedInt32Array([1, 2, 2, 1]))
	assert_eq(config.fountains, PackedInt32Array([1, 2, 2, 3]))
	assert_eq(config.chests, PackedInt32Array([0, 6, 8, 10]))
	assert_eq(config.big_chests, PackedInt32Array([0, 0, 1, 1]))
	assert_eq(config.shrines, PackedInt32Array([0, 0, 3, 3]))
	assert_eq(config.clue_sites, PackedInt32Array([0, 1, 1, 1]))
	assert_eq(config.lair_distance, 38)
	assert_eq(config.region_caps, PackedInt32Array([0, 0, 0, 1, 1, 2, 0, 2, 1, 2, 0, 0]))
	assert_eq(config.r0_min_open, 150)
	assert_eq(config.region_min_open, 200)
	assert_eq(config.exclusive_min_open, 380)
	assert_eq(config.lair_min_walk, 26)
	assert_eq(config.attempts, 5)
	assert_eq(config.hero_level_cap, 15, "GDD §6")
	assert_eq(config.hunt_xp_rate, 1.1, "GDD §6.6; BE phase E1: ×0.8 -> ×1.1, the level curve of §19.12")
	assert_eq(config.boss_level, 15, "GDD §12")
	assert_eq(config.max_turns, 1200, "GDD §3")
	assert_eq(config.stage_length, 200)
	assert_eq(config.warnings, PackedFloat32Array([0.75, 0.9]))
	assert_eq(config.bubble_radius, 24, "GDD §4.10")
	assert_eq(config.region_prefixes.size(), 20, "GDD §10.3's 20 prefixes")
	assert_eq(config.shore_masks.size(), 16)
	assert_not_null(config.sea_look)
	assert_eq(ChecksWorld.check_world(config), PackedStringArray())


func test_world_content_the_biomes_follow_section_ten_four() -> void:
	var rows := {
		&"biome.heartland_meadow": [Enums.ObstacleLayout.SCATTER, 0.06, [45.0, 15.0, 40.0], Vector2i(1, 3), false],
		&"biome.whispering_woods": [Enums.ObstacleLayout.CLUMPS, 0.22, [75.0, 5.0, 20.0], Vector2i(4, 12), false],
		&"biome.necropolis": [Enums.ObstacleLayout.ROWS, 0.12, [15.0, 25.0, 60.0], Vector2i(3, 6), true],
	}
	for id: StringName in rows:
		var biome := DB.get_def(id) as BiomeDef
		assert_not_null(biome, String(id))
		if biome == null:
			continue
		var row: Array = rows[id]
		assert_eq(biome.obstacle_layout, row[0], "%s layout" % id)
		assert_near(biome.obstacle_share, row[1], 0.0001, "%s share" % id)
		assert_eq(Array(biome.obstacle_mix), row[2], "%s mix" % id)
		assert_eq(biome.clump_size, row[3], "%s shape size" % id)
		assert_eq(biome.water_bodies, 1, "%s: one pond, bog or pool" % id)
		assert_eq(biome.is_exclusive(), row[4])
		assert_eq(biome.looks.size(), 5, "%s: one look per terrain id" % id)
		for t in 5:
			assert_eq(biome.looks[t].terrain, t)
			assert_false(biome.looks[t].textures.is_empty(), "%s look %d has art" % [id, t])
		assert_eq(biome.looks[Enums.Terrain.GROUND].textures.size(), 2, "%s: two ground variants" % id)
		assert_not_null(biome.spawn_table, "%s draws from B3's table" % id)
		assert_eq(ChecksWorld.check_biome(biome), PackedStringArray(), String(id))
	var meadow := DB.get_def(&"biome.heartland_meadow") as BiomeDef
	var woods := DB.get_def(&"biome.whispering_woods") as BiomeDef
	var necro := DB.get_def(&"biome.necropolis") as BiomeDef
	assert_eq(meadow.ring_weights, PackedFloat32Array([1, 2, 0, 0, 0]), "R0 always, R1 2")
	assert_eq(woods.ring_weights, PackedFloat32Array([0, 1, 1, 1, 1]), "R1-R3, Expert R4")
	assert_eq(necro.exclusive_boss, &"boss.morvath")
	for kind: int in [Enums.SiteKind.TRADER, Enums.SiteKind.QUEST_GIVER, Enums.SiteKind.FOUNTAIN,
			Enums.SiteKind.BIG_CHEST, Enums.SiteKind.SHRINE, Enums.SiteKind.QUEST_SITE, Enums.SiteKind.CLUE_SITE]:
		assert_false(SitePlanner.biome_allows(necro, kind), "the Necropolis holds no %s" % Enums.SiteKind.keys()[kind])
		assert_true(SitePlanner.biome_allows(woods, kind))
	for kind: int in [Enums.SiteKind.CHEST, Enums.SiteKind.STRUCTURE, Enums.SiteKind.LAIR]:
		assert_true(SitePlanner.biome_allows(necro, kind))
	assert_true(meadow.looks[Enums.Terrain.GROUND].map_color.is_equal_approx(Color("6F8A3E")), "GDD §17.4's map colour")
	assert_true(necro.looks[Enums.Terrain.WATER].map_color.is_equal_approx(Color("24272D")), "the black bog")
	assert_eq(meadow.name_nouns, PackedStringArray(["Meadow", "Fields", "Downs", "Vale"]))
	assert_eq(woods.name_nouns, PackedStringArray(["Woods", "Wood", "Forest", "Thicket"]))


func test_world_content_the_set_pieces_follow_their_layouts() -> void:
	var camp := DB.get_def(&"setpiece.hunters_camp") as SetPieceDef
	var roles := {}
	var terrain := {}
	for cell: SetPieceCell in camp.cells:
		if cell.role != &"":
			roles[cell.role] = cell.offset
		if cell.terrain >= 0:
			terrain[cell.offset] = cell.terrain
			assert_not_null(cell.tile, "the camp's tents and crates have their own look")
	assert_eq(roles, {&"campfire": Vector2i(0, 0), &"hero_start": Vector2i(0, 1), &"trader": Vector2i(-2, -2),
			&"fountain": Vector2i(2, -2), &"quest_giver": Vector2i(-2, 2)}, "GDD §10.9")
	assert_eq(terrain, {Vector2i(-3, -3): Enums.Terrain.ROCK, Vector2i(3, -3): Enums.Terrain.ROCK,
			Vector2i(2, 3): Enums.Terrain.BUSH, Vector2i(3, 3): Enums.Terrain.BUSH})
	var shrine := DB.get_def(&"setpiece.guarded_shrine") as SetPieceDef
	var cells := {}
	for cell: SetPieceCell in shrine.cells:
		cells[cell.offset] = [cell.role, cell.terrain]
	assert_eq(cells, {Vector2i(0, 0): [&"chest", -1], Vector2i(-1, 0): [&"", Enums.Terrain.ROCK],
			Vector2i(1, 0): [&"", Enums.Terrain.ROCK], Vector2i(0, -1): [&"guardian", -1]}, "GDD §10.7's 3 × 2")
	assert_eq(SitePlanner.shrine_footprint(shrine).size(), 20, "the template plus a 1-cell margin")
	for piece: SetPieceDef in [camp, shrine]:
		assert_eq(ChecksWorld.check_set_piece(piece), PackedStringArray())


func test_world_content_chests_and_the_loot_pile_are_neutral_props() -> void:
	for id: StringName in [&"chest.standard", &"chest.big"]:
		var chest := DB.get_def(id) as EntityTemplate
		assert_not_null(chest, String(id))
		assert_eq(chest.interact, Enums.InteractKind.CHEST)
		assert_eq(chest.faction, Enums.Faction.NEUTRAL)
		assert_false(chest.can_move)
		assert_true(chest.blocks_movement)
		assert_not_null(chest.open_texture)
		assert_eq(chest.map_category, Enums.MapCategory.CHESTS)
	var pile := DB.get_def(&"pile.loot") as EntityTemplate
	assert_false(pile.blocks_movement, "piles never block (GDD §9.14)")
	assert_eq(pile.faction, Enums.Faction.NEUTRAL)


func test_world_content_the_validator_flags_broken_copies() -> void:
	var config := (DB.world_config(&"world.standard")).duplicate() as WorldConfig
	config.densities = PackedFloat32Array([1.0])
	config.spacing_same = PackedFloat32Array([1.0])
	config.ring_bounds = PackedFloat32Array([10.0, 5.0, 34.0])
	config.coast_radius = 60.0
	var problems := ChecksWorld.check_world(config)
	assert_true(problems.has("densities holds 1 values for 4 rings"), str(problems))
	assert_true(problems.has("spacing_same and region_caps need one value per site kind (12)"), str(problems))
	assert_true(problems.has("ring_bounds must rise"), str(problems))
	assert_true(problems.has("the coast (61.5) leaves the (96, 96) grid"), str(problems))
	var biome := (DB.get_def(&"biome.necropolis") as BiomeDef).duplicate() as BiomeDef
	biome.looks = biome.looks.slice(0, 3)
	biome.ring_weights = PackedFloat32Array([0, 0, 0, 1])
	biome.obstacle_share = 1.5
	problems = ChecksWorld.check_biome(biome)
	assert_true(problems.has("the biome needs one look per terrain id (5), has 3"), str(problems))
	assert_true(problems.has("an exclusive biome weighs no ring (only its boss's region takes it)"), str(problems))
	assert_true(problems.has("obstacle_share outside 0..1"), str(problems))
	var piece := SetPieceDef.new()
	var cell := SetPieceCell.new()
	cell.role = &"dragon"
	cell.terrain = 9
	piece.cells.append(cell)
	problems = ChecksWorld.check_set_piece(piece)
	assert_true(problems.has("unknown set piece role dragon"), str(problems))
	assert_true(problems.has("set piece terrain 9 is not an Enums.Terrain value"), str(problems))
	# DD's dungeon biomes carry none of BE's fields and are left to DD's rules.
	assert_false(ChecksWorld.is_be_biome(DB.get_def(&"biome.ruins") as BiomeDef))
	assert_true(ChecksWorld.is_be_biome(DB.get_def(&"biome.necropolis") as BiomeDef))
