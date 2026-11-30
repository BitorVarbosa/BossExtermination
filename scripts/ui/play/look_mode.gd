class_name LookMode
extends Node
## Look mode (UI_DESIGN 7.12, 6.4, 6.7 state 5): x, Tab or a click on an In-view row puts a look cursor on the map; the
## movement keys move it (Shift or Ctrl: 4 cells), Tab cycles the hostiles in In-view order, the looked-at thing's
## tooltip is anchored beside its cell (its footer names the look keys, [method footer_for]), v inspects and Enter acts
## like a left click. Free; it does not hide windows.
##
## Why a mode of its own: the keyboard player needs a way to read what the mouse player gets by hovering (the enemy and
## feature tooltips of 5.6.4 and 5.6.7), and to reach an Inspect or a travel target without the mouse. The cursor also
## follows the pointer over the map, so both ways of looking agree.

## Proposed: Look mode opened.
signal look_started

## Proposed: The cursor moved to [param cell], looking at [param entity_id] (0 for none).
signal look_moved(cell: Vector2i, entity_id: int)

## Proposed: Look mode closed.
signal look_ended

## Addition: the caption the sidebar shows while looking (7.12).
const CAPTION := "LOOK · TAB NEXT · V DETAILS · ENTER GO · ESC DONE"
## Addition: cells per movement key with Shift or Ctrl.
const FAST_STEP := 4
## Addition: the tooltip owner key of the looked-at thing (a stable key, UI_DESIGN 5.1).
const TOOLTIP_OWNER := "look_mode"
## Addition: how many still frames the looked-at cell must stay in place on the canvas after the camera moved it
## before its tooltip is placed again (7.12).
const SETTLE_FRAMES := 4

var _ctx: DungeonContext = null
var _active: bool = false
var _cell: Vector2i = DungeonView.NO_CELL
var _entity_id: int = 0
var _view_id: int = 0
var _pointer_origin: Vector2 = Vector2(INF, INF)
# The cell rect the tooltip was last placed beside, and the rect seen last frame while the camera moves.
var _anchor_rect: Rect2 = Rect2()
var _moving_rect: Rect2 = Rect2()
var _tooltip_hidden_for_move: bool = false
var _settled_frames: int = 0
# The cell pick's callback (begin_pick); empty for ordinary look mode.
var _pick: Callable = Callable()


## Proposed: Binds look mode and registers at the router's look priority.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"look", InputRouter.PRIORITY_LOOK, handle_input)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if ctx.replay != null and not ctx.replay.batch_finished.is_connected(_on_batch_finished):
		ctx.replay.batch_finished.connect(_on_batch_finished)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)


# The tooltip stays beside its cell (7.12, 5.2 "anchored to the entity's view"): when the camera moves the cell (a
# window docks, the free rect changes), the tooltip hides while the cell moves and is placed again once it settles,
# so it never floats over the windows or the hero.
func _process(_delta: float) -> void:
	if not _active or _ctx == null or _ctx.world == null or _cell == DungeonView.NO_CELL or Overlay.has_modal():
		return
	var rect := _ctx.world.cell_canvas_rect(_cell)
	if rect == _anchor_rect:
		return
	if rect != _moving_rect:
		_moving_rect = rect
		_settled_frames = 0
		if not _tooltip_hidden_for_move:
			_tooltip_hidden_for_move = true
			Overlay.hide_tooltip(TOOLTIP_OWNER)
		return
	# The rect is pixel-rounded, so an easing camera can rest on a pixel for a frame or two: wait a few still frames.
	_settled_frames += 1
	if _settled_frames >= SETTLE_FRAMES:
		_show_tooltip()


## Proposed: Starts on [param entity_id]'s cell, else [param cell], else the hero.
func begin(cell: Vector2i = Vector2i(-1, -1), entity_id: int = 0) -> void:
	if _ctx == null or not _ctx.is_active():
		return
	if _ctx.targeting != null and _ctx.targeting.is_active():
		return
	var start := _ctx.hero_cell()
	var target := _entity(entity_id)
	if target != null and _floor().is_visible(target.cell):
		start = target.cell
	elif _floor() != null and _floor().in_bounds(cell):
		start = cell
	# The direction prompt of an ambiguous e reads the same keys: look mode ends it, so the two never coexist (6.7).
	if _ctx.world_input != null and _ctx.world_input.is_prompting_direction():
		_ctx.world_input.cancel_direction_prompt()
	var was_active := _active
	_active = true
	_pointer_origin = get_viewport().get_mouse_position() if is_inside_tree() else Vector2(INF, INF)
	# Look mode takes the movement keys, so a focused window gives the keyboard back (6.1): the screen never shows a
	# window's focus while its arrow keys move the look cursor.
	if _ctx.router != null and _ctx.router.keyboard_owner() != null:
		_ctx.router.set_keyboard_owner(null)
	if not was_active:
		Overlay.hide_hint()
		look_started.emit()
	_move_to(start, true)


## Addition (UI_DESIGN 13.18, phase 3): starts look mode as a cell pick (the orders menu's Go to…): Enter or a left
## click calls [param on_pick] with the cursor's cell; it returns "" (the pick is done and look mode ends) or a refusal,
## which is shown while the pick goes on. Esc, x or a right click cancels without calling it.
func begin_pick(on_pick: Callable) -> void:
	begin()
	if _active:
		_pick = on_pick


## Addition: whether look mode is a cell pick.
func is_picking() -> bool:
	return _active and _pick.is_valid()


## Proposed: Leaves look mode (Esc, x).
func end_look() -> void:
	if not _active:
		return
	_pick = Callable()
	_active = false
	Overlay.hide_tooltip(TOOLTIP_OWNER)
	_set_view_highlight(0)
	if _ctx != null and _ctx.world != null:
		_ctx.world.overlays().set_look(DungeonView.NO_CELL)
	_cell = DungeonView.NO_CELL
	_entity_id = 0
	look_ended.emit()


## Proposed: Whether look mode owns its keys.
func is_active() -> bool:
	return _active


## Proposed: The looked-at cell.
func cursor_cell() -> Vector2i:
	return _cell


## Proposed: The looked-at entity (0 for none).
func looked_entity_id() -> int:
	return _entity_id


## Proposed: Moves the cursor [param cells] cells, staying on the floor.
func move_cursor(direction: Vector2i, cells: int = 1) -> void:
	if not _active or direction == Vector2i.ZERO:
		return
	_take_from_pointer()
	var dfloor := _floor()
	if dfloor == null:
		return
	var c := _cell
	for _i in maxi(cells, 1):
		var next := c + direction
		if not dfloor.in_bounds(next):
			break
		c = next
	_move_to(c)


## Proposed: The next (or previous) hostile in In-view order.
func cycle(backwards: bool = false) -> void:
	if not _active or _ctx == null:
		return
	_take_from_pointer()
	var order := hostile_order(_ctx.run)
	if order.is_empty():
		return
	var index := -1
	for i in order.size():
		if order[i].id == _entity_id:
			index = i
			break
	if index < 0:
		index = order.size() - 1 if backwards else 0
	else:
		index = (index - 1 + order.size()) % order.size() if backwards else (index + 1) % order.size()
	_move_to(order[index].cell)


## Proposed: 6.7 state 5: the movement keys move the cursor (Shift or Ctrl: 4 cells), Tab and Shift+Tab cycle the
## hostiles, v inspects, Enter acts like a left click, Esc or x leave; the pointer moves the cursor over the map, a
## left click acts on the clicked cell and a right click opens its menu.
func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if event is InputEventMouseMotion:
		# The pointer takes the cursor only after a 4-px move, so a resting hand never undoes a key (as targeting, 7.2).
		var pos := (event as InputEventMouseMotion).position
		if _pointer_origin.x == INF:
			_pointer_origin = pos
		if pos.distance_to(_pointer_origin) < Targeting.MOUSE_HANDOFF_PX:
			return false
		_pointer_origin = Vector2(-INF, -INF)
		var hovered := _ctx.world.mouse_cell() if _ctx.world != null else DungeonView.NO_CELL
		if hovered != DungeonView.NO_CELL and hovered != _cell:
			_move_to(hovered)
		return false
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return false
		var clicked := _ctx.world.mouse_cell() if _ctx.world != null else DungeonView.NO_CELL
		if _pick.is_valid():
			if button.button_index == MOUSE_BUTTON_RIGHT:
				end_look()
			elif button.button_index == MOUSE_BUTTON_LEFT and clicked != DungeonView.NO_CELL:
				_move_to(clicked)
				_confirm_pick()
			return true
		if clicked == DungeonView.NO_CELL:
			return true
		if button.button_index == MOUSE_BUTTON_RIGHT:
			_move_to(clicked)
			if _ctx.world_input != null:
				_ctx.world_input.open_cell_menu(clicked, button.position)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			end_look()
			if _ctx.world_input != null:
				_ctx.world_input.act_on_cell(clicked, button.shift_pressed)
		return true
	var dir := InputRouter.direction_of(event)
	if dir != Vector2i.ZERO:
		var key := event as InputEventKey
		var fast := key != null and (key.shift_pressed or key.ctrl_pressed)
		move_cursor(dir, FAST_STEP if fast else 1)
		return true
	if InputRouter.matches(event, &"cancel") or InputRouter.matches(event, &"look"):
		end_look()
	elif InputRouter.matches(event, &"cycle_target"):
		cycle(false)
	elif InputRouter.matches(event, &"cycle_target_back"):
		cycle(true)
	elif InputRouter.matches(event, &"inspect"):
		_inspect()
	elif InputRouter.matches(event, &"confirm") and _pick.is_valid():
		_confirm_pick()
	elif InputRouter.matches(event, &"confirm"):
		var cell := _cell
		end_look()
		if _ctx.world_input != null:
			_ctx.world_input.act_on_cell(cell, false)
	return true


## Addition: the footer of the looked-at [param entity]'s tooltip (7.12), from the live keys: what Enter does there (it
## acts like a left click: "ENTER: TRAVEL AND ATTACK", "ENTER: ATTACK (1 TURN)", "ENTER: GO THERE AND PICK UP",
## "ENTER: PICK UP (1 TURN)") and, for an enemy, "V: DETAILS" (Inspect); "" for anything whose tooltip has no footer.
static func footer_for(entity: Entity, run: RunSession) -> String:
	if entity == null:
		return ""
	var hero: Entity = run.player if run != null else null
	var enter := DungeonWindow.key_text(&"confirm", "ENTER")
	if entity != hero and entity.is_combatant() and entity.brain != null:
		var adjacent := hero != null and Dir8.chebyshev(hero.cell, entity.cell) <= 1
		var verb := "ATTACK (1 TURN)" if adjacent else "TRAVEL AND ATTACK"
		return ItemTooltips.footer_lines(PackedStringArray(["%s: %s" % [enter, verb],
				"%s: DETAILS" % DungeonWindow.key_text(&"inspect", "V")]))
	if entity.is_pile():
		var standing := hero != null and hero.cell == entity.cell
		return "%s: %s" % [enter, "PICK UP (1 TURN)" if standing else "GO THERE AND PICK UP"]
	return ""


## Addition: the visible living hostiles in In-view order (UI_DESIGN 3.6: nearest first by Chebyshev distance, then
## lower HP, then spawn order): the In-view list's own order when it gives one (M13), else the same rule here.
static func hostile_order(run: RunSession) -> Array[Entity]:
	var listed := InViewList.hostiles_in_order(run)
	if not listed.is_empty():
		return listed
	return sort_in_view(run, visible_hostiles(run))


## Addition: the living hostile combatants on visible cells of the current floor, in registration order.
static func visible_hostiles(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.player == null or run.registry == null or run.current_floor == null:
		return out
	var hero := run.player
	var dfloor := run.current_floor
	for e: Entity in run.registry.live():
		if e == hero or not e.is_combatant() or not hero.is_hostile_to(e):
			continue
		if dfloor.occupancy.has(e) and dfloor.is_visible(e.cell) and not e.lurking:
			out.append(e)
	return out


## Addition: [param entities] sorted by the In-view rule (Chebyshev distance to the hero, then lower HP, then spawn
## order); a copy.
static func sort_in_view(run: RunSession, entities: Array[Entity]) -> Array[Entity]:
	var out: Array[Entity] = entities.duplicate()
	if run == null or run.player == null:
		return out
	var origin := run.player.cell
	out.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Dir8.chebyshev(origin, a.cell)
		var db := Dir8.chebyshev(origin, b.cell)
		if da != db:
			return da < db
		var ha := a.stats.hp.current if a.stats != null and a.stats.hp != null else 0.0
		var hb := b.stats.hp.current if b.stats != null and b.stats.hp != null else 0.0
		if ha != hb:
			return ha < hb
		return a.spawn_seq < b.spawn_seq
	)
	return out


# --- Internals ------------------------------------------------------------------------------------------------------


# The keys take the cursor back from the pointer until it moves 4 px again.
# The cell pick's confirm: the callback orders, and an accepted pick ends look mode; a refusal is shown and the pick
# goes on.
func _confirm_pick() -> void:
	var on_pick := _pick
	var reason := str(on_pick.call(_cell))
	if reason.is_empty():
		end_look()
	elif _ctx != null:
		_ctx.reject(reason)


func _take_from_pointer() -> void:
	_pointer_origin = get_viewport().get_mouse_position() if is_inside_tree() else Vector2(INF, INF)


func _floor() -> DungeonFloor:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _entity(entity_id: int) -> Entity:
	if entity_id == 0 or _ctx == null or _ctx.run == null or _ctx.run.registry == null:
		return null
	return _ctx.run.registry.get_entity(entity_id)


func _move_to(cell: Vector2i, force_signal: bool = false) -> void:
	var dfloor := _floor()
	if dfloor == null:
		return
	var changed := cell != _cell
	_cell = cell
	var top := _ctx.queries.entity_at(cell) if _ctx.queries != null else null
	_entity_id = top.id if top != null else 0
	_ctx.world.overlays().set_look(cell)
	_set_view_highlight(_entity_id if top != null and top != _ctx.player() else 0)
	_show_tooltip()
	if _ctx.hud != null and _ctx.hud.in_view() != null:
		_ctx.hud.in_view().set_highlighted(_entity_id)
	if changed or force_signal:
		look_moved.emit(_cell, _entity_id)


func _show_tooltip() -> void:
	Overlay.hide_tooltip(TOOLTIP_OWNER)
	var rect := _ctx.world.cell_canvas_rect(_cell) if _ctx.world != null else Rect2()
	_anchor_rect = rect
	_moving_rect = rect
	_tooltip_hidden_for_move = false
	if not _floor().is_explored(_cell):
		return
	var top := _entity(_entity_id)
	var content: TooltipContent = null
	if top != null:
		content = EntityTooltips.build(top, _ctx.run)
	if content == null or content.is_empty():
		content = EntityTooltips.for_cell(_cell, _ctx.run)
	if content == null or content.is_empty():
		return
	# The keys drive look mode: the footer says what Enter and v do here, never the world hover's mouse footer.
	var look_footer := footer_for(top, _ctx.run)
	if not look_footer.is_empty() and not content.footer.is_empty():
		content.with_footer(look_footer)
	content.placement = TooltipContent.Placement.WORLD
	content.anchor_rect = rect
	content.bounds_rect = _ctx.map_area_rect()
	content.avoid_rects = [_ctx.world.cell_canvas_rect(_ctx.hero_cell())]
	Overlay.show_tooltip(TOOLTIP_OWNER, content, true)


func _set_view_highlight(entity_id: int) -> void:
	if _ctx == null or _ctx.world == null:
		return
	if _view_id != 0 and _view_id != entity_id:
		var old := _ctx.world.view_of(_view_id)
		if old != null:
			old.set_highlight(EntityView.HIGHLIGHT_NONE)
	_view_id = entity_id
	if entity_id != 0:
		var view := _ctx.world.view_of(entity_id)
		if view != null:
			view.set_highlight(EntityView.HIGHLIGHT_HOVER)


# v in look mode: Inspect the looked-at entity (4.13); look mode keeps the keys and Inspect follows the cursor.
func _inspect() -> void:
	if _entity_id == 0 or _ctx.windows == null:
		return
	_ctx.windows.open_inspect(_entity_id, false)


# The looked-at thing may have moved or died during a replay: its tooltip and highlight follow the cell.
func _on_batch_finished() -> void:
	if _active:
		_move_to(_cell)


# A modal hides the looked-at thing's tooltip; when the last modal closes (Help, the escape menu) it comes back beside
# its cell (7.12).
func _on_modal_changed(top: Control) -> void:
	if not _active:
		return
	if top != null:
		Overlay.hide_tooltip(TOOLTIP_OWNER)
	elif _cell != DungeonView.NO_CELL:
		_show_tooltip()


func _on_run_ended(_result: RunResult) -> void:
	end_look()
