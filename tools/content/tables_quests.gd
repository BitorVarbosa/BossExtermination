extends RefCounted
## Builds BE's quests (GDD §13.4; §18.3: quests are a TSV table) into data/quests/: QuestDef definitions (quest.<id>)
## from a quests table, if the POIs module (B5), which owns this step, writes them as rows rather than by hand. BE phase
## B0 registered it last in tables_build.gd (quests name kinds, items, NPCs and landmarks) so B5 never edits the frozen
## pipeline core. BE phase B5 wrote M3a's six quests by hand (data/quests/quest_*.tres: each has its own texts and
## sub-resources, and the fixed slots of QuestRules name them), so the step still builds nothing; the twelve-quest pool
## of M3b may move here.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")


## Builds the quests (B5): nothing while the quests are hand-written.
static func build(_ctx: TablesContext) -> void:
	pass
