class_name BruteBehavior
extends EnemyBehavior
## BE phase B3 (GDD §11.5 "Brute"): DD's Chaser with the Berserker's rage and its special attacks: the fight behaviour
## of the Owlbear and the Ogre Brute (with [member rage_skill]), the Skeleton Spearman and the Living Armor (without).
## Its table, the first matching rule wins:
## 1. it has noticed the hero, its health fraction is at or below [member rage_below], the rage would still change
##    something (EnemyBrain.self_buffs_maxed: not raged yet) and [member rage_skill] validates -> rage;
## 2. adjacent to the hero it noticed -> the first ready innate melee skill (range 1) that validates, else the basic
##    attack when it validates (EnemyBrain.can_melee);
## 3. not adjacent and perceiving the hero -> the first ready innate skill of range 2 or more that reaches it (the
##    Spearman's Spear Reach);
## 4. in aggro -> chase step;
## 5. wait.
## Skills go in the kind's authored order (GDD §8.9): the first ready one that reaches wins, not the strongest.

## The self-buff skill (Enrage); null for a Brute that never rages. It must also be one of the entity's innate skills.
@export var rage_skill: SkillDef
## Health fraction at or below which it rages (inclusive).
@export_range(0.0, 1.0, 0.01) var rage_below: float = 0.5

# The longest range rule 3 looks at (every aimed skill).
const _ANY_RANGE := 1 << 20


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if rage_skill != null and brain.noticed and brain.health_fraction() <= rage_below \
			and not brain.self_buffs_maxed(rage_skill) and brain.can_cast(rage_skill):
		return brain.cast(rage_skill)
	if brain.noticed and brain.adjacent():
		var melee := brain.pick_ready_skill(1, 1)
		if melee != null:
			return brain.cast(melee)
		if brain.can_melee():
			return brain.basic_attack()
	elif brain.noticed:
		var reach := brain.pick_ready_skill(2, _ANY_RANGE)
		if reach != null:
			return brain.cast(reach)
	if brain.in_aggro():
		return brain.chase_step()
	return brain.wait()


## Its rage skill (GDD §11.8: a champion of its kind never draws Frenzied).
func rage() -> SkillDef:
	return rage_skill
