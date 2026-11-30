class_name BeContent
extends RefCounted
## Tells BE's content from DD's (BE phase B0; docs/build/CONTRACTS.md "Content ids"). DD's content tests
## (test_content*.gd) pin DD's port: its counts, its 32-px DCSS art, its paperdoll layers, its type words. BE's
## content follows BE's rules instead (GDD §17, §18.9), which each module's own tests and checks_<module>.gd pin. A
## resource is BE's when it lives in a BE folder of data/, or when its id carries a BE prefix or is one of BE's
## GDD-named ids. Every hand-written BE file outside a BE folder must use one of these prefixes (CONTRACTS.md), so this
## list never needs a module's edit. Frozen for phase B (B0's).

## The data/ folders only BE content lives in.
const BE_FOLDERS: Array[String] = [
	"characters", "bosses", "world", "biomes", "structures", "director", "drops", "pois", "npcs", "traders",
	"quests", "affixes", "creatures",
]
## The id prefixes only BE content uses (the content registry's namespaces in DD's folders).
const BE_PREFIXES: Array[String] = [
	"character.", "boss.", "world.", "structure.", "setpiece.be_", "director.", "drops.", "pool.", "poi.", "npc.",
	"trader.", "quest.", "affix.", "gear.", "consumable.", "food.", "valuable.", "questitem.", "skill.warden.",
	"skill.creature.", "skill.morvath.", "skill.use.", "passive.warden.", "passive.creature.", "passive.morvath.",
	"passive.structure.", "passive.affix.", "passive.use.",
]
## BE's ids that keep the GDD's names inside DD's namespaces (the new conditions of GDD §7.11, the creature kinds of
## §11.6 whose ids DD did not use, and their kinds and stat blocks).
const BE_IDS: Array[StringName] = [
	&"cond.nourished", &"cond.chilled", &"cond.evading", &"cond.illuminated",
	&"enemy.wild_boar", &"enemy.stag", &"enemy.coin_goblin", &"enemy.giant_rat", &"enemy.rat_king",
	&"enemy.owlbear", &"enemy.ogre_brute", &"enemy.living_armor", &"enemy.shadow_wraith_be",
	&"enemy.skeleton_spearman", &"enemy.zombie",
	&"kind.wild_boar", &"kind.stag", &"kind.coin_goblin", &"kind.giant_rat", &"kind.rat_king", &"kind.owlbear",
	&"kind.ogre_brute", &"kind.living_armor", &"kind.shadow_wraith_be", &"kind.skeleton_spearman", &"kind.zombie",
	&"statblock.wild_boar", &"statblock.stag", &"statblock.coin_goblin", &"statblock.giant_rat",
	&"statblock.rat_king", &"statblock.owlbear", &"statblock.ogre_brute", &"statblock.living_armor",
	&"statblock.shadow_wraith_be", &"statblock.skeleton_spearman", &"statblock.zombie",
]
## The art roots of BE's own drawings (GDD §17.1): world art is 128 × 128; icons have their own sizes.
const BE_SPRITES_ROOT := "res://assets/sprites/"
## BE's icon root (ability symbols, map icons, glyphs, baked icons).
const BE_ICONS_ROOT := "res://assets/icons/"


## True when [param res] is BE's content (see the class description); false for null.
static func is_be(res: Resource) -> bool:
	if res == null:
		return false
	if BE_FOLDERS.has(res.resource_path.get_base_dir().get_file()):
		return true
	var value: Variant = res.get(&"id")
	if not (value is StringName or value is String):
		return false
	return is_be_id(StringName(value))


## True when [param id] is one of BE's ids (a BE prefix or a GDD-named BE id).
static func is_be_id(id: StringName) -> bool:
	if BE_IDS.has(id):
		return true
	var text := String(id)
	for prefix: String in BE_PREFIXES:
		if text.begins_with(prefix):
			return true
	return false


## True when [param texture_path] is BE art (assets/sprites or assets/icons, outside DD's icon folders).
static func is_be_art(texture_path: String) -> bool:
	return texture_path.begins_with(BE_SPRITES_ROOT) or texture_path.begins_with(BE_ICONS_ROOT)
