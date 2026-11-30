class_name TickHealConditionEffect
extends ConditionEffect
## Regenerating (DECISIONS CU22; ARCHITECTURE §35.3): at each of its host's ticks the host heals
## [member flat_per_stack] × stacks (before the tick takes a stack, so N stacks heal f × N(N+1)/2 in all, a damage over
## time's mirror). A NUMBER "+N" shows the HP actually gained; a heal that restores nothing records nothing.

## HP healed per stack at each tick.
@export var flat_per_stack: float = 0.0
# Gains below this are float noise.
const _EPSILON := 0.0001


## Heals the host for the instance's stacks.
func on_tick(inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	if inst == null or host == null or not host.is_combatant() or host.stats.hp == null:
		return
	var gained := host.stats.hp.heal(flat_per_stack * float(inst.stacks))
	if gained > _EPSILON and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.number(host.id, host.cell, gained, HealEffect.DEFAULT_COLOR, &"", false, "+"))


## "Heals 1 per stack at the start of each turn: 5 next turn." (the rule; with [param stacks], the next tick).
func describe(stacks: int) -> String:
	var line := "Heals %s per stack at the start of each turn" % Num.fmt(flat_per_stack)
	if stacks > 0:
		line += ": %s next turn" % Num.fmt(flat_per_stack * float(stacks))
	return line + "."


## "Heals 5 a turn · 5 turns" (UI_DESIGN 28.4): the first tick's heal at [param stacks] and how long it lasts.
func applied_line(def: ConditionDef, stacks: int) -> String:
	return "Heals %s a turn%s" % [Num.fmt(flat_per_stack * float(maxi(stacks, 1))),
		ConditionEffect.turns_suffix(def, stacks)]
