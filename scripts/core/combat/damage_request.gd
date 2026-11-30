class_name DamageRequest
extends RefCounted
## One queued unit of damage (ARCHITECTURE §7.3). Entities are referenced by id and re-resolved when the request is
## processed, so a victim that died earlier in the same drain makes it a no-op (combat_stats spec §2.4, §3.1 step 0).
## One flat record replaces Unity's Damage + AttackContext + DamageFlags trio. A request is data: the pipeline never
## changes it (the stages work on a DamageContext), so a hook cannot alias a queued request.

## Id of the attacking entity; 0 = none (push collisions without a pusher). A condition tick carries the entity that
## applied the condition, for attribution only (README E13): ticks skip the attacker's will_deal hooks.
var attacker_id: int = 0
## Id of the victim.
var victim_id: int = 0
## Damage before crit, hooks and resistance (effects scale it with CombatFormulas.outgoing first).
var amount: float = 0.0
## Element: resistances and the number colour; null = none (no resistance).
var element: ElementDef
## True when this hit may crit.
var can_crit: bool = false
## Crit probability (0..1); the roll draws once from the combat stream only when 0 < chance < 1.
var crit_chance: float = 0.0
## Multiplier applied on a crit (floored at 1).
var crit_multiplier: float = 2.0
## A condition tick (damage over time).
var is_dot: bool = false
## Push collision damage.
var is_push: bool = false
## A basic attack (bump or weapon strike), the only damage the Attack stat applies to (DECISIONS G7).
var is_basic: bool = false
## Skips the crit roll and resistance (the victim's hooks still run).
var true_damage: bool = false
## The skill that caused it; null for ticks and collisions.
var source_skill: SkillDef
## Proposed: the condition whose tick this is (TickDamageConditionEffect sets it), for the log line and the cause of
## death; null otherwise.
var source_condition: ConditionDef
## Addition (DECISIONS SM7): the passive whose reaction this is (Thorns' damage back), for the log line; null otherwise.
var source_passive: PassiveDef
## Addition (DECISIONS FR11, FR12): the trap whose cut this is (a blade trap: no attacker), for the cause of death and
## the death recap; null otherwise.
var source_trap: TrapDef


## Proposed: a request of [param p_amount] [param p_element] damage from [param p_attacker_id] to
## [param p_victim_id]; the other fields keep their defaults.
static func make(p_attacker_id: int, p_victim_id: int, p_amount: float, p_element: ElementDef) -> DamageRequest:
	var req := DamageRequest.new()
	req.attacker_id = p_attacker_id
	req.victim_id = p_victim_id
	req.amount = p_amount
	req.element = p_element
	return req
