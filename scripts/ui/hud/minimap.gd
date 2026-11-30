class_name Minimap
extends PanelContainer
## The sidebar minimap H6 (GDD §14.6, §15.2; BE phase C3): DD's 86 × 86 frame at sidebar (146, 28) with an 84 × 84
## drawing area showing a **28 × 28-cell window at 3 px**, north up, following the hero (13 cells to its west and
## north, 14 to its east and south; beyond the grid, the sea).
##
## Terrain is the World Map's drawing, the same quad (C4's WorldMapTexture: the island's colour texture and its
## explored and visible masks under world_map.gdshader) with the window as its source rect: explored cells in their
## colour (75 % out of view), the land's silhouette, the sea. On top, the marks: the MapMarkers registry's markers as
## 3 × 3 squares in their category colour (quest givers gold, accepted ones dim; fountains blue; chests; piles 1 × 1),
## the Hunt markers in the hunt's colour with a pulsing 5 × 5 ring, Intel and quest circles as 1-px rings; creatures in
## view only (threats red, non-hostiles dim, the boss 5 × 5 in its colour); the hero 3 × 3 white with a 1-px accent
## outline; the travel flag as a 3 × 3 pennant, or a 3-px tick on the frame's edge pointing at it when outside; the free
## rect's world area as a 1-px border_hi rectangle; the hovered cell in the accent.
##
## Mouse: hover previews the travel ("TRAVEL 14" / "NO PATH"); a left click travels there (and sets the flag); a right
## click offers Travel here · Place flag · Open map (M). Repaint at replay beats that change exploration, visibility or
## positions ([method refresh]); the camera's view rect alone redraws only the marks. Pings ([method ping]: a new Hunt
## marker, a structure destroyed) grow a ring from 3 to 9 px over 0.6 s, twice.

## A click on an explored cell (the HUD calls Travel.travel_to).
signal travel_requested(cell: Vector2i)
## The context menu's "Open map" was chosen (the HUD toggles the World Map).
signal map_requested

## The drawing area's side (the 86-px frame minus its 1-px border).
const AREA := 84
## The window in cells and its pitch (GDD §14.6).
const WINDOW := 28
const PITCH := 3
## The window's offset from the hero (13 cells west and north).
const BEFORE := 13
## One ping's growth and how many times it plays.
const PING_SECONDS := 0.6
const PING_TIMES := 2
## The Hunt markers' ring pulse (GDD §14.4: 100 ↔ 40 % on a 1.2-s sine).
const PULSE_SECONDS := 1.2
## The arrival's pop (GDD §16.12: the minimap with S11's pop).
const POP_KICK := 3.0

var _ctx: WorldContext = null
var _hover_cell := Vector2i(-1, -1)
var _view_rect := Rect2()
var _terrain: Control
var _marks: Control
var _textures: WorldMapTexture = null
var _origin := Vector2i.ZERO
var _floor_draws: int = 0
var _hunt_shown: bool = false
# The pings in flight: {"cell": Vector2i, "started": float (UiMotion.now())}.
var _pings: Array[Dictionary] = []


func _init() -> void:
	theme_type_variation = &"MinimapFrame"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_exited.connect(_on_mouse_exited)
	_terrain = Control.new()
	_terrain.name = "Terrain"
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain.focus_mode = Control.FOCUS_NONE
	_terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_terrain.draw.connect(_draw_terrain)
	add_child(_terrain)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.focus_mode = Control.FOCUS_NONE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	set_process(false)


## Binds the minimap (the island's colour texture is baked once per WorldMap).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	HudHover.attach(self, _tip)
	_textures = null
	var map := _floor()
	if map != null and map.width > 0:
		_textures = WorldMapTexture.for_map(map)
		_terrain.material = _textures.material()
	refresh()


## Redraws from the run: the window follows the hero, the masks are uploaded again.
func refresh() -> void:
	var map := _floor()
	if map != null and _textures != null:
		_textures.update_masks()
	_origin = window_origin()
	_terrain.queue_redraw()
	_marks.queue_redraw()


## How many times the terrain was painted (tests: the camera alone never repaints it).
func floor_draws() -> int:
	return _floor_draws


## The free rect's world area shown, in cells (tests).
func view_rect() -> Rect2:
	return _view_rect


## The window's top-left cell: 13 cells west and north of the hero as the screen shows it.
func window_origin() -> Vector2i:
	if _ctx == null or _ctx.run == null or _ctx.run.player == null:
		return Vector2i.ZERO
	return _shown_cell(_ctx.run.player) - Vector2i(BEFORE, BEFORE)


## The floor cell under [param local_pos] (this control's coordinates), or (-1, -1).
func cell_at(local_pos: Vector2) -> Vector2i:
	var map := _floor()
	if map == null:
		return Vector2i(-1, -1)
	var cell := _origin + Vector2i(((local_pos - map_origin()) / float(PITCH)).floor())
	return cell if map.in_bounds(cell) else Vector2i(-1, -1)


## The px per cell (3: GDD §14.6).
func pitch() -> int:
	return PITCH


## The top-left of the window's drawing in this control's coordinates (inside the 1-px frame).
func map_origin() -> Vector2:
	return Vector2(1, 1)


## The free rect's world area shown as the 1-px border_hi rectangle, in cells (an empty rect hides it). The HUD sets
## it from the camera every frame it changes.
func set_view_rect(cells: Rect2) -> void:
	if cells.is_equal_approx(_view_rect):
		return
	_view_rect = cells
	_marks.queue_redraw()


## Pings [param cell] on the minimap: a ring growing from 3 to 9 px over 0.6 s, twice.
func ping(cell: Vector2i) -> void:
	_pings.append({"cell": cell, "started": UiMotion.now()})
	set_process(true)


## The arrival's pop (GDD §16.12, S11: a +3 /s scale kick on 150 / 10 about the centre).
func pop() -> void:
	if not is_inside_tree() or UiMotion.motion_off():
		return
	pivot_offset = size / 2.0
	UiSpring.of_dh(self, &"pop_scale", UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y).kick(Vector2.ONE * POP_KICK)


## The half size in pixels of the ring of a ping started at [param started] at [param now] (UiMotion.now()): growing
## from 1.5 to 4.5 over each PING_SECONDS; with Reduce flashing held still at its middle size, 3.
static func ping_half(started: float, now: float) -> float:
	var t := 0.5 if UiMotion.reduce_flashing() else fmod(now - started, PING_SECONDS) / PING_SECONDS
	return roundf(lerpf(1.5, 4.5, t))


## The pings in flight (tests).
func ping_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for pulse: Dictionary in _pings:
		out.append(pulse["cell"])
	return out


func _gui_input(event: InputEvent) -> void:
	if _ctx == null or _ctx.run == null:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_hover(cell_at(motion.position))
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	var cell := cell_at(button.position)
	if button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Overlay.hide_hint()
		if cell.x >= 0 and _travel_steps(cell) > 0:
			travel_requested.emit(cell)
		elif cell.x >= 0:
			Overlay.toast(RunQueries.NO_PATH_REASON, &"warning")
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		Overlay.hide_hint()
		var entries: Array[Dictionary] = [
			{"text": "Travel here", "hint": "", "callback": travel_requested.emit.bind(cell), "default": true,
					"disabled": cell.x < 0 or _travel_steps(cell) <= 0},
			{"text": "Place flag", "hint": "", "callback": _place_flag.bind(cell), "disabled": cell.x < 0},
			{"text": "Open map", "hint": UiFormat.action_text(&"toggle_map"), "callback": map_requested.emit},
		]
		Overlay.context_menu(get_global_transform_with_canvas() * button.position, entries, self)


func _place_flag(cell: Vector2i) -> void:
	if _ctx != null and _ctx.travel != null and cell.x >= 0:
		_ctx.travel.place_flag(cell)
		_marks.queue_redraw()


func _hover(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	_hover_cell = cell
	_marks.queue_redraw()
	if cell.x < 0 or _ctx.run.player == null or cell == _ctx.run.player.cell:
		Overlay.hide_hint()
		_set_ghost(0)
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	var steps := _travel_steps(cell)
	_set_ghost(steps)
	if steps > 0:
		Overlay.show_hint("TRAVEL %d" % steps, get_viewport_rect())
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		Overlay.show_hint("NO PATH", get_viewport_rect())
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN


func _travel_steps(cell: Vector2i) -> int:
	if _ctx == null or _ctx.run == null:
		return 0
	if _ctx.travel != null:
		return _ctx.travel.steps_to(cell)
	return _ctx.run.queries.travel_path(cell).size() if _ctx.run.queries != null else 0


# GDD §15.2 H1: a previewed travel's turns show as the corruption bar's ghost.
func _set_ghost(turns: int) -> void:
	if _ctx != null and _ctx.hud != null and is_instance_valid(_ctx.hud):
		_ctx.hud.set_turn_ghost(turns)


func _on_mouse_exited() -> void:
	_hover_cell = Vector2i(-1, -1)
	Overlay.hide_hint()
	_set_ghost(0)
	_marks.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		# The container would fit the children into the frame's content rect: they cover the whole control instead, so
		# they draw in the minimap's own coordinates.
		for child: Control in [_terrain, _marks]:
			child.position = Vector2.ZERO
			child.size = size


func _process(_delta: float) -> void:
	var now := UiMotion.now()
	for i: int in range(_pings.size() - 1, -1, -1):
		if now - float(_pings[i]["started"]) >= PING_SECONDS * PING_TIMES:
			_pings.remove_at(i)
	_marks.queue_redraw()
	if _pings.is_empty() and not _hunt_shown:
		set_process(false)


# The window's terrain: the World Map's quad with the window as its source rect.
func _draw_terrain() -> void:
	if _textures == null or _textures.colors() == null or _floor() == null:
		return
	_floor_draws += 1
	_terrain.draw_texture_rect_region(_textures.colors(), Rect2(map_origin(), Vector2(AREA, AREA)),
			Rect2(Vector2(_origin), Vector2(WINDOW, WINDOW)))


func _draw_marks() -> void:
	if _ctx == null or _ctx.run == null or _floor() == null:
		return
	var map := _floor()
	var origin := map_origin()
	var now := UiMotion.now()
	var pulse := 1.0 if UiMotion.reduce_flashing() else 0.7 + 0.3 * cos(TAU * now / PULSE_SECONDS)
	_hunt_shown = false
	var session := HuntStatus.session_of(_ctx.run)
	if session != null and session.hunt != null and session.hunt.markers != null:
		for marker: MapMarker in session.hunt.markers.all():
			_draw_marker(marker, origin, pulse)
	_draw_creatures(map, origin)
	_draw_flag(origin)
	var hero := _ctx.run.player
	if hero != null:
		var spot := _cell_spot(_shown_cell(hero), origin)
		_outline(Rect2(spot - Vector2(1, 1), Vector2(PITCH + 2, PITCH + 2)), UiPalette.ACCENT)
		_marks.draw_rect(Rect2(spot, Vector2(PITCH, PITCH)), UiPalette.TITLE)
	if _view_rect.has_area():
		var rect := Rect2((origin + (_view_rect.position - Vector2(_origin)) * PITCH).round(),
				(_view_rect.size * PITCH).round())
		rect = rect.intersection(Rect2(origin, Vector2(AREA, AREA)))
		if rect.size.x >= 2.0 and rect.size.y >= 2.0:
			_outline(rect, UiPalette.BORDER_HI)
	if _hover_cell.x >= 0:
		_outline(Rect2(_cell_spot(_hover_cell, origin), Vector2(PITCH, PITCH)).grow(1.0), UiPalette.ACCENT)
	for pulse_entry: Dictionary in _pings:
		var half := ping_half(float(pulse_entry["started"]), now)
		var centre := _cell_spot(pulse_entry["cell"], origin) + Vector2(PITCH, PITCH) / 2.0
		_outline(Rect2(centre - Vector2(half, half), Vector2(half, half) * 2.0), UiPalette.hunt())
	if _hunt_shown or not _pings.is_empty():
		set_process(true)


func _draw_marker(marker: MapMarker, origin: Vector2, pulse: float) -> void:
	if marker == null or not _in_window(marker.cell, maxi(marker.radius, 0)):
		return
	var hunt := UiPalette.hunt()
	var spot := _cell_spot(marker.cell, origin)
	match marker.kind:
		MapMarker.Kind.OUTLINE, MapMarker.Kind.LANDMARK:
			return
		MapMarker.Kind.INTEL_CIRCLE, MapMarker.Kind.QUEST_SITE:
			var ring_ink := hunt if marker.hunt or marker.kind == MapMarker.Kind.INTEL_CIRCLE else UiPalette.GOLD
			var reach := float(marker.radius * PITCH) + PITCH / 2.0
			var centre := spot + Vector2(PITCH, PITCH) / 2.0
			_marks.draw_arc(centre, reach, 0.0, TAU, 24, Color(ring_ink, ring_ink.a * pulse), 1.0)
			_hunt_shown = _hunt_shown or marker.hunt
			return
		MapMarker.Kind.PILE:
			_marks.draw_rect(Rect2(spot + Vector2(1, 1), Vector2.ONE), UiPalette.MM_ITEM)
			return
	var ink := _marker_color(marker)
	_marks.draw_rect(Rect2(spot, Vector2(PITCH, PITCH)), ink)
	if marker.hunt and marker.state != MapMarker.STATE_DESTROYED and marker.state != MapMarker.STATE_INSPECTED:
		_outline(Rect2(spot - Vector2(1, 1), Vector2(PITCH + 2, PITCH + 2)), Color(hunt, hunt.a * pulse))
		_hunt_shown = true


# A marker's category colour (GDD §14.3, §14.6), from the palette.
func _marker_color(marker: MapMarker) -> Color:
	var hunt := UiPalette.hunt()
	match marker.kind:
		MapMarker.Kind.CAMP:
			return UiPalette.ACCENT
		MapMarker.Kind.TRADER:
			return UiPalette.GOLD
		MapMarker.Kind.QUEST_GIVER:
			if marker.state == MapMarker.STATE_ACCEPTED or marker.state == MapMarker.STATE_DONE:
				return UiPalette.TEXT_DIM
			return hunt if marker.hunt else UiPalette.GOLD
		MapMarker.Kind.FOUNTAIN:
			if marker.state == MapMarker.STATE_COOLING:
				return UiPalette.TEXT_DIM
			if marker.state == MapMarker.STATE_SCORCHED:
				return UiPalette.LINE
			return UiPalette.MANA
		MapMarker.Kind.CHEST, MapMarker.Kind.BIG_CHEST, MapMarker.Kind.SHRINE:
			return UiPalette.TEXT_DIM if marker.state == MapMarker.STATE_OPENED else UiPalette.MM_CHEST
		MapMarker.Kind.STRUCTURE:
			return UiPalette.TEXT_DIM if marker.state == MapMarker.STATE_DESTROYED else hunt
		MapMarker.Kind.CLUE_SITE:
			return UiPalette.TEXT_DIM if marker.state == MapMarker.STATE_INSPECTED else hunt
		MapMarker.Kind.LAIR:
			return hunt
	return hunt if marker.hunt else UiPalette.TEXT_MUTED


# Creatures in view only (GDD §14.8): threats red, non-hostiles dim, the boss 5 × 5 in the hunt's colour.
func _draw_creatures(map: WorldMap, origin: Vector2) -> void:
	var hero := _ctx.run.player
	var session := HuntStatus.session_of(_ctx.run)
	var boss_id := session.boss_spawn.boss_id if session != null and session.boss_spawn != null else 0
	for e: Entity in map.occupancy.entities():
		if e == hero or not e.is_alive() or not e.is_combatant() or e.lurking:
			continue
		var cell := _shown_cell(e)
		if not map.in_bounds(cell) or not map.is_visible(cell) or not _in_window(cell, 0):
			continue
		var spot := _cell_spot(cell, origin)
		if e.id == boss_id:
			_marks.draw_rect(Rect2(spot - Vector2(1, 1), Vector2(PITCH + 2, PITCH + 2)), UiPalette.hunt())
		elif hero != null and hero.is_hostile_to(e):
			_marks.draw_rect(Rect2(spot, Vector2(PITCH, PITCH)), UiPalette.MM_ENEMY)
		else:
			_marks.draw_rect(Rect2(spot, Vector2(PITCH, PITCH)), UiPalette.TEXT_DIM)


# The flag: a 3 × 3 pennant (a 1-px pole and a 2-px flag) inside the window, else a 3-px tick on the edge toward it.
func _draw_flag(origin: Vector2) -> void:
	var flag := _ctx.travel.flag_cell() if _ctx.travel != null else WorldView.NO_CELL
	if flag == WorldView.NO_CELL:
		return
	var ink := UiPalette.TITLE
	if _in_window(flag, 0):
		var spot := _cell_spot(flag, origin)
		_marks.draw_rect(Rect2(spot, Vector2(1, PITCH)), ink)
		_marks.draw_rect(Rect2(spot + Vector2(1, 0), Vector2(2, 2)), ink)
		return
	var centre := origin + Vector2(AREA, AREA) / 2.0
	var toward := Vector2(flag - _origin) * PITCH + origin + Vector2(PITCH, PITCH) / 2.0 - centre
	if toward.length() < 0.001:
		return
	var scale_to_edge := minf((AREA / 2.0 - 2.0) / maxf(absf(toward.x), 0.001),
			(AREA / 2.0 - 2.0) / maxf(absf(toward.y), 0.001))
	var edge := (centre + toward * scale_to_edge).round()
	if absf(toward.x) * scale_to_edge >= AREA / 2.0 - 2.5:
		_marks.draw_rect(Rect2(edge.x - 1, edge.y - 1, 1, 3), ink)
	else:
		_marks.draw_rect(Rect2(edge.x - 1, edge.y - 1, 3, 1), ink)


func _in_window(cell: Vector2i, margin: int) -> bool:
	return cell.x >= _origin.x - margin and cell.y >= _origin.y - margin and cell.x < _origin.x + WINDOW + margin \
			and cell.y < _origin.y + WINDOW + margin


func _cell_spot(cell: Vector2i, origin: Vector2) -> Vector2:
	return origin + Vector2(cell - _origin) * PITCH


# A 1-px frame drawn inside [param rect] on the marks item, with four filled strips (whole pixels).
func _outline(rect: Rect2, ink: Color) -> void:
	var r := Rect2(rect.position.floor(), rect.size.floor())
	_marks.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), ink)
	_marks.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), ink)
	_marks.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), ink)
	_marks.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), ink)


# Where the screen shows [param e]: its view's cell while the replay moves it, else its simulation cell.
func _shown_cell(e: Entity) -> Vector2i:
	if _ctx.world != null and is_instance_valid(_ctx.world):
		var view := _ctx.world.view_of(e.id)
		if view != null:
			return _ctx.world.world_to_cell(_ctx.world.to_local(view.global_position))
	return e.cell


func _floor() -> WorldMap:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_MINIMAP, _ctx)
