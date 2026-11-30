class_name QuestSlot
extends RefCounted
## One of the map's quest slots (BE phase B0's contract, part of BuiltWorld; GDD §13.2, §13.4): the quest selected on
## `quests`, the giver placed for it and, for SCOUT and SLAY_CHAMPION, its reserved site. The POIs module (B5) builds
## its runtime quests from these; the world module (B4) owns the record and fills it in the sites step.

## The slot's ring (0 = the camp).
var ring: int = 0
## The selected quest.
var quest: QuestDef
## The giver's entity id (its prop).
var giver_id: int = 0
## The giver's drawn name ("Kessa"; Elder Maren's fixed one).
var giver_name: String = ""
## The site's cell (a SCOUT landmark, a SLAY_CHAMPION site's center); (-1, -1) = no site.
var site_cell: Vector2i = Vector2i(-1, -1)
## The site's entity id (the landmark's prop); 0 = none (a SLAY site spawns its champion on Accept).
var site_id: int = 0
