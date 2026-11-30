class_name Minimap
extends PanelContainer
## The minimap S7 (DECISIONS G15, U2; UI_DESIGN 4.15, 12.2): what the main map shows (explored terrain, remembered
## stairs and exit, things in view only, the hero) at 3 px per cell with MapPainter, plus the free rect's world area;
## redrawn only at replay beats that change exploration, visibility or positions. Hovering previews a travel ("TRAVEL
## 14", "NO PATH"), a click travels, a right click offers Travel here · Open map.
##
## The frame is the MinimapFrame (86×86 at sidebar-local (146, 8), 1-px border); the 84×84 drawing area holds the floor
## centred at max(1, floor(84 / max(w, h))) px per cell. Markers follow the replayed views (the hero moves on the
## minimap when it moves on the map), terrain follows the floor's explored and visible cells.
##
## Two canvas items: the minimap itself draws the floor (MapPainter, a few ms on a 28×28 floor) and redraws only when
## [method refresh] is called (replay beats, the HUD's reconciliation); a mouse-transparent child draws the free rect's
## border_hi rectangle and the hover outline and alone redraws when they change, so the camera following a walking hero
## (a new view rect every frame) never repaints the floor.

## Proposed: A click on an explored cell (the HUD calls Travel.travel_to).
signal travel_requested(cell: Vector2i)
## Proposed addition: The context menu's "Open map" was chosen (the HUD toggles the map overlay).
signal map_requested

## Proposed addition: The drawing area's side (the 86-px frame minus its 1-px border).
const AREA := 84
## Addition (UI_DESIGN 13.18): one ping's growth and how many times it plays.
const PING_SECONDS := 0.6
const PING_TIMES := 2

var _ctx: DungeonContext = null
var _hover_cell := Vector2i(-1, -1)
var _view_rect := Rect2()
# The child that draws the view rectangle and the hover outline; it covers the whole control, so it draws in the
# minimap's own coordinates.
var _marks: Control
var _floor_draws: int = 0
# The Scout report pings in flight (UI_DESIGN 13.18): {"cell": Vector2i, "started": float (UiMotion.now())}.
var _pings: Array[Dictionary] = []


func _init() -> void:
	theme_type_variation = &"MinimapFrame"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_exited.connect(_on_mouse_exited)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.focus_mode = Control.FOCUS_NONE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


## Proposed: Binds the minimap.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx != null and ctx.run != null and not ctx.run.party_changed.is_connected(_on_party_changed):
		ctx.run.party_changed.connect(_on_party_changed)
	HudHover.attach(self, _tip)
	refresh()


## Proposed: Redraws from the run.
func refresh() -> void:
	queue_redraw()
	_marks.queue_redraw()


## Proposed addition: How many times the floor was painted (tests: the camera alone never repaints it).
func floor_draws() -> int:
	return _floor_draws


## Proposed addition: The free rect's world area shown, in cells (tests).
func view_rect() -> Rect2:
	return _view_rect


## Proposed: The floor cell under [param local_pos] (this control's coordinates), or (-1, -1).
func cell_at(local_pos: Vector2) -> Vector2i:
	var dfloor := _floor()
	if dfloor == null:
		return Vector2i(-1, -1)
	var p := pitch()
	var origin := map_origin()
	var cell := Vector2i(((local_pos - origin) / float(p)).floor())
	return cell if dfloor.in_bounds(cell) else Vector2i(-1, -1)


## Proposed addition: The px per cell for the current floor (3 for 28×28).
func pitch() -> int:
	var dfloor := _floor()
	if dfloor == null:
		return 1
	return MapPainter.pitch_for(Vector2i(dfloor.width, dfloor.height), AREA, 1, 16)


## Proposed addition: The top-left of the floor's drawing in this control's coordinates (centred in the area).
func map_origin() -> Vector2:
	var dfloor := _floor()
	var frame_inset := Vector2(1, 1)
	if dfloor == null:
		return frame_inset
	var p := pitch()
	var drawn := Vector2(dfloor.width * p, dfloor.height * p)
	return frame_inset + ((Vector2(AREA, AREA) - drawn) / 2.0).floor()


## Proposed addition: The free rect's world area shown as the 1-px border_hi rectangle, in cells (an empty rect hides
## it). The HUD sets it from the camera every frame it changes.
func set_view_rect(cells: Rect2) -> void:
	if cells.is_equal_approx(_view_rect):
		return
	_view_rect = cells
	_marks.queue_redraw()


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
			{"text": "Open map", "hint": UiFormat.action_text(&"toggle_map"), "callback": map_requested.emit},
		]
		Overlay.context_menu(get_global_transform_with_canvas() * button.position, entries, self)


func _hover(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	_hover_cell = cell
	_marks.queue_redraw()
	if cell.x < 0 or _ctx.run.player == null or cell == _ctx.run.player.cell:
		Overlay.hide_hint()
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	var steps := _travel_steps(cell)
	if steps > 0:
		Overlay.show_hint("TRAVEL %d" % steps, get_viewport_rect())
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		Overlay.show_hint("NO PATH", get_viewport_rect())
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN


func _travel_steps(cell: Vector2i) -> int:
	if _ctx == null or _ctx.run == null or _ctx.run.queries == null:
		return 0
	return _ctx.run.queries.travel_path(cell).size()


func _on_mouse_exited() -> void:
	_hover_cell = Vector2i(-1, -1)
	Overlay.hide_hint()
	_marks.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		# The container would fit the child into the frame's content rect: it covers the whole control instead, so it
		# draws in the minimap's own coordinates.
		_marks.position = Vector2.ZERO
		_marks.size = size


func _draw() -> void:
	if _ctx == null or _ctx.run == null or _floor() == null:
		return
	_floor_draws += 1
	MapPainter.draw_floor(self, _ctx.run, map_origin(), pitch(), _shown_cell)


# The free rect's world area (border_hi) and the hovered cell (accent), on the child canvas item.
func _draw_marks() -> void:
	if _ctx == null or _ctx.run == null or _floor() == null:
		return
	var p := pitch()
	var origin := map_origin()
	if _view_rect.has_area():
		var rect := Rect2((origin + _view_rect.position * p).round(), (_view_rect.size * p).round())
		rect = rect.intersection(Rect2(Vector2(1, 1), Vector2(AREA, AREA)))
		if rect.size.x >= 2.0 and rect.size.y >= 2.0:
			_outline(rect, UiPalette.BORDER_HI)
	if _hover_cell.x >= 0:
		_outline(Rect2(origin + Vector2(_hover_cell) * p, Vector2(p, p)).grow(1.0), UiPalette.ACCENT)
	var now := UiMotion.now()
	for pulse: Dictionary in _pings:
		var half := ping_half(float(pulse["started"]), now)
		var centre := origin + (Vector2(pulse["cell"]) + Vector2(0.5, 0.5)) * p
		_outline(Rect2(centre - Vector2(half, half), Vector2(half, half) * 2.0), UiPalette.ALLY)


## Addition (UI_DESIGN 13.18): pings [param cell] on the minimap: an ally ring growing from 3 to 9 px over 0.6 s, twice.
func ping(cell: Vector2i) -> void:
	_pings.append({"cell": cell, "started": UiMotion.now()})
	set_process(true)


## Addition (milestone 20 step 3): the half size in pixels of the ring of a ping started at [param started] at
## [param now] (UiMotion.now()): growing from 1.5 to 4.5 over each PING_SECONDS; with Reduce flashing (DECISIONS
## JU17) held still at its middle size, 3.
static func ping_half(started: float, now: float) -> float:
	var t := 0.5 if UiMotion.reduce_flashing() else fmod(now - started, PING_SECONDS) / PING_SECONDS
	return roundf(lerpf(1.5, 4.5, t))


## Addition: the pings in flight (tests).
func ping_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for pulse: Dictionary in _pings:
		out.append(pulse["cell"])
	return out


func _process(_delta: float) -> void:
	var now := UiMotion.now()
	for i: int in range(_pings.size() - 1, -1, -1):
		if now - float(_pings[i]["started"]) >= PING_SECONDS * PING_TIMES:
			_pings.remove_at(i)
	_marks.queue_redraw()
	if _pings.is_empty():
		set_process(false)


# The run's party changed: its new Scout reports with a cell are pinged.
func _on_party_changed() -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.party == null:
		return
	for report: Dictionary in _ctx.run.party.take_reports():
		var cell: Vector2i = report.get("cell", PartyOrders.NO_CELL)
		if cell != PartyOrders.NO_CELL:
			ping(cell)


# A 1-px frame drawn inside [param rect] on the marks item, with four filled strips (whole pixels, no half-pixel line
# blur).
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


func _floor() -> DungeonFloor:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_MINIMAP, _ctx)
