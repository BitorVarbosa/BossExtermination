class_name RangedCasterBehavior
extends EnemyBehavior
## Ranged attacker (Deep Elf Mage and Conjurer, Lich, Fire Drake, Ice Dragon, Cacodemon; dungeon_ai spec §2.24):
## 1. out of aggro -> wait;
## 2. melee -> basic attack;
## 3. a ready ranged skill -> cast it at the player;
## 4. [method EnemyBrain.hold_or_reposition]: while its skills cool down it holds position when the player is in range
##    and not adjacent instead of walking into melee (DECISIONS G27, fixing README I4), else it chases.


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if brain.can_melee():
		return brain.basic_attack()
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	return brain.hold_or_reposition()
