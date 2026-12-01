class_name DeathService
extends RefCounted
## What happens when damage takes a combatant to 0 HP (ARCHITECTURE §7.3): a DEATH visual; its conditions (auras
## detached), passives and hooks cleared; its turn unregistered; XP and the drop pile unless it is a summon
## (DECISIONS G28) or the player; then a corpse (its kind leaves_corpse) or EntityFactory.despawn. A player death ends
## the run after the round (§6.1 step 9). Explicit calls replace Unity's EntityKilled event (turns_run §2.21).
##
## Order of what it records, so the replay reads naturally: DEATH, the condition DETACH events, the log line ("The
## Goblin dies. (+5 XP)", the XP that actually counts), the XP popup, the level-up events of that XP, then the drop
## pile's SPAWN. Every non-summon death of another entity pays its XP whatever killed it (README B12, kept) and counts
## as a kill in RunTracker. The player's death records its cause (RunTracker.record_death) and leaves the player not
## alive, which is what the turn system checks to stop the round and end the run (§6.1 steps 6 and 9); this service
## never ends the run itself. Drops go through ItemPiles.drop, the one rule of every drop (DECISIONS G22): on the
## victim's cell unless the stairs or the exit door stand there, merged with a pile already lying there (that pile is
## replaced, DESPAWN then SPAWN, so its view shows the new contents).
##
## BE phase A3 removed the guild members' and the pet's falls and their kill counts.
##
## BE phase B0 (GDD §7.13, §18.4): each death builds a DeathContext and dispatches it on the run's hooks
## (RunSession.hooks): ENTITY_DYING before the rewards (MODIFY handlers set the XP, whether the death pays and whether
## DD's drop lands), ENTITY_DIED after them (drops, quest credit, the boss win), then DID_KILL on the killer's own
## hooks; the body leaves last. A handler's RunEnd request (the boss win) is kept for the turn system:
## [method requested_end]. With no handler (DD's run) every death resolves exactly as before.

var _run: RunSession
# BE phase B0: the first run ending a death handler requested (an Enums.RunEnd value), NONE until then.
var _requested_end: int = Enums.RunEnd.NONE


## Proposed: creates the death handling of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Handles the lethal [param req] on [param victim]; idempotent (a victim that is no longer alive is ignored).
func on_lethal(victim: Entity, req: DamageRequest) -> void:
	if victim == null or not victim.is_alive():
		return
	var is_player := CombatText.is_player(victim, _run)
	# The player always stays as a corpse, whatever its kind says: a vanished player would leave the floor and the
	# registry in the middle of the round that the turn system still resolves (integration review, 2026-10-25).
	var leaves_corpse := is_player or (victim.kind != null and victim.kind.leaves_corpse)
	var ctx := _context(victim, req, is_player)
	_emit(_death(victim, leaves_corpse))
	if victim.conditions != null:
		victim.conditions.clear(true)
	if victim.passives != null:
		victim.passives.clear()
	if victim.hooks != null:
		victim.hooks.clear()
	if _run != null and _run.turns != null and _run.turns.scheduler != null:
		_run.turns.scheduler.remove(victim)
	_price(ctx)
	_dispatch(HookRegistry.ENTITY_DYING, ctx)
	if is_player:
		var cause := ctx.cause_text
		if _run != null and _run.tracker != null:
			_run.tracker.record_death(cause)
		_emit(VisualEvent.log_line(CombatText.death_line(cause, _floor_number()), VisualEvent.TONE_DANGER))
	elif not ctx.pays_reward:
		_emit(VisualEvent.log_line(CombatText.crumble_line(victim, _run), VisualEvent.TONE_COMBAT))
	else:
		_reward(victim, ctx)
	_dispatch(HookRegistry.ENTITY_DIED, ctx)
	if ctx.run_end != Enums.RunEnd.NONE and _requested_end == Enums.RunEnd.NONE:
		_requested_end = ctx.run_end
	if ctx.killer != null and ctx.killer != victim and ctx.killer.is_alive() and ctx.killer.hooks != null:
		ctx.killer.hooks.dispatch(HookRegistry.DID_KILL, ctx)
	if leaves_corpse:
		victim.life = Enums.LifeState.CORPSE
	else:
		_vanish(victim)


## BE phase B0: the run ending a death handler requested (an Enums.RunEnd value: BOSS_SLAIN when the hunt's boss
## died), or NONE. The turn system (B7) reads it to end the round; [method clear_requested_end] resets it.
func requested_end() -> int:
	return _requested_end


## BE phase B0: forgets the requested run ending (a new run, tests).
func clear_requested_end() -> void:
	_requested_end = Enums.RunEnd.NONE


# BE phase B0: the DeathContext of [param victim]'s death by [param req]: its killer (the request's attacker, alive or
# a corpse) and DD's defaults for what it pays (the hero and a summon pay nothing).
func _context(victim: Entity, req: DamageRequest, is_player: bool) -> DeathContext:
	var ctx := DeathContext.new()
	ctx.run = _run
	ctx.victim = victim
	ctx.request = req
	ctx.is_player = is_player
	if req != null and req.attacker_id != 0 and _run != null and _run.registry != null:
		ctx.killer = _run.registry.get_entity(req.attacker_id)
	if is_player:
		ctx.pays_reward = false
		ctx.dd_drop = false
		ctx.quest_credit = false
	else:
		ctx.pays_reward = not victim.is_summon
		ctx.quest_credit = not victim.is_summon
	return ctx


# BE phase B0: the hero's cause of death, or the victim's kill XP, read where DD read them (after the victim's
# conditions, passives and hooks were cleared). DECISIONS CH8: a champion gives its kind's XP ×3.
func _price(ctx: DeathContext) -> void:
	if ctx.is_player:
		ctx.cause_text = CombatText.cause_of_death(ctx.request, _run)
	else:
		ctx.xp = Champions.xp_of(_run, ctx.victim)


# BE phase B0: dispatches [param kind] with [param ctx] on the run's hooks (none in DD's run: a no-op).
func _dispatch(kind: StringName, ctx: DeathContext) -> void:
	if _run != null and _run.hooks != null:
		_run.hooks.dispatch(kind, ctx)


# XP (logged with the kill, then granted, so its level-ups follow the kill line), the kill count and the drop pile.
# The line and the popup show the XP that counts (Experience.added_for): at the level cap the rest is dropped.
# BE phase B0: the XP is the DeathContext's (DD's Champions.xp_of unless an ENTITY_DYING handler changed it), and DD's
# drop lands only while the context's dd_drop holds.
func _reward(victim: Entity, ctx: DeathContext) -> void:
	var base_xp := ctx.xp
	var experience: Experience = _run.experience if _run != null else null
	var xp := experience.added_for(base_xp) if experience != null else 0
	_emit(VisualEvent.log_line(CombatText.kill_line(victim, xp, _run), VisualEvent.TONE_COMBAT))
	if xp > 0:
		var popup := VisualEvent.popup(victim.id, victim.cell, "+%d XP" % xp, CombatText.COLOR_XP)
		popup.tag = CombatText.POPUP_XP
		_emit(popup)
	if _run != null and _run.tracker != null:
		_run.tracker.record_kill(victim)
	if experience != null:
		experience.grant(base_xp)
	if ctx.dd_drop:
		_drop_loot(victim)
	# DECISIONS CH13: a champion's hoard drops after its kind's own drop.
	Champions.on_slain(_run, victim)
	# Milestone 22 step 3 (DECISIONS LV15): and a boss's, the same way.
	Bosses.on_slain(_run, victim)


# The template's drop (Gold for the bestiary) through ItemPiles.drop: one landing and merge rule for every drop.
func _drop_loot(victim: Entity) -> void:
	var template := victim.template
	if template == null or template.drop_item == null or template.drop_count <= 0 or _run == null:
		return
	if _run.current_floor == null or _run.factory == null:
		push_warning("DeathService: no floor or factory; the drop of %s is lost" % victim.display_name())
		return
	# DECISIONS LV5: a leveled victim drops gold by its level and rank (MonsterLevels.gold_of).
	var count := MonsterLevels.gold_of(_run, victim)
	if count <= 0:
		return
	var stacks: Array[ItemStack] = [ItemStack.new(template.drop_item, count)]
	ItemPiles.drop(_run, victim.cell, stacks)


## Proposed: where items dropped at [param origin] land: ItemPiles.landing_cell, the one rule of every drop
## (DECISIONS G22; the dying entity never blocks its own cell, so [param _ignore] is not needed and kept only for
## compatibility).
static func drop_cell(dfloor: WorldMap, origin: Vector2i, _ignore: Entity = null) -> Vector2i:
	return ItemPiles.landing_cell(dfloor, origin)


# The vanish path: the one removal routine. DEATH (corpse 0) already tells the view to fade out and free itself,
# so the DESPAWN event is skipped.
func _vanish(victim: Entity) -> void:
	if _run != null and _run.factory != null:
		_run.factory.despawn(victim, true)
	if victim.life == Enums.LifeState.REMOVED:
		return
	# No working factory (a headless fixture): the same removal by hand, without the event.
	victim.life = Enums.LifeState.REMOVED
	if _run != null and _run.current_floor != null:
		_run.current_floor.occupancy.remove(victim)
	if _run != null and _run.registry != null:
		_run.registry.remove(victim)


## Proposed: drops the run (the service and the run reference each other; RunSession.dispose() calls it).
func dispose() -> void:
	_run = null


# The death line's floor: DD's floor number on a bare arena run, 0 (none) on a hunt's island (gate D).
func _floor_number() -> int:
	if _run is WorldSession:
		return 0
	return _run.floor_index + 1 if _run != null else 1


func _emit(ev: VisualEvent) -> void:
	if _run != null and _run.recorder != null:
		_run.recorder.emit(ev)


# The DEATH of [param victim] (a corpse when [param corpse]), with its body family for the replay's death sound
# (DECISIONS JU5).
static func _death(victim: Entity, corpse: bool) -> VisualEvent:
	var ev := VisualEvent.death(victim.id, corpse)
	ev.body = VisualFacts.body_of(victim)
	# Milestone 22 step 3 (DECISIONS LV15): a boss's death plays its own cue (VisualEvent.boss).
	ev.boss = victim.is_boss()
	return ev
