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

var _map: WorldMap
var _registry: EntityRegistry
var _hero_id: int = 0
var _before_box: Rect2i = Rect2i()
var _before: PackedByteArray = PackedByteArray()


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
	# A turn's flag first (the class description), then the events: an event without a place takes its turn's.
	var turn_seen: Array[bool] = []
	for t: int in turn_bounds.size():
		var actor := turn_actors[t] if t < turn_actors.size() else 0
		var seen := actor != 0 and actor == _hero_id
		var end := turn_bounds[t + 1] if t + 1 < turn_bounds.size() else events.size()
		if not seen:
			for i: int in range(turn_bounds[t], mini(end, events.size())):
				if _own(events[i]) == 1:
					seen = true
					break
		turn_seen.append(seen)
	var turn := -1
	for i: int in events.size():
		while turn + 1 < turn_bounds.size() and turn_bounds[turn + 1] <= i:
			turn += 1
		var inherited := true if turn < 0 else turn_seen[turn]
		_apply(events[i], inherited)


# Writes [param ev]'s flag (and its impacts') and returns it; [param inherited] is the flag of an event without a place.
func _apply(ev: VisualEvent, inherited: bool) -> bool:
	if ev == null:
		return false
	var own := _own_place(ev)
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
func _own(ev: VisualEvent) -> int:
	if ev == null:
		return -1
	if ev.kind == Enums.VisualKind.ANNOUNCE:
		return 1
	var own := _own_place(ev)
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
			if cell_seen(ev.from) or cell_seen(ev.to):
				return 1
		Enums.VisualKind.NUMBER, Enums.VisualKind.POPUP, Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN:
			has_place = true
			if cell_seen(ev.to):
				return 1
		Enums.VisualKind.IMPACT:
			for c: Vector2i in ev.cells:
				has_place = true
				if cell_seen(c):
					return 1
		Enums.VisualKind.LOG, Enums.VisualKind.ANNOUNCE:
			return -1
	if ev.entity_id != 0:
		has_place = true
		if entity_seen(ev.entity_id):
			return 1
	if ev.target_id != 0 and ev.kind != Enums.VisualKind.PICKUP:
		has_place = true
		if entity_seen(ev.target_id):
			return 1
	return 0 if has_place else -1
