class_name HeroGearOps
extends RefCounted
## The hero's own gear between runs (DECISIONS BG1 to BG5; ARCHITECTURE §44.2): pure functions over a profile and the
## shared stash records, which the menu's Gear screen runs through SaveService (one atomic write each, never during a
## run). Before them the only way to change the hero's gear or to reach the stash with it was a random dungeon's first
## floor and a leave (the user's report of 2026-11-12). The rules are the run's (G20 to G25): the hero's slot rules and
## requirements, displaced items back to the bag (the first into the freed slot), nothing ever destroyed; but every
## change is free and saved at once, as the Guild's member sheet does for a member (GU26).
##
## Each command builds scratch inventories from the records ([method rooms]), changes them, and writes the profile's
## bag and equipment only on success; the outcome's [code]"stash"[/code] are the stash records to write. Records whose
## ids no longer resolve are kept after the placed ones (DECISIONS S1), so a command never loses them.

## The hero's bag as a source or a target.
const SOURCE_BAG := RosterOps.SOURCE_BAG
## The shared stash as a source or a target.
const SOURCE_STASH := RosterOps.SOURCE_STASH
## The refusal of a move from an empty slot.
const NOTHING_THERE_REASON := "There is nothing there."
## The refusal of a source or a target that is neither the bag nor the stash.
const NO_SLOT_REASON := "There is no such slot."
## The refusal of a move of part of a stack onto another item (as the run's).
const SWAP_REASON := "Move the whole stack to swap it."
## The refusal of a drop onto a full stack of the same item (as the run's).
const STACK_FULL_REASON := "That stack is full."
## The bag's full refusal (as the run's, UI_DESIGN 6.12).
const BAG_FULL_REASON := "Your bag is full."
## The refusal of putting gold back into the stash (DECISIONS GU2: the bag never holds it).
const GOLD_REASON := "Gold goes to the treasury, never back to the stash."


## Puts one item of [param source] slot [param source_slot] on the hero, in [param slot] (an Enums.EquipSlot, -1 = its
## first free legal slot, else its first legal one), by the run's rules (Equipment.can_equip; the requirement of
## [method need]). What it displaces goes back to the freed source slot first, then the source, then the other
## inventory. Returns [code]{"reason": String, "stash": Array, "def": ItemDef, "displaced": Array[ItemDef]}[/code];
## nothing changes on a refusal.
static func equip(profile: PlayerProfile, stash_records: Array, source: StringName, source_slot: int, slot: int,
		resolve: Callable, limits: InventoryLimits, game: GameConfig = null) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records, "def": null, "displaced": [] as Array[ItemDef]}
	if profile == null or (source != SOURCE_BAG and source != SOURCE_STASH):
		outcome["reason"] = NO_SLOT_REASON
		return outcome
	var room := rooms(profile, stash_records, resolve, limits)
	var from: Inventory = room[source]
	var stack := from.stack_at(source_slot) if source_slot >= 0 and source_slot < from.capacity else null
	if stack == null or stack.def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		dispose_rooms(room)
		return outcome
	var def := stack.def
	var gear := Equipment.new(null)
	var unplaced := gear.from_records(profile.equipment, resolve)
	var reason := gear.can_equip(def, slot)
	if reason.is_empty():
		reason = need(profile, def, game)
	if reason.is_empty():
		var displaced := gear.displaced_items(def, slot)
		from.remove_from(source_slot, 1)
		var freed := source_slot if from.stack_at(source_slot) == null else -1
		var left := 0
		for i: int in displaced.size():
			if i == 0 and freed >= 0:
				from.place(ItemStack.new(displaced[i], 1), freed)
				continue
			left += _stow(room, _order_from(source), displaced[i], 1)
		if left > 0:
			reason = "Make room for %s first." % _items_text(left)
		else:
			gear.equip(def, slot)
			var records := gear.to_records()
			records.append_array(unplaced)
			profile.equipment = records
			_write_back(profile, room, outcome)
			outcome["def"] = def
			outcome["displaced"] = displaced
	outcome["reason"] = reason
	gear.dispose()
	dispose_rooms(room)
	return outcome


## Takes off what the hero wears in [param slot] (an Enums.EquipSlot; a hand blocked by a two-hander stands for it)
## into [param target] slot [param target_slot] when that slot is empty, else the target's first room, else the other
## inventory's. Returns [code]{"reason", "stash", "def", "to": StringName}[/code] ([code]"to"[/code]: where it
## went); nothing changes on a refusal ("Make room for 1 item first.").
static func unequip(profile: PlayerProfile, stash_records: Array, slot: int, target: StringName, target_slot: int,
		resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records, "def": null, "to": &""}
	if profile == null or (target != SOURCE_BAG and target != SOURCE_STASH):
		outcome["reason"] = NO_SLOT_REASON
		return outcome
	var gear := Equipment.new(null)
	var unplaced := gear.from_records(profile.equipment, resolve)
	var holder := gear.holder_slot(slot) if slot >= 0 and slot < Equipment.SLOT_COUNT else -1
	var def := gear.item_in(holder) if holder >= 0 else null
	if def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		gear.dispose()
		return outcome
	var room := rooms(profile, stash_records, resolve, limits)
	var into: Inventory = room[target]
	var to := &""
	if target_slot >= 0 and target_slot < into.capacity and into.stack_at(target_slot) == null:
		into.place(ItemStack.new(def, 1), target_slot)
		to = target
	else:
		for key: StringName in _order_from(target):
			if (room[key] as Inventory).add(def, 1) == 0:
				to = key
				break
	if to == &"":
		outcome["reason"] = "Make room for %s first." % _items_text(1)
	else:
		gear.unequip(holder)
		var records := gear.to_records()
		records.append_array(unplaced)
		profile.equipment = records
		_write_back(profile, room, outcome)
		outcome["def"] = def
		outcome["to"] = to
	gear.dispose()
	dispose_rooms(room)
	return outcome


## Moves the item worn in [param from_slot] to [param to_slot] of the same category (the other hand, the other ring),
## swapping with its occupant (Equipment.can_move, move). Returns [code]{"reason", "stash"}[/code].
static func move_worn(profile: PlayerProfile, stash_records: Array, from_slot: int, to_slot: int,
		resolve: Callable) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records}
	if profile == null:
		outcome["reason"] = NO_SLOT_REASON
		return outcome
	var gear := Equipment.new(null)
	var unplaced := gear.from_records(profile.equipment, resolve)
	var reason := gear.can_move(from_slot, to_slot)
	if reason.is_empty() and gear.move(from_slot, to_slot) >= 0:
		var records := gear.to_records()
		records.append_array(unplaced)
		profile.equipment = records
	outcome["reason"] = reason
	gear.dispose()
	return outcome


## Moves [param count] items (-1 = the whole stack) of [param from] slot [param from_slot] to [param to] slot
## [param to_slot] (-1 = anywhere: a merge, then the first empty slot). Inside one inventory it is the bag's move (into
## an empty slot, a merge, else a swap; [param to_slot] needed); across, the run's stash transfer (a partial fit moves
## what fits and says what stayed in [code]"note"[/code]). Gold taken from the stash goes to the treasury
## ([member PlayerProfile.gold], DECISIONS GU2), never the bag. Returns [code]{"reason", "stash", "moved": int,
## "def": ItemDef, "note": String, "gold": int}[/code]; nothing changes on a refusal.
static func move(profile: PlayerProfile, stash_records: Array, from: StringName, from_slot: int, to: StringName,
		to_slot: int, count: int, resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records, "moved": 0, "def": null, "note": "", "gold": 0}
	if profile == null or not (from in [SOURCE_BAG, SOURCE_STASH]) or not (to in [SOURCE_BAG, SOURCE_STASH]):
		outcome["reason"] = NO_SLOT_REASON
		return outcome
	var room := rooms(profile, stash_records, resolve, limits)
	var source: Inventory = room[from]
	var target: Inventory = room[to]
	var stack := source.stack_at(from_slot) if from_slot >= 0 and from_slot < source.capacity else null
	if stack == null or stack.def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		dispose_rooms(room)
		return outcome
	var def := stack.def
	outcome["def"] = def
	var wanted := stack.count if count < 0 else mini(count, stack.count)
	if to_slot >= target.capacity or (from == to and to_slot < 0):
		outcome["reason"] = NO_SLOT_REASON
	elif from == to:
		if to_slot != from_slot:
			source.move(from_slot, to_slot)
		outcome["moved"] = wanted
		_write_back(profile, room, outcome)
	elif def.is_currency and from == SOURCE_STASH:
		var taken := source.remove_from(from_slot, maxi(1, wanted))
		profile.gold += taken.count if taken != null else 0
		outcome["gold"] = taken.count if taken != null else 0
		outcome["moved"] = outcome["gold"]
		_write_back(profile, room, outcome)
	elif def.is_currency:
		outcome["reason"] = GOLD_REASON
	elif wanted < 1:
		outcome["reason"] = "Choose how many to move."
	else:
		# A drop onto the stash's gold never swaps it into the bag (GU2): the item goes to the first room instead.
		var dest := target.stack_at(to_slot) if to_slot >= 0 else null
		if dest != null and dest.def != null and dest.def.is_currency:
			to_slot = -1
		var amount := source.transfer(from_slot, wanted, target, to_slot)
		if amount <= 0:
			outcome["reason"] = _refusal(target, to, to_slot, def, wanted >= stack.count)
		else:
			outcome["moved"] = amount
			if amount < wanted:
				var why := full_reason(target, to) if to_slot < 0 else STACK_FULL_REASON
				var where := "in the stash" if from == SOURCE_STASH else "in your bag"
				var left: Array[Dictionary] = [{ItemPiles.KEY_DEF: def, ItemPiles.KEY_COUNT: wanted - amount}]
				outcome["note"] = "%s: %s stays %s." % [why.trim_suffix("."), ItemPiles.list_text(left), where]
			_write_back(profile, room, outcome)
	dispose_rooms(room)
	return outcome


## Sorts [param source] (the bag or the stash) in the run's order (Inventory.sort). Returns [code]{"reason",
## "stash"}[/code].
static func sort(profile: PlayerProfile, stash_records: Array, source: StringName, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records}
	if profile == null or not (source in [SOURCE_BAG, SOURCE_STASH]):
		outcome["reason"] = NO_SLOT_REASON
		return outcome
	var room := rooms(profile, stash_records, resolve, limits)
	(room[source] as Inventory).sort()
	_write_back(profile, room, outcome)
	dispose_rooms(room)
	return outcome


## Why the hero of [param profile] can't wear [param def] ("Requires level 20.", "Requires Strength 27."), or "": its
## level and base attributes between runs (Requirements.hero_attributes) against the item's need; "" without
## [param game]'s gear rules.
static func need(profile: PlayerProfile, def: ItemDef, game: GameConfig) -> String:
	if profile == null or def == null or game == null or game.gear == null:
		return ""
	return Requirements.reason(Requirements.hero_attributes(profile, game), maxi(1, profile.level), def, game.gear)


## The refusal of a full [param target] ([param key] the bag or the stash): "Your bag is full." or "The stash is full
## (50/50)." (the run's words).
static func full_reason(target: Inventory, key: StringName) -> String:
	if key == SOURCE_STASH:
		return "The stash is full (%d/%d)." % [target.used_slots(), target.capacity]
	return BAG_FULL_REASON


## Scratch inventories of the hero's bag and the stash built from the records: [code]{SOURCE_BAG: Inventory,
## SOURCE_STASH: Inventory, &"bag_unplaced": Array, &"stash_unplaced": Array}[/code] (the records each could not
## place). Free them with [method dispose_rooms].
static func rooms(profile: PlayerProfile, stash_records: Array, resolve: Callable,
		limits: InventoryLimits) -> Dictionary:
	var bag := Inventory.new(limits.bag_slots if limits != null else 25)
	var stash := Inventory.new(limits.stash_slots if limits != null else 50)
	return {SOURCE_BAG: bag, SOURCE_STASH: stash, &"bag_unplaced": bag.from_records(profile.bag, resolve),
		&"stash_unplaced": stash.from_records(stash_records, resolve)}


## Frees the scratch inventories of [method rooms].
static func dispose_rooms(room: Dictionary) -> void:
	(room[SOURCE_BAG] as Inventory).dispose()
	(room[SOURCE_STASH] as Inventory).dispose()


# Writes the scratch bag into the profile and the scratch stash into the outcome, each with its unplaced records after.
static func _write_back(profile: PlayerProfile, room: Dictionary, outcome: Dictionary) -> void:
	var bag := (room[SOURCE_BAG] as Inventory).to_records()
	bag.append_array(room[&"bag_unplaced"])
	profile.bag.assign(bag)
	var stash := (room[SOURCE_STASH] as Inventory).to_records()
	stash.append_array(room[&"stash_unplaced"])
	outcome["stash"] = stash


# [param first], then the other inventory.
static func _order_from(first: StringName) -> Array[StringName]:
	return [first, SOURCE_STASH if first == SOURCE_BAG else SOURCE_BAG]


# Adds [param count] of [param def] to [param room]'s inventories in [param order]; returns what did not fit.
static func _stow(room: Dictionary, order: Array[StringName], def: ItemDef, count: int) -> int:
	var left := count
	for key: StringName in order:
		if left <= 0:
			break
		left = (room[key] as Inventory).add(def, left)
	return left


# The refusal of a transfer that moved nothing (the run's RunSession._transfer wording).
static func _refusal(target: Inventory, key: StringName, to_slot: int, def: ItemDef, whole: bool) -> String:
	if to_slot >= 0:
		var dest := target.stack_at(to_slot)
		if dest != null and not Inventory.same_item(dest.def, def):
			return SWAP_REASON if not whole else full_reason(target, key)
		if dest != null:
			return STACK_FULL_REASON
	return full_reason(target, key)


static func _items_text(count: int) -> String:
	return "1 item" if count == 1 else "%d items" % count
