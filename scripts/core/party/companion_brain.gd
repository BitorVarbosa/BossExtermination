class_name CompanionBrain
extends RefCounted
## A guild member's decision maker (DECISIONS GU21, GU25; ARCHITECTURE §20.6), the counterpart of EnemyBrain: one
## priority list per decision, read-only state for the archetype's CompanionBehavior and every primitive it combines.
## The AI draws no randomness and breaks ties by entity id (registry order), so a run replays exactly (GU31).
##
## The priority list of [method decide]:
## 1. Survive, under any order: at or below the belt threshold drink a healing item from the belt; at or below the
##    retreat threshold with none, step away from the adjacent enemies toward the hero or a Guardian; cornered, fight
##    back.
## 2. Obey the order: Regroup paths back to the hero ignoring enemies (fighting only when blocked) and becomes Follow
##    once adjacent; Hold never leaves its cell (it walks back to it after a swap) and attacks only what it reaches from
##    there; Attack fights its target (the previous order returns when it dies or stays lost for 10 decisions). Follow
##    goes on with the list.
## 3. Support: the behaviour's (a Guardian's Challenge and Guard).
## 4. Fight, among the enemies the stance allows (Defensive, phase 1: within 2 cells of a party member, or that hit one
##    in the last 2 rounds) and the leash (never more than GuildConfig.leash cells from the hero): an enemy hitting the
##    hero first, else the behaviour's pick, else the nearest. Ranged members keep 3 to 5 cells away and step back from
##    an adjacent enemy; casters keep their mana reserve.
## 5. Position: within GuildConfig.follow_radius cells of the hero, off the stairs, the exit, piles and the cell ahead
##    of the hero's last step.
## 6. Wait.
##
## Stealth (DECISIONS ST11): while the party sneaks it holds its fire at every enemy that has not noticed the party,
## but its Attack order's target ([method holds_fire_at]), in every step but Survive; TurnSystem turns its step right
## after its own step into a wait (ST10).
##
## Party awareness: an enemy any party member sees (within the rules' sight radius and in line of sight) is known to
## every member ([method known_enemies]). Movement steps through another member by swapping with it (SwapAction) only
## when their paths cross (the swap brings that member closer to the hero); never through the hero, whom the hero alone
## swaps with.

## Proposed: the nearest a ranged member wants an enemy (GU25's 3 to 5 cells).
const RANGE_MIN := 3
## Proposed: the farthest a ranged member stands from its target.
const RANGE_MAX := 5
## Proposed: the expansion limit of the member-aware path search (EnemyBrain's).
const PATH_MAX_EXPLORED := 512
## Proposed: no cell.
const NO_CELL := Vector2i(-1, -1)
## Proposed (GU21's phase-3 note): Scout never heads for a cell farther than this from the hero, by path.
const SCOUT_REACH := 12

## The member entity this brain drives.
var self_entity: Entity
## The run.
var run: RunSession
## The hero, refreshed at the start of [method decide].
var hero: Entity
## The member's working-copy record, refreshed at the start of [method decide].
var record: CompanionRecord
## The member's archetype, refreshed at the start of [method decide].
var archetype: CompanionArchetypeDef
## The order of this decision (Enums.CompanionOrder).
var order: int = Enums.CompanionOrder.FOLLOW
## The floor of this decision.
var current_floor: DungeonFloor

var _known: Array[Entity] = []
var _fallback_rules: GameRules


## Proposed: the brain of [param host] in [param session].
func _init(host: Entity = null, session: RunSession = null) -> void:
	self_entity = host
	run = session


## This decision's action, walking the priority list of the class description; never null.
func decide() -> Action:
	refresh()
	if self_entity == null or not self_entity.is_alive() or current_floor == null or hero == null:
		return wait()
	var action := _survive()
	if action != null:
		return action
	# DECISIONS MS5: the player's cast request, after Survive and before the order.
	action = _requested()
	if action != null:
		return action
	action = _obey()
	if action != null:
		return action
	action = _support()
	if action != null:
		return action
	action = _fight()
	if action != null:
		return action
	action = _position()
	return action if action != null else wait()


## Re-reads the hero, the floor, the record, the archetype, the order and the known enemies. [method decide] starts
## with it; a presentation query may call it (it records nothing).
func refresh() -> void:
	hero = run.player if run != null and run.player != null and run.player.is_alive() else null
	current_floor = run.current_floor if run != null else null
	var party := _party()
	record = party.record_of(self_entity) if party != null else null
	archetype = party.archetype_of(self_entity) if party != null else null
	order = party.orders.order_of(self_entity.id) if party != null and self_entity != null \
			else Enums.CompanionOrder.FOLLOW
	_known = _compute_known()


# --- state for behaviours ------------------------------------------------------------------------------------------

## The enemies the party sees now (party awareness, GU25), in registry order.
func known_enemies() -> Array[Entity]:
	return _known


## The known enemies adjacent to this member, in registry order.
func adjacent_enemies() -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in _known:
		if Dir8.chebyshev(e.cell, self_entity.cell) <= 1:
			out.append(e)
	return out


## The living hero, then the living members in slot order.
func party_members() -> Array[Entity]:
	var party := _party()
	if party == null:
		var none: Array[Entity] = []
		return none
	return party.everyone()


## True when [param e] is a member whose archetype is the Guardian's.
func is_guardian(e: Entity) -> bool:
	var party := _party()
	var def := party.archetype_of(e) if party != null else null
	return def != null and def.behavior is GuardianBehavior


## The party member (this one included) with the lowest HP fraction; the hero wins ties, then slot order.
func weakest_ally() -> Entity:
	var best: Entity = null
	var lowest := 2.0
	for e: Entity in party_members():
		var fraction := fraction_of(e)
		if fraction < lowest:
			best = e
			lowest = fraction
	return best


## Its HP fraction (1 without stats).
func health_fraction() -> float:
	return fraction_of(self_entity)


## The enemies its stance and the leash let it fight now (GU21, GU25), by the party's knowledge as of its last refresh.
func fight_targets() -> Array[Entity]:
	return _fight_targets()


## Addition (DECISIONS ST11): true when it must hold its fire at [param e]: the party sneaks, [param e] has not noticed
## the party (its brain), and [param e] is not the target of its Attack order. Its survival step ignores this.
func holds_fire_at(e: Entity) -> bool:
	if e == null or run == null or run.stealth == null or not run.stealth.sneaking:
		return false
	if e.brain == null or e.brain.noticed:
		return false
	var party := _party()
	return not (order == Enums.CompanionOrder.ATTACK and party != null
			and party.orders.target_of(self_entity.id) == e.id)


## The HP fraction it drinks a belt potion at (GU25, GU9's phase-3 note): from phase 3 its record's
## behaviour.potion_pct (35, 50 or 25 percent), before it the guild's belt threshold.
func potion_threshold() -> float:
	var guild := _guild()
	var fallback := guild.belt_threshold if guild != null else 0.35
	var own := record if record != null else (_party().record_of(self_entity) if _party() != null else null)
	if guild == null or not guild.has_phase(3) or own == null:
		return fallback
	return clampf(float(own.behaviour.get("potion_pct", roundi(fallback * 100.0))) / 100.0, 0.0, 1.0)


## True when it holds a shield (an off-hand item in the left hand).
func holds_shield() -> bool:
	if self_entity == null or self_entity.equipment == null:
		return false
	var item := self_entity.equipment.item_in(Enums.EquipSlot.LEFT_HAND)
	return item != null and item.equippable() != null and item.equippable().category == Enums.SlotCategory.OFF_HAND


## True when it fights from range (its behaviour's keeps_range).
func keeps_range() -> bool:
	var behavior := _behavior()
	return behavior.keeps_range(self) if behavior != null else archetype != null and archetype.is_ranged


## The enemy of [param targets] with the lowest HP fraction that one of its attacks reaches from here (ties by id); the
## nearest of them when none is in reach; null for none.
func lowest_health_in_reach(targets: Array[Entity]) -> Entity:
	var best: Entity = null
	var lowest := 2.0
	for e: Entity in targets:
		if not _reaches(e):
			continue
		var fraction := fraction_of(e)
		if fraction < lowest:
			best = e
			lowest = fraction
	return best if best != null else nearest(targets)


## The enemy of [param targets] nearest this member (Chebyshev; ties by id), or null.
func nearest(targets: Array[Entity]) -> Entity:
	var best: Entity = null
	var gap := 1 << 30
	for e: Entity in targets:
		var d := Dir8.chebyshev(e.cell, self_entity.cell)
		if d < gap:
			best = e
			gap = d
	return best


## The Chebyshev reach of [param skill]'s area (a radius area's radius; 0 without one).
func area_reach(skill: SkillDef) -> int:
	var radius := skill.aoe as RadiusAoe if skill != null else null
	return radius.radius if radius != null else 0


## The known enemies [param skill] aimed at [param aim] would catch, or 0 when it would also catch a party member
## (GU25: an area spell is cast only when it catches two or more enemies and no ally).
func area_catches(skill: SkillDef, aim: Vector2i) -> int:
	if skill == null or current_floor == null:
		return 0
	var cells := TargetResolver.cells(skill, 0, aim, current_floor, self_entity.cell)
	for ally: Entity in party_members():
		if cells.has(ally.cell):
			return 0
	var count := 0
	for e: Entity in _known:
		if cells.has(e.cell):
			count += 1
	return count


## True when [param target] already has a condition [param skill] applies.
func has_condition_from(target: Entity, skill: SkillDef) -> bool:
	if target == null or target.conditions == null or skill == null:
		return false
	for effect: SkillEffect in skill.effects:
		var apply := effect as ApplyConditionEffect
		if apply != null and apply.condition != null and target.conditions.stacks_of(apply.condition) > 0:
			return true
	return false


## True when every condition [param skill] puts on its caster is already at its max stacks here (EnemyBrain's rule).
func self_buffs_maxed(skill: SkillDef) -> bool:
	if skill == null or self_entity.conditions == null:
		return false
	var found := false
	for effect: SkillEffect in skill.effects:
		var buff := effect as ApplyConditionEffect
		if buff == null or buff.condition == null:
			continue
		if not buff.apply_to_caster and skill.needs_aim():
			continue
		if self_entity.conditions.stacks_of(buff.condition) < maxi(1, buff.condition.max_stacks):
			return false
		found = true
	return found


## Addition (2026-11-14, DECISIONS UL9): the share of its Max Mana a member keeps whenever it casts on its own a skill
## its gear grants (the staff's Bolt of Draining), so its own kit (a Cleric's heals, an Arcanist's bolts) keeps its
## mana; a request (MS5) ignores it.
const GEAR_MANA_KEEP := 0.3


## Addition (DECISIONS UL9): the skills the member's gear grants it (available, not learned, not its basic attack), in
## acquisition order.
func gear_skills() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if self_entity == null or self_entity.skills == null:
		return out
	for skill: SkillDef in self_entity.skills.available():
		if skill != null and not skill.is_basic and not self_entity.skills.knows(skill):
			out.append(skill)
	return out


## Addition (DECISIONS UL9): true when casting [param skill] leaves the member [constant GEAR_MANA_KEEP] of its Max
## Mana (always for a skill without a cost).
func keeps_gear_share(skill: SkillDef) -> bool:
	if skill == null or skill.mana_cost <= 0:
		return true
	if self_entity.stats == null or self_entity.stats.mana == null:
		return false
	var mana := self_entity.stats.mana
	return mana.current - skill.mana_cost >= GEAR_MANA_KEEP * mana.maximum() - 0.0001


## Addition (DECISIONS UL9): [method can_use_at] for a skill its gear grants: it also keeps [constant GEAR_MANA_KEEP].
func can_use_gear_at(skill: SkillDef, aim: Vector2i) -> bool:
	return keeps_gear_share(skill) and can_use_at(skill, aim)


## True when it knows [param skill], can pay for it keeping its mana reserve, and the full CastValidator accepts it
## aimed at [param aim].
func can_use_at(skill: SkillDef, aim: Vector2i) -> bool:
	if skill == null or self_entity.skills == null or not self_entity.skills.is_available(skill):
		return false
	if not _keeps_reserve(skill):
		return false
	return CastValidator.validate(run, self_entity, _plan(skill, aim), false).is_empty()


## [method can_use_at] for a SELF skill (its own cell).
func can_use_self(skill: SkillDef) -> bool:
	return can_use_at(skill, self_entity.cell)


# --- primitives ----------------------------------------------------------------------------------------------------

## A WaitAction.
func wait() -> Action:
	return WaitAction.new()


## [param skill] aimed at [param aim] (naming the combatant standing there for an entity step).
func cast_at(skill: SkillDef, aim: Vector2i) -> Action:
	return UseSkillAction.new(skill, _plan(skill, aim))


## [param skill] cast on its own cell.
func cast_self(skill: SkillDef) -> Action:
	return cast_at(skill, self_entity.cell)


## Its basic attack at [param target], or null when it would not validate (out of reach, a wall corner).
func attack(target: Entity) -> Action:
	var basic := self_entity.skills.basic_attack() if self_entity.skills != null else null
	if basic == null or target == null:
		return null
	var plan := CastPlan.at_entity(basic, target)
	if not CastValidator.validate(run, self_entity, plan, false).is_empty():
		return null
	return UseSkillAction.new(basic, plan)


## The use of the first healing item of its belt (a pure self heal), or null when it has none or it would be refused
## (full health).
func drink_belt() -> Action:
	if self_entity.inventory == null:
		return null
	for stack: ItemStack in self_entity.inventory.slots:
		if stack == null or stack.def == null or not _heals(stack.def):
			continue
		var action := UseItemAction.new(stack.uid)
		if action.validate(run, self_entity).is_empty():
			return action
	return null


## One step toward [param goal] (GU25): along a path that other living members do not block (the party moves as one,
## so a member never detours round another one and back), its first cell taken by a move, or by a swap when their
## paths cross; when a member holds that cell, a free side step that still gets nearer the goal; else along a path
## that ignores entities when its first cell is free. Null when it cannot step (it waits for the way to clear).
func step_toward(goal: Vector2i) -> Action:
	if current_floor == null or not self_entity.can_move or goal == self_entity.cell:
		return null
	var path: Array[Vector2i] = []
	if Pathfinder.find_path(current_floor, self_entity.cell, goal, _blocked_for_path, true, path, PATH_MAX_EXPLORED) \
			and not path.is_empty():
		var step := _step_to(path[0])
		if step != null:
			return step
		var aside := _side_step(goal)
		if aside != null:
			return aside
		if _member_on(path[0]):
			return null
	if Pathfinder.find_path(current_floor, self_entity.cell, goal, Callable(), true, path) and not path.is_empty():
		var step := _step_to(path[0])
		if step != null:
			return step
	return null


## A step to the neighbour that gets it out of reach of [param threats] (no longer adjacent to any of them, or at
## least farther), nearest the hero or a Guardian; ties in Dir8 order. Null when cornered.
func step_away_from(threats: Array[Entity]) -> Action:
	if current_floor == null or not self_entity.can_move or threats.is_empty():
		return null
	var haven := _haven()
	var now := _closest(self_entity.cell, threats)
	var best := NO_CELL
	var best_gap := now
	var best_haven := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := self_entity.cell + d
		if not current_floor.can_step(self_entity.cell, c, self_entity):
			continue
		var gap := _closest(c, threats)
		if gap <= now:
			continue
		var to_haven := Dir8.chebyshev(c, haven)
		if gap > best_gap or (gap == best_gap and to_haven < best_haven):
			best = c
			best_gap = gap
			best_haven = to_haven
	return MoveAction.new(best) if best != NO_CELL else null


## The generic fight against [param target] (GU25): a ranged member steps back from an adjacent enemy when it can,
## else uses its best attack that reaches (the behaviour's preferred ones, then any other ready attack), else its
## basic attack when adjacent, else closes in; a melee member attacks when adjacent (preferred skills first) and
## otherwise closes in. Null when it can do nothing about the target.
func fight_target(target: Entity) -> Action:
	if target == null:
		return null
	if keeps_range():
		var adjacent := adjacent_enemies()
		if not adjacent.is_empty():
			var back := step_away_from(adjacent)
			if back != null:
				return back
		var shot := _best_attack(target, true)
		if shot != null:
			return shot
		# DECISIONS UL9: a gear line or blast that spares the party (the generic pick above skips areas).
		var granted := _gear_attack(target)
		if granted != null:
			return granted
		var hit := attack(target)
		if hit != null:
			return hit
		return step_toward(target.cell)
	if Dir8.chebyshev(target.cell, self_entity.cell) <= 1:
		var blow := _best_attack(target, false)
		if blow != null:
			return blow
		# DECISIONS UL9: a melee member's gear skills too, before its basic attack.
		var granted := _gear_attack(target)
		if granted != null:
			return granted
		var hit := attack(target)
		if hit != null:
			return hit
		return step_toward(target.cell)
	# DECISIONS UL9: closing in, a melee member casts a gear skill that reaches the target.
	var reach := _gear_attack(target)
	if reach != null:
		return reach
	return step_toward(target.cell)


## Drops every reference (Entity.dispose()).
func dispose() -> void:
	self_entity = null
	run = null
	hero = null
	record = null
	archetype = null
	current_floor = null
	_known.clear()
	_fallback_rules = null


## The HP fraction of [param e]: 1 without stats, 0 when its maximum is <= 0.
static func fraction_of(e: Entity) -> float:
	if e == null or e.stats == null or e.stats.hp == null:
		return 1.0
	var top := e.stats.hp.maximum()
	if top <= 0.0:
		return 0.0
	return clampf(e.stats.hp.current / top, 0.0, 1.0)


# --- the priority list ---------------------------------------------------------------------------------------------

# 1. Survive.
func _survive() -> Action:
	var hp := health_fraction()
	var guild := _guild()
	var potion_at := potion_threshold()
	var retreat_at := guild.retreat_threshold if guild != null else 0.25
	var member_trait := MemberBuilder.trait_of(guild, record)
	if member_trait != null and member_trait.retreat_threshold >= 0.0:
		retreat_at = member_trait.retreat_threshold
	if hp > potion_at:
		return null
	var drink := drink_belt()
	if drink != null:
		return drink
	if hp > retreat_at:
		return null
	var threats := adjacent_enemies()
	if threats.is_empty():
		return null
	var away := step_away_from(threats)
	if away != null:
		return away
	return fight_target(nearest(threats))


# 1b. The player's cast request (DECISIONS MS5; MemberSkills): cast it when the core accepts it from here (the mana
# reserve ignored, MS5) and an offensive area would catch no party member; else walk toward a target out of reach or
# out of sight; else, while a cooldown or the moment is wrong, go on with the list. It lapses with its target, its
# skill or its mana, or after PartyOrders.REQUEST_TURNS decisions, each with a log line.
func _requested() -> Action:
	var party := _party()
	if party == null or not party.orders.has_request(self_entity.id):
		return null
	var request := party.orders.request_of(self_entity.id)
	var skill := request.get("skill") as SkillDef
	var target_id := int(request.get("target", 0))
	var target: Entity = run.registry.get_entity(target_id) if target_id != 0 and run.registry != null else null
	var skill_name := SkillText.skill_name(skill)
	if skill == null or self_entity.skills == null or not self_entity.skills.is_available(skill):
		return _drop_request(party, "%s cannot cast %s any more." % [self_entity.member_name, skill_name])
	if target_id != 0 and (target == null or not target.is_alive()):
		return _drop_request(party, "%s does not cast %s: the target is gone." % [self_entity.member_name, skill_name])
	var mana := self_entity.stats.mana.current if self_entity.stats != null and self_entity.stats.mana != null else 0.0
	if skill.mana_cost > 0 and mana < float(skill.mana_cost):
		return _drop_request(party, "%s cannot cast %s: not enough mana." % [self_entity.member_name, skill_name])
	var aim := self_entity.cell
	var seen := true
	if target != null:
		seen = party.is_party(target) or _known.has(target)
		if seen:
			party.orders.set_request_cell(self_entity.id, target.cell)
			aim = target.cell
		else:
			aim = request.get("cell", NO_CELL)
	var cooling := self_entity.skills.cooldown_left(skill, CastValidator.round_of(run)) > 0
	if not cooling and seen:
		var plan := CastPlan.at_entity(skill, target) if target != null and skill.needs_aim() \
				else CastPlan.single(skill, self_entity.cell)
		if CastValidator.validate(run, self_entity, plan, false).is_empty() and not _catches_party(skill, aim):
			party.orders.cancel_request(self_entity.id)
			party.mark_changed()
			return UseSkillAction.new(skill, plan)
	if party.orders.on_request_waited(self_entity.id):
		party.mark_changed()
		_log_request("%s could not cast %s in time." % [self_entity.member_name, skill_name])
		return null
	if target != null and target != self_entity and aim != NO_CELL and skill.needs_aim() \
			and (not seen or not CastValidator.check_aim(run, self_entity, skill, 0, aim).is_empty()):
		return step_toward(aim)
	return null


# True when [param skill], an offensive skill aimed at [param aim], would catch a party member (MS5: never cast so).
func _catches_party(skill: SkillDef, aim: Vector2i) -> bool:
	if skill == null or not skill.is_offensive() or current_floor == null:
		return false
	var cells := TargetResolver.cells(skill, 0, aim, current_floor, self_entity.cell)
	for ally: Entity in party_members():
		if cells.has(ally.cell):
			return true
	return false


# Drops the request with [param line] in the log; null, so the list goes on.
func _drop_request(party: Party, line: String) -> Action:
	party.orders.cancel_request(self_entity.id)
	party.mark_changed()
	_log_request(line)
	return null


func _log_request(line: String) -> void:
	if run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_INFO))


# 2. The order; null lets Follow go on with the list.
func _obey() -> Action:
	var party := _party()
	match order:
		Enums.CompanionOrder.REGROUP:
			if Dir8.chebyshev(self_entity.cell, hero.cell) <= 1:
				party.orders.on_arrived(self_entity.id, self_entity.cell)
				order = party.orders.order_of(self_entity.id)
				return null
			var step := step_toward(hero.cell)
			if step != null:
				return step
			var threats := _fightable(adjacent_enemies())
			if not threats.is_empty():
				var hit := fight_target(nearest(threats))
				if hit != null:
					return hit
			return wait()
		Enums.CompanionOrder.HOLD:
			return _hold(party)
		Enums.CompanionOrder.ATTACK:
			return _attack_order(party)
		Enums.CompanionOrder.GO_TO:
			return _go_to(party)
		Enums.CompanionOrder.SCOUT:
			return _scout(party)
	return null


# Go to (GU21's phase-3 note): the shortest path through explored walkable cells, then Hold there; a cell it cannot
# reach (or one another body holds when it is beside it) makes it Hold where it stands. It fights only when cornered.
func _go_to(party: Party) -> Action:
	var goal := party.orders.anchor_of(self_entity.id)
	var arrived := goal == NO_CELL or self_entity.cell == goal \
			or (Dir8.chebyshev(self_entity.cell, goal) <= 1 and not current_floor.is_free(goal, self_entity))
	if arrived or not _reachable_through_explored(goal):
		party.orders.give(self_entity.id, Enums.CompanionOrder.HOLD, 0, self_entity.cell)
		party.mark_changed()
		order = Enums.CompanionOrder.HOLD
		return _hold(party)
	var step := step_toward(goal)
	if step != null:
		return step
	var threats := _fightable(adjacent_enemies())
	if not threats.is_empty():
		var hit := fight_target(nearest(threats))
		if hit != null:
			return hit
	return wait()


# Scout (GU21's phase-3 note): an enemy in the party's view that the party did not know when the order was given is
# reported ("Pip spots a Goblin!") and the member Regroups; else it walks toward the nearest frontier within 12 cells
# of the hero, off threat cells; with none left it reports "Pip finds nothing more to scout." and Regroups.
func _scout(party: Party) -> Action:
	var known := party.orders.scout_known(self_entity.id)
	for foe: Entity in run.queries.visible_hostiles():
		if not known.has(foe.id):
			return _end_scout(party, "%s spots %s!" % [self_entity.member_name, SkillText.with_article(
					foe.display_name())], foe.cell)
	var goal := _scout_goal()
	if goal == NO_CELL:
		return _end_scout(party, "%s finds nothing more to scout." % self_entity.member_name, NO_CELL)
	var step := step_toward(goal)
	return step if step != null else wait()


# Reports [param line] (a log line; a sighting's [param cell] for the minimap ping) and turns Scout into Regroup.
func _end_scout(party: Party, line: String, cell: Vector2i) -> Action:
	if run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_INFO))
	party.note_report(self_entity, cell)
	party.orders.give(self_entity.id, Enums.CompanionOrder.REGROUP)
	party.mark_changed()
	order = Enums.CompanionOrder.REGROUP
	return _obey()


# The explored walkable cell nearest this member (by path over explored walkable cells, off threat cells) that borders
# an unexplored cell and lies within SCOUT_REACH cells of the hero by the same paths; NO_CELL when none.
func _scout_goal() -> Vector2i:
	var threats := run.queries.threat_cells()
	var reach := _explored_distances(hero.cell, SCOUT_REACH, threats)
	var seen := {self_entity.cell: true}
	var queue: Array[Vector2i] = [self_entity.cell]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if reach.has(c) and _borders_unexplored(c):
			return c
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not _scout_step_ok(n, threats) or not current_floor.corner_ok(c, n):
				continue
			seen[n] = true
			queue.append(n)
	return NO_CELL


# Path distances from [param start] over explored walkable cells off [param threats], up to [param limit] steps.
func _explored_distances(start: Vector2i, limit: int, threats: Dictionary) -> Dictionary:
	var dist := {start: 0}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if int(dist[c]) >= limit:
			continue
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if dist.has(n) or not _scout_step_ok(n, threats) or not current_floor.corner_ok(c, n):
				continue
			dist[n] = int(dist[c]) + 1
			queue.append(n)
	return dist


func _scout_step_ok(c: Vector2i, threats: Dictionary) -> bool:
	return current_floor.in_bounds(c) and current_floor.is_explored(c) and current_floor.is_walkable(c) \
			and not threats.has(c)


func _borders_unexplored(c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if current_floor.in_bounds(n) and not current_floor.is_explored(n):
			return true
	return false


# True when a path from this member to [param goal] exists over explored walkable cells (members never block it).
func _reachable_through_explored(goal: Vector2i) -> bool:
	if current_floor == null or not current_floor.in_bounds(goal) or not current_floor.is_explored(goal):
		return false
	var path: Array[Vector2i] = []
	var blocked := func(c: Vector2i) -> bool: return not current_floor.is_explored(c)
	return Pathfinder.find_path(current_floor, self_entity.cell, goal, blocked, true, path, PATH_MAX_EXPLORED)


# Hold: back to its cell after a swap, else support or attack what it reaches from there, else wait.
func _hold(party: Party) -> Action:
	var anchor := party.orders.anchor_of(self_entity.id)
	if anchor == NO_CELL:
		anchor = self_entity.cell
		party.orders.set_anchor(self_entity.id, anchor)
	if self_entity.cell != anchor:
		var back := step_toward(anchor)
		if back != null:
			return back
	var help := _support()
	if help != null:
		return help
	var reachable: Array[Entity] = []
	for e: Entity in _known:
		if _reaches(e) and not holds_fire_at(e):
			reachable.append(e)
	var pick := lowest_health_in_reach(reachable)
	if pick != null:
		var shot := _best_attack(pick, keeps_range())
		if shot != null:
			return shot
		var hit := attack(pick)
		if hit != null:
			return hit
	return wait()


# Attack: its target while it lives and is not lost; then the previous order.
func _attack_order(party: Party) -> Action:
	var target := run.registry.get_entity(party.orders.target_of(self_entity.id)) if run.registry != null else null
	if target == null or not target.is_alive():
		party.orders.end_attack(self_entity.id)
		party.mark_changed()
		order = party.orders.order_of(self_entity.id)
		return _obey()
	if _known.has(target):
		party.orders.on_target_seen(self_entity.id)
		party.orders.set_anchor(self_entity.id, target.cell)
		var action := fight_target(target)
		return action if action != null else wait()
	if party.orders.on_target_lost(self_entity.id):
		party.mark_changed()
		order = party.orders.order_of(self_entity.id)
		return _obey()
	var last := party.orders.anchor_of(self_entity.id)
	var step := step_toward(last) if last != NO_CELL else null
	return step if step != null else wait()


# 3. Support.
func _support() -> Action:
	var behavior := _behavior()
	if behavior == null:
		return null
	var action := behavior.support(self)
	# DECISIONS CU38: then the unlocked extra spells' heals and buffs.
	if action == null:
		action = behavior.extra_support(self)
	# DECISIONS UL9: then the gear's heals and buffs.
	return action if action != null else _gear_support()


# 4. Fight.
func _fight() -> Action:
	var targets := _fight_targets()
	if targets.is_empty():
		return null
	var party := _party()
	var hitting: Array[Entity] = []
	for e: Entity in targets:
		if party.hit_hero_recently(e):
			hitting.append(e)
	if not hitting.is_empty():
		var defend := fight_target(nearest(hitting))
		if defend != null:
			return defend
	var behavior := _behavior()
	# DECISIONS CU38: the unlocked extra spells (the strongest ready one) before the archetype's own rules.
	var extra := behavior.extra_fight(self, targets) if behavior != null else null
	if extra != null:
		return extra
	var action := behavior.fight(self, targets) if behavior != null else null
	if action != null:
		return action
	return fight_target(nearest(targets))


# 5. Position (Follow): within the follow radius of the hero, off cells it should not stand on.
func _position() -> Action:
	var guild := _guild()
	var radius := guild.follow_radius if guild != null else 2
	var gap := Dir8.chebyshev(self_entity.cell, hero.cell)
	if gap > radius:
		return step_toward(hero.cell)
	if not _bad_cell(self_entity.cell):
		return null
	var best := NO_CELL
	var best_score := -(1 << 30)
	for d: Vector2i in Dir8.ALL8:
		var c := self_entity.cell + d
		if Dir8.chebyshev(c, hero.cell) > radius or _bad_cell(c) or not current_floor.can_step(self_entity.cell, c,
				self_entity):
			continue
		var score := _closest(c, _known) if keeps_range() and not _known.is_empty() else -Dir8.chebyshev(c, hero.cell)
		if score > best_score:
			best = c
			best_score = score
	return MoveAction.new(best) if best != NO_CELL else null


# --- private -------------------------------------------------------------------------------------------------------

# [param enemies] without those it holds its fire at (DECISIONS ST11, [method holds_fire_at]).
func _fightable(enemies: Array[Entity]) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in enemies:
		if not holds_fire_at(e):
			out.append(e)
	return out


# The enemies the stance and the leash let it fight, in registry order (GU21, GU25), less those it holds its fire at
# while the party sneaks (DECISIONS ST11). Phase 1 has the Defensive stance before phase 3; from it the member's own
# stance (GU21).
func _fight_targets() -> Array[Entity]:
	var out: Array[Entity] = []
	var party := _party()
	var guild := _guild()
	var leash := guild.leash if guild != null else 6
	var stance := party.orders.stance_of(self_entity.id)
	if guild == null or not guild.has_phase(3):
		stance = Enums.Stance.DEFENSIVE
	var everyone := party.everyone()
	for e: Entity in _known:
		if order == Enums.CompanionOrder.FOLLOW and Dir8.chebyshev(e.cell, hero.cell) > leash:
			continue
		if holds_fire_at(e):
			continue
		match stance:
			Enums.Stance.AGGRESSIVE:
				if Dir8.chebyshev(e.cell, self_entity.cell) <= 6:
					out.append(e)
			Enums.Stance.PASSIVE:
				if Dir8.chebyshev(e.cell, self_entity.cell) <= 1 and party.hit_member_recently(e, self_entity):
					out.append(e)
			_:
				if party.hit_party_recently(e) or _near_any(e, everyone, 2):
					out.append(e)
	return out


func _compute_known() -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.registry == null or current_floor == null or self_entity == null:
		return out
	var radius := _rules().fov_radius
	var watchers := party_members()
	for e: Entity in run.registry.live():
		if not e.is_combatant() or not self_entity.is_hostile_to(e) or e.lurking:
			continue
		for watcher: Entity in watchers:
			if Dir8.chebyshev(watcher.cell, e.cell) <= radius \
					and LineOfSight.visible(current_floor, watcher.cell, e.cell):
				out.append(e)
				break
	return out


# The best attack on [param target] that validates now: the behaviour's preferred ones, then any other ready
# offensive skill (not basic, aimed) in acquisition order when [param any_skill]. Null for none.
func _best_attack(target: Entity, any_skill: bool) -> Action:
	var behavior := _behavior()
	if behavior != null:
		for skill: SkillDef in behavior.preferred_attacks(self, target):
			if can_use_at(skill, target.cell):
				return cast_at(skill, target.cell)
	if not any_skill or self_entity.skills == null:
		return null
	for skill: SkillDef in self_entity.skills.available():
		if skill == null or skill.is_basic or not skill.needs_aim() or not skill.is_offensive():
			continue
		# Area spells are the behaviour's call (they must catch two enemies and no ally, GU25).
		if TargetResolver.cells(skill, 0, target.cell, current_floor, self_entity.cell).size() > 1:
			continue
		# DECISIONS UL9: a gear skill keeps its share of the mana.
		if not self_entity.skills.knows(skill) and not keeps_gear_share(skill):
			continue
		if can_use_at(skill, target.cell):
			return cast_at(skill, target.cell)
	return null


# DECISIONS UL9: an attack the member's gear grants, aimed at [param target], that it can cast now keeping its mana
# share; a line or a blast only where it catches no party member ([method area_catches]); null for none.
func _gear_attack(target: Entity) -> Action:
	for skill: SkillDef in gear_skills():
		if not skill.needs_aim() or not skill.is_offensive():
			continue
		if TargetResolver.cells(skill, 0, target.cell, current_floor, self_entity.cell).size() > 1 				and area_catches(skill, target.cell) < 1:
			continue
		if can_use_gear_at(skill, target.cell):
			return cast_at(skill, target.cell)
	return null


# DECISIONS UL9: the Support step with the gear's skills, after the archetype's rules and its extra spells: a gear heal
# on the most wounded other party member under CompanionBehavior.EXTRA_HEAL_AT (a self heal on itself), else a gear
# self buff while a known enemy is near and it is down, each keeping the mana share. Null when none applies.
func _gear_support() -> Action:
	for skill: SkillDef in gear_skills():
		if skill.is_offensive():
			continue
		var first := TargetResolver.step_of(skill, 0)
		if first == null:
			continue
		var on_self := first.mode == Enums.TargetMode.SELF
		if skill.heals():
			if on_self:
				if fraction_of(self_entity) < CompanionBehavior.EXTRA_HEAL_AT and can_use_gear_at(skill, self_entity.cell):
					return cast_self(skill)
				continue
			var wounded := CompanionBehavior.most_wounded_other(self)
			if wounded != null and can_use_gear_at(skill, wounded.cell):
				return cast_at(skill, wounded.cell)
			continue
		if on_self and CompanionBehavior.buffs_self(skill) and CompanionBehavior.enemy_near(self) \
				and not has_condition_from(self_entity, skill) and can_use_gear_at(skill, self_entity.cell):
			return cast_self(skill)
	return null


# True when one of its attacks (the basic one included) could reach [param e] from where it stands.
func _reaches(e: Entity) -> bool:
	if e == null:
		return false
	var gap := Dir8.chebyshev(e.cell, self_entity.cell)
	if gap <= 1:
		return true
	if self_entity.skills == null:
		return false
	for skill: SkillDef in self_entity.skills.available():
		if skill == null or not skill.needs_aim() or not skill.is_offensive():
			continue
		var first := skill.all_steps()[0]
		if gap <= first.max_range and (not first.requires_los or LineOfSight.visible(current_floor, self_entity.cell,
				e.cell)):
			return true
	return false


# True when it can pay [param skill] and still keep its reserve (one cast of the archetype's reserve skill, GU25).
func _keeps_reserve(skill: SkillDef) -> bool:
	if skill.mana_cost <= 0:
		return true
	var mana := self_entity.stats.mana.current if self_entity.stats != null and self_entity.stats.mana != null else 0.0
	if mana < skill.mana_cost:
		return false
	var reserve := archetype.reserve_skill if archetype != null else null
	if reserve == null or reserve == skill:
		return true
	return mana - skill.mana_cost >= reserve.mana_cost


# The cell to retreat toward: the nearest living Guardian (another member), else the hero.
func _haven() -> Vector2i:
	for e: Entity in party_members():
		if e != self_entity and e != hero and is_guardian(e):
			return e.cell
	return hero.cell


# The smallest Chebyshev distance from [param cell] to [param threats] (a large number for none).
static func _closest(cell: Vector2i, threats: Array[Entity]) -> int:
	var gap := 1 << 30
	for e: Entity in threats:
		gap = mini(gap, Dir8.chebyshev(cell, e.cell))
	return gap


static func _near_any(e: Entity, others: Array[Entity], within: int) -> bool:
	for other: Entity in others:
		if Dir8.chebyshev(e.cell, other.cell) <= within:
			return true
	return false


# A cell a following member should not stand on: the stairs, the exit, a pile, or the cell ahead of the hero's last
# step (GU25).
func _bad_cell(c: Vector2i) -> bool:
	var occupancy := current_floor.occupancy
	if occupancy.feature_at(c) != null or occupancy.pile_at(c) != null:
		return true
	var party := _party()
	var ahead := party.hero_heading() if party != null else Vector2i.ZERO
	return ahead != Vector2i.ZERO and c == hero.cell + ahead


# The path search's dynamic blocker: a blocking entity other than itself and the other living members (the party
# moves as one: step_toward waits or side-steps when a member holds the next cell).
func _blocked_for_path(c: Vector2i) -> bool:
	var blocker := current_floor.occupancy.blocker_at(c, self_entity)
	return blocker != null and not _member_on(c)


# True when a living member of the party other than itself (never the hero) stands on [param c].
func _member_on(c: Vector2i) -> bool:
	var party := _party()
	var blocker := current_floor.occupancy.blocker_at(c, self_entity)
	return blocker != null and blocker != hero and party != null and party.is_member(blocker) and blocker.is_alive()


# A free neighbour (Dir8 order) strictly nearer [param goal] than its cell, or null: the way round a member that holds
# the next cell of its path.
func _side_step(goal: Vector2i) -> Action:
	var now := Dir8.chebyshev(self_entity.cell, goal)
	for d: Vector2i in Dir8.ALL8:
		var c := self_entity.cell + d
		if Dir8.chebyshev(c, goal) < now and current_floor.can_step(self_entity.cell, c, self_entity):
			return MoveAction.new(c)
	return null


# The action that takes it onto the neighbour [param c]: a move to a free cell, a swap with a member standing there.
func _step_to(c: Vector2i) -> Action:
	if current_floor.can_step(self_entity.cell, c, self_entity):
		return MoveAction.new(c)
	var blocker := current_floor.occupancy.blocker_at(c, self_entity)
	if blocker != null and _swappable(blocker):
		var swap := SwapAction.new(blocker.id)
		if swap.validate(run, self_entity).is_empty():
			return swap
	return null


# True when it may swap with the member [param e] on its way: only when the swap brings [param e] strictly closer to
# the hero (their paths cross: GU22). Two members following the hero down a corridor never swap, or the one behind
# would push the one ahead back every round; it goes round, or waits a round for the cell to free.
func _swappable(e: Entity) -> bool:
	var party := _party()
	if party == null or e == self_entity or e == hero or not party.is_member(e) or not e.is_alive():
		return false
	return Dir8.chebyshev(self_entity.cell, hero.cell) < Dir8.chebyshev(e.cell, hero.cell)


# The one-step plan of [param skill] at [param aim] (its own cell for a SELF skill), naming the combatant on the aim.
func _plan(skill: SkillDef, aim: Vector2i) -> CastPlan:
	if not skill.needs_aim():
		return CastPlan.single(skill, self_entity.cell)
	var target := current_floor.occupancy.combatant_at(aim) if current_floor != null else null
	if target != null and target != self_entity:
		return CastPlan.at_entity(skill, target)
	return CastPlan.single(skill, aim)


static func _heals(def: ItemDef) -> bool:
	var skill := ItemUse.use_skill_of(def)
	return ItemUse.is_pure_self_heal(skill) and ItemUse.restores_health(skill)


func _behavior() -> CompanionBehavior:
	return archetype.behavior if archetype != null else null


func _party() -> Party:
	return run.party if run != null else null


func _guild() -> GuildConfig:
	return run.game.guild if run != null and run.game != null else null


func _rules() -> GameRules:
	if run != null and run.game != null and run.game.rules != null:
		return run.game.rules
	if _fallback_rules == null:
		_fallback_rules = GameRules.new()
	return _fallback_rules
