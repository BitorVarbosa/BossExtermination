class_name ChaserBehavior
extends EnemyBehavior
## Melee pursuer (Giant Rat, Adder, Goblin, Gnoll, Crawling Corpse, Ghoul, Ogre, Cyclops; dungeon_ai spec §2.24):
## 1. melee -> basic attack;
## 2. in aggro -> chase step (toward the last known position; a route blocked by other entities falls back to an
##    entity-ignoring path inside [method EnemyBrain.chase_step], DECISIONS G27, fixing README I2);
## 3. wait.


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if brain.can_melee():
		return brain.basic_attack()
	if brain.in_aggro():
		return brain.chase_step()
	return brain.wait()
