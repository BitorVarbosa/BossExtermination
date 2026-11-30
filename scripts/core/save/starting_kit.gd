class_name StartingKit
extends RefCounted
## Grants a class's starting kit into a new profile, once, at creation (DECISIONS S2, AT18), replacing Unity's
## StartingGearGranted flag, which ignored a profile's stored items on its first run and then overwrote them
## (saving_menus spec Q10). The kit becomes plain save records, so the first run restores it like any other profile.
##
## Placement, in [member HeroClassDef.starting_items] order: an equippable item goes to the first legal free slot of
## its category (MAIN_HAND: right hand; OFF_HAND: left hand; EITHER_HAND: right hand if free, else left hand;
## TWO_HANDED: right hand, with both hands free; RING: left ring, then right ring; every other category: its own
## slot); everything else, and an equippable item without a free legal slot, fills the bag like Inventory.add (tops
## up a stack of the same item, then the first free slot); a currency item adds one coin to the treasury instead
## (DECISIONS GU2). Starting skills become known skills. With the Adventurer's kit (AT19) this gives right hand Sword,
## left hand Fire Staff, chest Ironweave Vest, five bag stacks, Treasury 1 and Guard (turns_run spec §4.3).


## Grants [param hero_class]'s kit into [param profile] (normally fresh, but existing records are respected) and
## returns the ids of the starting items that found no room (empty when everything fit; each one is also reported
## with push_warning, since only a content error can cause it). Changed by DECISIONS AT18 (ARCHITECTURE §36.4): a null
## [param hero_class] grants the profile's own class (HeroRules.class_of: "" reads as the Adventurer), and a config
## without classes grants the loadout's lists. The profile's class id is not written here (SaveManager.create_profile
## sets it).
static func grant(profile: PlayerProfile, game: GameConfig, hero_class: HeroClassDef = null) -> PackedStringArray:
	var dropped := PackedStringArray()
	if profile == null or game == null or game.loadout == null:
		return dropped
	if hero_class == null:
		hero_class = HeroRules.class_of(game, profile.hero_class)
	var bag_slots := game.limits.bag_slots if game.limits != null else InventoryLimits.new().bag_slots
	var taken := {}
	for entry: Dictionary in profile.equipment:
		taken[str(entry.get("slot", ""))] = true
	for item: ItemDef in HeroRules.kit_items(game, hero_class):
		if item == null:
			continue
		var item_id := String(item.id)
		if item_id.is_empty():
			push_warning("StartingKit: a starting item has no id; it was skipped.")
			continue
		if item.is_currency:
			profile.gold += 1
			continue
		var equippable := item.equippable()
		if equippable != null:
			var slot := _free_slot(equippable.category, taken)
			if not slot.is_empty():
				profile.equipment.append({"slot": slot, "item": item_id})
				taken[slot] = true
				if equippable.category == Enums.SlotCategory.TWO_HANDED:
					taken[String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))] = true
				continue
		if not _add_to_bag(profile, item, bag_slots):
			dropped.append(item_id)
			push_warning("StartingKit: no room for the starting item %s." % item_id)
	profile.equipment.sort_custom(_by_slot_order)
	for skill: SkillDef in HeroRules.kit_skills(game, hero_class):
		if skill == null or String(skill.id).is_empty():
			continue
		if not profile.known_skills.has(String(skill.id)):
			profile.known_skills.append(String(skill.id))
	return dropped


## The save keys of the slots a [param category] item may use, in preference order (DECISIONS G23).
static func slots_for(category: int) -> Array[String]:
	var slots: Array[int] = []
	match category:
		Enums.SlotCategory.MAIN_HAND, Enums.SlotCategory.TWO_HANDED:
			slots = [Enums.EquipSlot.RIGHT_HAND]
		Enums.SlotCategory.OFF_HAND:
			slots = [Enums.EquipSlot.LEFT_HAND]
		Enums.SlotCategory.EITHER_HAND:
			slots = [Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND]
		Enums.SlotCategory.RING:
			slots = [Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING]
		Enums.SlotCategory.HEAD:
			slots = [Enums.EquipSlot.HEAD]
		Enums.SlotCategory.CHEST:
			slots = [Enums.EquipSlot.CHEST]
		Enums.SlotCategory.CAPE:
			slots = [Enums.EquipSlot.CAPE]
		Enums.SlotCategory.NECKLACE:
			slots = [Enums.EquipSlot.NECKLACE]
		Enums.SlotCategory.GLOVES:
			slots = [Enums.EquipSlot.GLOVES]
		Enums.SlotCategory.BOOTS:
			slots = [Enums.EquipSlot.BOOTS]
	var keys: Array[String] = []
	for slot: int in slots:
		keys.append(String(Enums.slot_key(slot)))
	return keys


static func _free_slot(category: int, taken: Dictionary) -> String:
	if category == Enums.SlotCategory.TWO_HANDED:
		var right := String(Enums.slot_key(Enums.EquipSlot.RIGHT_HAND))
		var left := String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))
		return right if not taken.has(right) and not taken.has(left) else ""
	for key: String in slots_for(category):
		if not taken.has(key):
			return key
	return ""


## Adds one [param item] to the bag records: tops up a stack of the same item below its max stack, else takes the
## lowest free slot below [param capacity]. False when there is no room.
static func _add_to_bag(profile: PlayerProfile, item: ItemDef, capacity: int) -> bool:
	var item_id := String(item.id)
	var max_stack := item.max_stack()
	var used := {}
	for entry: Dictionary in profile.bag:
		used[int(entry.get("slot", -1))] = true
		if str(entry.get("item", "")) == item_id and int(entry.get("count", 0)) < max_stack:
			entry["count"] = int(entry.get("count", 0)) + 1
			return true
	for slot: int in capacity:
		if not used.has(slot):
			profile.bag.append({"slot": slot, "item": item_id, "count": 1})
			profile.bag.sort_custom(_by_bag_slot)
			return true
	return false


static func _by_slot_order(a: Dictionary, b: Dictionary) -> bool:
	var slot_a := Enums.slot_from_key(StringName(str(a.get("slot", ""))))
	var slot_b := Enums.slot_from_key(StringName(str(b.get("slot", ""))))
	return slot_a < slot_b


static func _by_bag_slot(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("slot", -1)) < int(b.get("slot", -1))
