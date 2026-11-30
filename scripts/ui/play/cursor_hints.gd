class_name CursorHints
extends Node
## What a click would do, shown before it is made (ARCHITECTURE §14 M15 "cursor hints"; UI_DESIGN 3.7, 5.2, 6.5, 12.2):
## on each change of the hovered cell at idle it sets the hover sprite and the hardware cursor
## (Overlay.set_world_cursor), the hint chip ("TRAVEL 7", "ATTACK · KILL"), the path preview, the move highlights, the
## hovered enemy's threat zone and the world tooltip, all from RunQueries; it hides them during replays, drags, modals
## and targeting, and owns the danger map toggle (f).
##
## Why polled: the hovered cell changes without any mouse event when the camera scrolls under a still pointer (the hero
## walks), so the cell under the pointer is read every frame and everything is recomputed only when it changes (12.2:
## "recomputed only when the hovered cell changes"). Over the HUD and the windows the pointer belongs to the controls
## (Godot's hovered control), and nothing here shows. [method hint_for] is the pure 12.2 table, so tests check it
## without a pointer.

## Addition: the 12.2 hint texts.
const HINT_PICK_UP := "PICK UP"
const HINT_GO_DOWN := "GO DOWN"
const HINT_LEAVE := "LEAVE"
const HINT_NO_DIAGONAL := "NO DIAGONAL"
const HINT_NO_PATH := "NO PATH"
const HINT_BLOCKED := "BLOCKED"
const HINT_LOOK := "LOOK"
## Addition (milestone 20 step 6): the chip of an adjacent attack that kills (the KILL cursor alternates with it).
const HINT_KILL := "ATTACK · KILL"
## BE phase C3 (GDD §4.4, §4.7): the chip of an attack on a non-hostile creature.
const HINT_PROVOKES := "ATTACK · PROVOKES"
## Addition (milestone 20 step 6; UI_DESIGN 32.7): the click ripple's length in seconds, its first and last radius in
## overlay pixels (BE phase C3, GDD §16.1: DD's 6 → 19 on its 32-px cells, ×2 on the 64-px overlay cell: 12 → 38)
## and the share of its time after which its ring thins out by the 4×4 Bayer order.
const RIPPLE_SECONDS := 0.25
const RIPPLE_FROM := 12.0
const RIPPLE_TO := 38.0
const RIPPLE_FADE_FROM := 0.5

var _ctx: WorldContext = null
var _hovered: Vector2i = WorldView.NO_CELL
var _dirty: bool = true
var _shown: bool = false
var _danger: bool = false
var _pinned: Vector2i = WorldView.NO_CELL
var _tooltip_id: int = 0
var _bars_id: int = 0
var _view_id: int = 0
var _last_hint: Dictionary = {}
# The hovered hostile whose threat zone (3.7) shows after the tooltip delay, when it started, and whether it shows.
var _zone_id: int = 0
var _zone_since: float = 0.0
var _zone_shown: bool = false
# Milestone 20 step 6: the click ripple's node.
var _ripple: ClickRipple = null


## Proposed: Binds the hints and follows the replay, targeting and the Overlay.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx.replay != null:
		if not ctx.replay.busy_changed.is_connected(_on_busy_changed):
			ctx.replay.busy_changed.connect(_on_busy_changed)
		if not ctx.replay.caught_up.is_connected(_on_caught_up):
			ctx.replay.caught_up.connect(_on_caught_up)
	if ctx.targeting != null:
		if not ctx.targeting.targeting_started.is_connected(_on_targeting_started):
			ctx.targeting.targeting_started.connect(_on_targeting_started)
		if not ctx.targeting.targeting_ended.is_connected(_on_targeting_ended):
			ctx.targeting.targeting_ended.connect(_on_targeting_ended)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	_refresh_board()


func _exit_tree() -> void:
	Overlay.block_tooltips(&"replay", false, true)


func _process(_delta: float) -> void:
	if _ctx == null:
		return
	if not _can_show():
		if _shown:
			_hide_hover()
		return
	var cell := _pointer_cell()
	if cell != _hovered or _dirty or not _shown:
		_hovered = cell
		_dirty = false
		refresh()
	_update_zone()


## Proposed: Recomputes everything for the hovered cell.
func refresh() -> void:
	if _ctx == null or not _ctx.is_active():
		return
	_apply(hint_for(_hovered))


## Proposed: The hovered cell, or (-1, -1).
func hovered_cell() -> Vector2i:
	return _hovered


## Proposed: Shows or hides the danger map (kept for the session).
func set_danger_map(on: bool) -> void:
	_danger = on
	_refresh_danger()
	_dirty = true


## Proposed: Whether the danger map shows.
func is_danger_map_on() -> bool:
	return _danger


## Addition: "Travel needs a second click" (6.9): the first click pins the path to [param cell].
func pin_path(cell: Vector2i) -> void:
	_pinned = cell
	_dirty = true


## Addition: the pinned travel cell, or (-1, -1).
func pinned_cell() -> Vector2i:
	return _pinned


## Addition: forgets the pinned path.
func unpin() -> void:
	if _pinned != WorldView.NO_CELL:
		_pinned = WorldView.NO_CELL
		_dirty = true


## Addition: what a left click on [param cell] does at idle, as UI_DESIGN 12.2 shows it: [code]{"sprite": StringName
## (CellOverlays.HOVER_*, &"" for none), "cursor": StringName (Overlay world cursor kind), "chip": String (the hint
## chip, "" for none), "path": Array[Vector2i] (the preview, start excluded), "entity": int (the hovered thing's id)}
## [/code]. Pure: it asks RunQueries only.
func hint_for(cell: Vector2i) -> Dictionary:
	var empty_path: Array[Vector2i] = []
	var result := {"sprite": &"", "cursor": &"arrow", "chip": "", "path": empty_path, "entity": 0}
	if _ctx == null or not _ctx.is_active():
		return result
	var hero := _ctx.player()
	var dfloor := _ctx.run.current_floor
	if cell == WorldView.NO_CELL or dfloor == null or not dfloor.in_bounds(cell) or not dfloor.is_explored(cell):
		return result
	if _ctx.look != null and _ctx.look.is_active():
		result["cursor"] = &"look"
		result["chip"] = HINT_LOOK
		return result
	var queries := _ctx.queries
	var top := queries.entity_at(cell)
	if top != null and top != hero:
		result["entity"] = top.id
	if cell == hero.cell:
		for e: Entity in queries.perceived_at(cell):
			if e.is_pile():
				return _hint(result, CellOverlays.HOVER_INTERACT, &"pickup", HINT_PICK_UP)
		return result
	var adjacent := Dir8.is_adjacent(hero.cell, cell)
	if not dfloor.is_walkable(cell):
		# The hover says what the click does (principle 3): beside the hero a click bumps the wall (a logged refusal),
		# farther away it explains "No known path." (12.2: explored but unreachable).
		if adjacent:
			return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_BLOCKED)
		return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_PATH)
	var corner := adjacent and not dfloor.corner_ok(hero.cell, cell)
	# GDD §4.4, §4.7: any creature is attacked (a non-hostile one is provoked: "ATTACK · PROVOKES").
	if top != null and top.is_combatant() and top.is_alive() and (hero.is_hostile_to(top) or top.can_move):
		var provokes := not hero.is_hostile_to(top)
		if adjacent:
			if corner or queries.bump_hint(cell) != RunQueries.HINT_ATTACK:
				return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_DIAGONAL)
			return _hint(result, CellOverlays.HOVER_ATTACK, &"attack",
					HINT_PROVOKES if provokes else _attack_text(top))
		return _travel_hint(result, cell, true, CellOverlays.HOVER_ATTACK, &"attack",
				HINT_PROVOKES if provokes else "ATTACK")
	# BE phase C3 (GDD §4.7 "Hint chip words"): a POI or a chest says what its bump does: TRADE, TALK, DRINK, COOLING
	# 42, INSPECT, CAMP SUMMARY, OPEN; a landmark is BLOCKED (its line refuses).
	var usable := PlayActs.usable_at(_ctx.run, cell)
	if usable != null:
		var word := PlayActs.hint_word(_ctx.run, usable)
		if word.is_empty():
			return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_BLOCKED)
		result["entity"] = usable.id
		if adjacent:
			if corner:
				return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_DIAGONAL)
			return _hint(result, CellOverlays.HOVER_INTERACT, &"interact", word)
		return _travel_hint(result, cell, true, CellOverlays.HOVER_INTERACT, &"interact", word)
	if top != null and top.is_alive() and top.blocks_movement and not top.is_combatant():
		return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_BLOCKED)
	if top != null and top.is_pile():
		return _travel_hint(result, cell, false, CellOverlays.HOVER_MOVE, &"pickup", "PICK UP")
	if adjacent:
		if corner:
			return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_DIAGONAL)
		if queries.bump_hint(cell) == RunQueries.HINT_MOVE:
			return _hint(result, CellOverlays.HOVER_MOVE, &"move", "")
		return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_BLOCKED)
	var path := _path(cell)
	if path.is_empty():
		return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_PATH)
	result["path"] = path
	return _hint(result, CellOverlays.HOVER_MOVE, &"move", "TRAVEL %d" % path.size())


## Addition: the move highlights of the hero's neighbours (3.7, setting): {cell: &"move" | &"attack" | &"interact"}
## from RunQueries.bump_hint (illegal diagonals get none), plus the hero's own cell when a pile or a feature lies there.
func move_highlights() -> Dictionary:
	var kinds: Dictionary = {}
	if _ctx == null or not _ctx.is_active():
		return kinds
	var hero := _ctx.player()
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		match _ctx.queries.bump_hint(c):
			RunQueries.HINT_ATTACK:
				kinds[c] = CellOverlays.MOVE_KIND_ATTACK
			RunQueries.HINT_INTERACT:
				kinds[c] = CellOverlays.MOVE_KIND_INTERACT
			RunQueries.HINT_MOVE:
				kinds[c] = CellOverlays.MOVE_KIND_MOVE
	for e: Entity in _ctx.queries.perceived_at(hero.cell):
		if e.is_pile() or e.is_feature():
			kinds[hero.cell] = CellOverlays.MOVE_KIND_INTERACT
			break
	return kinds


## Addition: the last hint applied (tests).
func last_hint() -> Dictionary:
	return _last_hint


## Addition: the hovered hostile whose threat zone (3.7) is drawn now, or 0 (tests).
func zone_entity_id() -> int:
	return _zone_id if _zone_shown else 0


## Addition: the canvas rect the hint chip of [param chip_size] can cover while the pointer rests anywhere on
## [param cell_rect]: the chip at the pointer + HintChip.OFFSET, flipped to the left or above near the edges of
## [param bounds] and kept inside them, as HintChip.place_at puts it. The world tooltip of the hovered thing avoids it.
static func chip_region(cell_rect: Rect2, chip_size: Vector2, bounds: Rect2) -> Rect2:
	var xs := _chip_span(cell_rect.position.x, cell_rect.end.x, chip_size.x, HintChip.OFFSET.x, bounds.position.x,
			bounds.end.x)
	var ys := _chip_span(cell_rect.position.y, cell_rect.end.y, chip_size.y, HintChip.OFFSET.y, bounds.position.y,
			bounds.end.y)
	return Rect2(xs.x, ys.x, xs.y - xs.x, ys.y - ys.x)


## Addition (milestone 20 step 6; DECISIONS JU14; UI_DESIGN 32.7): the click ripple on [param cell], a 1-px brass
## ring growing out of it over RIPPLE_SECONDS, danger red when [param rejected] (the click was refused at once). The
## world's left clicks (WorldInput) and the aim's (Targeting) call it after handling the click, so it never delays one.
## Returns the ripple node (null without a world).
func ripple(cell: Vector2i, rejected: bool = false) -> ClickRipple:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or cell == WorldView.NO_CELL:
		return null
	var node := ripples()
	if node == null:
		return null
	node.play(_ctx.world.cell_to_overlay(cell), rejected)
	return node


## Addition (milestone 20 step 6): the ripple node on the world's overlay layer (made on first use; null without a
## world).
func ripples() -> ClickRipple:
	if _ripple != null and is_instance_valid(_ripple):
		return _ripple
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world):
		return null
	var layer := _ctx.world.overlays().get_parent()
	if layer == null:
		return null
	_ripple = ClickRipple.new()
	_ripple.seconds = RIPPLE_SECONDS
	_ripple.radius_from = RIPPLE_FROM
	_ripple.radius_to = RIPPLE_TO
	_ripple.fade_from = RIPPLE_FADE_FROM
	layer.add_child(_ripple)
	return _ripple


## Addition: shows the hints of [param cell] as if the pointer rested there (tests and capture tools, which have no
## real pointer); the next frame's pointer reading replaces them unless processing is off.
func show_at(cell: Vector2i) -> void:
	if _ctx == null or not _ctx.is_active():
		return
	_hovered = cell
	_dirty = false
	refresh()


# --- Internals ------------------------------------------------------------------------------------------------------


# One axis of [method chip_region]: the start and the end the chip (of [param extent], at [param offset] from the
# pointer) reaches for every whole-pixel pointer position from [param from] to [param to], inside [param lo, hi].
static func _chip_span(from: float, to: float, extent: float, offset: float, lo: float, hi: float) -> Vector2:
	var first := INF
	var last := -INF
	for p in range(floori(from), ceili(to) + 1):
		var spot := float(p) + offset
		if spot + extent > hi:
			spot = float(p) - offset - extent
		spot = floorf(clampf(spot, lo, maxf(lo, hi - extent)))
		first = minf(first, spot)
		last = maxf(last, spot + extent)
	return Vector2(first, last)


# BE phase C3 (GDD §4.5): the travel path to [param cell] on the island's AStarGrid2D (Travel.path_to), the same as the
# travel a click starts; RunQueries.travel_path without a Travel node (tests).
func _path(cell: Vector2i) -> Array[Vector2i]:
	if _ctx.travel != null and is_instance_valid(_ctx.travel):
		return _ctx.travel.path_to(cell)
	return _ctx.queries.travel_path(cell)


func _hint(result: Dictionary, sprite: StringName, cursor: StringName, chip: String) -> Dictionary:
	result["sprite"] = sprite
	result["cursor"] = cursor
	result["chip"] = chip
	return result


# A distant target reached by travel: the path (to the step before a blocker) and "WORD · N STEPS", or NO PATH.
func _travel_hint(result: Dictionary, cell: Vector2i, beside: bool, sprite: StringName, cursor: StringName,
		word: String) -> Dictionary:
	var path := _path(cell)
	if path.is_empty():
		return _hint(result, CellOverlays.HOVER_BLOCKED, &"blocked", HINT_NO_PATH)
	if beside and path[path.size() - 1] == cell:
		path.remove_at(path.size() - 1)
	result["path"] = path
	var steps := path.size()
	return _hint(result, sprite, cursor, "%s · %s" % [word, UiFormat.count_noun(steps, "step").to_upper()])


# "ATTACK 12" (the basic attack's predicted damage) or "ATTACK · KILL".
func _attack_text(foe: Entity) -> String:
	var hero := _ctx.player()
	var basic := hero.skills.basic_attack() if hero.skills != null else null
	if basic == null:
		return "ATTACK"
	var predicted := _ctx.queries.predict(basic, foe.id)
	var hp := foe.stats.hp.current if foe.stats != null and foe.stats.hp != null else 0.0
	if predicted.x > 0.0 and predicted.x >= hp:
		return HINT_KILL
	return "ATTACK %s" % UiFormat.amount(predicted.x)


func _apply(hint: Dictionary) -> void:
	_last_hint = hint
	_shown = true
	var overlays := _ctx.world.overlays()
	var sprite: StringName = hint.get("sprite", &"")
	var showing_look := _ctx.look != null and _ctx.look.is_active()
	overlays.set_hover(_hovered if sprite != &"" and not showing_look else CellOverlays.NO_CELL, sprite)
	var path: Array[Vector2i] = []
	var given: Variant = hint.get("path")
	if given is Array:
		path.assign(given)
	var path_cell := _hovered
	if _pinned != WorldView.NO_CELL and _pinned != _hovered:
		path = _path(_pinned)
		path_cell = _pinned
	if path.is_empty() or not bool(Settings.get_value(Settings.PATH_PREVIEW)) or path_cell == WorldView.NO_CELL:
		overlays.clear_path()
	else:
		overlays.set_path(path, _ctx.hero_cell(), _danger_cells() if _danger else {})
	# GDD §15.2 H1: a previewed travel's turns show as the corruption bar's cost ghost.
	if _ctx.hud != null and is_instance_valid(_ctx.hud):
		_ctx.hud.set_turn_ghost(path.size() if path_cell != WorldView.NO_CELL else 0)
	var chip: String = hint.get("chip", "")
	if _hovered == WorldView.NO_CELL:
		Overlay.set_world_cursor(&"arrow")
	else:
		# Milestone 20 step 6 (UI_DESIGN 32.7): an attack the chip calls KILL alternates the sword's bright frame.
		Overlay.set_world_cursor(hint.get("cursor", &"arrow"), chip == HINT_KILL)
	if chip.is_empty() or _hovered == WorldView.NO_CELL or not bool(Settings.get_value(Settings.CURSOR_HINTS)):
		Overlay.hide_hint()
	else:
		Overlay.show_hint(chip, _ctx.map_area_rect())
	_set_entity(int(hint.get("entity", 0)))


# The hovered thing: its world tooltip (5.6.4, 5.6.7), its HP bar and its outline.
func _set_entity(entity_id: int) -> void:
	var e := _ctx.run.registry.get_entity(entity_id) if entity_id != 0 and _ctx.run.registry != null else null
	if entity_id != _tooltip_id:
		if _tooltip_id != 0:
			Overlay.hide_tooltip(_tooltip_id)
		_tooltip_id = 0
		if e != null and not (_ctx.look != null and _ctx.look.is_active()):
			var content := EntityTooltips.build(e, _ctx.run)
			if content == null or content.is_empty():
				content = EntityTooltips.for_cell(e.cell, _ctx.run)
			if content != null and not content.is_empty():
				content.placement = TooltipContent.Placement.WORLD
				_anchor_beside_chip(content, _ctx.world.cell_canvas_rect(e.cell))
				_tooltip_id = entity_id
				Overlay.show_tooltip(entity_id, content)
	var bars_id := entity_id if e != null and e.is_combatant() else 0
	if bars_id != _bars_id:
		_bars_id = bars_id
		_ctx.world.bars().set_hovered(bars_id)
	_set_highlight(entity_id if e != null and e != _ctx.player() else 0)
	var looking := _ctx.look != null and _ctx.look.is_active()
	var hostile := e != null and e != _ctx.player() and e.is_combatant() and _ctx.player().is_hostile_to(e)
	_set_zone(entity_id if hostile and not looking else 0)


# The world tooltip's anchor, bounds and avoided rects (5.3): the hovered cell, the map area, the hero's cell, and the
# hint chip's reach over the cell ([method chip_region]). The chip (pointer + 12 px, on the Cursor layer above the
# tooltips) used to cover the tooltip's second line ("AWARE · 3 CELLS", a pile's first item) when the tooltip stood
# right beside the cell: the side next to the chip is now refused, and the anchor reaches over the chip vertically so
# a tooltip above or below the cell starts beyond the chip (the left and right sides keep the cell's own edges).
func _anchor_beside_chip(content: TooltipContent, cell_rect: Rect2) -> void:
	var area := _ctx.map_area_rect()
	var avoid: Array[Rect2] = [_ctx.world.cell_canvas_rect(_ctx.hero_cell())]
	var anchor := cell_rect
	var chip := Overlay.hint_chip()
	if chip != null and chip.visible:
		var reach := chip_region(cell_rect, chip.get_combined_minimum_size(), area)
		avoid.append(reach)
		var top := minf(cell_rect.position.y, reach.position.y)
		var bottom := maxf(cell_rect.end.y, reach.end.y)
		anchor = Rect2(cell_rect.position.x, top, cell_rect.size.x, bottom - top)
	content.anchor_rect = anchor
	content.bounds_rect = area
	content.avoid_rects = avoid


func _set_highlight(entity_id: int) -> void:
	if entity_id == _view_id:
		return
	if _view_id != 0:
		var old := _ctx.world.view_of(_view_id)
		if old != null and old.highlight() == EntityView.HIGHLIGHT_HOVER:
			old.set_highlight(EntityView.HIGHLIGHT_NONE)
	_view_id = entity_id
	if entity_id != 0:
		var view := _ctx.world.view_of(entity_id)
		if view != null and view.highlight() == EntityView.HIGHLIGHT_NONE:
			view.set_highlight(EntityView.HIGHLIGHT_HOVER)


func _hide_hover() -> void:
	_shown = false
	_last_hint = {}
	if _ctx == null or _ctx.world == null:
		return
	var overlays := _ctx.world.overlays()
	overlays.set_hover(CellOverlays.NO_CELL, &"")
	overlays.clear_path()
	Overlay.hide_hint()
	if _tooltip_id != 0:
		Overlay.hide_tooltip(_tooltip_id)
		_tooltip_id = 0
	if _bars_id != 0:
		_bars_id = 0
		_ctx.world.bars().set_hovered(0)
	_set_highlight(0)
	_set_zone(0)
	if not (_ctx.targeting != null and _ctx.targeting.is_active()):
		Overlay.set_world_cursor(&"arrow")


func _can_show() -> bool:
	if not _ctx.is_active() or _ctx.world == null or not _ctx.world.is_inside_tree():
		return false
	if _ctx.targeting != null and _ctx.targeting.is_active():
		return false
	if _ctx.replay != null and _ctx.replay.is_busy():
		return false
	if _ctx.travel != null and _ctx.travel.is_active():
		return false
	if Overlay.has_modal() or Overlay.is_context_menu_open():
		return false
	return not _ctx.world.get_viewport().gui_is_dragging()


# The map cell under the pointer when the pointer is over the bare map (not a control), else (-1, -1).
func _pointer_cell() -> Vector2i:
	var viewport := _ctx.world.get_viewport()
	if viewport.gui_get_hovered_control() != null:
		return WorldView.NO_CELL
	if not _ctx.map_area_rect().has_point(viewport.get_mouse_position()):
		return WorldView.NO_CELL
	return _ctx.world.mouse_cell()


func _danger_cells() -> Dictionary:
	return _ctx.queries.threat_cells() if _ctx != null and _ctx.queries != null else {}


# The threat layer (3.7): the danger map when it is on (every threat cell, and the damage of stepping to each of the
# hero's neighbours); else the hovered hostile's threat zone once it shows; else nothing. The danger map already fills
# every enemy's zone, so the zone adds nothing while it is on.
func _refresh_danger() -> void:
	if _ctx == null or _ctx.world == null or not _ctx.is_active():
		return
	var overlays := _ctx.world.overlays()
	var idle := not (_ctx.replay != null and _ctx.replay.is_busy()) \
			and not (_ctx.targeting != null and _ctx.targeting.is_active())
	if idle and not _danger and _zone_shown and _zone_id != 0:
		overlays.set_threat(_ctx.queries.threat_cells_of(_zone_id), {})
		return
	if not _danger or not idle:
		overlays.set_threat({}, {})
		return
	var cells := _danger_cells()
	var numbers: Dictionary = {}
	var hero_cell := _ctx.hero_cell()
	for d: Vector2i in Dir8.ALL8:
		var c := hero_cell + d
		# "The damage of stepping there" (3.7): only on a neighbour a step can enter (not a hostile's or a chest's
		# cell, not an illegal diagonal).
		if cells.has(c) and _ctx.queries.bump_hint(c) == RunQueries.HINT_MOVE:
			numbers[c] = cells[c]
	overlays.set_threat(cells, numbers)


# The hovered hostile changed (0: none): its threat zone waits for the tooltip delay again (3.7), at once with no delay.
func _set_zone(entity_id: int) -> void:
	if entity_id == _zone_id:
		return
	var was_shown := _zone_shown
	_zone_id = entity_id
	_zone_since = UiMotion.now()
	_zone_shown = false
	if was_shown:
		_refresh_danger()
	_update_zone()


# Shows the hovered hostile's threat zone once the pointer stayed on it for the tooltip delay (5.2, 3.7).
func _update_zone() -> void:
	if _zone_id == 0 or _zone_shown or _ctx == null:
		return
	var delay := maxf(0.0, float(Settings.get_value(Settings.TOOLTIP_DELAY)))
	if UiMotion.now() - _zone_since < delay:
		return
	_zone_shown = true
	_refresh_danger()


# The parts that depend on the board, not the pointer: the move highlights and the danger map.
func _refresh_board() -> void:
	if _ctx == null or _ctx.world == null or not _ctx.is_active():
		return
	var idle := not (_ctx.replay != null and _ctx.replay.is_busy()) \
			and not (_ctx.targeting != null and _ctx.targeting.is_active())
	if idle and bool(Settings.get_value(Settings.MOVE_HIGHLIGHTS)):
		_ctx.world.overlays().set_move_highlights(move_highlights())
	else:
		_ctx.world.overlays().set_move_highlights({})
	_refresh_danger()


# The signal may arrive out of date: a listener earlier in the emission of busy_changed(false) can submit the next
# round (a mover), which emits busy_changed(true) inside it; the replay's live state decides.
func _on_busy_changed(_busy: bool) -> void:
	var busy := _ctx != null and _ctx.replay != null and _ctx.replay.is_busy()
	Overlay.block_tooltips(&"replay", busy, true)
	if busy:
		_hide_hover()
		unpin()
	_refresh_board()
	_dirty = true


func _on_caught_up() -> void:
	_refresh_board()
	_dirty = true


func _on_targeting_started(_skill: SkillDef, _stack_uid: int) -> void:
	_hide_hover()
	_refresh_board()


func _on_targeting_ended(_confirmed: bool) -> void:
	_refresh_board()
	_dirty = true


func _on_run_ended(_result: RunResult) -> void:
	_hide_hover()
	Overlay.block_tooltips(&"replay", false, true)
	if _ctx != null and _ctx.world != null:
		_ctx.world.overlays().set_move_highlights({})
		_ctx.world.overlays().set_threat({}, {})
