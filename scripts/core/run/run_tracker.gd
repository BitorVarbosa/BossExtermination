class_name RunTracker
extends RefCounted
## Accumulates what the run summary reports (ARCHITECTURE §7.1 tracker, DECISIONS S4): kills, items found, damage
## dealt and taken, floors reached, XP and levels gained, the cause of death and the hero's last hits. The services
## feed it at the moment things happen, so the summary never has to reconstruct the run's history:
## DeathService (kills, the cause of death), ItemPiles (items found: chest loot and pickups, never the player's own
## re-picked drops), DamageService (damage and the recent hits), Experience (XP and levels) and RunSession (floors).
## RunSession.end_run copies the totals into the RunResult ([method fill_result]).
##
## BE phase B7a (GDD §3 "Run Summary"): a hunt also counts its Run Summary's blocks (kills by rank, champions, chests,
## fountains, food and drinks, Second Wind, the director's undead, the boss fight, the clock strip's markers):
## WorldSession installs its ENTITY_DIED observer ([method install]) and its boss watch ([method watch_boss]).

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


# --- BE phase B7a: the hunt's Run Summary blocks (GDD §3 "Run Summary") ---------------------------------------------

## BE: the corruption bar's markers of the Run Summary's Clock block, in order: [code]{round: int, kind: StringName,
## text: String}[/code] (round = the turns spent when it happened; kinds in RunResult.clock_marks).
var marks: Array[Dictionary] = []
## BE: the hero's kills by rank, [code]{Enums.Rank value: count}[/code] (structures and the boss excluded; a champion
## counts in its kind's rank).
var kills_by_rank: Dictionary = {}
## BE: the champions the hero slew, by name.
var champions_slain: PackedStringArray = PackedStringArray()
## BE: the chests the hero opened (InteractAction).
var chests_opened: int = 0
## BE: the fountain drinks (WorldSession, on an accepted PoiAction DRINK).
var fountains_used: int = 0
## BE: the consumables used that are not food (UseItemAction).
var potions_used: int = 0
## BE: the food eaten (UseItemAction).
var food_used: int = 0
## BE: Second Wind's saves of the hero (WorldSession, from DeathWardPassive.spent_count).
var second_wind_saves: int = 0
## BE: the director's undead the hero slew.
var undead_slain: int = 0
## BE: the damage the hero dealt to the hunt's boss.
var boss_damage: float = 0.0
## BE: the rounds closed with the boss engaged (WorldSession).
var boss_rounds: int = 0
## BE: the turns spent when the boss was first seen (-1: never).
var boss_seen_round: int = -1
## BE: the turns spent when the lair was marked on the map (-1: never).
var lair_found_round: int = -1
## BE: the gold that went into the purse (WorldSession.add_gold).
var gold_earned: int = 0

# BE: the run whose hooks install() registered on, and the boss whose hooks watch_boss() did.
var _hunt_run: RunSession
var _boss: Entity


## BE: notes a chest opened by the hero.
func record_chest() -> void:
	chests_opened += 1


## BE: notes a fountain drink.
func record_fountain() -> void:
	fountains_used += 1


## BE: notes the hero's use of [param def]: food when [param is_food], else a potion or scroll.
func record_use(def: ItemDef, is_food: bool) -> void:
	if def == null:
		return
	if is_food:
		food_used += 1
	else:
		potions_used += 1


## BE: adds a marker of [param kind] at [param round_index] turns with [param text].
func mark(round_index: int, kind: StringName, text: String) -> void:
	marks.append({"round": round_index, "kind": kind, "text": text})


## BE: registers the tracker's ENTITY_DIED observer on [param run]'s hooks (the hero's kills by rank, champions, the
## director's undead slain). Once; [method uninstall] removes it.
func install(run: RunSession) -> void:
	if run == null or run.hooks == null or _hunt_run != null:
		return
	_hunt_run = run
	run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_died, self)


## BE: follows the damage the hero deals to [param boss] (a DID_TAKE_DAMAGE observer on its own hooks).
func watch_boss(boss: Entity) -> void:
	if boss == null or boss.hooks == null or _boss != null:
		return
	_boss = boss
	boss.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _on_boss_hurt, self)


## BE: removes what [method install] and [method watch_boss] registered and drops the run.
func uninstall() -> void:
	if _hunt_run != null and _hunt_run.hooks != null:
		_hunt_run.hooks.remove_source(self)
	if _boss != null and _boss.hooks != null:
		_boss.hooks.remove_source(self)
	_hunt_run = null
	_boss = null


func _on_died(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.is_player or ctx.victim == null or not ctx.killed_by_player():
		return
	var victim := ctx.victim
	if victim.director_spawn:
		undead_slain += 1
	if victim.is_structure() or victim.boss_def != null or victim.brain == null:
		return
	kills_by_rank[victim.rank] = int(kills_by_rank.get(victim.rank, 0)) + 1
	if victim.is_champion():
		champions_slain.append(victim.display_name())


func _on_boss_hurt(ctx_object: Object) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.attacker == null or ctx.attacker.faction != Enums.Faction.PLAYER:
		return
	boss_damage += maxf(0.0, ctx.lost)
