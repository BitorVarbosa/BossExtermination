class_name StatModifierConditionEffect
extends ConditionEffect
## A stat modifier while the condition lasts (Weakened -1 Attack per stack, Enraged +4 Attack; combat_stats spec
## §2.26, §3.10): [member value_per_stack] x stacks of [member mod_type], re-set on every stack change and removed
## on expiry. Its source is unique per (instance, effect) and a re-stack is one batched change, so a max-HP
## modifier never drains current HP (fixing README E9, E10).
##
## A Stat treats an added modifier as immutable, so a re-stack replaces it: the old modifier is removed and the new
## one added inside Stat.batch(), which notifies once with the net result; a pool bound to the stat (BoundedValue)
## therefore never sees the temporary lower maximum. A missing stat is created at its default base (Unity's
## GetOrCreate). With 0 stacks no modifier exists.

## The stat modified.
@export var stat: StatDef
## Modifier value per stack (negative for debuffs).
@export var value_per_stack: float = 0.0
## Modifier type (also its default sort order, Kryzarel model).
@export var mod_type: Enums.StatModType = Enums.StatModType.FLAT


## Adds the modifier for the instance's stacks (nothing at 0 stacks: on_stacks_changed follows).
func on_apply(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	_restack(inst, host)


## Replaces the modifier with one for the new stack count, as one batched stat change.
func on_stacks_changed(inst: ConditionInstance, host: Entity, _run: RunSession, _old_stacks: int) -> void:
	_restack(inst, host)


## Removes the modifier.
func on_expire(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if stat == null or inst == null or host == null or host.stats == null or not host.stats.has_stat(stat):
		return
	host.stats.stat(stat).remove_all_from_source(inst.source_for(self))


## Tooltip line in the three modifier forms of UI_DESIGN 5.5 (P14), as gear writes them: flat "-2 Attack", additive
## percent "+20% Strength", multiplicative "×1.2 Strength".
func describe(stacks: int) -> String:
	if stat == null:
		return ""
	var total := value_per_stack * float(maxi(stacks, 1))
	var amount_text: String
	match mod_type:
		Enums.StatModType.PERCENT_ADD:
			amount_text = Num.fmt_signed(total * 100.0, 1) + "%"
		Enums.StatModType.PERCENT_MULT:
			amount_text = "×" + Num.fmt(1.0 + total, 2)
		_:
			amount_text = Num.fmt_signed(total)
	return "%s %s" % [amount_text, CombatText.def_name(stat)]


# One batched replacement: remove this (instance, effect)'s modifier, then add the one for the current stacks.
func _restack(inst: ConditionInstance, host: Entity) -> void:
	if stat == null or inst == null or host == null or host.stats == null:
		return
	if inst.stacks <= 0 and not host.stats.has_stat(stat):
		return
	var target := host.stats.stat(stat)
	var source := inst.source_for(self)
	var amount := value_per_stack * float(inst.stacks)
	var add_new := inst.stacks > 0 and amount != 0.0
	var modifier_type := mod_type
	var replace := func() -> void:
		target.remove_all_from_source(source)
		if add_new:
			target.add_modifier(StatModifier.new(amount, modifier_type, source))
	target.batch(replace)
