class_name DamageReductionConditionEffect
extends ConditionEffect
## Guard's damage reduction (DECISIONS G8, fixing README E2): while present, every hit the host takes loses
## [member flat_per_stack] per stack, through a WILL_TAKE handler in the MODIFY band (before resistance; a hit never
## goes below 0). It is deterministic, so DamageService.preview() includes it (ARCHITECTURE §7.3). The handler reads
## the instance's live stacks, adds what it removed to DamageContext.absorbed (the "Guard -N" caption, "Blocked" and
## the log line) and is tagged with the instance's source, so the expiry removes exactly it.

## Damage removed from each incoming hit per stack.
@export var flat_per_stack: float = 1.0


## Registers this instance's WILL_TAKE modify handler on the host's hooks.
func on_apply(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if inst == null or host == null or host.hooks == null:
		return
	host.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.MODIFY, _on_will_take.bind(inst), inst.source_for(self))


## Removes this instance's handler.
func on_expire(inst: ConditionInstance, host: Entity, _run: RunSession) -> void:
	if inst == null or host == null or host.hooks == null:
		return
	host.hooks.remove_source(inst.source_for(self))


## Tooltip line, e.g. "Each hit taken is reduced by 1 per stack: -5 now."
func describe(stacks: int) -> String:
	var line := "Each hit taken is reduced by %s per stack" % Num.fmt(flat_per_stack)
	if stacks > 0:
		line += ": -%s now" % Num.fmt(reduction_for(stacks))
	return line + "."


## Proposed: the damage removed from one hit at [param stacks] stacks, shared by the hook handler and the damage
## preview.
func reduction_for(stacks: int) -> float:
	return maxf(0.0, flat_per_stack) * float(maxi(stacks, 0))


# The MODIFY handler: cuts the incoming amount by the current reduction, never below 0.
func _on_will_take(ctx: Object, inst: ConditionInstance) -> void:
	var damage := ctx as DamageContext
	if damage == null or damage.cancelled or not (damage.amount > 0.0):
		return
	var cut := minf(damage.amount, reduction_for(inst.stacks))
	if cut <= 0.0:
		return
	damage.amount -= cut
	damage.absorbed += cut
