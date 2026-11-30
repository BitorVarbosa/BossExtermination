class_name SkirmisherBehavior
extends EnemyBehavior
## Hit-and-run attacker (Kobold Slinger, Freezing Wraith; dungeon_ai spec §2.24):
## 1. out of aggro -> wait;
## 2. adjacent -> a flee step when one gets farther away;
## 3. a ready ranged skill -> cast it at the player;
## 4. cornered and in melee -> basic attack ("Cornered, it bites": DECISIONS G27, fixing README I1);
## 5. [method EnemyBrain.hold_or_reposition]: it keeps its distance while its skill cools down instead of closing in
##    and fleeing again (README I4), else it chases.


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if brain.adjacent():
		var flee := brain.flee_step()
		if flee != null:
			return flee
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	if brain.can_melee():
		return brain.basic_attack()
	return brain.hold_or_reposition()
