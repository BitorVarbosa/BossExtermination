class_name LairIntel
extends RefCounted
## Lair Intel (GDD §12.4, §14.5, §18.6): how much the hero knows of the boss's lair, 0 to 3, never dropping. Every
## source adds +1 (a rumor, a clue site, a clue quest, a destroyed boss structure, a Pyraxis raid survived); a gain
## at 3 is lost, though the source still counts. Two sources only set a floor of 1: the first step onto an
## exclusive-biome cell and the first sight of a boss structure. What each level adds to the maps: 1 the exclusive
## region's outline and name, 2 a "?" circle of radius 4 around every structure not yet seen or mapped (its centre
## offset up to 3 cells by a hash of the world seed and the structure's id, never a draw), 3 the lair. Seeing or
## mapping a structure, or seeing the lair, marks it exactly at any level. A gain records a toast (ANNOUNCE
## [constant ANNOUNCE_ID]) and a log line in run.recorder.
##
## Structure-driven Intel never calls the bosses module (B6): WorldSession (B7) calls [method on_structure_destroyed]
## when a boss structure dies and [method on_structure_mapped] when one is mapped; PoiWorld.close_round calls
## [method on_structure_seen] for a first-seen structure. Pure core; run state, never saved. The POIs module (B5) owns
## it. Pyraxis's hoard circle and The Gleaming One's tendrils (M3b) are not implemented.

## The highest level.
const MAX_LEVEL := 3
## The ANNOUNCE id of an Intel gain (the hunt toast, GDD §15.3).
const ANNOUNCE_ID := &"lair_intel"
## Source: a trader's rumor (+1; the sources are counted in [member uses], which the HUNT block shows).
const SOURCE_RUMOR := &"rumor"
## Source: a clue site inspected (+1).
const SOURCE_CLUE_SITE := &"clue_site"
## Source: a clue quest turned in (+1).
const SOURCE_CLUE_QUEST := &"clue_quest"
## Source: a boss structure destroyed (+1).
const SOURCE_STRUCTURE := &"structure"
## Source: a Pyraxis raid survived (+1; M3b).
const SOURCE_RAID := &"raid"
## Floor source: the first step onto an exclusive-biome cell (Intel = max(Intel, 1)).
const SOURCE_ENTRY := &"entry"
## Floor source: the first sight of a boss structure (Intel = max(Intel, 1)).
const SOURCE_SIGHT := &"sight"
## The Gleaming One's manifestation (Intel = 3; M3b).
const SOURCE_MANIFEST := &"manifest"
## The Intel 2 circle's radius (GDD §12.4: 4).
const CIRCLE_RADIUS := 4
## The Intel 2 circle centre's largest offset from its structure, per axis (GDD §12.4: 3).
const CIRCLE_OFFSET := 3

## The current level (0-3).
var level: int = 0
## The hunt's boss (its names, colour, rumor lines and exclusive biome).
var boss: BossDef
## The exclusive region's index in WorldMap.regions (-1 unknown).
var exclusive_region: int = -1
## The exclusive region's name ("The Necropolis").
var exclusive_name: String = ""
## The lair's centre.
var lair_cell: Vector2i = Vector2i(-1, -1)
## The world seed the circle offsets hash.
var world_seed: int = 0
## The boss structures' entity ids, in placement order.
var structure_ids: Array[int] = []
## Each structure's cell.
var structure_cells: Dictionary[int, Vector2i] = {}
## The structures seen or mapped (marked exactly).
var known_structures: Dictionary[int, bool] = {}
## The structures destroyed.
var destroyed_structures: Dictionary[int, bool] = {}
## The Intel 2 circles still drawn: structure id → circle centre.
var circles: Dictionary[int, Vector2i] = {}
## True once the lair is marked (Intel 3, or seen).
var lair_marked: bool = false
## Each source's uses, gains lost at 3 included (keys: the SOURCE_ constants).
var uses: Dictionary[StringName, int] = {}
## The gains in order: [code]{round, source, level}[/code] (level after the gain).
var history: Array[Dictionary] = []
## The round the first step onto an exclusive-biome cell raised Intel (-1: never; the domain banner reads it).
var entry_raised_round: int = -1
## True once the hero has stepped on an exclusive-biome cell.
var entered_domain: bool = false
## The map memory it marks (null: no markers).
var markers: MapMarkers

var _outline_marker: int = 0
var _lair_marker: int = 0
var _circle_markers: Dictionary[int, int] = {}


## The Intel of [param world]'s hunt: its boss, exclusive region, lair and structures; [param marks] receives the
## outline, the circles and the lair (may be null).
static func create(world: BuiltWorld, marks: MapMarkers = null) -> LairIntel:
	var intel := LairIntel.new()
	intel.markers = marks
	if world == null:
		return intel
	intel.boss = world.boss
	intel.world_seed = world.run_seed
	intel.lair_cell = world.lair_cell
	intel.exclusive_region = world.exclusive_region
	if world.map != null and world.exclusive_region >= 0 and world.exclusive_region < world.map.regions.size():
		intel.exclusive_name = world.map.regions[world.exclusive_region].display_name
	if intel.exclusive_name.is_empty() and world.boss != null:
		intel.exclusive_name = world.boss.exclusive_region_name
	for site: PlacedSite in world.sites_of(Enums.SiteKind.STRUCTURE):
		if site.entity_id != 0:
			intel.add_structure(site.entity_id, site.cell)
	return intel


## Registers a boss structure (its entity id and cell); its Intel 2 circle comes with level 2.
func add_structure(entity_id: int, cell: Vector2i) -> void:
	if entity_id <= 0 or structure_cells.has(entity_id):
		return
	structure_ids.append(entity_id)
	structure_cells[entity_id] = cell


## +[param amount] Intel from [param source] (a SOURCE_ constant) on round [param round_index], with its toast and log
## line in [param run]'s recorder (null run: none). Returns true when the level rose; a gain at 3 is lost but the
## source still counts.
func gain(run: RunSession, source: StringName, round_index: int = -1, amount: int = 1) -> bool:
	uses[source] = uses.get(source, 0) + 1
	if level >= MAX_LEVEL or amount <= 0:
		return false
	return _set_level(run, mini(MAX_LEVEL, level + amount), source, round_index)


## Raises Intel to at least [param floor_level] (the free Intel 1 of an entry or a structure sighting, the
## manifestation's 3); true when it rose. A floor source counts only when it raises.
func raise_to(run: RunSession, floor_level: int, source: StringName, round_index: int = -1) -> bool:
	var target := clampi(floor_level, 0, MAX_LEVEL)
	if target <= level:
		return false
	uses[source] = uses.get(source, 0) + 1
	return _set_level(run, target, source, round_index)


## The hero ended a round on [param cell] of [param map]: the first step onto an exclusive-biome cell (the exclusive
## region or a structure's patch) sets Intel to at least 1 (GDD §12.4). True when this call raised Intel.
func note_cell(run: RunSession, map: WorldMap, cell: Vector2i, round_index: int = -1) -> bool:
	if entered_domain or map == null:
		return false
	var in_biome := boss != null and boss.exclusive_biome != null and map.biome_of(cell) == boss.exclusive_biome
	var in_region := exclusive_region >= 0 and map.region_index_at(cell) == exclusive_region
	if not in_biome and not in_region:
		return false
	entered_domain = true
	if raise_to(run, 1, SOURCE_ENTRY, round_index):
		entry_raised_round = round_index
		return true
	return false


## The first sight of boss structure [param entity_id]: Intel at least 1, and the structure is marked exactly (its
## circle goes).
func on_structure_seen(run: RunSession, entity_id: int, round_index: int = -1) -> void:
	if not structure_cells.has(entity_id):
		return
	_know_structure(entity_id)
	raise_to(run, 1, SOURCE_SIGHT, round_index)


## Boss structure [param entity_id] was mapped (Magic Mapping): marked exactly, its circle goes; Intel unchanged.
func on_structure_mapped(entity_id: int) -> void:
	if structure_cells.has(entity_id):
		_know_structure(entity_id)


## Boss structure [param entity_id] was destroyed (B7 wires it to the structure's death): +[param amount] Intel
## (StructureDef.intel, 1) and it is marked exactly. Once per structure.
func on_structure_destroyed(run: RunSession, entity_id: int, round_index: int = -1, amount: int = 1) -> void:
	if destroyed_structures.has(entity_id):
		return
	destroyed_structures[entity_id] = true
	if not structure_cells.has(entity_id):
		structure_ids.append(entity_id)
		structure_cells[entity_id] = Vector2i(-1, -1)
	_know_structure(entity_id)
	gain(run, SOURCE_STRUCTURE, round_index, amount)


## The lair (or the boss on it) was seen: marked exactly at any Intel (GDD §12.2 "First sight").
func note_lair_seen() -> void:
	_mark_lair()


## The number of uses of [param source].
func uses_of(source: StringName) -> int:
	return uses.get(source, 0)


## The objective tracker's Hunt row while the lair is hidden: "Find Morvath's lair (Intel 1/3)".
func tracker_line() -> String:
	var boss_name := boss.display_name if boss != null else "the boss"
	return "Find %s's lair (Intel %d/%d)" % [boss_name, level, MAX_LEVEL]


## The HUNT block's "Next" line (GDD §14.5).
func next_line() -> String:
	var boss_name := boss.display_name if boss != null else "the boss"
	match level:
		0:
			return "Find clues: clue sites, clue quests, rumors from traders, or %s's land." % boss_name
		1:
			return "Its land is known. Intel 2 marks its structures."
		2:
			return "Search the circles. Intel 3 marks the lair."
	return "The lair is marked."


## The toast and log line of a gain to [param new_level] ("Lair Intel 2/3: the Cursed Graveyards are marked on your
## map.").
func gain_text(new_level: int) -> String:
	var what := ""
	match new_level:
		1:
			what = "%s is marked on your map" % _lower_article(exclusive_name if not exclusive_name.is_empty()
					else "its land")
		2:
			what = "the %s are marked on your map" % _structures_name()
		_:
			what = "%s's lair is marked on your map" % (boss.display_name if boss != null else "the boss")
	return "Lair Intel %d/%d: %s." % [new_level, MAX_LEVEL, what]


## The rumor line spoken at the current level (BossDef.rumor_lines[level - 1]) by a trader on [param from_cell] of
## [param map]: {direction} is the 8-way compass word from the trader toward the lair, {region} the last region on
## that line before the exclusive one. "" without a line.
func rumor_line(map: WorldMap, from_cell: Vector2i) -> String:
	if boss == null or level < 1 or level > boss.rumor_lines.size():
		return ""
	var tokens := {"direction": HuntText.compass_toward(from_cell, lair_cell), "boss": boss.display_name,
		"exclusive": exclusive_name, "region": region_before_lair(map, from_cell)}
	return HuntText.format(boss.rumor_lines[level - 1], tokens)


## The name of the last region on the line from [param from_cell] toward the lair before the exclusive region (the
## trader's own region when the line meets none); "" without a map.
func region_before_lair(map: WorldMap, from_cell: Vector2i) -> String:
	if map == null:
		return ""
	var last := map.region_of(from_cell)
	for c: Vector2i in HuntText.line_cells(from_cell, lair_cell):
		var r := map.region_index_at(c)
		if r == WorldMap.NO_REGION:
			continue
		if r == exclusive_region:
			break
		last = map.regions[r] if r < map.regions.size() else last
	return last.display_name if last != null else ""


## The Intel 2 circle centre of structure [param entity_id]: its cell offset by up to [constant CIRCLE_OFFSET] cells on
## each axis, from a hash of the world seed and the id (never a stream draw).
func circle_center(entity_id: int) -> Vector2i:
	var cell: Vector2i = structure_cells.get(entity_id, Vector2i(-1, -1))
	var h := SeedService.stream_hash(world_seed, "intel_circle:%d" % entity_id)
	var span := CIRCLE_OFFSET * 2 + 1
	@warning_ignore("integer_division")
	var dy := (h / span) % span - CIRCLE_OFFSET
	return cell + Vector2i(h % span - CIRCLE_OFFSET, dy)


func _set_level(run: RunSession, new_level: int, source: StringName, round_index: int) -> bool:
	if new_level <= level:
		return false
	var old := level
	level = new_level
	history.append({"round": round_index, "source": source, "level": level})
	if old < 1 and level >= 1:
		_outline()
	if old < 2 and level >= 2:
		_draw_circles()
	if level >= 3:
		_mark_lair()
	if run != null and run.recorder != null:
		var text := gain_text(level)
		var banner := VisualEvent.announce(ANNOUNCE_ID, text)
		# Gate D: the new level rides on the announcement (the HUD sounds the lair's marking, GDD §16.13).
		banner.int_value = level
		run.recorder.emit(banner)
		run.recorder.emit(VisualEvent.log_line(text, VisualEvent.TONE_PROGRESS))
	return true


func _know_structure(entity_id: int) -> void:
	known_structures[entity_id] = true
	circles.erase(entity_id)
	if markers != null and _circle_markers.has(entity_id):
		markers.remove(_circle_markers[entity_id])
		_circle_markers.erase(entity_id)


func _outline() -> void:
	if markers == null or _outline_marker != 0:
		return
	var anchor := lair_cell
	var marker := markers.add_mark(MapMarker.Kind.OUTLINE, anchor, Enums.MapCategory.HUNT, true, exclusive_name, 0,
			exclusive_region)
	_outline_marker = marker.id


func _draw_circles() -> void:
	var label := "Rumored %s" % _structure_name()
	for entity_id: int in structure_ids:
		if known_structures.has(entity_id) or destroyed_structures.has(entity_id):
			continue
		var centre := circle_center(entity_id)
		circles[entity_id] = centre
		if markers != null:
			var marker := markers.add_mark(MapMarker.Kind.INTEL_CIRCLE, centre, Enums.MapCategory.HUNT, true, label,
					CIRCLE_RADIUS)
			_circle_markers[entity_id] = marker.id


func _mark_lair() -> void:
	if lair_marked:
		return
	lair_marked = true
	if markers != null and _lair_marker == 0:
		var boss_name := boss.display_name if boss != null else "The boss"
		var marker := markers.add_mark(MapMarker.Kind.LAIR, lair_cell, Enums.MapCategory.HUNT, true,
				"%s's lair" % boss_name)
		_lair_marker = marker.id


func _structure_name() -> String:
	if boss != null and boss.structure != null and not boss.structure.display_name.is_empty():
		return boss.structure.display_name
	return "structure"


func _structures_name() -> String:
	if boss != null and boss.structure != null and not boss.structure.display_name.is_empty():
		return boss.structure.display_name + "s"
	return "boss's structures"


static func _lower_article(text: String) -> String:
	if text.begins_with("The "):
		return "the " + text.substr(4)
	return text
