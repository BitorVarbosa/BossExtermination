class_name EntityRegistry
extends RefCounted
## The run's entities by id. Ids are monotonic from 1 and never reused, not even across floors, so a stale id resolves
## to nothing instead of to a recycled slot (ARCHITECTURE §5.2; DECISIONS T6; entities spec §10.1; README D1, D2:
## Unity's LIFO slot reuse retargeted visual beats and reset every handle on a floor change). [method live] keeps
## registration order, which the AI's ally scan and other deterministic iterations rely on (ARCHITECTURE §6.4).
## One registry lives for the whole run (RunSession.registry); EntityFactory is its only writer during play.

# Registered entities by id.
var _by_id: Dictionary[int, Entity] = {}
# Registered entities in registration order.
var _order: Array[Entity] = []
# Entities unregistered during the run, by id, in removal order: kept so find_any() still resolves them (a batch may
# spawn and remove one in the same round) and so dispose() breaks their reference cycles too. EntityFactory.despawn
# already disposed most of them; disposing twice is safe.
var _retired: Dictionary[int, Entity] = {}
# The last id handed out; ids and spawn_seq both count from it and it is never reset.
var _last_id: int = 0
# BE phase B7b (GDD §18.8 "per-kind indexes"): the entities registered with a summoner (Entity.summoner_id, set at
# their spawn), by the summoner's id, in registration order; [method summons_of] reads it instead of a registry scan.
var _summons: Dictionary[int, Array] = {}


## Registers [param e]: assigns the next id and spawn_seq and returns the id. An entity already registered here keeps
## its id (the player across floors). Null, or an entity already REMOVED from the run, is a programmer error (returns
## 0).
func register(e: Entity) -> int:
	if e == null:
		push_error("EntityRegistry.register: null entity")
		return 0
	if e.id != 0 and _by_id.get(e.id) == e:
		return e.id
	if e.life == Enums.LifeState.REMOVED:
		push_error("EntityRegistry.register: entity #%d was removed from the run" % e.id)
		return 0
	_last_id += 1
	e.id = _last_id
	e.spawn_seq = _last_id
	_by_id[e.id] = e
	_order.append(e)
	if e.summoner_id != 0:
		if not _summons.has(e.summoner_id):
			_summons[e.summoner_id] = []
		_summons[e.summoner_id].append(e)
	return e.id


## The registered entity with [param entity_id], or null when unknown (0, negative, never issued, unregistered) or
## REMOVED.
func get_entity(entity_id: int) -> Entity:
	var e: Entity = _by_id.get(entity_id)
	if e == null or e.life == Enums.LifeState.REMOVED:
		return null
	return e


## The registered entities that are not REMOVED, in registration order (a new array: the registry may change while
## the caller iterates it).
func live() -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in _order:
		if e.life != Enums.LifeState.REMOVED:
			out.append(e)
	return out


## Unregisters [param e] (EntityFactory.despawn is the caller); its id is never handed out again. Unknown entities are
## ignored.
func remove(e: Entity) -> void:
	if e == null or _by_id.get(e.id) != e:
		return
	_by_id.erase(e.id)
	_order.erase(e)
	_retired[e.id] = e
	if e.summoner_id != 0 and _summons.has(e.summoner_id):
		_summons[e.summoner_id].erase(e)


## Unregisters every entity except [param keep] (the player on a floor change, ARCHITECTURE §7.10); ids and spawn_seq
## keep counting, so the next floor's entities get new ids. [param keep] stays registered only when it already was.
func clear_except(keep: Entity) -> void:
	var kept: bool = keep != null and _by_id.get(keep.id) == keep
	for e: Entity in _order:
		if e != keep:
			_retired[e.id] = e
	_by_id.clear()
	_order.clear()
	if kept:
		_by_id[keep.id] = keep
		_order.append(keep)


## Proposed addition (DECISIONS GU22; ARCHITECTURE §20.6): [method clear_except] for several entities (DD: the player
## and the living guild members on a floor change; the player alone since BE phase A3). Each of [param keep] stays registered only when it already was, in
## registration order.
func clear_except_all(keep: Array[Entity]) -> void:
	var kept: Array[Entity] = []
	for e: Entity in _order:
		if keep.has(e):
			kept.append(e)
		else:
			_retired[e.id] = e
	_by_id.clear()
	_order.clear()
	for e: Entity in kept:
		_by_id[e.id] = e
		_order.append(e)


## BE phase B7b (GDD §18.8 "per-kind indexes"): the registered, not REMOVED entities spawned as summons of
## [param summoner_id] (Entity.summoner_id), in registration order; from the index, not a scan of the registry.
func summons_of(summoner_id: int) -> Array[Entity]:
	var out: Array[Entity] = []
	if summoner_id == 0 or not _summons.has(summoner_id):
		return out
	for e: Entity in _summons[summoner_id]:
		if e.summoner_id == summoner_id and e.life != Enums.LifeState.REMOVED and _by_id.get(e.id) == e:
			out.append(e)
	return out


## Proposed: true when [param e] is registered here (REMOVED or not).
func has(e: Entity) -> bool:
	return e != null and _by_id.get(e.id) == e


## Proposed: the number of registered entities (REMOVED ones included until they are unregistered).
func count() -> int:
	return _order.size()


## Proposed: the last id handed out (0 before the first registration); the next registration gets this + 1.
func last_id() -> int:
	return _last_id


## Proposed: the entity [param entity_id] names, registered or removed earlier in the run (a disposed shell that keeps
## its template, kind, cell and life), or null for an id never issued. For the presentation only: the subjects of a
## batch's events resolve even when the entity was removed later in the same round (a summon that vanished, a pile
## replaced by a merge). Gameplay asks [method get_entity].
func find_any(entity_id: int) -> Entity:
	var e: Entity = _by_id.get(entity_id)
	if e != null:
		return e
	return _retired.get(entity_id)


## Proposed: disposes every entity this registry ever held (registered or retired) and forgets them
## (RunSession.dispose(), ARCHITECTURE §1 rule 6).
func dispose() -> void:
	for e: Entity in _order:
		e.dispose()
	for e: Entity in _retired.values():
		e.dispose()
	_by_id.clear()
	_order.clear()
	_retired.clear()
	_summons.clear()
