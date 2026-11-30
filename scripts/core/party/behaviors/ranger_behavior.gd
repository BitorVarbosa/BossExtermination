class_name RangerBehavior
extends CompanionBehavior
## The Ranger's rule table (DECISIONS GU8, GU25): it shoots the enemy with the lowest HP in reach, keeping 3 to 5 cells
## away; Volley when it catches two or more enemies and no ally, Poison Arrow on a target not yet poisoned, Aimed Shot,
## then its bow's Shoot.

@export var volley: SkillDef
@export var poison_arrow: SkillDef
@export var aimed_shot: SkillDef


func fight(brain: CompanionBrain, targets: Array[Entity]) -> Action:
	var pick := brain.lowest_health_in_reach(targets)
	if pick == null:
		return null
	if volley != null and brain.can_use_at(volley, pick.cell) and brain.area_catches(volley, pick.cell) >= 2:
		return brain.cast_at(volley, pick.cell)
	return brain.fight_target(pick)


func keeps_range(_brain: CompanionBrain) -> bool:
	return true


## Addition (DECISIONS MS3): it fights from range, as [method keeps_range].
func fights_from_range(_archetype: CompanionArchetypeDef) -> bool:
	return true


## Addition (MS3): the Ranger's rules in words.
func own_usage(skill: SkillDef) -> String:
	if skill == volley:
		return "when it catches 2 or more enemies and no ally."
	if skill == poison_arrow:
		return "first, at the enemy it shoots, if not poisoned yet."
	if skill == aimed_shot:
		return "at the enemy with the lowest health in reach."
	return ""


func preferred_attacks(brain: CompanionBrain, target: Entity) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if poison_arrow != null and not brain.has_condition_from(target, poison_arrow):
		out.append(poison_arrow)
	if aimed_shot != null:
		out.append(aimed_shot)
	return out
