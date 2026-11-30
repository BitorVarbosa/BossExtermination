class_name TeleporterBehavior
extends EnemyBehavior
## Blinker (Imp; dungeon_ai spec §2.24, Q-AI14):
## 1. out of aggro -> wait;
## 2. melee -> basic attack;
## 3. not adjacent, the player perceived this turn (it knows where the player stands: DECISIONS G26), a free cell
##    beside the player to land on and [member blink_skill] validated at the player -> blink next to them (no line of
##    sight needed; checking the landing first keeps a blink with nowhere to land from wasting the turn, as G27 does
##    for the summoner);
## 4. a ready ranged skill -> cast it at the player;
## 5. chase step.

## The teleport skill (Blink); it must also be one of the entity's innate skills.
@export var blink_skill: SkillDef


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if brain.can_melee():
		return brain.basic_attack()
	if blink_skill != null and brain.distance > 1 and brain.perceived and brain.player != null \
			and brain.has_free_neighbour(brain.player.cell) and brain.can_cast(blink_skill):
		return brain.cast(blink_skill)
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	return brain.chase_step()
