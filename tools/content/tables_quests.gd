extends RefCounted
## Builds BE's quests (GDD §13.4; §18.3: quests are a TSV table) into data/quests/: QuestDef definitions (quest.<id>)
## from a quests table, if the POIs module (B5), which owns this step, chooses to write them as rows rather than by
## hand. BE phase B0 registered it last in tables_build.gd (quests name kinds, items, NPCs and landmarks) so B5 never
## edits the frozen pipeline core; B0 left it empty.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")


## Builds the quests (B5). B0's stub builds nothing.
static func build(_ctx: TablesContext) -> void:
	pass
