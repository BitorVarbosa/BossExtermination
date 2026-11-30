class_name RogueBehavior
extends CompanionBehavior
## The Rogue's rule table (DECISIONS GU8, GU25): Vanish when it is hurt with an enemy adjacent; it fights the nearest
## enemy that stands beside another party member (a flanked one, FlankDamageEffect.flanked), else the nearest. Against
## a flanked target Backstab comes first, then Venom Sting; otherwise Venom Sting on a target not yet Poisoned, then
## Backstab.

## Proposed: the HP fraction at or below which Vanish is used with an enemy adjacent.
const VANISH_AT := 0.5

@export var backstab: SkillDef
@export var venom_sting: SkillDef
@export var vanish: SkillDef


## Addition (DECISIONS MS3): the Rogue's rules in words.
func own_usage(skill: SkillDef) -> String:
	if skill == vanish:
		return "at %d %% HP or less with an enemy beside it." % roundi(VANISH_AT * 100.0)
	if skill == backstab:
		return "first, on an enemy that stands beside another party member; else after Venom Sting."
	if skill == venom_sting:
		return "on the enemy it fights, if not poisoned yet (after Backstab on a flanked one)."
	return ""


func support(brain: CompanionBrain) -> Action:
	if vanish == null or brain.adjacent_enemies().is_empty() or brain.health_fraction() > VANISH_AT:
		return null
	if brain.can_use_self(vanish) and not brain.self_buffs_maxed(vanish):
		return brain.cast_self(vanish)
	return null


func fight(brain: CompanionBrain, targets: Array[Entity]) -> Action:
	var flanked: Array[Entity] = []
	for e: Entity in targets:
		if FlankDamageEffect.flanked(brain.run, brain.self_entity, e):
			flanked.append(e)
	var pick := brain.nearest(flanked)
	if pick == null:
		pick = brain.nearest(targets)
	return brain.fight_target(pick) if pick != null else null


func preferred_attacks(brain: CompanionBrain, target: Entity) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var sting_first := venom_sting != null and not brain.has_condition_from(target, venom_sting)
	if FlankDamageEffect.flanked(brain.run, brain.self_entity, target):
		if backstab != null:
			out.append(backstab)
		if sting_first:
			out.append(venom_sting)
		return out
	if sting_first:
		out.append(venom_sting)
	if backstab != null:
		out.append(backstab)
	return out
