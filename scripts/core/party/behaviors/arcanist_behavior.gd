class_name ArcanistBehavior
extends CompanionBehavior
## The Arcanist's rule table (DECISIONS GU8, GU25): Fireball when it catches two or more enemies and no ally, else Frost
## Bolt (its mana reserve, ArchetypeDef.reserve_skill) or Shadow Bolt at the enemy with the lowest HP in reach. It
## keeps 3 to 5 cells away like a Ranger.

@export var fireball: SkillDef
@export var frost_bolt: SkillDef
@export var shadow_bolt: SkillDef


func fight(brain: CompanionBrain, targets: Array[Entity]) -> Action:
	if fireball != null:
		for e: Entity in targets:
			if brain.can_use_at(fireball, e.cell) and brain.area_catches(fireball, e.cell) >= 2:
				return brain.cast_at(fireball, e.cell)
	var pick := brain.lowest_health_in_reach(targets)
	return brain.fight_target(pick) if pick != null else null


func keeps_range(_brain: CompanionBrain) -> bool:
	return true


## Addition (DECISIONS MS3): it fights from range, as [method keeps_range].
func fights_from_range(_archetype: CompanionArchetypeDef) -> bool:
	return true


## Addition (MS3): the Arcanist's rules in words.
func own_usage(skill: SkillDef) -> String:
	if skill == fireball:
		return "when it catches 2 or more enemies and no ally."
	if skill == shadow_bolt:
		return "first, at the enemy with the lowest health in reach."
	if skill == frost_bolt:
		return "at the enemy with the lowest health in reach, when Shadow Bolt is not ready."
	return ""


func preferred_attacks(_brain: CompanionBrain, _target: Entity) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if shadow_bolt != null:
		out.append(shadow_bolt)
	if frost_bolt != null:
		out.append(frost_bolt)
	return out
