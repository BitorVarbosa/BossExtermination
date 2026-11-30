extends TestCase
## The tables that draw on the content update's kinds (roadmap milestone 16, step 6 slice 3; DECISIONS CU5 to CU7,
## CU10, CU12, CU17, CU67): every kind of enemies.tsv sits in the spawn table of each of its family's biomes, after the
## port's entries and in table order; every entry weighs its tier's share over its tier's kinds (T1 35, T2 45, T3 13,
## T4 5, T5 1.5, T6 0.5); no cap's window is empty; a dungeon floor spawns nothing above its cap; the champion rules
## list every named form (BE phase A2 removed the floors' champion rooms, the Abyss's floor, the Colosseum's pools
## and the bestiary).

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The pools' builder (its tables, shares and windows).
const Spawns := preload("res://tools/content/tables_spawns.gd")
## The port's entries of each of the port's biomes' tables, which stay first in their order (CU17); step 7's
## tables are tests/test_biomes.gd's.
const PORT_ENTRIES := {"ruins": 24, "catacombs": 8, "mire": 8}


func test_every_kind_sits_in_the_tables_of_its_family_s_biomes() -> void:
	var problems := PackedStringArray()
	var families := {}
	for row: Dictionary in Reader.read("families.tsv", problems):
		var words := PackedStringArray()
		for word: String in Reader.cell(row, "biomes").split(","):
			words.append(word.strip_edges())
		families[Reader.cell(row, "id")] = words
	var kinds: Array[EntityTemplate] = []
	for row: Dictionary in Reader.read("enemies.tsv", problems):
		kinds.append(DB.get_def(StringName(Reader.cell(row, "id"))) as EntityTemplate)
	var generated := _generated_ids(kinds)
	for biome: String in Spawns.PORT_WORDS:
		var table := load(String(Spawns.BIOME_TABLES[biome])) as SpawnTable
		var listed: Array[EntityTemplate] = []
		for entry: SpawnEntry in table.enemies:
			listed.append(entry.template)
		var port := int(PORT_ENTRIES[biome])
		for i: int in port:
			assert_false(generated.has(String(listed[i].id)), "%s's first %d entries are the port's" % [biome, port])
		var expected: Array[EntityTemplate] = []
		for template: EntityTemplate in kinds:
			# Roadmap milestone 24 (DECISIONS TB1): a boss-only kind sits in no table.
			if not template.boss_only and biome in (families[String(template.kind.family)] as PackedStringArray):
				expected.append(template)
		assert_eq(listed.slice(port), expected, "%s: its families' kinds after the port's, in table order" % biome)


func test_every_entry_weighs_its_tier_s_share() -> void:
	for biome: String in Spawns.PORT_WORDS:
		var table := load(String(Spawns.BIOME_TABLES[biome])) as SpawnTable
		var counts := Spawns.tier_counts(table.enemies)
		var sums: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for entry: SpawnEntry in table.enemies:
			var tier := entry.template.kind.tier
			assert_true(tier >= 1 and tier <= 6, "%s's %s has a tier" % [biome, entry.template.id])
			sums[tier - 1] += entry.weight
		for t: int in 6:
			assert_true(counts[t] > 0, "the %s table holds tier %d" % [biome, t + 1])
			assert_near(sums[t], Spawns.TIER_SHARES[t], 0.0001, "%s: tier %d weighs its share" % [biome, t + 1])


func test_no_window_of_the_caps_is_empty() -> void:
	var dungeon := DB.config.default_run
	# Milestone 22 step 2 (DECISIONS LV7, CU5 as amended): the dungeon run's caps retired with its bands (-1: none);
	# its bands are checked by tests/test_levels_ladder.gd.
	assert_eq(dungeon.threat_cap(1), -1, "no cap on the ladder")
	assert_eq(dungeon.threat_cap(4), -1)
	assert_eq(Spawns.windows(dungeon), [] as Array[Vector2i], "the dungeon asks no window")


func test_a_dungeon_floor_spawns_only_the_kinds_of_its_band() -> void:
	# Milestone 22 step 2 (DECISIONS LV7, CU5 as amended): the band replaces the cap: every enemy's range meets its
	# floor's band (but the shrine's guardian's, LV3).
	var seen := 0
	for s: int in 12:
		for f: int in 2:
			var run := DungeonAiWorld.make_build_run(5100 + s)
			var dfloor := FloorBuilder.build(run, f)
			var band := run.band(f)
			for e: Entity in DungeonAiWorld.spawned(run):
				if e.brain == null or e.template == null or e.faction != Enums.Faction.MONSTER:
					continue
				seen += 1
				# Milestone 22, after step 7 (the user's choice, LV3 amended): the guardian stands at its band's top, so
				# it is read by its kind, rank and level, not by a level above the band (its range need not meet it).
				var levels := DB.config.levels
				if e.template == levels.guardian_for(band) and e.rank == Enums.Rank.STRONG \
						and e.level == band.y + levels.guardian_offset:
					continue
				assert_true(e.level <= band.y, "%s above the band: only the guardian stood there" % e.template.id)
				assert_true(Levels.fits(e.template, band), "%s (%d to %d) on floor %d meets %s" % [e.template.id,
					e.template.level_min, e.template.level_max, f + 1, band])
			assert_not_null(dfloor)
			DungeonAiWorld.teardown(run)
	assert_true(seen > 50, "the floors had enemies (%d)" % seen)


func test_the_bestiary_and_the_champions_list_everything() -> void:
	var problems := PackedStringArray()
	var named := Reader.read("named.tsv", problems)
	assert_eq(DB.config.champions.named.size(), named.size())


static func _generated_ids(kinds: Array[EntityTemplate]) -> Dictionary:
	var out := {}
	for template: EntityTemplate in kinds:
		out[String(template.id)] = true
	return out
