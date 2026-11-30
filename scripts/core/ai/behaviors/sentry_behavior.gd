class_name SentryBehavior
extends EnemyBehavior
## Stationary turret (Oklob Plant; dungeon_ai spec §2.24, Q-AI17):
## 1. out of aggro -> wait;
## 2. melee -> basic attack;
## 3. a ready ranged skill -> cast it at the player;
## 4. wait. It never moves on its own, though pushes still move it.


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if brain.can_melee():
		return brain.basic_attack()
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	return brain.wait()
