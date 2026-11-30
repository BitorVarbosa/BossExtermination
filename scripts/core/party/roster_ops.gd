class_name RosterOps
extends RefCounted
## The roster commands outside a run (DECISIONS GU15, GU16, GU17; ARCHITECTURE §20.7, §20.11) as pure functions over a
## profile and the shared stash records: signing an applicant, releasing a member (its gear to the hero's bag, then the
## stash, or a refusal when they lack the room: items are never destroyed, G21), the day's board as this profile took
## it, and phase 2's Learning or Holding, recovery and retraining (their fees kept for the next ledger entry).
## SaveService applies them to a candidate document and writes it, so a refusal changes nothing.

## The refusal of a signing with a full roster and nobody leaving (UI_DESIGN 13.5 opens Make room instead).
const ROSTER_FULL_REASON := "Your roster is full: choose who leaves."
## The refusal of an applicant this profile already signed today.
const TAKEN_REASON := "You already signed this applicant today."
## The refusal of a command on a member that is not on the roster.
const UNKNOWN_MEMBER_REASON := "That member is not in your guild."
## The refusal of an applicant whose uid is already on the roster.
const ALREADY_MEMBER_REASON := "That member is already in your guild."
## The refusal of a growth that is neither Learning nor Holding.
const GROWTH_REASON := "A member is either learning or holding."
## The refusal of a retraining by potion without a Potion of Respec in the bag or the stash.
const NO_POTION_REASON := "You have no Potion of Respec in your bag or the stash."
## Proposed addition (GU26, phase 3): the hero's bag as a gear source.
const SOURCE_BAG := &"bag"
## Proposed addition: the shared stash as a gear source.
const SOURCE_STASH := &"stash"
## Proposed addition: the refusal of a gear move from an empty slot.
const NOTHING_THERE_REASON := "There is nothing there."
## Proposed addition: the refusal of an item that is neither gear nor a consumable a member uses.
const NOT_WEARABLE_REASON := "A member can't wear that or carry it on the belt."
## Proposed addition: the refusal of a consumable when the belt has no room for any of it.
const BELT_FULL_REASON := "The belt is full."
## Proposed addition: the refusal of a behaviour outside the sheet's steppers.
const BEHAVIOUR_REASON := "That behaviour is not available."
## Proposed addition (UI_DESIGN 13.6): the sheet's default orders, stances and potion thresholds, in stepper order.
const BEHAVIOUR_ORDERS := ["follow", "hold"]
const BEHAVIOUR_STANCES := ["defensive", "aggressive", "passive"]
const POTION_STEPS := [35, 50, 25]


## The board indexes [param profile] signed on the day [param day_key] (yyyymmdd); empty on another day.
static func taken_today(profile: PlayerProfile, day_key: String) -> Array[int]:
	var taken: Array[int] = []
	if profile == null or str(profile.guild.get("date", "")) != day_key:
		return taken
	for value: Variant in profile.guild.get("applicants_taken", []):
		taken.append(int(value))
	return taken


## Signs [param record] (an applicant's member, copied) into [param profile]'s roster as board entry [param index] of
## the day [param day_key], dated [param signed_on] (YYYY-MM-DD); "" or the reason (a full roster, an applicant taken
## today, a uid already on the roster). The day's taken list resets on a new day.
static func sign_member(profile: PlayerProfile, record: CompanionRecord, index: int, day_key: String, signed_on: String,
		guild: GuildConfig) -> String:
	if profile == null or record == null:
		return UNKNOWN_MEMBER_REASON
	if taken_today(profile, day_key).has(index):
		return TAKEN_REASON
	if profile.companion(record.uid) != null:
		return ALREADY_MEMBER_REASON
	var cap := guild.roster_cap if guild != null else 6
	if profile.companions.size() >= cap:
		return ROSTER_FULL_REASON
	var member := record.duplicate_deep()
	member.record["signed_on"] = signed_on
	profile.companions.append(member)
	var taken := taken_today(profile, day_key)
	taken.append(index)
	var day := profile.guild.duplicate(true)
	day["date"] = day_key
	day["applicants_taken"] = taken
	profile.guild = PlayerProfile.normalized_guild(day)
	return ""


## Addition (DECISIONS EN9; ARCHITECTURE §32.5): signs the grateful applicant [param uid] (a freed prisoner waiting
## in [param profile]'s grateful list) into the roster, dated [param signed_on] (YYYY-MM-DD), and takes it off the list;
## "" or the reason (an unknown applicant, a uid already on the roster, a full roster). The day's board is untouched.
static func sign_grateful(profile: PlayerProfile, uid: String, signed_on: String, guild: GuildConfig) -> String:
	var record := profile.grateful_record(uid) if profile != null else null
	if record == null:
		return UNKNOWN_MEMBER_REASON
	if profile.companion(uid) != null:
		return ALREADY_MEMBER_REASON
	var cap := guild.roster_cap if guild != null else 6
	if profile.companions.size() >= cap:
		return ROSTER_FULL_REASON
	var member := record.duplicate_deep()
	member.record["signed_on"] = signed_on
	profile.companions.append(member)
	profile.grateful.erase(record)
	return ""


## Where releasing [param uid] would put its gear (its equipment and belt): the hero's bag first, then the stash
## ([param stash_records]), as Inventory.add tops up stacks and fills free slots. Returns [code]{"reason": String,
## "bag": Array[Dictionary], "stash": Array[Dictionary], "to_bag": int, "to_stash": int, "left": int,
## "items": PackedStringArray}[/code]: the new bag and stash records, the item counts that land in each, what does not
## fit (the reason then reads "Make room for 3 items first."), and the gear's item ids. [param resolve] maps an id to
## its ItemDef; gear whose id no longer resolves stays nowhere and is reported in "left". Changes nothing.
static func release_plan(profile: PlayerProfile, stash_records: Array, uid: String, resolve: Callable,
		bag_slots: int, stash_slots: int) -> Dictionary:
	var plan := {"reason": "", "bag": [] as Array[Dictionary], "stash": [] as Array[Dictionary], "to_bag": 0,
		"to_stash": 0, "left": 0, "items": PackedStringArray()}
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		plan["reason"] = UNKNOWN_MEMBER_REASON
		return plan
	var bag := Inventory.new(bag_slots)
	var bag_unplaced := bag.from_records(profile.bag, resolve)
	var stash := Inventory.new(stash_slots)
	var stash_unplaced := stash.from_records(stash_records, resolve)
	var gear: Array[Dictionary] = []
	for entry: Dictionary in member.equipment:
		gear.append({"item": str(entry.get("item", "")), "count": 1})
	for entry: Dictionary in member.belt:
		gear.append({"item": str(entry.get("item", "")), "count": maxi(1, int(entry.get("count", 1)))})
	var items := PackedStringArray()
	for entry: Dictionary in gear:
		var count: int = entry["count"]
		items.append(str(entry["item"]))
		var def: Variant = resolve.call(StringName(str(entry["item"]))) if resolve.is_valid() else null
		if not (def is ItemDef):
			plan["left"] = int(plan["left"]) + count
			continue
		var left := bag.add(def, count)
		plan["to_bag"] = int(plan["to_bag"]) + count - left
		if left > 0:
			var rest := stash.add(def, left)
			plan["to_stash"] = int(plan["to_stash"]) + left - rest
			plan["left"] = int(plan["left"]) + rest
	var bag_records := bag.to_records()
	bag_records.append_array(bag_unplaced)
	var stash_out := stash.to_records()
	stash_out.append_array(stash_unplaced)
	plan["bag"] = bag_records
	plan["stash"] = stash_out
	plan["items"] = items
	bag.dispose()
	stash.dispose()
	if int(plan["left"]) > 0:
		plan["reason"] = "Make room for %s first." % _items_text(int(plan["left"]))
	return plan


## Releases [param uid] from [param profile] (GU16): its gear moves to the bag, then the stash, and it leaves the
## roster and the last party for good; the hero's spouse leaving this way counts as a divorce (DECISIONS MA6). Returns the plan of [method release_plan] (its "stash" are the stash records to
## write); on a refusal nothing changed.
static func release(profile: PlayerProfile, stash_records: Array, uid: String, resolve: Callable, bag_slots: int,
		stash_slots: int) -> Dictionary:
	var plan := release_plan(profile, stash_records, uid, resolve, bag_slots, stash_slots)
	if not str(plan["reason"]).is_empty():
		return plan
	profile.bag.assign(plan["bag"])
	Marriage.on_leaving(profile, uid)
	for i: int in range(profile.companions.size() - 1, -1, -1):
		if profile.companions[i] != null and profile.companions[i].uid == uid:
			profile.companions.remove_at(i)
	profile.party_last.erase(uid)
	return plan


## Sets [param uid]'s growth to [param growth] (GU10, GU17; free at any time outside a run): Learning earns XP, Holding
## keeps its level and wage where they are. "" or the reason; nothing changes on a refusal.
static func set_growth(profile: PlayerProfile, uid: String, growth: StringName) -> String:
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	if growth != CompanionRecord.GROWTH_LEARNING and growth != CompanionRecord.GROWTH_HOLDING:
		return GROWTH_REASON
	member.growth = growth
	return ""


## Pays [param uid]'s recovery fee (GU17: 5L) from the treasury, so the wounded member is ready for the next run; the
## fee joins the next ledger entry (GU18). "" or the reason (not wounded, short of gold); nothing changes on one.
## Addition (DECISIONS HL6): [param percent] of the fee (the infirmary's; GuildHall.recovery_percent).
static func recover(profile: PlayerProfile, uid: String, guild: GuildConfig, percent: int = 100) -> String:
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	if not member.is_wounded():
		return "%s is not wounded." % member.name
	var fee := Payroll.recovery_fee(member, guild, percent)
	if profile.gold < fee:
		return "Recovery costs %d: your treasury holds %d." % [fee, profile.gold]
	profile.gold -= fee
	add_fee(profile, fee)
	member.state = CompanionRecord.STATE_READY
	return ""


## The focus [param member] would retrain to (GU17): its archetype's other focus build, or null without one.
static func other_focus(member: CompanionRecord, guild: GuildConfig) -> FocusBuildDef:
	var archetype := guild.archetype(member.archetype_id) if guild != null and member != null else null
	if archetype == null:
		return null
	var current := archetype.focus(member.focus_id)
	for build: FocusBuildDef in archetype.focus_builds:
		if build != null and build != current:
			return build
	return null


## Where a Potion of Respec (an item with the respec facet) would come from for a retraining: "bag" (the hero's),
## "stash" (the shared stash's [param stash_records]) or "" when neither holds one. [param resolve] maps an id to its
## definition.
static func potion_source(profile: PlayerProfile, stash_records: Array, resolve: Callable) -> String:
	if profile != null and _potion_index(profile.bag, resolve) >= 0:
		return "bag"
	if _potion_index(stash_records, resolve) >= 0:
		return "stash"
	return ""


## Retrains [param uid] to the focus [param focus_id] ("" = its archetype's other focus) and spends every point again
## (GU7, GU17: PointAllocator.respend). It is paid with the fee (10L) from the treasury, which joins the next ledger
## entry, or, with [param potion], with one Potion of Respec from the hero's bag, else [param stash_records]. Returns
## [code]{"reason": String, "stash": Array}[/code] (the stash records to write); nothing changes on a refusal.
static func retrain(profile: PlayerProfile, uid: String, guild: GuildConfig, focus_id: String, potion: bool,
		stash_records: Array, resolve: Callable) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records.duplicate(true)}
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		outcome["reason"] = UNKNOWN_MEMBER_REASON
		return outcome
	var archetype := guild.archetype(member.archetype_id) if guild != null else null
	var target := other_focus(member, guild) if focus_id.is_empty() else null
	if archetype != null and not focus_id.is_empty():
		for build: FocusBuildDef in archetype.focus_builds:
			if build != null and String(build.id) == focus_id:
				target = build
	if archetype == null or target == null:
		outcome["reason"] = "%s has no other focus to learn." % member.name
		return outcome
	if String(target.id) == member.focus_id:
		outcome["reason"] = "%s already follows %s." % [member.name, target.display_name]
		return outcome
	if potion:
		var bag_index := _potion_index(profile.bag, resolve)
		var stash: Array = outcome["stash"]
		var stash_index := _potion_index(stash, resolve) if bag_index < 0 else -1
		if bag_index < 0 and stash_index < 0:
			outcome["reason"] = NO_POTION_REASON
			return outcome
		if bag_index >= 0:
			_use_one(profile.bag, bag_index)
		else:
			_use_one(stash, stash_index)
	else:
		var fee := Payroll.retrain_fee(member, guild)
		if profile.gold < fee:
			outcome["reason"] = "Retraining costs %d: your treasury holds %d." % [fee, profile.gold]
			return outcome
		profile.gold -= fee
		add_fee(profile, fee)
	member.focus_id = String(target.id)
	PointAllocator.respend(member, target)
	return outcome


## Pays [param uid]'s debt in full (GU13's phase-2 note: the runs owed × its bench pay) from the treasury: the runs owed
## go to 0, the member's paid total grows by it, and it joins the next ledger entry's fees. "" or the reason (nothing
## owed, short of gold); nothing changes on one.
static func pay_debt(profile: PlayerProfile, uid: String, guild: GuildConfig) -> String:
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	var debt := Payroll.debt_of(member, guild)
	if member.owed <= 0:
		return "%s is owed nothing." % member.name
	if profile.gold < debt:
		return "The debt is %d: your treasury holds %d." % [debt, profile.gold]
	profile.gold -= debt
	member.owed = 0
	member.record["paid_total"] = int(member.record.get("paid_total", 0)) + debt
	add_fee(profile, debt)
	return ""


## The uids of [param profile]'s members that leave at the next payday (GU13, phase 2: owed for the limit), in roster
## order.
static func debt_leavers(profile: PlayerProfile, guild: GuildConfig) -> PackedStringArray:
	var out := PackedStringArray()
	if profile == null:
		return out
	for member: CompanionRecord in profile.companions:
		if Payroll.leaves_at_payday(member, guild):
			out.append(member.uid)
	return out


## Adds [param amount] to the fees the next ledger entry takes (GU18: [code]profile.guild.fees[/code]).
static func add_fee(profile: PlayerProfile, amount: int) -> void:
	if profile == null or amount <= 0:
		return
	var day := profile.guild.duplicate(true)
	day["fees"] = int(day.get("fees", 0)) + amount
	profile.guild = PlayerProfile.normalized_guild(day)


## Proposed addition (DECISIONS GU26's phase-3 note): puts the item in slot [param source_slot] of the hero's bag
## ([param source] [constant SOURCE_BAG]) or the shared stash ([constant SOURCE_STASH], [param stash_records]) on
## member [param uid]. An equippable goes onto [param slot] (an Enums.EquipSlot, -1 = its first free legal slot, else
## its first legal one) by the hero's slot rules, one copy, and what it displaces goes back to the source, else the
## bag, else the stash; a consumable goes onto the belt ([param belt_slots] slots), topping up its stack or taking the
## first free slot, as much of the stack as fits. Returns [code]{"reason": String, "stash": Array}[/code] (the stash
## records to write); on a refusal (no room, nothing there, an item the member cannot wear or carry) nothing changed.
static func equip_from(profile: PlayerProfile, stash_records: Array, uid: String, source: StringName,
		source_slot: int, resolve: Callable, limits: InventoryLimits, slot: int = -1,
		belt_slots: int = 3, game: GameConfig = null) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records}
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		outcome["reason"] = UNKNOWN_MEMBER_REASON
		return outcome
	if source != SOURCE_BAG and source != SOURCE_STASH:
		outcome["reason"] = NOTHING_THERE_REASON
		return outcome
	var room := _rooms(profile, stash_records, resolve, limits)
	var from: Inventory = room[source]
	var stack := from.stack_at(source_slot) if source_slot >= 0 and source_slot < from.capacity else null
	if stack == null or stack.def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		_dispose_rooms(room)
		return outcome
	var def := stack.def
	if def.equippable() != null:
		outcome["reason"] = _wear(member, room, source, source_slot, slot, resolve, game)
	elif belt_ok(def):
		outcome["reason"] = _carry(member, from, source_slot, resolve, belt_slots)
	else:
		outcome["reason"] = NOT_WEARABLE_REASON
	if str(outcome["reason"]).is_empty():
		profile.bag.assign(_records_of(room, SOURCE_BAG))
		outcome["stash"] = _records_of(room, SOURCE_STASH)
	_dispose_rooms(room)
	return outcome


## Proposed addition (GU26's phase-3 note): takes the item worn in [param slot_key] (Enums.slot_key) off member
## [param uid] into the hero's bag, else the stash. Returns [code]{"reason", "stash"}[/code] as [method equip_from].
static func unequip_to(profile: PlayerProfile, stash_records: Array, uid: String, slot_key: StringName,
		resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records}
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		outcome["reason"] = UNKNOWN_MEMBER_REASON
		return outcome
	var gear := Equipment.new(null)
	var unplaced := gear.from_records(member.equipment, resolve)
	var slot := Enums.slot_from_key(slot_key)
	var def := gear.item_in(slot) if slot >= 0 else null
	if def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		gear.dispose()
		return outcome
	var room := _rooms(profile, stash_records, resolve, limits)
	var left := _stow(room, [SOURCE_BAG, SOURCE_STASH], def, 1)
	if left > 0:
		outcome["reason"] = "Make room for %s first." % _items_text(left)
	else:
		gear.unequip(slot)
		var records := gear.to_records()
		records.append_array(unplaced)
		member.equipment = records
		profile.bag.assign(_records_of(room, SOURCE_BAG))
		outcome["stash"] = _records_of(room, SOURCE_STASH)
	gear.dispose()
	_dispose_rooms(room)
	return outcome


## Proposed addition (GU26's phase-3 note): takes the whole stack in belt slot [param belt_slot] off member
## [param uid] into the hero's bag, else the stash (all of it, or nothing moves). Returns [code]{"reason",
## "stash"}[/code] as [method equip_from].
static func belt_take(profile: PlayerProfile, stash_records: Array, uid: String, belt_slot: int, resolve: Callable,
		limits: InventoryLimits, belt_slots: int = 3) -> Dictionary:
	var outcome := {"reason": "", "stash": stash_records}
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		outcome["reason"] = UNKNOWN_MEMBER_REASON
		return outcome
	var belt := Inventory.new(maxi(1, belt_slots))
	var belt_unplaced := belt.from_records(member.belt, resolve)
	var stack := belt.stack_at(belt_slot) if belt_slot >= 0 and belt_slot < belt.capacity else null
	if stack == null or stack.def == null:
		outcome["reason"] = NOTHING_THERE_REASON
		belt.dispose()
		return outcome
	var room := _rooms(profile, stash_records, resolve, limits)
	var left := _stow(room, [SOURCE_BAG, SOURCE_STASH], stack.def, stack.count)
	if left > 0:
		outcome["reason"] = "Make room for %s first." % _items_text(left)
	else:
		belt.remove_from(belt_slot, stack.count)
		var records := belt.to_records()
		records.append_array(belt_unplaced)
		member.belt = records
		profile.bag.assign(_records_of(room, SOURCE_BAG))
		outcome["stash"] = _records_of(room, SOURCE_STASH)
	belt.dispose()
	_dispose_rooms(room)
	return outcome


## Proposed addition (GU21, GU25's phase-3 notes; UI_DESIGN 13.6): merges [param behaviour] (any of "order": follow
## or hold, "stance": aggressive, defensive or passive, "potion_pct": 35, 50 or 25) into member [param uid]'s
## behaviour. "" or the reason; nothing changes on a refusal.
static func set_behaviour(profile: PlayerProfile, uid: String, behaviour: Dictionary) -> String:
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	var merged := member.behaviour.duplicate(true)
	for key: Variant in behaviour:
		var value: Variant = behaviour[key]
		match str(key):
			"order":
				if not BEHAVIOUR_ORDERS.has(str(value)):
					return BEHAVIOUR_REASON
				merged["order"] = str(value)
			"stance":
				if not BEHAVIOUR_STANCES.has(str(value)):
					return BEHAVIOUR_REASON
				merged["stance"] = str(value)
			"potion_pct":
				if (typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT) or not POTION_STEPS.has(int(value)):
					return BEHAVIOUR_REASON
				merged["potion_pct"] = int(value)
			_:
				return BEHAVIOUR_REASON
	member.behaviour = CompanionRecord.normalized_behaviour(merged)
	return ""


## Proposed addition (GU26's phase-3 note): true when [param def] may go on a member's belt: a consumable it can use
## by itself (a potion, food, a scroll), not a book or a Potion of Respec.
static func belt_ok(def: ItemDef) -> bool:
	if def == null or def.equippable() != null:
		return false
	match ItemUse.kind_of(def):
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.CAST_AIMED, Enums.ItemUseKind.EAT:
			return ItemUse.consumes(def)
	return false


## Addition (milestone 22 step 4, DECISIONS LV17, LV28): why [param member] can't wear [param def] ("Brannoc requires
## Strength 27."), or "": its level and base attributes (Requirements.member_attributes) against the item's need; ""
## without [param game]'s gear rules.
static func member_need(member: CompanionRecord, def: ItemDef, game: GameConfig) -> String:
	if member == null or def == null or game == null or game.gear == null:
		return ""
	var attributes := Requirements.member_attributes(member, game, game.guild)
	var need := Requirements.reason(attributes, maxi(1, member.level), def, game.gear)
	return EquipAction.member_need(member.name, need)


# Equips the item in [param room]'s [param source] slot [param source_slot] on [param member] at [param slot]: the
# displaced items go to the source, else the bag, else the stash. "" or the reason; [param room] and the member
# change only on success (the inventories are scratch copies the caller writes back).
static func _wear(member: CompanionRecord, room: Dictionary, source: StringName, source_slot: int, slot: int,
		resolve: Callable, game: GameConfig = null) -> String:
	var from: Inventory = room[source]
	var def := from.stack_at(source_slot).def
	# Milestone 22 step 4 (DECISIONS LV17, LV28; UI_DESIGN 34.11): a member under the item's need refuses it by name.
	var need := member_need(member, def, game)
	if not need.is_empty():
		return need
	var gear := Equipment.new(null)
	var unplaced := gear.from_records(member.equipment, resolve)
	var reason := gear.can_equip(def, slot)
	if not reason.is_empty():
		gear.dispose()
		return reason
	var displaced := gear.displaced_items(def, slot)
	from.remove_from(source_slot, 1)
	var order: Array[StringName] = [source]
	for other: StringName in [SOURCE_BAG, SOURCE_STASH]:
		if not order.has(other):
			order.append(other)
	var left := 0
	for item: ItemDef in displaced:
		left += _stow(room, order, item, 1)
	if left > 0:
		gear.dispose()
		return "Make room for %s first." % _items_text(left)
	gear.equip(def, slot)
	var records := gear.to_records()
	records.append_array(unplaced)
	member.equipment = records
	gear.dispose()
	return ""


# Moves as much of the stack in [param from]'s slot [param source_slot] as fits onto [param member]'s belt. "" or the
# reason (a full belt).
static func _carry(member: CompanionRecord, from: Inventory, source_slot: int, resolve: Callable,
		belt_slots: int) -> String:
	var stack := from.stack_at(source_slot)
	var belt := Inventory.new(maxi(1, belt_slots))
	var belt_unplaced := belt.from_records(member.belt, resolve)
	var left := belt.add(stack.def, stack.count)
	var moved := stack.count - left
	if moved <= 0:
		belt.dispose()
		return BELT_FULL_REASON
	from.remove_from(source_slot, moved)
	var records := belt.to_records()
	records.append_array(belt_unplaced)
	member.belt = records
	belt.dispose()
	return ""


# Scratch inventories of the hero's bag and the stash: {SOURCE_BAG: Inventory, SOURCE_STASH: Inventory, and the
# records each could not place under "<key>_unplaced"}.
static func _rooms(profile: PlayerProfile, stash_records: Array, resolve: Callable, limits: InventoryLimits) -> Dictionary:
	var bag := Inventory.new(limits.bag_slots if limits != null else 25)
	var stash := Inventory.new(limits.stash_slots if limits != null else 50)
	return {SOURCE_BAG: bag, SOURCE_STASH: stash, &"bag_unplaced": bag.from_records(profile.bag, resolve),
		&"stash_unplaced": stash.from_records(stash_records, resolve)}


# The records of [param room]'s [param key] inventory, with the records it could not place kept after them.
static func _records_of(room: Dictionary, key: StringName) -> Array[Dictionary]:
	var records := (room[key] as Inventory).to_records()
	records.append_array(room[StringName(String(key) + "_unplaced")])
	return records


# Adds [param count] of [param def] to [param room]'s inventories in [param order]; returns what did not fit.
static func _stow(room: Dictionary, order: Array, def: ItemDef, count: int) -> int:
	var left := count
	for key: Variant in order:
		if left <= 0:
			break
		left = (room[key] as Inventory).add(def, left)
	return left


static func _dispose_rooms(room: Dictionary) -> void:
	(room[SOURCE_BAG] as Inventory).dispose()
	(room[SOURCE_STASH] as Inventory).dispose()


# The index of the first record of [param records] whose item has the respec facet, or -1.
static func _potion_index(records: Array, resolve: Callable) -> int:
	if not resolve.is_valid():
		return -1
	for i: int in records.size():
		var record: Variant = records[i]
		if not (record is Dictionary):
			continue
		var def: Variant = resolve.call(StringName(str((record as Dictionary).get("item", ""))))
		if def is ItemDef and (def as ItemDef).facet(RespecFacet) != null:
			return i
	return -1


# Uses up one item of the record at [param index] of [param records] (the record goes when it was the last).
static func _use_one(records: Array, index: int) -> void:
	var record: Dictionary = records[index]
	var count := int(record.get("count", 1)) - 1
	if count <= 0:
		records.remove_at(index)
	else:
		record["count"] = count


static func _items_text(count: int) -> String:
	return "1 item" if count == 1 else "%d items" % count
