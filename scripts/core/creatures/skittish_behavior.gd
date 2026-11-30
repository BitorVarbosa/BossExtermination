class_name SkittishBehavior
extends EnemyBehavior
## BE phase B3 (GDD §11.1, §11.5): a Skittish creature (the Stag; the Pixie Flask in M3b). It flees whenever it
## perceives the hero inside its trigger: [member flee_radius] (4) while calm, its aggro range (7) once provoked.
## Its table, the first matching rule wins:
## 1. it perceives the hero within the trigger -> [member escape_skill] when ready and the hero within 2 (the Pixie
##    Flask's Flit), else a flee step; cornered: the escape skill when ready, else its basic attack when the hero is
##    adjacent, else wait;
## 2. otherwise -> roam.

## How close a calm one lets the hero come before it flees (GDD §11.2: 4).
@export var flee_radius: int = 4
## Its escape (the Pixie Flask's Flit, a self teleport), or null.
@export var escape_skill: SkillDef

# How close the hero must be before it spends its escape while it can still step away (GDD §11.5).
const _ESCAPE_WITHIN := 2


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	var trigger := brain.aggro_range if brain.self_entity.provoked else flee_radius
	if brain.perceived and brain.distance <= trigger:
		var escape_ready := escape_skill != null and brain.is_ready(escape_skill) and brain.can_cast(escape_skill)
		if escape_ready and brain.distance <= _ESCAPE_WITHIN:
			brain.end_flee()
			return brain.cast(escape_skill)
		var away := brain.flee()
		if away != null:
			return away
		if escape_ready:
			return brain.cast(escape_skill)
		if brain.can_bite():
			return brain.basic_attack()
		return brain.wait()
	return brain.roam()


## True: an island creature (Dispositions.setup at its spawn).
func island() -> bool:
	return true


## False: it never attacks first.
func hostile_on_sight() -> bool:
	return false


## SKITTISH.
func disposition() -> int:
	return Enums.Disposition.SKITTISH
