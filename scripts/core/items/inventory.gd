class_name Inventory
extends RefCounted
## A fixed grid of item slots with stable positions (the player's bag, the shared stash), replacing Unity's unordered
## stack list so items can be moved, swapped, split and sorted (items spec §2.17, §10.7). Every operation either
## completes or changes nothing, and items are never destroyed (DECISIONS G21). Stacks keep their uid across moves, so
## targeting and actions refer to them safely (ARCHITECTURE §10.2).
##
## Two definitions are the same item when they are the same resource or share a non-empty id, so a duplicated
## definition still stacks with the cached one (items spec §9). Counts are changed only by this class (items spec Q40):
## code outside it reads [member slots] and calls the methods. Nothing here draws randomness; every scan runs in slot
## order, so the results are deterministic (ARCHITECTURE §6.4).

## Emitted once after every successful change (notify-only: the bag and stash windows rebuild from it).
signal changed

## Sort groups of [method sort], in display order (UI_DESIGN 4.9: weapons, armour, jewellery, consumables, books,
## valuables).
enum SortGroup { WEAPON, ARMOUR, JEWELLERY, CONSUMABLE, BOOK, VALUABLE }

## Number of slots, fixed at construction.
var capacity: int = 0
## The slots: an ItemStack, or null for an empty slot; always [member capacity] long.
var slots: Array[ItemStack] = []


## Proposed: an empty inventory of [param slot_count] slots.
func _init(slot_count: int = 0) -> void:
	capacity = maxi(slot_count, 0)
	slots.resize(capacity)


## Adds [param count] of [param def]: tops up the stacks of that item in slot order, then fills the first empty slots.
## Returns the leftover that did not fit (0 when everything fit). A null [param def] or a [param count] <= 0 adds
## nothing and returns [param count] unchanged (Unity's contract, items spec Q36).
func add(def: ItemDef, count: int) -> int:
	if def == null or count <= 0:
		return count
	var left := _top_up(def, count)
	var max_stack := def.max_stack()
	for i in slots.size():
		if left <= 0:
			break
		if slots[i] == null:
			var amount := mini(max_stack, left)
			slots[i] = ItemStack.new(def, amount)
			left -= amount
	if left != count:
		changed.emit()
	return left


## Adds [param stack]: whole into an empty slot when no stack of its item has room (it keeps its uid), else topping up
## first. Returns the leftover count (the stack's own count is reduced by what was added). When it returns 0 the
## items are all in this inventory and [param stack] may now be one of its slots: the caller must stop holding it
## elsewhere (a pile, a chest). A stack larger than its item's max stack (piles may hold any count) fills new
## max-size stacks first and is placed whole once the rest fits in one slot.
func add_stack(stack: ItemStack) -> int:
	if stack == null or stack.def == null or stack.count <= 0:
		return 0 if stack == null else maxi(stack.count, 0)
	if slots.has(stack):
		push_error("Inventory.add_stack: the stack is already in this inventory")
		return 0
	var before := stack.count
	stack.count = _top_up(stack.def, stack.count)
	var max_stack := stack.def.max_stack()
	var placed_whole := false
	for i in slots.size():
		if stack.count <= 0:
			break
		if slots[i] != null:
			continue
		if stack.count <= max_stack:
			slots[i] = stack
			placed_whole = true
			break
		slots[i] = ItemStack.new(stack.def, max_stack)
		stack.count -= max_stack
	if placed_whole or stack.count != before:
		changed.emit()
	return 0 if placed_whole else stack.count


## Takes up to [param count] items out of [param slot] and returns them as a stack: the slot's own stack (uid kept)
## when it is emptied, a new stack otherwise; null when the slot is empty or [param count] <= 0.
func remove_from(slot: int, count: int) -> ItemStack:
	var stack := stack_at(slot)
	if stack == null or count <= 0:
		return null
	var taken: ItemStack
	if count >= stack.count:
		slots[slot] = null
		taken = stack
	else:
		stack.count -= count
		taken = ItemStack.new(stack.def, count)
	changed.emit()
	return taken


## Removes [param count] of [param def] across stacks, all or nothing: false, with nothing removed, when there are
## fewer. The stacks are emptied from the last slot backwards (Unity's order; the Gold Fire Ward takes its coin this
## way), and emptied slots become empty.
func remove_def(def: ItemDef, count: int) -> bool:
	if def == null or count <= 0 or count_of(def) < count:
		return false
	var left := count
	for i in range(slots.size() - 1, -1, -1):
		if left <= 0:
			break
		var stack := slots[i]
		if stack == null or not same_item(stack.def, def):
			continue
		var amount := mini(stack.count, left)
		stack.count -= amount
		left -= amount
		if stack.count <= 0:
			slots[i] = null
	changed.emit()
	return true


## Moves the stack in [param from_slot] to [param to_slot]: into an empty slot, merged into a stack of the same item
## that has room (the rest stays), or swapped (another item, or a full stack of the same item). False when a slot is
## invalid, [param from_slot] is empty or both are the same slot.
func move(from_slot: int, to_slot: int) -> bool:
	if not _valid(from_slot) or not _valid(to_slot) or from_slot == to_slot:
		return false
	var source := slots[from_slot]
	if source == null:
		return false
	var target := slots[to_slot]
	if target == null:
		slots[to_slot] = source
		slots[from_slot] = null
	elif same_item(source.def, target.def) and target.count < target.def.max_stack():
		var amount := mini(source.count, target.def.max_stack() - target.count)
		target.count += amount
		source.count -= amount
		if source.count <= 0:
			slots[from_slot] = null
	else:
		slots[to_slot] = source
		slots[from_slot] = target
	changed.emit()
	return true


## Splits [param count] items off [param slot] into the empty [param to_slot] (-1 = the first empty slot); false when
## [param count] is not 1..stack count - 1 or there is no empty target. The source keeps its uid; the new stack gets
## a fresh one.
func split(slot: int, count: int, to_slot: int = -1) -> bool:
	var stack := stack_at(slot)
	if stack == null or count < 1 or count >= stack.count:
		return false
	var target := first_empty() if to_slot == -1 else to_slot
	if not _valid(target) or slots[target] != null:
		return false
	stack.count -= count
	slots[target] = ItemStack.new(stack.def, count)
	changed.emit()
	return true


## Merges partial stacks of the same item (later stacks pour into earlier ones, which keep their uid), then packs the
## stacks into the first slots in this order: [enum SortGroup] (weapons, armour, jewellery, consumables, books,
## valuables), rarity from the highest, display name (case-insensitive), id, larger count first, then the previous
## slot. Empty slots come last. The order is total, so the result never depends on the sort algorithm. Free
## (DECISIONS G20); emits [signal changed] once when anything moved or merged.
func sort() -> void:
	var before := _layout_signature()
	_merge_partials()
	var entries: Array[Dictionary] = []
	for i in slots.size():
		if slots[i] != null:
			entries.append({"stack": slots[i], "index": i})
	entries.sort_custom(_sorts_before)
	for i in slots.size():
		var placed: ItemStack = entries[i]["stack"] if i < entries.size() else null
		slots[i] = placed
	if _layout_signature() != before:
		changed.emit()


## The slot of the stack with [param uid], or -1.
func find_uid(uid: int) -> int:
	for i in slots.size():
		var stack := slots[i]
		if stack != null and stack.uid == uid:
			return i
	return -1


## The stack in [param slot], or null (an empty slot or out of range).
func stack_at(slot: int) -> ItemStack:
	if slot < 0 or slot >= slots.size():
		return null
	return slots[slot]


## The total count of [param def] over every stack.
func count_of(def: ItemDef) -> int:
	if def == null:
		return 0
	var total := 0
	for stack: ItemStack in slots:
		if stack != null and same_item(stack.def, def):
			total += stack.count
	return total


## How many of [param def] could still be added: the room in its partial stacks plus free slots x its max stack.
func room_for(def: ItemDef) -> int:
	if def == null:
		return 0
	var max_stack := def.max_stack()
	var room := 0
	for stack: ItemStack in slots:
		if stack == null:
			room += max_stack
		elif same_item(stack.def, def) and stack.count < max_stack:
			room += max_stack - stack.count
	return room


## The number of empty slots.
func free_slots() -> int:
	var empty_count := 0
	for stack: ItemStack in slots:
		if stack == null:
			empty_count += 1
	return empty_count


## Addition: the number of occupied slots (the "BAG 6/25" count).
func used_slots() -> int:
	return slots.size() - free_slots()


## Addition: true when no slot is empty (partial stacks may still take more of their own item).
func is_full() -> bool:
	return free_slots() == 0


## Addition: the first empty slot, or -1.
func first_empty() -> int:
	for i in slots.size():
		if slots[i] == null:
			return i
	return -1


## Addition: the non-empty stacks in slot order (a new array; the stacks are the live ones).
func stacks() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for stack: ItemStack in slots:
		if stack != null:
			out.append(stack)
	return out


## Addition: puts [param stack] into the empty [param slot] as it is (uid kept). False, with nothing changed, for a
## null or empty stack, an invalid or occupied slot, or a stack already held by this inventory.
func place(stack: ItemStack, slot: int) -> bool:
	if stack == null or stack.def == null or stack.count <= 0:
		return false
	if not _valid(slot) or slots[slot] != null or slots.has(stack):
		return false
	slots[slot] = stack
	changed.emit()
	return true


## Addition: moves up to [param count] items of the stack in [param from_slot] into [param target] (another
## inventory: bag to stash and back). With [param to_slot] -1 they top up the target's stacks of that item, then fill
## its first empty slots (a whole stack that lands in one slot keeps its uid). With a slot, they go into it when it is
## empty or holds the same item with room (as much as fits); a whole stack dropped on another item swaps the two
## stacks. Transactional: only what fits moves, the rest stays where it was (DECISIONS G21). Returns the count moved
## (0 = nothing moved: a refusal). Both inventories emit [signal changed] when they change.
func transfer(from_slot: int, count: int, target: Inventory, to_slot: int = -1) -> int:
	var stack := stack_at(from_slot)
	if stack == null or count <= 0 or target == null or target == self:
		return 0
	var wanted := mini(count, stack.count)
	if to_slot == -1:
		var amount := mini(wanted, target.room_for(stack.def))
		if amount <= 0:
			return 0
		var part := remove_from(from_slot, amount)
		var left := target.add_stack(part)
		if left > 0:
			push_error("Inventory.transfer: %d item(s) did not fit after the room check" % left)
			add_stack(part)
		return amount - left
	if not target._valid(to_slot):
		return 0
	var dest := target.slots[to_slot]
	if dest == null:
		var amount := mini(wanted, stack.def.max_stack())
		target.place(remove_from(from_slot, amount), to_slot)
		return amount
	if same_item(dest.def, stack.def):
		var amount := mini(wanted, dest.def.max_stack() - dest.count)
		if amount <= 0:
			return 0
		remove_from(from_slot, amount)
		dest.count += amount
		target.changed.emit()
		return amount
	if wanted < stack.count:
		return 0
	slots[from_slot] = dest
	target.slots[to_slot] = stack
	changed.emit()
	target.changed.emit()
	return wanted


## Addition: a deep copy for "what if" checks (EquipAction's room check, previews): new ItemStack objects with the
## same items, counts and uids, and no signal connections. Never put the copy's stacks back into a real inventory.
func clone() -> Inventory:
	var copy := Inventory.new(capacity)
	for i in slots.size():
		var stack := slots[i]
		if stack != null:
			var twin := ItemStack.new(stack.def, stack.count)
			twin.uid = stack.uid
			copy.slots[i] = twin
	return copy


## Addition: empties every slot (emits [signal changed] when anything was there).
func clear() -> void:
	var had_items := used_slots() > 0
	for i in slots.size():
		slots[i] = null
	if had_items:
		changed.emit()


## Proposed: the save records of the non-empty slots in slot order:
## [code]{"slot": int, "item": String (the item id), "count": int}[/code] (ARCHITECTURE §12), with a rolled item's
## "props" and "plus" (DECISIONS SM13, ItemForge.record_keys).
func to_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in slots.size():
		var stack := slots[i]
		if stack != null and stack.def != null:
			var record := {"slot": i, "item": String(stack.def.id), "count": stack.count}
			record.merge(ItemForge.record_keys(stack.def))
			out.append(record)
	return out


## Proposed: replaces the contents with [param records] (the [method to_records] format), resolving item ids with
## [param resolve] ([code]func(id: StringName) -> Definition[/code], such as RunSession.resolve_def; a result that is
## not an ItemDef counts as unknown). Returns the records it could not place so the save keeps them (DECISIONS S1):
## unknown ids and bad counts (< 1) as the original records, and known items that found no room as copies of their
## record holding the leftover count. Records are placed in two passes, so nothing known is lost: first every valid
## record into its own slot (up to the item's max stack), then the rest (a bad or taken slot, the excess of an
## over-sized count) as by [method add]. Emits [signal changed] once.
func from_records(records: Array, resolve: Callable) -> Array[Dictionary]:
	for i in slots.size():
		slots[i] = null
	var unplaced: Array[Dictionary] = []
	var later: Array[Dictionary] = []
	for value: Variant in records:
		if typeof(value) != TYPE_DICTIONARY:
			push_warning("Inventory.from_records: skipped a record that is not a dictionary: %s" % str(value))
			continue
		var record: Dictionary = value
		var def := ItemForge.from_record(record, resolve)
		var amount := _record_int(record.get("count", 0), 0)
		if def == null or amount < 1:
			unplaced.append(record)
			continue
		var slot := _record_int(record.get("slot", -1), -1)
		if not _valid(slot) or slots[slot] != null:
			later.append({"record": record, "def": def, "count": amount})
			continue
		var placed := mini(amount, def.max_stack())
		slots[slot] = ItemStack.new(def, placed)
		if amount > placed:
			later.append({"record": record, "def": def, "count": amount - placed})
	for entry: Dictionary in later:
		var record: Dictionary = entry["record"]
		var def: ItemDef = entry["def"]
		var wanted: int = entry["count"]
		var left := _top_up(def, wanted)
		var max_stack := def.max_stack()
		for i in slots.size():
			if left <= 0:
				break
			if slots[i] == null:
				var amount := mini(max_stack, left)
				slots[i] = ItemStack.new(def, amount)
				left -= amount
		if left > 0:
			var rest := record.duplicate(true)
			rest["count"] = left
			unplaced.append(rest)
	changed.emit()
	return unplaced


## Releases the stacks (an inventory holds no back-reference; kept for the component contract, ARCHITECTURE §1).
## Emits nothing: the run is over.
func dispose() -> void:
	for i in slots.size():
		slots[i] = null


## Addition: true when [param a] and [param b] are the same item: the same resource, or two definitions sharing a
## non-empty id and the same properties and smith level (DECISIONS SM15: ItemMods.same_item).
static func same_item(a: ItemDef, b: ItemDef) -> bool:
	return ItemMods.same_item(a, b)


## Addition: the [enum SortGroup] of [param def], from its facets in item-use precedence (equippable > teaches >
## respec > usable): weapons are main-hand, either-hand and two-handed gear; shields and the other armour slots are
## armour; rings and necklaces jewellery; usable and respec items consumables; books teach; everything else
## (currency, gems) is a valuable.
static func sort_group(def: ItemDef) -> int:
	if def == null:
		return SortGroup.VALUABLE
	var equippable := def.equippable()
	if equippable != null:
		match equippable.category:
			Enums.SlotCategory.MAIN_HAND, Enums.SlotCategory.EITHER_HAND, Enums.SlotCategory.TWO_HANDED:
				return SortGroup.WEAPON
			Enums.SlotCategory.RING, Enums.SlotCategory.NECKLACE:
				return SortGroup.JEWELLERY
			_:
				return SortGroup.ARMOUR
	var teaches := def.facet(TeachesSkillFacet) as TeachesSkillFacet
	if teaches != null and teaches.skill != null:
		return SortGroup.BOOK
	if def.facet(RespecFacet) != null:
		return SortGroup.CONSUMABLE
	var usable := def.facet(UsableFacet) as UsableFacet
	if usable != null and usable.use_skill != null:
		return SortGroup.CONSUMABLE
	return SortGroup.VALUABLE


# Tops up the stacks of [param def] in slot order with up to [param count] items; returns what is left.
func _top_up(def: ItemDef, count: int) -> int:
	var left := count
	var max_stack := def.max_stack()
	for stack: ItemStack in slots:
		if left <= 0:
			break
		if stack != null and same_item(stack.def, def) and stack.count < max_stack:
			var amount := mini(max_stack - stack.count, left)
			stack.count += amount
			left -= amount
	return left


func _valid(slot: int) -> bool:
	return slot >= 0 and slot < slots.size()


# Pours later partial stacks of an item into the earlier partial stacks of the same item, in slot order.
func _merge_partials() -> void:
	for i in slots.size():
		var into := slots[i]
		if into == null:
			continue
		var max_stack := into.def.max_stack()
		for j in range(i + 1, slots.size()):
			if into.count >= max_stack:
				break
			var from := slots[j]
			if from == null or not same_item(from.def, into.def):
				continue
			var amount := mini(from.count, max_stack - into.count)
			into.count += amount
			from.count -= amount
			if from.count <= 0:
				slots[j] = null


# The stacks and counts slot by slot, to tell whether a sort changed anything.
func _layout_signature() -> Array:
	var out: Array = []
	for stack: ItemStack in slots:
		if stack == null:
			out.append(null)
		else:
			out.append([stack.uid, stack.count])
	return out


# The total order of sort(); entries are {"stack": ItemStack, "index": int}.
func _sorts_before(a: Dictionary, b: Dictionary) -> bool:
	var sa: ItemStack = a["stack"]
	var sb: ItemStack = b["stack"]
	var group_a := sort_group(sa.def)
	var group_b := sort_group(sb.def)
	if group_a != group_b:
		return group_a < group_b
	if sa.def.rarity != sb.def.rarity:
		return sa.def.rarity > sb.def.rarity
	var by_name := _sort_name(sa.def).nocasecmp_to(_sort_name(sb.def))
	if by_name != 0:
		return by_name < 0
	var by_id := String(sa.def.id).casecmp_to(String(sb.def.id))
	if by_id != 0:
		return by_id < 0
	if sa.count != sb.count:
		return sa.count > sb.count
	var index_a: int = a["index"]
	var index_b: int = b["index"]
	return index_a < index_b


static func _sort_name(def: ItemDef) -> String:
	return def.display_name if not def.display_name.is_empty() else String(def.id)


static func _record_int(value: Variant, fallback: int) -> int:
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			var number: float = value
			if is_finite(number) and number == floorf(number):
				return int(number)
	return fallback
