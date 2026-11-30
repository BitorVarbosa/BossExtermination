extends RefCounted
## One run of the content tables' generator (DECISIONS CU29, ARCHITECTURE §35.7), apart from its SceneTree entry
## point (build_tables.gd) so tests/test_content_tables.gd can run the check in-process: loads the data index, builds
## every table in dependency order (elements, then conditions, then the spells that deal and apply them, then the
## properties whose brands apply conditions, then the item bases that grant skills and passives), then the enemy
## kinds that use the skills (declared before the spells, whose summons name them), then the named champions that
## name the kinds (BE phase A3 removed the pets), then the biomes and their decorations (step 7) and the pools that
## fill their tables, and writes, or only reports, what changed.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## elements.tsv.
const Elements := preload("res://tools/content/tables_elements.gd")
## conditions.tsv.
const Conditions := preload("res://tools/content/tables_conditions.gd")
## spells.tsv.
const Spells := preload("res://tools/content/tables_spells.gd")
## properties.tsv (step 2: after the conditions a brand applies).
const Properties := preload("res://tools/content/tables_properties.gd")
## items.tsv with slots.tsv, bands.tsv and makes.tsv (step 3: after the skills and conditions a base grants).
const Items := preload("res://tools/content/tables_items.gd")
## enemies.tsv with families.tsv (step 5: its templates declared before the spells that summon them, built after the
## skills they use).
const Enemies := preload("res://tools/content/tables_enemies.gd")
## named.tsv (step 6: after the enemy kinds whose families it names).
const Named := preload("res://tools/content/tables_named.gd")
## biomes.tsv (step 7: the biomes, their tiles and the words' spawn tables, which the pools then fill).
const Biomes := preload("res://tools/content/tables_biomes.gd")
## decorations.tsv (step 7 slice 2: the decoration props, joining the biomes built just before).
const Decorations := preload("res://tools/content/tables_decorations.gd")
## The pools that draw on the kinds and forms (step 6 slice 3: the spawn tables, the Colosseum, the bestiary, the
## champions' named forms), last.
const Spawns := preload("res://tools/content/tables_spawns.gd")
## BE phase B0: BE's drop tables and loot pools (B2), after the items their entries name and before the enemy kinds
## whose templates name their table.
const Drops := preload("res://tools/content/tables_drops.gd")
## BE phase B0: BE's quests (B5), last: they name kinds, items, NPCs and landmarks.
const Quests := preload("res://tools/content/tables_quests.gd")


## Runs the generator; with [param check] it writes nothing. Returns [code]{"errors": PackedStringArray, "drifts":
## PackedStringArray, "rows": int, "builds": int}[/code]: problems stop it before anything is written.
static func run(check: bool) -> Dictionary:
	var ctx := TablesContext.new()
	ctx.load_data()
	Elements.build(ctx)
	Conditions.build(ctx)
	Enemies.declare(ctx)
	Spells.build(ctx)
	Properties.build(ctx)
	Items.build(ctx)
	Drops.build(ctx)
	Enemies.build(ctx)
	Named.build(ctx)
	Biomes.build(ctx)
	Decorations.build(ctx)
	Spawns.build(ctx)
	Quests.build(ctx)
	var drifts := ctx.finish(check)
	return {"errors": ctx.errors, "drifts": drifts, "rows": ctx.rows_read, "builds": ctx.builds.size()}
