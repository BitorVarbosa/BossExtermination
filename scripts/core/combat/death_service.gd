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
## A guild member of the run (DECISIONS GU28) never dies like an enemy: it falls (a normal profile) or dies for good
## (ironman), with no rewards; a kill by a member is counted for it (Party.note_kill) and pays as the hero's does.

var _run: RunSession


## Proposed: creates the death handling of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Handles the lethal [param req] on [param victim]; idempotent (a victim that is no longer alive is ignored).
func on_lethal(victim: Entity, req: DamageRequest) -> void:
	if victim == null or not victim.is_alive():
		return
	if _run != null and _run.party != null and _run.party.is_member(victim):
		_member_down(victim)
		return
	var is_player := CombatText.is_player(victim, _run)
	# The player always stays as a corpse, whatever its kind says: a vanished player would leave the floor and the
	# registry in the middle of the round that the turn system still resolves (integration review, 2026-10-25).
	var leaves_corpse := is_player or (victim.kind != null and victim.kind.leaves_corpse)
	_emit(_death(victim, leaves_corpse))
	if victim.conditions != null:
		victim.conditions.clear(true)
	if victim.passives != null:
		victim.passives.clear()
	if victim.hooks != null:
		victim.hooks.clear()
	if _run != null and _run.turns != null and _run.turns.scheduler != null:
		_run.turns.scheduler.remove(victim)
	if is_player:
		var cause := CombatText.cause_of_death(req, _run)
		if _run != null and _run.tracker != null:
			_run.tracker.record_death(cause)
		_emit(VisualEvent.log_line(CombatText.death_line(cause, _floor_number()), VisualEvent.TONE_DANGER))
	elif victim.is_summon:
		_emit(VisualEvent.log_line(CombatText.crumble_line(victim, _run), VisualEvent.TONE_COMBAT))
	else:
		if _run != null and _run.party != null and req != null and _run.registry != null:
			_run.party.note_kill(_run.registry.find_any(req.attacker_id))
		_reward(victim)
	if leaves_corpse:
		victim.life = Enums.LifeState.CORPSE
	else:
		_vanish(victim)
	if not is_player and not victim.is_summon:
		_note_feats(victim, req)


# A guild member at 0 HP (DECISIONS GU28; ARCHITECTURE §20.6), no rewards either way. On a normal profile it falls:
# its gear is written to its record (Party.on_member_down), DEATH without a corpse, "Brannoc falls and is carried
# out.", and it leaves the floor. On an ironman profile it dies for good: DEATH with a corpse, "Brannoc dies.", its
# equipment and belt drop as one pile on its cell (ItemPiles.drop), so the hero can still carry them out. The run's pet
# (DECISIONS PE10) "runs home, hurt." or dies with nothing to drop.
func _member_down(victim: Entity) -> void:
	var died := _run.party.on_member_down(victim)
	_emit(_death(victim, died))
	if victim.conditions != null:
		victim.conditions.clear(true)
	if victim.passives != null:
		victim.passives.clear()
	if victim.hooks != null:
		victim.hooks.clear()
	var who := victim.display_name()
	# DECISIONS PE10: the pet runs home hurt (no gear to write), or dies and drops nothing.
	var is_pet := _run.party.is_pet(victim)
	if not died:
		_emit(VisualEvent.log_line(("%s runs home, hurt." if is_pet else "%s falls and is carried out.") % who,
				VisualEvent.TONE_DANGER))
		_run.note_unclean()
		_vanish(victim)
		return
	_emit(VisualEvent.log_line("%s dies." % who, VisualEvent.TONE_DANGER))
	_run.note_unclean()
	var stacks: Array[ItemStack] = []
	if victim.equipment != null:
		for item: ItemDef in victim.equipment.clear():
			stacks.append(ItemStack.new(item, 1))
	if victim.inventory != null:
		for stack: ItemStack in victim.inventory.stacks():
			stacks.append(ItemStack.new(stack.def, stack.count))
		victim.inventory.clear()
	victim.life = Enums.LifeState.CORPSE
	if not stacks.is_empty() and _run.current_floor != null and _run.factory != null:
		ItemPiles.drop(_run, victim.cell, stacks, true)


# DECISIONS AC4, AC12 to AC14: a kill's feats (Storm, a KILL feat, the floor's clearing for Hands Off), checked once the
# victim is down, their lines after the kill's.
func _note_feats(victim: Entity, req: DamageRequest) -> void:
	if _run == null or _run.feats == null or not _run.feats.is_active():
		return
	var killer: Entity = null
	if req != null and _run.registry != null:
		killer = _run.registry.find_any(req.attacker_id)
	_run.log_feats(_run.feats.note_kill(_run, victim, killer))


# XP (logged with the kill, then granted, so its level-ups follow the kill line), the kill count, the bestiary's count
# (its page's line after the kill line, DECISIONS BC5) and the drop pile.
# The line and the popup show the XP that counts (Experience.added_for): at the level cap the rest is dropped.
func _reward(victim: Entity) -> void:
	# DECISIONS CH8: a champion gives its kind's XP ×3.
	var base_xp := Champions.xp_of(_run, victim)
	var experience: Experience = _run.experience if _run != null else null
	var xp := experience.added_for(base_xp) if experience != null else 0
	_emit(VisualEvent.log_line(CombatText.kill_line(victim, xp, _run), VisualEvent.TONE_COMBAT))
	if xp > 0:
		var popup := VisualEvent.popup(victim.id, victim.cell, "+%d XP" % xp, CombatText.COLOR_XP)
		popup.tag = CombatText.POPUP_XP
		_emit(popup)
	if _run != null and _run.tracker != null:
		_run.tracker.record_kill(victim)
	if _run != null and _run.codex != null:
		var page := _run.codex.note_kill(victim)
		if not page.is_empty():
			_emit(VisualEvent.log_line(page, VisualEvent.TONE_LOOT))
	if experience != null:
		experience.grant(base_xp)
	_drop_loot(victim)
	# DECISIONS CH13: a champion's hoard drops after its kind's own drop.
	Champions.on_slain(_run, victim)
	# Milestone 22 step 3 (DECISIONS LV15): and a boss's, the same way.
	Bosses.on_slain(_run, victim)


# The template's drop (Gold for the bestiary) through ItemPiles.drop: one landing and merge rule for every drop. A
# bout drops nothing (DECISIONS CO7: the arena pays its purse instead).
func _drop_loot(victim: Entity) -> void:
	var template := victim.template
	if template == null or template.drop_item == null or template.drop_count <= 0 or _run == null:
		return
	if _run.is_bout():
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
static func drop_cell(dfloor: DungeonFloor, origin: Vector2i, _ignore: Entity = null) -> Vector2i:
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


func _floor_number() -> int:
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
