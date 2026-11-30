class_name MapOverlay
extends PanelContainer
## The full map overlay (UI_DESIGN 4.15, 6.4; DECISIONS U2, G15): the explored floor at up to 16 px per cell over the
## map area (the sidebar stays readable), drawn by MapPainter with the minimap's rules, a legend, and a travel cursor
## moved by the movement keys (Shift: 5 cells), with > and < jumping to the known stairs and door and Enter or a click
## travelling there. A modal on the Overlay's stack; Esc, M or a right click closes it. Scene:
## scenes/ui/windows/map_overlay.tscn.
##
## Size: the cell pitch k = clamp(floor(min(MapW − 176, H − 64) / max(map_w, map_h)), 4, 16) (16 at 960×540, 13 at
## 800×450), the panel (k × map_w + 176) × (k × map_h + 64), centred in the map area over a void 85 % scrim that covers
## the map area only. Hovering a known cell moves the cursor there and previews the path.
##
## Addition (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3 "The map"): it opens in stages: the
## panel pops (the frame), its map unrolls from the hero's cell over [constant UNROLL_SECONDS] (the floor curtain's
## Bayer wipe, scripts/view/fx/screen_wipe.gdshader, masking the map's drawing), then the legend's rows follow. Only the
## drawing is masked: the map takes clicks and keys at once, and the first key, click or wheel tick ends the unroll with
## the rest of the opening. Interface motion Calm and Off: no unroll (the map comes whole with the panel).

## Proposed: Enter or a click chose [param cell]: the overlay closes and Travel.travel_to follows.
signal travel_chosen(cell: Vector2i)

## Proposed: The overlay closed.
signal closed

## Proposed: The overlay's scene.
const SCENE_PATH := "res://scenes/ui/windows/map_overlay.tscn"
## The width added to the map (the legend column and the margins).
const EXTRA_WIDTH := 176
## The height added to the map (the title bar, the footer and the margins).
const EXTRA_HEIGHT := 64
## The smallest and largest cell pitch.
const MIN_PITCH := 4
## The largest cell pitch.
const MAX_PITCH := 16
## The legend column's width (with the 8-px gap and the margins the 176 px of 4.15).
const LEGEND_WIDTH := 148
## Cells a Shift + movement key jumps.
const FAST_STEP := 5
## The cursor's corner bracket length in pixels.
const BRACKET := 3
## The sidebar's width (UI_DESIGN 2.3: the map area is the canvas minus it).
const SIDEBAR_WIDTH := 240
## The footer's key hints with the default keys ([method footer_text] reads the live ones).
const FOOTER := "ARROWS MOVE · > STAIRS · < DOOR · ENTER TRAVEL · ESC CLOSE"
## The legend: [symbol, text, colour token of UiPalette], in order (4.15). The map draws colour squares only (the
## minimap's rules), so each row shows the square's colour and its words; the mockup's symbols are not drawn (the body
## font's "@", "=" and "*" read as specks at this size, and nothing on the map wears them).
const LEGEND := [
	["@", "you", &"mm_player"], [">", "stairs down", &"mm_stairs"], ["<", "exit door", &"mm_exit"],
	["=", "chest, hoard chest", &"mm_chest"], ["s", "stash chest", &"mm_stash"], ["*", "item pile (in view)", &"mm_item"],
	["g", "enemy (in view)", &"mm_enemy"],
	["^", "trap (found)", &"warning"],
]
## The legend swatch's side: a map cell drawn small, framed like the minimap's squares.
const SWATCH := 10
## Addition (milestone 21 step 2; UI_DESIGN 33.3): the map's unroll from the hero's cell, in seconds.
const UNROLL_SECONDS := 0.25

const _WIPE_SHADER := preload("res://scripts/view/fx/screen_wipe.gdshader")

var _ctx: DungeonContext = null
var _unroll: ShaderMaterial = null
var _unroll_tween: Tween = null
var _pitch: int = MAX_PITCH
var _cursor: Vector2i = Vector2i.ZERO
var _path: Array[Vector2i] = []
var _closing: bool = false


## Proposed: Instantiates the overlay on the Overlay's modal stack (scrim void 85 %, centred in the map area).
static func open_modal(ctx: DungeonContext) -> MapOverlay:
	var scene := load(SCENE_PATH) as PackedScene
	var overlay := scene.instantiate() as MapOverlay
	overlay.bind(ctx)
	var area := map_area_rect(ctx, overlay)
	Overlay.push_modal(overlay, &"ModalScrimDark", false, area)
	overlay.layout(area)
	overlay.play_opening()
	return overlay


## Addition (milestone 21 step 2; UI_DESIGN 33.3 "The map"): the staged opening after the panel's pop: the map unrolls
## from the hero's cell, the legend's rows follow (the dungeon window's cap). Nothing at Interface motion Calm or Off.
func play_opening() -> void:
	if UiMotion.motion_level() != Settings.MOTION_FULL or not is_inside_tree():
		return
	var map := _map()
	var run := _run()
	var hero := run.player.cell if run != null and run.player != null else _cursor
	var origin := (Vector2(hero) + Vector2(0.5, 0.5)) * _pitch
	_unroll = ShaderMaterial.new()
	_unroll.shader = _WIPE_SHADER
	_unroll.set_shader_parameter(&"rect_size", map.size)
	_unroll.set_shader_parameter(&"origin", origin)
	# The wipe ends at the farthest explored cell, so the unroll spans its whole time over what the map draws (from
	# the map's farthest corner, a first floor's few rooms showed whole in its first frames).
	_unroll.set_shader_parameter(&"radius", explored_reach(origin))
	_unroll.set_shader_parameter(&"spread", 1.0)
	_unroll.set_shader_parameter(&"reveal", false)
	_unroll.set_shader_parameter(&"mask", true)
	_unroll.set_shader_parameter(&"amount", 0.0)
	map.material = _unroll
	if _unroll_tween != null and _unroll_tween.is_valid():
		_unroll_tween.kill()
	# Stage 2 of the opening: it starts with the first section, after the panel's own first frames.
	_unroll_tween = create_tween()
	_unroll_tween.tween_interval(UiOpening.FIRST_SECTION)
	_unroll_tween.tween_method(_set_unroll, 0.0, 1.0, UNROLL_SECONDS).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_unroll_tween.tween_callback(end_unroll)
	UiOpening.stage(self, [], [UiOpening.rows(_legend())], [], UiOpening.CAP_WINDOW,
			UiOpening.FIRST_SECTION + UiOpening.SECTION_GAP, Vector2(0, UiOpening.STAGE_RISE), true)


## Addition: the distance in map pixels from [param origin] to the farthest corner of an explored cell (at least one
## cell's pitch): where the unroll ends.
func explored_reach(origin: Vector2) -> float:
	var run := _run()
	var reach := float(_pitch)
	if run == null or run.current_floor == null:
		return maxf(reach, _map().size.length())
	var dfloor := run.current_floor
	for y in dfloor.height:
		for x in dfloor.width:
			if not dfloor.is_explored(Vector2i(x, y)):
				continue
			var near := Vector2(x, y) * _pitch
			var far := Vector2(maxf(absf(near.x - origin.x), absf(near.x + _pitch - origin.x)),
					maxf(absf(near.y - origin.y), absf(near.y + _pitch - origin.y)))
			reach = maxf(reach, far.length())
	return reach


## Addition: how far the map has unrolled, 0 to 1 (1 when it is whole: no unroll running).
func unroll_amount() -> float:
	return float(_unroll.get_shader_parameter(&"amount")) if _unroll != null else 1.0


## Addition: the unroll's mask while it runs, or null (tests read its origin).
func unroll_material() -> ShaderMaterial:
	return _unroll


## Addition: ends the unroll at once: the map whole, its mask gone.
func end_unroll() -> void:
	if _unroll_tween != null and _unroll_tween.is_valid():
		_unroll_tween.kill()
	_unroll_tween = null
	if _unroll != null and is_instance_valid(get_node_or_null("%Map")):
		var map := _map()
		if map.material == _unroll:
			map.material = null
	_unroll = null


func _set_unroll(value: float) -> void:
	if _unroll != null:
		_unroll.set_shader_parameter(&"amount", value)


## Addition: the map area in canvas coordinates (the HUD's, else the canvas minus the sidebar).
static func map_area_rect(ctx: DungeonContext, probe: Node) -> Rect2:
	if ctx != null and ctx.hud != null:
		var rect := ctx.hud.map_area_rect()
		if rect.size.x > 0.0:
			return rect
	var canvas := Vector2(960, 540)
	var tree := Engine.get_main_loop() as SceneTree
	if probe != null and probe.is_inside_tree():
		canvas = probe.get_viewport().get_visible_rect().size
	elif tree != null and tree.root != null:
		canvas = tree.root.get_visible_rect().size
	return Rect2(0, 0, maxf(0.0, canvas.x - SIDEBAR_WIDTH), canvas.y)


## Addition: the cell pitch of 4.15 for a [param map_size] floor in a [param area] map area.
static func pitch_for(map_size: Vector2i, area: Vector2) -> int:
	var cells := maxi(1, maxi(map_size.x, map_size.y))
	var room := minf(area.x - EXTRA_WIDTH, area.y - EXTRA_HEIGHT)
	return clampi(floori(room / cells), MIN_PITCH, MAX_PITCH)


## Proposed: Binds the overlay.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	var run := _run()
	if run != null and run.player != null:
		_cursor = run.player.cell
	var title := _title_label()
	if title != null and run != null:
		var biome := floor_biome_name(run.current_floor)
		var floor_text := "Floor %d" % (run.floor_index + 1) if run.is_endless() \
				else "Floor %d/%d" % [run.floor_index + 1, run.floor_count()]
		var parts := PackedStringArray(["Map", floor_text])
		if not biome.is_empty():
			parts.append(biome)
		title.text = UiFormat.join(parts).to_upper()


## Addition: the display name of [param dfloor]'s default biome (its first biome, G31), or "".
static func floor_biome_name(dfloor: DungeonFloor) -> String:
	if dfloor == null or dfloor.biomes.is_empty() or dfloor.biomes[0] == null:
		return ""
	var biome := dfloor.biomes[0]
	return biome.display_name if not biome.display_name.is_empty() else String(biome.id)


## Addition: sizes the panel for the floor and centres it in [param area] (canvas coordinates).
func layout(area: Rect2) -> void:
	var run := _run()
	var map_size := Vector2i(28, 28)
	if run != null and run.current_floor != null:
		map_size = Vector2i(run.current_floor.width, run.current_floor.height)
	_pitch = pitch_for(map_size, area.size)
	var map_px := Vector2(map_size) * _pitch
	var panel := map_px + Vector2(EXTRA_WIDTH, EXTRA_HEIGHT)
	# The children's minimum sizes first: the panel's size is clamped to their (scene-sized) minimum otherwise and
	# a free Control never shrinks back afterwards.
	var map := _map()
	map.custom_minimum_size = map_px
	map.size = map_px
	var legend := _legend()
	legend.custom_minimum_size = Vector2(LEGEND_WIDTH, map_px.y)
	_build_legend()
	custom_minimum_size = panel
	size = panel
	reset_size()
	position = (area.position + ((area.size - size) / 2.0).floor()).max(area.position)
	map.queue_redraw()


## Addition: the cell pitch in use.
func pitch() -> int:
	return _pitch


## Addition: the travel cursor's cell.
func cursor_cell() -> Vector2i:
	return _cursor


## Addition: moves the travel cursor to [param cell] (kept on the floor) and previews the path to it.
func set_cursor(cell: Vector2i) -> void:
	var run := _run()
	if run == null or run.current_floor == null:
		_cursor = cell
		return
	var dfloor := run.current_floor
	_cursor = Vector2i(clampi(cell.x, 0, dfloor.width - 1), clampi(cell.y, 0, dfloor.height - 1))
	_path = run.queries.travel_path(_cursor) if run.queries != null and dfloor.is_explored(_cursor) \
			else ([] as Array[Vector2i])
	_map().queue_redraw()


## Proposed: The overlay's keys (the Overlay routes the top modal's input here).
func handle_input(event: InputEvent) -> bool:
	if _closing:
		return false
	if event is InputEventKey and event.is_pressed():
		if event.is_action_pressed(&"ui_cancel", false, true) or _exact(event, &"cancel") \
				or _exact(event, &"toggle_map"):
			close_overlay()
			return true
		if _exact(event, &"descend"):
			_jump(Enums.InteractKind.STAIRS_DOWN)
			return true
		if _exact(event, &"leave"):
			_jump(Enums.InteractKind.EXIT)
			return true
		if _exact(event, &"confirm") or event.is_action_pressed(&"ui_accept", false, true):
			choose(_cursor)
			return true
		var action := DungeonWindow.action_of(event)
		var direction := DungeonWindow.direction_of(action)
		if direction != Vector2i.ZERO:
			var step := FAST_STEP if DungeonWindow.shift_held(event) else 1
			set_cursor(_cursor + direction * step)
			return true
		return true
	return false


## Addition: Enter or a click: closes the overlay and travels to [param cell] when it is explored (U2).
func choose(cell: Vector2i) -> void:
	var run := _run()
	if run == null or run.current_floor == null or not run.current_floor.is_explored(cell):
		if _ctx != null:
			_ctx.reject(RunQueries.NO_PATH_REASON, null)
		return
	close_overlay()
	travel_chosen.emit(cell)


## Proposed: Pops the overlay and emits closed.
func close_overlay() -> void:
	if _closing:
		return
	_closing = true
	Overlay.pop_modal(self)
	closed.emit()
	queue_free()


## Addition: the travel path shown (tests).
func shown_path() -> Array[Vector2i]:
	return _path.duplicate()


func _ready() -> void:
	var map := _map()
	map.draw.connect(_draw_map)
	map.gui_input.connect(_on_map_input)
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	refresh_key_texts()


func _input(event: InputEvent) -> void:
	# Milestone 21 step 2 (UI_DESIGN 33.3): the first key, click or wheel tick ends the unroll (then is handled as usual).
	if _unroll != null and UiOpening.is_finishing_event(event):
		end_unroll()
	# The InputRouter routes the top modal's keys here (Overlay.handle_input); without one (menus, tests) the overlay
	# reads them itself, like the framework's dialogs.
	if _closing or Overlay.top_modal() != self or not is_visible_in_tree():
		return
	# The viewport first: a key that closes the overlay pops it out of the tree, where get_viewport() is null.
	var viewport := get_viewport()
	if event is InputEventKey and handle_input(event):
		viewport.set_input_as_handled()


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := _cell_at((event as InputEventMouseMotion).position)
		if cell != _cursor and _run() != null and _run().current_floor.in_bounds(cell):
			set_cursor(cell)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# The press is accepted before choosing or closing: closing pops the overlay out of the tree, where
		# accept_event does nothing, and the same press went on to the world under the pointer (a bump, a second
		# travel, the world's context menu; UI_DESIGN 6.7: a modal consumes its clicks).
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_map().accept_event()
			choose(_cell_at(button.position))
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_map().accept_event()
			close_overlay()


func _cell_at(local: Vector2) -> Vector2i:
	return Vector2i(floori(local.x / _pitch), floori(local.y / _pitch))


func _jump(kind: Enums.InteractKind) -> void:
	var run := _run()
	if run == null or run.queries == null:
		return
	var known := run.queries.known_interactable(kind)
	if known == null:
		if kind == Enums.InteractKind.STAIRS_DOWN and _ctx != null:
			_ctx.reject(RunQueries.STAIRS_UNKNOWN_REASON, null)
		return
	set_cursor(known.cell)


func _draw_map() -> void:
	var map := _map()
	var run := _run()
	if run == null or run.current_floor == null:
		return
	MapPainter.draw_floor(map, run, Vector2.ZERO, _pitch)
	for c: Vector2i in _path:
		var centre := (Vector2(c) + Vector2(0.5, 0.5)) * _pitch
		var dot := maxf(1.0, floorf(_pitch / 4.0))
		map.draw_rect(Rect2((centre - Vector2(dot, dot) / 2.0).floor(), Vector2(dot, dot)), UiPalette.ACCENT)
	_draw_cursor(map, Rect2(Vector2(_cursor) * _pitch, Vector2(_pitch, _pitch)))


# Four 1-px accent corner brackets at the cell pitch (4.15).
func _draw_cursor(map: Control, rect: Rect2) -> void:
	var color := UiPalette.ACCENT
	var length := mini(BRACKET, maxi(1, floori(_pitch / 3.0)))
	var corners := [rect.position, Vector2(rect.end.x - 1, rect.position.y), Vector2(rect.position.x, rect.end.y - 1),
		rect.end - Vector2.ONE]
	var signs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var corner: Vector2 = corners[i]
		var sign_vector: Vector2 = signs[i]
		map.draw_rect(Rect2(Vector2(minf(corner.x, corner.x + sign_vector.x * (length - 1)), corner.y),
				Vector2(length, 1)), color)
		map.draw_rect(Rect2(Vector2(corner.x, minf(corner.y, corner.y + sign_vector.y * (length - 1))),
				Vector2(1, length)), color)


func _build_legend() -> void:
	var legend := _legend()
	for child: Node in legend.get_children():
		legend.remove_child(child)
		child.queue_free()
	var header := Label.new()
	header.theme_type_variation = &"SectionHeader"
	header.text = "LEGEND"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(header)
	for entry: Array in LEGEND:
		var row := HBoxContainer.new()
		row.theme_type_variation = &"GapRow"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var swatch := ColorRect.new()
		swatch.color = UiPalette.color(entry[2])
		swatch.custom_minimum_size = Vector2(SWATCH, SWATCH)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(swatch)
		var text := Label.new()
		text.theme_type_variation = &"BodyLabel"
		text.text = str(entry[1])
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text)
		legend.add_child(row)


## Addition: the legend rows as shown ("you", "stairs down"...), for tests.
func legend_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Node in _legend().get_children():
		if row is HBoxContainer:
			for child: Node in row.get_children():
				if child is Label:
					out.append((child as Label).text)
	return out


## Addition: the footer with the live keys (6.10): "ARROWS MOVE · > STAIRS · < DOOR · ENTER TRAVEL · ESC CLOSE".
static func footer_text() -> String:
	return "%s MOVE · %s STAIRS · %s DOOR · %s TRAVEL · ESC CLOSE" % [DungeonWindow.arrows_text(),
			DungeonWindow.key_text(&"descend", ">"), DungeonWindow.key_text(&"leave", "<"),
			DungeonWindow.key_text(&"confirm", "ENTER")]


## Addition: re-reads the footer's keys after a rebind.
func refresh_key_texts() -> void:
	var footer := _footer_label()
	if footer != null:
		footer.text = footer_text()


func _map() -> Control:
	return get_node("%Map") as Control


func _legend() -> VBoxContainer:
	return get_node("%Legend") as VBoxContainer


func _title_label() -> Label:
	return get_node_or_null("%Title") as Label


func _footer_label() -> Label:
	return get_node_or_null("%Footer") as Label


func _run() -> RunSession:
	return _ctx.run if _ctx != null else null


static func _exact(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action, false, true)
