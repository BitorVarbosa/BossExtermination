class_name TravelFlagMarker
extends Control
## BE phase D4 (GDD §4.5 "The travel flag", §15.3 "Edge arrows"): the travel flag in the map area: a white pennant on
## the ground of its cell while that cell is in the free rect, else one flag arrow on the free rect's border pointing at
## it, which a click turns into travel to the flag (Travel.resume_flag, as `>`). The minimap and the World Map draw the
## same flag (Travel.flag_cell, WindowManager.map_flag). The HUD adds it to the map area under its other elements; the
## pennant follows the camera every frame (it is drawn on the HUD layer in canvas pixels, like the world overlays).
##
## Why a HUD part: the flag is the player's own mark (a presentation state of Travel, never the simulation's), and the
## map area's other markers (edge arrows, the click ripple) are drawn the same way.

## The flag arrow was clicked: travel to the flag.
signal resume_requested

## The pennant's pole: its height and width (canvas px), from the cell's lower middle.
const POLE := Vector2(2, 22)
## The pennant's cloth: its length and its height.
const CLOTH := Vector2(12, 8)
## Where the pole stands above the cell's bottom edge (canvas px).
const FOOT := 10.0
## The flag arrow's side (EdgeArrows.ARROW_SIZE) and the tooltip footer of its key.
const ARROW_SIZE := 10
const ARROW_TIP := "TRAVEL FLAG · CLICK OR %s: TRAVEL THERE"

var _ctx: WorldContext = null
var _free: Rect2 = Rect2()
# The pennant's foot in local coordinates, (-1, -1) when it is not drawn.
var _foot: Vector2 = Vector2(-1, -1)
var _arrow: Control = null
var _arrow_glyph: TextureRect = null
var _glyph: StringName = &""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_STOP
	_arrow.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_arrow.size = Vector2(ARROW_SIZE, ARROW_SIZE)
	_arrow.visible = false
	_arrow.gui_input.connect(_on_arrow_input)
	add_child(_arrow)
	_arrow_glyph = TextureRect.new()
	_arrow_glyph.theme_type_variation = &"EdgeArrow"
	_arrow_glyph.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_arrow_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow_glyph.size = Vector2(ARROW_SIZE, ARROW_SIZE)
	_arrow.add_child(_arrow_glyph)


## Binds the marker to [param ctx] (its travel's flag and its world view).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx != null and ctx.travel != null and not ctx.travel.flag_changed.is_connected(_on_flag_changed):
		ctx.travel.flag_changed.connect(_on_flag_changed)
	HudHover.attach(_arrow, _arrow_tip)
	_update()


## The free rect (canvas coordinates): the pennant shows inside it, the arrow sits on its border.
func set_free(free_rect: Rect2) -> void:
	_free = free_rect
	_update()


## The flag's cell now ((-1, -1) for none): Travel's, or the World Map's when it placed one.
func flag_cell() -> Vector2i:
	if _ctx == null:
		return WorldView.NO_CELL
	if _ctx.windows != null and is_instance_valid(_ctx.windows) and _ctx.windows.has_method(&"map_flag"):
		var placed: Vector2i = _ctx.windows.map_flag()
		if placed != WorldView.NO_CELL:
			return placed
	return _ctx.travel.flag_cell() if _ctx.travel != null else WorldView.NO_CELL


## Whether the pennant is drawn (tests).
func is_pennant_shown() -> bool:
	return _foot.x >= 0.0


## Whether the flag arrow shows (tests).
func is_arrow_shown() -> bool:
	return _arrow.visible


## The flag arrow (tests, the HUD's avoid rects).
func arrow() -> Control:
	return _arrow


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	var cell := flag_cell()
	var world := _ctx.world if _ctx != null else null
	if cell == WorldView.NO_CELL or world == null or not is_instance_valid(world) or not world.is_inside_tree() \
			or not _free.has_area() or not is_inside_tree():
		_hide_all()
		return
	var rect := world.cell_canvas_rect(cell)
	var origin := get_global_rect().position
	if _free.has_point(rect.get_center()):
		var foot := Vector2(floorf(rect.get_center().x), rect.end.y - FOOT) - origin
		if foot != _foot:
			_foot = foot
			queue_redraw()
		_arrow.visible = false
		return
	if _foot.x >= 0.0:
		_foot = Vector2(-1, -1)
		queue_redraw()
	var spot := EdgeArrows.arrow_spot(_free, rect.get_center())
	var glyph := UiGlyphs.arrow_for(rect.get_center() - _free.get_center())
	if glyph != _glyph:
		_glyph = glyph
		_arrow_glyph.texture = UiGlyphs.texture(glyph)
	_arrow_glyph.self_modulate = UiPalette.TEXT
	_arrow.position = spot - origin
	_arrow.visible = true


func _hide_all() -> void:
	if _foot.x >= 0.0:
		_foot = Vector2(-1, -1)
		queue_redraw()
	if _arrow.visible:
		_arrow.visible = false
		Overlay.hide_tooltip(_arrow)


# The pennant: a dark-outlined pole and a white cloth flying to the right (GDD §4.5: "a white pennant on the ground").
func _draw() -> void:
	if _foot.x < 0.0:
		return
	var top := _foot - Vector2(0, POLE.y)
	draw_rect(Rect2(top.x - 1.0, top.y - 1.0, POLE.x + 2.0, POLE.y + 2.0), UiPalette.STAGE)
	draw_rect(Rect2(top.x, top.y, POLE.x, POLE.y), UiPalette.TEXT_MUTED)
	var cloth := PackedVector2Array([top + Vector2(POLE.x, 0), top + Vector2(POLE.x + CLOTH.x, CLOTH.y / 2.0),
			top + Vector2(POLE.x, CLOTH.y)])
	var outline := PackedVector2Array([cloth[0] + Vector2(0, -1), cloth[1] + Vector2(1.5, 0), cloth[2] + Vector2(0, 1)])
	draw_colored_polygon(outline, UiPalette.STAGE)
	draw_colored_polygon(cloth, UiPalette.TITLE)
	draw_rect(Rect2(_foot.x - 3.0, _foot.y, POLE.x + 6.0, 2.0), UiPalette.SIDEBAR_EDGE)


func _arrow_tip() -> TooltipContent:
	var key := UiFormat.action_text(WorldInput.FLAG_ACTION)
	var steps := _ctx.travel.resume_steps() if _ctx != null and _ctx.travel != null else 0
	var content := TooltipContent.new().titled("Travel flag")
	content.section()
	if steps > 0:
		content.row("%s away." % UiFormat.count_noun(steps, "step"))
	content.footer = ARROW_TIP % (key if not key.is_empty() else ">").to_upper()
	return content


func _on_arrow_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	_arrow.accept_event()
	resume_requested.emit()


func _on_flag_changed(_cell: Vector2i) -> void:
	_update()
