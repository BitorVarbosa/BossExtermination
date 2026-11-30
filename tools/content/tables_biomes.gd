extends RefCounted
## Builds the biomes of `biomes.tsv` (DECISIONS CU30, CU68; ARCHITECTURE §35.7): one row writes a BiomeDef
## (data/dungeon/biome_<name>.tres) and its BiomeTiles (data/dungeon/tiles_<name>.tres); the rows that share a word
## share that word's spawn table (tables_spawns.gd's BIOME_TABLES: data/dungeon/spawns_<word>.tres), written here with
## the Ruins' enemy counts, chest and structures and filled by tables_spawns.gd with the kinds of the families living in
## the word (families.tsv). No two biomes share a tile drawing, the port's four included. The weights and min_floor
## of a row say which lists of the run configs it joins; the window check of tables_spawns.gd reads them
## (its `appearances`).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The port's generator state (the file naming).
const Ctx := preload("res://tools/content/content_context.gd")
## The pools' builder (BIOME_TABLES, the words' spawn tables).
const Spawns := preload("res://tools/content/tables_spawns.gd")
## The table this builder reads.
const TABLE := "biomes.tsv"
## The table whose enemy counts, chest and structures a new spawn table copies (the Ruins').
const BASE_TABLE := "res://data/dungeon/spawns_ruins.tres"
## Where the biomes and their tiles are written.
const FOLDER := "dungeon"
## The columns of the lists a row may join: the dungeon run's default and room biomes, the Abyss's.
const LISTS: Array[String] = ["dungeon", "rooms", "abyss", "abyss_rooms"]
## The run configs whose lists the biomes join (step 7 slice 2, DECISIONS CU69): the dungeon run (dailies and random
## runs) and the Abyss.
const DUNGEON := "res://data/config/dungeon_basicruins.tres"
const ABYSS := "res://data/config/dungeon_abyss.tres"
## The `layout` column's words (DECISIONS FR3; empty = scatter).
const LAYOUTS := {
	"": BiomeDef.Layout.SCATTER,
	"scatter": BiomeDef.Layout.SCATTER,
	"clumps": BiomeDef.Layout.CLUMPS,
	"colonnade": BiomeDef.Layout.COLONNADE,
}


## Builds every row of the table into [param ctx].
static func build(ctx: TablesContext) -> void:
	var base := ResourceLoader.load(BASE_TABLE) as SpawnTable
	var drawn := _port_tiles(ctx)
	for row: Dictionary in Reader.read(TABLE, ctx.errors):
		ctx.rows_read += 1
		var where := Reader.where(row)
		var biome := BiomeDef.new()
		biome.id = StringName(Reader.cell(row, "id"))
		biome.display_name = Reader.cell(row, "name")
		biome.description = Reader.cell(row, "description")
		if not String(biome.id).begins_with("biome.") or biome.display_name.is_empty() \
				or biome.description.is_empty():
			ctx.errors.append("%s: a biome needs an id biome.<name>, a name and a description" % where)
			continue
		var tint := Reader.cell(row, "tint")
		biome.ambient_tint = Color.WHITE if tint.is_empty() else ctx.color(tint, where)
		var stem := Ctx.file_stem(biome.id).trim_prefix("biome_")
		var tiles := BiomeTiles.new()
		tiles.floor_textures = _textures(ctx, Reader.cell(row, "floor"), where, drawn, biome.id)
		tiles.wall_textures = _textures(ctx, Reader.cell(row, "wall"), where, drawn, biome.id)
		tiles.wall_set_size = ctx.whole(row, "wall_set", 0)
		if tiles.floor_textures.is_empty() or tiles.wall_textures.is_empty():
			ctx.errors.append("%s: %s needs floor and wall drawings" % [where, biome.id])
		if tiles.wall_set_size < 0 or (tiles.wall_set_size > 0
				and tiles.wall_textures.size() % tiles.wall_set_size != 0):
			ctx.errors.append("%s: %s's %d walls are not whole sets of %d" % [where, biome.id,
					tiles.wall_textures.size(), tiles.wall_set_size])
		# DECISIONS CU75: overlays drawn over a few cells; no drawing is two biomes', marks included.
		tiles.floor_marks = _textures(ctx, Reader.cell(row, "floor_marks"), where, drawn, biome.id)
		tiles.wall_marks = _textures(ctx, Reader.cell(row, "wall_marks"), where, drawn, biome.id)
		# DECISIONS CU71: a biome that mixes two tile families names its main family's variants (the list's first).
		tiles.floor_main = ctx.whole(row, "floor_main", 0)
		tiles.wall_main = ctx.whole(row, "wall_main", 0)
		if tiles.floor_main < 0 or (tiles.floor_main > 0 and tiles.floor_main >= tiles.floor_textures.size()):
			ctx.errors.append("%s: %s's floor_main must be under its %d floors" % [where, biome.id,
					tiles.floor_textures.size()])
		if tiles.wall_main < 0 or (tiles.wall_main > 0 and (tiles.wall_main >= tiles.wall_textures.size()
				or tiles.wall_set_size > 0)):
			ctx.errors.append("%s: %s's wall_main must be under its %d walls, without wall sets" % [where,
					biome.id, tiles.wall_textures.size()])
		ctx.add_resource(tiles, "%s/%s/tiles_%s.tres" % [TablesContext.DATA_ROOT, FOLDER, stem], TABLE, where)
		biome.tiles = tiles
		biome.stairs_texture = ctx.tex(Reader.cell(row, "stairs"), where)
		biome.exit_texture = ctx.tex(Reader.cell(row, "exit"), where)
		biome.spawn_table = _table_of(ctx, Reader.cell(row, "word"), base, where)
		var joined := false
		for column: String in LISTS:
			if not Reader.cell(row, column).is_empty():
				joined = true
				if ctx.number(row, column, 0.0) <= 0.0:
					ctx.errors.append("%s: %s's %s weight must be above 0" % [where, biome.id, column])
		if not joined:
			ctx.errors.append("%s: %s joins no list (%s)" % [where, biome.id, ", ".join(LISTS)])
		if ctx.whole(row, "min_floor", 0) < 0:
			ctx.errors.append("%s: %s's min_floor is negative" % [where, biome.id])
		# DECISIONS FR2, FR3: the room's clutter share and layout.
		biome.clutter = ctx.number(row, "clutter", 0.0)
		if biome.clutter < 0.0 or biome.clutter > 1.0:
			ctx.errors.append("%s: %s's clutter must be a share from 0 to 1" % [where, biome.id])
		var layout := Reader.cell(row, "layout")
		if not LAYOUTS.has(layout):
			ctx.errors.append("%s: %s's layout must be one of %s" % [where, biome.id, ", ".join(LAYOUTS.keys())])
		biome.layout = LAYOUTS.get(layout, BiomeDef.Layout.SCATTER)
		# DECISIONS FR7: the traps of a 40 x 40 floor whose default biome it is.
		biome.traps = ctx.whole(row, "traps", 0)
		if biome.traps < 0:
			ctx.errors.append("%s: %s's traps must not be negative" % [where, biome.id])
		ctx.add(biome, FOLDER, TABLE, where)
		_join(ctx, biome, row)



## The drawings of a list cell: comma-separated paths under res://assets/dcss/, each with any number of `{a..b}`
## (whole numbers) or `{x,y,z}` groups, expanded in order (the first group outermost).
static func expand(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for item: String in _split_outside_braces(text):
		var trimmed := item.strip_edges()
		if not trimmed.is_empty():
			out.append_array(_expand_one(trimmed))
	return out


static func _textures(ctx: TablesContext, text: String, where: String, drawn: Dictionary,
		id: StringName) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for rel: String in expand(text):
		if drawn.has(rel) and StringName(drawn[rel]) != id:
			ctx.errors.append("%s: %s's drawing %s is already %s's" % [where, id, rel, drawn[rel]])
			continue
		if drawn.has(rel):
			ctx.errors.append("%s: %s lists %s twice" % [where, id, rel])
			continue
		drawn[rel] = String(id)
		var texture := ctx.tex(rel, where)
		if texture != null:
			out.append(texture)
	return out


# The spawn table of [param word]: the one this run built for an earlier row with the word, else a new one with the
# Ruins' counts, chest and structures (tables_spawns.gd fills its enemies).
static func _table_of(ctx: TablesContext, word: String, base: SpawnTable, where: String) -> SpawnTable:
	if not Spawns.BIOME_TABLES.has(word):
		ctx.errors.append("%s: the word '%s' has no spawn table in tables_spawns.gd's BIOME_TABLES" % [where, word])
		return null
	if word in Spawns.PORT_WORDS:
		ctx.errors.append("%s: '%s' is a port biome's word; its table is hand-owned" % [where, word])
		return null
	var path := String(Spawns.BIOME_TABLES[word])
	var shared := ctx.shared_resource(path) as SpawnTable
	if shared != null:
		return shared
	var table := SpawnTable.new()
	if base != null:
		table.min_enemies = base.min_enemies
		table.max_enemies = base.max_enemies
		table.chest_template = base.chest_template
		table.chests_per_floor = base.chests_per_floor
		table.structure_chance_per_room = base.structure_chance_per_room
		for entry: StructureEntry in base.structures:
			var copy := StructureEntry.new()
			copy.structure = entry.structure
			copy.weight = entry.weight
			table.structures.append(copy)
	ctx.add_resource(table, path, TABLE, where)
	return table


# The drawings the hand-owned biomes' tiles use (the Ruins, the Catacombs, the Mire, the arena): path -> biome id.
static func _port_tiles(ctx: TablesContext) -> Dictionary:
	var out := {}
	for id: StringName in ctx.index:
		var biome := ctx.index[id] as BiomeDef
		var path := String(ctx.files.get(id, ""))
		if biome == null or biome.tiles == null or TablesContext._is_generated_file(path):
			continue
		for texture: Texture2D in biome.tiles.floor_textures + biome.tiles.wall_textures:
			if texture != null:
				out[texture.resource_path.trim_prefix("res://assets/dcss/")] = String(id)
	return out


static func _split_outside_braces(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var current := ""
	for ch: String in text:
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
		if ch == "," and depth == 0:
			out.append(current)
			current = ""
		else:
			current += ch
	out.append(current)
	return out


static func _expand_one(item: String) -> PackedStringArray:
	var open := item.find("{")
	if open < 0:
		return PackedStringArray([item])
	var close := item.find("}", open)
	if close < 0:
		return PackedStringArray([item])
	var head := item.substr(0, open)
	var body := item.substr(open + 1, close - open - 1)
	var tail := item.substr(close + 1)
	var choices := PackedStringArray()
	var bounds := body.split("..")
	if bounds.size() == 2 and bounds[0].is_valid_int() and bounds[1].is_valid_int():
		for n: int in range(int(bounds[0]), int(bounds[1]) + 1):
			choices.append(str(n))
	else:
		for choice: String in body.split(","):
			choices.append(choice.strip_edges())
	var out := PackedStringArray()
	for choice: String in choices:
		out.append_array(_expand_one(head + choice + tail))
	return out


# Step 7 slice 2 (DECISIONS CU30, CU69): appends [param biome] to the lists of the run configs its row names, after the
# entries there, in table order (CU17): the dungeon run's with min_floor 0, the Abyss's from the row's min_floor.
static func _join(ctx: TablesContext, biome: BiomeDef, row: Dictionary) -> void:
	var from := ctx.whole(row, "min_floor", 0)
	var lists := {"dungeon": [DUNGEON, false, 0], "rooms": [DUNGEON, true, 0], "abyss": [ABYSS, false, from],
		"abyss_rooms": [ABYSS, true, from]}
	for column: String in LISTS:
		if Reader.cell(row, column).is_empty():
			continue
		var target: Array = lists[column]
		var rooms := bool(target[1])
		var entry := BiomeEntry.new()
		entry.biome = biome
		entry.weight = ctx.number(row, column, 0.0)
		entry.min_floor = int(target[2])
		ctx.pool(String(target[0]), "%s's %s list holds %s" % [String(target[0]).get_file(), column, biome.id],
			func(res: Resource) -> bool: return _lists(res as DungeonRunConfig, rooms, biome.id),
			func(res: Resource) -> void: _list_of(res as DungeonRunConfig, rooms).append(entry))


static func _list_of(config: DungeonRunConfig, rooms: bool) -> Array[BiomeEntry]:
	return config.room_biomes if rooms else config.biomes


static func _lists(config: DungeonRunConfig, rooms: bool, id: StringName) -> bool:
	for entry: BiomeEntry in _list_of(config, rooms):
		if entry != null and entry.biome != null and entry.biome.id == id:
			return true
	return false
