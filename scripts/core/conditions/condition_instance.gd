class_name ConditionInstance
extends RefCounted
## One condition on one host: its definition, current stacks and the entity that first applied it (combat_stats spec
## §2.23). Effects are shared stateless resources, so what an effect leaves on the host is tagged with a source object
## unique to this instance and that effect ([method source_for]): two stat effects of one condition never delete each
## other's modifier (README E10). Its uid keys its aura in the ATTACH and DETACH events, so two conditions sharing an
## attachment never share one aura (README E14).

# Last uid handed out: a process-wide counter, so uids are unique within every run (presentation only, never part of
# a state checksum).
static var _last_uid: int = 0

## Proposed: the condition.
var def: ConditionDef
## Proposed: the current stacks (1..def.max_stacks while active; 0 while on_apply runs).
var stacks: int = 0
## Proposed: the id of the entity that first applied it (0 = none); later applications do not change it.
var source_id: int = 0
## Proposed: the unique id of this instance (the int_value of its ATTACH and DETACH events).
var uid: int = 0
## Proposed (wave 5): true from its creation until its host's next tick (ConditionsComponent); that tick takes no
## stack from a condition whose [member ConditionDef.skip_first_decay] is set.
var fresh: bool = true
## Addition (DECISIONS AT6; ARCHITECTURE §36.3): the resolved attribute (Enums.Scaling) of the skill or strike that
## applied it; its damage-over-time ticks scale with that attribute of the applier, read at each tick (NONE: never).
var scaling: int = Enums.Scaling.NONE
## BE phase B2 (GDD §7.11 "Nourished"): the HP left to heal (HealPoolConditionEffect spreads it over the stacks left;
## NourishEffect adds each food's heal to it). 0 for every other condition.
var pool: float = 0.0

# Effect (by identity) -> the source object of what that effect added for this instance.
var _sources: Dictionary = {}


## Proposed: a new instance of [param condition] with [param initial_stacks], applied by [param applier_id].
func _init(condition: ConditionDef = null, initial_stacks: int = 0, applier_id: int = 0) -> void:
	_last_uid += 1
	uid = _last_uid
	def = condition
	stacks = initial_stacks
	source_id = applier_id


## Proposed: the stable source object of the modifiers and hook handlers [param effect] adds for this instance
## (Stat.remove_all_from_source and HookRegistry.remove_source take it back); one per (instance, effect).
func source_for(effect: Object) -> Object:
	if effect == null:
		return null
	var key := effect.get_instance_id()
	if not _sources.has(key):
		_sources[key] = RefCounted.new()
	return _sources[key]
