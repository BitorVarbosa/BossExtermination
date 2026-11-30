class_name LurkerBehavior
extends EnemyBehavior
## Ambusher (trapdoor spiders, mimics, eels; DECISIONS CU9, ARCHITECTURE §35.3): it spawns lurking
## ([member Entity.lurking]): unseen by the player's side and perceiving nothing ([method EnemyBrain.update_perception]
## skips it), it stands still. Its table:
## 1. lurking, and a party member within [member reveal_range] cells (Chebyshev, through anything: it feels them come)
##    -> it reveals itself ([method EnemyBrain.reveal]: it notices that member, "!" and the log line) and goes on as a
##    Chaser this same turn; lurking otherwise -> wait. Hurting it reveals it too ([method EnemyBrain.alert_to]);
## 2. melee -> basic attack;
## 3. in aggro -> chase step;
## 4. wait.
## No randomness: the reveal is a distance test at its decision.

## How close a party member comes before it strikes (CU9: 2).
@export var reveal_range: int = 2


## True: an enemy of this behaviour spawns lurking.
func lurks() -> bool:
	return true


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if brain.is_lurking():
		var near := brain.party_member_within(reveal_range)
		if near == null:
			return brain.wait()
		brain.reveal(near)
	if brain.can_melee():
		return brain.basic_attack()
	if brain.in_aggro():
		return brain.chase_step()
	return brain.wait()
