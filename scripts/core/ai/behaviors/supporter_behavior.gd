class_name SupporterBehavior
extends EnemyBehavior
## Ally buffer (orc priests' Might, shamans' haste-like Enraged; DECISIONS CU9, ARCHITECTURE §35.3):
## 1. out of aggro -> wait (it buffs once it has noticed the party, so a band is not buffed before its fight);
## 2. [member buff_skill] ready -> cast it on the nearest ally of its own faction within the skill's range that lacks
##    the buff's condition ([method EnemyBrain.nearest_ally_lacking]) when CastValidator accepts that cast;
## 3. otherwise its [member fallback]'s decision (a melee or a ranged behaviour); without one, a Chaser's table
##    (melee -> basic attack, else a chase step).
## Shared and stateless like every behaviour: the fallback is another shared behaviour resource.

## The buff (an ally-aimed skill that applies a condition); it must also be one of the entity's innate skills.
@export var buff_skill: SkillDef
## What it does when it buffs nobody (a ChaserBehavior, a RangedCasterBehavior...); null = a Chaser's table.
@export var fallback: EnemyBehavior


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if buff_skill != null and brain.is_ready(buff_skill):
		var ally := brain.nearest_ally_lacking(EnemyBrain.buff_condition_of(buff_skill), range_of(buff_skill))
		if ally != null and brain.can_cast_at(buff_skill, ally.cell):
			return brain.cast_at(buff_skill, ally.cell)
	if fallback != null and fallback != self:
		return fallback.decide(brain)
	if brain.can_melee():
		return brain.basic_attack()
	return brain.chase_step()
