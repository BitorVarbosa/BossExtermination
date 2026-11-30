class_name HealerBehavior
extends EnemyBehavior
## Support caster (Deep Elf Priest; dungeon_ai spec §2.24, §3.17):
## 1. out of aggro -> wait;
## 2. [member heal_skill] ready -> heal the most wounded ally of its own faction within the skill's range
##    ([method EnemyBrain.lowest_health_ally], DECISIONS G16) when CastValidator accepts that cast; it heals before it
##    fights, even next to the player (Q-AI13, kept);
## 3. a ready ranged skill -> cast it at the player;
## 4. melee -> basic attack;
## 5. [method EnemyBrain.hold_or_reposition]: while its bolt cools down it holds position when the player is in range
##    and not adjacent instead of walking into melee (DECISIONS G27, README I4; wave 5: Unity's table ended in a
##    chase step, which G27 replaces for every ranged caster), else it chases.

## The healing skill (Mend Ally); it must also be one of the entity's innate skills.
@export var heal_skill: SkillDef


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if heal_skill != null and brain.is_ready(heal_skill):
		var ally := brain.lowest_health_ally(range_of(heal_skill))
		if ally != null and brain.can_cast_at(heal_skill, ally.cell):
			return brain.cast_at(heal_skill, ally.cell)
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	if brain.can_melee():
		return brain.basic_attack()
	return brain.hold_or_reposition()
