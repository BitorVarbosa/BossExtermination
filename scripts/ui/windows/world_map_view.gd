class_name WorldMapView
extends Control
## The World Map's viewport (GDD §14.2-14.5, §14.8; mockup screen 8): the island's terrain quad (WorldMapTexture's
## shader: explored cells in their colour, dimmed out of view, the silhouette, the sea) at a whole pitch, then the
## region borders and labels, the exclusive region's outline, the Intel and quest circles, the markers (12 × 12 UI
## icons, The Hunt's in the boss's colour with a 1.2-s pulsing ring), the creatures in view, the flag, you and the
## keyboard cursor, plus the dotted path preview with its step count. Three zoom steps (Island = the fit pitch,
## Region = 2×, Local = 4×); no pan at Island, else the view pans until the island's edge reaches the centre. Icons stay
## 12 × 12 at every step; circles, outlines and borders scale with the map. The window (WorldMapWindow) owns the
## input; this control draws and answers what lies under a point.
##
## BE phase D4 (GDD §14.2): the unexplored island's coast is outlined 1 px (the silhouette against the sea); markers
## added since the map was last open ping once ([method ping]: a ring growing out of the marker after the unroll); and
## the region labels step aside from the hero's mark, the icons and each other (up, down, then sideways), so no label
## covers what the map points at.

## Emitted when the zoom step or the pan changed (the window's title and zoom row follow).
signal view_changed

## The zoom steps.
enum Zoom { ISLAND, REGION, LOCAL }

## The icons' side in canvas px (GDD §14.3).
const ICON := 12
## The pulse's period in seconds (GDD §14.4).
const PULSE_SECONDS := 1.2
## The steps a Shift+arrow moves the cursor.
const FAST_STEP := 8
## The icon textures by kind and state.
const ICONS := {
	&"camp": preload("res://assets/icons/map/hunters_camp.png"),
	&"trader": preload("res://assets/icons/map/trader.png"),
	&"quest_offered": preload("res://assets/icons/map/quest_offered.png"),
	&"quest_accepted": preload("res://assets/icons/map/quest_accepted.png"),
	&"quest_ready": preload("res://assets/icons/map/quest_ready.png"),
	&"quest_done": preload("res://assets/icons/map/quest_giver.png"),
	&"fountain_ready": preload("res://assets/icons/map/fountain_ready.png"),
	&"fountain_cooling": preload("res://assets/icons/map/fountain_cooling.png"),
	&"fountain_scorched": preload("res://assets/icons/map/fountain_scorched.png"),
	&"clue": preload("res://assets/icons/map/clue_site.png"),
	&"clue_inspected": preload("res://assets/icons/map/clue_inspected.png"),
	&"chest": preload("res://assets/icons/map/chest.png"),
	&"big_chest": preload("res://assets/icons/map/big_chest.png"),
	&"shrine": preload("res://assets/icons/map/guarded_shrine.png"),
	&"pile": preload("res://assets/icons/map/item_pile.png"),
	&"structure": preload("res://assets/icons/map/structure_grave.png"),
	&"structure_destroyed": preload("res://assets/icons/map/structure_destroyed.png"),
	&"lair": preload("res://assets/icons/map/boss_lair.png"),
	&"rumored": preload("res://assets/icons/map/rumored_structure.png"),
	&"boss": preload("res://assets/icons/map/boss_skull.png"),
	&"flag": preload("res://assets/icons/map/travel_flag.png"),
	&"you": preload("res://assets/icons/map/you.png"),
	&"you_diagonal": preload("res://assets/icons/map/you_diagonal.png"),
}
## Draw order by marker kind, bottom → top (GDD §14.3).
const DRAW_ORDER := {
	MapMarker.Kind.OUTLINE: 0, MapMarker.Kind.INTEL_CIRCLE: 1, MapMarker.Kind.QUEST_SITE: 1, MapMarker.Kind.PILE: 2,
	MapMarker.Kind.CHEST: 3, MapMarker.Kind.BIG_CHEST: 3, MapMarker.Kind.SHRINE: 3, MapMarker.Kind.TRADER: 4,
	MapMarker.Kind.CAMP: 4, MapMarker.Kind.FOUNTAIN: 5, MapMarker.Kind.QUEST_GIVER: 6, MapMarker.Kind.LANDMARK: 6,
	MapMarker.Kind.OTHER: 6, MapMarker.Kind.CLUE_SITE: 7, MapMarker.Kind.STRUCTURE: 7, MapMarker.Kind.LAIR: 7,
}

## The legend categories shown (Enums.MapCategory → bool); the window owns the choice.
var shown: Dictionary = {}
## Recall mode: only these cells are selectable; everything else is dimmed (GDD §14.2 "Recall mode").
var recall_cells: Array[Vector2i] = []
## The travel flag (Vector2i(-1, -1): none).
var flag: Vector2i = Vector2i(-1, -1)

var _run: RunSession = null
var _map: WorldMap = null
var _texture: WorldMapTexture = null
var _terrain: TextureRect
var _overlay: Control
var _zoom: int = Zoom.ISLAND
var _fit: int = 2
var _origin: Vector2 = Vector2.ZERO
var _cursor: Vector2i = Vector2i.ZERO
var _cursor_shown: bool = false
var _path: Array[Vector2i] = []
var _path_goal: Vector2i = Vector2i(-1, -1)
var _borders: PackedVector2Array = PackedVector2Array()
var _outline: PackedVector2Array = PackedVector2Array()
var _outline_region: int = -1
# BE phase D4: the coast of the unexplored land (segment pairs in cell units), the pings in flight (marker id ->
# UiMotion.now() when it starts) and the label rects drawn last (tests).
var _coast: PackedVector2Array = PackedVector2Array()
var _pings: Dictionary[int, float] = {}
var _label_rects: Array[Rect2] = []

## BE phase D4 (GDD §14.2): a ping's length, its ring's radius from and to (canvas px) and its delay after the opening
## (the unroll's 0.25 s).
const PING_SECONDS := 0.8
const PING_RADIUS := Vector2(6.0, 20.0)
const PING_DELAY := 0.25
## BE phase D4: the room a region label keeps around the hero's mark and the icons.
const LABEL_MARGIN := 2.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_terrain = TextureRect.new()
	_terrain.name = "Terrain"
	_terrain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_terrain.stretch_mode = TextureRect.STRETCH_SCALE
	_terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_terrain)
	_overlay = Control.new()
	_overlay.name = "Markers"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_markers)
	add_child(_overlay)
	for category: int in [Enums.MapCategory.HUNT, Enums.MapCategory.QUESTS, Enums.MapCategory.TRADERS,
			Enums.MapCategory.FOUNTAINS, Enums.MapCategory.CHESTS, Enums.MapCategory.REGIONS]:
		shown[category] = true


func _ready() -> void:
	resized.connect(_on_resized)


func _process(_delta: float) -> void:
	# The pulses and the breathing ring are drawn from the clock (Reduce flashing holds them still).
	if is_visible_in_tree() and (not bool(Settings.get_value(Settings.REDUCE_FLASHING)) or not _pings.is_empty()):
		_overlay.queue_redraw()


## Binds the run's island (bakes or reuses its colours, uploads its masks, precomputes the borders).
func bind(run: RunSession) -> void:
	_run = run
	_map = run.current_floor if run != null else null
	_texture = WorldMapTexture.for_map(_map)
	_terrain.texture = _texture.colors()
	_terrain.material = _texture.material()
	_build_borders()
	if _map != null and run.player != null:
		_cursor = run.player.cell
	_fit_pitch()
	center_on(_cursor)


## The island's size in cells.
func map_size() -> Vector2i:
	return Vector2i(_map.width, _map.height) if _map != null else Vector2i.ONE


## The current pitch (canvas px per cell).
func pitch() -> int:
	return _fit * (1 << _zoom)


## The fit pitch (Island).
func fit_pitch() -> int:
	return _fit


## The zoom step (Zoom).
func zoom_step() -> int:
	return _zoom


## The zoom step's name ("ISLAND", "REGION", "LOCAL").
func zoom_name() -> String:
	return ["ISLAND", "REGION", "LOCAL"][_zoom]


## Sets the zoom step, keeping [param about] (a point in this control) over the same cell.
func set_zoom(step: int, about: Vector2 = Vector2(-1, -1)) -> void:
	step = clampi(step, Zoom.ISLAND, Zoom.LOCAL)
	if step == _zoom:
		return
	if about.x < 0.0:
		about = size / 2.0
	var at := (about - _origin) / float(pitch())
	_zoom = step
	_origin = about - at * float(pitch())
	_clamp_origin()
	_layout_terrain()
	view_changed.emit()


## Zooms one step in (+1) or out (-1) about [param about].
func zoom_by(delta: int, about: Vector2 = Vector2(-1, -1)) -> void:
	set_zoom(_zoom + delta, about)


## Centres the view on [param cell] (no effect at Island: the island fits).
func center_on(cell: Vector2i) -> void:
	_origin = size / 2.0 - (Vector2(cell) + Vector2(0.5, 0.5)) * float(pitch())
	_clamp_origin()
	_layout_terrain()


## Pans the view by [param delta] canvas px.
func pan_by(delta: Vector2) -> void:
	_origin += delta
	_clamp_origin()
	_layout_terrain()
	view_changed.emit()


## The keyboard cursor's cell.
func cursor() -> Vector2i:
	return _cursor


## Moves the keyboard cursor to [param cell] (kept on the island; the view pans to keep it 4 cells inside) and
## previews the path to it.
func set_cursor(cell: Vector2i, shown_cursor: bool = true) -> void:
	var bounds := map_size()
	_cursor = Vector2i(clampi(cell.x, 0, bounds.x - 1), clampi(cell.y, 0, bounds.y - 1))
	_cursor_shown = shown_cursor
	var at := cell_rect(_cursor)
	var margin := 4.0 * pitch()
	if _zoom != Zoom.ISLAND:
		var shift := Vector2.ZERO
		if at.position.x < margin:
			shift.x = margin - at.position.x
		elif at.end.x > size.x - margin:
			shift.x = size.x - margin - at.end.x
		if at.position.y < margin:
			shift.y = margin - at.position.y
		elif at.end.y > size.y - margin:
			shift.y = size.y - margin - at.end.y
		if shift != Vector2.ZERO:
			pan_by(shift)
	preview_path(_cursor)
	_overlay.queue_redraw()


## Previews the travel path to [param cell] (an explored reachable cell; else to the nearest explored cell toward it).
func preview_path(cell: Vector2i) -> void:
	_path = []
	_path_goal = Vector2i(-1, -1)
	if _run == null or _run.queries == null or _map == null or not _map.in_bounds(cell):
		_overlay.queue_redraw()
		return
	var goal := travel_goal(cell)
	if goal.x >= 0:
		_path = _run.queries.travel_path(goal)
		_path_goal = goal
	_overlay.queue_redraw()


## The shown path (tests).
func shown_path() -> Array[Vector2i]:
	return _path.duplicate()


## Where a click on [param cell] travels to: the cell itself when explored and walkable, else the explored walkable
## cell nearest to it with a known path (the edge of the known map, GDD §14.2); (-1, -1) when there is none.
func travel_goal(cell: Vector2i) -> Vector2i:
	if _run == null or _map == null or _run.queries == null or _run.player == null:
		return Vector2i(-1, -1)
	if _map.is_explored(cell) and _map.is_walkable(cell):
		return cell
	var entity := _blocking_entity(cell)
	if entity != null and _map.is_explored(cell):
		return cell
	for radius in range(1, 40):
		var best := Vector2i(-1, -1)
		var best_distance := INF
		for y in range(cell.y - radius, cell.y + radius + 1):
			for x in range(cell.x - radius, cell.x + radius + 1):
				if absi(x - cell.x) != radius and absi(y - cell.y) != radius:
					continue
				var c := Vector2i(x, y)
				if not _map.in_bounds(c) or not _map.is_explored(c) or not _map.is_walkable(c):
					continue
				var distance := Vector2(c - cell).length_squared()
				if distance < best_distance:
					best_distance = distance
					best = c
		if best.x >= 0 and (best == _run.player.cell or not _run.queries.travel_path(best).is_empty()):
			return best
	return Vector2i(-1, -1)


## The cell under [param point] (this control's coordinates).
func cell_at(point: Vector2) -> Vector2i:
	var at := (point - _origin) / float(pitch())
	return Vector2i(floori(at.x), floori(at.y))


## The rect of [param cell] in this control's coordinates.
func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_origin + Vector2(cell) * float(pitch()), Vector2(pitch(), pitch()))


## The centre of [param cell] in this control's coordinates.
func cell_center(cell: Vector2i) -> Vector2:
	return (_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * float(pitch())).round()


## The markers drawn (shown categories, in draw order, bottom → top).
func visible_markers() -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	var markers := _markers()
	if markers == null:
		return out
	for marker: MapMarker in markers.all():
		if marker.category != Enums.MapCategory.NONE and not bool(shown.get(marker.category, true)):
			continue
		if marker.kind == MapMarker.Kind.OUTLINE and not bool(shown.get(Enums.MapCategory.HUNT, true)):
			continue
		out.append(marker)
	out.sort_custom(func(a: MapMarker, b: MapMarker) -> bool:
		var oa := _order_of(a)
		var ob := _order_of(b)
		return oa < ob if oa != ob else a.id < b.id)
	return out


## The markers whose icon (or circle) covers [param point], top first (the tooltip lists them all).
func markers_at(point: Vector2) -> Array[MapMarker]:
	var out: Array[MapMarker] = []
	var markers := visible_markers()
	for i in range(markers.size() - 1, -1, -1):
		var marker := markers[i]
		if marker.kind == MapMarker.Kind.OUTLINE:
			continue
		if marker.is_circle():
			if point.distance_to(cell_center(marker.cell)) <= float(marker.radius * pitch()) + 2.0:
				out.append(marker)
			continue
		if icon_rect(marker.cell).grow(1.0).has_point(point):
			out.append(marker)
	return out


## The rect an icon on [param cell] is drawn in (12 × 12 centred on the cell).
func icon_rect(cell: Vector2i) -> Rect2:
	var center := cell_center(cell)
	return Rect2(center - Vector2(ICON, ICON) / 2.0, Vector2(ICON, ICON))


## The icon of [param marker] (null for a circle or an outline).
static func icon_of(marker: MapMarker) -> Texture2D:
	match marker.kind:
		MapMarker.Kind.CAMP:
			return ICONS[&"camp"]
		MapMarker.Kind.TRADER:
			return ICONS[&"trader"]
		MapMarker.Kind.QUEST_GIVER:
			match marker.state:
				MapMarker.STATE_ACCEPTED:
					return ICONS[&"quest_accepted"]
				MapMarker.STATE_TURN_IN:
					return ICONS[&"quest_ready"]
				MapMarker.STATE_DONE:
					return ICONS[&"quest_done"]
			return ICONS[&"quest_offered"]
		MapMarker.Kind.FOUNTAIN:
			match marker.state:
				MapMarker.STATE_COOLING:
					return ICONS[&"fountain_cooling"]
				MapMarker.STATE_SCORCHED:
					return ICONS[&"fountain_scorched"]
			return ICONS[&"fountain_ready"]
		MapMarker.Kind.CLUE_SITE:
			return ICONS[&"clue_inspected"] if marker.state == MapMarker.STATE_INSPECTED else ICONS[&"clue"]
		MapMarker.Kind.CHEST:
			return ICONS[&"chest"]
		MapMarker.Kind.BIG_CHEST:
			return ICONS[&"big_chest"]
		MapMarker.Kind.SHRINE:
			return ICONS[&"shrine"]
		MapMarker.Kind.PILE:
			return ICONS[&"pile"]
		MapMarker.Kind.STRUCTURE:
			return ICONS[&"structure_destroyed"] if marker.state == MapMarker.STATE_DESTROYED else ICONS[&"structure"]
		MapMarker.Kind.LAIR:
			return ICONS[&"lair"]
		MapMarker.Kind.INTEL_CIRCLE:
			return ICONS[&"rumored"]
	return null


## Whether [param marker] pulses now (GDD §14.4: Hunt markers that still matter).
static func pulses(marker: MapMarker) -> bool:
	if not marker.hunt:
		return false
	match marker.kind:
		MapMarker.Kind.STRUCTURE:
			return marker.state != MapMarker.STATE_DESTROYED
		MapMarker.Kind.CLUE_SITE:
			return marker.state != MapMarker.STATE_INSPECTED
		MapMarker.Kind.QUEST_GIVER:
			return marker.state != MapMarker.STATE_DONE
	return true


## BE phase D4 (GDD §14.2): the markers [param marker_ids] ping once, starting [constant PING_DELAY] s from now (after
## the unroll).
func ping(marker_ids: Array[int]) -> void:
	var start := UiMotion.now() + PING_DELAY
	for id: int in marker_ids:
		_pings[id] = start
	_overlay.queue_redraw()


## BE phase D4: the markers pinging now (tests).
func pinging() -> Array[int]:
	var out: Array[int] = []
	for id: int in _pings:
		out.append(id)
	return out


## BE phase D4: the region labels' rects as last drawn (tests: none covers the hero or an icon).
func label_rects() -> Array[Rect2]:
	return _label_rects.duplicate()


## BE phase D4: the coast outline's segments (tests).
func coast_segments() -> int:
	@warning_ignore("integer_division")
	return _coast.size() / 2


## Re-reads the island's masks (after a round, when the map opens).
func refresh() -> void:
	if _texture != null:
		_texture.update_masks()
	_build_borders()
	_overlay.queue_redraw()


# --- Layout ------------------------------------------------------------------------------------------------------


func _fit_pitch() -> void:
	var bounds := map_size()
	var room := size if size.x > 0.0 else Vector2(528, 473)
	_fit = maxi(2, floori(minf(room.x / bounds.x, room.y / bounds.y)))


func _clamp_origin() -> void:
	var extent := Vector2(map_size()) * float(pitch())
	if _zoom == Zoom.ISLAND or (extent.x <= size.x and extent.y <= size.y):
		_origin = ((size - extent) / 2.0).round()
		return
	var half := size / 2.0
	_origin.x = clampf(_origin.x, half.x - extent.x, half.x)
	_origin.y = clampf(_origin.y, half.y - extent.y, half.y)
	_origin = _origin.round()


func _layout_terrain() -> void:
	_terrain.position = _origin
	_terrain.size = Vector2(map_size()) * float(pitch())
	_overlay.queue_redraw()


func _on_resized() -> void:
	var old := _fit
	_fit_pitch()
	if old != _fit:
		center_on(_cursor)
	else:
		_clamp_origin()
		_layout_terrain()


# --- Drawing ------------------------------------------------------------------------------------------------------


func _draw_markers() -> void:
	if _map == null:
		return
	var now := UiMotion.now()
	var still := bool(Settings.get_value(Settings.REDUCE_FLASHING))
	var wave := 1.0 if still else 0.7 + 0.3 * sin(TAU * now / PULSE_SECONDS)
	var hunt := HuntInfo.color(_run)
	var p := float(pitch())
	# BE phase D4 (GDD §14.2): the unexplored land's coast, 1 px in the border colour.
	if not _coast.is_empty():
		var coast := PackedVector2Array()
		for point: Vector2 in _coast:
			coast.append(_origin + point * p)
		_overlay.draw_multiline(coast, UiPalette.BORDER_HI, 1.0)
	# Region borders (dotted where a discovered region meets another).
	if bool(shown.get(Enums.MapCategory.REGIONS, true)) and not _borders.is_empty():
		var shifted := PackedVector2Array()
		for point: Vector2 in _borders:
			shifted.append(_origin + point * p)
		_overlay.draw_multiline(shifted, Color(UiPalette.BORDER_HI, 0.55), 1.0)
	# The exclusive region's outline (Intel 1), pulsing 70 ↔ 30 %.
	if not _outline.is_empty() and bool(shown.get(Enums.MapCategory.HUNT, true)):
		var shifted_outline := PackedVector2Array()
		for point: Vector2 in _outline:
			shifted_outline.append(_origin + point * p)
		var alpha := 0.7 if still else 0.5 + 0.2 * sin(TAU * now / PULSE_SECONDS)
		_overlay.draw_multiline(shifted_outline, Color(hunt, alpha), 1.0)
	var markers := visible_markers()
	# Circles first (Intel, quest sites), then labels, then icons.
	for marker: MapMarker in markers:
		if not marker.is_circle():
			continue
		var color := hunt if marker.hunt else UiPalette.ACCENT
		var radius := float(marker.radius) * p
		_overlay.draw_arc(cell_center(marker.cell), radius, 0.0, TAU, 48, Color(color, 0.9 * wave if marker.hunt
				else 0.8), 1.0)
		var icon := icon_of(marker)
		if icon != null:
			_draw_icon(icon, marker.cell, color if marker.hunt else Color.WHITE)
	if bool(shown.get(Enums.MapCategory.REGIONS, true)):
		_draw_region_labels(hunt)
	for marker: MapMarker in markers:
		if marker.is_circle() or marker.kind == MapMarker.Kind.OUTLINE:
			continue
		var icon := icon_of(marker)
		if icon == null:
			continue
		var dim := not recall_cells.is_empty() and not recall_cells.has(marker.cell)
		var tint := Color.WHITE
		if marker.hunt and marker.kind in [MapMarker.Kind.STRUCTURE, MapMarker.Kind.LAIR, MapMarker.Kind.CLUE_SITE]:
			tint = hunt if marker.state != MapMarker.STATE_DESTROYED else UiPalette.TEXT_DIM
		if marker.kind == MapMarker.Kind.SHRINE and marker.state == MapMarker.STATE_OPENED:
			tint = Color(1, 1, 1, 0.5)
		if dim:
			tint = Color(tint, 0.3)
		if pulses(marker) and not dim:
			var ring := icon_rect(marker.cell).grow(2.0)
			_overlay.draw_rect(ring, Color(hunt, 0.4 + 0.6 * (wave - 0.4) / 0.6 if not still else 1.0), false, 1.0)
		if not recall_cells.is_empty() and recall_cells.has(marker.cell):
			_overlay.draw_rect(icon_rect(marker.cell).grow(3.0), Color(UiPalette.ACCENT, wave), false, 1.0)
		_draw_icon(icon, marker.cell, tint)
		if marker.kind == MapMarker.Kind.TRADER and marker.new_wares:
			var dot := icon_rect(marker.cell)
			_overlay.draw_rect(Rect2(dot.end.x - 2.0, dot.position.y - 1.0, 3.0, 3.0), UiPalette.GOLD)
	_draw_creatures(hunt)
	if flag.x >= 0:
		_draw_icon(ICONS[&"flag"], flag, Color.WHITE)
	_draw_path()
	_draw_pings(markers, now, still, hunt)
	_draw_you(now, still)
	if _cursor_shown:
		var rect := cell_rect(_cursor).grow(1.0)
		var corner := maxf(3.0, p / 3.0)
		for c: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
				Vector2(rect.position.x, rect.end.y)]:
			var sx := 1.0 if c.x == rect.position.x else -1.0
			var sy := 1.0 if c.y == rect.position.y else -1.0
			_overlay.draw_line(c, c + Vector2(corner * sx, 0), UiPalette.ACCENT, 1.0)
			_overlay.draw_line(c, c + Vector2(0, corner * sy), UiPalette.ACCENT, 1.0)


func _draw_icon(icon: Texture2D, cell: Vector2i, tint: Color) -> void:
	var rect := icon_rect(cell)
	if icon.get_width() != ICON:
		rect = Rect2(cell_center(cell) - Vector2(icon.get_width(), icon.get_height()) / 2.0, icon.get_size())
	_overlay.draw_texture_rect(icon, rect, false, tint)


func _draw_region_labels(hunt: Color) -> void:
	_label_rects.clear()
	var font := get_theme_font(&"font", &"MicroBoldLabel")
	var font_size := get_theme_font_size(&"font_size", &"MicroBoldLabel")
	if font == null:
		return
	# BE phase D4 (GDD §14.2): what a label keeps clear of: the hero's mark (its breathing ring) and every icon.
	var blockers := _label_blockers()
	var ascent := font.get_ascent(font_size)
	var height := font.get_height(font_size)
	for index in _map.regions.size():
		var region := _map.regions[index]
		var named := region.discovered or (index == _outline_region and _outline_region >= 0)
		if not named or region.display_name.is_empty():
			continue
		var text := region.display_name.to_upper()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := cell_center(region.label_anchor) - Vector2(width / 2.0, -float(font_size) / 3.0)
		var box := place_label(Rect2(at.x, at.y - ascent, width, height), blockers, Rect2(Vector2.ZERO, size))
		at = Vector2(box.position.x, box.position.y + ascent)
		blockers.append(box)
		_label_rects.append(box)
		var color := hunt if region.exclusive else UiPalette.TITLE
		_overlay.draw_string_outline(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2,
				UiPalette.STAGE)
		_overlay.draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## BE phase D4 (GDD §14.2): where a label [param box] goes so it covers none of [param blockers] (each kept
## [constant LABEL_MARGIN] px off): where it is, else the nearest of a few steps up, down, left and right (a label's
## height or half its width at a time), inside [param bounds] when it can; where it was when nothing is clear.
static func place_label(box: Rect2, blockers: Array[Rect2], bounds: Rect2) -> Rect2:
	var steps: Array[Vector2] = [Vector2.ZERO]
	for k in range(1, 4):
		var dy := (box.size.y + 1.0) * k
		var dx := (box.size.x / 2.0 + 2.0) * k
		steps.append_array([Vector2(0, -dy), Vector2(0, dy), Vector2(-dx, 0), Vector2(dx, 0), Vector2(-dx, -dy),
				Vector2(dx, -dy), Vector2(-dx, dy), Vector2(dx, dy)])
	for step: Vector2 in steps:
		var moved := Rect2(box.position + step, box.size)
		if bounds.has_area() and not bounds.encloses(moved) and step != Vector2.ZERO:
			continue
		var clear := true
		for other: Rect2 in blockers:
			if other.grow(LABEL_MARGIN).intersects(moved):
				clear = false
				break
		if clear:
			return moved
	return box


# BE phase D4: the rects a region label keeps clear of: the hero's mark and the icons drawn.
func _label_blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _run != null and _run.player != null:
		out.append(Rect2(cell_center(_run.player.cell) - Vector2(10, 10), Vector2(20, 20)))
	for marker: MapMarker in visible_markers():
		if marker.kind == MapMarker.Kind.OUTLINE:
			continue
		if icon_of(marker) != null:
			out.append(icon_rect(marker.cell))
	if flag.x >= 0:
		out.append(icon_rect(flag))
	return out


# BE phase D4 (GDD §14.2): the pings of the markers added since the map was last open: a ring growing from the icon
# and fading over [constant PING_SECONDS] (Reduce flashing: one still ring for that time).
func _draw_pings(markers: Array[MapMarker], now: float, still: bool, hunt: Color) -> void:
	if _pings.is_empty():
		return
	var done: Array[int] = []
	for marker: MapMarker in markers:
		if not _pings.has(marker.id):
			continue
		var t := (now - _pings[marker.id]) / PING_SECONDS
		if t < 0.0:
			continue
		if t >= 1.0:
			done.append(marker.id)
			continue
		var color := hunt if marker.hunt else UiPalette.ACCENT
		var radius := PING_RADIUS.x + (PING_RADIUS.y - PING_RADIUS.x) * (0.5 if still else t)
		_overlay.draw_arc(cell_center(marker.cell), radius, 0.0, TAU, 32, Color(color, 1.0 if still else 1.0 - t), 1.0)
	for id: int in _pings.keys():
		var present := false
		for marker: MapMarker in markers:
			if marker.id == id:
				present = true
				break
		if not present or done.has(id):
			_pings.erase(id)


func _draw_creatures(hunt: Color) -> void:
	if _run == null or _run.registry == null:
		return
	var hero := _run.player
	for e: Entity in _run.registry.live():
		if e == hero or not e.is_combatant() or e.brain == null or not _map.is_visible(e.cell) or e.lurking:
			continue
		if e.is_boss():
			_draw_icon(ICONS[&"boss"], e.cell, hunt)
			continue
		var threat := Dispositions.is_threat(e) or (e.disposition == Enums.Disposition.HOSTILE and hero != null
				and e.is_hostile_to(hero))
		var color := UiPalette.MM_ENEMY if threat else UiPalette.TEXT_DIM
		var center := cell_center(e.cell)
		var side := 3.0 if pitch() < 8 else 4.0
		_overlay.draw_rect(Rect2(center - Vector2(side, side) / 2.0, Vector2(side, side)), color)
		if e.is_champion():
			_overlay.draw_rect(Rect2(center - Vector2(side + 2, side + 2) / 2.0, Vector2(side + 2, side + 2)),
					UiPalette.GOLD, false, 1.0)


func _draw_path() -> void:
	if _path.is_empty():
		return
	var dot := 2.0 if pitch() < 8 else 3.0
	for i in _path.size():
		if i % 2 == 1 and pitch() < 8:
			continue
		var center := cell_center(_path[i])
		_overlay.draw_rect(Rect2(center - Vector2(dot, dot) / 2.0, Vector2(dot, dot)), UiPalette.TITLE)
	var font := get_theme_font(&"font", &"MicroBoldLabel")
	var font_size := get_theme_font_size(&"font_size", &"MicroBoldLabel")
	if font != null and _path_goal.x >= 0:
		var text := "%d" % _path.size()
		var at := cell_center(_path_goal) + Vector2(8, -6)
		_overlay.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, UiPalette.STAGE)
		_overlay.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiPalette.TITLE)


func _draw_you(now: float, still: bool) -> void:
	if _run == null or _run.player == null:
		return
	var hero := _run.player
	var facing := Vector2i(0, -1)
	if "facing" in hero and hero.get("facing") is Vector2i:
		facing = hero.get("facing")
	var diagonal := facing.x != 0 and facing.y != 0
	var icon: Texture2D = ICONS[&"you_diagonal"] if diagonal else ICONS[&"you"]
	var center := cell_center(hero.cell)
	var breathe := 1.0 if still else 0.5 + 0.5 * sin(TAU * now / 2.0)
	_overlay.draw_arc(center, 8.0 + breathe, 0.0, TAU, 24, Color(UiPalette.ACCENT, 0.5 + 0.5 * breathe), 1.0)
	_overlay.draw_set_transform(center, _angle_of(facing, diagonal), Vector2.ONE)
	_overlay.draw_texture(icon, -icon.get_size() / 2.0)
	_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _angle_of(facing: Vector2i, diagonal: bool) -> float:
	var base := Vector2(1, -1) if diagonal else Vector2(0, -1)
	return base.angle_to(Vector2(facing))


func _order_of(marker: MapMarker) -> int:
	var order := int(DRAW_ORDER.get(marker.kind, 6))
	return order + (10 if marker.hunt and not marker.is_circle() else 0)


func _markers() -> MapMarkers:
	var session := HuntInfo.session_of(_run)
	return session.hunt.markers if session != null and session.hunt != null else null


func _blocking_entity(cell: Vector2i) -> Entity:
	if _map == null or _map.occupancy == null:
		return null
	for e: Entity in _map.occupancy.at(cell):
		if e.is_alive() and e.blocks_cell():
			return e
	return null


# BE phase D4 (GDD §14.2 "Unexplored land: … coast outlined 1 px"): every cell edge where an unexplored land cell meets
# the sea (or the map's edge), as segment pairs in cell units.
func _build_coast() -> void:
	var w := _map.width
	var h := _map.height
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			if not _map.is_land(cell) or _map.is_explored(cell):
				continue
			for d: Vector2i in Dir8.CARDINAL4:
				var n := cell + d
				if _map.in_bounds(n) and _map.is_land(n):
					continue
				var a := Vector2(cell)
				var b := Vector2(cell)
				match d:
					Vector2i(1, 0):
						a += Vector2(1, 0)
						b += Vector2(1, 1)
					Vector2i(-1, 0):
						b += Vector2(0, 1)
					Vector2i(0, 1):
						a += Vector2(0, 1)
						b += Vector2(1, 1)
					_:
						b += Vector2(1, 0)
				_coast.append(a)
				_coast.append(b)


# The region borders (between discovered regions and their neighbours, every other edge: a dotted line) and the
# exclusive region's outline (Intel 1, every other edge: dashed), as segment pairs in cell units.
func _build_borders() -> void:
	_borders = PackedVector2Array()
	_outline = PackedVector2Array()
	_coast = PackedVector2Array()
	_outline_region = -1
	if _map == null:
		return
	_build_coast()
	if _map.regions.is_empty():
		return
	var markers := _markers()
	if markers != null:
		for marker: MapMarker in markers.of_kind(MapMarker.Kind.OUTLINE):
			_outline_region = marker.region
	for y in _map.height:
		for x in _map.width:
			var cell := Vector2i(x, y)
			var here := _map.region_index_at(cell)
			if here == WorldMap.NO_REGION:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var other_cell := cell + d
				var there := _map.region_index_at(other_cell)
				if there == here:
					continue
				var a := Vector2(cell + d) if d.x == 1 else Vector2(cell.x, cell.y + 1)
				var b := a + (Vector2(0, 1) if d.x == 1 else Vector2(1, 0))
				var dotted := (x + y) % 2 == 0
				if there != WorldMap.NO_REGION and dotted and _map.is_explored(cell) \
						and (_map.regions[here].discovered or _map.regions[there].discovered):
					_borders.append(a)
					_borders.append(b)
				if _outline_region >= 0 and (here == _outline_region) != (there == _outline_region) and dotted:
					_outline.append(a)
					_outline.append(b)
