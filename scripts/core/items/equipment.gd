class_name Equipment
extends RefCounted
## The ten equipment slots of an entity and the grants of what they hold (items spec §2.20, §3.7-3.10; DECISIONS G23).
## Each item's granted skills, stats and passives are recorded per slot and revoked exactly (README F17), slots follow
## the item's SlotCategory with no silent redirection (README G5, G7), and the weapon's basic attack replaces the
## default one. Moving items between the bag and the slots is the actions' job (EquipAction, UnequipAction); saved
## equipment is restored with [method from_records] without a bag round trip (README C6).
##
## Slot rules (G23): a one-handed weapon (MAIN_HAND) goes to the right hand, a shield (OFF_HAND) to the left hand, an
## EITHER_HAND item to either hand, a ring to either ring slot, other armour to its own slot. A TWO_HANDED item may be
## dropped on either hand but is always held in the right hand and blocks the left one ([method
## blocked_by_two_hander]); equipping anything into a hand displaces it.
##
## Grants, per equipped item: one StatModifier per stat grant whose source is an object owned by that item's record
## (two copies of a ring never share it), the granted skills through SkillsComponent.add_available (a basic attack only
## when held in the right hand, as a one-hander or a two-hander), and the passives through PassivesComponent.grant
## under one int token per equip. An equip that displaces items applies the new grants before revoking the old ones,
## and runs every stat change of the swap inside one Stat.batch per stat, so BoundedValue sees a single net change of
## a maximum (DECISIONS G10: swapping armour never heals more than the difference) and a skill kept by both items
## never leaves the available list. Grants read the host's components live, so they may be attached after this one.
##
## An equipped item may also move to another legal slot of its category ([method move]: the other ring, the other
## hand), swapping with the occupant when that one may take the vacated slot (UI_DESIGN 4.23 "Move to the other hand /
## ring", 6.6); nothing ever goes to the bag that way.

## Emitted after every equip, unequip, clear or restore.
signal changed

## Number of equipment slots (Enums.EquipSlot).
const SLOT_COUNT := 10

# Last passive grant token handed out: a process-wide counter, so tokens never collide within a run (they are never
# saved and never part of a state checksum).
static var _last_token: int = 0

var _host: Entity
# One record per slot (Enums.EquipSlot index); null = empty. A two-hander lives in RIGHT_HAND only.
var _entries: Array[EquippedItem] = []


## What one equipped item granted, so it can be revoked exactly.
class EquippedItem extends RefCounted:
	## The item.
	var def: ItemDef
	## Its EquippableFacet, read at equip time.
	var facet: EquippableFacet
	## The slot it occupies.
	var slot: int = -1
	## True for a TWO_HANDED item (held in the right hand, blocking the left).
	var two_handed: bool = false
	## The passive grant token (PassivesComponent.grant / revoke).
	var token: int = 0
	## The source of every StatModifier below (an empty object, so no reference cycle through the stats).
	var source: RefCounted = RefCounted.new()
	## The modifiers added, in grant order.
	var modifiers: Array[StatModifier] = []
	## The distinct stats they were added to.
	var stats: Array[Stat] = []
	## The skills actually made available (a basic attack only from the right hand).
	var skills: Array[SkillDef] = []
	## The passives actually granted.
	var passives: Array[PassiveDef] = []


## Proposed: the equipment of [param host]; grants go to its stats, skills and passives.
func _init(host: Entity = null) -> void:
	_host = host
	_entries.resize(SLOT_COUNT)


## The item in [param slot] (an Enums.EquipSlot value), or null. A two-handed item is reported in the slot it
## occupies (the right hand), not in the hand it blocks.
func item_in(slot: int) -> ItemDef:
	var entry := _entry(slot)
	return entry.def if entry != null else null


## The slots (Enums.EquipSlot values) [param def] may go to, from its EquippableFacet category, in preference order;
## empty when it cannot be equipped. Drag and drop highlights exactly these (G23). A two-handed item lists both
## hands: dropped on either, it takes both.
func legal_slots(def: ItemDef) -> Array[int]:
	var facet := def.equippable() if def != null else null
	if facet == null:
		return []
	return EquippableFacet.slots_for(facet.category)


## "" when [param def] may be equipped in [param slot] (-1 = its preferred legal slot), else a short player-facing
## reason (DECISIONS G4; UI_DESIGN 6.12): "That can't be equipped.", "A ring goes in a ring slot.", "A shield goes in
## the left hand."... The bag room for displaced items is the action's check (EquipAction).
func can_equip(def: ItemDef, slot: int = -1) -> String:
	var facet := def.equippable() if def != null else null
	if facet == null:
		return "That can't be equipped."
	var legal := EquippableFacet.slots_for(facet.category)
	if legal.is_empty():
		return "That can't be equipped."
	if slot == -1:
		return ""
	if slot < 0 or slot >= SLOT_COUNT:
		return "That doesn't go there."
	if not legal.has(slot):
		return _wrong_slot_reason(facet.category)
	return ""


## Equips [param def] in [param slot] (-1 = the first free legal slot, else the first legal slot) after a passing
## [method can_equip]: revokes and returns the displaced items (a two-handed item can displace both hands), applies
## the new grants and refreshes the basic attack. Calling it after a failing can_equip is a programmer error
## (push_error, nothing changes).
func equip(def: ItemDef, slot: int = -1) -> Array[ItemDef]:
	var displaced: Array[ItemDef] = []
	var reason := can_equip(def, slot)
	if not reason.is_empty():
		push_error("Equipment.equip refused (%s): call can_equip first" % reason)
		return displaced
	var target := target_slot(def, slot)
	var leaving: Array[EquippedItem] = []
	for s: int in displaced_by(def, slot):
		leaving.append(_entries[s])
		displaced.append(_entries[s].def)
		_entries[s] = null
	var entry := _new_entry(def, target)
	var touched: Array[Stat] = []
	for old: EquippedItem in leaving:
		_collect_stats(old.stats, touched)
	_collect_stats(_stats_for(entry.facet), touched)
	var swap := func() -> void:
		_apply(entry)
		for old: EquippedItem in leaving:
			_revoke(old)
	_batched(touched, swap)
	_entries[target] = entry
	_refresh_basic()
	changed.emit()
	return displaced


## Empties [param slot]: revokes its item's grants and returns the item (null when the slot is empty, including a hand
## blocked by a two-hander: unequip the right hand instead).
func unequip(slot: int) -> ItemDef:
	var entry := _entry(slot)
	if entry == null:
		return null
	_entries[slot] = null
	var touched: Array[Stat] = []
	_collect_stats(entry.stats, touched)
	var take_off := func() -> void: _revoke(entry)
	_batched(touched, take_off)
	_refresh_basic()
	changed.emit()
	return entry.def


## True when [param slot] is a hand blocked by the two-handed item held in the other hand.
func blocked_by_two_hander(slot: int) -> bool:
	if slot != Enums.EquipSlot.LEFT_HAND:
		return false
	var right := _entries[Enums.EquipSlot.RIGHT_HAND]
	return right != null and right.two_handed


## Addition: the slot that holds the item a player sees in [param slot]: the right hand for a left hand blocked by a
## two-hander (it stands for that item: unequipping or moving it acts on the two-hander), else [param slot] itself.
func holder_slot(slot: int) -> int:
	if blocked_by_two_hander(slot):
		return Enums.EquipSlot.RIGHT_HAND
	return slot


## Addition: "" when the item worn in [param from_slot] (a blocked hand stands for its two-hander) may move to
## [param to_slot], another legal slot of its category (the other ring, the other hand), else a short reason:
## "Nothing is equipped there.", the [method can_equip] refusals, "It is already there." (the same slot, or a
## two-hander dropped on the hand it blocks), "Nothing would change." (a swap of two copies of one item would spend a
## turn for nothing, DECISIONS G4) and "The Sword can't go in the left hand." (the occupant of [param to_slot] would
## have to take the vacated slot, which its category refuses: a move only moves or swaps).
func can_move(from_slot: int, to_slot: int) -> String:
	var mover := _entry(holder_slot(from_slot))
	if mover == null:
		return "Nothing is equipped there."
	if to_slot < 0 or to_slot >= SLOT_COUNT:
		return "That doesn't go there."
	var reason := can_equip(mover.def, to_slot)
	if not reason.is_empty():
		return reason
	var source := mover.slot
	var target := target_slot(mover.def, to_slot)
	if target == source:
		return "It is already there."
	var occupant := _entries[target]
	if occupant == null:
		return ""
	if Inventory.same_item(occupant.def, mover.def):
		return "Nothing would change."
	if not can_equip(occupant.def, source).is_empty():
		return "The %s can't go in the %s." % [_name_of(occupant.def), Enums.slot_name(source).to_lower()]
	return ""


## Addition: moves the item worn in [param from_slot] to [param to_slot] after a passing [method can_move]; the
## occupant of [param to_slot], if any, takes the vacated slot (a swap). Both items are re-granted for their new slots
## (a basic attack only from the right hand) inside one Stat.batch per stat, so their stat grants never change a value
## and a skill they keep never leaves the available list. Returns the slot the item now occupies; -1, with push_error
## and nothing changed, after a failing can_move.
func move(from_slot: int, to_slot: int) -> int:
	var reason := can_move(from_slot, to_slot)
	if not reason.is_empty():
		push_error("Equipment.move refused (%s): call can_move first" % reason)
		return -1
	var mover := _entries[holder_slot(from_slot)]
	var source := mover.slot
	var target := target_slot(mover.def, to_slot)
	var occupant := _entries[target]
	var leaving: Array[EquippedItem] = [mover]
	var arriving: Array[EquippedItem] = [_new_entry(mover.def, target)]
	if occupant != null:
		leaving.append(occupant)
		arriving.append(_new_entry(occupant.def, source))
	_entries[source] = null
	_entries[target] = null
	var touched: Array[Stat] = []
	for old: EquippedItem in leaving:
		_collect_stats(old.stats, touched)
	for entry: EquippedItem in arriving:
		_collect_stats(_stats_for(entry.facet), touched)
	var relocate := func() -> void:
		for entry: EquippedItem in arriving:
			_apply(entry)
		for old: EquippedItem in leaving:
			_revoke(old)
	_batched(touched, relocate)
	for entry: EquippedItem in arriving:
		_entries[entry.slot] = entry
	_refresh_basic()
	changed.emit()
	return target


## What the item in [param slot] granted: [code]{"item": ItemDef, "skills": Array[SkillDef], "stats":
## Array[StatModifier], "passives": Array[PassiveDef], "token": int}[/code] (copies of the lists); empty when the slot
## is empty or blocked.
func granted_by(slot: int) -> Dictionary:
	var entry := _entry(slot)
	if entry == null:
		return {}
	return {
		"item": entry.def,
		"skills": entry.skills.duplicate(),
		"stats": entry.modifiers.duplicate(),
		"passives": entry.passives.duplicate(),
		"token": entry.token,
	}


## Addition: the slot an equip of [param def] at [param slot] would fill: the given legal slot, or for -1 the first
## free legal slot, else the first legal one (rings and either-hand items fill the free one; UI_DESIGN 4.9); a
## two-handed item always the right hand. -1 when [param def] cannot be equipped there.
func target_slot(def: ItemDef, slot: int = -1) -> int:
	var facet := def.equippable() if def != null else null
	if facet == null or not can_equip(def, slot).is_empty():
		return -1
	if facet.category == Enums.SlotCategory.TWO_HANDED:
		return Enums.EquipSlot.RIGHT_HAND
	if slot != -1:
		return slot
	var legal := EquippableFacet.slots_for(facet.category)
	for candidate: int in legal:
		if _entries[candidate] == null and not blocked_by_two_hander(candidate):
			return candidate
	return legal[0]


## Addition: the occupied slots an equip of [param def] at [param slot] would empty, in slot order: the target's
## occupant, a held two-hander when a hand is the target, and both hands for a two-handed item. Empty when nothing is
## displaced or the equip is not allowed.
func displaced_by(def: ItemDef, slot: int = -1) -> Array[int]:
	var out: Array[int] = []
	var target := target_slot(def, slot)
	if target < 0:
		return out
	var right: int = Enums.EquipSlot.RIGHT_HAND
	var left: int = Enums.EquipSlot.LEFT_HAND
	if def.equippable().category == Enums.SlotCategory.TWO_HANDED:
		for hand: int in [right, left]:
			if _entries[hand] != null:
				out.append(hand)
		return out
	if (target == right or target == left) and blocked_by_two_hander(left):
		out.append(right)
		return out
	if _entries[target] != null:
		out.append(target)
	return out


## Addition: the items [method displaced_by] would return to the bag, in the same order.
func displaced_items(def: ItemDef, slot: int = -1) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for s: int in displaced_by(def, slot):
		out.append(_entries[s].def)
	return out


## Addition: the occupied slots in Enums.EquipSlot order (a two-hander once, in the right hand).
func equipped_slots() -> Array[int]:
	var out: Array[int] = []
	for s in SLOT_COUNT:
		if _entries[s] != null:
			out.append(s)
	return out


## Addition: the equipped items in Enums.EquipSlot order.
func items() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for s in SLOT_COUNT:
		if _entries[s] != null:
			out.append(_entries[s].def)
	return out


## Addition: the basic attack granted by the right-hand item (a one-hander or a two-hander), or null (the wearer's
## default basic, Fists for the player, applies).
func basic_skill() -> SkillDef:
	var right := _entries[Enums.EquipSlot.RIGHT_HAND]
	if right == null:
		return null
	for skill: SkillDef in right.skills:
		if skill.is_basic:
			return skill
	return null


## Addition: what an equip of [param def] at [param slot] would change, computed without changing anything, for the
## tooltip comparison and the equip preview (UI_DESIGN 5.6.1, Appendix A): [code]{"slot": int, "displaced":
## Array[ItemDef], "stats": Array[Dictionary], "skills_gained": Array[SkillDef], "skills_lost": Array[SkillDef],
## "passives_gained": Array[PassiveDef], "passives_lost": Array[PassiveDef], "basic_before": SkillDef,
## "basic_after": SkillDef}[/code]. Each stats entry is [code]{"stat": StatDef, "before": float, "after": float}[/code]
## for a stat whose value changes (clamped to the StatDef's range like StatsComponent.value; what the attributes derive
## included, DECISIONS AT4), in the order the stats
## are first touched (the displaced items' grants, then the new item's); a stat the host does not have yet reads 0
## before (StatsComponent.value) and the grants alone after (StatsComponent.stat creates a stat the block does not
## list at 0), and the preview never creates it. A skill counts as lost only when no other equipped item grants it and
## it is not learned. Empty when the equip is not allowed.
func preview(def: ItemDef, slot: int = -1) -> Dictionary:
	var target := target_slot(def, slot)
	if target < 0:
		return {}
	var facet := def.equippable()
	var leaving_slots := displaced_by(def, slot)
	var leaving: Array[EquippedItem] = []
	for s: int in leaving_slots:
		leaving.append(_entries[s])
	var grant_basic := target == Enums.EquipSlot.RIGHT_HAND
	var new_skills: Array[SkillDef] = []
	for skill: SkillDef in facet.granted_skills:
		if skill != null and (grant_basic or not skill.is_basic) and not new_skills.has(skill):
			new_skills.append(skill)
	var kept_skills: Array[SkillDef] = []
	var kept_passives: Array[PassiveDef] = []
	for s in SLOT_COUNT:
		var other := _entries[s]
		if other != null and not leaving.has(other):
			kept_skills.append_array(other.skills)
			kept_passives.append_array(other.passives)
	var skills_component := _host.skills if _host != null else null
	var skills_gained: Array[SkillDef] = []
	for skill: SkillDef in new_skills:
		var had := kept_skills.has(skill) or _granted_by_any(leaving, skill)
		if not had and (skills_component == null or not skills_component.knows(skill)):
			skills_gained.append(skill)
	var skills_lost: Array[SkillDef] = []
	for old: EquippedItem in leaving:
		for skill: SkillDef in old.skills:
			if new_skills.has(skill) or kept_skills.has(skill) or skills_lost.has(skill):
				continue
			if skills_component != null and skills_component.knows(skill):
				continue
			skills_lost.append(skill)
	var new_passives := facet.passives()
	var passives_gained: Array[PassiveDef] = []
	for passive: PassiveDef in new_passives:
		var held := kept_passives.has(passive) or _passive_by_any(leaving, passive)
		if not held and not passives_gained.has(passive):
			passives_gained.append(passive)
	var passives_lost: Array[PassiveDef] = []
	for old: EquippedItem in leaving:
		for passive: PassiveDef in old.passives:
			if not new_passives.has(passive) and not kept_passives.has(passive) and not passives_lost.has(passive):
				passives_lost.append(passive)
	var basic_after: SkillDef = null
	if grant_basic:
		basic_after = facet.basic_skill()
	elif not leaving_slots.has(Enums.EquipSlot.RIGHT_HAND):
		basic_after = basic_skill()
	return {
		"slot": target,
		"displaced": displaced_items(def, slot),
		"stats": _preview_stats(facet, leaving),
		"skills_gained": skills_gained,
		"skills_lost": skills_lost,
		"passives_gained": passives_gained,
		"passives_lost": passives_lost,
		"basic_before": basic_skill(),
		"basic_after": basic_after,
	}


## Addition: the save records of the equipment in Enums.EquipSlot order: [code]{"slot": String (Enums.slot_key),
## "item": String (the item id)}[/code] (ARCHITECTURE §12; a two-hander once, under "right_hand"), with a rolled item's "props"
## and "plus" (DECISIONS SM13).
func to_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SLOT_COUNT:
		var entry := _entries[s]
		if entry != null:
			var record := {"slot": String(Enums.slot_key(s)), "item": String(entry.def.id)}
			record.merge(ItemForge.record_keys(entry.def))
			out.append(record)
	return out


## Addition: replaces the equipment with [param records] (the [method to_records] format) without touching the bag
## (README C6: Unity's restore went through the bag and could lose an item). Ids resolve through [param resolve]
## ([code]func(id: StringName) -> Definition[/code]); each item takes exactly its saved slot, so a ring saved in the
## right ring stays there. Returns the records it could not restore, unchanged, so nothing is lost: an unknown or
## non-equippable id, an unknown or illegal slot, or a slot already filled by an earlier record (the caller decides:
## the bag, else the profile's unknown records). The grants are applied (and the basic attack refreshed); emits
## [signal changed] once.
func from_records(records: Array, resolve: Callable) -> Array[Dictionary]:
	_clear_entries()
	var unplaced: Array[Dictionary] = []
	for value: Variant in records:
		if typeof(value) != TYPE_DICTIONARY:
			push_warning("Equipment.from_records: skipped a record that is not a dictionary: %s" % str(value))
			continue
		var record: Dictionary = value
		var def := ItemForge.from_record(record, resolve)
		var slot_value: Variant = record.get("slot", "")
		var s := Enums.slot_from_key(StringName(str(slot_value))) if slot_value != null else -1
		if def == null or def.equippable() == null or s < 0 or not can_equip(def, s).is_empty():
			unplaced.append(record)
			continue
		if not displaced_by(def, s).is_empty():
			unplaced.append(record)
			continue
		var target := target_slot(def, s)
		var entry := _new_entry(def, target)
		var put_on := func() -> void: _apply(entry)
		_batched(_stats_for(entry.facet), put_on)
		_entries[target] = entry
	_refresh_basic()
	changed.emit()
	return unplaced


## Addition: unequips everything, revoking every grant, and returns the items in slot order (emits [signal changed]
## when anything was equipped).
func clear() -> Array[ItemDef]:
	var out := items()
	if out.is_empty():
		return out
	_clear_entries()
	_refresh_basic()
	changed.emit()
	return out


## Drops the host reference and the slot records without revoking (Entity.dispose()).
func dispose() -> void:
	_host = null
	for s in _entries.size():
		_entries[s] = null


func _entry(slot: int) -> EquippedItem:
	if slot < 0 or slot >= _entries.size():
		return null
	return _entries[slot]


func _new_entry(def: ItemDef, target: int) -> EquippedItem:
	_last_token += 1
	var entry := EquippedItem.new()
	entry.def = def
	entry.facet = def.equippable()
	entry.slot = target
	entry.two_handed = entry.facet.category == Enums.SlotCategory.TWO_HANDED
	entry.token = _last_token
	return entry


# Applies the grants of [param entry] to the host and records them (stats, skills, then passives).
func _apply(entry: EquippedItem) -> void:
	if _host == null:
		return
	if _host.stats != null:
		for grant: StatGrant in entry.facet.stat_grants():
			var target_stat := _host.stats.stat(grant.stat)
			if target_stat == null:
				continue
			var modifier := StatModifier.new(grant.value, grant.mod_type, entry.source)
			target_stat.add_modifier(modifier)
			entry.modifiers.append(modifier)
			if not entry.stats.has(target_stat):
				entry.stats.append(target_stat)
	var grant_basic := entry.slot == Enums.EquipSlot.RIGHT_HAND
	if _host.skills != null:
		for skill: SkillDef in entry.facet.granted_skills:
			if skill == null or (skill.is_basic and not grant_basic):
				continue
			_host.skills.add_available(skill)
			entry.skills.append(skill)
	if _host.passives != null:
		for passive: PassiveDef in entry.facet.passives():
			_host.passives.grant(passive, entry.token)
			entry.passives.append(passive)


# Removes exactly what _apply recorded for [param entry].
func _revoke(entry: EquippedItem) -> void:
	for target_stat: Stat in entry.stats:
		target_stat.remove_all_from_source(entry.source)
	entry.stats.clear()
	entry.modifiers.clear()
	if _host != null and _host.skills != null:
		for skill: SkillDef in entry.skills:
			_host.skills.remove_available(skill)
	entry.skills.clear()
	if _host != null and _host.passives != null and not entry.passives.is_empty():
		_host.passives.revoke(entry.token)
	entry.passives.clear()


# Revokes every entry (slot order, inside one batch per stat) and empties the slots.
func _clear_entries() -> void:
	var leaving: Array[EquippedItem] = []
	var touched: Array[Stat] = []
	for s in SLOT_COUNT:
		if _entries[s] != null:
			leaving.append(_entries[s])
			_collect_stats(_entries[s].stats, touched)
			_entries[s] = null
	if leaving.is_empty():
		return
	var take_off := func() -> void:
		for old: EquippedItem in leaving:
			_revoke(old)
	_batched(touched, take_off)


func _refresh_basic() -> void:
	if _host == null or _host.skills == null:
		return
	_host.skills.set_basic_override(basic_skill())


# The host's stats the grants of [param facet] would touch (created on demand, as StatsComponent.stat does).
func _stats_for(facet: EquippableFacet) -> Array[Stat]:
	var out: Array[Stat] = []
	if _host == null or _host.stats == null:
		return out
	for grant: StatGrant in facet.stat_grants():
		var target_stat := _host.stats.stat(grant.stat)
		if target_stat != null and not out.has(target_stat):
			out.append(target_stat)
	return out


static func _collect_stats(from: Array[Stat], into: Array[Stat]) -> void:
	for target_stat: Stat in from:
		if not into.has(target_stat):
			into.append(target_stat)


# Calls [param fn] inside one Stat.batch per stat of [param stats] (nested), so each stat notifies once at the end.
func _batched(stats: Array[Stat], fn: Callable, index: int = 0) -> void:
	if index >= stats.size():
		fn.call()
		return
	stats[index].batch(func() -> void: _batched(stats, fn, index + 1))


# The before/after values of every stat the swap touches, without changing anything: a stat the host lacks is read
# from a scratch stat at 0, where StatsComponent.stat would create it, instead of being added to the host.
func _preview_stats(facet: EquippableFacet, leaving: Array[EquippedItem]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _host == null or _host.stats == null:
		return out
	var defs: Array[StatDef] = []
	for old: EquippedItem in leaving:
		for grant: StatGrant in old.facet.stat_grants():
			if not defs.has(grant.stat):
				defs.append(grant.stat)
	for grant: StatGrant in facet.stat_grants():
		if not defs.has(grant.stat):
			defs.append(grant.stat)
	for stat_def: StatDef in defs:
		var scratch: Stat
		if _host.stats.has_stat(stat_def):
			var live := _host.stats.stat(stat_def)
			scratch = Stat.new(live.base_value, live.round_digits)
			for modifier: StatModifier in live.modifiers():
				var from_leaving := false
				for old: EquippedItem in leaving:
					if is_same(modifier.source, old.source):
						from_leaving = true
						break
				if not from_leaving:
					scratch.add_modifier(modifier)
		else:
			scratch = Stat.new(0.0)
		for grant: StatGrant in facet.stat_grants():
			if grant.stat == stat_def:
				scratch.add_modifier(StatModifier.new(grant.value, grant.mod_type))
		var before := _host.stats.value(stat_def)
		var after := clampf(scratch.value, stat_def.min_value, stat_def.max_value)
		if after != before:
			out.append({"stat": stat_def, "before": before, "after": after})
	_add_derived_rows(out)
	return out


# DECISIONS AT4: what the previewed attribute changes derive (Strength and Vitality to Max Health, Intellect to Max
# Mana...), added to the rows of their targets (a new row when the equip grants the target nothing itself), so the
# preview is the equip's true outcome. Only the derivations the host has (its block lists the source) count.
func _add_derived_rows(rows: Array[Dictionary]) -> void:
	var game := _host.stats.game
	if game == null or game.rules == null:
		return
	var deltas: Dictionary = {}
	var order: Array[StatDef] = []
	for row: Dictionary in rows:
		for rule: StatDerivation in game.rules.derivations:
			if rule == null or rule.source != row["stat"] or rule.target == null:
				continue
			if not _host.stats.has_stat(rule.source):
				continue
			if not deltas.has(rule.target):
				deltas[rule.target] = 0.0
				order.append(rule.target)
			deltas[rule.target] = float(deltas[rule.target]) + (float(row["after"]) - float(row["before"])) \
					* rule.per_point
	for target: StatDef in order:
		var delta: float = deltas[target]
		if is_zero_approx(delta):
			continue
		var found := false
		for row: Dictionary in rows:
			if row["stat"] == target:
				row["after"] = clampf(float(row["after"]) + delta, target.min_value, target.max_value)
				found = true
		if not found:
			var before := _host.stats.value(target)
			var after := clampf(before + delta, target.min_value, target.max_value)
			if after != before:
				rows.append({"stat": target, "before": before, "after": after})


static func _granted_by_any(entries: Array[EquippedItem], skill: SkillDef) -> bool:
	for entry: EquippedItem in entries:
		if entry.skills.has(skill):
			return true
	return false


static func _passive_by_any(entries: Array[EquippedItem], passive: PassiveDef) -> bool:
	for entry: EquippedItem in entries:
		if entry.passives.has(passive):
			return true
	return false


static func _wrong_slot_reason(category: int) -> String:
	match category:
		Enums.SlotCategory.MAIN_HAND:
			return "A weapon goes in the right hand."
		Enums.SlotCategory.OFF_HAND:
			return "A shield goes in the left hand."
		Enums.SlotCategory.EITHER_HAND:
			return "That goes in a hand."
		Enums.SlotCategory.TWO_HANDED:
			return "That needs both hands."
		Enums.SlotCategory.RING:
			return "A ring goes in a ring slot."
	return "That doesn't go there."


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
