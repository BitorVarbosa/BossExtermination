class_name HallRules
extends Resource
## The guild hall's rooms (DECISIONS HL4, HL12; ARCHITECTURE §25.2), data/hall/hall_rules.tres, referenced by
## GameConfig.hall: the list the Hall tab shows, in its order. Content: shared and never changed at run time.

## Every room, in display order (the Hall tab's 2 × 2 grid reads it row by row).
@export var rooms: Array[HallRoomDef] = []


## The room whose id is [param room_id], or null.
func room(room_id: String) -> HallRoomDef:
	for def: HallRoomDef in rooms:
		if def != null and String(def.id) == room_id:
			return def
	return null


## The first room with [param effect], or null.
func room_for(effect: HallRoomDef.Effect) -> HallRoomDef:
	for def: HallRoomDef in rooms:
		if def != null and def.effect == effect:
			return def
	return null
