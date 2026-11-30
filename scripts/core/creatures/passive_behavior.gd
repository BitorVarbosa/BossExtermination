class_name PassiveBehavior
extends EnemyBehavior
## BE phase B3 (GDD §11.1, §11.5): a Passive creature (the Wild Boar, the Owlbear, the Living Armor). It perceives the
## hero but never attacks first: provoked (a hit or a harmful effect from the hero, its group's alert, its ward
## disturbed) and in aggro, its [member fight] behaviour decides; otherwise it roams. A provoked creature that loses
## the hero for 10 turns calms down (EnemyBrain.update_perception).

## The fight behaviour once provoked.
@export var fight: EnemyBehavior


## Provoked and in aggro -> [member fight]; else roam.
func decide(brain: EnemyBrain) -> Action:
	if fight != null and brain.self_entity.provoked and brain.in_aggro():
		return fight.decide(brain)
	return brain.roam()


## True: an island creature (Dispositions.setup at its spawn).
func island() -> bool:
	return true


## False: it never attacks first.
func hostile_on_sight() -> bool:
	return false


## PASSIVE.
func disposition() -> int:
	return Enums.Disposition.PASSIVE


## Its fight behaviour's rage.
func rage() -> SkillDef:
	return fight.rage() if fight != null else null
