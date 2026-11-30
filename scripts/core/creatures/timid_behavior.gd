class_name TimidBehavior
extends EnemyBehavior
## BE phase B3 (GDD §11.1, §11.5): a Timid creature (the Coin Goblin). It never attacks; once provoked it flees.
## Its table, the first matching rule wins:
## 1. provoked and perceiving the hero -> a flee step (EnemyBrain.flee); cornered: adjacent -> its basic attack (when
##    [member cornered_bites]), else wait;
## 2. otherwise (calm, or provoked but the hero is lost) -> roam, heading home first when it strayed.

## True: a cornered Timid creature bites the adjacent hero.
@export var cornered_bites: bool = true


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if brain.self_entity.provoked and brain.perceived:
		var away := brain.flee()
		if away != null:
			return away
		if cornered_bites and brain.can_bite():
			return brain.basic_attack()
		return brain.wait()
	return brain.roam()


## True: an island creature (Dispositions.setup at its spawn).
func island() -> bool:
	return true


## False: it never attacks first.
func hostile_on_sight() -> bool:
	return false


## TIMID.
func disposition() -> int:
	return Enums.Disposition.TIMID
