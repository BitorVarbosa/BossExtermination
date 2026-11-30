class_name ApplyConditionEffect
extends SkillEffect
## Adds condition stacks (Burn, Poisoned, Weakened, Guarded, Enraged) to each living step-0 target, or to the caster
## only (skills spec §2.25.4). ConditionsComponent.apply() records the popup with the display name, the condition's
## colour and the resulting stacks (ARCHITECTURE §7.4, fixing README E15). It is listed after the damage effect, so
## a target killed by the hit gets nothing. The caster is the recorded source.

## Condition applied; null makes the effect a no-op.
@export var condition: ConditionDef
## Stacks added per application (the total is capped at [member ConditionDef.max_stacks]); at least 1.
@export_range(1, 10, 1, "or_greater") var stacks: int = 1
## True: apply to the caster only and ignore the targets (Guard, Enrage).
@export var apply_to_caster: bool = false


## Applies [member stacks] of [member condition] to the caster or to each living target, with the caster as the
## recorded source; a guild member whose trait refuses the condition (Steady: never Taunted, GU9) is skipped.
func apply(ctx: EffectContext) -> void:
	if condition == null or ctx.caster == null:
		return
	var count := maxi(stacks, 1)
	# DECISIONS AT6: a damage over time it leaves scales with the attribute the skill resolved to, read at each tick.
	var scaling := CombatFormulas.resolve(ctx.caster, ctx.skill)
	if apply_to_caster:
		_apply_to(ctx.caster, count, ctx.caster.id, scaling)
		return
	for target: Entity in ctx.step_targets(0):
		if ctx.run != null and ctx.run.party != null and ctx.run.party.refuses_condition(target, condition):
			continue
		_apply_to(target, count, ctx.caster.id, scaling)


## Proposed addition: true when the condition is harmful and goes on the targets (a curse is an attack: the AI may
## pick it and its default targets are the other factions, DECISIONS G16); a buff, or anything on the caster, is not.
func is_offensive() -> bool:
	return condition != null and condition.is_harmful and not apply_to_caster


## Tooltip line (UI_DESIGN 5.6.2): "Applies Burn ×2." for a condition put on the targets; for a self-buff, the
## condition and what it does, from its effects' own lines: "Guarded ×5: each hit taken is reduced by 1 per stack."
## ("Applies Guarded ×5 to the caster." when its effects describe nothing).
func describe() -> String:
	return _line("the caster")


## [method describe] for [param caster]: a self-buff without effect lines names it ("Applies Guarded ×5 to you." for
## the player, "... to itself." otherwise).
func describe_for(_skill: SkillDef, caster: Entity) -> String:
	var is_player := caster != null and caster.faction == Enums.Faction.PLAYER
	return _line("you" if is_player else "itself")


func _apply_to(e: Entity, count: int, source_id: int, scaling: int) -> void:
	if e == null or not e.is_alive() or e.conditions == null:
		return
	e.conditions.apply(condition, count, source_id, scaling)


func _line(caster_text: String) -> String:
	if condition == null:
		return ""
	var applied := _applied_line()
	if not applied.is_empty():
		return applied + "."
	var condition_name := condition.display_name if not condition.display_name.is_empty() else String(condition.id)
	var head := "%s ×%d" % [condition_name, maxi(stacks, 1)]
	if not apply_to_caster:
		return "Applies %s." % head
	var clauses := _condition_clauses()
	if clauses.is_empty():
		return "Applies %s to %s." % [head, caster_text]
	return "%s: %s." % [head, clauses]


# Addition (UI_DESIGN 28.4): the whole line when every effect of the condition gives one (ConditionEffect.applied_line:
# "Resist Fire 25% · 5 turns", "Frozen 2 turns (monsters only)"), joined with "; "; else "".
func _applied_line() -> String:
	var parts := PackedStringArray()
	for effect: ConditionEffect in condition.effects:
		if effect == null:
			continue
		var text := effect.applied_line(condition, maxi(stacks, 1))
		if text.is_empty():
			return ""
		parts.append(text)
	return "; ".join(parts)


# What the condition does, from its effects' describe() at no particular stack count (the per-stack rule, never a
# "now" total): the non-empty lines without their full stops, joined with "; ", the first letter lower-cased.
func _condition_clauses() -> String:
	var parts := PackedStringArray()
	for effect: ConditionEffect in condition.effects:
		if effect == null:
			continue
		var text := effect.describe(0).strip_edges()
		if text.ends_with("."):
			text = text.left(-1)
		if not text.is_empty():
			parts.append(text)
	if parts.is_empty():
		return ""
	var joined := "; ".join(parts)
	return joined.left(1).to_lower() + joined.substr(1)
