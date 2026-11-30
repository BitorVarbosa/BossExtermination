class_name HuntBossBehavior
extends EnemyBehavior
## BE's BossBehavior (GDD §12.2 "Behavior: BE BossBehavior"): DD's first-match boss rules, walked over the boss's kit
## of the current phase (its BossState, kept on the entity by BossSpawn) instead of its skill list, with BE's changes:
## kit-entry `when` conditions, aimed summons, a rule for self-centred area attacks, movement only inside the leash
## and no pursuit limit there. The first matching rule wins:
## 1. not awake (dormant until first sight or a hit) → wait; awake but it has not noticed the hero → walk back to the
##    lair center (it forgets after 10 turns without perceiving the hero, GDD §4.10), else wait;
## 2. a ready self-buff entry, not maxed, whose `when` holds → cast it (Dark Ascension);
## 3. a ready summon entry (any entry with a SpawnMinionEffect, SELF or aimed) whose `when` holds, while fewer than its
##    cap (BossKitEntry.max_summons, else [member max_summons]) of the boss's summons live → cast it;
## 4. the first ready aimed offensive entry in kit order that reaches the hero it perceives, whose `when` holds and
##    that validates → cast it (Necrotic Bolt with its "at least 2 away", Dark Blast in phase 2);
## 5. a ready self-centred area attack whose `when` holds and whose area holds the hero → cast it;
## 6. a ready movement entry (a BlinkEffect), the hero perceived and not adjacent, its `when` holding, its landing cell
##    inside the leash → cast it (Grave Step);
## 7. adjacent → basic attack;
## 8. hold when an aimed entry reaches the hero but cools down; else chase, never stepping out of the leash (it stops
##    at the border when the hero leaves the exclusive region).
## Windups (BossKitEntry.windup_turns, the telegraphed breaths of M3b) are not handled here: no M3a entry has one.
## Stateless and draw-free (EnemyBehavior): the state is the brain's and the BossState's. A boss without a BossState
## (spawned without BossSpawn) only fights back: basic attack when adjacent, else waits. The bosses module (B6) owns it.

## The most summons of its own an entry keeps standing when it names no cap (GDD §12.2 rule 3: 4).
@export var max_summons: int = 4
## The search limit of a leash-bound path (a region of a few hundred cells).
@export var path_limit: int = 1024


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	var me := brain.self_entity
	if me == null or me.skills == null:
		return brain.wait()
	var state := BossState.of(me)
	if state == null:
		return brain.basic_attack() if brain.can_melee() else brain.wait()
	if not state.awake:
		return brain.wait()
	if not brain.noticed or brain.player == null:
		return _walk_home(brain, state)
	var distance := brain.distance
	for entry: BossKitEntry in state.entries:
		var skill := state.skill_of(entry)
		if is_self_buff(skill) and entry.when_holds(distance) and brain.is_ready(skill) \
				and not brain.self_buffs_maxed(skill) and brain.can_cast(skill):
			return brain.cast(skill)
	var summons := -1
	for entry: BossKitEntry in state.entries:
		var skill := state.skill_of(entry)
		if not is_summon(skill) or not entry.when_holds(distance) or not brain.is_ready(skill):
			continue
		if summons < 0:
			summons = summons_of(brain)
		var cap := entry.max_summons if entry.max_summons >= 0 else max_summons
		if summons >= cap:
			continue
		if _is_self(skill) and not brain.has_free_neighbour(me.cell):
			continue
		if brain.can_cast(skill):
			return brain.cast(skill)
	if brain.perceived:
		for entry: BossKitEntry in state.entries:
			var skill := state.skill_of(entry)
			if not _is_aimed_attack(skill) or not entry.when_holds(distance) or not brain.is_ready(skill):
				continue
			if _reaches(brain, skill) and brain.can_cast_at(skill, brain.player.cell):
				return brain.cast_at(skill, brain.player.cell)
	for entry: BossKitEntry in state.entries:
		var skill := state.skill_of(entry)
		if not _is_self_area(skill) or not entry.when_holds(distance) or not brain.is_ready(skill):
			continue
		if distance <= area_reach(skill) and brain.can_cast(skill):
			return brain.cast(skill)
	if brain.perceived and distance > 1:
		var map := brain.current_floor
		for entry: BossKitEntry in state.entries:
			var skill := state.skill_of(entry)
			if not is_blink(skill) or not entry.when_holds(distance) or not brain.is_ready(skill):
				continue
			var landing := BlinkEffect.landing_cell(map, me, brain.player.cell)
			if landing == BlinkEffect.NO_LANDING or not state.lair.in_leash(map, landing):
				continue
			if brain.can_cast_at(skill, brain.player.cell):
				return brain.cast_at(skill, brain.player.cell)
	if brain.can_melee():
		return brain.basic_attack()
	if brain.perceived and distance > 1:
		for entry: BossKitEntry in state.entries:
			var skill := state.skill_of(entry)
			if _is_aimed_attack(skill) and entry.when_holds(distance) and _reaches(brain, skill):
				return brain.wait()
	return leash_step(brain, state, brain.last_seen)


## True for a summon (GDD §12.2 rule 3 [BE]): any skill with a SpawnMinionEffect, SELF or aimed.
static func is_summon(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is SpawnMinionEffect:
			return true
	return false


## How many of the boss's summons live now (the registry's summons index, in registration order; B7b).
static func summons_of(brain: EnemyBrain) -> int:
	var me := brain.self_entity
	if me == null or brain.run == null or brain.run.registry == null:
		return 0
	var count := 0
	for e: Entity in brain.run.registry.summons_of(me.id):
		if e.is_alive() and e.is_summon and e.summoner_id == me.id:
			count += 1
	return count


## The Chebyshev reach of a self-centred area skill: its step-0 shape's radius when the AoE names one, else 1.
static func area_reach(skill: SkillDef) -> int:
	if skill == null:
		return 0
	var shape: Variant = skill.aoe
	if shape != null and &"radius" in shape:
		return maxi(1, int(shape.get(&"radius")))
	return 1


## One step toward [param goal] that never leaves the boss's leash (GDD §12.2 rule 8 [BE]): the first step of a path
## that stays inside the leash (cells outside it and other blocking entities block; the goal itself allowed); when
## there is none (the goal lies outside the leash), the first step of a path on which only other blocking entities
## block, when that step still lies inside the leash. That step must be free; else a Wait: the boss walks up to the
## border and stops there while the hero stands beyond it. A Wait on the goal.
func leash_step(brain: EnemyBrain, state: BossState, goal: Vector2i) -> Action:
	var me := brain.self_entity
	var map := brain.current_floor
	if map == null or me == null or not me.can_move or me.cell == goal:
		return brain.wait()
	var path: Array[Vector2i] = []
	var inside := func(c: Vector2i) -> bool:
		return not state.lair.in_leash(map, c) or map.occupancy.blocker_at(c, me) != null
	var anywhere := func(c: Vector2i) -> bool:
		return map.occupancy.blocker_at(c, me) != null
	for blocked: Callable in [inside, anywhere]:
		if Pathfinder.find_path(map, me.cell, goal, blocked, true, path, path_limit) and not path.is_empty():
			var step := path[0]
			if state.lair.in_leash(map, step) and map.can_step(me.cell, step, me):
				return MoveAction.new(step)
			return brain.wait()
	return brain.wait()


# Rule 1: the boss lost the hero: back to the lair center inside the leash, else wait there.
func _walk_home(brain: EnemyBrain, state: BossState) -> Action:
	var me := brain.self_entity
	if me.cell == state.lair.center:
		return brain.wait()
	return leash_step(brain, state, state.lair.center)


# True for an aimed offensive skill (not basic, not SELF, not a blink, not a summon).
static func _is_aimed_attack(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic or _is_self(skill) or not skill.is_offensive():
		return false
	return not is_blink(skill) and not is_summon(skill)


# True for a self-centred area attack: SELF and offensive.
static func _is_self_area(skill: SkillDef) -> bool:
	return skill != null and not skill.is_basic and _is_self(skill) and skill.is_offensive() \
			and not is_summon(skill)


static func _is_self(skill: SkillDef) -> bool:
	return skill.all_steps()[0].mode == Enums.TargetMode.SELF


# True when step 0 of [param skill] reaches the hero from the boss's cell: range and, when required, line of sight.
static func _reaches(brain: EnemyBrain, skill: SkillDef) -> bool:
	var first := skill.all_steps()[0]
	if brain.distance > first.max_range:
		return false
	return not first.requires_los or LineOfSight.visible(brain.current_floor, brain.self_entity.cell,
			brain.player.cell)


## True for a self-buff: a SELF skill whose every effect is a condition applied to its caster (DD BossBehavior's rule).
static func is_self_buff(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic or skill.effects.is_empty() or not _is_self(skill):
		return false
	for effect: SkillEffect in skill.effects:
		var buff := effect as ApplyConditionEffect
		if buff == null or not buff.apply_to_caster:
			return false
	return true


## True for a movement skill: one with a BlinkEffect (the caster lands beside its aim).
static func is_blink(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is BlinkEffect:
			return true
	return false
