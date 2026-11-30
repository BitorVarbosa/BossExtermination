class_name Encounters
extends RefCounted
## The acts of the encounters (DECISIONS EN7, EN11, EN12, EN14, EN18, EN20, EN21; ARCHITECTURE §32.4): why an act
## cannot be done now, the act itself (buying a ware, drinking from the fountain), which prop [e] means, the window's
## and the tooltip's data, the discovery lines and the run result's lines. Acts draw nothing (EN16). Never
## instantiated. BE phase A3 removed the prisoner and the blood altar; the merchant and the fountain stay for BE's POIs
## (GDD §18.4: this prop, window and 1-turn act skeleton becomes Pois and PoiAction).

## No encounter, no hero, or an entity that is no encounter's prop.
const NOWHERE_REASON := "There is nothing here to use."
## The prop is not next to the hero (EN21).
const NOT_ADJACENT_REASON := "Stand next to it first."
## The purse cannot pay a ware: "%d" is the gold missing (the Market's words, MarketOps.NOT_ENOUGH_GOLD).
const NO_GOLD_REASON := "Not enough gold: you need %d more."
## The bag cannot take the item (EN14).
const NO_ROOM_REASON := "Make room in your bag first."
## A ware that was bought already.
const SOLD_REASON := "That ware is sold."
## A choice that names no ware.
const NO_WARE_REASON := "Choose a ware first."
## Bought (EN11): the item, the price.
const BOUGHT_LINE := "You buy: %s (%d gold)."
## Drunk (EN12).
const DRANK_LINE := "You drink. Your wounds close, and a chill settles in your arms. You are Cursed."
## The result's line of a purchase: the item, the price.
const RESULT_BOUGHT := "Bought from the merchant: %s (%d gold)."
## The result's line of a drink from the fountain.
const RESULT_DRANK := "Drank from the cursed fountain."


## The rules of [param run] (EncounterRoll.rules_of).
static func rules_of(run: RunSession) -> EncounterRules:
	return EncounterRoll.rules_of(run)


## Why the hero cannot do [param prop]'s act now (choice = the merchant's ware index); "" when it can (EN7, EN11,
## EN21).
static func reason(run: RunSession, prop: Entity, choice: int = 0) -> String:
	if run == null or run.player == null or not run.player.is_alive() or prop == null or not prop.is_alive() \
			or prop.encounter == null or run.current_floor == null or not run.current_floor.occupancy.has(prop):
		return NOWHERE_REASON
	var hero := run.player
	if not Dir8.is_adjacent(hero.cell, prop.cell):
		return NOT_ADJACENT_REASON
	if not run.current_floor.corner_ok(hero.cell, prop.cell):
		return InteractAction.CORNER_REASON
	var encounter := prop.encounter
	if encounter.is_used():
		return encounter.def.used_line
	match encounter.kind():
		Enums.EncounterKind.MERCHANT:
			if choice < 0 or choice >= encounter.wares.size():
				return NO_WARE_REASON
			if encounter.sold[choice]:
				return SOLD_REASON
			var price := encounter.prices[choice]
			if hero.purse < price:
				return NO_GOLD_REASON % (price - hero.purse)
			if not _fits(hero, encounter.wares[choice]):
				return NO_ROOM_REASON
	return ""


## Does [param prop]'s act ([method reason] must be ""): its lines, its result entry and its effect (EN11, EN12).
## The fountain shows its used look (OPEN).
static func act(run: RunSession, prop: Entity, choice: int = 0) -> void:
	if not reason(run, prop, choice).is_empty():
		return
	var encounter := prop.encounter
	match encounter.kind():
		Enums.EncounterKind.MERCHANT:
			_buy(run, prop, encounter, choice)
		Enums.EncounterKind.FOUNTAIN:
			_drink(run, prop, encounter)


## The prop [e] means (EN21): the first living, unused encounter's prop next to the hero in Dir8.ALL8 order whose
## corner the hero can pass, or null.
static func near(run: RunSession) -> Entity:
	if run == null or run.player == null or run.current_floor == null:
		return null
	for d: Vector2i in Dir8.ALL8:
		var c := run.player.cell + d
		if not run.current_floor.corner_ok(run.player.cell, c):
			continue
		for e: Entity in run.current_floor.occupancy.at(c):
			if e.is_alive() and e.encounter != null and not e.encounter.is_used():
				return e
	return null


## The window's and the tooltip's data for [param prop] (UI_DESIGN 25.2, 25.3): [code]{kind, title, story,
## discovery, act_label, used, used_line, reason, rows: Array[Dictionary], purse}[/code]; each row is
## [code]{def: ItemDef, price: int, sold: bool, reason: String}[/code] (the merchant's wares). Empty for a prop of no
## encounter.
static func view(run: RunSession, prop: Entity) -> Dictionary:
	if prop == null or prop.encounter == null or prop.encounter.def == null:
		return {}
	var encounter := prop.encounter
	var def := encounter.def
	var out := {"kind": encounter.kind(), "title": def.title, "story": def.story, "discovery": def.discovery,
		"act_label": def.act_label, "used": encounter.is_used(), "used_line": def.used_line,
		"reason": reason(run, prop, _first_ware(encounter)), "rows": [],
		"purse": run.player.purse if run != null and run.player != null else 0}
	var rows: Array[Dictionary] = []
	match encounter.kind():
		Enums.EncounterKind.MERCHANT:
			for i in encounter.wares.size():
				rows.append({"def": encounter.wares[i].def, "price": encounter.prices[i], "sold": encounter.sold[i],
					"reason": reason(run, prop, i)})
	out["rows"] = rows
	return out


## Logs the discovery line (EN18) of [param dfloor]'s encounter the first time its prop is seen.
static func note_seen(run: RunSession, dfloor: DungeonFloor) -> void:
	if run == null or dfloor == null or dfloor.encounter == null or dfloor.encounter.discovered:
		return
	var encounter := dfloor.encounter
	var seen := false
	for e: Entity in dfloor.occupancy.at(encounter.cell):
		if e.encounter == encounter and e.seen:
			seen = true
	if not seen:
		return
	encounter.discovered = true
	if encounter.def != null and not encounter.def.discovery.is_empty() and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(encounter.def.discovery, VisualEvent.TONE_INFO))


## The run result's encounter lines (EN20): the run's acts in order, each [code]{kind, text, tone}[/code].
static func result_lines(log_entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in log_entries:
		out.append({"kind": entry["kind"], "text": str(entry["text"]), "tone": &"text"})
	return out


# EN11: the price from the purse, the ware into the bag (a find), the ware marked sold.
static func _buy(run: RunSession, prop: Entity, encounter: Encounter, choice: int) -> void:
	var hero := run.player
	var price := encounter.prices[choice]
	var ware := encounter.wares[choice]
	var item_name := ItemPiles.item_name(ware.def)
	hero.purse -= price
	encounter.sold[choice] = true
	run.recorder.emit(VisualEvent.log_line(BOUGHT_LINE % [item_name, price], VisualEvent.TONE_LOOT))
	_take(run, prop, ItemStack.new(ware.def, 1))
	run.encounter_log.append({"kind": Enums.EncounterKind.MERCHANT, "text": RESULT_BOUGHT % [item_name, price]})


# EN12: HP and mana in full, then one stack of the curse; the fountain runs dry.
static func _drink(run: RunSession, prop: Entity, encounter: Encounter) -> void:
	var hero := run.player
	encounter.used = true
	run.recorder.emit(VisualEvent.open(prop.id))
	if hero.stats != null:
		hero.stats.hp.refill()
		hero.stats.mana.refill()
	run.recorder.emit(VisualEvent.log_line(DRANK_LINE, VisualEvent.TONE_DANGER))
	var rules := rules_of(run)
	if rules != null and rules.curse != null and hero.conditions != null:
		hero.conditions.apply(rules.curse, 1, prop.id)
	run.encounter_log.append({"kind": Enums.EncounterKind.FOUNTAIN, "text": RESULT_DRANK})


# The item into the hero's bag by the pickup path (EN14: a find), then the Library's and the feats' lines.
static func _take(run: RunSession, prop: Entity, stack: ItemStack) -> void:
	var stacks: Array[ItemStack] = [stack]
	var result := ItemPiles.take_into_bag(run, run.player, stacks, prop.id, prop.cell)
	for line: String in result.get("codex", PackedStringArray()):
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_LOOT))
	for line: String in result.get("feats", PackedStringArray()):
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_PROGRESS))


# True when the hero's bag can take the whole of [param stack] (EN14).
static func _fits(hero: Entity, stack: ItemStack) -> bool:
	return hero.inventory != null and stack != null and stack.def != null \
			and hero.inventory.room_for(stack.def) >= stack.count


# The first unsold ware's index (the merchant's window reason), else 0.
static func _first_ware(encounter: Encounter) -> int:
	for i in encounter.sold.size():
		if not encounter.sold[i]:
			return i
	return 0
