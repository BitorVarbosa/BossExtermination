class_name CastExecutor
extends RefCounted
## Runs a validated cast (ARCHITECTURE §7.6): records a CAST visual for a non-basic skill (the cast pulse, self cast and
## blast burst beats of UI_DESIGN 8.2; a basic attack's LUNGE is its own beat), spends the mana and starts the cooldown
## (not for item casts, DECISIONS G3, G11), then runs every effect in order with one EffectContext inside a balanced
## recorder cast scope
## (begin_cast / end_cast in every path), so impact visuals nest under the cast's motion (§6.2). It never validates.
## The spend comes first, so it holds even when the effects find nothing (skills spec S-57); the mana and cooldown
## changes reach the HUD through the components' signals (the run records MANA centrally). A cast's hits share one
## message-log line (DamageService merges them, UI_DESIGN 8.5 rule 5), and the executor ends that line with the cast,
## so a second cast of the same skill by the same caster in one round logs its own line instead of vanishing into
## the first one's.


## Executes [param plan] for [param caster]. Only call it after CastValidator.validate returned "" for the same
## arguments; [param from_item] skips the mana and cooldown spend (G11).
static func execute(run: RunSession, caster: Entity, plan: CastPlan, from_item: bool) -> void:
	if run == null or caster == null or plan == null or plan.skill == null:
		push_error("CastExecutor.execute: a cast needs a run, a caster and a plan with a skill")
		return
	var skill := plan.skill
	var ctx := EffectContext.new(run, caster, skill, plan, from_item)
	var recorder := run.recorder
	if recorder != null and not skill.is_basic:
		var cast := VisualEvent.cast(caster.id, caster.cell, ctx.aim(0), skill.id, skill.cast_color, _picked_id(plan),
			from_item)
		# DECISIONS JU5: the cast sound follows the skill's element.
		cast.element = VisualFacts.element_of(skill)
		recorder.emit(cast)
	if not from_item:
		_spend(run, caster, skill)
	ctx.crit_chance = CombatFormulas.crit_chance(caster, skill)
	ctx.crit_multiplier = CombatFormulas.crit_multiplier(caster, skill)
	# DECISIONS AT9: from here on, a target the effects reach may dodge (EffectContext.dodged).
	ctx.executing = true
	var impact_cells: Array[Vector2i] = []
	if skill.impact != null:
		impact_cells = _impact_cells(ctx, caster)
	if recorder != null:
		recorder.begin_cast()
	# GDScript has no exceptions: a failing effect returns early, the loop goes on and the scope still closes.
	for effect: SkillEffect in skill.effects:
		if effect != null:
			effect.apply(ctx)
	if run.damage != null:
		run.damage.end_log_group()
	if recorder != null:
		recorder.end_cast()
		# DECISIONS CU19, ARCHITECTURE §35.4: the impact sprite's cells, after the cast's damage events (item casts too).
		if not impact_cells.is_empty():
			var impact := VisualEvent.impact(caster.id, skill.id, impact_cells)
			impact.element = VisualFacts.element_of(skill)
			recorder.emit(impact)


# The cells of step 0's area as the cast starts (from the caster's cell: lines and cones), without the caster's own.
static func _impact_cells(ctx: EffectContext, caster: Entity) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in ctx.aoe_cells(0):
		if c != caster.cell:
			out.append(c)
	return out


# The entity step 0 of [param plan] picked, or 0 (a cell aim, a SELF skill).
static func _picked_id(plan: CastPlan) -> int:
	if plan.selections.is_empty() or plan.selections[0] == null or plan.selections[0].entity_ids.is_empty():
		return 0
	return plan.selections[0].entity_ids[0]


# The direct cast's cost: the skill's mana (validated beforehand) and its cooldown from this round (G3).
static func _spend(run: RunSession, caster: Entity, skill: SkillDef) -> void:
	if skill.mana_cost > 0 and caster.stats != null and caster.stats.mana != null:
		if not caster.stats.mana.try_spend(float(skill.mana_cost)):
			push_warning("CastExecutor: %s could not pay %d mana for %s (it was not validated)"
				% [caster.display_name(), skill.mana_cost, SkillText.skill_name(skill)])
	if caster.skills != null:
		caster.skills.start_cooldown(skill, CastValidator.round_of(run))
