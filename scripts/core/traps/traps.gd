class_name Traps
extends RefCounted
## The traps at play (DECISIONS FR9 to FR12; ARCHITECTURE §37.4): who sets one off when a creature's move ends on its
## cell ([method step_on]), what each kind does ([method fire]), what a sneaking party finds at the end of each round
## ([method spot]) and the enemy brain's question ([method avoids]). Nothing here draws a number: a floor's traps are
## drawn when it is built (TrapRoll), so firing and spotting are deterministic. Never instantiated.
##
## Who sets a trap off (FR10): every living creature whose move ends on its cell (a step, a swap, a blink, a teleport,
## a push or a pull: the callers are MoveAction, SwapAction and the moving skill effects), except a party member (the
## hero, a guild member, the pet) on a trap the party has found. An enemy that has not noticed the party never steps
## onto one (its brain's wander and flee treat trap cells as blocked, [method avoids]); one that has noticed walks its
## chase and sets off whatever lies there. A floor arrival (descending, the party's placement) is no step.
##
## Firing (FR11, FR12, UI_DESIGN 30.1), in this order: a POPUP over the victim with the trap's name (the warning colour,
## tag [constant FIRED_TAG]), the LOG "The Ogre steps on a blade trap.", the prop's DESPAWN (one use), then the effect
## and its own events. A blade's cut is a DamageRequest with no attacker (true damage: no crit, no Armour, no
## resistance, never dodged), so its kill is the hero's like every kill (DeathService pays the XP, the kill count, the
## bestiary and the contracts) and is not an attack (Hands Off holds: RunFeats.note_hit counts the hero's hits only).

## The kind tag of a trap's kind (kind.trap_<name>).
const KIND_TAG := &"trap"
## The POPUP style tag of a trap firing ([member VisualEvent.tag]): the trap's name over its victim.
const FIRED_TAG := &"trap"
## The POPUP style tag of a trap found: the "!" over its cell, in the sneak colour (UI_DESIGN 30.1).
const FOUND_TAG := &"trap_found"
## The popup over a found trap.
const FOUND_TEXT := "!"
## The trap popup's colour, UI_DESIGN 9.1 [code]warning[/code] (#F0943C).
const WARNING_COLOR := Color(0.9411765, 0.5803922, 0.23529412)
## The log line of an alarm trap (UI_DESIGN 30.1).
const ALARM_LINE := "An alarm rings out!"
## The log line of a teleport trap with nowhere to send its victim.
const STUCK_LINE := "The trap flickers, but nothing happens."
## How far from its paired cell a teleport trap may land its victim when that cell is taken (Chebyshev rings).
const LANDING_RINGS := 3


## True when [param e] is a trap's prop.
static func is_trap(e: Entity) -> bool:
	return e != null and e.trap != null


## True when an enemy [param brain] must not step onto [param c] (FR10): it has not noticed the party and a trap lies
## there, found or not (it knows its halls).
static func avoids(brain: EnemyBrain, dfloor: DungeonFloor, c: Vector2i) -> bool:
	return brain != null and not brain.noticed and dfloor != null and dfloor.traps.has_cell(c)


## True when [param e] is of the party: the hero, or a guild member or the pet of the run.
static func is_party(run: RunSession, e: Entity) -> bool:
	if run == null or e == null:
		return false
	if e == run.player:
		return true
	return run.party != null and run.party.is_member(e)


## [param mover] just moved onto its cell (FR10): the trap there fires on it, unless the mover is of the party and the
## party has found the trap. Nothing for a mover that is not a living creature on the current floor.
static func step_on(run: RunSession, mover: Entity) -> void:
	if run == null or mover == null or not mover.is_combatant():
		return
	var dfloor := run.current_floor
	if dfloor == null or dfloor.traps.is_empty() or not dfloor.occupancy.has(mover):
		return
	var trap := dfloor.traps.at(mover.cell)
	if trap == null or (trap.found and is_party(run, mover)):
		return
	fire(run, trap, mover)


## Sets [param trap] off on [param victim] (the class description's order): the popup and the line, the prop removed,
## then its kind's effect (FR11).
static func fire(run: RunSession, trap: Trap, victim: Entity) -> void:
	var dfloor := run.current_floor
	if dfloor == null or trap == null or trap.def == null or victim == null:
		return
	dfloor.traps.remove(trap)
	trap.fired = true
	var popup := VisualEvent.popup(victim.id, victim.cell, trap.trap_name(), WARNING_COLOR)
	popup.tag = FIRED_TAG
	# DECISIONS JU5: the replay's trap sound follows the trap's kind.
	popup.def_id = trap.def.id
	_emit(run, popup)
	var party := is_party(run, victim)
	var line := VisualEvent.log_line("%s %s on %s." % [CombatText.subject(victim, run),
			CombatText.verb(victim, run, "step", "steps"), a_name(trap.def)],
			VisualEvent.TONE_DANGER if party else VisualEvent.TONE_COMBAT)
	if not party:
		# Dropped from the log when the player does not see the victim during the batch, like an alert's line.
		line.entity_id = victim.id
	_emit(run, line)
	var prop := run.registry.get_entity(trap.entity_id) if run.registry != null else null
	if prop != null and run.factory != null:
		run.factory.despawn(prop)
	match trap.def.effect:
		TrapDef.Effect.BLADE:
			_cut(run, trap.def, victim)
		TrapDef.Effect.NET, TrapDef.Effect.DART:
			if victim.conditions != null and trap.def.condition != null and trap.def.stacks > 0:
				victim.conditions.apply(trap.def.condition, trap.def.stacks, 0)
		TrapDef.Effect.TELEPORT:
			_teleport(run, dfloor, trap, victim)
		TrapDef.Effect.ALARM:
			_alarm(run, dfloor, trap)


## At the end of a round (RunSession.update_fov, after the field of view; FR9): while the party sneaks, every hidden
## trap of [param dfloor] within TrapRules.spot_range (Chebyshev) of a party member and in its line of sight is found:
## it stops lurking (drawn and named from now on), a POPUP "!" over its cell (tag [constant FOUND_TAG], the sneak
## colour) and the LOG "You spot a blade trap." are recorded. Nothing without rules, in a bout or while walking.
static func spot(run: RunSession, dfloor: DungeonFloor) -> void:
	if dfloor == null or dfloor.traps.is_empty():
		return
	var rules := TrapRoll.rules_of(run)
	if rules == null or run.stealth == null or not run.stealth.sneaking:
		return
	var watchers: Array[Entity] = []
	if run.party != null:
		watchers = run.party.everyone()
	elif run.player != null and run.player.is_alive():
		watchers.append(run.player)
	for trap: Trap in dfloor.traps.hidden():
		for watcher: Entity in watchers:
			if not dfloor.occupancy.has(watcher) or Dir8.chebyshev(watcher.cell, trap.cell) > rules.spot_range:
				continue
			if LineOfSight.visible(dfloor, watcher.cell, trap.cell):
				find(run, dfloor, trap)
				break


## Marks [param trap] found (FR9) and records its "!" popup and its line; a no-op for a found one.
static func find(run: RunSession, dfloor: DungeonFloor, trap: Trap) -> void:
	if trap == null or trap.found:
		return
	trap.found = true
	var prop := run.registry.get_entity(trap.entity_id) if run != null and run.registry != null else null
	if prop != null:
		prop.lurking = false
		if dfloor.is_visible(trap.cell):
			prop.seen = true
	var popup := VisualEvent.popup(trap.entity_id, trap.cell, FOUND_TEXT, Stealth.SNEAK_COLOR)
	popup.tag = FOUND_TAG
	_emit(run, popup)
	_emit(run, VisualEvent.log_line("You spot %s." % a_name(trap.def), VisualEvent.TONE_INFO))


## The trap kind's name with its article, lower case: "a blade trap", "an alarm trap".
static func a_name(def: TrapDef) -> String:
	var text := (def.display_name if def != null and not def.display_name.is_empty() else "trap").to_lower()
	var article := "an" if "aeiou".contains(text.left(1)) else "a"
	return "%s %s" % [article, text]


# BLADE (FR11): a quarter of the victim's Max Health, rounded up, as true damage with no attacker.
static func _cut(run: RunSession, def: TrapDef, victim: Entity) -> void:
	if run.damage == null or victim.stats == null or victim.stats.hp == null:
		return
	var amount := ceilf(victim.stats.hp.maximum() * def.health_share)
	var element: ElementDef = run.game.element_physical if run.game != null else null
	var req := DamageRequest.make(0, victim.id, amount, element)
	req.true_damage = true
	req.source_trap = def
	run.damage.apply(req)


# TELEPORT (FR11): the victim to the paired cell, or the free cell nearest it; "vanishes" and "reappears".
static func _teleport(run: RunSession, dfloor: DungeonFloor, trap: Trap, victim: Entity) -> void:
	var to_cell := _landing(dfloor, trap.pair, victim)
	if to_cell == Trap.NO_CELL or not victim.is_alive():
		_emit(run, VisualEvent.log_line(STUCK_LINE, VisualEvent.TONE_INFO))
		return
	var from_cell := victim.cell
	var gone := VisualEvent.log_line("%s %s." % [CombatText.subject(victim, run),
			CombatText.verb(victim, run, "vanish", "vanishes")], VisualEvent.TONE_COMBAT)
	var back := VisualEvent.log_line("%s %s." % [CombatText.subject(victim, run),
			CombatText.verb(victim, run, "reappear", "reappears")], VisualEvent.TONE_COMBAT)
	if not is_party(run, victim):
		gone.entity_id = victim.id
		back.entity_id = victim.id
	dfloor.occupancy.move(victim, to_cell)
	_emit(run, VisualEvent.teleport(victim.id, from_cell, to_cell))
	_emit(run, gone)
	_emit(run, back)


# The cell a teleport lands [param victim] on: [param pair] when it is free and holds no trap, else the first such cell
# of the rings around it (Dir8.ALL8 order then row order, as FloorBuilder's stash), up to LANDING_RINGS; NO_CELL if
# none.
static func _landing(dfloor: DungeonFloor, pair: Vector2i, victim: Entity) -> Vector2i:
	if pair == Trap.NO_CELL:
		return Trap.NO_CELL
	if _lands(dfloor, pair, victim):
		return pair
	for r in range(1, LANDING_RINGS + 1):
		for d: Vector2i in Dir8.ALL8:
			if _lands(dfloor, pair + d * r, victim):
				return pair + d * r
		for y in range(pair.y - r, pair.y + r + 1):
			for x in range(pair.x - r, pair.x + r + 1):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(c, pair) == r and _lands(dfloor, c, victim):
					return c
	return Trap.NO_CELL


static func _lands(dfloor: DungeonFloor, c: Vector2i, victim: Entity) -> bool:
	return dfloor.is_free(c, victim) and not dfloor.traps.has_cell(c)


# ALARM (FR11): every living enemy of the floor within the noise of the trap (Chebyshev, through walls) that has not
# noticed the party notices it, its memory on the trap's cell (EnemyBrain.alert_to: its "!" and its line).
static func _alarm(run: RunSession, dfloor: DungeonFloor, trap: Trap) -> void:
	_emit(run, VisualEvent.log_line(ALARM_LINE, VisualEvent.TONE_DANGER))
	if run.registry == null:
		return
	for e: Entity in run.registry.live():
		if e.brain == null or not e.is_alive() or e.faction != Enums.Faction.MONSTER or not dfloor.occupancy.has(e):
			continue
		if e.brain.noticed or Dir8.chebyshev(e.cell, trap.cell) > trap.def.noise:
			continue
		e.brain.alert_to(trap.cell)


static func _emit(run: RunSession, ev: VisualEvent) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(ev)
