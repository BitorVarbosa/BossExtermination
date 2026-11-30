class_name ChampionRoom
extends RefCounted
## A champion's record (DECISIONS CH2, CH7 to CH9, CH13; ARCHITECTURE §33.4): where it stands, its kind, its powers,
## what it guards and what has happened to it; the champion points at it through Entity.champion. BE phase A2
## removed DD's champion rooms and their runed doors (the roll, the door, its opening): Champions.make_champion
## still spawns a champion from a record. Run state only: nothing of it is saved (CH14).

## The floor's index.
var floor_index: int = 0
## The room the champion stands in (its centre, CH5).
var interior: Rect2i = Rect2i()
## The champion's kind (one of the floor's spawn table's enemies, CH7).
var template: EntityTemplate = null
## Its powers, in draw order (CH9).
var powers: Array[ChampionPowerDef] = []
## The hoard's item (CH13): a rolled gear piece, count 1.
var hoard: ItemStack = null
## The hoard's gold (CH13; step 2, DECISIONS LV14: by the champion's level, ChampionRules.gold_at).
var gold: int = 0
## The champion's entity id (0 until spawned).
var champion_id: int = 0
## True once the champion has died (CH13).
var slain: bool = false


## Addition (DECISIONS CU10, CU66): the named form the champion wears (its name, look and lore line), or null.
var named: ChampionNameDef = null
## Addition (step 2, DECISIONS LV14): the level the champion spawns at, its floor band's top + LevelRules.
## champion_offset (0 = none: no band, its kind's lowest level, Champions.level_of).
var level: int = 0
## BE phase B3 (GDD §11.8): a BE champion's own name, "{name} the {epithet}" ("Grishna the Thorned"; Champions.
## make_be_champion); "" for DD's champions.
var title: String = ""


## The champion's name (CH8): its kind's name with "Champion" ("Ogre Champion"); a named form's own name
## ("Ijyb the Twisted", CU10). BE phase B3: a BE champion's [member title] ("Grishna the Thorned").
func champion_name() -> String:
	if not title.is_empty():
		return title
	if named != null and not named.display_name.is_empty():
		return named.display_name
	return "%s Champion" % _kind_name()


## Addition (DECISIONS CU10): the champion's drawing: its named form's, else its kind's template's (null without one).
func look() -> Texture2D:
	if named != null and named.texture != null:
		return named.texture
	return template.texture if template != null else null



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
