class_name ResistConditionEffect
extends ConditionEffect
## A resistance while the condition lasts (DECISIONS CU22, CU23; ARCHITECTURE §35.3): Resist Fire, Insulated,
## Vulnerable. [member fraction_per_stack] × stacks is added to the host's resistance to [member element] (negative:
## a weakness), as a FLAT modifier on the host's resistance stat (StatsComponent.resistance_stat), re-set on every
## stack change and removed on expiry, like StatModifierConditionEffect. Resistances add up and the pipeline clamps
## their sum to [-1, 1] (StatsComponent.resistance), so the preview and the hit agree.

## The element resisted; null does nothing.
@export var element: ElementDef
## Resistance per stack (0.05 = 5 %; negative for a weakness).
@export var fraction_per_stack: float = 0.0


## Adds the modifier for the instance's stacks.
func on_apply(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	_restack(inst, host)


## Replaces the modifier with one for the new stack count.
func on_stacks_changed(inst: ConditionInstance, host: Entity, _run: RunSession, _old_stacks: int) -> void:
	_restack(inst, host)


## Removes the modifier.
func on_expire(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if element == null or inst == null or host == null or host.stats == null:
		return
	host.stats.resistance_stat(element).remove_all_from_source(inst.source_for(self))


## "Resist Fire 5% per stack" (stacks 0: the rule) or "Resist Fire 25%" (the total at [param stacks]); a weakness
## reads "Weak to Fire ...".
func describe(stacks: int) -> String:
	if element == null:
		return ""
	if stacks <= 0:
		return "%s %s per stack" % [_head(), Num.fmt_pct(absf(fraction_per_stack), 1)]
	return "%s %s" % [_head(), Num.fmt_pct(absf(fraction_per_stack) * float(stacks), 1)]


## "Resist Fire 25% · 5 turns" (UI_DESIGN 28.4): the strength at [param stacks] and how long it lasts.
func applied_line(def: ConditionDef, stacks: int) -> String:
	if element == null:
		return ""
	return "%s%s" % [describe(stacks), ConditionEffect.turns_suffix(def, stacks)]


func _head() -> String:
	return ("Weak to %s" if fraction_per_stack < 0.0 else "Resist %s") % CombatText.def_name(element)


func _restack(inst: ConditionInstance, host: Entity) -> void:
	if element == null or inst == null or host == null or host.stats == null:
		return
	var target := host.stats.resistance_stat(element)
	var source := inst.source_for(self)
	var amount := fraction_per_stack * float(inst.stacks)
	var add_new := inst.stacks > 0 and amount != 0.0
	var replace := func() -> void:
		target.remove_all_from_source(source)
		if add_new:
			target.add_modifier(StatModifier.new(amount, Enums.StatModType.FLAT, source))
	target.batch(replace)
