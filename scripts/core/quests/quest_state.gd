class_name QuestState
extends RefCounted
## One quest of the hunt at run time (GDD §13.3 "The runtime Quest", §18.6 "QuestState"): its def, its giver, its slot
## ring, its state (Enums.QuestState: AVAILABLE → ACTIVE ⇄ READY → DONE), its progress against its total, its site and
## champion, and the rewards it pays (base XP and gold at its giver's ring level). QuestBook builds one per QuestSlot and
## owns them; the content (QuestDef) is never changed. Run state, never saved. The POIs module (B5) owns it.

## The quest.
var def: QuestDef
## Its slot index (BuiltWorld.quest_slots order).
var slot: int = 0
## Its giver's ring (0 = the camp).
var ring: int = 0
## Its giver's entity id.
var giver_id: int = 0
## Its giver's name as shown ("Huntmaster Kessa", "Elder Maren").
var giver_name: String = ""
## Its giver's region name (the Quest Log's line).
var giver_region: String = ""
## Its state (an Enums.QuestState value).
var state: int = Enums.QuestState.AVAILABLE
## Progress toward [member total] (kills; the live bag count for COLLECT; 0/1 for SCOUT and SLAY_CHAMPION).
var progress: int = 0
## N (QuestDef.amount; 1 for SCOUT and SLAY_CHAMPION).
var total: int = 1
## Its site's cell (a SCOUT landmark, a SLAY_CHAMPION site); (-1, -1) = none.
var site_cell: Vector2i = Vector2i(-1, -1)
## Its site's entity (the landmark's prop); 0 = none.
var site_id: int = 0
## Its champion's entity id once spawned (SLAY_CHAMPION); 0 = none.
var champion_id: int = 0
## The marker of its site's circle while active (MapMarkers id; 0 = none).
var site_marker: int = 0
## Its giver ring's level (camp and R1 3, R2 7, R3 11).
var ring_level: int = 3
## Its reward item level's cap (5, 9, 13).
var item_level_cap: int = 5
## Its base XP (reward_xp_kills × the kill XP at [member ring_level], before the hunt XP rate).
var base_xp: int = 0
## Its gold (reward_gold_kills × the kill gold at [member ring_level], before the Gamble).
var gold: int = 0
## The round it was accepted (-1: not yet).
var accepted_round: int = -1
## The round its progress last moved (-1: never; the tracker shows the most recent first).
var progress_round: int = -1
## The round it was turned in (-1: not yet).
var done_round: int = -1
## True once its giver was seen (its "!" shows on the maps).
var giver_seen: bool = false


## True for a clue quest (+1 Lair Intel at turn-in).
func is_clue() -> bool:
	return def != null and def.is_clue


## True while accepted and not turned in (ACTIVE or READY).
func is_open() -> bool:
	return state == Enums.QuestState.ACTIVE or state == Enums.QuestState.READY


## Its goal (an Enums.QuestGoal value).
func goal() -> int:
	return def.goal if def != null else Enums.QuestGoal.KILL_KIND


## Its title ("Thin the Owlbears").
func title() -> String:
	return def.display_name if def != null else ""
