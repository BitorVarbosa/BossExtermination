class_name DungeonId
extends RefCounted
## Builds the id of a generated dungeon for the first-visit gate (ARCHITECTURE §12; saving_menus spec §2.5): the
## dungeon type and the seed, because the map depends on both. An offline daily gets its own id
## ([code]<config>#<seed>@offline[/code], DECISIONS S6), so playing offline never consumes the online daily.

## Proposed: suffix of an offline daily's id.
const OFFLINE_SUFFIX := "@offline"


## [code]"<config_id>#<run_seed>"[/code], plus [constant OFFLINE_SUFFIX] when [param offline]
## ([code]"dungeon.basicruins#20261023"[/code]). The seed is formatted culture-free (a negative one as "-5").
static func make(config_id: String, run_seed: int, offline: bool) -> String:
	var id := "%s#%d" % [config_id, run_seed]
	if offline:
		id += OFFLINE_SUFFIX
	return id
