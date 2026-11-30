class_name DirectorRule
extends Definition
## One escalation rule of a boss, run by the WorldDirector in the world phase (GDD §12.5, §18.6 "DirectorRule
## subclasses"). Its timers are absolute rounds; its draws come only from the `director` stream; its per-run state
## lives in the director, never here. Content: data/director/director_<boss>_<rule>.tres (id
## [code]director.<boss>_<rule>[/code]). Created by BE phase B0 as data only; the bosses module (B6) owns this folder.
## M3a's only subclass is UndeadRisingRule; Hardened Scales, Greed raids, Scorch and Radiant Tendrils come with their
## bosses (M3b).

## The rule's name in logs and the debug overlay ("Undead Rising").
@export var rule_name: String = ""
## True while it is suspended by its own condition (Undead Rising: while the boss is engaged); the rule's code
## decides, this only documents that it can be.
@export var can_suspend: bool = false


## B6: the runner that applies this rule in a hunt, built by the WorldDirector from BossDef.director_rules (its timers
## and counts live there, never here); null for a rule M3a does not run.
func make_runner(_director: WorldDirector) -> DirectorRunner:
	return null
