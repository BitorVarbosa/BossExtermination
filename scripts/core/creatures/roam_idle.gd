class_name RoamIdle
extends EnemyBehavior
## BE phase B3 (GDD §11.5 "Disposition layer"): a Hostile creature of the island. In aggro (it noticed the hero and
## is within its pursuit range of the last known cell) its [member fight] behaviour decides; otherwise it roams around
## its home (EnemyBrain.roam: pauses, hashed goals, the way home after a chase). A lurking creature (the Shadow Wraith)
## always lets its fight behaviour decide, so the lurker can reveal itself when the hero comes close.
## Used by the Giant Rat and the Zombie (Chaser), the Rat King (Summoner), the Ogre Brute and the Skeleton Spearman
## (Brute) and the Shadow Wraith (Lurker).

## The fight behaviour (a shared DD or BE behaviour file).
@export var fight: EnemyBehavior


## In aggro (or lurking) -> [member fight]; else roam.
func decide(brain: EnemyBrain) -> Action:
	if fight != null and (brain.is_lurking() or brain.in_aggro()):
		return fight.decide(brain)
	return brain.roam()


## True when its fight behaviour lurks (the Shadow Wraith spawns hidden).
func lurks() -> bool:
	return fight != null and fight.lurks()


## True: an island creature (Dispositions.setup at its spawn).
func island() -> bool:
	return true


## Hostile: it notices the hero and attacks first.
func hostile_on_sight() -> bool:
	return true


## HOSTILE.
func disposition() -> int:
	return Enums.Disposition.HOSTILE


## Its fight behaviour's rage.
func rage() -> SkillDef:
	return fight.rage() if fight != null else null
