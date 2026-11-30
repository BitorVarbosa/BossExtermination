class_name MapMarkers
extends RefCounted
## The world map's memory of static things (GDD §14.1, §14.3, §14.9, §18.6): a registry of MapMarker records updated
## by events, never by scanning the entities: first sight at the round's close (WorldMap.apply_view_box returns the
## first-seen entities), Magic Mapping, the hero's own acts (a fountain drunk, a quest accepted, a chest opened), the
## announced world events (a scorched fountain, an Intel gain, a restock), and despawns (a pile picked up, a chest
## opened). Creatures are never stored (§14.8). [member dirty] tells the views something changed; [member revision]
## counts the changes. Iteration is insertion order, so everything reading it is deterministic. Pure core: no nodes,
## no randomness. Run state, never saved. The POIs module (B5) owns it; WorldSession (B7) holds one per run and calls
## [method note_seen] at step 8 (through PoiWorld.close_round).

## The radius of a SCOUT or SLAY_CHAMPION site's circle (GDD §14.3).
const QUEST_SITE_RADIUS := 3

## True after any change, until a view calls [method take_dirty].
var dirty: bool = false
## Bumped on every change (a view that keeps the last value it drew knows what is new).
var revision: int = 0
## The hunt's boss id (BossDef.id): templates whose hunt_for lists it, and its clue sites, join The Hunt.
var boss_id: StringName = &""

var _by_id: Dictionary[int, MapMarker] = {}
var _order: Array[int] = []
var _next_mark: int = -1
# Chest entity ids that are a guarded shrine's chest (BuiltWorld's SHRINE sites), so their marker is a shrine.
var _shrine_chests: Dictionary[int, bool] = {}
# Entity ids whose marker the hunt colours (clue-quest givers, set by QuestBook).
var _hunt_entities: Dictionary[int, bool] = {}


## The marker of [param marker_id], or null.
func get_marker(marker_id: int) -> MapMarker:
	return _by_id.get(marker_id, null)


## The marker of entity [param entity_id], or null (an entity marker's id is the entity's id).
func of_entity(entity_id: int) -> MapMarker:
	if entity_id <= 0:
		return null
	return _by_id.get(entity_id, null)


## True when [param marker_id] has a marker.
func has_marker(marker_id: int) -> bool:
	return _by_id.has(marker_id)


## Every marker in insertion order (a new array; the records are the live ones).
func all() -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for marker_id: int in _order:
		out.append(_by_id[marker_id])
	return out


## The markers of [param kind] (a MapMarker.Kind value), in insertion order.
func of_kind(kind: int) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for marker_id: int in _order:
		var marker := _by_id[marker_id]
		if marker.kind == kind:
			out.append(marker)
	return out


## The markers of the legend category [param category] (an Enums.MapCategory value), in insertion order.
func in_category(category: int) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for marker_id: int in _order:
		var marker := _by_id[marker_id]
		if marker.category == category:
			out.append(marker)
	return out


## The number of markers.
func count() -> int:
	return _order.size()


## Returns [member dirty] and clears it (a view redraws when it was set).
func take_dirty() -> bool:
	var was := dirty
	dirty = false
	return was


## Marks the chests of the guarded shrines (BuiltWorld's SHRINE sites: their main entity), so their markers are
## shrines.
func set_shrine_chests(entity_ids: Array[int]) -> void:
	for entity_id: int in entity_ids:
		if entity_id > 0:
			_shrine_chests[entity_id] = true


## Makes the marker of entity [param entity_id] a Hunt marker (a clue quest's giver, GDD §13.5) or not; remembered for
## a marker added later.
func set_hunt_entity(entity_id: int, on: bool = true) -> void:
	if on:
		_hunt_entities[entity_id] = true
	else:
		_hunt_entities.erase(entity_id)
	var marker := of_entity(entity_id)
	if marker != null and marker.hunt != on:
		marker.hunt = on
		if on:
			marker.category = Enums.MapCategory.HUNT
		_touch(marker)


## Adds the marker of each entity of [param first_seen] (WorldMap.apply_view_box's first-seen list, row-major) that
## the map remembers, as seen on [param round_index]; a marker added by mapping becomes seen. Returns the markers added
## or upgraded, in the same order. Creatures, the hero and anything the map never remembers are skipped.
func note_seen(first_seen: Array[Entity], round_index: int) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for e: Entity in first_seen:
		var marker := _remember(e)
		if marker == null:
			continue
		if marker.seen_round < 0:
			marker.seen_round = round_index
			marker.mapped = false
			_touch(marker)
			out.append(marker)
	return out


## Adds the markers of [param entities] as mapped (Scroll of Magic Mapping, GDD §14.7): their icons appear, but none
## counts as seen. Item piles are never mapped. Returns the markers added.
func note_mapped(entities: Array[Entity]) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	for e: Entity in entities:
		if e == null or e.is_pile() or has_marker(e.id):
			continue
		var marker := _remember(e)
		if marker == null:
			continue
		marker.mapped = true
		out.append(marker)
	return out


## Re-reads what the map shows of entity [param e] while it is in view (its cell, a chest opened...), when it has a
## marker. A chest whose loot is gone is opened: its marker leaves (a shrine's dims).
func refresh(e: Entity) -> void:
	var marker := of_entity(e.id) if e != null else null
	if marker == null:
		return
	if marker.cell != e.cell:
		marker.cell = e.cell
		_touch(marker)


## Entity [param e] left the world (EntityFactory.entity_despawned): when [param in_view] its marker leaves now (a
## pile picked up, a chest opened: a shrine's chest leaves its shrine dim), else it turns stale and leaves when its
## cell is next seen ([method note_visible]). Structures are never removed: their marker turns to rubble through
## [method set_state].
func note_despawned(e: Entity, in_view: bool) -> void:
	var marker := of_entity(e.id) if e != null else null
	if marker == null:
		return
	if marker.kind == MapMarker.Kind.STRUCTURE:
		return
	if marker.kind == MapMarker.Kind.SHRINE:
		set_state(marker.id, MapMarker.STATE_OPENED)
		return
	if in_view:
		remove(marker.id)
	elif not marker.stale:
		marker.stale = true
		_touch(marker)


## Drops the stale markers whose cell [param is_visible] ([code]func(cell: Vector2i) -> bool[/code]) says is in
## view now (the thing is seen gone). Call it after the field of view at the round's close.
func note_visible(is_visible: Callable) -> void:
	var gone: Array[int] = []
	for marker_id: int in _order:
		var marker := _by_id[marker_id]
		if marker.stale and is_visible.call(marker.cell):
			gone.append(marker_id)
	for marker_id: int in gone:
		remove(marker_id)


## Sets the state of marker [param marker_id] (a STATE_ constant); nothing when it has no marker or no change.
func set_state(marker_id: int, state: StringName) -> void:
	var marker := get_marker(marker_id)
	if marker == null or marker.state == state:
		return
	marker.state = state
	_touch(marker)


## Sets a fountain marker's state and ready round (its tooltip counts the turns left while cooling).
func set_fountain(marker_id: int, state: StringName, ready_round: int) -> void:
	var marker := get_marker(marker_id)
	if marker == null or (marker.state == state and marker.ready_round == ready_round):
		return
	marker.state = state
	marker.ready_round = ready_round
	_touch(marker)


## Sets or clears a trader's "new wares" dot.
func set_new_wares(marker_id: int, on: bool) -> void:
	var marker := get_marker(marker_id)
	if marker == null or marker.new_wares == on:
		return
	marker.new_wares = on
	_touch(marker)


## Sets the tooltip title of marker [param marker_id].
func set_label(marker_id: int, label: String) -> void:
	var marker := get_marker(marker_id)
	if marker == null or marker.label == label:
		return
	marker.label = label
	_touch(marker)


## Adds a marker for entity [param e] even unseen (the Hunter's Camp's props known from turn 0, a lair marked by
## Intel): kind [param kind], category and hunt flag as given. Returns the marker (the existing one when it has one).
func add_entity_mark(e: Entity, kind: int, category: int, hunt: bool, label: String = "") -> MapMarker:
	if e == null:
		return null
	var marker := of_entity(e.id)
	if marker != null:
		return marker
	marker = MapMarker.new()
	marker.id = e.id
	marker.entity_id = e.id
	marker.kind = kind
	marker.cell = e.cell
	marker.category = category
	marker.hunt = hunt
	marker.label = label if not label.is_empty() else e.display_name()
	_add(marker)
	return marker


## Adds a mark of its own (no entity): a circle, the outline, the camp, the lair. Returns it.
func add_mark(kind: int, cell: Vector2i, category: int, hunt: bool, label: String = "", radius: int = 0,
		region: int = -1) -> MapMarker:
	var marker := MapMarker.new()
	marker.id = _next_mark
	_next_mark -= 1
	marker.kind = kind
	marker.cell = cell
	marker.category = category
	marker.hunt = hunt
	marker.label = label
	marker.radius = maxi(0, radius)
	marker.region = region
	_add(marker)
	return marker


## Removes marker [param marker_id] (nothing when it has none).
func remove(marker_id: int) -> void:
	if not _by_id.has(marker_id):
		return
	_by_id.erase(marker_id)
	_order.erase(marker_id)
	_changed()


## The kind of marker entity [param e] gets (a MapMarker.Kind value), or -1 when the map never remembers it: a POI by
## its PoiDef kind, a boss structure, an item pile, a chest (a big chest by its template id), any template whose
## map_memory is ONCE_SEEN; never a creature, the hero or the boss.
func kind_for(e: Entity) -> int:
	if e == null or not e.is_alive():
		return -1
	if e.poi_def != null:
		match e.poi_def.kind:
			Enums.PoiKind.TRADER:
				return MapMarker.Kind.TRADER
			Enums.PoiKind.QUEST_GIVER:
				return MapMarker.Kind.QUEST_GIVER
			Enums.PoiKind.FOUNTAIN:
				return MapMarker.Kind.FOUNTAIN
			Enums.PoiKind.CLUE_SITE:
				return MapMarker.Kind.CLUE_SITE
			Enums.PoiKind.CAMPFIRE:
				return MapMarker.Kind.CAMP
			Enums.PoiKind.LANDMARK:
				return MapMarker.Kind.LANDMARK
	if e.is_structure():
		return MapMarker.Kind.STRUCTURE
	if e.boss_def != null or e.brain != null or e.faction == Enums.Faction.PLAYER:
		return -1
	if e.is_pile():
		return MapMarker.Kind.PILE
	if e.interact == Enums.InteractKind.CHEST:
		if _shrine_chests.has(e.id):
			return MapMarker.Kind.SHRINE
		if e.template != null and String(e.template.id).contains("big"):
			return MapMarker.Kind.BIG_CHEST
		return MapMarker.Kind.CHEST
	if e.template != null and e.template.map_memory == Enums.MapMemory.ONCE_SEEN:
		return MapMarker.Kind.OTHER
	return -1


## The legend category of marker kind [param kind] for entity [param e] (GDD §14.2): the template's map_category when
## it names one, else the kind's.
func category_for(kind: int, e: Entity) -> int:
	if e != null and e.template != null and e.template.map_category != Enums.MapCategory.NONE:
		return e.template.map_category
	match kind:
		MapMarker.Kind.CAMP, MapMarker.Kind.TRADER:
			return Enums.MapCategory.TRADERS
		MapMarker.Kind.QUEST_GIVER, MapMarker.Kind.QUEST_SITE, MapMarker.Kind.LANDMARK:
			return Enums.MapCategory.QUESTS
		MapMarker.Kind.FOUNTAIN:
			return Enums.MapCategory.FOUNTAINS
		MapMarker.Kind.CHEST, MapMarker.Kind.BIG_CHEST, MapMarker.Kind.SHRINE, MapMarker.Kind.PILE:
			return Enums.MapCategory.CHESTS
		MapMarker.Kind.CLUE_SITE, MapMarker.Kind.STRUCTURE, MapMarker.Kind.LAIR, MapMarker.Kind.INTEL_CIRCLE, \
				MapMarker.Kind.OUTLINE:
			return Enums.MapCategory.HUNT
	return Enums.MapCategory.NONE


## True when entity [param e] belongs to The Hunt (GDD §14.4): a structure, a clue site of this hunt's boss, a template
## whose hunt_for lists the boss, or an entity flagged by [method set_hunt_entity] (a clue quest's giver).
func is_hunt(e: Entity) -> bool:
	if e == null:
		return false
	if _hunt_entities.has(e.id) or e.is_structure():
		return true
	if e.poi_def != null and e.poi_def.kind == Enums.PoiKind.CLUE_SITE:
		return boss_id.is_empty() or e.poi_def.clue_boss == boss_id
	return e.template != null and not boss_id.is_empty() and e.template.hunt_for.has(boss_id)


# The marker of [param e], added when the map remembers it (unseen, unmapped); null when it never does.
func _remember(e: Entity) -> MapMarker:
	if e == null:
		return null
	var existing := of_entity(e.id)
	if existing != null:
		if existing.stale:
			existing.stale = false
			_touch(existing)
		return existing
	var kind := kind_for(e)
	if kind < 0:
		return null
	var hunt := is_hunt(e)
	var category := Enums.MapCategory.HUNT if hunt else category_for(kind, e)
	var marker := add_entity_mark(e, kind, category, hunt)
	marker.state = _initial_state(kind)
	return marker


static func _initial_state(kind: int) -> StringName:
	match kind:
		MapMarker.Kind.FOUNTAIN:
			return MapMarker.STATE_READY
		MapMarker.Kind.QUEST_GIVER:
			return MapMarker.STATE_OFFERED
		MapMarker.Kind.CLUE_SITE:
			return MapMarker.STATE_UNINSPECTED
		MapMarker.Kind.STRUCTURE:
			return MapMarker.STATE_INTACT
		MapMarker.Kind.CHEST, MapMarker.Kind.BIG_CHEST, MapMarker.Kind.SHRINE:
			return MapMarker.STATE_UNOPENED
	return MapMarker.STATE_NONE


func _add(marker: MapMarker) -> void:
	_by_id[marker.id] = marker
	_order.append(marker.id)
	_touch(marker)


func _touch(marker: MapMarker) -> void:
	marker.revision += 1
	_changed()


func _changed() -> void:
	revision += 1
	dirty = true
