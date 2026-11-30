class_name CastValidator
extends RefCounted
## The single owner of every cast rule (ARCHITECTURE §7.6, DECISIONS G18): availability, mana and cooldown (skipped
## for item casts, G11), the step count, and per step the Chebyshev range from the caster, line of sight (G14), an
## entity for single-cell ENTITY steps, predicates and faction rules (G16), then each effect's own check (a blink needs
## a landing cell, a summon a free neighbour, a pure heal a wounded target: G4, G12). The UI only previews it. Pure:
## no state change and no RNG (Unity left predicates and entity checks to the UI, skills spec S-05, S-33).
##
## Rules in order, the first failure wins: a caster and a skill; availability, mana, cooldown (direct casts only); at
## most one selection per step, and one for every aimed step (a SELF step needs none: its aim is the caster's cell);
## per aimed step: the aim on the floor, the range, line of sight, the aim on walkable terrain (a wall is never a
## target: centred on a wall, a blast would reach the unseen cells behind it, and UI_DESIGN 7.3 never shows walls as
## targetable), the corner rule of melee reach (a range-1 step aimed diagonally needs both side cells walkable, G13), a
## target entity for single-cell ENTITY steps (the predicate, else the faction rule; a picked target must still be
## there, else "The Goblin is out of reach.", UI_DESIGN 6.12), the predicate of CELL and DIRECTION steps; the effects'
## checks. Every refusal is a short player-facing reason, worded as UI_DESIGN 6.12 lists them.


## "" when [param caster] may cast [param plan] now, else the first failing rule's player-facing reason.
## [param from_item] skips availability, mana and cooldown (UseItemAction checks the item's own cost instead).
static func validate(run: RunSession, caster: Entity, plan: CastPlan, from_item: bool) -> String:
	if plan == null or plan.skill == null:
		return SkillText.NOTHING_TO_CAST
	var skill := plan.skill
	var reason := _check_caster(caster)
	if not reason.is_empty():
		return reason
	if not from_item:
		reason = check_ready(run, caster, skill)
		if not reason.is_empty():
			return reason
	var steps := skill.all_steps()
	if plan.selections.size() > steps.size():
		return "Too many targets."
	for i in steps.size():
		var selection: TargetSelection = plan.selections[i] if i < plan.selections.size() else null
		if selection == null and steps[i].mode == Enums.TargetMode.SELF:
			continue
		reason = check_step(run, caster, skill, i, selection)
		if not reason.is_empty():
			return reason
	# BE phase B2 (GDD §8.5 step 3, §8.10): a hero's self-centred offensive area with no hostile in it is refused for
	# free (Cleave never wastes a turn). Monsters keep DD's rule.
	reason = _check_empty_area(run, caster, skill)
	if not reason.is_empty():
		return reason
	var ctx := EffectContext.new(run, caster, skill, plan, from_item)
	for effect: SkillEffect in skill.effects:
		if effect == null:
			continue
		reason = effect.check(ctx)
		if not reason.is_empty():
			return reason
	return ""


## The pre-targeting subset (availability, mana, cooldown), checked before targeting starts (G18): "" or the reason.
## The basic attack is always available (skills spec §3.11).
static func check_ready(run: RunSession, caster: Entity, skill: SkillDef) -> String:
	if skill == null:
		return SkillText.NOTHING_TO_CAST
	var reason := _check_caster(caster)
	if not reason.is_empty():
		return reason
	if caster.skills == null or not caster.skills.is_available(skill):
		return _unavailable(caster, skill)
	if skill.mana_cost > 0:
		var have := _mana_of(caster)
		if have < float(skill.mana_cost):
			# The mana is cut, never rounded, to one decimal (as ItemUse words an item's cost), so a refusal can never
			# read "needs 5, you have 5" for 4.96 mana.
			return "Not enough mana: %s needs %d, you have %s." % [SkillText.skill_name(skill), skill.mana_cost,
				Num.fmt(floorf(have * 10.0) / 10.0)]
	var left := caster.skills.cooldown_left(skill, round_of(run))
	if left > 0:
		return "%s is cooling down: %d more %s." % [SkillText.skill_name(skill), left, "turn" if left == 1 else "turns"]
	return ""


## Proposed: the per-step rules only (range, line of sight, an aim on walkable terrain, the melee corner rule, entity
## presence, predicate, faction) for step [param step_index] of [param skill] chosen as [param selection];
## RunQueries.targeting marks valid targets with it. A SELF step always passes; an aimed step without a selection
## needs a target.
static func check_step(run: RunSession, caster: Entity, skill: SkillDef, step_index: int,
		selection: TargetSelection) -> String:
	if skill == null:
		return SkillText.NOTHING_TO_CAST
	var target_step := TargetResolver.step_of(skill, step_index)
	if target_step == null:
		return "Too many targets."
	var reason := _check_caster(caster)
	if not reason.is_empty():
		return reason
	if target_step.mode == Enums.TargetMode.SELF:
		return ""
	if selection == null:
		return SkillText.NEEDS_TARGET
	var aim := selection.aim
	reason = _check_aim_rules(run, caster, target_step, aim)
	if not reason.is_empty():
		return reason
	var dfloor := run.current_floor
	match target_step.mode:
		Enums.TargetMode.ENTITY:
			if TargetResolver.cells(skill, step_index, aim, dfloor, caster.cell).size() <= 1:
				return _check_single_target(run, caster, skill, step_index, target_step, selection)
		Enums.TargetMode.CELL, Enums.TargetMode.DIRECTION:
			if target_step.predicate != null and not target_step.predicate.accepts_cell(aim, caster, run):
				return target_step.predicate.refusal()
	return ""


## Proposed addition (M10 integration): the aim rules of [method check_step] alone, the ones that depend only on the
## aimed cell: the aim on the floor, the Chebyshev range, line of sight when the step needs it, walkable terrain and the
## melee corner rule (G13), in check_step's order and with its texts; "" for a SELF step. No entity is asked for, so
## RunQueries.targeting marks with it every cell the player may aim the step at, and its overlay can never show a cell
## that the validator refuses for the cell itself (UI_DESIGN 7.3, Appendix B.6).
static func check_aim(run: RunSession, caster: Entity, skill: SkillDef, step_index: int, aim: Vector2i) -> String:
	if skill == null:
		return SkillText.NOTHING_TO_CAST
	var target_step := TargetResolver.step_of(skill, step_index)
	if target_step == null:
		return "Too many targets."
	var reason := _check_caster(caster)
	if not reason.is_empty():
		return reason
	if target_step.mode == Enums.TargetMode.SELF:
		return ""
	return _check_aim_rules(run, caster, target_step, aim)


## Proposed addition: the round cooldowns compare against: the turn system's round index (0 without one).
static func round_of(run: RunSession) -> int:
	if run == null or run.turns == null:
		return 0
	return run.turns.round_index


# The cell rules of an aimed [param target_step] at [param aim] for [param caster] (check_step and check_aim): the aim
# on the floor, the range, line of sight, walkable terrain (a wall is never an aim), the melee corner rule.
static func _check_aim_rules(run: RunSession, caster: Entity, target_step: TargetStep, aim: Vector2i) -> String:
	var dfloor := run.current_floor if run != null else null
	if dfloor == null or not dfloor.in_bounds(aim):
		return SkillText.CANT_AIM
	var distance := Dir8.chebyshev(caster.cell, aim)
	var reach := maxi(target_step.max_range, 0)
	if distance > reach:
		return "Out of range (%d, max %d)." % [distance, reach]
	if target_step.requires_los and not LineOfSight.visible(dfloor, caster.cell, aim):
		return SkillText.NO_LINE_OF_SIGHT
	if not dfloor.is_walkable(aim):
		return SkillText.AIM_AT_WALL
	if reach <= 1 and Dir8.is_adjacent(caster.cell, aim) and not dfloor.corner_ok(caster.cell, aim):
		return "You can't reach around the corner."
	return ""


# A living caster; "" or the reason.
static func _check_caster(caster: Entity) -> String:
	if caster == null:
		return "Nobody can cast that."
	if not caster.is_alive():
		return "You can't act now."
	return ""


# A single-target ENTITY step: an accepted entity on the aim, and the picked one (if any) still there and valid. A
# picked target that is alive but has left the aimed cell is "out of reach" (UI_DESIGN 6.12, the buffered cast at a
# Goblin that moved), whether the cell is now empty or holds someone else; a dead one, or one still on the cell but no
# longer acceptable, gets the step's own refusal.
static func _check_single_target(run: RunSession, caster: Entity, skill: SkillDef, step_index: int,
		target_step: TargetStep, selection: TargetSelection) -> String:
	var targets := TargetResolver.entities(run, caster, skill, step_index, selection.aim)
	for picked_id: int in selection.entity_ids:
		var found := false
		for e: Entity in targets:
			if e.id == picked_id:
				found = true
				break
		if found:
			continue
		var picked := run.registry.get_entity(picked_id) if run.registry != null else null
		if picked == null or not picked.is_alive() or picked.cell == selection.aim:
			return _refusal(skill, target_step)
		if SkillText.is_player(run, picked):
			return "You are out of reach."
		return "%s is out of reach." % SkillText.subject(run, picked)
	if targets.is_empty():
		return _refusal(skill, target_step)
	return ""


# The refusal of a step with no acceptable entity: its predicate's, else the faction rule's.
static func _refusal(skill: SkillDef, target_step: TargetStep) -> String:
	if target_step.predicate != null:
		return target_step.predicate.refusal()
	return SkillText.NEEDS_TARGET if skill.is_offensive() else SkillText.NEEDS_ALLY


# "Fireball is not available." plus a hint when an item in the caster's bag would grant it (UI_DESIGN 6.12).
static func _unavailable(caster: Entity, skill: SkillDef) -> String:
	var skill_text := SkillText.skill_name(skill)
	if caster.inventory != null:
		for stack: ItemStack in caster.inventory.slots:
			if stack == null or stack.def == null:
				continue
			var equip := stack.def.equippable()
			if equip != null and equip.granted_skills.has(skill):
				return "%s is not available: equip the %s." % [skill_text, stack.def.display_name]
	return "%s is not available." % skill_text


# The caster's current mana (0 without mana).
static func _mana_of(caster: Entity) -> float:
	if caster.stats == null or caster.stats.mana == null:
		return 0.0
	return caster.stats.mana.current


## BE phase B2 (GDD §8.5 step 3): the refusal of a hero's self-centred offensive area holding no target.
const NO_ENEMY_IN_REACH := "No enemy in reach."


# BE phase B2: [constant NO_ENEMY_IN_REACH] when [param caster] is the hero's faction and [param skill] is an offensive
# area centred on its caster (a SELF first step with an area) whose cells hold no target; "" otherwise.
static func _check_empty_area(run: RunSession, caster: Entity, skill: SkillDef) -> String:
	if caster == null or caster.faction != Enums.Faction.PLAYER or not skill.is_offensive() or skill.aoe == null:
		return ""
	var first := TargetResolver.step_of(skill, 0)
	if first == null or first.mode != Enums.TargetMode.SELF:
		return ""
	if TargetResolver.entities(run, caster, skill, 0, caster.cell).is_empty():
		return NO_ENEMY_IN_REACH
	return ""
