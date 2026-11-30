class_name RunInvariants
extends RefCounted
## The invariants a run of the core must keep whenever the presentation can look at it (M10 run, review and
## integration; ARCHITECTURE §5, §6, §7; DECISIONS T6, G1, G13, G17, G21, G22, G24; UI_DESIGN 8.5). The golden soak
## and the core integration test check them after every round and every free command. Each check appends readable
## problems to a list instead of failing at once, so one broken round reports everything wrong with it, and the
## caller caps how many it prints. Pure: reading the run never changes it. Never instantiated.

## The message-log tones a LOG event may carry (VisualEvent.TONE_*, UI_DESIGN 8.5 rule 7).
const TONES: Array[StringName] = [&"combat", &"loot", &"info", &"danger", &"progress"]
## Float slack of the pool checks.
const EPSILON := 0.0001


## Appends to [param problems] every broken state invariant of [param run], each prefixed with [param where]:
## - the player stands on walkable terrain of its floor; every entity on the floor is registered, not removed, on
##   walkable terrain and listed on its own cell; every live entity stands on the current floor; ids ascend in
##   registration order;
## - no cell holds two blockers (G17); a pile never lies on the stairs or the exit door and a cell holds one pile
##   (G22); pile and bag stacks hold 1..max items (bag) or at least 1 (pile) of a real item, with unique bag uids;
## - living combatants have 0 < HP <= max and 0 <= mana <= max; corpses have no HP left;
## - the scheduler holds exactly the floor's living turn takers;
## - an open stash has its chest within reach (G24); the profile's level, XP and points are coherent; the phase
##   matches the run's end; the tracker counts the rounds; the field of view lies inside the explored memory and holds
##   the player's cell; no cast scope is left open.
static func check_state(run: RunSession, problems: PackedStringArray, where: String) -> void:
	var hero := run.player
	var dfloor := run.current_floor
	if hero == null or dfloor == null or run.registry == null:
		problems.append("%s: the run has no player, floor or registry" % where)
		return
	if not dfloor.occupancy.has(hero):
		problems.append("%s: the hero is not on its floor" % where)
	if not dfloor.is_walkable(hero.cell):
		problems.append("%s: the hero stands in a wall at %s" % [where, hero.cell])
	_check_occupancy(run, dfloor, problems, where)
	_check_piles(dfloor, problems, where)
	_check_pools(run, problems, where)
	_check_scheduler(run, dfloor, problems, where)
	_check_items(run, problems, where)
	_check_progress(run, problems, where)
	if run.stash_open and (run.ended or not hero.is_alive()
			or dfloor.find_near(hero.cell, Enums.InteractKind.STASH) == null):
		problems.append("%s: the stash is open away from its chest (G24)" % where)
	var expected_phase := Enums.TurnPhase.ENDED if run.ended else Enums.TurnPhase.AWAITING_PLAYER
	if run.turns.phase != expected_phase:
		problems.append("%s: the turn phase is %d, expected %d" % [where, run.turns.phase, expected_phase])
	if run.tracker.rounds != run.turns.round_index:
		problems.append("%s: the tracker counts %d rounds, the turn system %d" % [where, run.tracker.rounds,
			run.turns.round_index])
	if not dfloor.is_visible(hero.cell):
		problems.append("%s: the hero does not see its own cell" % where)
	for i in mini(dfloor.visible.size(), dfloor.explored.size()):
		if dfloor.visible[i] != 0 and dfloor.explored[i] == 0:
			problems.append("%s: cell %s is visible but not explored" % [where, dfloor.cell_at(i)])
			break
	if run.recorder.cast_depth() != 0:
		problems.append("%s: %d cast scope(s) left open" % [where, run.recorder.cast_depth()])


## Appends to [param problems] every broken invariant of the round [param batch] that [param run] just resolved
## (call it right after round_resolved): it ends on the run's floor; the hero acts first, every other actor at most
## once, the turn bounds ascend, and the hero's start-of-turn tick comes last while it lives (G1, ARCHITECTURE §16);
## the floor-change mark agrees with its flag; every event names known entities (EntityRegistry.find_any, T6), HP and
## MANA only entities with stats, a DESPAWN a removed entity and a DEATH one no longer alive; numbers are finite and
## positive; POPUP and LOG texts are not empty and LOG lines follow UI_DESIGN 8.5 (a known tone, a capital first,
## a final ".", "!" or ")", and no id, placeholder or format residue).
static func check_batch(run: RunSession, batch: VisualBatch, problems: PackedStringArray, where: String) -> void:
	if batch == null:
		problems.append("%s: no batch" % where)
		return
	var hero := run.player
	if batch.floor_index != run.floor_index:
		problems.append("%s: the batch ends on floor %d, the run on %d" % [where, batch.floor_index, run.floor_index])
	if batch.turn_count() == 0 or batch.turn_actors[0] != hero.id:
		problems.append("%s: the hero's turn is not first: %s" % [where, batch.turn_actors])
	for t in range(1, batch.turn_count()):
		if batch.turn_bounds[t] < batch.turn_bounds[t - 1]:
			problems.append("%s: the turn bounds descend: %s" % [where, batch.turn_bounds])
			break
	if hero.is_alive() and (batch.turn_count() < 2 or batch.turn_actors[batch.turn_count() - 1] != hero.id):
		problems.append("%s: the hero's start-of-turn tick is not last: %s" % [where, batch.turn_actors])
	var turns_of: Dictionary[int, int] = {}
	for actor_id: int in batch.turn_actors:
		turns_of[actor_id] = turns_of.get(actor_id, 0) + 1
	for actor_id: int in turns_of:
		var limit := 2 if actor_id == hero.id else 1
		if turns_of[actor_id] > limit:
			problems.append("%s: #%d took %d turns in one round" % [where, actor_id, turns_of[actor_id]])
	if batch.floor_changed != (batch.floor_change_at >= 0):
		problems.append("%s: floor_changed %s but floor_change_at %d" % [where, batch.floor_changed,
			batch.floor_change_at])
	for ev: VisualEvent in batch.flattened():
		_check_event(run, ev, problems, where)


## [param text] with "!" when it breaks a log line rule of UI_DESIGN 8.5 (rule 1: sentence case and a final mark;
## rule 2: no ids; no unfilled placeholder or format residue), else "".
static func log_line_problem(text: String) -> String:
	if text.is_empty():
		return "an empty log line"
	if text.left(1) != text.left(1).to_upper():
		return "a log line that does not start with a capital: '%s'" % text
	if not (text.ends_with(".") or text.ends_with("!") or text.ends_with(")")):
		return "a log line without a final full stop: '%s'" % text
	for residue: String in ["#", "{", "}", "%s", "%d", "  ", "<null>", "Object#"]:
		if text.contains(residue):
			return "a log line with '%s': '%s'" % [residue, text]
	return ""


static func _check_occupancy(run: RunSession, dfloor: DungeonFloor, problems: PackedStringArray, where: String) -> void:
	var blockers: Dictionary[Vector2i, int] = {}
	for e: Entity in dfloor.occupancy.entities():
		if e.life == Enums.LifeState.REMOVED:
			problems.append("%s: the removed #%d still stands on the floor" % [where, e.id])
			continue
		if run.registry.get_entity(e.id) != e:
			problems.append("%s: #%d %s stands on the floor unregistered" % [where, e.id, e.display_name()])
		if not dfloor.occupancy.at(e.cell).has(e):
			problems.append("%s: #%d is not listed on its own cell %s" % [where, e.id, e.cell])
		# DECISIONS CH6: an unopened champion door stands in its wall until it opens.
		var sealed_door := e.champion != null and e.champion.door_id == e.id and not e.champion.opened
		if not dfloor.is_walkable(e.cell) and not sealed_door:
			problems.append("%s: #%d %s stands in a wall at %s" % [where, e.id, e.display_name(), e.cell])
		if e.blocks_cell():
			blockers[e.cell] = blockers.get(e.cell, 0) + 1
	for c: Vector2i in blockers:
		if blockers[c] > 1:
			problems.append("%s: %d blockers share %s (G17)" % [where, blockers[c], c])
	var last_id := 0
	for e: Entity in run.registry.live():
		if not dfloor.occupancy.has(e):
			problems.append("%s: the live #%d %s is not on the current floor" % [where, e.id, e.display_name()])
		if e.id <= last_id:
			problems.append("%s: ids do not ascend in registration order (#%d after #%d)" % [where, e.id, last_id])
		last_id = e.id


static func _check_piles(dfloor: DungeonFloor, problems: PackedStringArray, where: String) -> void:
	var piles: Dictionary[Vector2i, int] = {}
	for e: Entity in dfloor.occupancy.entities():
		if not e.is_pile():
			continue
		piles[e.cell] = piles.get(e.cell, 0) + 1
		if dfloor.occupancy.feature_at(e.cell) != null:
			problems.append("%s: a pile hides under a feature at %s (G22)" % [where, e.cell])
		for stack: ItemStack in e.pile:
			if stack == null or stack.def == null or stack.count < 1:
				problems.append("%s: the pile #%d holds an empty stack" % [where, e.id])
	for c: Vector2i in piles:
		if piles[c] > 1:
			problems.append("%s: %d piles share %s" % [where, piles[c], c])


static func _check_pools(run: RunSession, problems: PackedStringArray, where: String) -> void:
	for e: Entity in run.registry.live():
		if e.stats == null:
			continue
		var hp := e.stats.hp
		var mana := e.stats.mana
		if is_nan(hp.current) or is_nan(mana.current):
			problems.append("%s: #%d has a NaN pool" % [where, e.id])
			continue
		if e.is_alive():
			if hp.current <= 0.0 or hp.current > hp.maximum() + EPSILON:
				problems.append("%s: the living #%d %s has HP %.3f of %.3f" % [where, e.id, e.display_name(), hp.current,
					hp.maximum()])
			if mana.current < 0.0 or mana.current > mana.maximum() + EPSILON:
				problems.append("%s: #%d %s has mana %.3f of %.3f" % [where, e.id, e.display_name(), mana.current,
					mana.maximum()])
		elif e.is_corpse() and hp.current > EPSILON:
			problems.append("%s: the corpse #%d %s has HP %.3f" % [where, e.id, e.display_name(), hp.current])


static func _check_scheduler(run: RunSession, dfloor: DungeonFloor, problems: PackedStringArray,
		where: String) -> void:
	var takers := 0
	for e: Entity in run.registry.live():
		if e.brain == null or not e.is_alive():
			continue
		takers += 1
		if not run.turns.scheduler.has(e):
			problems.append("%s: the living #%d %s is not a turn taker" % [where, e.id, e.display_name()])
		if not dfloor.occupancy.has(e):
			problems.append("%s: the turn taker #%d is off the floor" % [where, e.id])
	if run.turns.scheduler.count() != takers:
		problems.append("%s: the scheduler holds %d takers for %d living brains" % [where, run.turns.scheduler.count(),
			takers])


static func _check_items(run: RunSession, problems: PackedStringArray, where: String) -> void:
	var hero := run.player
	if hero.inventory == null or hero.equipment == null:
		problems.append("%s: the hero lost its bag or equipment" % where)
		return
	var uids: Dictionary[int, bool] = {}
	for stack: ItemStack in hero.inventory.stacks():
		if stack.def == null or stack.count < 1 or stack.count > stack.def.max_stack():
			problems.append("%s: a bag stack holds %d of %s" % [where, stack.count, stack.def])
		if uids.has(stack.uid):
			problems.append("%s: two bag stacks share the uid %d" % [where, stack.uid])
		uids[stack.uid] = true
	if hero.inventory.slots.size() != hero.inventory.capacity:
		problems.append("%s: the bag has %d slots for a capacity of %d" % [where, hero.inventory.slots.size(),
			hero.inventory.capacity])
	if run.stash != null:
		for stack: ItemStack in run.stash.stacks():
			if stack.def == null or stack.count < 1 or stack.count > stack.def.max_stack():
				problems.append("%s: a stash stack holds %d of %s" % [where, stack.count, stack.def])
	for slot: int in hero.equipment.equipped_slots():
		if hero.equipment.item_in(slot) == null:
			problems.append("%s: the equipped slot %d holds nothing" % [where, slot])


static func _check_progress(run: RunSession, problems: PackedStringArray, where: String) -> void:
	var profile := run.profile
	if profile.level < 1 or profile.xp < 0 or profile.skill_points < 0:
		problems.append("%s: level %d, xp %d, points %d" % [where, profile.level, profile.xp, profile.skill_points])
	if profile.strength < 0 or profile.dexterity < 0 or profile.intellect < 0:
		problems.append("%s: negative attributes" % where)
	if run.experience == null:
		return
	if run.experience.is_max_level():
		if profile.xp != 0:
			problems.append("%s: %d XP kept at the level cap" % [where, profile.xp])
	elif profile.xp >= run.experience.xp_for_next():
		problems.append("%s: %d XP should have reached level %d" % [where, profile.xp, profile.level + 1])


static func _check_event(run: RunSession, ev: VisualEvent, problems: PackedStringArray, where: String) -> void:
	var subject: Entity = run.registry.find_any(ev.entity_id) if ev.entity_id != 0 else null
	if ev.entity_id != 0 and subject == null:
		problems.append("%s: %s names an unknown entity" % [where, ev])
		return
	if ev.target_id != 0 and run.registry.find_any(ev.target_id) == null:
		problems.append("%s: %s names an unknown second entity #%d" % [where, ev, ev.target_id])
	match ev.kind:
		Enums.VisualKind.HP, Enums.VisualKind.MANA:
			if subject == null or subject.template == null or subject.template.stat_block == null:
				problems.append("%s: %s on an entity without stats" % [where, ev])
			elif is_nan(ev.amount) or ev.amount < 0.0 or ev.amount > float(ev.int_value) + 0.5 + EPSILON:
				problems.append("%s: %s shows %s of %d" % [where, ev, ev.amount, ev.int_value])
		Enums.VisualKind.NUMBER:
			if is_nan(ev.amount) or ev.amount <= 0.0:
				problems.append("%s: %s shows %s" % [where, ev, ev.amount])
		Enums.VisualKind.DESPAWN:
			if subject == null or subject.life != Enums.LifeState.REMOVED:
				problems.append("%s: %s but the entity is still there" % [where, ev])
		Enums.VisualKind.DEATH:
			if subject == null or subject.is_alive():
				problems.append("%s: %s but the entity lives" % [where, ev])
		Enums.VisualKind.POPUP:
			if ev.text.is_empty():
				problems.append("%s: an empty popup on #%d" % [where, ev.entity_id])
		Enums.VisualKind.LOG:
			if not TONES.has(ev.tag):
				problems.append("%s: the log line '%s' has the tone '%s'" % [where, ev.text, ev.tag])
			var lint := log_line_problem(ev.text)
			if not lint.is_empty():
				problems.append("%s: %s" % [where, lint])
