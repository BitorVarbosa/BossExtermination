class_name AuraPassive
extends PassiveDef
## An aura (GDD §7.12 "AuraPassive", §12.3): at its host's start-of-turn tick, every [member every] rounds, each
## living combatant hostile to the host within Chebyshev [member radius] gets [member stacks] of [member condition],
## and those within [member damage_radius] take [member damage] of [member damage_element] as a damage-over-time
## request from the host (flat: a tick skips the host's damage factor, GDD §7.3; the level gap and resistances still
## apply). A TURN_STARTED observer, so an aura ticks only while its host takes its tick: inside the activity bubble
## (GDD §4.10), a structure being a turn taker that never acts (§12.3).
##
## The aura rule (GDD §7.11 rule 5): the stacks it applies mark the condition's instance fresh, so its holder's next
## decay is skipped and standing in the aura builds one stack a turn up to the cap (Grave Rot's Weakened ×1 builds
## to 5). ConditionsComponent spares a fresh instance only when its ConditionDef skips its first decay (Weakened
## does); see the bosses status file for the request covering the other conditions.
##
## [member skip_unprovoked] (GDD §9 "Ember Aura", §18.5): the aura leaves out non-hostile creatures that are not
## provoked (Passive, Timid, Skittish), so a hero's aura never provokes the Heartland's deer. Targets are visited in
## row-major order of their cells (occupancy order within a cell), so the order is deterministic and draw-free.
## Users: the Cursed Graveyards' Grave Rot (r2, Weakened ×1); outside M3a, Glacius's Cold Presence, the Frost
## Obelisks' Rime Field, the Anchor Eyes' Searing Gaze and the Ember Aura. The bosses module (B6) owns it.

## The Chebyshev radius of the condition (Grave Rot 2).
@export var radius: int = 2
## The condition applied (cond.weakened for Grave Rot); null = none.
@export var condition: ConditionDef
## Its stacks each tick (1).
@export var stacks: int = 1
## Rounds between two ticks (1 = every round).
@export var every: int = 1
## The flat damage of each tick (0 = none: Grave Rot).
@export var damage: float = 0.0
## The damage's element (null: element-less).
@export var damage_element: ElementDef
## The Chebyshev radius of the damage; -1 = [member radius].
@export var damage_radius: int = -1
## True: non-hostile creatures that are not provoked are left out (the Ember Aura).
@export var skip_unprovoked: bool = false


## Registers the TURN_STARTED observer on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.TURN_STARTED, HookRegistry.OBSERVE, _on_turn_started.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


## True when the aura ticks at the start of round [param round_index] (every round for [member every] 1, else rounds
## 0, every, 2 × every...).
func due(round_index: int) -> bool:
	return every <= 1 or round_index % every == 0


## The reach of the damage: [member damage_radius], or [member radius] when it is -1.
func damage_reach() -> int:
	return radius if damage_radius < 0 else damage_radius


## True when [param target] is one the aura of [param host] touches at all: alive, a combatant, hostile to the host
## and, with [member skip_unprovoked], hostile by disposition or provoked.
func touches(host: Entity, target: Entity) -> bool:
	if host == null or target == null or target == host or not target.is_combatant():
		return false
	if not host.is_hostile_to(target):
		return false
	if skip_unprovoked and target.disposition != Enums.Disposition.HOSTILE and not target.provoked:
		return false
	return true


## The targets of [param host]'s aura on [param map] within [param reach] (Chebyshev), in row-major cell order.
func targets_within(host: Entity, map: WorldMap, reach: int) -> Array[Entity]:
	var out: Array[Entity] = []
	if host == null or map == null or reach < 0:
		return out
	for y in range(host.cell.y - reach, host.cell.y + reach + 1):
		for x in range(host.cell.x - reach, host.cell.x + reach + 1):
			var c := Vector2i(x, y)
			if not map.in_bounds(c):
				continue
			for e: Entity in map.occupancy.at(c):
				if touches(host, e) and not out.has(e):
					out.append(e)
	return out


## Applies one tick of the aura of [param host] in [param run] (the observer calls it when it is due): the condition
## to every target within [member radius] (marked fresh: the aura rule), then the damage to every target within the
## damage reach. Returns the targets that got the condition.
func pulse(host: Entity, run: RunSession) -> Array[Entity]:
	var touched: Array[Entity] = []
	if run == null or host == null or not host.is_alive():
		return touched
	var map := run.current_floor
	if condition != null and stacks > 0:
		for target: Entity in targets_within(host, map, radius):
			if target.conditions == null:
				continue
			if target.conditions.apply(condition, stacks, host.id) > 0:
				var inst := target.conditions.find(condition)
				if inst != null:
					inst.fresh = true
				touched.append(target)
	if damage > 0.0 and run.damage != null:
		for target: Entity in targets_within(host, map, damage_reach()):
			var req := DamageRequest.make(host.id, target.id, damage, damage_element)
			req.is_dot = true
			req.source_passive = self
			run.damage.apply(req)
	return touched


## "Weakened ×1 each turn within 2 cells" (UI_DESIGN 28.4); the damage part when it deals some.
func line() -> String:
	var parts := PackedStringArray()
	if condition != null and stacks > 0:
		parts.append("%s ×%d each turn within %d %s" % [CombatText.def_name(condition), stacks, radius,
				"cell" if radius == 1 else "cells"])
	if damage > 0.0:
		var reach := damage_reach()
		var element_name := CombatText.def_name(damage_element) + " " if damage_element != null else ""
		parts.append("%s %sdamage each turn within %d %s" % [Num.fmt(damage), element_name, reach,
				"cell" if reach == 1 else "cells"])
	return "; ".join(parts)


# The observer: the context is the run; ticks when the round's tick falls due.
func _on_turn_started(ctx_object: Object, host: Entity) -> void:
	var run := ctx_object as RunSession
	if run == null:
		return
	var round_index := run.turns.round_index if run.turns != null else 0
	if not due(round_index):
		return
	pulse(host, run)
