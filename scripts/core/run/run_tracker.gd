class_name RunTracker
extends RefCounted
## Accumulates what the run summary reports (ARCHITECTURE §7.1 tracker, DECISIONS S4): kills, items found, damage
## dealt and taken, floors reached, XP and levels gained, the cause of death and the hero's last hits. The services
## feed it at the moment things happen, so the summary never has to reconstruct the run's history:
## DeathService (kills, the cause of death), ItemPiles (items found: chest loot and pickups, never the player's own
## re-picked drops), DamageService (damage and the recent hits), Experience (XP and levels) and RunSession (floors).
## RunSession.end_run copies the totals into the RunResult ([method fill_result]).

## Proposed addition: how many damage lines on the hero [member recent_hits] keeps (ARCHITECTURE §16).
const RECENT_HITS := 3

## Proposed: enemies killed.
var kills: int = 0
## Proposed addition: rounds played (TurnSystem keeps it equal to its round_index).
var rounds: int = 0
## Proposed: the items found as "Name" or "Name ×N" (UI_DESIGN 8.5 rule 4), one entry per item, its counts summed,
## in the order each item was first found ([member found_items] is the same list with the definitions).
var items_found: Array[String] = []
## Proposed addition: the items found, [code]{"def": ItemDef, "count": int}[/code] per item in first-found order (the
## summary's icons, UI_DESIGN 4.20).
var found_items: Array[Dictionary] = []
## Proposed: damage the player dealt.
var damage_dealt: float = 0.0
## Proposed: damage the player took.
var damage_taken: float = 0.0
## Proposed: deepest floor reached, 1-based (0 before the first floor is built).
var floors_reached: int = 0
## Proposed: XP gained (after the multiplier).
var xp_gained: int = 0
## Proposed: levels gained.
var levels_gained: int = 0
## Proposed: what killed the player ("" while alive).
var cause_of_death: String = ""
## The last [constant RECENT_HITS] damage lines on the hero, oldest first (ARCHITECTURE §16: the death recap of the
## run summary, UI_DESIGN 4.20).
var recent_hits: Array[String] = []

# The items found and their summed counts, index-aligned with items_found and found_items.
var _found_defs: Array[ItemDef] = []
var _found_counts: Array[int] = []


## Proposed: counts the kill of [param _victim] (the caller decides what counts; summons' deaths do not, G28).
func record_kill(_victim: Entity) -> void:
	kills += 1


## Proposed: notes [param count] x [param item] found: they join the entry of the same item (the same definition or
## the same id), else a new entry is added. Null items and counts below 1 are ignored.
func record_item(item: ItemDef, count: int) -> void:
	if item == null or count <= 0:
		return
	for i in _found_defs.size():
		if ItemPiles.same_item(_found_defs[i], item):
			_found_counts[i] += count
			found_items[i]["count"] = _found_counts[i]
			items_found[i] = ItemPiles.entry_text(_found_defs[i], _found_counts[i])
			return
	_found_defs.append(item)
	_found_counts.append(count)
	found_items.append({"def": item, "count": count})
	items_found.append(ItemPiles.entry_text(item, count))


## Proposed addition: notes the damage line [param line] on the hero, keeping the last [constant RECENT_HITS]
## (DamageService calls it for every hit that cost the hero HP).
func record_hit(line: String) -> void:
	recent_hits.append(line)
	while recent_hits.size() > RECENT_HITS:
		recent_hits.remove_at(0)


## Proposed: adds [param amount] to the damage the player dealt.
func add_damage_dealt(amount: float) -> void:
	damage_dealt += amount


## Proposed: adds [param amount] to the damage the player took.
func add_damage_taken(amount: float) -> void:
	damage_taken += amount


## Proposed addition: notes that [param total] rounds have been played (TurnSystem, at the end of every round).
func record_rounds(total: int) -> void:
	rounds = maxi(rounds, total)


## Proposed: notes that floor [param index] (0-based) was reached.
func record_floor(index: int) -> void:
	floors_reached = maxi(floors_reached, index + 1)


## Proposed: adds [param amount] XP and [param levels] levels gained.
func record_xp(amount: int, levels: int) -> void:
	xp_gained += amount
	levels_gained += levels


## Proposed: notes what killed the player.
func record_death(cause: String) -> void:
	cause_of_death = cause


## Proposed: copies the totals into [param result]: kills, rounds, the items found (names and entries), the floors
## reached, XP, levels, the cause of death, the recent hits and the damage taken.
func fill_result(result: RunResult) -> void:
	result.kills = kills
	result.rounds = rounds
	result.items_found.assign(items_found)
	result.found_items.clear()
	for i in _found_defs.size():
		result.found_items.append({"def": _found_defs[i], "count": _found_counts[i]})
	result.floors_reached = floors_reached
	result.xp_gained = xp_gained
	result.levels_gained = levels_gained
	result.cause_of_death = cause_of_death
	result.recent_hits.assign(recent_hits)
	result.damage_taken = damage_taken
