class_name WandererBehavior
extends EnemyBehavior
## Aimless roamer (Giant Bat, Wandering Mushroom, Brown Ooze; dungeon_ai spec §2.24, §3.15):
## 1. melee -> basic attack;
## 2. [method EnemyBrain.wander], a deterministic rotation through the free neighbours that ignores aggro.
## No RNG is involved, so wandering is reproducible for the same inputs.


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if brain.can_melee():
		return brain.basic_attack()
	return brain.wander()
