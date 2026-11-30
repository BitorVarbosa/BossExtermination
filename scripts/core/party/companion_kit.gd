class_name CompanionKit
extends RefCounted
## Builds new members (DECISIONS GU5, GU7, GU16): the record of an archetype at a level, with its points spent by its
## focus, its starting items in their slots and its belt filled. Pure functions over content; the applicant board and
## tests use them.


## A new member: [param archetype] at [param level] with [param focus] (null = the archetype's first),
## [param member_trait] (may be null), the body [param body_id], the name [param member_name] and the uid
## [param uid]; its (level − 1) × [param per_level] points are spent by the focus (two a level, like the hero:
## DECISIONS AT20; the applicant board passes GuildConfig.points_per_level), its kit is equipped and
## its belt filled; a trait with its own potion threshold (Cautious) sets the record's belt threshold (GU9's phase-3
## note). [param signed_on] is the record's date (YYYY-MM-DD; "" for an applicant not signed yet).
static func new_record(archetype: CompanionArchetypeDef, focus: FocusBuildDef, member_trait: TraitDef, body_id: String,
		member_name: String, level: int, uid: String, signed_on: String = "",
		per_level: int = PointAllocator.DEFAULT_PER_LEVEL) -> CompanionRecord:
	var member := CompanionRecord.new()
	member.uid = uid
	member.name = member_name
	member.body_id = body_id
	member.level = maxi(1, level)
	member.signed_level = member.level
	if archetype != null:
		member.archetype_id = String(archetype.id)
		var build := focus if focus != null else archetype.focus("")
		member.focus_id = String(build.id) if build != null else ""
		PointAllocator.spend(member, build, (member.level - 1) * maxi(0, per_level))
		equip_kit(member, archetype)
	member.trait_id = String(member_trait.id) if member_trait != null else ""
	if member_trait != null and member_trait.potion_threshold >= 0.0:
		member.behaviour["potion_pct"] = roundi(member_trait.potion_threshold * 100.0)
	member.record["signed_on"] = signed_on
	return member


## Puts [param archetype]'s starting items in [param member]'s free legal slots (StartingKit.slots_for; a two-handed
## item takes the right hand with both hands free) and its belt items in the belt's slots, one per entry. An item
## without a free slot is left out (only a content error can cause it, reported with push_warning).
static func equip_kit(member: CompanionRecord, archetype: CompanionArchetypeDef) -> void:
	if member == null or archetype == null:
		return
	var taken := {}
	for entry: Dictionary in member.equipment:
		taken[str(entry.get("slot", ""))] = true
	for item: ItemDef in archetype.starting_items:
		if item == null or item.equippable() == null:
			continue
		var category := item.equippable().category
		var slot := _free_slot(category, taken)
		if slot.is_empty():
			push_warning("CompanionKit: no free slot for %s in %s's kit." % [item.id, archetype.id])
			continue
		member.equipment.append({"slot": slot, "item": String(item.id)})
		taken[slot] = true
		if category == Enums.SlotCategory.TWO_HANDED:
			taken[String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))] = true
	for item: ItemDef in archetype.belt_items:
		if item == null:
			continue
		var stacked := false
		for entry: Dictionary in member.belt:
			if str(entry["item"]) == String(item.id) and int(entry["count"]) < item.max_stack():
				entry["count"] = int(entry["count"]) + 1
				stacked = true
				break
		if not stacked:
			member.belt.append({"slot": member.belt.size(), "item": String(item.id), "count": 1})


## Addition (milestone 22 step 6, DECISIONS LV28; ARCHITECTURE §41.4, M18): gives [param member]'s worn kit (the items
## [method equip_kit] put on from [param archetype]'s starting items) the quality of its level (ItemQuality.for_level:
## Fine from level 10, Superior from 20, ...), each piece stepped down a quality at a time while the member's base
## attributes (Requirements.member_attributes) would not meet its need, so a member always wears its kit (LV17); a
## piece no quality fits stays Basic. Written as each equipment record's "q" (LV32). Its belt (potions and food) has no
## quality. Nothing without [param game]'s gear rules or below the first quality's level. As built: applicants (the
## board) and grateful prisoners (built as applicants are, EN8) take it; tests' and tools' records stay Basic.
static func set_kit_quality(member: CompanionRecord, archetype: CompanionArchetypeDef, game: GameConfig,
		guild: GuildConfig) -> void:
	if member == null or archetype == null or game == null or game.gear == null:
		return
	var top := ItemQuality.for_level(member.level, game.gear)
	if top <= 0:
		return
	var attributes := Requirements.member_attributes(member, game, guild)
	for entry: Dictionary in member.equipment:
		var def := _kit_item(archetype, str(entry.get("item", "")))
		if def == null:
			continue
		for q: int in range(top, 0, -1):
			var at := ItemForge.with_quality(def, q, game.smith)
			if Requirements.reason(attributes, member.level, at, game.gear).is_empty():
				entry[ItemMods.KEY_QUALITY] = q
				break


# [param archetype]'s starting item of id [param item_id] (null for none).
static func _kit_item(archetype: CompanionArchetypeDef, item_id: String) -> ItemDef:
	for item: ItemDef in archetype.starting_items:
		if item != null and String(item.id) == item_id:
			return item
	return null


static func _free_slot(category: int, taken: Dictionary) -> String:
	if category == Enums.SlotCategory.TWO_HANDED:
		var right := String(Enums.slot_key(Enums.EquipSlot.RIGHT_HAND))
		var left := String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))
		return right if not taken.has(right) and not taken.has(left) else ""
	for key: String in StartingKit.slots_for(category):
		if not taken.has(key):
			return key
	return ""
