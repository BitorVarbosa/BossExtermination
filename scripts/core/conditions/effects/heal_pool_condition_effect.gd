class_name HealPoolConditionEffect
extends ConditionEffect
## Nourished's heal over time (GDD §7.11, §9.10; BE phase B2): at each of its host's ticks, before the tick takes a
## stack, the host heals the instance's pool ÷ its stacks (the turns left), so the pool is spread evenly; the share is
## taken from the pool whether or not it all lands (overheal is lost). Damage never interrupts it, cleanses never
## remove it (Nourished is not harmful), and it never scales with Willpower. A NUMBER "+N" shows the HP gained; a heal
## that restores nothing records nothing. NourishEffect fills the pool.

# Gains below this are float noise.
const _EPSILON := 0.0001


## Heals the host a share of the pool.
func on_tick(inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	if inst == null or host == null or not host.is_combatant() or host.stats.hp == null or inst.stacks <= 0:
		return
	var share := share_of(inst)
	inst.pool = maxf(0.0, inst.pool - share)
	if share <= _EPSILON:
		return
	var gained := host.stats.hp.heal(share)
	if gained > _EPSILON and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.number(host.id, host.cell, gained, HealEffect.DEFAULT_COLOR, &"", false, "+"))


## The pool is spent: nothing is left to heal.
func on_expire(inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	if inst != null:
		inst.pool = 0.0


## The heal of [param inst]'s next tick: its pool ÷ its stacks (0 without stacks).
static func share_of(inst: ConditionInstance) -> float:
	if inst == null or inst.stacks <= 0:
		return 0.0
	return inst.pool / float(inst.stacks)


## "Heals its food over the turns left." (the rule; a live instance's numbers come from [method share_of]).
func describe(stacks: int) -> String:
	if stacks > 0:
		return "Heals what you ate over the next %s." % SkillText.turns(stacks)
	return "Heals what you ate over the turns left."


## "Heals over 5 turns" (UI_DESIGN 28.4).
func applied_line(def: ConditionDef, stacks: int) -> String:
	return "Heals over time%s" % ConditionEffect.turns_suffix(def, stacks)
