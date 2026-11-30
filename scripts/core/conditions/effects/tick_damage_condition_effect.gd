class_name TickDamageConditionEffect
extends ConditionEffect
## Damage over time (Burn, Poisoned): each tick of a living host deals (flat + pct x max HP) x stacks of
## [member element] damage as an [code]is_dot[/code] request, with no crit and no RNG draw, while the victim's
## hooks (the gold ward, Guarded) and resistance still apply (combat_stats spec §2.25, §3.9). With no re-application,
## N stacks of flat f deal f x N(N+1)/2 in total. The request carries the instance's applier as its attacker, so a
## DoT kill and the log are attributed (README E13), and the condition itself for the log line and the cause of death.
##
## Changed (DECISIONS AT6, amending wave 5's G7 rule): the tick is scaled by its applier's bonus for the attribute the
## instance recorded (ConditionInstance.scaling: the resolved attribute of the skill or strike that applied it;
## CombatFormulas.scaling), read from the applier at each tick, so the hero's Burn grows with Intellect as its
## Fireball does and a Poison Arrow's poison with Dexterity. Enemies have no attributes, so their burns and poisons are
## unchanged; a condition applied by nothing that scales (NONE) never grows.

## Damage element; null means no resistance applies.
@export var element: ElementDef
## Flat damage per stack per tick.
@export var flat_per_stack: float = 0.0
## Fraction of the host's max HP dealt per stack per tick (0.1 = 10 %).
@export_range(0.0, 1.0, 0.001) var pct_max_hp_per_stack: float = 0.0


## Submits the tick's damage when it is above 0; a dead host takes none.
func on_tick(inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	if inst == null or host == null or not host.is_combatant() or run == null or run.damage == null:
		return
	var amount := tick_amount(inst, host, run)
	if not (amount > 0.0):
		return
	var req := DamageRequest.make(inst.source_id, host.id, amount, element)
	req.is_dot = true
	req.source_condition = inst.def
	run.damage.apply(req)


## Proposed: the damage of one tick at [param stacks] stacks on a host whose maximum HP is [param max_hp] (before
## the applier's attribute bonus, the host's hooks and resistance).
func amount_for(stacks: int, max_hp: float) -> float:
	return (flat_per_stack + pct_max_hp_per_stack * max_hp) * float(stacks)


## Proposed (wave 5): the damage the next tick of [param inst] deals to [param host] before the host's hooks and
## resistance: [method amount_for] at the instance's stacks times 1 + its applier's bonus ([method scaling_of]).
## Tooltips may show it as the "next turn" number.
func tick_amount(inst: ConditionInstance, host: Entity, run: RunSession) -> float:
	if inst == null or host == null or host.stats == null or host.stats.hp == null:
		return 0.0
	return amount_for(inst.stacks, host.stats.hp.maximum()) * (1.0 + scaling_of(inst, run))


## Proposed (wave 5; changed by AT6): the bonus of [param inst]'s applier for the instance's attribute as a fraction
## (0.24 = +24 %, CombatFormulas.scaling): the hero's Intellect for a spell's Burn; 0 for an applier without
## attributes (every enemy), one no longer in the run, no applier, or an instance that scales with nothing.
func scaling_of(inst: ConditionInstance, run: RunSession) -> float:
	if inst == null or inst.source_id == 0 or run == null or run.registry == null:
		return 0.0
	var applier := run.registry.get_entity(inst.source_id)
	if applier == null:
		return 0.0
	return CombatFormulas.scaling(applier, inst.scaling)


## Tooltip line, e.g. "Takes 2 Fire per stack at the start of each turn: 4 next turn." ("" when it deals nothing).
## The per-stack rule before any attribute bonus; [method tick_amount] gives an instance's real next tick.
func describe(stacks: int) -> String:
	var parts := PackedStringArray()
	if flat_per_stack > 0.0:
		parts.append(Num.fmt(flat_per_stack))
	if pct_max_hp_per_stack > 0.0:
		parts.append(Num.fmt_pct(pct_max_hp_per_stack, 1) + " of max HP")
	if parts.is_empty():
		return ""
	var what := " + ".join(parts)
	if element != null:
		what += " " + CombatText.def_name(element)
	var line := "Takes %s per stack at the start of each turn" % what
	if stacks > 0 and pct_max_hp_per_stack <= 0.0:
		line += ": %s next turn" % Num.fmt(flat_per_stack * float(stacks))
	return line + "."
