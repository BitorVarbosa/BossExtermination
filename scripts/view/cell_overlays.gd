class_name CellOverlays
extends Node2D
## Everything drawn on cells above the world and below the HUD (ARCHITECTURE §9, §16; UI_DESIGN 3.7, 7.3-7.5, 7.8, 9.3,
## 12.2): hover cursors, travel paths, move highlights, the tile grid, threat cells and the danger map, the targeting
## range, blast, line of fire, brackets, aim cursor and predicted-damage labels, step markers, interaction candidates
## and the buffered-command marker. It lives on the World-overlays layer, redraws only when a group changes (Unity N4),
## and knows no rule: Targeting, Travel, CursorHints, LookMode and PlayerInput (M15) decide what it shows, from core
## queries.
##
## Four child canvas items keep redraws small: the static fills (grid to path), the static marks (candidates,
## brackets, hover and look cursors), the pulsing ones (the aim cursor at alpha 1.0 <-> 0.55 over 0.8 s, the queued
## marker at 4 Hz, the range-edge flash), which redraw every frame only while shown, and the texts on top (labels, step
## numbers, danger numbers). The marks and the pulse sit at MARK_Z, above the enemy bars (EntityBars, z 0), so a bar
## forced on while aiming never hides a bracket or a cursor; the texts at TEXT_Z above them. Predicted-damage labels
## never overlap: a label meeting one already laid out is lifted above it (review 2026-10-26). Setters precompute what
## _draw needs, so drawing allocates nothing.

## Proposed: The "no cell" value that hides a single-cell group.
const NO_CELL := Vector2i(-1, -1)

## Proposed: Hover sprite misc/cursor_green.png: a click moves or travels.
const HOVER_MOVE := &"move"

## Proposed: Hover sprite misc/cursor_red.png: a click attacks.
const HOVER_ATTACK := &"attack"

## Proposed: Hover sprite misc/cursor.png tinted info: a click opens, goes down or leaves.
const HOVER_INTERACT := &"interact"

## Proposed: Hover sprite misc/cursor_red.png: no path, a corner squeeze, a neutral blocker.
const HOVER_BLOCKED := &"blocked"

## Addition: hover sprite misc/cursor.png untinted (look, UI_DESIGN 12.2).
const HOVER_LOOK := &"look"

## Proposed: A predicted-damage label without a chip.
const CHIP_NONE := &""

## Proposed: The LethalChip "KILL": the non-crit prediction kills.
const CHIP_KILL := &"kill"

## Proposed: The LethalChipCrit "KILL?": only a crit kills.
const CHIP_KILL_CRIT := &"kill_crit"

## Proposed: "IMMUNE" in text_muted at 100 % resistance.
const CHIP_IMMUNE := &"immune"

## Addition: move-highlight kinds of set_move_highlights (the bump hints of RunQueries).
const MOVE_KIND_MOVE := &"move"
const MOVE_KIND_ATTACK := &"attack"
const MOVE_KIND_INTERACT := &"interact"

const CELL := Grid.OVERLAY_CELL
## Addition: corner bracket arm length (UI_DESIGN 7.4).
const BRACKET_ARM := 12.0
## Addition: the aim cursor's pulse (UI_DESIGN 7.4, 8.4).
const AIM_PULSE_PERIOD := 0.8
const AIM_PULSE_LOW := 0.55
## Addition: the queued marker's blink (4 Hz).
const QUEUED_BLINK_PERIOD := 0.25
## Addition: the range-edge flash (UI_DESIGN 7.6).
const EDGE_FLASH := 0.15
## Addition: the out_of_range hatch alpha (UI_DESIGN 7.3: 70 %).
const HATCH_ALPHA := 0.7
## Addition: the blast fill and edge alphas (UI_DESIGN 7.4: 32 % and 85 %).
const AREA_FILL_ALPHA := 0.32
const AREA_EDGE_ALPHA := 0.85
## Addition: the tile grid's alpha (UI_DESIGN 3.7: border at 25 %).
const GRID_ALPHA := 0.25
## Addition: where a label's baseline sits relative to the cell's top (the capitals just over the tile's top edge).
const LABEL_BASELINE_DY := 4.0
## Addition: gap between a label's number and its chip.
const LABEL_GAP := 2.0
## Addition: the z of the texts (labels, chips, step and danger numbers): above the enemy bars, below the floating
## text (FxLayer, z 20 in world_view.tscn).
const TEXT_Z := 10
## Addition: the z of the marks (candidate outlines, target brackets, hover, look and aim cursors, the queued marker,
## the range-edge flash): above the enemy bars (z 0), below the texts.
const MARK_Z := 5
## Addition: the height of a label's capitals above its baseline (Jersey 19; the chip is centred on them).
const LABEL_CAP_HEIGHT := 10.0
## Addition: at most this many lifts per label when it meets labels already laid out.
const LABEL_MAX_LIFTS := 6

const _CURSOR := preload("res://assets/dcss/misc/cursor.png")
const _CURSOR_GREEN := preload("res://assets/dcss/misc/cursor_green.png")
const _CURSOR_RED := preload("res://assets/dcss/misc/cursor_red.png")
const _OUT_OF_RANGE := preload("res://assets/dcss/misc/out_of_range.png")
const _RAY := preload("res://assets/dcss/misc/ray.png")
const _RAY_OUT := preload("res://assets/dcss/misc/ray_out_of_range.png")
const _PATH_FROM: Array[Texture2D] = [
	preload("res://assets/dcss/misc/travel_path_from_1.png"), preload("res://assets/dcss/misc/travel_path_from_2.png"),
	preload("res://assets/dcss/misc/travel_path_from_3.png"), preload("res://assets/dcss/misc/travel_path_from_4.png"),
	preload("res://assets/dcss/misc/travel_path_from_5.png"), preload("res://assets/dcss/misc/travel_path_from_6.png"),
	preload("res://assets/dcss/misc/travel_path_from_7.png"), preload("res://assets/dcss/misc/travel_path_from_8.png"),
]
const _PATH_TO: Array[Texture2D] = [
	preload("res://assets/dcss/misc/travel_path_to_1.png"), preload("res://assets/dcss/misc/travel_path_to_2.png"),
	preload("res://assets/dcss/misc/travel_path_to_3.png"), preload("res://assets/dcss/misc/travel_path_to_4.png"),
	preload("res://assets/dcss/misc/travel_path_to_5.png"), preload("res://assets/dcss/misc/travel_path_to_6.png"),
	preload("res://assets/dcss/misc/travel_path_to_7.png"), preload("res://assets/dcss/misc/travel_path_to_8.png"),
]

var _floor: WorldMap = null
var _grid_on: bool = false
var _grid_rects: Array[Rect2] = []
var _hover_cell: Vector2i = NO_CELL
var _hover_kind: StringName = &""
var _path_sprites: Array[Texture2D] = []
var _path_points: PackedVector2Array = PackedVector2Array()
var _path_colors: PackedColorArray = PackedColorArray()
var _path_cells: Array[Vector2i] = []
var _path_start: Vector2i = NO_CELL
# The cells of the path (start included) the current sprites colour danger.
var _path_danger: Array[Vector2i] = []
var _move_rects: Array[Rect2] = []
var _move_colors: PackedColorArray = PackedColorArray()
var _move_kinds: Dictionary = {}
var _threat_rects: Array[Rect2] = []
# The threat cells and step numbers as set_threat received them; the drawn ones keep only the explored cells.
var _threat_cells: Dictionary = {}
var _threat_numbers: Dictionary = {}
var _threat_texts: Array[_Text] = []
var _range_in: Array[Vector2i] = []
var _range_out: Array[Vector2i] = []
var _range_opacity: float = 1.0
var _range_edges: Array[Rect2] = []
var _area_cells: Array[Vector2i] = []
var _area_color: Color = Color.WHITE
var _area_valid: bool = true
var _area_edges: Array[Rect2] = []
var _lof_cells: Array[Vector2i] = []
var _lof_blocked_from: int = -1
var _brackets_valid: Array[Vector2i] = []
var _brackets_hit: Array[Vector2i] = []
var _aim_cell: Vector2i = NO_CELL
var _aim_valid: bool = true
var _labels: Array[Dictionary] = []
var _labels_opacity: float = 1.0
var _label_texts: Array[_Text] = []
var _label_chips: Array[_Chip] = []
var _label_rects: Array[Rect2] = []
var _markers: Array[Dictionary] = []
var _marker_texts: Array[_Text] = []
var _look_cell: Vector2i = NO_CELL
var _candidates: Array[Vector2i] = []
var _queued_cell: Vector2i = NO_CELL
var _edge_flash_start: float = -1000.0
var _low: Node2D = null
var _marks: Node2D = null
var _pulse: Node2D = null
var _high: Node2D = null

# Chip boxes faded for a label alpha below 1 (the hotbar hover preview), per theme box and alpha.
static var _faded_boxes: Dictionary = {}


# A text to draw: font, size, outline, colours, baseline position.
class _Text extends RefCounted:
	var text: String = ""
	var font: Font = null
	var size: int = 16
	var outline: int = 0
	var color: Color = Color.WHITE
	var outline_color: Color = Color.BLACK
	var baseline: Vector2 = Vector2.ZERO


# A chip: its box and its text.
class _Chip extends RefCounted:
	var box: StyleBox = null
	var rect: Rect2 = Rect2()
	var label: _Text = null


# One predicted-damage label laid out: its number, its chip and the rect they cover (1-px outlines included).
class _Label extends RefCounted:
	var text: _Text = null
	var chip: _Chip = null
	var rect: Rect2 = Rect2()

	func shift(dy: float) -> void:
		rect.position.y += dy
		if text != null:
			text.baseline.y += dy
		if chip != null:
			chip.rect.position.y += dy
			chip.label.baseline.y += dy


func _ready() -> void:
	_ensure_layers()


func _process(_delta: float) -> void:
	if _pulse == null:
		return
	if _needs_pulse():
		_pulse.queue_redraw()
	else:
		_pulse.queue_redraw()
		set_process(false)


## Proposed: The floor whose explored cells the grid reads (WorldView.rebuild sets it).
func set_floor(dfloor: WorldMap) -> void:
	_floor = dfloor
	refresh_grid()


## Proposed: The tile grid setting (UI_DESIGN 3.7): 1-px border lines at 25 % on explored cells.
func set_grid_visible(on: bool) -> void:
	if on == _grid_on:
		return
	_grid_on = on
	refresh_grid()


## Addition: rebuilds the grid, and the threat cells shown, from the floor's explored cells (WorldView calls it when
## the fog changes).
func refresh_grid() -> void:
	_grid_rects.clear()
	if _grid_on and _floor != null:
		_grid_rects = grid_rects(_floor)
	if not _threat_cells.is_empty() or not _threat_numbers.is_empty():
		_build_threat()
		_redraw_high()
	_redraw_low()


## Proposed: The hover cursor sprite (HOVER_*) on [param cell]; NO_CELL hides it.
func set_hover(cell: Vector2i, kind: StringName) -> void:
	if cell == _hover_cell and kind == _hover_kind:
		return
	_hover_cell = cell
	_hover_kind = kind
	_redraw_marks()


## Proposed: The travel path preview from [param start] (DCSS travel_path_from / _to sprites modulated accent; steps on
## [param danger] cells in danger). On path cell c_i: from_<direction to c_(i-1)> and, unless it is the last cell,
## to_<direction to c_(i+1)>; the start cell draws to_<direction to c_1> (UI_DESIGN 3.7). Setting the same path again
## with another start or other danger cells on it (the danger map toggled, its threats gone) recolours it.
func set_path(path: Array[Vector2i], start: Vector2i, danger: Dictionary = {}) -> void:
	var touched: Array[Vector2i] = []
	if not path.is_empty():
		if danger.has(start):
			touched.append(start)
		for c: Vector2i in path:
			if danger.has(c):
				touched.append(c)
	if path == _path_cells and start == _path_start and touched == _path_danger:
		return
	_path_cells = path.duplicate()
	_path_start = start
	_path_danger = touched
	_path_sprites.clear()
	_path_points = PackedVector2Array()
	_path_colors = PackedColorArray()
	if not path.is_empty():
		_add_path_sprite(_PATH_TO, start, path[0], start, danger)
		for i in path.size():
			var c := path[i]
			var previous := start if i == 0 else path[i - 1]
			_add_path_sprite(_PATH_FROM, c, previous, c, danger)
			if i < path.size() - 1:
				_add_path_sprite(_PATH_TO, c, path[i + 1], c, danger)
	_redraw_low()


## Proposed: Hides the path preview.
func clear_path() -> void:
	if _path_cells.is_empty():
		return
	_path_cells.clear()
	_path_start = NO_CELL
	_path_danger.clear()
	_path_sprites.clear()
	_path_points = PackedVector2Array()
	_path_colors = PackedColorArray()
	_redraw_low()


## Proposed: The move highlights of the hero's neighbours (setting): {cell: &"move" | &"attack" | &"interact"}; empty
## hides them.
func set_move_highlights(kinds: Dictionary) -> void:
	if kinds == _move_kinds:
		return
	_move_kinds = kinds.duplicate()
	_move_rects.clear()
	_move_colors = PackedColorArray()
	for c: Vector2i in kinds:
		var kind: StringName = StringName(str(kinds[c]))
		var color := UiPalette.MOVE_HINT
		if kind == MOVE_KIND_ATTACK:
			color = UiPalette.ATTACK_HINT
		elif kind == MOVE_KIND_INTERACT:
			color = UiPalette.INTERACT_HINT
		elif kind != MOVE_KIND_MOVE:
			continue
		_move_rects.append(cell_rect(c))
		_move_colors.append(color)
	_redraw_low()


## Proposed: Threat cells {cell: damage} filled threat (the danger map or the hovered enemy's zone) and the step damage
## {cell: damage} printed on the hero's neighbours (Silkscreen 8 in danger, centred; nothing when 0); empty hides them.
## Only the floor's explored cells show either (the fog keeps the others void, UI_DESIGN 9.3: a threat drawn there
## would trace the unexplored corridors an enemy can reach); a cell explored later shows at the next refresh_grid.
func set_threat(cells: Dictionary, numbers: Dictionary = {}) -> void:
	_threat_cells = cells.duplicate()
	_threat_numbers = numbers.duplicate()
	_build_threat()
	_redraw_low()
	_redraw_high()


## Addition: whether [param c] may show a threat cell or number: explored on the floor (any cell with no floor set).
func shows_threat_on(c: Vector2i) -> bool:
	return _floor == null or _floor.is_explored(c)


# Lays out the threat fills and step numbers of the explored cells among the ones set_threat received.
func _build_threat() -> void:
	_threat_rects.clear()
	for c: Vector2i in _threat_cells:
		if shows_threat_on(c):
			_threat_rects.append(cell_rect(c))
	_threat_texts.clear()
	var font := WorldFonts.font(WorldFonts.MICRO)
	var fsize := WorldFonts.font_size(WorldFonts.MICRO)
	for c: Vector2i in _threat_numbers:
		var value := float(_threat_numbers[c])
		if value <= 0.0 or not shows_threat_on(c):
			continue
		var label := _Text.new()
		label.text = UiFormat.amount(value)
		label.font = font
		label.size = fsize
		label.outline = WorldFonts.outline_size(WorldFonts.MICRO)
		label.outline_color = WorldFonts.outline_color(WorldFonts.MICRO)
		label.color = UiPalette.DANGER
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var ascent := font.get_ascent(fsize)
		var height := font.get_height(fsize)
		label.baseline = Vector2(roundf(c.x * CELL + (CELL - width) / 2.0),
				roundf(c.y * CELL + (CELL - height) / 2.0 + ascent))
		_threat_texts.append(label)


## Proposed: The targeting range: the range tint on [param in_sight], the out_of_range hatch on [param out_of_sight],
## the range edge (7.3); [param opacity] 0.6 for the hotbar hover preview (7.11).
func set_range(in_sight: Array[Vector2i], out_of_sight: Array[Vector2i], opacity: float = 1.0) -> void:
	_range_in = in_sight.duplicate()
	_range_out = out_of_sight.duplicate()
	_range_opacity = clampf(opacity, 0.0, 1.0)
	var all_cells: Array[Vector2i] = []
	all_cells.append_array(in_sight)
	all_cells.append_array(out_of_sight)
	_range_edges = edge_rects(all_cells)
	_redraw_low()


## Proposed: The blast preview: [param color] at 32 % with a 1-px edge at 85 %, or danger with the hatch when not
## [param valid] (7.4).
func set_area(cells: Array[Vector2i], color: Color, valid: bool) -> void:
	_area_cells = cells.duplicate()
	_area_color = color
	_area_valid = valid
	_area_edges = edge_rects(cells)
	_redraw_low()


## Proposed: misc/ray.png on [param cells] and misc/ray_out_of_range.png from index [param blocked_from] on (-1: nothing
## blocks). The caller passes the line without its two ends (7.3).
func set_line_of_fire(cells: Array[Vector2i], blocked_from: int = -1) -> void:
	_lof_cells = cells.duplicate()
	_lof_blocked_from = blocked_from
	_redraw_low()


## Proposed: Corner brackets: text_muted on the valid targets, danger on the aimed or hit ones.
func set_brackets(valid_cells: Array[Vector2i], hit_cells: Array[Vector2i]) -> void:
	_brackets_valid = valid_cells.duplicate()
	_brackets_hit = hit_cells.duplicate()
	_redraw_marks()


## Proposed: The pulsing aim cursor (misc/cursor.png, misc/cursor_red.png when invalid); NO_CELL hides it.
func set_aim(cell: Vector2i, valid: bool) -> void:
	if cell == _aim_cell and valid == _aim_valid:
		return
	_aim_cell = cell
	_aim_valid = valid
	_start_pulse()


## Proposed: Predicted-damage labels above the affected entities: {cell: Vector2i, text: String, color: Color, chip:
## StringName (CHIP_*)} (7.5). The text is drawn in FloatHit's font (Jersey 19, 1-px outline) in its colour; KILL and
## KILL? on their LethalChip boxes; IMMUNE in text_muted. A whole label (number, outline, chip box and word) is drawn at
## its colour's alpha times [param opacity] (Addition; 7.11's hover preview: pass 0.6 here or in the colours, not
## both). Labels are laid out row by row, left to right; one that would meet a label already placed (a number or chip
## spilling over the next cell in a cluster) is lifted above it, so every affected entity's number stays readable.
func set_labels(labels: Array[Dictionary], opacity: float = 1.0) -> void:
	var alpha := clampf(opacity, 0.0, 1.0)
	if labels == _labels and alpha == _labels_opacity:
		return
	_labels = labels.duplicate(true)
	_labels_opacity = alpha
	_label_texts.clear()
	_label_chips.clear()
	_label_rects.clear()
	var order: Array[Dictionary] = _labels.duplicate()
	order.sort_custom(_label_before)
	for spec: Dictionary in order:
		var laid := _layout_label(spec, alpha)
		if laid == null:
			continue
		var lifts := 0
		var blocker := _first_meeting(laid.rect, _label_rects)
		while blocker >= 0 and lifts < LABEL_MAX_LIFTS:
			laid.shift(_label_rects[blocker].position.y - laid.rect.end.y)
			lifts += 1
			blocker = _first_meeting(laid.rect, _label_rects)
		_label_rects.append(laid.rect)
		if laid.text != null:
			_label_texts.append(laid.text)
		if laid.chip != null:
			_label_chips.append(laid.chip)
	_redraw_high()


## Proposed: The confirmed steps of a multi-step cast: {cell: Vector2i, number: int} (7.8), drawn in MicroBold2x at the
## cell's top-left.
func set_step_markers(markers: Array[Dictionary]) -> void:
	_markers = markers.duplicate(true)
	_marker_texts.clear()
	var variation := WorldFonts.MICRO_BOLD_2X
	var font := WorldFonts.font(variation)
	var fsize := WorldFonts.font_size(variation)
	for spec: Dictionary in markers:
		var c: Vector2i = spec.get("cell", NO_CELL)
		if c == NO_CELL:
			continue
		var label := _Text.new()
		label.text = str(int(spec.get("number", 0)))
		label.font = font
		label.size = fsize
		label.outline = WorldFonts.outline_size(variation)
		label.outline_color = WorldFonts.outline_color(variation)
		label.color = UiPalette.ACCENT
		label.baseline = Vector2(c.x * CELL + 2.0, c.y * CELL + 1.0 + font.get_ascent(fsize))
		_marker_texts.append(label)
	_redraw_high()


## Proposed: Flashes the range edge once (0.15 s) when the keyboard aim reaches it (7.6).
func flash_range_edge() -> void:
	_edge_flash_start = UiMotion.now()
	_start_pulse()


## Proposed: Hides the range, area, line of fire, brackets, aim, labels and step markers.
func clear_targeting() -> void:
	_range_in.clear()
	_range_out.clear()
	_range_edges.clear()
	_area_cells.clear()
	_area_edges.clear()
	_lof_cells.clear()
	_lof_blocked_from = -1
	_brackets_valid.clear()
	_brackets_hit.clear()
	_aim_cell = NO_CELL
	_labels.clear()
	_labels_opacity = 1.0
	_label_texts.clear()
	_label_chips.clear()
	_label_rects.clear()
	_markers.clear()
	_marker_texts.clear()
	_edge_flash_start = -1000.0
	_redraw_low()
	_redraw_marks()
	_redraw_high()
	_start_pulse()


## Proposed: The look-mode cursor (misc/cursor.png); NO_CELL hides it.
func set_look(cell: Vector2i) -> void:
	if cell == _look_cell:
		return
	_look_cell = cell
	_redraw_marks()


## Proposed: info outlines on the candidate cells of the direction prompt (4.19); empty hides them.
func set_candidates(cells: Array[Vector2i]) -> void:
	_candidates = cells.duplicate()
	_redraw_marks()


## Proposed: The buffered command's target cell: a 1-px accent outline blinking at 4 Hz (6.8); NO_CELL hides it.
func set_queued(cell: Vector2i) -> void:
	if cell == _queued_cell:
		return
	_queued_cell = cell
	_start_pulse()


## Proposed: Hides every group (a floor change, the end of the run).
func clear_all() -> void:
	clear_targeting()
	_hover_cell = NO_CELL
	_hover_kind = &""
	clear_path()
	_move_kinds.clear()
	_move_rects.clear()
	_move_colors = PackedColorArray()
	_threat_cells.clear()
	_threat_numbers.clear()
	_threat_rects.clear()
	_threat_texts.clear()
	_look_cell = NO_CELL
	_candidates.clear()
	_queued_cell = NO_CELL
	_redraw_low()
	_redraw_marks()
	_redraw_high()
	_start_pulse()


## Addition: a summary of what is shown, for tests: {hover, path, path_danger (sprites coloured danger), move, threat,
## range_in, range_out, area, lof, brackets, aim, labels, markers, look, candidates, queued, grid}.
func shown() -> Dictionary:
	var path_danger := 0
	for color: Color in _path_colors:
		if color == UiPalette.DANGER:
			path_danger += 1
	return {
		"hover": _hover_cell, "hover_kind": _hover_kind, "path": _path_cells.size(), "path_sprites": _path_sprites.size(),
		"path_danger": path_danger,
		"move": _move_rects.size(), "threat": _threat_rects.size(), "threat_numbers": _threat_texts.size(),
		"range_in": _range_in.size(), "range_out": _range_out.size(), "range_edges": _range_edges.size(),
		"area": _area_cells.size(), "area_valid": _area_valid, "lof": _lof_cells.size(),
		"brackets": _brackets_valid.size() + _brackets_hit.size(), "aim": _aim_cell, "labels": _label_texts.size(),
		"chips": _label_chips.size(), "markers": _marker_texts.size(), "look": _look_cell,
		"candidates": _candidates.size(), "queued": _queued_cell, "grid": _grid_rects.size(),
	}


## Addition: the world rects the predicted-damage labels cover (number and chip, outlines included), in layout order
## (tests: no two intersect).
func label_rects() -> Array[Rect2]:
	return _label_rects.duplicate()


## Addition: the drawn colours of the labels' numbers, their outlines and their chip words and boxes, flattened (tests:
## the 7.11 hover preview dims all of them).
func label_alphas() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for label: _Text in _label_texts:
		out.append(label.color.a)
		out.append(label.outline_color.a)
	for chip: _Chip in _label_chips:
		out.append(chip.label.color.a)
		var flat := chip.box as StyleBoxFlat
		if flat != null:
			out.append(flat.bg_color.a)
	return out


## Addition: [param c]'s rect in world pixels.
static func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * CELL, c.y * CELL, CELL, CELL)


## Addition: the outer boundary of [param cells] as 1-px rects inside the boundary cells (one per exposed side).
static func edge_rects(cells: Array[Vector2i]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var inside: Dictionary = {}
	for c: Vector2i in cells:
		inside[c] = true
	for c: Vector2i in inside:
		var x := float(c.x * CELL)
		var y := float(c.y * CELL)
		if not inside.has(c + Vector2i.UP):
			out.append(Rect2(x, y, CELL, 1.0))
		if not inside.has(c + Vector2i.DOWN):
			out.append(Rect2(x, y + CELL - 1.0, CELL, 1.0))
		if not inside.has(c + Vector2i.LEFT):
			out.append(Rect2(x, y, 1.0, CELL))
		if not inside.has(c + Vector2i.RIGHT):
			out.append(Rect2(x + CELL - 1.0, y, 1.0, CELL))
	return out


## Addition: the tile grid of [param dfloor]'s explored cells as merged 1-px lines (one per run of cell borders).
static func grid_rects(dfloor: WorldMap) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if dfloor == null:
		return out
	var w := dfloor.width
	var h := dfloor.height
	var bottom := float(h * CELL - 1)
	var right := float(w * CELL - 1)
	# Horizontal lines on the border between rows y - 1 and y.
	for y in h + 1:
		var line_y := minf(float(y * CELL), bottom)
		var run_start := -1
		for x in w + 1:
			var on := x < w and (dfloor.is_explored(Vector2i(x, y)) or dfloor.is_explored(Vector2i(x, y - 1)))
			if on and run_start < 0:
				run_start = x
			elif not on and run_start >= 0:
				out.append(Rect2(run_start * CELL, line_y, (x - run_start) * CELL, 1.0))
				run_start = -1
	# Vertical lines on the border between columns x - 1 and x.
	for x in w + 1:
		var line_x := minf(float(x * CELL), right)
		var run_start := -1
		for y in h + 1:
			var on := y < h and (dfloor.is_explored(Vector2i(x, y)) or dfloor.is_explored(Vector2i(x - 1, y)))
			if on and run_start < 0:
				run_start = y
			elif not on and run_start >= 0:
				out.append(Rect2(line_x, run_start * CELL, 1.0, (y - run_start) * CELL))
				run_start = -1
	return out


## Addition: the DCSS travel-path sprite number (1..8 for N, NE, E, SE, S, SW, W, NW; y-down) of the step [param from_cell]
## to [param to_cell]; 0 for no step.
static func path_direction(from_cell: Vector2i, to_cell: Vector2i) -> int:
	var d := Vector2i(signi(to_cell.x - from_cell.x), signi(to_cell.y - from_cell.y))
	match d:
		Vector2i(0, -1):
			return 1
		Vector2i(1, -1):
			return 2
		Vector2i(1, 0):
			return 3
		Vector2i(1, 1):
			return 4
		Vector2i(0, 1):
			return 5
		Vector2i(-1, 1):
			return 6
		Vector2i(-1, 0):
			return 7
		Vector2i(-1, -1):
			return 8
	return 0


func _ensure_layers() -> void:
	if _low != null:
		return
	_low = Node2D.new()
	_low.name = "Cells"
	add_child(_low)
	_low.draw.connect(_draw_low)
	# Above the enemy bars (EntityBars, z 0, forced on while aiming): brackets and cursors keep their bottom edges.
	_marks = Node2D.new()
	_marks.name = "Marks"
	_marks.z_index = MARK_Z
	add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_pulse = Node2D.new()
	_pulse.name = "Pulse"
	_pulse.z_index = MARK_Z
	add_child(_pulse)
	_pulse.draw.connect(_draw_pulse)
	_high = Node2D.new()
	_high.name = "Texts"
	# Above the enemy bars (EntityBars, z 0): a label over the cell below a bar stays readable.
	_high.z_index = TEXT_Z
	add_child(_high)
	_high.draw.connect(_draw_high)
	set_process(false)


func _redraw_low() -> void:
	_ensure_layers()
	_low.queue_redraw()


func _redraw_marks() -> void:
	_ensure_layers()
	_marks.queue_redraw()


func _redraw_high() -> void:
	_ensure_layers()
	_high.queue_redraw()


func _start_pulse() -> void:
	_ensure_layers()
	_pulse.queue_redraw()
	set_process(_needs_pulse())


## Addition (milestone 20 step 3): the aim cursor's alpha at [param now] (UiMotion.now()): its pulse, or held at full
## strength with Reduce flashing (DECISIONS JU17; EntityView.reduce_flashing, applied by WorldView).
static func aim_alpha(now: float) -> float:
	return 1.0 if EntityView.reduce_flashing else UiMotion.pulse(now, AIM_PULSE_PERIOD, AIM_PULSE_LOW)


## Addition (milestone 20 step 3): whether the queued marker is drawn at [param now]: its 4-Hz blink, or always with
## Reduce flashing.
static func queued_shown(now: float) -> bool:
	return EntityView.reduce_flashing or UiMotion.blink(now, QUEUED_BLINK_PERIOD)


func _needs_pulse() -> bool:
	return _aim_cell != NO_CELL or _queued_cell != NO_CELL or UiMotion.now() - _edge_flash_start < EDGE_FLASH


func _add_path_sprite(sprites: Array[Texture2D], c: Vector2i, toward: Vector2i, colored: Vector2i,
		danger: Dictionary) -> void:
	var number := path_direction(c, toward)
	if number <= 0:
		return
	_path_sprites.append(sprites[number - 1])
	_path_points.append(Vector2(c.x * CELL, c.y * CELL))
	_path_colors.append(UiPalette.DANGER if danger.has(colored) else UiPalette.ACCENT)


# Row by row, then left to right (the layout order of set_labels).
static func _label_before(a: Dictionary, b: Dictionary) -> bool:
	var ca: Vector2i = a.get("cell", NO_CELL)
	var cb: Vector2i = b.get("cell", NO_CELL)
	return ca.y < cb.y or (ca.y == cb.y and ca.x < cb.x)


# The index of the first of [param rects] that [param rect] overlaps (sharing an edge is not overlapping), or -1.
static func _first_meeting(rect: Rect2, rects: Array[Rect2]) -> int:
	for i in rects.size():
		if rect.intersects(rects[i]):
			return i
	return -1


func _layout_label(spec: Dictionary, opacity: float) -> _Label:
	var c: Vector2i = spec.get("cell", NO_CELL)
	if c == NO_CELL:
		return null
	var label_text := str(spec.get("text", ""))
	var color: Color = spec.get("color", UiPalette.TEXT)
	var alpha := clampf(color.a * opacity, 0.0, 1.0)
	var chip := StringName(str(spec.get("chip", CHIP_NONE)))
	var font := WorldFonts.font(WorldFonts.HEADING)
	var fsize := WorldFonts.font_size(WorldFonts.HEADING)
	var text_w := 0.0
	if not label_text.is_empty():
		text_w = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var baseline_y := float(c.y * CELL) + LABEL_BASELINE_DY
	var chip_node: _Chip = null
	var chip_w := 0.0
	if chip == CHIP_KILL or chip == CHIP_KILL_CRIT or chip == CHIP_IMMUNE:
		chip_node = _make_chip(chip, alpha)
		chip_w = chip_node.rect.size.x
	if text_w <= 0.0 and chip_node == null:
		return null
	var laid := _Label.new()
	var total := text_w + (LABEL_GAP + chip_w if chip_node != null and text_w > 0.0 else chip_w)
	var left := roundf(c.x * CELL + (CELL - total) / 2.0)
	if text_w > 0.0:
		var label := _Text.new()
		label.text = label_text
		label.font = font
		label.size = fsize
		label.outline = WorldFonts.outline_size(WorldFonts.HEADING)
		var outline_color := WorldFonts.outline_color(WorldFonts.HEADING)
		outline_color.a *= alpha
		label.outline_color = outline_color
		label.color = Color(color.r, color.g, color.b, alpha)
		label.baseline = Vector2(left, baseline_y)
		laid.text = label
		# The capitals and their 1-px outline.
		laid.rect = Rect2(left - 1.0, baseline_y - LABEL_CAP_HEIGHT - 1.0, text_w + 2.0, LABEL_CAP_HEIGHT + 2.0)
	if chip_node != null:
		var chip_left := left + (text_w + LABEL_GAP if text_w > 0.0 else 0.0)
		# The chip's box is centred on the capitals of the number (Jersey's capitals end on the baseline).
		var capitals_mid := baseline_y - LABEL_CAP_HEIGHT / 2.0
		var top := roundf(capitals_mid - chip_node.rect.size.y / 2.0)
		var shift := Vector2(chip_left, top) - chip_node.rect.position
		chip_node.rect.position += shift
		chip_node.label.baseline += shift
		laid.chip = chip_node
		var chip_rect := chip_node.rect
		if chip_node.box == null:
			# A bare word (IMMUNE) has a 1-px outline around its box.
			chip_rect = chip_rect.grow(1.0)
		laid.rect = laid.rect.merge(chip_rect) if laid.text != null else chip_rect
	return laid


# [param box] with every colour's alpha multiplied by [param alpha] (cached; the theme's box is never changed).
static func _faded_box(box: StyleBox, alpha: float) -> StyleBox:
	if box == null or alpha >= 1.0:
		return box
	var key := "%d:%d" % [box.get_instance_id(), roundi(alpha * 1000.0)]
	if _faded_boxes.has(key):
		return _faded_boxes[key]
	var faded := box.duplicate() as StyleBox
	var flat := faded as StyleBoxFlat
	var textured := faded as StyleBoxTexture
	var line := faded as StyleBoxLine
	if flat != null:
		flat.bg_color.a *= alpha
		flat.border_color.a *= alpha
		flat.shadow_color.a *= alpha
	elif textured != null:
		textured.modulate_color.a *= alpha
	elif line != null:
		line.color.a *= alpha
	_faded_boxes[key] = faded
	return faded


func _make_chip(chip: StringName, alpha: float = 1.0) -> _Chip:
	var node := _Chip.new()
	var variation := &"LethalChip"
	var word := "KILL"
	if chip == CHIP_KILL_CRIT:
		variation = &"LethalChipCrit"
		word = "KILL?"
	elif chip == CHIP_IMMUNE:
		variation = WorldFonts.MICRO_BOLD
		word = "IMMUNE"
	var font := WorldFonts.font(variation)
	var fsize := WorldFonts.font_size(variation)
	var label := _Text.new()
	label.text = word
	label.font = font
	label.size = fsize
	var word_color: Color = UiPalette.TEXT_MUTED if chip == CHIP_IMMUNE else WorldFonts.chip_font_color(variation)
	word_color.a *= alpha
	label.color = word_color
	var word_outline := WorldFonts.outline_color(variation)
	word_outline.a *= alpha
	label.outline_color = word_outline
	var box: StyleBox = null if chip == CHIP_IMMUNE else _faded_box(WorldFonts.chip_box(variation), alpha)
	label.outline = WorldFonts.outline_size(WorldFonts.MICRO_BOLD) if box == null else 0
	var text_w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var line_h := font.get_height(fsize)
	var left_m := box.get_margin(SIDE_LEFT) if box != null else 0.0
	var right_m := box.get_margin(SIDE_RIGHT) if box != null else 0.0
	var top_m := box.get_margin(SIDE_TOP) if box != null else 0.0
	var bottom_m := box.get_margin(SIDE_BOTTOM) if box != null else 0.0
	node.box = box
	node.rect = Rect2(0.0, 0.0, left_m + text_w + right_m, top_m + line_h + bottom_m)
	label.baseline = Vector2(left_m, top_m + font.get_ascent(fsize))
	node.label = label
	return node


func _draw_text(layer: CanvasItem, label: _Text) -> void:
	if label.outline > 0:
		layer.draw_string_outline(label.font, label.baseline, label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.size,
				label.outline, label.outline_color)
	layer.draw_string(label.font, label.baseline, label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.size, label.color)


# The static fills, bottom to top: grid, threat, range, move highlights, blast, line of fire, path.
func _draw_low() -> void:
	var grid_color := Color(UiPalette.BORDER.r, UiPalette.BORDER.g, UiPalette.BORDER.b, GRID_ALPHA)
	for rect: Rect2 in _grid_rects:
		_low.draw_rect(rect, grid_color)
	for rect: Rect2 in _threat_rects:
		_low.draw_rect(rect, UiPalette.THREAT)
	if not _range_in.is_empty() or not _range_out.is_empty():
		var tint := UiPalette.RANGE
		tint.a *= _range_opacity
		for c: Vector2i in _range_in:
			_low.draw_rect(cell_rect(c), tint)
		var hatch := Color(1.0, 1.0, 1.0, HATCH_ALPHA * _range_opacity)
		for c: Vector2i in _range_out:
			_tile(_low, _OUT_OF_RANGE, Vector2(c.x * CELL, c.y * CELL), hatch)
		var edge := UiPalette.RANGE_EDGE
		edge.a *= _range_opacity
		for rect: Rect2 in _range_edges:
			_low.draw_rect(rect, edge)
	for i in _move_rects.size():
		_low.draw_rect(_move_rects[i], _move_colors[i])
	if not _area_cells.is_empty():
		var base := _area_color if _area_valid else UiPalette.DANGER
		var fill := Color(base.r, base.g, base.b, AREA_FILL_ALPHA)
		var rim := Color(base.r, base.g, base.b, AREA_EDGE_ALPHA)
		for c: Vector2i in _area_cells:
			_low.draw_rect(cell_rect(c), fill)
			if not _area_valid:
				_tile(_low, _OUT_OF_RANGE, Vector2(c.x * CELL, c.y * CELL), Color(1.0, 1.0, 1.0, HATCH_ALPHA))
		for rect: Rect2 in _area_edges:
			_low.draw_rect(rect, rim)
	for i in _lof_cells.size():
		var c := _lof_cells[i]
		var blocked := _lof_blocked_from >= 0 and i >= _lof_blocked_from
		_tile(_low, _RAY_OUT if blocked else _RAY, Vector2(c.x * CELL, c.y * CELL))
	for i in _path_sprites.size():
		_tile(_low, _path_sprites[i], _path_points[i], _path_colors[i])


# The static marks above the enemy bars, bottom to top: candidates, brackets, hover and look cursors.
func _draw_marks() -> void:
	for c: Vector2i in _candidates:
		_draw_outline(_marks, cell_rect(c), UiPalette.INFO)
	for c: Vector2i in _brackets_valid:
		_draw_brackets(_marks, cell_rect(c), UiPalette.TEXT_MUTED)
	for c: Vector2i in _brackets_hit:
		_draw_brackets(_marks, cell_rect(c), UiPalette.DANGER)
	if _hover_cell != NO_CELL:
		_draw_hover(_marks, _hover_cell, _hover_kind)
	if _look_cell != NO_CELL:
		_tile(_marks, _CURSOR, Vector2(_look_cell.x * CELL, _look_cell.y * CELL))


# The animated ones: the aim cursor, the queued marker, the range-edge flash.
func _draw_pulse() -> void:
	var now := UiMotion.now()
	if _aim_cell != NO_CELL:
		_tile(_pulse, _CURSOR if _aim_valid else _CURSOR_RED, Vector2(_aim_cell.x * CELL, _aim_cell.y * CELL),
				Color(1.0, 1.0, 1.0, aim_alpha(now)))
	if _queued_cell != NO_CELL and queued_shown(now):
		_draw_outline(_pulse, cell_rect(_queued_cell), UiPalette.ACCENT)
	var since := now - _edge_flash_start
	if since < EDGE_FLASH and since >= 0.0:
		var flash := Color(UiPalette.TEXT.r, UiPalette.TEXT.g, UiPalette.TEXT.b, 1.0 - since / EDGE_FLASH)
		for rect: Rect2 in _range_edges:
			_pulse.draw_rect(rect, flash)


# The texts: danger-map numbers, predicted-damage labels and chips, step markers.
func _draw_high() -> void:
	for label: _Text in _threat_texts:
		_draw_text(_high, label)
	for label: _Text in _label_texts:
		_draw_text(_high, label)
	for chip: _Chip in _label_chips:
		if chip.box != null:
			_high.draw_style_box(chip.box, chip.rect)
		_draw_text(_high, chip.label)
	for label: _Text in _marker_texts:
		_draw_text(_high, label)


func _draw_hover(layer: CanvasItem, c: Vector2i, kind: StringName) -> void:
	var at := Vector2(c.x * CELL, c.y * CELL)
	match kind:
		HOVER_MOVE:
			_tile(layer, _CURSOR_GREEN, at)
		HOVER_ATTACK, HOVER_BLOCKED:
			_tile(layer, _CURSOR_RED, at)
		HOVER_INTERACT:
			_tile(layer, _CURSOR, at, UiPalette.INFO)
		_:
			_tile(layer, _CURSOR, at)


static func _draw_outline(layer: CanvasItem, rect: Rect2, color: Color) -> void:
	layer.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), color)
	layer.draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - 1.0), Vector2(rect.size.x, 1.0)), color)
	layer.draw_rect(Rect2(rect.position + Vector2(0.0, 1.0), Vector2(1.0, rect.size.y - 2.0)), color)
	layer.draw_rect(Rect2(rect.position + Vector2(rect.size.x - 1.0, 1.0), Vector2(1.0, rect.size.y - 2.0)), color)


static func _draw_brackets(layer: CanvasItem, rect: Rect2, color: Color) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x - 1.0
	var y1 := rect.end.y - 1.0
	var arm := BRACKET_ARM
	layer.draw_rect(Rect2(x0, y0, arm, 1.0), color)
	layer.draw_rect(Rect2(x0, y0 + 1.0, 1.0, arm - 1.0), color)
	layer.draw_rect(Rect2(x1 - arm + 1.0, y0, arm, 1.0), color)
	layer.draw_rect(Rect2(x1, y0 + 1.0, 1.0, arm - 1.0), color)
	layer.draw_rect(Rect2(x0, y1, arm, 1.0), color)
	layer.draw_rect(Rect2(x0, y1 - arm + 1.0, 1.0, arm - 1.0), color)
	layer.draw_rect(Rect2(x1 - arm + 1.0, y1, arm, 1.0), color)
	layer.draw_rect(Rect2(x1, y1 - arm + 1.0, 1.0, arm - 1.0), color)


# BE: DD's 32-px cursors and marks drawn over a 64-px overlay cell (canvas pixels: GDD §15.1), so a texel is two
# canvas pixels, the skin's density.
static func _tile(layer: CanvasItem, texture: Texture2D, at: Vector2, color: Color = Color.WHITE) -> void:
	if texture == null:
		return
	layer.draw_texture_rect(texture, Rect2(at, Vector2(CELL, CELL)), false, color)
