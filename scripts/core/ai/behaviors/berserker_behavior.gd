class_name BerserkerBehavior
extends EnemyBehavior
## Troll Berserker (dungeon_ai spec §2.24):
## 1. it has noticed the player (DECISIONS G27: Unity raged out of combat too, README I5), its health fraction is at or
##    below [member rage_below], the rage would still change something (not already at its max stacks: Enraged is
##    permanent, so Unity's re-cast after the cooldown wasted a turn, Q-AI11) and [member rage_skill] validates ->
##    rage (Enraged, +4 Attack: its basic attacks hit harder, G7);
## 2. melee -> basic attack;
## 3. in aggro -> chase step;
## 4. wait.

## The self-buff skill (Enrage); it must also be one of the entity's innate skills.
@export var rage_skill: SkillDef
## Health fraction at or below which it rages (inclusive).
@export_range(0.0, 1.0, 0.01) var rage_below: float = 0.5


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if rage_skill != null and brain.noticed and brain.health_fraction() <= rage_below \
			and not brain.self_buffs_maxed(rage_skill) and brain.can_cast(rage_skill):
		return brain.cast(rage_skill)
	if brain.can_melee():
		return brain.basic_attack()
	if brain.in_aggro():
		return brain.chase_step()
	return brain.wait()


## BE phase B3 (GDD §11.8): its rage skill (a champion of its kind never draws Frenzied).
func rage() -> SkillDef:
	return rage_skill
