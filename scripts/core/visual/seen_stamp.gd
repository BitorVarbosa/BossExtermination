class_name SeenStamp
extends RefCounted
## BE phase B7a (GDD §18.3 "Unseen beats take no time", §4.1 "Only what the hero sees takes time"): stamps each event
## of a round with VisualEvent.seen at its close (step 8), so the replay gives an unseen beat 0 s, no cue, no drawing
## and no log line. [method capture] keeps the hero's visible cells as the round starts (its 13 × 13 view box, a few
## hundred bytes); [method stamp] runs after the round's field of view, so an event is seen when one of its places lies
## in the hero's visible cells before or after the round.
##
## The places of an event: its cells by kind (MOVE, LUNGE, PROJECTILE, TELEPORT, CAST, CONVERT: from and to; NUMBER,
## POPUP, SPAWN, DESPAWN: to; IMPACT: its cells) and its entities (entity_id, target_id: the hero always, any other at
## its cell now, a removed one at its last cell). An ANNOUNCE is always seen (it plays unseen too). An event without a
## place of its own (a LOG line) takes its turn's flag: a turn is seen when its actor is the hero or one of its events
## with a place, or an ANNOUNCE, is seen; events recorded outside any turn (the opening batch) count as seen. A motion
## (a carrier) is seen when it or one of its impacts is. Pure but for the flags it writes; no draw.

# BE phase D1: an event's own place not worked out yet ([method stamp]'s memo).
const _UNKNOWN := -2

var _map: WorldMap
var _registry: EntityRegistry
var _hero_id: int = 0
var _before_box: Rect2i = Rect2i()
var _before: PackedByteArray = PackedByteArray()
# BE phase D1 (GDD §18.8): during [method stamp], the map's visible bytes after the round and its size, read inline
# ([method _seen_at]); an empty array outside a stamp or on a map whose script is not WorldMap.
var _now: PackedByteArray = PackedByteArray()
var _now_width: int = 0
var _now_height: int = 0


## The hero's view as a round starts: [param map]'s visible cells inside its current view box, [param registry] to
## find the entities' cells and [param hero] (always seen).
static func capture(map: WorldMap, registry: EntityRegistry, hero: Entity) -> SeenStamp:
	var view := SeenStamp.new()
	view._map = map
	view._registry = registry
	view._hero_id = hero.id if hero != null else 0
	if map != null and map.visible.size() == map.width * map.height:
		var box := map.view_box.intersection(Rect2i(0, 0, map.width, map.height))
		view._before_box = box
		view._before.resize(box.size.x * box.size.y)
		for y: int in range(box.position.y, box.end.y):
			for x: int in range(box.position.x, box.end.x):
				view._before[(y - box.position.y) * box.size.x + (x - box.position.x)] = map.visible[y * map.width + x]
	return view


## True when [param c] was visible as the round started or is visible now.
func cell_seen(c: Vector2i) -> bool:
	if _map == null or not _map.in_bounds(c):
		return false
	if _map.is_visible(c):
		return true
	if _before_box.has_point(c):
		return _before[(c.y - _before_box.position.y) * _before_box.size.x + (c.x - _before_box.position.x)] != 0
	return false


## True for the hero, or for an entity whose cell (its last, once removed) [method cell_seen] holds.
func entity_seen(entity_id: int) -> bool:
	if entity_id == 0:
		return false
	if entity_id == _hero_id:
		return true
	var e := _registry.find_any(entity_id) if _registry != null else null
	return e != null and cell_seen(e.cell)


## Stamps [param events] (a round's top-level events, with their impacts) whose turns start at [param turn_bounds]
## and are acted by [param turn_actors] (VisualRecorder's).
func stamp(events: Array[VisualEvent], turn_bounds: PackedInt32Array, turn_actors: PackedInt32Array) -> void:
	# BE phase D1 (GDD §18.8): the visible bytes are read inline for the whole stamp (no call per cell).
	_now = PackedByteArray()
	if _map != null and _map.get_script() == WorldMap and _map.visible.size() == _map.width * _map.height:
		_now = _map.visible
		_now_width = _map.width
		_now_height = _map.height
	# D1: each top-level event's own place ([method _own_place]) is worked out once for both passes ([constant _UNKNOWN]
	# until then).
	var places := PackedInt32Array()
	places.resize(events.size())
	places.fill(_UNKNOWN)
	# A turn's flag first (the class description), then the events: an event without a place takes its turn's.
	var turn_seen: Array[bool] = []
	for t: int in turn_bounds.size():
		var actor := turn_actors[t] if t < turn_actors.size() else 0
		var seen := actor != 0 and actor == _hero_id
		var end := turn_bounds[t + 1] if t + 1 < turn_bounds.size() else events.size()
		if not seen:
			for i: int in range(turn_bounds[t], mini(end, events.size())):
				var ev := events[i]
				if ev == null:
					continue
				places[i] = _own_place(ev)
				if _own(ev, places[i]) == 1:
					seen = true
					break
		turn_seen.append(seen)
	var turn := -1
	for i: int in events.size():
		while turn + 1 < turn_bounds.size() and turn_bounds[turn + 1] <= i:
			turn += 1
		var inherited := true if turn < 0 else turn_seen[turn]
		_apply(events[i], inherited, places[i])
	_now = PackedByteArray()


# BE phase D1 (GDD §18.8): [method cell_seen] during [method stamp]: the visible bytes read inline when [member _now]
# holds them (a plain WorldMap: WorldMap.is_visible's own rule), else the map is asked.
func _seen_at(c: Vector2i) -> bool:
	if _before_box.has_point(c) \
			and _before[(c.y - _before_box.position.y) * _before_box.size.x + (c.x - _before_box.position.x)] != 0:
		return true
	if _now.is_empty():
		return cell_seen(c)
	return c.x >= 0 and c.y >= 0 and c.x < _now_width and c.y < _now_height and _now[c.y * _now_width + c.x] != 0


# BE phase D1: [method entity_seen] during [method stamp] ([method _seen_at]).
func _entity_seen_at(entity_id: int) -> bool:
	if entity_id == 0:
		return false
	if entity_id == _hero_id:
		return true
	var e := _registry.find_any(entity_id) if _registry != null else null
	return e != null and _seen_at(e.cell)


# Writes [param ev]'s flag (and its impacts') and returns it; [param inherited] is the flag of an event without a place.
# D1: [param place] is its own place when already known ([constant _UNKNOWN] otherwise).
func _apply(ev: VisualEvent, inherited: bool, place: int = _UNKNOWN) -> bool:
	if ev == null:
		return false
	var own := place if place != _UNKNOWN else _own_place(ev)
	var seen := inherited if own < 0 else own == 1
	if ev.kind == Enums.VisualKind.ANNOUNCE:
		seen = true
	for child: VisualEvent in ev.impacts:
		if _apply(child, seen):
			seen = true
	ev.seen = seen
	return seen


# 1 when [param ev] or one of its impacts has a seen place (or is an ANNOUNCE), 0 when it has places and none is seen,
# -1 when neither it nor its impacts have any.
# D1: [param place] is its own place when already known ([constant _UNKNOWN] otherwise).
func _own(ev: VisualEvent, place: int = _UNKNOWN) -> int:
	if ev == null:
		return -1
	if ev.kind == Enums.VisualKind.ANNOUNCE:
		return 1
	var own := place if place != _UNKNOWN else _own_place(ev)
	if own == 1:
		return 1
	for child: VisualEvent in ev.impacts:
		var sub := _own(child)
		if sub == 1:
			return 1
		if sub == 0:
			own = 0
	return own


# 1 when one of [param ev]'s own places is seen, 0 when it has places and none is, -1 when it has none.
func _own_place(ev: VisualEvent) -> int:
	var has_place := false
	match ev.kind:
		Enums.VisualKind.MOVE, Enums.VisualKind.LUNGE, Enums.VisualKind.PROJECTILE, Enums.VisualKind.TELEPORT, \
				Enums.VisualKind.CAST, Enums.VisualKind.CONVERT:
			has_place = true
			if _seen_at(ev.from) or _seen_at(ev.to):
				return 1
		Enums.VisualKind.NUMBER, Enums.VisualKind.POPUP, Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN:
			has_place = true
			if _seen_at(ev.to):
				return 1
		Enums.VisualKind.IMPACT:
			for c: Vector2i in ev.cells:
				has_place = true
				if _seen_at(c):
					return 1
		Enums.VisualKind.LOG, Enums.VisualKind.ANNOUNCE:
			return -1
	if ev.entity_id != 0:
		has_place = true
		if _entity_seen_at(ev.entity_id):
			return 1
	if ev.target_id != 0 and ev.kind != Enums.VisualKind.PICKUP:
		has_place = true
		if _entity_seen_at(ev.target_id):
			return 1
	return 0 if has_place else -1
