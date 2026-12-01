class_name ItemPiles
extends RefCounted
## Items lying on the floor: where drops land, how piles merge and how the player picks them up (DECISIONS G21, G22;
## entities spec §3.10, §10.7; README D7, D8). Unity destroyed what did not fit in the bag, kept one pile per drop and
## let a pile hide under the stairs; here:
## - one pile entity per cell holds every stack lying there, one stack per item (counts may exceed the item's max
##   stack on the floor);
## - items dropped onto the stairs or the exit door roll to the nearest free cell without a feature;
## - a pickup takes what fits and leaves the rest in the pile, which despawns once empty; nothing is ever destroyed.
## A drop onto a cell that already has a pile replaces that pile with one holding both contents (DESPAWN then SPAWN),
## because a pile's look depends on its contents and views change only through recorded spawns and despawns (T6).
## The replacement inherits what the player knew of the old pile ([member Entity.seen]), so a pile seen earlier still
## counts as loot left behind when something drops onto it out of view (UI_DESIGN 4.18).
## Shared by MoveAction (auto-pickup), PickupAction, InteractAction (chest overflow) and DropAction; [method drop] is
## meant for every other drop too (an enemy's death drop), so all items land and merge by one rule. Never
## instantiated.

## The key of a taken entry's item in the Dictionaries this class returns ([code]{"def": ItemDef, "count": int}[/code]).
const KEY_DEF := "def"
## The key of a taken entry's count.
const KEY_COUNT := "count"


## Where items dropped at [param origin] land (DECISIONS G22): the origin itself unless the stairs or the exit door
## stand there; then the nearest cell that is free (G17) and holds no feature, found by a breadth-first search over
## walkable terrain (8-way, no corner cutting, Dir8.ALL8 order, so the choice is deterministic). Items pass blocked
## cells while rolling but never land on one. With no such cell reachable: the origin (items are never destroyed).
## BE phase B3 (GDD §18.4 "Pile landing avoids POIs"): a POI's cell (Entity.is_poi) is refused like a feature's.
static func landing_cell(dfloor: WorldMap, origin: Vector2i) -> Vector2i:
	if dfloor == null or not _refused(dfloor, origin):
		return origin
	var visited: Dictionary[Vector2i, bool] = {origin: true}
	var frontier: Array[Vector2i] = [origin]
	var head := 0
	while head < frontier.size():
		var c := frontier[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if visited.has(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			visited[n] = true
			if dfloor.is_free(n) and not _refused(dfloor, n):
				return n
			frontier.append(n)
	return origin


## Drops [param stacks] (taken over: do not keep using them) at [param origin] on the run's current floor: they land
## on [method landing_cell], merged with the pile already there (that pile is replaced: DESPAWN, then SPAWN of the
## merged pile, which keeps the old pile's [member Entity.seen] and own counts) or as a new pile (SPAWN). [param own]
## marks them as dropped by the player, so picking them up again is not counted as found. Returns the pile entity, or
## null when no stack held items.
static func drop(run: RunSession, origin: Vector2i, stacks: Array[ItemStack], own: bool = false) -> Entity:
	var items: Array[ItemStack] = []
	for stack: ItemStack in stacks:
		if stack != null and stack.def != null and stack.count > 0:
			merge_stack(items, stack)
	if items.is_empty():
		return null
	if run == null or run.factory == null:
		push_error("ItemPiles.drop: no run factory, %d stack(s) cannot be dropped" % items.size())
		return null
	var dfloor := run.current_floor
	var cell := landing_cell(dfloor, origin)
	var own_counts: Dictionary[StringName, int] = {}
	if own:
		for stack: ItemStack in items:
			own_counts[stack.def.id] = own_counts.get(stack.def.id, 0) + stack.count
	var old: Entity = dfloor.occupancy.pile_at(cell) if dfloor != null else null
	var old_seen := false
	if old != null:
		var merged: Array[ItemStack] = []
		for stack: ItemStack in old.pile:
			merge_stack(merged, stack)
		for stack: ItemStack in items:
			merge_stack(merged, stack)
		for item_id: StringName in old.pile_own:
			own_counts[item_id] = own_counts.get(item_id, 0) + old.pile_own[item_id]
		items = merged
		old_seen = old.seen
		run.factory.despawn(old)
	var pile_entity := run.factory.spawn(_pile_template(run), cell, {"pile": items})
	if pile_entity != null:
		pile_entity.pile_own = own_counts
		pile_entity.seen = pile_entity.seen or old_seen
	return pile_entity


## Moves what fits of the pile [param pile_entity] into [param taker]'s bag ([method take_into_bag]: a PICKUP per
## stack that moved), keeps the rest in the pile and despawns the pile once it is empty. For the run's player it
## logs "You pick up: {items}." and "Your bag is full: {items} stays on the floor." (UI_DESIGN 8.5). Returns the
## [method take_into_bag] result.
## BE gate D (GDD §9.14): [param setting] (a PickupRules value, ALL by default) limits what is offered to the bag
## (PickupRules.auto_taken: the step's Auto-pickup); what it leaves stays in the pile, in pile order, and is neither
## logged nor "left" (the bag-full line names only what did not fit).
static func pick_up(run: RunSession, taker: Entity, pile_entity: Entity,
		setting: int = PickupRules.ALL) -> Dictionary:
	if pile_entity == null or not pile_entity.is_pile():
		var nothing_taken: Array[Dictionary] = []
		var nothing_left: Array[ItemStack] = []
		return {"taken": nothing_taken, "left": nothing_left}
	var offered: Array[ItemStack] = pile_entity.pile
	if setting != PickupRules.ALL:
		offered = PickupRules.auto_taken(pile_entity.pile, setting)
	var result := take_into_bag(run, taker, offered, pile_entity.id, pile_entity.cell, pile_entity.pile_own)
	var left: Array[ItemStack] = result["left"]
	if setting == PickupRules.ALL:
		pile_entity.pile.assign(left)
	else:
		# What the setting did not offer stays, with what did not fit, in pile order.
		var kept: Array[ItemStack] = []
		for stack: ItemStack in pile_entity.pile:
			if not offered.has(stack) or left.has(stack):
				kept.append(stack)
		pile_entity.pile.assign(kept)
	if pile_entity.pile.is_empty() and run != null and run.factory != null:
		run.factory.despawn(pile_entity)
	if run != null and taker != null and taker == run.player:
		var taken: Array[Dictionary] = result["taken"]
		if not taken.is_empty():
			_emit(run, VisualEvent.log_line("You pick up: %s." % list_text(taken), VisualEvent.TONE_LOOT))
		if not left.is_empty():
			_emit(run, VisualEvent.log_line(bag_full_line(left), VisualEvent.TONE_INFO))
	return result


## Moves what fits of [param stacks] into [param taker]'s bag (Inventory.add: topping up its stacks, then empty
## slots), recording a PICKUP from the entity [param source_id] on [param source_cell] for every stack that moved,
## and counting the items the run's player finds (RunTracker.record_item) except those [param own] says it dropped
## itself (own is updated). Currency taken by the run's player goes whole into its purse instead (found gold through
## RunSession.add_found_gold, worth more with Gold Find, DECISIONS AT13; GU2), never into the bag, and its entries and
## PICKUP count what reached the purse. A taker without a bag takes nothing else. The stacks keep what did not fit
## (their counts are reduced). Returns [code]{"taken": Array[Dictionary] of {"def", "count"}, "left":
## Array[ItemStack]}[/code], both lists in stack order.
static func take_into_bag(run: RunSession, taker: Entity, stacks: Array[ItemStack], source_id: int,
		source_cell: Vector2i, own: Dictionary[StringName, int] = {}) -> Dictionary:
	var taken: Array[Dictionary] = []
	var left: Array[ItemStack] = []
	var bag: Inventory = taker.inventory if taker != null else null
	for stack: ItemStack in stacks:
		if stack == null or stack.def == null or stack.count <= 0:
			continue
		var moved := 0
		# What the taker gained: the moved count, or for found gold that count with the hero's Gold Find (AT13).
		var gained := 0
		if stack.def.is_currency and run != null and taker != null and taker == run.player:
			# DECISIONS AT13: found gold is worth more with Gold Find; gold the hero dropped itself is not found.
			var own_gold := mini(stack.count, int(own.get(stack.def.id, 0)))
			gained = run.add_gold(own_gold) + run.add_found_gold(stack.count - own_gold)
			moved = stack.count if gained > 0 else 0
		elif bag != null:
			moved = stack.count - clampi(bag.add(stack.def, stack.count), 0, stack.count)
			gained = moved
		if moved > 0:
			taken.append({KEY_DEF: stack.def, KEY_COUNT: gained})
			_emit(run, pickup_event(run, taker, source_id, source_cell, stack.def, gained))
			_count_found(run, taker, stack.def, gained, own)
		if moved < stack.count:
			stack.count -= moved
			left.append(stack)
	return {"taken": taken, "left": left}


## True when at least one item of [param stacks] fits in [param bag] (Inventory.room_for). Currency always fits: the
## player's pickups put it in the purse (DECISIONS GU2), so the player's PickupAction, the one caller, never refuses
## it.
static func fits_any(bag: Inventory, stacks: Array[ItemStack]) -> bool:
	if bag == null:
		return false
	for stack: ItemStack in stacks:
		if stack == null or stack.def == null or stack.count <= 0:
			continue
		if stack.def.is_currency or bag.room_for(stack.def) > 0:
			return true
	return false


## Adds [param stack] to [param list]: its count joins the stack of the same item already listed (one stack per item
## on the floor), else the stack itself is appended.
static func merge_stack(list: Array[ItemStack], stack: ItemStack) -> void:
	if stack == null or stack.def == null or stack.count <= 0:
		return
	for existing: ItemStack in list:
		if same_item(existing.def, stack.def):
			existing.count += stack.count
			return
	list.append(stack)


## True when [param a] and [param b] are the same item: the same definition, or two definitions with the same
## non-empty id and the same properties and smith level (DECISIONS SM15: ItemMods.same_item), so a pile never
## merges two different rolls.
static func same_item(a: ItemDef, b: ItemDef) -> bool:
	return ItemMods.same_item(a, b)


## The log and popup name of [param def]: its display name, else its id.
static func item_name(def: ItemDef) -> String:
	if def == null:
		return "?"
	return def.display_name if not def.display_name.is_empty() else String(def.id)


## "Name" for one item, "Name ×N" for more (UI_DESIGN 8.5 rule 4: no plurals or articles).
static func entry_text(def: ItemDef, amount: int) -> String:
	if amount == 1:
		return item_name(def)
	return "%s ×%d" % [item_name(def), amount]


## The comma-joined [method entry_text] of [param entries] ({"def", "count"} Dictionaries), with the counts of the
## same item summed, in first-appearance order: "Scroll of Frost, Gold ×3".
static func list_text(entries: Array[Dictionary]) -> String:
	var defs: Array[ItemDef] = []
	var counts: Array[int] = []
	for entry: Dictionary in entries:
		var def_value: Variant = entry.get(KEY_DEF)
		var amount: int = entry.get(KEY_COUNT, 0)
		if not (def_value is ItemDef) or amount <= 0:
			continue
		var def: ItemDef = def_value
		var at := -1
		for i in defs.size():
			if same_item(defs[i], def):
				at = i
				break
		if at < 0:
			defs.append(def)
			counts.append(amount)
		else:
			counts[at] += amount
	var parts := PackedStringArray()
	for i in defs.size():
		parts.append(entry_text(defs[i], counts[i]))
	return ", ".join(parts)


## The entries ({"def", "count"}) of [param stacks], for [method list_text].
static func stack_entries(stacks: Array[ItemStack]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for stack: ItemStack in stacks:
		if stack != null and stack.def != null and stack.count > 0:
			out.append({KEY_DEF: stack.def, KEY_COUNT: stack.count})
	return out


## "Your bag is full: {items} stays on the floor." for what [param left] holds (UI_DESIGN 8.5).
static func bag_full_line(left: Array[ItemStack]) -> String:
	var entries := stack_entries(left)
	var verb := "stays" if entries.size() == 1 else "stay"
	return "Your bag is full: %s %s on the floor." % [list_text(entries), verb]


## The PICKUP label of [param amount] [param def] (UI_DESIGN 8.3): "+3 Gold" for currency, else
## [method entry_text].
static func pickup_label(def: ItemDef, amount: int) -> String:
	if def != null and def.is_currency:
		return "+%d %s" % [amount, item_name(def)]
	return entry_text(def, amount)


## The PICKUP event of [param taker] taking [param amount] [param def] from the entity [param source_id] on
## [param source_cell] ([member VisualEvent.from]): the item's icon, its label, its id and its colour, the rarity
## colour (run.game.rarity; white without a palette), or for currency the UI's gold token (UI_DESIGN 8.3: "+3 Gold" is
## drawn in gold; CombatText.COLOR_GOLD mirrors the token, as for the ward's popups).
static func pickup_event(run: RunSession, taker: Entity, source_id: int, source_cell: Vector2i, def: ItemDef,
		amount: int) -> VisualEvent:
	var colour := Color.WHITE
	if def.is_currency:
		colour = CombatText.COLOR_GOLD
	elif run != null and run.game != null and run.game.rarity != null:
		colour = run.game.rarity.color_for(def.rarity)
	var icon := def.icon if def.icon != null else def.world_texture
	var taker_id := taker.id if taker != null else 0
	var ev := VisualEvent.pickup(taker_id, icon, amount, pickup_label(def, amount), source_id, def.id, colour)
	ev.from = source_cell
	return ev


# Counts [param amount] [param def] taken by [param taker] as found, except the part [param own] says the player
# dropped itself (own loses that part), in the tracker.
static func _count_found(run: RunSession, taker: Entity, def: ItemDef, amount: int,
		own: Dictionary[StringName, int]) -> void:
	var mine := 0
	if own.has(def.id):
		mine = mini(amount, own[def.id])
		var rest: int = own[def.id] - mine
		if rest > 0:
			own[def.id] = rest
		else:
			own.erase(def.id)
	if run == null or run.tracker == null or taker == null or taker != run.player:
		return
	if amount - mine > 0:
		run.tracker.record_item(def, amount - mine)


# The run's pile template (RunSession.pile_template: the dungeon type's, a hunt's pile.loot; B7a); without one (broken
# content, push_error) a bare runtime template, so a drop never destroys items (DECISIONS G21).
static func _pile_template(run: RunSession) -> EntityTemplate:
	var template := run.pile_template()
	if template != null:
		return template
	push_error("ItemPiles: the run has no pile_template")
	var fallback := EntityTemplate.new()
	fallback.id = &"prop.pile"
	fallback.display_name = "Item pile"
	fallback.faction = Enums.Faction.NEUTRAL
	fallback.blocks_movement = false
	fallback.can_move = false
	fallback.pushable = false
	return fallback


# Records [param ev] when the run has a recorder.
static func _emit(run: RunSession, ev: VisualEvent) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(ev)


# BE phase B3: true when no pile may land on [param c]: the stairs or the exit door (G22), or a living POI (GDD §18.4).
static func _refused(dfloor: WorldMap, c: Vector2i) -> bool:
	if dfloor.occupancy.feature_at(c) != null:
		return true
	for e: Entity in dfloor.occupancy.at(c):
		if e.is_alive() and e.is_poi():
			return true
	return false
