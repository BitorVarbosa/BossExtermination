class_name ItemCommands
extends RefCounted
## The item verbs every surface shares (UI_DESIGN 4.9, 4.19, 4.23, 6.2, 6.6; DECISIONS G20-G25, G11): the default
## action, equip, unequip, drop (with the quantity picker and the Rare+ confirmation), split, putting an item on the
## hotbar, the bag and paperdoll context-menu entries and the drag refusal texts, so the Bag tab, the verb prompts, the
## hotbar and the world drop zone behave the same. Turn actions go through PlayerInput (a use through request_item);
## free ones call RunSession. Never instantiated.
##
## Items are named by their stack uid (never a slot index alone: positions change), and a drop resolves the payload's
## uid against the bag again, so a stale drag never acts on another item. Every refusal goes through
## DungeonContext.reject (log line, toast, shake of the source, UI_DESIGN 6.12); a successful free command refreshes the
## windows at once (FILE_MANIFEST contract 7).

## Addition: the target kind of the world drop zone (UI_DESIGN 6.6 "Bag slot → map"), for [method drag_refusal].
const TARGET_WORLD := &"world"

## Addition: the refusal of a payload a surface never takes (UI_DESIGN 6.6, 6.12).
const NOT_THERE := "That doesn't go there."
## Addition: the refusal of an equipped item dragged anywhere but the bag or another legal paperdoll slot.
const TAKE_OFF_FIRST := "Take it off first."
## Addition: the refusal of a stash item dragged to the paperdoll, the hotbar or the map.
const BAG_FIRST := "Take it into your bag first."
## Addition: the refusal of an item that is not usable on the hotbar.
const HOTBAR_ONLY_USABLE := "Only skills and usable items go on the hotbar."
## Addition: the refusal of a paperdoll item dropped on a bag slot holding something it cannot swap with.
const EMPTY_SLOT_FIRST := "Drop it on an empty bag slot to take it off."

## Addition: the context-menu hint of an action that takes a turn.
const HINT_TURN := "1 TURN"
## Addition: the context-menu hint of a free command.
const HINT_FREE := "FREE"


## Proposed: The double-click / Enter action of 4.9 for the bag stack [param stack_uid]: equip (into the first legal
## slot), read, drink, eat or apply; gold and gemstones open the context menu instead.
static func default_action(ctx: DungeonContext, stack_uid: int, source: Control = null) -> void:
	var stack := _bag_stack(ctx, stack_uid)
	if stack == null:
		_reject(ctx, ItemUse.GONE_REASON, source)
		return
	match ItemUse.kind_of(stack.def):
		Enums.ItemUseKind.EQUIP:
			equip(ctx, stack_uid, -1, source)
		Enums.ItemUseKind.NONE:
			# Gold and gems have no use: Enter opens their menu beside the slot, its default entry selected (4.9).
			var slot := _hero(ctx).inventory.find_uid(stack_uid)
			var at := Vector2.ZERO
			if source != null and source.is_inside_tree():
				at = (source.get_global_transform_with_canvas() * Vector2(source.size.x, 0.0)).round()
			Overlay.context_menu(at, bag_entries(ctx, slot), source, true)
		_:
			if ctx.input != null:
				ctx.input.request_item(stack_uid, source)


## Proposed: Requests an EquipAction (1 turn) into [param slot] (-1: the first legal one).
static func equip(ctx: DungeonContext, stack_uid: int, slot: int = -1, source: Control = null) -> void:
	_request(ctx, EquipAction.new(stack_uid, slot), source)


## Proposed: Requests an UnequipAction (1 turn); refused with a full bag (G21). Addition: [param to_slot] is the bag
## slot a drag dropped it on (UnequipAction's second argument; -1 = the first room).
static func unequip(ctx: DungeonContext, slot: int, source: Control = null, to_slot: int = -1) -> void:
	_request(ctx, UnequipAction.new(slot, to_slot), source)


## Addition: Requests the move of the item worn in [param from_slot] to the other legal [param to_slot] (the other hand
## or ring, swapping with its occupant; EquipAction.move_equipped, 1 turn).
static func move_equipped(ctx: DungeonContext, from_slot: int, to_slot: int, source: Control = null) -> void:
	_request(ctx, EquipAction.move_equipped(from_slot, to_slot), source)


## Proposed: Requests a DropAction (1 turn): the quantity picker first when [param ask_count] for a stack, the Rare+
## confirmation when the setting is on (4.19).
static func drop(ctx: DungeonContext, stack_uid: int, ask_count: bool = false, source: Control = null) -> void:
	var stack := _bag_stack(ctx, stack_uid)
	if stack == null:
		_reject(ctx, ItemUse.GONE_REASON, source)
		return
	if ask_count and stack.count > 1:
		var def := stack.def
		Overlay.quantity_picker(stack.count, func(count: int) -> void: _confirm_drop(ctx, stack_uid, def, count, source),
				{"title": "Drop how many?", "icon": def.icon, "label": ItemText.name_with_count(def, stack.count)})
		return
	_confirm_drop(ctx, stack_uid, stack.def, stack.count, source)


## Proposed: The quantity picker (default half), then RunSession.bag_split (free). The picker gets the whole stack as
## its [code]total[/code] (4.19: a split takes at most count - 1), so it reads "max 2 (1 stays)" and [Max End] under
## "Stale Bread ×3", never "of 2" and "All" (wave 5).
static func split(ctx: DungeonContext, bag_slot: int, to_slot: int = -1, source: Control = null) -> void:
	var bag := _bag(ctx)
	var stack := bag.stack_at(bag_slot) if bag != null else null
	if stack == null:
		_reject(ctx, RunSession.EMPTY_SLOT_REASON, source)
		return
	if stack.count < 2:
		_reject(ctx, "A single item can't be split.", source)
		return
	var uid := stack.uid
	var maximum := stack.count - 1
	Overlay.quantity_picker(maximum, func(count: int) -> void: _split_now(ctx, uid, count, to_slot, source),
			{"title": "Split how many?", "initial": maxi(1, floori(stack.count / 2.0)), "icon": stack.def.icon,
			"label": ItemText.name_with_count(stack.def, stack.count), "total": stack.count})


## Proposed: Binds [param def] on the HotbarModel (free; refused with a reason for items that are not usable).
static func put_on_hotbar(ctx: DungeonContext, hotbar_index: int, def: ItemDef) -> void:
	if def == null or not can_put_on_hotbar(def):
		_reject(ctx, HOTBAR_ONLY_USABLE, null)
		return
	if ctx.hotbar == null:
		return
	ctx.hotbar.assign(hotbar_index, HotbarModel.KIND_ITEM, String(def.id))
	_refresh(ctx)


## Addition: takes [param def]'s binding off the hotbar (free, saved at once; the bag item's "Remove from hotbar",
## 4.23, which the keyboard reaches through the item menu, U1).
static func remove_from_hotbar(ctx: DungeonContext, def: ItemDef) -> void:
	if ctx == null or ctx.hotbar == null or def == null:
		return
	var index := ctx.hotbar.index_of(HotbarModel.KIND_ITEM, String(def.id))
	if index >= 0:
		ctx.hotbar.clear_slot(index)
		_refresh(ctx)


## Proposed: Whether [param def] may go on the hotbar: skills and usable items only (potions, scrolls, wands, food,
## books; 6.6). The rule is the hotbar model's own (HotbarModel.is_bindable_item), so a window never offers what the
## bar refuses.
static func can_put_on_hotbar(def: ItemDef) -> bool:
	return HotbarModel.is_bindable_item(def)


## Proposed: The default action's verb: "Equip", "Read", "Drink", "Eat", "Apply", or "" (gold, gemstone).
static func verb_for(ctx: DungeonContext, stack_uid: int) -> String:
	var stack := _bag_stack(ctx, stack_uid)
	return ItemUse.verb(stack.def) if stack != null else ""


## Proposed: The context-menu entries of a bag item (4.23), the default first, with turn hints and disabled reasons.
static func bag_entries(ctx: DungeonContext, bag_slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var bag := _bag(ctx)
	var stack := bag.stack_at(bag_slot) if bag != null else null
	if stack == null:
		return entries
	var def := stack.def
	var uid := stack.uid
	var check := ctx.queries.item_check(uid) if ctx.queries != null else {}
	var reason := str(check.get("reason", ""))
	var verb := ItemUse.verb(def)
	if not verb.is_empty():
		entries.append({"text": verb, "hint": HINT_TURN if reason.is_empty() else short_hint(reason),
				"disabled": not reason.is_empty(), "default": true,
				"callback": func() -> void: default_action(ctx, uid, null)})
	var equip_facet := def.equippable()
	if equip_facet != null and _hero(ctx) != null and _hero(ctx).equipment != null:
		var equipment := _hero(ctx).equipment
		var target := equipment.target_slot(def, -1)
		for other: int in equipment.legal_slots(def):
			if other == target or equip_facet.category == Enums.SlotCategory.TWO_HANDED:
				continue
			var other_reason := EquipAction.check(_hero(ctx), stack, other)
			entries.append({"text": "Equip in the %s" % ItemText.slot_name(other).to_lower(),
					"hint": HINT_TURN if other_reason.is_empty() else short_hint(other_reason),
					"disabled": not other_reason.is_empty(),
					"callback": func() -> void: equip(ctx, uid, other, null)})
	if can_put_on_hotbar(def) and ctx.hotbar != null:
		entries.append({"text": "Put on hotbar", "hint": HINT_FREE,
				"submenu": hotbar_submenu(ctx, func(index: int) -> void: put_on_hotbar(ctx, index, def))})
		# U1: the keyboard reaches this menu (Shift+Enter), so a bound item can leave the bar without the mouse.
		if ctx.hotbar.index_of(HotbarModel.KIND_ITEM, String(def.id)) >= 0:
			entries.append({"text": "Remove from hotbar", "hint": HINT_FREE,
					"callback": func() -> void: remove_from_hotbar(ctx, def)})
	if stack.count > 1:
		entries.append({"text": "Split…", "hint": HINT_FREE,
				"callback": func() -> void: split(ctx, bag.find_uid(uid), -1, null)})
	entries.append({"separator": true})
	entries.append({"text": "Drop…", "hint": HINT_TURN, "callback": func() -> void: drop(ctx, uid, true, null)})
	entries.append({"text": "Sort bag", "hint": HINT_FREE, "callback": func() -> void: sort_bag(ctx)})
	return entries


## Proposed: The context-menu entries of an equipped item (4.23).
static func equipped_entries(ctx: DungeonContext, slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var hero := _hero(ctx)
	if hero == null or hero.equipment == null:
		return entries
	var equipment := hero.equipment
	var holder := equipment.holder_slot(slot)
	var def := equipment.item_in(holder)
	if def == null:
		return entries
	var reason := UnequipAction.new(holder).validate(ctx.run, hero)
	entries.append({"text": "Unequip", "hint": HINT_TURN if reason.is_empty() else short_hint(reason),
			"disabled": not reason.is_empty(), "default": true,
			"callback": func() -> void: unequip(ctx, holder, null)})
	for other: int in equipment.legal_slots(def):
		if other == holder or def.equippable().category == Enums.SlotCategory.TWO_HANDED:
			continue
		var move_reason := equipment.can_move(holder, other)
		if move_reason == "It is already there.":
			continue
		var noun := "ring" if def.equippable().category == Enums.SlotCategory.RING else "hand"
		entries.append({"text": "Move to the other %s" % noun,
				"hint": HINT_TURN if move_reason.is_empty() else short_hint(move_reason),
				"disabled": not move_reason.is_empty(),
				"callback": func() -> void: move_equipped(ctx, holder, other, null)})
	return entries


## Addition: the "Put on hotbar ▸" submenu (4.23): slots 1-9 with their current content ("1 · Fireball", "4 · empty");
## [param assign] receives the chosen index.
static func hotbar_submenu(ctx: DungeonContext, assign: Callable) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for index in HotbarModel.SLOT_COUNT:
		var label := "%d%s%s" % [index + 1, UiFormat.SEPARATOR, hotbar_entry_name(ctx, index)]
		var chosen := index
		entries.append({"text": label, "hint": "CTRL+%d" % (index + 1), "callback": func() -> void: assign.call(chosen)})
	return entries


## Addition: the name of what hotbar slot [param index] holds ("Fireball", "Health Potion"), or "empty".
static func hotbar_entry_name(ctx: DungeonContext, index: int) -> String:
	if ctx.hotbar == null:
		return "empty"
	var entry := ctx.hotbar.entry(index)
	if entry.is_empty():
		return "empty"
	var def: Definition = ctx.run.resolve_def(StringName(str(entry.get("id", "")))) if ctx.run != null else null
	return def.display_name if def != null and not def.display_name.is_empty() else str(entry.get("id", ""))


## Addition: sorts the bag (RunSession.bag_sort, free) and refreshes the windows.
static func sort_bag(ctx: DungeonContext) -> void:
	if ctx.run == null:
		return
	ctx.run.bag_sort()
	_refresh(ctx)


## Proposed: Why [param payload] cannot be dropped on a [param target_kind] surface (SlotPayload.KIND_*, slot [param
## slot]), "" when it can: the refusal texts of 6.6 ("A ring goes in a ring slot.", "Take it off first."...).
## [param target_kind] is KIND_BAG, KIND_EQUIP, KIND_STASH, KIND_HOTBAR or [constant TARGET_WORLD].
static func drag_refusal(ctx: DungeonContext, payload: SlotPayload, target_kind: StringName, slot: int = -1) -> String:
	if payload == null:
		return NOT_THERE
	var hero := _hero(ctx) if ctx != null else null
	match target_kind:
		SlotPayload.KIND_BAG:
			match payload.kind:
				SlotPayload.KIND_BAG, SlotPayload.KIND_STASH:
					return ""
				SlotPayload.KIND_EQUIP:
					var bag := _bag(ctx)
					var occupant := bag.stack_at(slot) if bag != null else null
					if occupant == null or hero == null or hero.equipment == null:
						return ""
					var paperdoll := hero.equipment.holder_slot(payload.index)
					if not hero.equipment.can_equip(occupant.def, paperdoll).is_empty():
						return EMPTY_SLOT_FIRST
					# Milestone 22 step 4 (DECISIONS LV17): the swap would put on an item the hero can't meet.
					return Requirements.of_entity(hero, occupant.def)
			return NOT_THERE
		SlotPayload.KIND_EQUIP:
			match payload.kind:
				SlotPayload.KIND_BAG:
					var def := payload.def as ItemDef
					if hero == null or hero.equipment == null or def == null:
						return NOT_THERE
					var reason := hero.equipment.can_equip(def, slot)
					# Milestone 22 step 4 (DECISIONS LV17; UI_DESIGN 34.7): "Requires level 20." returns the drag.
					return reason if not reason.is_empty() else Requirements.of_entity(hero, def)
				SlotPayload.KIND_EQUIP:
					if hero == null or hero.equipment == null:
						return NOT_THERE
					var from := hero.equipment.holder_slot(payload.index)
					if from == slot or from == hero.equipment.holder_slot(slot):
						return ""
					return hero.equipment.can_move(from, slot)
				SlotPayload.KIND_STASH:
					return BAG_FIRST
			return NOT_THERE
		SlotPayload.KIND_STASH:
			match payload.kind:
				SlotPayload.KIND_BAG, SlotPayload.KIND_STASH:
					return ""
				SlotPayload.KIND_EQUIP:
					return TAKE_OFF_FIRST
			return NOT_THERE
		SlotPayload.KIND_HOTBAR:
			match payload.kind:
				SlotPayload.KIND_BAG:
					return "" if can_put_on_hotbar(payload.def as ItemDef) else HOTBAR_ONLY_USABLE
				SlotPayload.KIND_SKILL, SlotPayload.KIND_HOTBAR:
					return ""
				SlotPayload.KIND_EQUIP:
					return TAKE_OFF_FIRST
				SlotPayload.KIND_STASH:
					return BAG_FIRST
			return NOT_THERE
		TARGET_WORLD:
			match payload.kind:
				SlotPayload.KIND_BAG, SlotPayload.KIND_HOTBAR:
					return ""
				SlotPayload.KIND_EQUIP:
					return TAKE_OFF_FIRST
				SlotPayload.KIND_STASH:
					return BAG_FIRST
			return NOT_THERE
	return NOT_THERE


## Addition: the turns an accepted drop of [param payload] on [param target_kind] costs (UI_DESIGN 6.6, G20): 1 for an
## equip, an unequip, a move between paperdoll slots and a drop on the map; 0 for moves, merges, splits, swaps inside
## the bag or the stash, stash transfers and hotbar bindings.
static func drop_turn_cost(payload: SlotPayload, target_kind: StringName) -> int:
	if payload == null:
		return 0
	if target_kind == SlotPayload.KIND_EQUIP and payload.kind in [SlotPayload.KIND_BAG, SlotPayload.KIND_EQUIP]:
		return 1
	if payload.kind == SlotPayload.KIND_EQUIP and target_kind == SlotPayload.KIND_BAG:
		return 1
	if target_kind == TARGET_WORLD and payload.kind == SlotPayload.KIND_BAG:
		return 1
	return 0


## Addition: performs an accepted drop of [param payload] on slot [param slot] of a [param target_kind] surface (the
## rows of UI_DESIGN 6.6): bag moves, merges, swaps and Shift splits (free); equips, unequips into that slot, swaps
## with a bag item and paperdoll moves (1 turn, through PlayerInput); stash deposits, takes and moves (free; Shift: the
## quantity picker); drops on the map (1 turn; Shift: the picker); hotbar bindings (free). [param source] shakes on a
## refusal.
static func perform_drop(ctx: DungeonContext, payload: SlotPayload, target_kind: StringName, slot: int,
		source: Control = null) -> void:
	var reason := drag_refusal(ctx, payload, target_kind, slot)
	if not reason.is_empty():
		_reject(ctx, reason, source)
		return
	var bag := _bag(ctx)
	match target_kind:
		SlotPayload.KIND_BAG:
			match payload.kind:
				SlotPayload.KIND_BAG:
					var from := bag.find_uid(payload.uid) if bag != null else -1
					if from < 0:
						_reject(ctx, ItemUse.GONE_REASON, source)
						return
					if from == slot:
						return
					var stack := bag.stack_at(from)
					if payload.split and stack.count > 1 and bag.stack_at(slot) == null:
						split(ctx, from, slot, source)
						return
					_free(ctx, ctx.run.bag_move(from, slot), source)
				SlotPayload.KIND_EQUIP:
					var occupant := bag.stack_at(slot) if bag != null else null
					var paperdoll := _hero(ctx).equipment.holder_slot(payload.index)
					if occupant == null:
						unequip(ctx, paperdoll, source, slot)
					else:
						equip(ctx, occupant.uid, paperdoll, source)
				SlotPayload.KIND_STASH:
					_stash_take_drop(ctx, payload, slot, source)
		SlotPayload.KIND_EQUIP:
			match payload.kind:
				SlotPayload.KIND_BAG:
					equip(ctx, payload.uid, slot, source)
				SlotPayload.KIND_EQUIP:
					var from := _hero(ctx).equipment.holder_slot(payload.index)
					if from != slot and from != _hero(ctx).equipment.holder_slot(slot):
						move_equipped(ctx, from, slot, source)
		SlotPayload.KIND_STASH:
			match payload.kind:
				SlotPayload.KIND_BAG:
					var from := bag.find_uid(payload.uid) if bag != null else -1
					if from < 0:
						_reject(ctx, ItemUse.GONE_REASON, source)
						return
					var stack := bag.stack_at(from)
					if payload.split and stack.count > 1:
						_pick(ctx, stack, "Deposit how many?",
								func(count: int) -> void: deposit(ctx, from, count, slot, source))
					else:
						deposit(ctx, from, stack.count, slot, source)
				SlotPayload.KIND_STASH:
					var stash_from := _stash_index(ctx, payload)
					if stash_from >= 0 and stash_from != slot:
						_free(ctx, ctx.run.stash_move(stash_from, slot), source)
		SlotPayload.KIND_HOTBAR:
			if payload.kind == SlotPayload.KIND_BAG:
				put_on_hotbar(ctx, slot, payload.def as ItemDef)
		TARGET_WORLD:
			if payload.kind == SlotPayload.KIND_BAG:
				drop(ctx, payload.uid, payload.split, source)


# --- Stash transfers (UI_DESIGN 4.12; G21, G24) ----------------------------------------------------------------------


## Addition: moves [param count] items of bag slot [param bag_slot] into the stash ([param to_slot] -1: a merge, then
## the first empty slot); free and transactional (RunSession.stash_deposit). Refusals ("The stash is full (50/50).")
## go through DungeonContext.reject; [param source] shakes. A move that only partly fits toasts what stayed (the
## core's RunSession.last_transfer_note, "The stash is full (50/50): Gold ×492 stays in your bag.", a warning; 4.12,
## 4.21; wave 5), as [method deposit_all] toasts its report.
static func deposit(ctx: DungeonContext, bag_slot: int, count: int, to_slot: int = -1, source: Control = null) -> String:
	var reason := ctx.run.stash_deposit(bag_slot, count, to_slot)
	_free(ctx, reason, source)
	_toast_transfer_note(ctx, reason)
	return reason


## Addition: moves [param count] items of stash slot [param stash_slot] into the bag (RunSession.stash_withdraw). A
## move that only partly fits toasts what stayed ("Your bag is full: Gold ×491 stays in the stash.", a warning; wave 5).
static func take(ctx: DungeonContext, stash_slot: int, count: int, to_slot: int = -1, source: Control = null) -> String:
	var reason := ctx.run.stash_withdraw(stash_slot, count, to_slot)
	_free(ctx, reason, source)
	_toast_transfer_note(ctx, reason)
	return reason


## Addition: [Deposit all] (RunSession.stash_deposit_all, free) and its report: "Moved 5 items. 1 did not fit (stash
## full)." (a toast; success when everything moved, warning otherwise). Items are counted as stacks. Returns the
## report, or the refusal.
static func deposit_all(ctx: DungeonContext, source: Control = null) -> String:
	var bag := _bag(ctx)
	if bag == null:
		return ""
	var before: Dictionary[int, int] = {}
	for stack: ItemStack in bag.stacks():
		before[stack.uid] = stack.count
	var reason := ctx.run.stash_deposit_all()
	if not reason.is_empty():
		_reject(ctx, reason, source)
		return reason
	_refresh(ctx)
	# A stack counts as moved when any of it moved (a partial top-up included), as kept when any of it stayed.
	var kept := 0
	var moved := 0
	for uid: int in before:
		var index := bag.find_uid(uid)
		var now := bag.stack_at(index).count if index >= 0 else 0
		if now < before[uid]:
			moved += 1
		if now > 0:
			kept += 1
	var report := deposit_all_report(moved, kept)
	ctx.toast(report, &"success" if kept == 0 else &"warning")
	return report


## Addition: "Moved 5 items. 1 did not fit (stash full)." / "Moved 6 items." (UI_DESIGN 4.12).
static func deposit_all_report(moved: int, kept: int) -> String:
	var text := "Moved %s." % UiFormat.count_noun(moved, "item")
	if kept > 0:
		text += " %d did not fit (stash full)." % kept
	return text


## Addition: the context-menu entries of a stash item (4.23): Take, Take some…, Sort stash.
static func stash_entries(ctx: DungeonContext, stash_slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var stack := ctx.run.stash.stack_at(stash_slot) if ctx.run != null and ctx.run.stash != null else null
	if stack == null:
		return entries
	entries.append({"text": "Take", "hint": HINT_FREE, "default": true,
			"callback": func() -> void: take(ctx, stash_slot, stack.count, -1, null)})
	if stack.count > 1:
		entries.append({"text": "Take some…", "hint": HINT_FREE,
				"callback": func() -> void: _pick(ctx, stack, "Take how many?",
						func(count: int) -> void: take(ctx, stash_slot, count, -1, null))})
	entries.append({"separator": true})
	entries.append({"text": "Sort stash", "hint": HINT_FREE, "callback": func() -> void: sort_stash(ctx)})
	return entries


## Addition: the context-menu entries of a bag item in the Stash tab (4.23): Deposit, Deposit some…, Deposit all.
static func bag_in_stash_entries(ctx: DungeonContext, bag_slot: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var bag := _bag(ctx)
	var stack := bag.stack_at(bag_slot) if bag != null else null
	if stack == null:
		return entries
	entries.append({"text": "Deposit", "hint": HINT_FREE, "default": true,
			"callback": func() -> void: deposit(ctx, bag_slot, stack.count, -1, null)})
	if stack.count > 1:
		entries.append({"text": "Deposit some…", "hint": HINT_FREE,
				"callback": func() -> void: _pick(ctx, stack, "Deposit how many?",
						func(count: int) -> void: deposit(ctx, bag_slot, count, -1, null))})
	entries.append({"text": "Deposit all", "hint": HINT_FREE, "callback": func() -> void: deposit_all(ctx, null)})
	return entries


## Addition: sorts the stash (RunSession.stash_sort: the bag sort's order; free; 4.12, 4.23, 6.2). Returns "" or the
## refusal (the stash closed, the run ended), which is shown (6.12).
static func sort_stash(ctx: DungeonContext, source: Control = null) -> String:
	if ctx == null or ctx.run == null:
		return RunSession.STASH_CLOSED_REASON
	var reason := ctx.run.stash_sort()
	if not reason.is_empty():
		_reject(ctx, reason, source)
		return reason
	_refresh(ctx)
	return ""


## Addition: a short context-menu hint for a refusal ("BAG FULL", "FULL HEALTH", "KNOWN", "NO MANA", "NOTHING",
## "UNAVAILABLE"...).
static func short_hint(reason: String) -> String:
	var lower := reason.to_lower()
	if lower.contains("bag is full"):
		return "BAG FULL"
	if lower.contains("stash is full"):
		return "STASH FULL"
	if lower.contains("full health"):
		return "FULL HEALTH"
	if lower.contains("already know"):
		return "KNOWN"
	if lower.contains("mana"):
		return "NO MANA"
	if lower.contains("nothing to refund"):
		return "NOTHING"
	if lower.contains("ring slot") or lower.contains("left hand") or lower.contains("go there") \
			or lower.contains("can't go"):
		return "WRONG SLOT"
	if lower.contains("gone"):
		return "GONE"
	if lower.contains("not available"):
		return "UNAVAILABLE"
	return "CAN'T"


# --- Helpers -------------------------------------------------------------------------------------------------------


static func _confirm_drop(ctx: DungeonContext, stack_uid: int, def: ItemDef, count: int, source: Control) -> void:
	if count <= 0:
		return
	var rare := def != null and int(def.rarity) >= Enums.Rarity.RARE
	if rare and bool(Settings.get_value(Settings.CONFIRM_DROP_RARE)):
		var title := "Drop the %s?" % ItemText.item_name(def)
		var spec := DialogSpec.confirm(title, "It stays on this floor and is lost if you go down.", "Drop",
				func() -> void: _request(ctx, DropAction.new(stack_uid, count), source), "Keep")
		Overlay.dialog(spec)
		return
	_request(ctx, DropAction.new(stack_uid, count), source)


static func _split_now(ctx: DungeonContext, stack_uid: int, count: int, to_slot: int, source: Control) -> void:
	if count <= 0:
		return
	var bag := _bag(ctx)
	var from := bag.find_uid(stack_uid) if bag != null else -1
	if from < 0:
		_reject(ctx, ItemUse.GONE_REASON, source)
		return
	_free(ctx, ctx.run.bag_split(from, count, to_slot), source)


# The toast of a stash transfer that moved only part of what was asked (UI_DESIGN 4.12 "Partial moves ... say so",
# 4.21 "bag and stash results"): the core already logged RunSession.last_transfer_note, so only the toast is added. A
# refusal (already shown by reject) or a whole move leaves no note.
static func _toast_transfer_note(ctx: DungeonContext, reason: String) -> void:
	if not reason.is_empty() or ctx == null or ctx.run == null:
		return
	var note := ctx.run.last_transfer_note
	if not note.is_empty():
		ctx.toast(note, &"warning")


static func _stash_take_drop(ctx: DungeonContext, payload: SlotPayload, slot: int, source: Control) -> void:
	var from := _stash_index(ctx, payload)
	if from < 0:
		_reject(ctx, ItemUse.GONE_REASON, source)
		return
	var stack := ctx.run.stash.stack_at(from)
	if payload.split and stack.count > 1:
		_pick(ctx, stack, "Take how many?", func(count: int) -> void: take(ctx, from, count, slot, source))
	else:
		take(ctx, from, stack.count, slot, source)


# The stash slot of the payload's stack (by uid; its index when the uid is unknown).
static func _stash_index(ctx: DungeonContext, payload: SlotPayload) -> int:
	if ctx.run == null or ctx.run.stash == null:
		return -1
	var found := ctx.run.stash.find_uid(payload.uid) if payload.uid != 0 else -1
	if found >= 0:
		return found
	return payload.index if ctx.run.stash.stack_at(payload.index) != null else -1


## The quantity picker for [param stack] (default: all of it); [param chosen] receives a positive count.
static func _pick(_ctx: DungeonContext, stack: ItemStack, title: String, chosen: Callable) -> void:
	Overlay.quantity_picker(stack.count, func(count: int) -> void: _picked(count, chosen),
			{"title": title, "icon": stack.def.icon, "label": ItemText.name_with_count(stack.def, stack.count)})


static func _picked(count: int, chosen: Callable) -> void:
	if count > 0:
		chosen.call(count)


## The hero of [param ctx]'s run (read from the run itself, so the item rules never depend on another module's
## helpers), or null.
static func _hero(ctx: DungeonContext) -> Entity:
	if ctx == null or ctx.run == null:
		return null
	return ctx.run.player


static func _request(ctx: DungeonContext, action: Action, source: Control) -> void:
	if ctx != null and ctx.input != null:
		ctx.input.request_action(action, source)


static func _free(ctx: DungeonContext, reason: String, source: Control) -> void:
	if reason.is_empty():
		Audio.play(&"ui_drop")
		_refresh(ctx)
	else:
		_reject(ctx, reason, source)


static func _reject(ctx: DungeonContext, reason: String, source: Control) -> void:
	if ctx != null:
		ctx.reject(reason, source)


static func _refresh(ctx: DungeonContext) -> void:
	if ctx != null and ctx.windows != null:
		ctx.windows.refresh_all()


static func _bag(ctx: DungeonContext) -> Inventory:
	var hero := _hero(ctx) if ctx != null else null
	return hero.inventory if hero != null else null


static func _bag_stack(ctx: DungeonContext, stack_uid: int) -> ItemStack:
	var bag := _bag(ctx)
	if bag == null:
		return null
	return bag.stack_at(bag.find_uid(stack_uid))
