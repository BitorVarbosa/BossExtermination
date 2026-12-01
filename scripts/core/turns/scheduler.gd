class_name Scheduler
extends RefCounted
## The turn takers of the current floor (entities with an EnemyBrain; the player is not one) and their acting
## order (ARCHITECTURE §6.1 step 5). A stable total order, initiative descending then spawn sequence ascending
## (DECISIONS G2), replaces Unity's unstable List.Sort, which permuted equal initiatives once a floor had more than 16
## takers (turns_run spec §3.2, Q4). EntityFactory adds takers on spawn and removes them in despawn, DeathService
## removes them on death and a descend clears the list.
##
## The initiative is the taker's template value (every shipped enemy has 0, so actors act in spawn order). Two takers
## with the same initiative and the same spawn sequence (only unregistered test entities) keep their registration
## order here, so [method ordered] is a total order and never depends on the sort algorithm.
##
## BE phase B7b (GDD §18.8): a set beside the list answers [method has] in constant time (the activity bubble asks it
## for every entity of its box each round, and an island schedules a few hundred takers).

var _actors: Array[Entity] = []
# The same takers as a set (BE phase B7b).
var _index: Dictionary[Entity, bool] = {}


## Proposed: registers [param e] as a turn taker (ignored when null or already registered).
func add(e: Entity) -> void:
	if e != null and not _index.has(e):
		_actors.append(e)
		_index[e] = true


## Proposed: unregisters [param e] (no-op when it is not registered).
func remove(e: Entity) -> void:
	if _index.erase(e):
		_actors.erase(e)


## Proposed: unregisters every taker (floor change, ARCHITECTURE §7.10).
func clear() -> void:
	_actors.clear()
	_index.clear()


## Proposed: true when [param e] is registered.
func has(e: Entity) -> bool:
	return _index.has(e)


## Proposed: the number of registered takers.
func count() -> int:
	return _actors.size()


## BE phase D1 (GDD §18.8): the registered takers in registration order: the list itself, read only (never change
## it). The activity bubble scans it every round instead of a copy.
func takers() -> Array[Entity]:
	return _actors


## A snapshot of the takers in acting order: initiative descending, then spawn_seq ascending (DECISIONS G2), then
## registration order. The turn system takes it once per round, before the player acts, so takers registered during
## the round (summons, a new floor's enemies) act from the next round on (G6, G28).
func ordered() -> Array[Entity]:
	var snapshot: Array[Entity] = []
	var registered: Dictionary[Entity, int] = {}
	for i in _actors.size():
		var e := _actors[i]
		if e != null:
			snapshot.append(e)
			registered[e] = i
	# A strict total order: higher initiative, then lower spawn sequence, then earlier registration.
	snapshot.sort_custom(func(a: Entity, b: Entity) -> bool:
		var initiative_a := initiative_of(a)
		var initiative_b := initiative_of(b)
		if initiative_a != initiative_b:
			return initiative_a > initiative_b
		if a.spawn_seq != b.spawn_seq:
			return a.spawn_seq < b.spawn_seq
		return registered[a] < registered[b]
	)
	return snapshot


## Proposed addition: the initiative of [param e]: its template's value, 0 without a template (DECISIONS G2).
static func initiative_of(e: Entity) -> int:
	if e == null or e.template == null:
		return 0
	return e.template.initiative
