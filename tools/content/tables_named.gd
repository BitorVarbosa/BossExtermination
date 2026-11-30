extends RefCounted
## Builds the named forms of champions of `named.tsv` (DECISIONS CU10, CU66; ARCHITECTURE §35.7): one row writes a
## ChampionNameDef (data/champions/named_<name>.tres), a DCSS unique that a champion of the row's family may wear. Its
## drawing is its own: no other form and no enemy wears it. The forms join ChampionRules.named in table order, after
## the forms there (CU17), with step 6's tables.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The enemy builder (its families table).
const Enemies := preload("res://tools/content/tables_enemies.gd")
## The table this builder reads.
const TABLE := "named.tsv"


## Builds every row of the table into [param ctx].
static func build(ctx: TablesContext) -> void:
	var families := Enemies.read_families(ctx)
	var worn := _enemy_sprites(ctx)
	for row: Dictionary in Reader.read(TABLE, ctx.errors):
		ctx.rows_read += 1
		var where := Reader.where(row)
		var form := ChampionNameDef.new()
		form.id = StringName(Reader.cell(row, "id"))
		form.display_name = Reader.cell(row, "name")
		form.description = Reader.cell(row, "lore")
		form.family = StringName(Reader.cell(row, "family"))
		if not families.has(String(form.family)):
			ctx.errors.append("%s: %s's family '%s' is not a row of %s" % [where, form.id, form.family,
					Enemies.FAMILIES])
		var sprite := Reader.cell(row, "sprite")
		form.texture = ctx.tex(sprite, where)
		if worn.has(sprite):
			ctx.errors.append("%s: %s's drawing %s is already %s's" % [where, form.id, sprite, worn[sprite]])
		worn[sprite] = String(form.id)
		if form.display_name.is_empty() or form.description.is_empty():
			ctx.errors.append("%s: %s needs a name and a lore line" % [where, form.id])
		ctx.add(form, "champions", TABLE, where)


# The drawings the enemies of this run wear, relative to the sprite folder: path -> the template's id.
static func _enemy_sprites(ctx: TablesContext) -> Dictionary:
	var out := {}
	for id: StringName in ctx.index:
		var template := ctx.index[id] as EntityTemplate
		if template == null or template.texture == null or template.kind == null or template.kind.kind_tag != &"enemy":
			continue
		out[template.texture.resource_path.trim_prefix("res://assets/dcss/")] = String(id)
	return out
