extends RefCounted
## Phase 5 of the content generator: everything around the bestiary, i.e. the player and prop templates, the guarded
## shrine, the generator, the three biomes with their tiles and spawn tables, the run config, the progression and
## rules resources, the bodies, the starting loadout and the root GameConfig (content spec §4.15-4.25,
## prefabs_assets spec §4.4.6-4.4.11).
##
## Decisions applied: a distinct stash chest and a hoard chest that rolls two loot items on the final floor
## (DECISIONS G24, G30); chest loot pools taken from the catalog (Unity: all 33 items in catalog order; the hoard:
## its Uncommon and better items); several DCSS variants per biome tile (P5); the offline daily multiplier lowered
## to 1 (S6); the three Unity bodies with their intended sprites plus seven more DCSS bases (C2); explicit
## references instead of Unity's builder fallbacks (README K9). The shrine keeps Unity's numeric offsets (T2: no y
## flip), so its guard now stands just north of the chest on screen.
##
## Prop names are the words UI_DESIGN uses for them everywhere (5.6.7, 8.5: "Item pile", "Stairs down", "Exit door",
## "Stash chest", "Hoard chest"), because tooltips and the log print the entity's display name. Descriptions hold no
## digit: counts such as the floors or the stash capacity are data, and the UI prints them from the data.

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## One-line constructors of effects, facets and entries.
const F := preload("res://tools/content/content_factory.gd")
## The bestiary phase (its BESTIARY_ORDER drives the Ruins table).
const Bestiary := preload("res://tools/content/content_bestiary.gd")

## Base XP of opening a loot chest (Unity Chest._xpReward).
const CHEST_XP := 10
## Base XP of opening the hoard chest: two chests' worth, as it holds two items.
const HOARD_XP := 20
## Chance per non-entrance room to roll the shrine (Unity _structureChancePerRoom).
const STRUCTURE_CHANCE := 0.25


## Builds and saves the phase's resources into [param ctx].
static func build(ctx: Ctx) -> void:
	_player(ctx)
	_props(ctx)
	_shrine(ctx)
	_biomes(ctx)
	_run_config(ctx)
	_progression(ctx)
	_bodies(ctx)
	_loadout(ctx)
	_game_config(ctx)


static func _kind(ctx: Ctx, id: StringName, name: String, tag: StringName, portrait_rel: String, corpse: bool,
		description: String) -> EntityKindDef:
	var kind := EntityKindDef.new()
	kind.id = id
	kind.display_name = name
	kind.kind_tag = tag
	kind.portrait = ctx.tex(portrait_rel)
	kind.leaves_corpse = corpse
	kind.description = description
	ctx.save_def(kind, "entities")
	return kind


static func _player(ctx: Ctx) -> void:
	var kind := _kind(ctx, &"kind.player", "Adventurer", &"player", "player/base/human_male.png", true,
		"A delver of the daily dungeon.")
	var player := EntityTemplate.new()
	player.id = &"player.default"
	player.display_name = "Adventurer"
	# Player-facing like every template's text (tooltips may show it): the kind's description, as for props.
	player.description = kind.description
	player.kind = kind
	player.texture = ctx.tex("player/base/human_male.png")
	player.faction = Enums.Faction.PLAYER
	player.blocks_movement = true
	player.can_move = true
	player.pushable = true
	player.stat_block = _player_stats(ctx)
	player.basic_skill = ctx.skill(&"skill.fists")
	ctx.save_def(player, "entities")


static func _player_stats(ctx: Ctx) -> StatBlockDef:
	var block := StatBlockDef.new()
	block.id = &"statblock.player"
	block.display_name = "Adventurer"
	block.max_health_stat = ctx.stat(&"stat.maxhp")
	block.max_mana_stat = ctx.stat(&"stat.maxmana")
	block.stats.assign([
		F.stat_entry(ctx.stat(&"stat.str"), 6.0), F.stat_entry(ctx.stat(&"stat.dex"), 6.0),
		F.stat_entry(ctx.stat(&"stat.int"), 6.0), F.stat_entry(ctx.stat(&"stat.maxhp"), 30.0),
		F.stat_entry(ctx.stat(&"stat.maxmana"), 20.0), F.stat_entry(ctx.stat(&"stat.attack"), 4.0),
	])
	ctx.save_def(block, "stats")
	return block


# A neutral, immobile prop (G16, G17).
static func _prop(ctx: Ctx, id: StringName, name: String, kind: EntityKindDef, texture_rel: String, blocks: bool,
		interact: Enums.InteractKind) -> EntityTemplate:
	var prop := EntityTemplate.new()
	prop.id = id
	prop.display_name = name
	prop.description = kind.description
	prop.kind = kind
	prop.texture = ctx.tex(texture_rel)
	prop.faction = Enums.Faction.NEUTRAL
	prop.blocks_movement = blocks
	prop.can_move = false
	prop.pushable = false
	prop.interact = interact
	return prop


static func _props(ctx: Ctx) -> void:
	var chest := _prop(ctx, &"prop.chest", "Chest", _kind(ctx, &"kind.chest", "Chest", &"prop",
		"dungeon/chest_2_closed.png", false, "A sturdy wooden chest. Open it to claim what lies inside."),
		"dungeon/chest_2_closed.png", true, Enums.InteractKind.CHEST)
	chest.open_texture = ctx.tex("dungeon/chest_2_open.png")
	chest.loot_pool.assign(ctx.catalog)
	chest.loot_rolls = 1
	chest.interact_xp = CHEST_XP
	ctx.save_def(chest, "entities")

	var hoard := _prop(ctx, &"prop.hoard", "Hoard chest", _kind(ctx, &"kind.hoard", "Hoard chest", &"prop",
		"dungeon/chest.png", false, "The dungeon's hoard: a gilded chest holding its finest spoils."),
		"dungeon/chest.png", true, Enums.InteractKind.CHEST)
	var hoard_pool: Array[ItemDef] = []
	for item_def: ItemDef in ctx.catalog:
		if item_def.rarity >= Enums.Rarity.UNCOMMON:
			hoard_pool.append(item_def)
	hoard.loot_pool = hoard_pool
	hoard.loot_rolls = 2
	hoard.interact_xp = HOARD_XP
	ctx.save_def(hoard, "entities")

	# DECISIONS G24 and S3: bumping the chest opens the stash, and its changes are saved only by a first-visit leave.
	ctx.save_def(_prop(ctx, &"prop.stash", "Stash chest", _kind(ctx, &"kind.stash", "Stash chest", &"prop",
		"dungeon/large_box.png", false, "Your stash, shared by all your characters. Bump it to open it; its "
		+ "changes are kept only when you leave by the exit door on a first visit."),
		"dungeon/large_box.png", true, Enums.InteractKind.STASH), "entities")

	var pillar := _prop(ctx, &"prop.pillar", "Pillar", _kind(ctx, &"kind.pillar", "Pillar", &"prop",
		"dungeon/statues/crumbled_column.png", false, "A crumbling stone column. It blocks the way and the view."),
		"dungeon/statues/crumbled_column.png", true, Enums.InteractKind.NONE)
	pillar.blocks_sight = true
	ctx.save_def(pillar, "entities")

	ctx.save_def(_prop(ctx, &"prop.stairs", "Stairs down", _kind(ctx, &"kind.stairs", "Stairs down", &"prop",
		"dungeon/gateways/stone_stairs_down.png", false, "Stairs leading deeper into the dungeon."),
		"dungeon/gateways/stone_stairs_down.png", false, Enums.InteractKind.STAIRS_DOWN), "entities")
	ctx.save_def(_prop(ctx, &"prop.exit", "Exit door", _kind(ctx, &"kind.exit", "Exit door", &"prop",
		"dungeon/gateways/exit.png", false, "The way back to the surface. Leaving ends the run; on a first visit "
		+ "it saves your progress."), "dungeon/gateways/exit.png", false, Enums.InteractKind.EXIT), "entities")
	ctx.save_def(_prop(ctx, &"prop.pile", "Item pile", _kind(ctx, &"kind.pile", "Item pile", &"prop",
		"misc/unseen_item_old.png", false, "Things lying on the floor. Step onto them to pick them up."),
		"misc/unseen_item_old.png", false, Enums.InteractKind.NONE), "entities")


# Unity's Structure_GuardedShrine, child order = spawn order (content spec §4.20).
static func _shrine(ctx: Ctx) -> void:
	var shrine := StructureDef.new()
	shrine.id = &"structure.shrine"
	shrine.display_name = "Guarded Shrine"
	shrine.description = "A chest between two pillars, watched over by an ogre."
	var chest := ctx.template(&"prop.chest")
	var pillar := ctx.template(&"prop.pillar")
	shrine.cells.assign([
		F.structure_cell(Vector2i(0, 0), chest),
		F.structure_cell(Vector2i(-1, 0), pillar),
		F.structure_cell(Vector2i(1, 0), pillar),
		F.structure_cell(Vector2i(0, -1), ctx.template(&"enemy.ogre2")),
	])
	ctx.save_def(shrine, "dungeon")


static func _biomes(ctx: Ctx) -> void:
	ctx.save_extra(GeneratorConfig.new(), "generator", "dungeon/generator_bsp.tres")

	# Ruins: every bestiary enemy, weighted by its XP (content spec §3.5, §4.19).
	var ruins_entries: Array = []
	for short_id: StringName in Bestiary.BESTIARY_ORDER:
		var enemy := ctx.template(StringName("enemy.%s" % short_id))
		var weight := 1.0
		if enemy.xp_reward >= 40:
			weight = 0.12
		elif enemy.xp_reward >= 18:
			weight = 0.4
		ruins_entries.append(F.spawn_entry(enemy, weight))
	var ruins_table := _table(ctx, "spawns.ruins", "dungeon/spawns_ruins.tres", ruins_entries)
	var crypt_table := _table(ctx, "spawns.catacombs", "dungeon/spawns_catacombs.tres", _weighted(ctx, [
		[&"corpse", 1.0], [&"ghoul", 1.0], [&"wraith", 0.7], [&"bat", 0.6], [&"rat2", 0.5], [&"necro", 0.35],
		[&"cacodemon", 0.3], [&"lich", 0.12],
	]))
	var mire_table := _table(ctx, "spawns.mire", "dungeon/spawns_mire.tres", _weighted(ctx, [
		[&"rat2", 1.0], [&"bat", 0.9], [&"adder", 0.8], [&"ooze", 0.8], [&"mushroom", 0.7], [&"gnoll", 0.6],
		[&"oklob", 0.4], [&"trollzerk", 0.3],
	]))

	var ruins_tiles := _tiles(ctx, "tiles.ruins", "dungeon/tiles_ruins.tres",
		_numbered("dungeon/floor/black_cobalt_%d.png", 1, 8), _numbered("dungeon/wall/cobalt_stone_%d.png", 1, 12))
	var crypt_tiles := _tiles(ctx, "tiles.catacombs", "dungeon/tiles_catacombs.tres",
		_numbered("dungeon/floor/grey_dirt_%d_new.png", 0, 7), _numbered("dungeon/wall/brick_brown_%d.png", 0, 7))
	var mire_tiles := _tiles(ctx, "tiles.mire", "dungeon/tiles_mire.tres",
		_numbered("dungeon/floor/bog_green_%d_new.png", 0, 3),
		_numbered("dungeon/wall/brick_brown-vines_%d.png", 1, 4))

	_biome(ctx, &"biome.ruins", "Stone Ruins",
		"Crumbling halls of cobalt stone, home to every kind of dungeon dweller.", ruins_tiles, ruins_table,
		Color(1.0, 1.0, 1.0))
	_biome(ctx, &"biome.catacombs", "Catacombs", "Dusty burial vaults where the dead do not rest.",
		crypt_tiles, crypt_table, Color(0.72, 0.76, 0.88))
	_biome(ctx, &"biome.mire", "Sunken Mire", "Flooded, vine-choked caves crawling with beasts and fungi.",
		mire_tiles, mire_table, Color(0.72, 0.86, 0.66))


# Spawn entries from [short id, weight] pairs, in list order (the order is part of the data).
static func _weighted(ctx: Ctx, picks: Array) -> Array:
	var entries: Array = []
	for pick: Array in picks:
		entries.append(F.spawn_entry(ctx.template(StringName("enemy.%s" % pick[0])), float(pick[1])))
	return entries


static func _table(ctx: Ctx, key: String, rel_path: String, entries: Array) -> SpawnTable:
	var table := SpawnTable.new()
	table.enemies.assign(entries)
	table.min_enemies = 4
	table.max_enemies = 8
	table.chest_template = ctx.template(&"prop.chest")
	table.chests_per_floor = 1
	table.structures.assign([F.structure_entry(ctx.get_def(&"structure.shrine") as StructureDef, 1.0)])
	table.structure_chance_per_room = STRUCTURE_CHANCE
	ctx.save_extra(table, key, rel_path)
	return table


static func _numbered(pattern: String, first: int, last: int) -> PackedStringArray:
	var paths: PackedStringArray = []
	for i: int in range(first, last + 1):
		paths.append(pattern % i)
	return paths


static func _tiles(ctx: Ctx, key: String, rel_path: String, floors: PackedStringArray,
		walls: PackedStringArray) -> BiomeTiles:
	var tiles := BiomeTiles.new()
	for rel: String in floors:
		tiles.floor_textures.append(ctx.tex(rel))
	for rel: String in walls:
		tiles.wall_textures.append(ctx.tex(rel))
	ctx.save_extra(tiles, key, rel_path)
	return tiles


static func _biome(ctx: Ctx, id: StringName, name: String, description: String, tiles: BiomeTiles,
		table: SpawnTable, tint: Color) -> void:
	var biome := BiomeDef.new()
	biome.id = id
	biome.display_name = name
	biome.description = description
	biome.tiles = tiles
	biome.spawn_table = table
	biome.ambient_tint = tint
	ctx.save_def(biome, "dungeon")


static func _run_config(ctx: Ctx) -> void:
	var ruins := ctx.get_def(&"biome.ruins") as BiomeDef
	var crypt := ctx.get_def(&"biome.catacombs") as BiomeDef
	var mire := ctx.get_def(&"biome.mire") as BiomeDef
	var run := DungeonRunConfig.new()
	run.id = &"dungeon.basicruins"
	run.display_name = "Basic Ruins"
	run.description = "Ruined halls broken by pockets of catacomb and mire."
	run.icon = ctx.tex("dungeon/gateways/entrance.png")
	run.generator = ctx.extra("generator") as GeneratorConfig
	run.wall_terrain = ctx.get_def(&"terrain.wall") as TerrainDef
	run.floor_terrain = ctx.get_def(&"terrain.floor") as TerrainDef
	run.biomes.assign([F.biome_entry(ruins, 1.0), F.biome_entry(crypt, 0.55), F.biome_entry(mire, 0.55)])
	run.room_biome_chance = 0.3
	run.room_biomes.assign([F.biome_entry(crypt, 1.0), F.biome_entry(mire, 1.0)])
	run.floor_count = 2
	run.stairs_template = ctx.template(&"prop.stairs")
	run.exit_template = ctx.template(&"prop.exit")
	run.stash_template = ctx.template(&"prop.stash")
	run.hoard_template = ctx.template(&"prop.hoard")
	run.pile_template = ctx.template(&"prop.pile")
	ctx.save_def(run, "config")


static func _progression(ctx: Ctx) -> void:
	var curve := LevelCurve.new()
	curve.max_level = 99
	curve.base_xp = 100
	curve.growth = 1.15
	ctx.save_extra(curve, "curve", "config/curve.tres")
	var progression := ProgressionConfig.new()
	progression.level_curve = curve
	progression.online_daily_multiplier = 10.0
	progression.offline_daily_multiplier = 1.0
	progression.random_multiplier = 1.0
	progression.leave_xp = 50
	progression.descend_xp = 15
	progression.skill_points_per_level = 1
	ctx.save_extra(progression, "progression", "config/progression.tres")
	# DECISIONS G7 and G9 name this file: data/config/combat_rules.tres.
	ctx.save_extra(GameRules.new(), "rules", "config/combat_rules.tres")
	ctx.save_extra(InventoryLimits.new(), "limits", "config/limits.tres")
	ctx.save_extra(RarityPalette.new(), "rarity", "config/rarity.tres")


# The three Unity body ids with their intended sprites (README K2), then seven more DCSS bases (DECISIONS C2).
static func _bodies(ctx: Ctx) -> void:
	_body(ctx, &"body.human_m", "Human (male)", "player/base/human_male.png")
	_body(ctx, &"body.human_f", "Human (female)", "player/base/human_female.png")
	_body(ctx, &"body.elf", "Deep Elf (male)", "player/base/deep_elf_male.png")
	_body(ctx, &"body.elf_f", "Deep Elf (female)", "player/base/deep_elf_female.png")
	_body(ctx, &"body.dwarf_m", "Dwarf (male)", "player/base/dwarf_male.png")
	_body(ctx, &"body.dwarf_f", "Dwarf (female)", "player/base/dwarf_female.png")
	_body(ctx, &"body.orc_m", "Orc (male)", "player/base/orc_male.png")
	_body(ctx, &"body.orc_f", "Orc (female)", "player/base/orc_female.png")
	_body(ctx, &"body.halfling_m", "Halfling (male)", "player/base/halfling_male.png")
	_body(ctx, &"body.halfling_f", "Halfling (female)", "player/base/halfling_female.png")


static func _body(ctx: Ctx, id: StringName, name: String, texture_rel: String) -> void:
	var body := BodyDef.new()
	body.id = id
	body.display_name = name
	body.texture = ctx.tex(texture_rel)
	ctx.save_def(body, "bodies")


static func _loadout(ctx: Ctx) -> void:
	var loadout := PlayerLoadout.new()
	loadout.id = &"loadout.default"
	loadout.display_name = "Starting Kit"
	loadout.description = "What every new character starts with."
	loadout.player_template = ctx.template(&"player.default")
	loadout.base_stats = ctx.get_def(&"statblock.player") as StatBlockDef
	var kit: Array = []
	for id: StringName in [&"item.sword", &"item.firestaff", &"item.healthpotion", &"item.gold",
			&"item.scrollfireball", &"item.wandfireball", &"item.bookheal", &"item.armor", &"item.respec"]:
		kit.append(ctx.item(id))
	loadout.starting_items.assign(kit)
	loadout.starting_skills.assign([ctx.skill(&"skill.guard")])
	loadout.default_basic = ctx.skill(&"skill.fists")
	ctx.save_def(loadout, "config")


static func _game_config(ctx: Ctx) -> void:
	var game := GameConfig.new()
	game.loadout = ctx.get_def(&"loadout.default") as PlayerLoadout
	game.progression = ctx.extra("progression") as ProgressionConfig
	game.rules = ctx.extra("rules") as GameRules
	game.limits = ctx.extra("limits") as InventoryLimits
	game.rarity = ctx.extra("rarity") as RarityPalette
	var run := ctx.get_def(&"dungeon.basicruins") as DungeonRunConfig
	game.run_configs.assign([run])
	game.default_run = run
	var bodies: Array = []
	for id: StringName in [&"body.human_m", &"body.human_f", &"body.elf", &"body.elf_f", &"body.dwarf_m",
			&"body.dwarf_f", &"body.orc_m", &"body.orc_f", &"body.halfling_m", &"body.halfling_f"]:
		bodies.append(ctx.get_def(id))
	game.bodies.assign(bodies)
	game.gold_item = ctx.item(&"item.gold")
	game.stat_max_health = ctx.stat(&"stat.maxhp")
	game.stat_max_mana = ctx.stat(&"stat.maxmana")
	game.stat_attack = ctx.stat(&"stat.attack")
	game.stat_strength = ctx.stat(&"stat.str")
	game.stat_dexterity = ctx.stat(&"stat.dex")
	game.stat_intellect = ctx.stat(&"stat.int")
	game.element_physical = ctx.element(&"element.slashing")
	ctx.save_extra(game, "game_config", "config/game_config.tres")
