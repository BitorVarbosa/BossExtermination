class_name RunCodex
extends RefCounted
## The run's view of the save's books (DECISIONS BC4, BC5, BC14, BC15, BC18; ARCHITECTURE §27.3): a copy of the books
## at the run's start plus this run's kills and finds, counted the moment they happen. It says when a kill or a find
## opens, fills or masters a page (the log lines), gives the mastered bonus to the damage service, and hands the run's
## additions to the run-end write ([method record]). Draws nothing: a run without a Library (no rules) counts nothing
## and its factor is always 1.

## The log lines (UI_DESIGN 20.1).
const NEW_BEAST_LINE := "New bestiary page: %s."
const STATS_LINE := "Bestiary: the %s's stats are known."
const MASTERED_LINE := "Bestiary: %s mastered. +%d%% damage against it."
const NEW_ITEM_LINE := "New item in the codex: %s."
const NEW_PROP_LINE := "New property in the codex: %s."

var _rules: LibraryRules = null
var _saved: Dictionary = {}
# This run's additions: enemy id -> kills, base item id -> count, property id -> PackedInt32Array of tiers.
var _kills: Dictionary = {}
var _items: Dictionary = {}
var _props: Dictionary = {}
# The pages that can open: enemy ids, item ids and property ids (String -> true).
var _beast_ids: Dictionary = {}
var _item_ids: Dictionary = {}
var _prop_ids: Dictionary = {}
var _new_pages: int = 0
var _mastered: PackedStringArray = PackedStringArray()


## Starts from the save's books [param codex] (copied) under [param rules] and [param smith] (the property pages);
## clears this run's counts. Null rules: no Library, nothing counted.
func setup(codex: Dictionary, rules: LibraryRules, smith: SmithRules) -> void:
	_rules = rules
	_saved = Codex.normalized(codex)
	_kills.clear()
	_items.clear()
	_props.clear()
	_beast_ids.clear()
	_item_ids.clear()
	_prop_ids.clear()
	_new_pages = 0
	_mastered = PackedStringArray()
	if rules == null:
		return
	for template: EntityTemplate in rules.beasts:
		if template != null:
			_beast_ids[String(template.id)] = true
	for item: ItemDef in rules.item_pages():
		_item_ids[String(item.id)] = true
	if smith != null:
		for prop: PropertyDef in smith.properties:
			if prop != null:
				_prop_ids[String(prop.id)] = true


## The rules this view counts by (null: no Library).
func library_rules() -> LibraryRules:
	return _rules


## The kills of [param beast_id]: the save's and this run's.
func kills(beast_id: String) -> int:
	return Codex.kills(_saved, beast_id) + int(_kills.get(beast_id, 0))


## True when [param beast_id]'s page is mastered, counting this run's kills (BC5: the bonus applies at once).
func is_mastered(beast_id: String) -> bool:
	return _rules != null and _rules.step_for(kills(beast_id)) >= _rules.steps.size()


## The factor of BC4 for damage [param source] deals to [param victim]: the rules' mastery factor when the source is
## of the player's faction (the hero, its members) and the victim's enemy is mastered, else 1.
func damage_factor(source: Entity, victim: Entity) -> float:
	if _rules == null or source == null or victim == null or victim.template == null:
		return 1.0
	if source.faction != Enums.Faction.PLAYER or victim.faction == Enums.Faction.PLAYER:
		return 1.0
	return _rules.mastery_factor if is_mastered(String(victim.template.id)) else 1.0


## Counts the kill of [param victim] (BC14: the caller decides what is a kill) and returns the log line when it opens
## its page, learns its stats or masters it, else "".
func note_kill(victim: Entity) -> String:
	if _rules == null or victim == null or victim.template == null:
		return ""
	var beast_id := String(victim.template.id)
	if not _beast_ids.has(beast_id):
		return ""
	var before := _rules.step_for(kills(beast_id))
	_kills[beast_id] = int(_kills.get(beast_id, 0)) + 1
	var after := _rules.step_for(kills(beast_id))
	if after == before:
		return ""
	var beast_name := victim.template.display_name
	if before == 0:
		_new_pages += 1
	match after:
		1:
			return NEW_BEAST_LINE % beast_name
		2:
			return STATS_LINE % beast_name
	if after >= _rules.steps.size():
		_mastered.append(beast_name)
		return MASTERED_LINE % [beast_name, roundi((_rules.mastery_factor - 1.0) * 100.0)]
	return ""


## Counts [param count] of the found item [param def] by its base item, and the tiers of its properties (BC15);
## returns a log line per page it opens (the item's first, then each property's).
func note_find(def: ItemDef, count: int) -> PackedStringArray:
	var lines := PackedStringArray()
	if _rules == null or def == null or count <= 0:
		return lines
	var base := def.base()
	var item_id := String(base.id)
	if _item_ids.has(item_id):
		var opened := Codex.found(_saved, item_id) == 0 and int(_items.get(item_id, 0)) == 0
		_items[item_id] = int(_items.get(item_id, 0)) + count
		if opened:
			_new_pages += 1
			lines.append(NEW_ITEM_LINE % base.display_name)
	if def.mods == null:
		return lines
	for i: int in def.mods.properties.size():
		var prop := def.mods.properties[i]
		if prop == null or not _prop_ids.has(String(prop.id)) or i >= def.mods.tiers.size():
			continue
		var prop_id := String(prop.id)
		var seen: PackedInt32Array = _props.get(prop_id, PackedInt32Array())
		var opened := Codex.tiers(_saved, prop_id).is_empty() and seen.is_empty()
		var tier := def.mods.tiers[i]
		if not seen.has(tier):
			seen.append(tier)
			_props[prop_id] = seen
		if opened:
			_new_pages += 1
			lines.append(NEW_PROP_LINE % prop.display_name)
	return lines


## This run's additions for the save (Codex.merge): [code]{"beasts": {id: n}, "items": {id: n}, "props": {id:
## [tiers]}}[/code], each map only when not empty; an empty dictionary when the run added nothing.
func record() -> Dictionary:
	var out := {}
	if not _kills.is_empty():
		out[Codex.KEY_BEASTS] = _kills.duplicate()
	if not _items.is_empty():
		out[Codex.KEY_ITEMS] = _items.duplicate()
	if not _props.is_empty():
		var props := {}
		for prop_id: String in _props:
			var tiers: PackedInt32Array = _props[prop_id]
			props[prop_id] = Array(tiers)
		out[Codex.KEY_PROPS] = props
	return out


## What the run summary says (UI_DESIGN 20.5): [code]{"pages": int, "mastered": PackedStringArray}[/code], the pages
## this run opened in the three books and the enemies it mastered, in order.
func news() -> Dictionary:
	return {"pages": _new_pages, "mastered": _mastered.duplicate()}
