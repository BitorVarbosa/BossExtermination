extends RefCounted
## Builds BE's loot pools (GDD §9.12-9.13; §18.3: drops are a TSV table) into data/drops/: one LootPool (pool.<name>)
## per row of `be_pools.tsv`. BE phase B0 registered this step in tables_build.gd (after the items the rows name,
## before the enemy kinds whose templates name their drop table); the heroes module (B2) owns it. The kinds' own drop
## tables (drops.<kind>, data/drops/drops_<kind>.tres) are the creatures module's (B3) content and not built here.
##
## Columns: `id` (pool.<name>), `name`, `rows` ("food.bread:60; food.cheese:40:1:2": item id, weight and optionally the
## least and the most count), `description`.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## BE's items built in the items step (their ids resolve through it first).
const BeItems := preload("res://tools/content/tables_be_items.gd")
## The table this builder reads.
const TABLE := "be_pools.tsv"


## Builds the loot pools (B2).
static func build(ctx: TablesContext) -> void:
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var where := Reader.where(row)
		var pool := LootPool.new()
		pool.id = StringName(Reader.cell(row, "id"))
		pool.display_name = Reader.cell(row, "name")
		pool.description = Reader.cell(row, "description")
		var entries: Array[LootPoolEntry] = []
		for part: Dictionary in Reader.parts(Reader.cell(row, "rows")):
			var args: PackedStringArray = part["args"]
			var item_id := StringName(String(part["name"]))
			var item := BeItems.item(item_id)
			if item == null:
				item = ctx.def(item_id, &"ItemDef", where) as ItemDef
			if item == null:
				continue
			var entry := LootPoolEntry.new()
			entry.item = item
			entry.weight = ctx.num(args[0], where) if args.size() > 0 else 1.0
			entry.min_count = int(ctx.num(args[1], where)) if args.size() > 1 else 1
			entry.max_count = int(ctx.num(args[2], where)) if args.size() > 2 else entry.min_count
			entries.append(entry)
		pool.rows = entries
		ctx.add(pool, "drops", TABLE, where)
