class_name MapPainter
extends RefCounted
## The one drawing rule of the minimap (M13) and the map overlay (M14) (UI_DESIGN 4.15, 9.1; DECISIONS G15): the same
## colours and visibility rules (explored terrain, remembered features once explored, entities only in view) at any cell
## pitch, so the two maps never disagree. Static helpers called from a CanvasItem's _draw. Never instantiated.
##
## What is drawn: explored floor and walls (brighter in view); the stairs and the exit door once the player has seen
## them (remembered); hostiles, item piles, chests (the hoard included) and the stash chest only on visible cells; the
## hero always, last. Markers fill their cell; at a pitch of 4 px or more they are inset by a quarter so the terrain
## around them stays readable.

## Proposed addition: Markers are drawn in this order (later ones on top): features, chests, piles, hostiles and guild
## members (`mm_ally`, UI_DESIGN 13.10), the hero.
const _LAYERS := 5


## Proposed: The cell pitch that fits [param map_size] cells in [param area_px] pixels, clamped to
## [[param min_pitch], [param max_pitch]] (the minimap: max(1, floor(84 / 28)) = 3).
static func pitch_for(map_size: Vector2i, area_px: int, min_pitch: int = 1, max_pitch: int = 16) -> int:
	var cells := maxi(1, maxi(map_size.x, map_size.y))
	return clampi(floori(float(area_px) / float(cells)), min_pitch, max_pitch)


## Proposed: Draws the current floor at [param origin] with [param pitch] px per cell on [param canvas] (call from its
## _draw). [param cell_of] (optional, [code]func(entity: Entity) -> Vector2i[/code]) places markers where the screen
## shows the entity (the minimap follows the replayed views); the simulation's cells otherwise.
static func draw_floor(canvas: CanvasItem, run: RunSession, origin: Vector2, pitch: int,
		cell_of: Callable = Callable()) -> void:
	if canvas == null or run == null or run.current_floor == null or pitch <= 0:
		return
	var dfloor := run.current_floor
	var side := Vector2(pitch, pitch)
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			var tint := terrain_color(run, c)
			if tint.a > 0.0:
				canvas.draw_rect(Rect2(origin + Vector2(c) * pitch, side), tint)
	var layers: Array[Array] = []
	for _i in _LAYERS:
		layers.append([])
	for e: Entity in dfloor.occupancy.entities():
		var tint := marker_color(run, e)
		if tint.a <= 0.0:
			continue
		layers[_layer_of(run, e)].append(e)
	for layer: Array in layers:
		for value: Variant in layer:
			var e: Entity = value
			var c: Vector2i = cell_of.call(e) if cell_of.is_valid() else e.cell
			if not dfloor.in_bounds(c):
				continue
			canvas.draw_rect(marker_rect(origin, c, pitch), marker_color(run, e))


## Proposed addition: The rect of a marker on cell [param c] (the whole cell below 4 px, inset by a quarter above).
static func marker_rect(origin: Vector2, c: Vector2i, pitch: int) -> Rect2:
	var cell_rect := Rect2(origin + Vector2(c) * pitch, Vector2(pitch, pitch))
	if pitch < 4:
		return cell_rect
	var inset := floorf(pitch / 4.0)
	return cell_rect.grow(-inset)


## Proposed: The mm_* colour of [param cell] (lit when in view), transparent when unexplored or off the floor.
static func terrain_color(run: RunSession, cell: Vector2i) -> Color:
	if run == null or run.current_floor == null:
		return Color(0, 0, 0, 0)
	var dfloor := run.current_floor
	if not dfloor.in_bounds(cell) or not dfloor.is_explored(cell):
		return Color(0, 0, 0, 0)
	var lit := dfloor.is_visible(cell)
	if dfloor.is_walkable(cell):
		return UiPalette.MM_FLOOR_LIT if lit else UiPalette.MM_FLOOR
	return UiPalette.MM_WALL_LIT if lit else UiPalette.MM_WALL


## Proposed: The marker colour of [param entity] (mm_player, mm_enemy...), transparent when it is not drawn (out of
## view, never seen, a corpse, a pillar).
static func marker_color(run: RunSession, entity: Entity) -> Color:
	var none := Color(0, 0, 0, 0)
	if run == null or entity == null or run.current_floor == null or not entity.is_alive():
		return none
	var dfloor := run.current_floor
	if entity == run.player:
		return UiPalette.MM_PLAYER
	if entity.is_member():
		return UiPalette.MM_ALLY
	var in_view := dfloor.in_bounds(entity.cell) and dfloor.is_visible(entity.cell)
	match entity.interact:
		Enums.InteractKind.STAIRS_DOWN:
			return UiPalette.MM_STAIRS if entity.seen else none
		Enums.InteractKind.EXIT:
			return UiPalette.MM_EXIT if entity.seen else none
		Enums.InteractKind.CHEST:
			return UiPalette.MM_CHEST if in_view else none
		Enums.InteractKind.STASH:
			return UiPalette.MM_STASH if in_view else none
		Enums.InteractKind.ENCOUNTER:
			# UI_DESIGN 25.3: a seen prop keeps its mark; a used one is dim.
			if not entity.seen or entity.encounter == null:
				return none
			return UiPalette.TEXT_DIM if entity.encounter.is_used() else UiPalette.MM_ENCOUNTER
		Enums.InteractKind.CHAMPION_DOOR:
			# UI_DESIGN 26.3: a seen closed door keeps its mark (an opened one has no interaction: no mark).
			return UiPalette.MM_CHAMPION if entity.seen else none
	# UI_DESIGN 30.2: a found trap keeps its warning dot once seen, in view or in the fog; a hidden one is never marked.
	if Traps.is_trap(entity):
		return UiPalette.WARNING if entity.seen and not entity.lurking else none
	if not in_view or entity.lurking:
		return none
	if entity.is_combatant() and run.player != null and run.player.is_hostile_to(entity):
		return UiPalette.MM_ENEMY
	if entity.is_pile():
		return UiPalette.MM_ITEM
	return none


static func _layer_of(run: RunSession, e: Entity) -> int:
	if e == run.player:
		return 4
	if e.is_member():
		return 3
	if e.is_feature() or Traps.is_trap(e):
		return 0
	if e.interact == Enums.InteractKind.CHEST or e.interact == Enums.InteractKind.STASH \
			or e.interact == Enums.InteractKind.ENCOUNTER:
		return 1
	if e.is_pile():
		return 2
	return 3
