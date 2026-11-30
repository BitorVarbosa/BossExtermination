extends RefCounted
## Builds BE's drop tables and loot pools (GDD §9.12-9.13, §11.6 C; §18.3: drops are a TSV table) into data/drops/:
## DropTable (drops.<kind>) and LootPool (pool.<name>) definitions. BE phase B0 registered this step in
## tables_build.gd (after the items the entries name, before the enemy kinds whose templates name their table) so the
## heroes module (B2), which owns it, never edits the frozen pipeline core; B0 left it empty.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")


## Builds the drop tables and loot pools (B2). B0's stub builds nothing.
static func build(_ctx: TablesContext) -> void:
	pass
