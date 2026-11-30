class_name RosterCardDef
extends Definition
## A character's tile and detail panel on the Character Selection roster (GDD §2 S4, §5, §20 Q47; review change 5;
## phase C5): display data only, in data/characters/roster_<id>.tres (id [code]roster.<id>[/code]; the BE content
## folders, so the content checks accept it). A playable character links its CharacterDef ([member character]): the
## screen then reads its name, sprite, difficulty, attributes, abilities, kit and focus from it, and only the roster's own words (the fantasy line, the vitals line, the basic attack and the
## one-line ability effects) from here. A character without a playable def in this build (M3a: the Ranger and the
## Pyromancer) carries its whole sheet here, copied from GDD §5, and is shown locked: a dark silhouette, a lock and its
## requirement where Begin Hunt would be.
##
## [member order] places the tile (any number of characters, GDD §2 S4); [member unlock_line] is the requirement a locked
## tile shows ("Unlock: slay Pyraxis with the Ranger"); a card is locked when it names one, or when its character is
## missing or not selectable. No rule reads this resource.

## The attribute keys in the order the screen lists them (STR, DEX, INT, WIL, VIT).
const ATTRIBUTE_KEYS: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]
## Their short names.
const ATTRIBUTE_NAMES: Array[String] = ["STR", "DEX", "INT", "WIL", "VIT"]
## Their StatDef ids (the CharacterDef's StatEntries).
const ATTRIBUTE_STATS: Array[StringName] = [&"stat.str", &"stat.dex", &"stat.int", &"stat.wil", &"stat.vit"]

## The playable character; null when this build has none (the card is then display-only and locked).
@export var character: CharacterDef
## The roster's order (lower first; GDD §2 S4 "in CharacterDef.order").
@export var order: int = 0
## A locked card's requirement ("Unlock: slay Pyraxis with the Ranger"); empty for an unlocked character.
@export var unlock_line: String = ""
## The fantasy after the name ("a shield-bearing veteran who outlasts", §5.1).
@export var fantasy: String = ""
## The vitals preview ("HP 73 · Energy 15 (+5.5 per 10 turns) · +2.5 HP and +0.5 Energy a level", §5).
@export var vitals_line: String = ""
## What it does without abilities ("Sword (melee)", §2 S4).
@export var basic_attack: String = ""
## Its bonuses beyond the five attributes ("Attack +4").
@export var bonus_line: String = ""
## The one-line effect of each of its CharacterDef's abilities, in the def's order ("strike + Stunned 1").
@export var ability_lines: PackedStringArray = PackedStringArray()

@export_group("Display-only sheet")
## A display-only card's sprite (a playable card uses its CharacterDef's).
@export var sprite: Texture2D
## Difficulty in skulls (1 Easy, 2 Medium, 3 Hard).
@export_range(1, 3) var difficulty: int = 1
## The difficulty word ("Medium").
@export var difficulty_line: String = ""
## The selection screen's line ("Must keep distance; weak when cornered.").
@export var selection_line: String = ""
## The five starting attributes, STR DEX INT WIL VIT.
@export var attributes: PackedInt32Array = PackedInt32Array()
## Its abilities in unlock order.
@export var abilities: Array[RosterAbility] = []
## Its starting items (thumbnails with item tooltips) and their counts.
@export var kit: Array[ItemDef] = []
@export var kit_counts: PackedInt32Array = PackedInt32Array()
## Its focus ("INT 3 : WIL 1").
@export var focus_line: String = ""
@export_group("")


## Whether the card is locked: it names a requirement, or this build has no playable character for it.
func is_locked() -> bool:
	return not unlock_line.is_empty() or character == null or not character.selectable


## The character's name.
func name_text() -> String:
	if character != null and not character.display_name.is_empty():
		return character.display_name
	return display_name


## The 128-px sprite.
func sprite_texture() -> Texture2D:
	if character != null and character.sprite != null:
		return character.sprite
	return sprite


## Difficulty in skulls (1-3).
func skulls() -> int:
	return character.difficulty if character != null else difficulty


## The difficulty word ("Easy").
func difficulty_word() -> String:
	if character != null and not character.difficulty_line.is_empty():
		return character.difficulty_line
	return difficulty_line


## The selection screen's difficulty line.
func reason_line() -> String:
	if character != null and not character.selection_line.is_empty():
		return character.selection_line
	return selection_line


## The five starting attributes, STR DEX INT WIL VIT.
func attribute_values() -> PackedInt32Array:
	if character == null:
		return attributes
	var out := PackedInt32Array([0, 0, 0, 0, 0])
	for entry: StatEntry in character.attributes:
		if entry == null or entry.stat == null:
			continue
		var index := ATTRIBUTE_STATS.find(entry.stat.id)
		if index >= 0:
			out[index] = roundi(entry.value)
	return out


## The focus line ("STR 2 : DEX 1 : VIT 2").
func focus_text() -> String:
	if character == null or character.focus == null:
		return focus_line
	var parts := PackedStringArray()
	for i: int in ATTRIBUTE_KEYS.size():
		var share := character.focus.share_of(ATTRIBUTE_KEYS[i])
		if share > 0:
			parts.append("%s %d" % [ATTRIBUTE_NAMES[i], share])
	return " : ".join(parts)


## The pool's name ("Energy" or "Mana").
func pool_word() -> String:
	if character != null:
		return "Mana" if character.resource == Enums.HeroResource.MANA else "Energy"
	return "Mana" if vitals_line.contains("Mana") else "Energy"


## The ability rows in unlock order, each {level, name, active, line, icon, skill, passive, cost, effect}: from the
## CharacterDef when there is one (skill or passive def), else from [member abilities].
func ability_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if character != null:
		for i: int in character.abilities.size():
			var unlock := character.abilities[i]
			if unlock == null:
				continue
			var ability: Definition = unlock.passive
			if unlock.skill != null:
				ability = unlock.skill
			out.append({
				"level": unlock.level,
				"name": ability.display_name if ability != null else "",
				"active": unlock.skill != null,
				"line": ability_lines[i] if i < ability_lines.size() else "",
				"icon": ability.icon if ability != null else null,
				"skill": unlock.skill,
				"passive": unlock.passive,
				"cost": "",
				"effect": ability.description if ability != null else "",
			})
		return out
	for row: RosterAbility in abilities:
		if row == null:
			continue
		out.append({
			"level": row.level, "name": row.ability_name, "active": row.active, "line": row.line, "icon": row.icon,
			"skill": null, "passive": null, "cost": row.cost, "effect": row.effect,
		})
	return out


## The starting items as {item: ItemDef, count: int}.
func kit_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if character != null:
		for entry: KitEntry in character.starting_items:
			if entry != null and entry.item != null:
				out.append({"item": entry.item, "count": entry.count})
		return out
	for i: int in kit.size():
		if kit[i] != null:
			out.append({"item": kit[i], "count": kit_counts[i] if i < kit_counts.size() else 1})
	return out


## The roster's cards from [param defs] (every RosterCardDef the content holds), sorted by [member order] then id.
static func sorted(defs: Array) -> Array[RosterCardDef]:
	var out: Array[RosterCardDef] = []
	for value: Variant in defs:
		if value is RosterCardDef:
			out.append(value as RosterCardDef)
	out.sort_custom(func(a: RosterCardDef, b: RosterCardDef) -> bool:
		return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	return out
