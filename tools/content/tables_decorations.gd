extends RefCounted
## Builds the decoration props of `decorations.tsv` (DECISIONS CU30, CU31, CU69; ARCHITECTURE §35.7): one row writes
## an EntityTemplate (data/entities/deco_<name>.tres) and its own kind (kind.deco_<name>, kind tag `decoration`, the
## template's name, text and drawing, as every template has): neutral, blocking, never moved or pushed, no stats
## (never a target), no loot, no interaction; `sight` yes blocks sight as well. No two decorations share a drawing.
## A row joins the decorations of every biome its `biomes` cell names: the biomes
## built this run (biomes.tsv) directly, the port's three (hand-owned) through pool appends, after the props there, in
## table order (CU17).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "decorations.tsv"
## A decoration's kind tag (Dressing.KIND_TAG).
const KIND_TAG := &"decoration"


## Builds every row of the table into [param ctx]; runs after the biomes (tables_biomes.gd).
static func build(ctx: TablesContext) -> void:
	var drawn := {}
	for row: Dictionary in Reader.read(TABLE, ctx.errors):
		ctx.rows_read += 1
		var where := Reader.where(row)
		var deco := EntityTemplate.new()
		deco.id = StringName(Reader.cell(row, "id"))
		deco.display_name = Reader.cell(row, "name")
		deco.description = Reader.cell(row, "description")
		if not String(deco.id).begins_with("deco.") or deco.display_name.is_empty() or deco.description.is_empty():
			ctx.errors.append("%s: a decoration needs an id deco.<name>, a name and a description" % where)
			continue
		var sprite := Reader.cell(row, "sprite")
		if drawn.has(sprite):
			ctx.errors.append("%s: %s's drawing %s is already %s's" % [where, deco.id, sprite, drawn[sprite]])
		drawn[sprite] = String(deco.id)
		deco.texture = ctx.tex(sprite, where)
		var kind := EntityKindDef.new()
		kind.id = StringName("kind.deco_" + String(deco.id).trim_prefix("deco."))
		kind.display_name = deco.display_name
		kind.description = deco.description
		kind.kind_tag = KIND_TAG
		kind.portrait = deco.texture
		kind.leaves_corpse = false
		ctx.add(kind, "entities", TABLE, where)
		deco.kind = kind
		deco.faction = Enums.Faction.NEUTRAL
		deco.blocks_movement = true
		deco.blocks_sight = ctx.yes(row, "sight")
		deco.can_move = false
		deco.pushable = false
		ctx.add(deco, "entities", TABLE, where)
		var biomes := Reader.cell(row, "biomes")
		if biomes.is_empty():
			ctx.errors.append("%s: %s joins no biome" % [where, deco.id])
		for word: String in biomes.split(","):
			_join(ctx, deco, StringName(word.strip_edges()), where)


# Adds [param deco] to the decorations of the biome [param biome_id]: directly when this run built it, else as a pool
# append to its hand-owned file.
static func _join(ctx: TablesContext, deco: EntityTemplate, biome_id: StringName, where: String) -> void:
	var biome := ctx.index.get(biome_id) as BiomeDef
	if biome == null:
		ctx.errors.append("%s: %s names an unknown biome %s" % [where, deco.id, biome_id])
		return
	if TablesContext._is_generated_file(String(ctx.files.get(biome_id, ""))) or not ctx.files.has(biome_id):
		biome.decorations.append(deco)
		return
	ctx.pool(String(ctx.files[biome_id]), "%s holds %s" % [biome_id, deco.id],
		func(res: Resource) -> bool: return _has_id((res as BiomeDef).decorations, deco.id),
		func(res: Resource) -> void: (res as BiomeDef).decorations.append(deco))


static func _has_id(defs: Array, id: StringName) -> bool:
	for def: Variant in defs:
		if def is Definition and (def as Definition).id == id:
			return true
	return false
