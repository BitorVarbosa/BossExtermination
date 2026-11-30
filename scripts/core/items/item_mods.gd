class_name ItemMods
extends RefCounted
## One item's own state on top of its content definition (DECISIONS SM13, SM15; ARCHITECTURE §26.3): the properties
## it rolled with their tiers, its smith level, and the property records whose ids no longer resolve (kept and written
## back, S1). Content items are shared and never changed, so a rolled item is a per-item ItemDef (ItemForge) that holds
## one of these; the save stores it as the record keys "props" and "plus" beside the base item's id.
##
## Treat an instance as immutable once an ItemDef holds it: upgrades build a copy ([method with_plus]).

## The record key of the properties.
const KEY_PROPS := "props"
## The record key of the smith level.
const KEY_PLUS := "plus"
## The highest level a record may hold (SM13 clamps above).
const MAX_PLUS := 5
## Addition (milestone 22 step 4, DECISIONS LV32): the record key of the quality (0 Basic to 9 Divine; absent =
## Basic).
const KEY_QUALITY := "q"
## Addition (LV16): the highest quality a record may hold (Divine's index; clamped above).
const MAX_QUALITY := 9

## The known properties, prefix first, parallel to [member tiers].
var properties: Array[PropertyDef] = []
## Each property's tier, 1 to 5.
var tiers: PackedInt32Array = PackedInt32Array()
## The smith level, 0 to 5.
var plus: int = 0
## Property records ([code]{"id", "tier"}[/code]) whose ids did not resolve, as read (cleaned).
var unknown: Array = []
## Addition (LV16): the quality, an Enums.Quality value (0 Basic to 9 Divine).
var quality: int = 0
## BE phase B2 (GDD §9.5): the item level of a BE gear item rolled above level 1 (0 = none: a DD item, or a BE item at
## its content level 1). ItemLevel.forge sets it; it is part of the item's identity ([method key]).
var item_level: int = 0


## True when it holds nothing at all (no property, no level, no unknown record, Basic): such an item is plain.
func is_plain() -> bool:
	return properties.is_empty() and plus <= 0 and unknown.is_empty() and quality <= 0 and item_level <= 1


## The sum of the known properties' tiers (the value rule, SM11).
func tier_sum() -> int:
	var total := 0
	for tier: int in tiers:
		total += tier
	return total


## True when a known property has [param affix] (a PropertyDef.Affix).
func has_affix(affix: int) -> bool:
	for prop: PropertyDef in properties:
		if prop != null and int(prop.affix) == affix:
			return true
	return false


## The tier of the known property [param index] (1..5).
func tier_at(index: int) -> int:
	return tiers[index] if index >= 0 and index < tiers.size() else 1


## A canonical text of everything it holds, so equal mods give equal keys (SM15's "the same item").
func key() -> String:
	var parts := PackedStringArray()
	for i: int in properties.size():
		var prop := properties[i]
		parts.append("%s:%d" % [String(prop.id) if prop != null else "", tier_at(i)])
	for record: Variant in unknown:
		parts.append("?" + JSON.stringify(record))
	var text := "%s|+%d" % [",".join(parts), plus]
	# Addition (LV16): two qualities of one base are two items.
	if quality > 0:
		text += "|q%d" % quality
	# BE phase B2: two item levels of one base are two items.
	if item_level > 1:
		text += "|L%d" % item_level
	return text


## The record keys of SM13: [code]{"props": [{"id", "tier"}...], "plus": n}[/code], each only when it has a value; the
## unknown records follow the known ones.
func to_record_keys() -> Dictionary:
	var out := {}
	var props: Array = []
	for i: int in properties.size():
		var prop := properties[i]
		if prop != null:
			props.append({"id": String(prop.id), "tier": tier_at(i)})
	for record: Variant in unknown:
		props.append(PlayerProfile.clean_value(record))
	if not props.is_empty():
		out[KEY_PROPS] = props
	if plus > 0:
		out[KEY_PLUS] = plus
	# Addition (LV32): the quality above Basic.
	if quality > 0:
		out[KEY_QUALITY] = quality
	return out


## A copy at smith level [param level] (clamped to 0..5).
func with_plus(level: int) -> ItemMods:
	var copy := duplicate_mods()
	copy.plus = clampi(level, 0, MAX_PLUS)
	return copy


## An independent copy.
func duplicate_mods() -> ItemMods:
	var copy := ItemMods.new()
	copy.properties = properties.duplicate()
	copy.tiers = tiers.duplicate()
	copy.plus = plus
	copy.unknown = unknown.duplicate(true)
	copy.quality = quality
	copy.item_level = item_level
	return copy


## Addition (LV16): a copy at quality [param q] (clamped to 0..[constant MAX_QUALITY]).
func with_quality(q: int) -> ItemMods:
	var copy := duplicate_mods()
	copy.quality = clampi(q, 0, MAX_QUALITY)
	return copy


## Adds [param prop] at [param tier] (clamped to 1..5).
func add(prop: PropertyDef, tier: int) -> void:
	if prop == null:
		return
	properties.append(prop)
	tiers.append(clampi(tier, 1, PropertyDef.TIERS))


## The mods of a save record (SM13): its "props" (each id resolved with [param resolve], [code]func(id: StringName)
## -> Definition[/code]; a result that is not a PropertyDef keeps the record in [member unknown]) and its "plus",
## tiers clamped to 1..5 and the level to 0..5. Null for a plain record (no "props", no "plus" above 0).
static func from_record(record: Dictionary, resolve: Callable) -> ItemMods:
	if record == null:
		return null
	var mods := ItemMods.new()
	var raw_props: Variant = record.get(KEY_PROPS)
	if raw_props is Array:
		for entry: Variant in (raw_props as Array):
			if not (entry is Dictionary):
				continue
			var prop_id := str((entry as Dictionary).get("id", ""))
			var found: Variant = resolve.call(StringName(prop_id)) if resolve.is_valid() and not prop_id.is_empty() \
					else null
			if found is PropertyDef:
				mods.add(found as PropertyDef, _int((entry as Dictionary).get("tier", 1), 1))
			else:
				mods.unknown.append(PlayerProfile.clean_value(entry))
	mods.plus = clampi(_int(record.get(KEY_PLUS, 0), 0), 0, MAX_PLUS)
	# Addition (LV32): "q", absent for Basic, so a version-10 record reads unchanged.
	mods.quality = clampi(_int(record.get(KEY_QUALITY, 0), 0), 0, MAX_QUALITY)
	return null if mods.is_plain() else mods


## The key of [param def]'s mods ("" for a plain item or null).
static func key_of(def: ItemDef) -> String:
	if def == null or def.mods == null or def.mods.is_plain():
		return ""
	return def.mods.key()


## True when [param a] and [param b] are the same item (SM15): the same resource, or the same base id and the same
## mods. Stacking, piles, counts and the Market's lines use it.
static func same_item(a: ItemDef, b: ItemDef) -> bool:
	if a == null or b == null:
		return false
	if a == b:
		return true
	var base_a := a.base()
	var base_b := b.base()
	if base_a != base_b and (base_a.id == &"" or base_a.id != base_b.id):
		return false
	return key_of(a) == key_of(b)


static func _int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float and is_finite(value):
		return int(value)
	return fallback
