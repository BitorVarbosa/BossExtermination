extends RefCounted
## Builds the elements of `elements.tsv` (DECISIONS CU23, X14; ARCHITECTURE §35.3: Lightning and Holy are content):
## one row an ElementDef, saved as data/stats/<id>.tres. Elements are built first, so conditions and spells can deal
## them. The columns are documented in tools/content/tables/README.md.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "elements.tsv"


## Builds every row of the table into [param ctx].
static func build(ctx: TablesContext) -> void:
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var where := Reader.where(row)
		var element := ElementDef.new()
		element.id = StringName(Reader.cell(row, "id"))
		element.display_name = Reader.cell(row, "name")
		element.description = Reader.cell(row, "description")
		element.icon = ctx.tex(Reader.cell(row, "icon"), where)
		if element.icon == null:
			ctx.errors.append("%s: %s needs an icon" % [where, element.id])
		element.number_color = ctx.color(Reader.cell(row, "color"), where)
		element.is_physical = ctx.yes(row, "physical")
		ctx.add(element, "stats", TABLE, where)
