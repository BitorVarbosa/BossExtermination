class_name ChampionRoom
extends RefCounted
## One floor's rolled champion room (DECISIONS CH2, CH4 to CH9, CH13; ARCHITECTURE §33.4): where its sealed interior
## and its door are, who waits inside with which powers, what it guards, and what has happened to it. ChampionRoll
## fills it from the floor's champion:<f> stream; the door prop and, once opened, the champion point at it through
## Entity.champion. Run state only: nothing of it is saved (CH14).

## The floor's index.
var floor_index: int = 0
## The interior: rock until the door opens (CH6).
var interior: Rect2i = Rect2i()
## The door's cell, on the interior's ring: a wall cell until the door opens.
var door: Vector2i = Vector2i.ZERO
## The walkable cell straight out from the door, where the hero stands to open it (CH5, CH20).
var outside: Vector2i = Vector2i.ZERO
## The champion's kind (one of the floor's spawn table's enemies, CH7).
var template: EntityTemplate = null
## Its powers, in draw order (CH9).
var powers: Array[ChampionPowerDef] = []
## The hoard's item (CH13): a rolled gear piece, count 1.
var hoard: ItemStack = null
## The hoard's gold (CH13; step 2, DECISIONS LV14: by the champion's level, ChampionRules.gold_at).
var gold: int = 0
## The door prop's entity id (0 until placed).
var door_id: int = 0
## True once the door has been opened (CH11).
var opened: bool = false
## The champion's entity id (0 until the door opens).
var champion_id: int = 0
## True once the champion has died (CH13).
var slain: bool = false
## True once the door's first-sight line was logged (CH17).
var seen: bool = false


## Addition (DECISIONS CU10, CU66): the named form the champion wears (its name, look and lore line), or null.
var named: ChampionNameDef = null
## Addition (step 2, DECISIONS LV14): the level the champion spawns at, its floor band's top + LevelRules.
## champion_offset (0 = none: no band, its kind's lowest level, Champions.level_of).
var level: int = 0


## The champion's name (CH8): its kind's name with "Champion" ("Ogre Champion"); a named form's own name
## ("Ijyb the Twisted", CU10).
func champion_name() -> String:
	if named != null and not named.display_name.is_empty():
		return named.display_name
	return "%s Champion" % _kind_name()


## Addition (DECISIONS CU10): the champion's drawing: its named form's, else its kind's template's (null without one).
func look() -> Texture2D:
	if named != null and named.texture != null:
		return named.texture
	return template.texture if template != null else null


## Addition (DECISIONS CU10, UI_DESIGN 28.4): the name the door's window shows: "Ijyb the Twisted · a goblin
## champion" for a named form, else [method champion_name].
func door_name() -> String:
	if named == null:
		return champion_name()
	return "%s · %s champion" % [champion_name(), PetRules.article(_kind_name().to_lower())]


## Addition (DECISIONS CU10): the champion's kind as its chip reads it: "Goblin Champion" when named, "Champion"
## otherwise.
func chip_text() -> String:
	return "%s Champion" % _kind_name() if named != null else "Champion"


# The champion's kind's name ("Goblin"), "Monster" without one.
func _kind_name() -> String:
	if template != null:
		if template.kind != null and not template.kind.display_name.is_empty():
			return template.kind.display_name
		if not template.display_name.is_empty():
			return template.display_name
	return "Monster"


## The cells opening the door carves (CH11): the interior, row-major, then the door's cell.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(interior.position.y, interior.end.y):
		for x in range(interior.position.x, interior.end.x):
			out.append(Vector2i(x, y))
	out.append(door)
	return out


## The champion's cell: the interior's centre (CH5).
func centre() -> Vector2i:
	return RawMap.room_center(interior)


## The powers' names in draw order ("Vampiric", "Thorny").
func power_names() -> PackedStringArray:
	var out := PackedStringArray()
	for power: ChampionPowerDef in powers:
		if power != null:
			out.append(power.display_name)
	return out
