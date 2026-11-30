class_name GuardianBehavior
extends CompanionBehavior
## The Guardian's rule table (DECISIONS GU8, GU25): Challenge when two or more enemies stand next to a party member
## who is not a Guardian and within the roar's reach; Guard when two or more enemies are adjacent to itself; Bulwark
## when it is hard pressed. It fights the enemy nearest the weakest ally, with Shield Bash first when it holds a
## shield.

## Proposed: the HP fraction at or below which Bulwark is used with an enemy adjacent.
const BULWARK_AT := 0.5

@export var challenge: SkillDef
@export var guard: SkillDef
@export var bulwark: SkillDef
@export var shield_bash: SkillDef


## Addition (DECISIONS MS3): the Guardian's rules in words.
func own_usage(skill: SkillDef) -> String:
	if skill == challenge:
		return "when 2 or more enemies within its reach stand beside a party member who is not a Guardian."
	if skill == guard:
		return "when 2 or more enemies stand beside it."
	if skill == bulwark:
		return "at %d %% HP or less with an enemy beside it." % roundi(BULWARK_AT * 100.0)
	if skill == shield_bash:
		return "first, against the enemy it fights, while it holds a shield."
	return ""


func support(brain: CompanionBrain) -> Action:
	if challenge != null and brain.can_use_self(challenge) and _crowding(brain) >= 2:
		return brain.cast_self(challenge)
	var adjacent := brain.adjacent_enemies()
	if guard != null and adjacent.size() >= 2 and brain.can_use_self(guard) and not brain.self_buffs_maxed(guard):
		return brain.cast_self(guard)
	if bulwark != null and not adjacent.is_empty() and brain.health_fraction() <= BULWARK_AT \
			and brain.can_use_self(bulwark) and not brain.self_buffs_maxed(bulwark):
		return brain.cast_self(bulwark)
	return null


func fight(brain: CompanionBrain, targets: Array[Entity]) -> Action:
	var weakest := brain.weakest_ally()
	var anchor := weakest.cell if weakest != null else brain.self_entity.cell
	var pick: Entity = null
	var best := 1 << 30
	for e: Entity in targets:
		var gap := Dir8.chebyshev(e.cell, anchor)
		if pick == null or gap < best:
			pick = e
			best = gap
	return brain.fight_target(pick) if pick != null else null


func preferred_attacks(brain: CompanionBrain, _target: Entity) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if shield_bash != null and brain.holds_shield():
		out.append(shield_bash)
	return out


# The enemies adjacent to a party member who is not a Guardian, within the Challenge's reach of this member.
func _crowding(brain: CompanionBrain) -> int:
	var reach := brain.area_reach(challenge)
	var count := 0
	for e: Entity in brain.known_enemies():
		if Dir8.chebyshev(e.cell, brain.self_entity.cell) > reach:
			continue
		for ally: Entity in brain.party_members():
			if ally != brain.self_entity and not brain.is_guardian(ally) and Dir8.chebyshev(ally.cell, e.cell) <= 1:
				count += 1
				break
	return count
