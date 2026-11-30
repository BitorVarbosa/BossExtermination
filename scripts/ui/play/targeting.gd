class_name Targeting
extends Node
## Targeting mode (DECISIONS U5, G18, G11; UI_DESIGN 3.9, 7.1-7.11): it opens only after the core's pre-check, hides the
## windows and the tooltips, places the initial aim (never a self-centred one), lets the mouse and the keys aim, cycle
## and step back, draws the range, area, line of fire, brackets and predicted labels through CellOverlays from core
## queries, publishes a TargetPreview for the HUD, and confirms one CastPlan through PlayerInput. Every rule is the
## core's; the UI computes no gameplay math.
##
## Why it works this way (Unity's spell use was the user's named problem, port spec ui_play #38-#59): the aim is
## validated by the same RunQueries.validate_plan that the action runs, so the picture never promises a cast the core
## refuses; the keyboard can do everything the mouse can (Tab cycles valid targets in In-view order, the keys move the
## aim inside the range, Enter or the same digit casts); the mouse is never clamped (an out-of-range click explains
## itself instead of firing at an edge cell); the wheel is the mouse's Tab and a click right after it the mouse's
## Enter, so a target the canvas does not show (beside a docked window, 3.9) is still cast at without the keys; and
## windows come back exactly as they were after the cast.

## Proposed: Targeting opened for [param skill] (cast from the item [param stack_uid] when not 0).
signal targeting_started(skill: SkillDef, stack_uid: int)

## Proposed: The aim, the step or the board changed.
signal preview_changed(preview: TargetPreview)

## Proposed: Targeting closed: a confirmed cast or a cancel.
signal targeting_ended(confirmed: bool)

## Addition: a confirm was refused at no cost ([param reason]): the cast panel's line 3 flashes danger (7.7).
signal confirm_refused(reason: String)

## Addition: the hover preview's opacity (7.11).
const HOVER_OPACITY := 0.6
## Addition: how far the pointer must move over the map before it takes the aim from the keys (7.2).
const MOUSE_HANDOFF_PX := 4.0
## Addition: cells per aim key with Shift or Ctrl (7.6).
const FAST_STEP := 4

var _ctx: WorldContext = null
var _active: bool = false
var _skill: SkillDef = null
var _stack_uid: int = 0
var _item: ItemDef = null
var _source: Control = null
var _step: int = 0
var _selections: Array[TargetSelection] = []
var _aim: Vector2i = WorldView.NO_CELL
var _has_aim: bool = false
var _mouse_aim: bool = false
var _mouse_origin: Vector2 = Vector2(INF, INF)
# The wheel chose the aim and the pointer has not moved since: a left click on the map confirms it (the mouse's Tab
# and Enter), so a mouse-only player can cast at a target the canvas does not show (U1, 3.9).
var _wheel_armed: bool = false
var _info: TargetingInfo = null
var _preview: TargetPreview = null
var _last_target_id: int = 0
var _restore_pending: bool = false
var _hover_skill: SkillDef = null
var _aimed_view_id: int = 0
# The TargetingInfo whose range is drawn (the range changes with the step, not with the aim: 7.3, N4).
var _drawn_info: TargetingInfo = null


## Proposed: Binds targeting and registers at the router's targeting priority.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"targeting", InputRouter.PRIORITY_TARGETING, handle_input)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if ctx.replay != null and not ctx.replay.busy_changed.is_connected(_on_busy_changed):
		ctx.replay.busy_changed.connect(_on_busy_changed)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)
	if _active:
		Overlay.block_tooltips(&"targeting", false)
		Overlay.block_drags(&"targeting", false)


## Proposed: Opens targeting for an aimed skill whose pre-check passed (PlayerInput.request_skill calls it; other
## modules call request_skill). While aiming it switches to [param skill], keeping the aim when it is valid for the new
## step (7.1 step 5); [param aim_at_id] aims at that entity when it is a valid target.
func begin_skill(skill: SkillDef, source: Control = null, aim_at_id: int = 0) -> void:
	_begin(skill, 0, null, source, aim_at_id)


## Proposed: Opens targeting for the scroll or wand [param stack_uid] casting [param skill] (PlayerInput.request_item
## calls it).
func begin_item(stack_uid: int, skill: SkillDef, source: Control = null) -> void:
	var item_def: ItemDef = null
	var hero := _ctx.player() if _ctx != null else null
	if hero != null and hero.inventory != null:
		var stack := hero.inventory.stack_at(hero.inventory.find_uid(stack_uid))
		if stack != null:
			item_def = stack.def
	_begin(skill, stack_uid, item_def, source, 0)


## Proposed: Whether targeting owns the input.
func is_active() -> bool:
	return _active


## Proposed: The current preview (null when inactive).
func preview() -> TargetPreview:
	return _preview if _active else null


## Proposed: Aims at [param cell] (the mouse never clamps; the keys stay in range, 7.6).
func set_aim(cell: Vector2i, from_mouse: bool = false) -> void:
	if not _active:
		return
	var dfloor := _floor()
	if dfloor == null or not dfloor.in_bounds(cell):
		return
	_aim = cell
	_has_aim = true
	_mouse_aim = from_mouse
	_wheel_armed = false
	if not from_mouse:
		_mouse_origin = _pointer()
	_refresh()


## Proposed: Moves the aim [param cells] cells (1, or 4 with Shift or Ctrl). The keyboard aim stays inside the range
## (the Chebyshev square the validator measures): at its edge it stops and the range edge flashes (7.6). Without an aim
## the first key puts it on the hero's neighbour in that direction (7.2 step 4).
func move_aim(direction: Vector2i, cells: int = 1) -> void:
	if not _active or direction == Vector2i.ZERO:
		return
	var dfloor := _floor()
	var hero := _ctx.player()
	if dfloor == null or hero == null:
		return
	_mouse_aim = false
	_wheel_armed = false
	_mouse_origin = _pointer()
	if not _has_aim:
		var first := hero.cell + direction
		if dfloor.in_bounds(first):
			set_aim(first, false)
			Audio.play(&"target_move")
		return
	var reach := _reach()
	var c := _aim
	var stopped := false
	for _i in maxi(cells, 1):
		var next := c + direction
		if not dfloor.in_bounds(next) or Dir8.chebyshev(hero.cell, next) > reach:
			stopped = true
			break
		c = next
	if stopped:
		_ctx.world.overlays().flash_range_edge()
	if c != _aim:
		set_aim(c, false)
		Audio.play(&"target_move")


## Proposed: Tab / Shift+Tab or the wheel: the next valid hostile in In-view order (for blasts the aim jumps to the
## hostile's cell); with none, "No valid targets in range." flashes on line 3.
func cycle_target(backwards: bool = false) -> void:
	_cycle(backwards)


## Addition: whether a left click on the map now confirms the aim the wheel chose (the pointer has not moved
## [constant MOUSE_HANDOFF_PX] since), instead of aiming at the clicked cell.
func is_wheel_armed() -> bool:
	return _active and _wheel_armed and _has_aim and not _mouse_aim


# Tab or the wheel: true when the aim moved to a hostile, false after the "No valid targets" flash.
func _cycle(backwards: bool) -> bool:
	if not _active:
		return false
	var order := _ordered_targets()
	if order.is_empty():
		_flash_notice(TargetPreview.NO_VALID_TARGETS_TEXT)
		return false
	# The current hostile is the one on the aim: by its cell for a blast (its selection names no entity), by the
	# aimed id for a single-target step.
	var area := _is_area_step()
	var current := _preview.aimed_id if _preview != null else 0
	var index := -1
	for i in order.size():
		if _has_aim and order[i].cell == _aim and (area or order[i].id == current):
			index = i
			break
	if index < 0:
		index = order.size() - 1 if backwards else 0
	else:
		index = (index - 1 + order.size()) % order.size() if backwards else (index + 1) % order.size()
	set_aim(order[index].cell, false)
	Audio.play(&"target_move")
	return true


## Proposed: Confirms the step (the last step submits the CastPlan; an invalid aim is refused at no cost). Without an
## aim it only flashes the cast panel's line 3; during a replay it does nothing (targeting confirms only at idle).
func confirm() -> void:
	if not _active:
		return
	if _ctx.replay != null and _ctx.replay.is_busy():
		return
	if not _has_aim:
		_flash_notice(TargetPreview.NO_TARGET_TEXT)
		return
	var selection := _selection_for(_aim)
	if _step < _step_count() - 1:
		var step_reason := CastValidator.check_step(_ctx.run, _ctx.player(), _skill, _step, selection)
		if not step_reason.is_empty():
			_refuse(step_reason)
			return
		_selections.append(selection)
		_step += 1
		_load_step()
		_has_aim = false
		_wheel_armed = false
		_initial_aim(0)
		_refresh()
		return
	var plan := _plan_with(selection)
	var reason := _ctx.queries.validate_plan(plan, _stack_uid != 0)
	if not reason.is_empty():
		_refuse(reason)
		return
	if not selection.entity_ids.is_empty():
		_last_target_id = selection.entity_ids[0]
	elif _preview != null and not _preview.hits.is_empty():
		_last_target_id = int(_preview.hits[0].get("id", 0))
	var action: Action = null
	if _stack_uid != 0:
		action = UseItemAction.new(_stack_uid, plan)
	else:
		action = UseSkillAction.new(_skill, plan)
	var source := _source
	_close(true)
	Audio.play(&"target_confirm")
	_ctx.input.request_action(action, source)
	if _ctx.replay != null and _ctx.replay.is_busy():
		_restore_pending = true
	else:
		_restore_windows()


## Proposed: Backspace: back to the previous step (7.8); its selection becomes the aim.
func step_back() -> void:
	if not _active or _step <= 0 or _selections.is_empty():
		return
	var previous: TargetSelection = _selections.pop_back()
	_step -= 1
	_load_step()
	_aim = previous.aim
	_has_aim = true
	_wheel_armed = false
	_refresh()


## Proposed: Esc or a right click: free; the windows come back at once.
func cancel() -> void:
	if not _active:
		return
	_close(false)
	_restore_windows(false)
	Audio.play(&"ui_cancel")


## Proposed: 6.7 state 4: aim keys, Tab, confirm keys, digits (switch or quick cast), Backspace; wait keys consumed with
## no effect. The pointer over the map aims (after a 4-px move), a left click aims and confirms, the wheel cycles and a
## right click anywhere cancels. Right after the wheel cycled, before the pointer moves 4 px, a left click on the map
## confirms the wheel's aim (which may lie off the canvas) instead of aiming at the clicked cell; the hint chip shows
## that cast's outcome meanwhile.
func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if event is InputEventMouseMotion:
		_on_pointer_moved((event as InputEventMouseMotion).position)
		return false
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return false
		match button.button_index:
			MOUSE_BUTTON_RIGHT:
				cancel()
			MOUSE_BUTTON_LEFT:
				if is_wheel_armed():
					confirm()
				else:
					var cell := _ctx.world.mouse_cell()
					if cell != WorldView.NO_CELL:
						set_aim(cell, true)
						# Milestone 20 step 6 (UI_DESIGN 32.7): the click's ripple, red when the cast was refused.
						var refusals := _ctx.reject_count
						confirm()
						if _ctx.hints != null:
							_ctx.hints.ripple(cell, _ctx.reject_count != refusals)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if _cycle(button.button_index == MOUSE_BUTTON_WHEEL_UP):
					_wheel_armed = true
					_update_pointer_hint()
		return true
	if not (event is InputEventKey) or not event.is_pressed():
		return false
	var dir := InputRouter.direction_of(event)
	if dir != Vector2i.ZERO:
		var key := event as InputEventKey
		move_aim(dir, FAST_STEP if key.shift_pressed or key.ctrl_pressed else 1)
		return true
	if event.is_echo():
		return true
	if InputRouter.matches(event, &"cancel"):
		cancel()
	elif InputRouter.matches(event, &"confirm"):
		confirm()
	elif InputRouter.matches(event, &"cycle_target"):
		cycle_target(false)
	elif InputRouter.matches(event, &"cycle_target_back"):
		cycle_target(true)
	elif InputRouter.matches(event, &"step_back"):
		step_back()
	else:
		for i in HotbarModel.SLOT_COUNT:
			if InputRouter.matches(event, StringName("hotbar_%d" % (i + 1))):
				if _ctx.world_input != null:
					_ctx.world_input.activate_hotbar(i)
				break
	return true


## Proposed: 7.11: the range tint and predicted labels at 60 % while a ready aimed skill's slot or Skills row is hovered
## at idle (no brackets, cursor or targeting).
func show_hover_preview(skill: SkillDef) -> void:
	if _active or skill == null or _ctx == null or not _ctx.is_active() or not skill.needs_aim():
		return
	if _ctx.replay != null and _ctx.replay.is_busy():
		return
	if not _ctx.queries.skill_ready(skill).is_empty():
		clear_hover_preview()
		return
	_hover_skill = skill
	var info := _ctx.queries.targeting(skill, 0, false)
	var overlays := _ctx.world.overlays()
	overlays.set_range(info.visible_cells, _out_of_sight(info), HOVER_OPACITY)
	var labels: Array[Dictionary] = []
	for id: int in info.valid_target_ids:
		var e := _entity(id)
		if e == null or not e.is_combatant():
			continue
		var hit := _hit_entry(skill, e)
		var label := _label_for(hit, e.cell)
		if not label.is_empty():
			labels.append(label)
	# The whole label at 60 %: number, outline, chip and box (CellOverlays.set_labels' opacity; scaling the colour's
	# alpha too would give 36 %).
	overlays.set_labels(labels, HOVER_OPACITY)


## Proposed: Removes the hover preview.
func clear_hover_preview() -> void:
	if _hover_skill == null:
		return
	_hover_skill = null
	if _active or _ctx == null or _ctx.world == null:
		return
	var overlays := _ctx.world.overlays()
	overlays.set_range([], [], 1.0)
	overlays.set_labels([])


## Proposed: The skill being aimed, or null.
func current_skill() -> SkillDef:
	return _skill if _active else null


## Proposed: The item being cast (0 for a skill).
func current_stack_uid() -> int:
	return _stack_uid if _active else 0


## Addition: whether the hover preview of 7.11 shows.
func is_hover_previewing() -> bool:
	return _hover_skill != null


## Addition: whether the pointer owns the aim (it moved 4 px over the map since the keys last aimed).
func is_mouse_aiming() -> bool:
	return _active and _mouse_aim


## Addition: the entity the next cast's initial aim prefers (7.2 step 1).
func last_target_id() -> int:
	return _last_target_id


## Addition: the cells and entities [param skill]'s step [param step_index] would affect aimed at [param cell], as
## the plan Targeting would submit: an entity step of one cell picks the valid target standing there (CastPlan.at_entity
## semantics), a blast names only the cell. Tests compare it with RunQueries.validate_plan (Appendix B 6).
func selection_for(cell: Vector2i) -> TargetSelection:
	return _selection_for(cell)


# --- Opening and closing --------------------------------------------------------------------------------------------


func _begin(skill: SkillDef, stack_uid: int, item_def: ItemDef, source: Control, aim_at_id: int) -> void:
	if skill == null or _ctx == null or not _ctx.is_active():
		return
	var switching := _active
	var kept_aim := _aim
	var had_aim := _has_aim
	var kept_mouse := _mouse_aim
	_wheel_armed = false
	clear_hover_preview()
	_skill = skill
	_stack_uid = stack_uid
	_item = item_def
	_source = source
	_step = 0
	_selections.clear()
	if not switching:
		_open()
	_load_step()
	_has_aim = false
	var target := _entity(aim_at_id)
	if target != null and _info.valid_target_ids.has(aim_at_id):
		_aim = target.cell
		_has_aim = true
	elif switching and had_aim and _aim_acceptable(kept_aim):
		_aim = kept_aim
		_has_aim = true
		_mouse_aim = kept_mouse
	else:
		_initial_aim(_last_target_id)
	_refresh()
	targeting_started.emit(skill, stack_uid)


func _open() -> void:
	_active = true
	_restore_pending = false
	_mouse_aim = false
	_mouse_origin = _pointer()
	if _ctx.travel != null and _ctx.travel.is_active():
		_ctx.travel.stop()
	if _ctx.look != null and _ctx.look.is_active():
		_ctx.look.end_look()
	if _ctx.world_input != null and _ctx.world_input.is_prompting_direction():
		_ctx.world_input.cancel_direction_prompt()
	Overlay.close_context_menu()
	Overlay.hide_all_tooltips()
	Overlay.hide_hint()
	Overlay.block_tooltips(&"targeting", true)
	Overlay.block_drags(&"targeting", true)
	if _ctx.windows != null:
		_ctx.windows.hide_for_targeting()
	# 6.1: the keyboard returns to the world when targeting starts; WindowManager saved the owner and gives it back
	# with the windows (7.10). A hidden window keeping it would take borrowed keys during the cast's replay.
	if _ctx.router != null:
		_ctx.router.set_keyboard_owner(null)
	var forced := PackedInt32Array()
	for e: Entity in LookMode.visible_hostiles(_ctx.run):
		forced.append(e.id)
	_ctx.world.bars().set_forced(forced)


func _close(confirmed: bool) -> void:
	_drawn_info = null
	_active = false
	_wheel_armed = false
	var overlays := _ctx.world.overlays() if _ctx.world != null else null
	if overlays != null:
		overlays.clear_targeting()
	if _ctx.world != null:
		_ctx.world.bars().set_forced(PackedInt32Array())
		_ctx.world.bars().set_loss_preview({})
	_highlight(0)
	Overlay.block_tooltips(&"targeting", false)
	Overlay.block_drags(&"targeting", false)
	Overlay.hide_hint()
	Overlay.set_world_cursor(&"arrow")
	_preview = null
	_info = null
	targeting_ended.emit(confirmed)


# Brings the hidden windows back: with the 0.06 s fade after a cast's replay, at once after a cancel (7.10). The
# fade argument is passed only when WindowManager takes it (M14's additive parameter).
func _restore_windows(fade: bool = true) -> void:
	_restore_pending = false
	if _ctx != null and _ctx.windows != null:
		if _ctx.windows.get_method_argument_count(&"restore_after_targeting") >= 1:
			_ctx.windows.call(&"restore_after_targeting", fade)
		else:
			_ctx.windows.restore_after_targeting()


# --- The aim --------------------------------------------------------------------------------------------------------


func _load_step() -> void:
	_info = _ctx.queries.targeting(_skill, _step, _stack_uid != 0)


func _step_count() -> int:
	return maxi(_skill.all_steps().size(), 1) if _skill != null else 1


func _target_step() -> TargetStep:
	return TargetResolver.step_of(_skill, _step)


func _reach() -> int:
	var target_step := _target_step()
	return maxi(target_step.max_range, 0) if target_step != null else 0


# An area step affects more than one cell (G18: it may be aimed at any visible cell in range); CELL and DIRECTION
# steps aim at cells too.
func _is_area_step() -> bool:
	var target_step := _target_step()
	if target_step == null:
		return false
	if target_step.mode == Enums.TargetMode.CELL or target_step.mode == Enums.TargetMode.DIRECTION:
		return true
	# DECISIONS CU34: a line or a cone is an area whatever its aim (aimed at the hero it holds no cell).
	if target_step.aoe != null and not target_step.aoe.shape_line().is_empty():
		return true
	var hero := _ctx.player()
	return hero != null and _ctx.queries.aoe_cells(_skill, _step, hero.cell).size() > 1


# 7.2: the previous cast's target when it is still valid, else the nearest valid target (In-view order) for a
# single-target step, else the blast cell that holds the most visible hostiles (ties: a cell holding a hostile, the
# first in In-view order; then nearest, then reading order), else no aim. Every candidate must be an aim the step
# accepts (wave 5): a later step of a multi-step skill never opens on the entity an earlier step chose ("Needs two
# different targets."), it skips to the next valid one.
func _initial_aim(preferred_id: int) -> void:
	_has_aim = false
	if _info == null:
		return
	var preferred := _entity(preferred_id)
	if preferred != null and _info.valid_target_ids.has(preferred_id) and _accepts_aim(preferred.cell):
		_aim = preferred.cell
		_has_aim = true
		return
	if not _is_area_step():
		for e: Entity in _ordered_targets():
			if _accepts_aim(e.cell):
				_aim = e.cell
				_has_aim = true
				return
		return
	var best := _best_blast_cell()
	if best != WorldView.NO_CELL:
		_aim = best
		_has_aim = true


# The blast cell of 7.2 rule 3: the most visible hostiles in its area; among equals a cell that holds a hostile comes
# first (the first hostile in In-view order, so the aim marks what the spell is aimed at and Tab goes on to the next
# one), then the nearest to the hero, then reading order (y, x). Only cells the step accepts.
func _best_blast_cell() -> Vector2i:
	var hostiles := LookMode.visible_hostiles(_ctx.run)
	if hostiles.is_empty():
		return WorldView.NO_CELL
	var hero := _ctx.player()
	var hostile_cells: Dictionary = {}
	# cell -> its first hostile's place in the In-view order (lower first).
	var hostile_rank: Dictionary = {}
	var ordered := LookMode.sort_in_view(_ctx.run, hostiles)
	for i in ordered.size():
		var e := ordered[i]
		hostile_cells[e.cell] = int(hostile_cells.get(e.cell, 0)) + 1
		if not hostile_rank.has(e.cell):
			hostile_rank[e.cell] = i
	var no_rank := ordered.size()
	var scored: Array[Dictionary] = []
	for c: Vector2i in _info.visible_cells:
		var count := 0
		for a: Vector2i in _ctx.queries.aoe_cells(_skill, _step, c):
			count += int(hostile_cells.get(a, 0))
		if count > 0:
			scored.append({"cell": c, "count": count, "rank": int(hostile_rank.get(c, no_rank)),
					"distance": Dir8.chebyshev(hero.cell, c)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["count"]) != int(b["count"]):
			return int(a["count"]) > int(b["count"])
		if int(a["rank"]) != int(b["rank"]):
			return int(a["rank"]) < int(b["rank"])
		if int(a["distance"]) != int(b["distance"]):
			return int(a["distance"]) < int(b["distance"])
		var ca: Vector2i = a["cell"]
		var cb: Vector2i = b["cell"]
		return ca.y < cb.y or (ca.y == cb.y and ca.x < cb.x)
	)
	for entry: Dictionary in scored:
		var cell: Vector2i = entry["cell"]
		if _accepts_aim(cell):
			return cell
	return WorldView.NO_CELL


# Whether the current step accepts an aim at [param cell], as the preview judges it ([method _aim_reason]).
func _accepts_aim(cell: Vector2i) -> bool:
	return _aim_reason(_selection_for(cell)).is_empty()


# Why the current step refuses [param selection] ("" when it accepts it): CastValidator.check_step for a step before
# the last, RunQueries.validate_plan (with the earlier steps' selections) for the last.
func _aim_reason(selection: TargetSelection) -> String:
	if _step < _step_count() - 1:
		return CastValidator.check_step(_ctx.run, _ctx.player(), _skill, _step, selection)
	return _ctx.queries.validate_plan(_plan_with(selection), _stack_uid != 0)


func _aim_acceptable(cell: Vector2i) -> bool:
	if _info == null or cell == WorldView.NO_CELL:
		return false
	# An area aimed at an entity (DECISIONS CU58) also takes a bracketed target where its area would be one cell.
	if _is_area_step() and _info.visible_cells.has(cell):
		return true
	for id: int in _info.valid_target_ids:
		var e := _entity(id)
		if e != null and e.cell == cell:
			return true
	return false


# The valid targets of the step in In-view order (Tab, the initial aim).
func _ordered_targets() -> Array[Entity]:
	var list: Array[Entity] = []
	if _info == null:
		return list
	for id: int in _info.valid_target_ids:
		var e := _entity(id)
		if e != null:
			list.append(e)
	return LookMode.sort_in_view(_ctx.run, list)


func _selection_for(cell: Vector2i) -> TargetSelection:
	if _info != null and not _is_area_step():
		for id: int in _info.valid_target_ids:
			var e := _entity(id)
			if e != null and e.cell == cell:
				return TargetSelection.make(cell, PackedInt32Array([id]))
	return TargetSelection.make(cell)


# The id of the step's valid target standing on [param cell], or 0.
func _valid_target_on(cell: Vector2i) -> int:
	if _info == null:
		return 0
	for id: int in _info.valid_target_ids:
		var e := _entity(id)
		if e != null and e.cell == cell:
			return id
	return 0


func _plan_with(selection: TargetSelection) -> CastPlan:
	var plan := CastPlan.new()
	plan.skill = _skill
	for previous: TargetSelection in _selections:
		plan.selections.append(previous)
	plan.selections.append(selection)
	return plan


# --- The preview ----------------------------------------------------------------------------------------------------


func _refresh() -> void:
	if not _active or _skill == null:
		return
	var hero := _ctx.player()
	var target_step := _target_step()
	var p := TargetPreview.new()
	p.skill = _skill
	p.stack_uid = _stack_uid
	p.item = _item
	p.step_index = _step
	p.step_count = _step_count()
	p.step_prompt = target_step.prompt if target_step != null and not target_step.prompt.is_empty() \
			else _skill.display_name
	p.info = _info
	p.max_range = _reach()
	p.needs_sight = target_step != null and target_step.requires_los
	p.is_area = _is_area_step()
	p.area_text = _area_text(target_step)
	p.selections = _selections.duplicate()
	p.has_targets = _info != null and (not _info.valid_target_ids.is_empty() \
			or (p.is_area and not _info.visible_cells.is_empty()))
	_fill_cost(p, hero)
	if _skill_can_crit():
		p.crit_chance = CombatFormulas.crit_chance(hero, _skill)
	p.aim = _aim
	p.has_aim = _has_aim
	if _has_aim:
		p.area_cells = _ctx.queries.aoe_cells(_skill, _step, _aim)
		var selection := _selection_for(_aim)
		if not selection.entity_ids.is_empty():
			p.aimed_id = selection.entity_ids[0]
		elif p.is_area:
			# A blast names only its cell, but the hostile standing on it is the aimed one (its In-view row, its
			# highlight, Tab's position in the order: 3.6, 7.6).
			p.aimed_id = _valid_target_on(_aim)
		p.reason = _aim_reason(selection)
		p.valid = p.reason.is_empty()
		if p.valid:
			p.hits = _hits_at(_aim)
	else:
		p.notice = TargetPreview.NO_TARGET_TEXT
	_preview = p
	_draw(p)
	_update_pointer_hint()
	preview_changed.emit(p)


func _fill_cost(p: TargetPreview, hero: Entity) -> void:
	var mana_now := 0.0
	if hero != null and hero.stats != null and hero.stats.mana != null:
		mana_now = hero.stats.mana.current
	p.mana_now = mana_now
	var cost := 0
	if _item != null:
		cost = ItemUse.mana_cost_of(_item)
	elif _skill != null:
		cost = _skill.mana_cost
	p.mana_cost = cost
	p.mana_after = mana_now - cost
	if cost > 0:
		p.cost_text = "%d %s (%s)" % [cost, HuntInfo.pool_word(_ctx.run if _ctx != null else null),
				UiFormat.becomes(UiFormat.number(mana_now), UiFormat.number(mana_now - cost))]
	elif _item != null and ItemUse.consumes(_item):
		var word := _item.type_name.to_lower() if not _item.type_name.is_empty() else "item"
		p.cost_text = "uses up 1 %s" % word
	else:
		p.cost_text = ""


func _area_text(target_step: TargetStep) -> String:
	if target_step == null or target_step.aoe == null:
		return ""
	return target_step.aoe.describe().replace("area", "blast")


func _skill_can_crit() -> bool:
	if _skill == null:
		return false
	for effect: SkillEffect in _skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null and deal.can_crit:
			return true
	return false


# Every combatant the aimed cast affects on a visible cell, with the core's predictions (7.5).
func _hits_at(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hero := _ctx.player()
	var dfloor := _floor()
	for e: Entity in TargetResolver.entities(_ctx.run, hero, _skill, _step, cell):
		if not e.is_combatant() or not dfloor.is_visible(e.cell) or e.lurking:
			continue
		out.append(_hit_entry(_skill, e))
	return out


func _hit_entry(skill: SkillDef, e: Entity) -> Dictionary:
	var predicted := _ctx.queries.predict(skill, e.id)
	var heal := _ctx.queries.predict_heal(skill, e.id)
	var hp := e.stats.hp.current if e.stats != null and e.stats.hp != null else 0.0
	var max_hp := e.stats.hp.maximum() if e.stats != null and e.stats.hp != null else 0.0
	var element := _damage_element(skill)
	var immune := false
	if element != null and skill.is_offensive() and predicted.y <= 0.0 and e.stats != null:
		immune = e.stats.resistance(element) >= 1.0
	var kill := predicted.x > 0.0 and predicted.x >= hp
	var kill_crit := not kill and predicted.y > 0.0 and predicted.y >= hp
	var color := UiPalette.HEAL if heal > 0 and predicted.y <= 0.0 else \
			(element.number_color if element != null else UiPalette.TEXT)
	return {
		"id": e.id, "name": e.display_name(), "damage_min": predicted.x, "damage_max": predicted.y,
		"kill": kill, "kill_crit": kill_crit, "immune": immune, "heal": heal, "hp": hp, "max_hp": max_hp,
		"color": color, "element": element.display_name if element != null and heal <= 0 else "",
	}


func _label_for(hit: Dictionary, cell: Vector2i) -> Dictionary:
	var chip := CellOverlays.CHIP_NONE
	var text := ""
	var color: Color = hit.get("color", UiPalette.TEXT)
	if bool(hit.get("immune", false)):
		chip = CellOverlays.CHIP_IMMUNE
	elif int(hit.get("heal", 0)) > 0 and float(hit.get("damage_max", 0.0)) <= 0.0:
		text = "+%d" % int(hit["heal"])
	elif float(hit.get("damage_max", 0.0)) > 0.0:
		text = "-" + UiFormat.amount(float(hit.get("damage_min", 0.0)))
		if bool(hit.get("kill", false)):
			chip = CellOverlays.CHIP_KILL
		elif bool(hit.get("kill_crit", false)):
			chip = CellOverlays.CHIP_KILL_CRIT
	else:
		return {}
	return {"cell": cell, "text": text, "color": color, "chip": chip}


static func _damage_element(skill: SkillDef) -> ElementDef:
	if skill == null:
		return null
	for effect: SkillEffect in skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null and deal.element != null:
			return deal.element
	return null


# --- Drawing --------------------------------------------------------------------------------------------------------


func _draw(p: TargetPreview) -> void:
	var overlays := _ctx.world.overlays()
	var info := p.info if p.info != null else TargetingInfo.new()
	if info != _drawn_info:
		_drawn_info = info
		overlays.set_range(info.visible_cells, _out_of_sight(info), 1.0)
	var element := _damage_element(_skill)
	var area_color := element.number_color if element != null else _skill.cast_color
	if p.has_aim and p.is_area:
		overlays.set_area(p.area_cells, area_color, p.valid)
	else:
		overlays.set_area([], area_color, true)
	if p.has_aim and p.needs_sight:
		var line := _line_of_fire(p.aim)
		overlays.set_line_of_fire(line["cells"], int(line["blocked_from"]))
	else:
		overlays.set_line_of_fire([], -1)
	var hit_cells: Array[Vector2i] = []
	var labels: Array[Dictionary] = []
	var losses: Dictionary = {}
	for hit: Dictionary in p.hits:
		var e := _entity(int(hit["id"]))
		if e == null:
			continue
		if not hit_cells.has(e.cell):
			hit_cells.append(e.cell)
		var label := _label_for(hit, e.cell)
		if not label.is_empty():
			labels.append(label)
		if float(hit.get("damage_min", 0.0)) > 0.0:
			losses[e.id] = float(hit["damage_min"])
	if p.has_aim and not p.valid and p.aimed_id != 0:
		var aimed := _entity(p.aimed_id)
		if aimed != null and not hit_cells.has(aimed.cell):
			hit_cells.append(aimed.cell)
	var valid_cells: Array[Vector2i] = []
	for id: int in info.valid_target_ids:
		var e := _entity(id)
		if e != null and not hit_cells.has(e.cell) and not valid_cells.has(e.cell):
			valid_cells.append(e.cell)
	overlays.set_brackets(valid_cells, hit_cells)
	overlays.set_aim(p.aim if p.has_aim else CellOverlays.NO_CELL, p.valid)
	overlays.set_labels(labels)
	var markers: Array[Dictionary] = []
	for i in _selections.size():
		markers.append({"cell": _selections[i].aim, "number": i + 1})
	overlays.set_step_markers(markers)
	_ctx.world.bars().set_loss_preview(losses)
	_highlight(p.aimed_id)
	Overlay.set_world_cursor(&"target" if p.has_aim and p.valid else &"target_invalid")


func _out_of_sight(info: TargetingInfo) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in info.range_cells:
		if not info.visible_cells.has(c):
			out.append(c)
	return out


# The line of fire of 7.3 from the hero to [param aim], without its two ends, and the index of the first cell that
# blocks sight (-1: clear). The core's own Bresenham walk records the cells; the symmetric rule (G14) uses the reverse
# line when only that one is clear.
func _line_of_fire(aim: Vector2i) -> Dictionary:
	var hero := _ctx.player()
	var dfloor := _floor()
	var forward: Array[Vector2i] = []
	LineOfSight.trace_with(hero.cell, aim, func(c: Vector2i) -> bool:
		forward.append(c)
		return false)
	var blocked := _first_blocker(forward, dfloor)
	if blocked >= 0 and LineOfSight.visible(dfloor, hero.cell, aim):
		var backward: Array[Vector2i] = []
		LineOfSight.trace_with(aim, hero.cell, func(c: Vector2i) -> bool:
			backward.append(c)
			return false)
		backward.reverse()
		if _first_blocker(backward, dfloor) < 0:
			return {"cells": backward, "blocked_from": -1}
	return {"cells": forward, "blocked_from": blocked}


static func _first_blocker(cells: Array[Vector2i], dfloor: WorldMap) -> int:
	for i in cells.size():
		if dfloor.blocks_sight(cells[i]):
			return i
	return -1


func _highlight(entity_id: int) -> void:
	if _ctx == null or _ctx.world == null:
		return
	if _aimed_view_id != 0 and _aimed_view_id != entity_id:
		var old := _ctx.world.view_of(_aimed_view_id)
		if old != null:
			old.set_highlight(EntityView.HIGHLIGHT_NONE)
	_aimed_view_id = entity_id
	if entity_id != 0:
		var view := _ctx.world.view_of(entity_id)
		if view != null:
			view.set_highlight(EntityView.HIGHLIGHT_AIM)


# The hint chip at the pointer while the mouse aims (7.5, 12.2): "CAST -10", "KILL", or a short reason; also right
# after the wheel aimed, since a click then confirms that aim.
func _update_pointer_hint() -> void:
	if not _active or not (_mouse_aim or is_wheel_armed()) or _preview == null:
		Overlay.hide_hint()
		return
	if not bool(Settings.get_value(Settings.CURSOR_HINTS)):
		Overlay.hide_hint()
		return
	Overlay.show_hint(hint_text(_preview), _ctx.map_area_rect())


## Addition: the hint chip's text for [param p] (12.2): "CAST -10", "CAST +6", "KILL", or "OUT OF RANGE", "NO SIGHT",
## "NO TARGET".
static func hint_text(p: TargetPreview) -> String:
	if p == null or not p.has_aim:
		return "NO TARGET"
	if not p.valid:
		if p.reason.begins_with("Out of range"):
			return "OUT OF RANGE"
		if p.reason == SkillText.NO_LINE_OF_SIGHT:
			return "NO SIGHT"
		return "NO TARGET"
	var hit := p.hit_for(p.aimed_id) if p.aimed_id != 0 else (p.hits[0] if not p.hits.is_empty() else {})
	if hit.is_empty():
		return "CAST"
	if bool(hit.get("kill", false)):
		return "KILL"
	if int(hit.get("heal", 0)) > 0 and float(hit.get("damage_max", 0.0)) <= 0.0:
		return "CAST +%d" % int(hit["heal"])
	if float(hit.get("damage_max", 0.0)) > 0.0:
		return "CAST -" + UiFormat.amount(float(hit.get("damage_min", 0.0)))
	return "CAST"


func _refuse(reason: String) -> void:
	_ctx.reject(reason)
	confirm_refused.emit(reason)


func _flash_notice(text: String) -> void:
	if _preview != null:
		_preview.notice = text
		preview_changed.emit(_preview)
	confirm_refused.emit(text)


# --- Events ---------------------------------------------------------------------------------------------------------


func _on_pointer_moved(pos: Vector2) -> void:
	if not _mouse_aim:
		if _mouse_origin.x == INF:
			_mouse_origin = pos
			return
		if pos.distance_to(_mouse_origin) < MOUSE_HANDOFF_PX:
			return
		_mouse_aim = true
		_wheel_armed = false
	var cell := _ctx.world.mouse_cell()
	if cell == WorldView.NO_CELL:
		return
	if cell != _aim or not _has_aim:
		set_aim(cell, true)
	else:
		_update_pointer_hint()


func _pointer() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_mouse_position()
	return Vector2(INF, INF)


func _floor() -> WorldMap:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _entity(entity_id: int) -> Entity:
	if entity_id == 0 or _ctx == null or _ctx.run == null or _ctx.run.registry == null:
		return null
	return _ctx.run.registry.get_entity(entity_id)


# The replay's live state decides (the signal can arrive out of date when a listener submits a round inside it).
func _on_busy_changed(_busy: bool) -> void:
	var busy := _ctx != null and _ctx.replay != null and _ctx.replay.is_busy()
	if busy:
		clear_hover_preview()
		return
	if _restore_pending and not _active:
		_restore_windows()


# Lost context (7.10): a modal opening or the end of the run cancels the aim.
func _on_modal_changed(top: Control) -> void:
	if top != null and _active:
		cancel()


func _on_run_ended(_result: RunResult) -> void:
	if _active:
		_close(false)
	_restore_pending = false
	_hover_skill = null
