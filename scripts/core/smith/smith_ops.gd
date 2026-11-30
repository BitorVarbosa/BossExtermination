class_name SmithOps
extends RefCounted
## The smith's commands over a profile and the shared stash's records (DECISIONS SM6, SM8 to SM10, SM12, SM17, SM19;
## ARCHITECTURE §26.4), like MarketOps: SaveService runs them on a copy of the document and writes the profile and the
## stash in one write. Every command returns [code]{"reason": String, "stash": Array, "gold": int, "scrap": int,
## "success": bool, "level": int, "def": ItemDef}[/code] ("reason" "" on success; the stash records to write; the
## treasury's change; the scrap's change; whether the try worked; the item's level after; the item after) and changes
## nothing on a refusal. A failed try is not a refusal: it spends and changes the item not at all (SM9).
##
## The smith works on records, between runs: the hero's worn gear (its equipment records, upgraded in place), the bag
## and the stash. An item is rebuilt from its record with ItemForge.from_record and written back with its new keys.

## The hero's worn gear (slot = an Enums.EquipSlot value).
const SOURCE_WORN := &"worn"
## The hero's bag (slot = a bag slot).
const SOURCE_BAG := &"bag"
## The shared stash (slot = a stash slot).
const SOURCE_STASH := &"stash"

## SM8's refusals.
const NOT_UPGRADABLE_REASON := "Only weapons and armour can be upgraded."
const MAX_LEVEL_REASON := "The %s is already +%d."
const NOT_ENOUGH_GOLD := "Need %d more gold."
const NOT_ENOUGH_SCRAP := "Need %d more scrap."
## SM10's refusals.
const WORN_REASON := "Take it off to salvage it."
const NOT_GEAR_REASON := "Only weapons, armour and jewellery can be salvaged."
## Shared refusals.
const NOTHING_THERE_REASON := "There is nothing there."
const UNKNOWN_ITEM_REASON := "The smith does not know that item."
const NO_SMITH_REASON := "The smith is not available."


## The hero's gear the Smith tab lists (SM17): the worn gear in equipment-slot order, then the bag's and the stash's,
## each in slot order: [code]{"source", "slot", "def", "record"}[/code] per gear item (the record a copy). Items whose
## ids do not resolve are left out.
static func targets(profile: PlayerProfile, stash_records: Array, resolve: Callable, rules: SmithRules) \
		-> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null or rules == null:
		return out
	var worn: Array[Dictionary] = []
	for record: Dictionary in profile.equipment:
		var s := Enums.slot_from_key(StringName(str(record.get("slot", ""))))
		if s >= 0:
			worn.append({"slot": s, "record": record})
	worn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	for entry: Dictionary in worn:
		_add_target(out, SOURCE_WORN, int(entry["slot"]), entry["record"], resolve)
	for record: Dictionary in _by_slot(profile.bag):
		_add_target(out, SOURCE_BAG, int(record.get("slot", -1)), record, resolve)
	for record: Dictionary in _by_slot(stash_records):
		_add_target(out, SOURCE_STASH, int(record.get("slot", -1)), record, resolve)
	return out


## What the next level of [param def] would take (SM8): [code]{"level": the level tried, "gold", "scrap", "chance",
## "value_after", "reason"}[/code]; the reason "" when [param profile] can try it now (a null profile skips the gold and
## scrap checks).
static func quote(def: ItemDef, rules: SmithRules, profile: PlayerProfile = null) -> Dictionary:
	var out := {"level": 0, "gold": 0, "scrap": 0, "chance": 0.0, "value_after": 0, "reason": ""}
	if rules == null:
		out["reason"] = NO_SMITH_REASON
		return out
	if def == null or not SmithRules.upgradable(def):
		out["reason"] = NOT_UPGRADABLE_REASON
		return out
	var level := def.plus() + 1
	out["level"] = level
	if level > rules.max_level:
		out["level"] = def.plus()
		out["reason"] = MAX_LEVEL_REASON % [plain_name(def), rules.max_level]
		return out
	out["gold"] = rules.gold_for(def, level)
	out["scrap"] = level
	out["chance"] = rules.chance_for(level)
	var mods := def.mods.with_plus(level) if def.mods != null else ItemMods.new().with_plus(level)
	out["value_after"] = ItemForge.value_for(def.base(), mods, rules)
	# Milestone 22 step 4 (DECISIONS LV19; UI_DESIGN 34.7): the base stat before and after the level ("Attack 31 → 32"):
	# "stat", "stat_before" and "stat_after" (its total with the smith's bonus now and at the next level).
	var main := ItemForge.main_of(def, rules)
	if main[0] != null:
		out["stat"] = main[0]
		out["stat_before"] = float(main[1]) + float(ItemForge.level_bonus(def, rules, def.plus())[1])
		out["stat_after"] = float(main[1]) + float(ItemForge.level_bonus(def, rules, level)[1])
	if profile != null:
		if profile.gold < int(out["gold"]):
			out["reason"] = NOT_ENOUGH_GOLD % (int(out["gold"]) - profile.gold)
		elif SmithState.scrap(profile) < level:
			out["reason"] = NOT_ENOUGH_SCRAP % (level - SmithState.scrap(profile))
	return out


## Tries to take the item at [param source] / [param slot] one level up (SM8, SM9, SM12): the quote's gold leaves the
## treasury into the Market's purchases (SM19), its scrap is spent and the attempt counted; a level below 100 % draws
## one [code]chance[/code] from [method stream] of [param date_key] (the Market date) and the attempts made before
## this one. On a success the item's record takes the new level; on a failure it stays as it was.
static func upgrade(profile: PlayerProfile, stash_records: Array, source: StringName, slot: int, resolve: Callable,
		rules: SmithRules, date_key: int) -> Dictionary:
	var outcome := _outcome(stash_records)
	if rules == null:
		outcome["reason"] = NO_SMITH_REASON
		return outcome
	var found := _find(profile, outcome["stash"], source, slot)
	if found.is_empty():
		outcome["reason"] = NOTHING_THERE_REASON
		return outcome
	var record: Dictionary = found["record"]
	var def := ItemForge.from_record(record, resolve)
	if def == null:
		outcome["reason"] = UNKNOWN_ITEM_REASON
		return outcome
	var offer := quote(def, rules, profile)
	if not str(offer["reason"]).is_empty():
		outcome["reason"] = offer["reason"]
		return outcome
	var gold := int(offer["gold"])
	var level := int(offer["level"])
	var odds := float(offer["chance"])
	var tried := SmithState.tries(profile)
	var success := true
	if odds < 1.0:
		success = stream(date_key, tried).chance(odds)
	profile.gold -= gold
	MarketState.add_purchase(profile, gold)
	SmithState.add_scrap(profile, -level)
	SmithState.add_try(profile)
	outcome["gold"] = -gold
	outcome["scrap"] = -level
	outcome["success"] = success
	outcome["level"] = level if success else def.plus()
	if success:
		var mods := def.mods.with_plus(level) if def.mods != null else ItemMods.new().with_plus(level)
		def = ItemForge.forge(def.base(), mods, rules)
		_rewrite(record, def)
	outcome["def"] = def
	return outcome


## Salvages the item at [param source] / [param slot] into scrap (SM10): never worn gear, only gear; the record is
## removed and its scrap (SmithRules.salvage_for) added.
static func salvage(profile: PlayerProfile, stash_records: Array, source: StringName, slot: int, resolve: Callable,
		rules: SmithRules) -> Dictionary:
	var outcome := _outcome(stash_records)
	if rules == null:
		outcome["reason"] = NO_SMITH_REASON
		return outcome
	if source == SOURCE_WORN:
		outcome["reason"] = WORN_REASON
		return outcome
	var found := _find(profile, outcome["stash"], source, slot)
	if found.is_empty():
		outcome["reason"] = NOTHING_THERE_REASON
		return outcome
	var record: Dictionary = found["record"]
	var def := ItemForge.from_record(record, resolve)
	if def == null:
		outcome["reason"] = UNKNOWN_ITEM_REASON
		return outcome
	if not SmithRules.is_gear(def):
		outcome["reason"] = NOT_GEAR_REASON
		return outcome
	var gained := rules.salvage_for(def)
	(found["list"] as Array).remove_at(int(found["index"]))
	SmithState.add_scrap(profile, gained)
	outcome["scrap"] = gained
	outcome["success"] = true
	outcome["def"] = def
	return outcome


## The scrap salvaging [param def] would give (0 for an item that is not gear or without rules).
static func salvage_preview(def: ItemDef, rules: SmithRules) -> int:
	return rules.salvage_for(def) if rules != null else 0


## The smith's stream for an attempt (SM12): [code]smith:<tries>[/code] of the seed service of [param date_key].
static func stream(date_key: int, tries: int) -> SeededRng:
	return SeedService.new(date_key).stream("smith:%d" % tries)


## [param def]'s name without its level ("Vampiric Long Sword"), for the smith's messages.
static func plain_name(def: ItemDef) -> String:
	if def == null:
		return ""
	var mods := def.mods.with_plus(0) if def.mods != null else null
	return ItemForge.name_for(def.base(), mods)


static func _outcome(stash_records: Array) -> Dictionary:
	return {"reason": "", "stash": stash_records.duplicate(true), "gold": 0, "scrap": 0, "success": false,
		"level": 0, "def": null}


# The record at [param source] / [param slot]: {"list": the records array it lives in, "index", "record"}, or {}.
static func _find(profile: PlayerProfile, stash: Array, source: StringName, slot: int) -> Dictionary:
	if profile == null:
		return {}
	var list: Array = []
	var key := ""
	match source:
		SOURCE_WORN:
			list = profile.equipment
			key = String(Enums.slot_key(slot))
			if key.is_empty():
				return {}
		SOURCE_BAG:
			list = profile.bag
		SOURCE_STASH:
			list = stash
		_:
			return {}
	for i: int in list.size():
		var record: Variant = list[i]
		if not (record is Dictionary):
			continue
		var matches := str((record as Dictionary).get("slot", "")) == key if source == SOURCE_WORN \
				else int((record as Dictionary).get("slot", -1)) == slot
		if matches:
			return {"list": list, "index": i, "record": record}
	return {}


# Rewrites [param record]'s record keys for [param def] (its "props", "plus" and "q"), keeping its slot, id and count.
static func _rewrite(record: Dictionary, def: ItemDef) -> void:
	record.erase(ItemMods.KEY_PROPS)
	record.erase(ItemMods.KEY_PLUS)
	record.erase(ItemMods.KEY_QUALITY)
	record.merge(ItemForge.record_keys(def))


static func _add_target(out: Array[Dictionary], source: StringName, slot: int, record: Dictionary,
		resolve: Callable) -> void:
	var def := ItemForge.from_record(record, resolve)
	if def == null or not SmithRules.is_gear(def):
		return
	out.append({"source": source, "slot": slot, "def": def, "record": record.duplicate(true)})


static func _by_slot(records: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for record: Variant in records:
		if record is Dictionary:
			out.append(record)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("slot", -1)) < int(b.get("slot", -1)))
	return out
