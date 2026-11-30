class_name AutoplayMouse
extends AutoplayDriver
## The mouse mode of the autoplay (M17 integration; UI_DESIGN 6.2, 6.5, 6.6, 7.6, 4.23, Appendix B 11): every action is
## played with real mouse events sent through Input.parse_input_event at canvas positions, as a mouse-only player
## would: left clicks on neighbouring cells (step, attack, open; Shift+click onto a feature: travel only), on the hero's
## own cell (pick up, go down, the leave dialog), on distant cells and the minimap (travel); the hotbar slots and the
## Wait slot (Shift: rest); targeting by pointing at the target and clicking; the Bag (double-click to use or equip, the
## paperdoll's double-click to take off, right-click context menus for Drop…, Split… and the paperdoll moves, drags
## for bag moves), the Stats steppers and Apply, the Stash clicks and Deposit all, the Skills rows; the command buttons;
## the dialogs' buttons (held for ironman); the In-view rows and the log's "+". A target whose cell takes no click (off
## the canvas beside a docked window) is aimed with the wheel and confirmed by a click right after it (7.6).
##
## Windowed runs: the world reads the OS pointer (Viewport.get_mouse_position), not the events, so there a click on a
## map cell sends the pointer motion and then calls the click's own handler (WorldInput.act_on_cell, Targeting); GUI
## clicks are real events in both cases. An intent the mouse cannot play is a gap of Appendix B 11; the api door then
## plays it.

## How long the camera or a control must hold still before a click, in real seconds.
const STILL_SECONDS := 0.05
## The mouse's ways to wait a turn (6.2 "Wait"): a click on the Wait slot, its right-click menu's "Wait a turn", the
## hero's own cell's right-click menu's "Wait a turn".
const WAIT_BY_SLOT := 0
const WAIT_BY_SLOT_MENU := 1
const WAIT_BY_CELL_MENU := 2
## The tally of each way to wait, by its index.
const WAIT_TALLIES: Array[StringName] = [&"mouse:wait_slot", &"mouse:slot_menu_wait", &"mouse:menu_wait"]
## The mouse's ways to travel (6.2 "Travel", 4.15): the map overlay, a click on a distant cell, the minimap.
const TRAVEL_BY_OVERLAY := 0
const TRAVEL_BY_CELL := 1
const TRAVEL_BY_MINIMAP := 2

var _rng: SeededRng = null
var _detail: String = ""
var _mask: int = 0
var _pointer: Vector2 = Vector2.ZERO
var _arrow_probed: bool = false
var _map_travelled: bool = false
# Whether this run already quick cast by clicking the aimed thing's hotbar slot again (7.7) and cast from the Skills
# tab (a tour takes both at its first chance).
var _quick_cast: bool = false
var _skills_cast: bool = false
# Whether a tour already aimed with the wheel alone and confirmed with a click (7.6, play decision 24).
var _wheel_confirmed: bool = false


## Binds the driver; its choices follow the run seed (the "autoplay.mouse" stream).
func setup(p_spec: AutoplaySpec, p_stage: AutoplayStage, p_report: AutoplayReport, p_tree: SceneTree) -> void:
	super.setup(p_spec, p_stage, p_report, p_tree)
	_rng = SeedService.new(p_spec.run_seed).stream("autoplay.mouse")


## The mode's name.
func mode_name() -> StringName:
	return AutoplaySpec.MODE_MOUSE


## The mouse's ways: three to wait (the Wait slot, its menu, the own cell's menu) and three to travel (the map overlay,
## a distant cell, the minimap).
func ways(kind: StringName) -> int:
	match kind:
		&"wait":
			return 3
		&"travel":
			return 3
	return 1


# --- mouse events -------------------------------------------------------------------------------------------------


## The window position of canvas point [param canvas] (the root's stretch transform; identity headless).
func to_screen(canvas: Vector2) -> Vector2:
	return tree.root.get_final_transform() * canvas


## Moves the pointer to [param canvas] (one motion event, then a frame).
func pointer_to(canvas: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	var at := to_screen(canvas)
	event.position = at
	event.global_position = at
	event.relative = at - _pointer
	event.button_mask = _mask as MouseButtonMask
	_pointer = at
	Input.parse_input_event(event)
	await tree.process_frame


## A press or release of [param button] at [param canvas] (with Shift's flag, or the double-click flag).
func button(canvas: Vector2, button_index: MouseButton, pressed: bool, shift: bool = false,
		double: bool = false) -> void:
	var event := InputEventMouseButton.new()
	var at := to_screen(canvas)
	event.button_index = button_index
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.shift_pressed = shift
	event.double_click = double
	var bit := 1 << (int(button_index) - 1)
	_mask = (_mask | bit) if pressed else (_mask & ~bit)
	event.button_mask = _mask as MouseButtonMask
	Input.parse_input_event(event)
	await tree.process_frame


## A click of [param button_index] at [param canvas]; with [param shift] the Shift key is held around it (the UI reads
## Input.is_key_pressed(KEY_SHIFT) as well as the event's flag).
func click(canvas: Vector2, button_index: MouseButton = MOUSE_BUTTON_LEFT, shift: bool = false) -> void:
	await pointer_to(canvas)
	if shift:
		await _shift(true)
	await button(canvas, button_index, true, shift)
	await button(canvas, button_index, false, shift)
	if shift:
		await _shift(false)


## A double-click at [param canvas].
func double_click(canvas: Vector2) -> void:
	await click(canvas)
	await button(canvas, MOUSE_BUTTON_LEFT, true, false, true)
	await button(canvas, MOUSE_BUTTON_LEFT, false)


## Holds the left button at [param canvas] for [param seconds] (a hold button).
func hold_click(canvas: Vector2, seconds: float) -> void:
	await pointer_to(canvas)
	await button(canvas, MOUSE_BUTTON_LEFT, true)
	await wait_real(seconds)
	await button(canvas, MOUSE_BUTTON_LEFT, false)


## Drags with the left button from [param from] to [param to] in small motions (Godot starts a drag past its
## threshold).
func drag(from: Vector2, to: Vector2) -> void:
	await pointer_to(from)
	await button(from, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 9):
		await pointer_to(from.lerp(to, i / 8.0))
	await button(to, MOUSE_BUTTON_LEFT, false)
	await tree.process_frame


## Waits until [param control] stays where it is for two frames and [constant STILL_SECONDS] (at most a second): a
## window that opens or docks slides into place, and a player clicks it once it is there. Headless frames run uncapped
## and positions snap to whole pixels, so two equal frames alone can fall inside a slide.
func control_still(control: Control) -> void:
	var last := Rect2()
	var still := 0
	var since := _now()
	var deadline := _now() + 1.0
	while (still < 2 or _now() - since < STILL_SECONDS) and _now() < deadline:
		if not is_instance_valid(control) or not control.is_inside_tree():
			return
		var rect := Rect2(center_of(control), control.size)
		if rect == last:
			still += 1
		else:
			still = 0
			since = _now()
		last = rect
		await tree.process_frame


## The canvas centre of [param control].
static func center_of(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size / 2.0)


## Clicks [param control] (false when it is not on screen).
func click_control(control: Control, button_index: MouseButton = MOUSE_BUTTON_LEFT, shift: bool = false) -> bool:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	await control_still(control)
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	var at := center_of(control)
	await pointer_to(at)
	var hovered := tree.root.gui_get_hovered_control()
	if hovered != control and tracing:
		trace("click on %s at %s lands on %s" % [describe_control(control), at,
			describe_control(hovered) if hovered != null else "nothing"])
	await click(at, button_index, shift)
	return true


## Double-clicks [param control] (false when it is not on screen).
func double_click_control(control: Control) -> bool:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	await control_still(control)
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	await double_click(center_of(control))
	return true


## The canvas centre of map cell [param cell].
func cell_point(cell: Vector2i) -> Vector2:
	return ctx.world.cell_canvas_rect(cell).get_center()


## Whether a click at [param canvas] reaches the map (inside the free rect, and no HUD or window control under it).
func reaches_map(canvas: Vector2) -> bool:
	if not ctx.map_area_rect().has_point(canvas):
		return false
	await pointer_to(canvas)
	var hovered := tree.root.gui_get_hovered_control()
	return hovered == null or not hovered.is_visible_in_tree()


## Waits until the camera holds still (the same canvas transform and framing rect over two frames and
## [constant STILL_SECONDS], at most a second): a player aims at what the screen shows once it stopped easing (a window
## opened or closed, a blink, a screen shake). The camera's position snaps to whole pixels and headless frames run
## uncapped, so two equal frames alone can fall inside the 0.25-s framing ease (a click then lands a cell away).
func camera_still() -> void:
	var viewport := ctx.world.get_viewport()
	var rig := ctx.world.camera()
	var last := [viewport.get_canvas_transform(), rig.framing_rect() if rig != null else Rect2()]
	var since := _now()
	var deadline := _now() + 1.0
	var still := 0
	while (still < 2 or _now() - since < STILL_SECONDS) and _now() < deadline:
		await tree.process_frame
		if not alive():
			return
		var current := [viewport.get_canvas_transform(), rig.framing_rect() if rig != null else Rect2()]
		if current == last:
			still += 1
		else:
			still = 0
			since = _now()
		last = current


## A control as "Name (Class) in Parent/Grandparent" for gap lines.
static func describe_control(control: Control) -> String:
	var script := control.get_script() as Script
	var named := String(script.get_global_name()) if script != null else ""
	var kind := named if not named.is_empty() else control.get_class()
	var parent := control.get_parent()
	var grand := parent.get_parent() if parent != null else null
	var parent_name := String(parent.name) if parent != null else "-"
	var grand_name := String(grand.name) if grand != null else "-"
	return "%s (%s) in %s/%s" % [control.name, kind, grand_name, parent_name]


## Clicks map cell [param cell] with [param button_index] (Shift: travel only). Headless this is a real click;
## windowed, the pointer moves there and the click's own handler takes the cell (the world reads the OS pointer).
func click_cell(cell: Vector2i, button_index: MouseButton = MOUSE_BUTTON_LEFT, shift: bool = false) -> bool:
	for attempt in 4:
		await camera_still()
		if not alive():
			return false
		var at := await _open_point(cell)
		if at.x == INF:
			at = cell_point(cell)
			await pointer_to(at)
			var hovered := tree.root.gui_get_hovered_control()
			var under := describe_control(hovered) if hovered != null else "nothing (off the map)"
			_detail = "cell %s at %s is under %s" % [cell, at, under]
			trace("click on %s blocked: %s" % [cell, _detail])
			return false
		if AutoplayStage.is_headless() and ctx.world.mouse_cell() != cell:
			# The world moved under the pointer (the camera eased on): aim again, as a player would.
			trace("the pointer at %s shows %s, not %s (attempt %d)" % [at, ctx.world.mouse_cell(), cell, attempt])
			continue
		trace("click %s on %s%s at %s" % [button_index, cell, " with Shift" if shift else "", at])
		if AutoplayStage.is_headless():
			if shift:
				await _shift(true)
			await button(at, button_index, true, shift)
			await button(at, button_index, false, shift)
			if shift:
				await _shift(false)
			return true
		report.count(&"mouse:windowed_cell_handler")
		if ctx.targeting.is_active():
			if button_index == MOUSE_BUTTON_LEFT:
				ctx.targeting.set_aim(cell, true)
				ctx.targeting.confirm()
			else:
				ctx.targeting.cancel()
		elif button_index == MOUSE_BUTTON_LEFT:
			# Look mode takes a left click first: it ends, then the click acts on the cell (LookMode.handle_input).
			if ctx.look.is_active():
				ctx.look.end_look()
			ctx.world_input.act_on_cell(cell, shift)
		else:
			ctx.world_input.open_cell_menu(cell, at)
		await tree.process_frame
		return true
	_detail = "the pointer never stayed on cell %s" % cell
	return false


# A point of [param cell] a click reaches (its centre, else one of four points 10 px from it: a player clicks the part
# of the cell that shows), or (INF, INF) when none does.
func _open_point(cell: Vector2i) -> Vector2:
	var centre := cell_point(cell)
	if ctx.targeting.is_active() and not await reaches_map(centre):
		var hovered := tree.root.gui_get_hovered_control()
		if hovered is EdgeArrowItem and not _aimed_at(cell) and not _arrow_probed:
			_arrow_probed = true
			# A player clicks what is drawn there: the arrow (UI_DESIGN 3.9 keeps the edge arrows while aiming).
			await click(centre)
			if alive() and ctx.targeting.is_active() and not _aimed_at(cell):
				flag(("while aiming, the edge arrow drawn over %s took the click on it and nothing happened (look"
						+ " mode does not start while aiming, and the aim did not move)") % cell)
	for offset: Vector2 in [Vector2.ZERO, Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
		var at := centre + offset
		if await reaches_map(at) and (not AutoplayStage.is_headless() or ctx.world.mouse_cell() == cell):
			return at
	return Vector2(INF, INF)


# Holds or releases the Shift key (Input's key state).
func _shift(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.pressed = down
	Input.parse_input_event(event)
	await tree.process_frame


# --- turn actions -------------------------------------------------------------------------------------------------


## Plays [param intent] with the mouse; a gap and the api door when it cannot.
func act(intent: Dictionary) -> StringName:
	if run_over():
		return DONE
	_detail = ""
	if rebumps_open_stash(intent):
		return await _show_open_stash(intent)
	var kind: StringName = intent["kind"]
	var outcome := NOTHING
	match kind:
		STEP:
			var onto_feature := run.current_floor.occupancy.feature_at(intent["cell"]) != null
			outcome = await _click_and_finish(intent["cell"], onto_feature)
		MELEE, INTERACT:
			outcome = await _click_and_finish(intent["cell"], false)
		PICKUP:
			outcome = await _click_and_finish(run.player.cell, false)
		WAIT:
			outcome = await _wait(int(intent.get("way", -1)))
		DESCEND:
			outcome = await _descend()
		CAST_SELF, CAST_AT:
			outcome = await _cast(intent["skill"] as SkillDef, intent["cell"])
		USE, USE_AT, EQUIP:
			outcome = await _use_item(int(intent["uid"]), intent["cell"], kind == USE_AT)
		UNEQUIP:
			outcome = await _take_off(int(intent["slot"]))
		MOVE_EQUIPPED:
			outcome = await _move_equipped(int(intent["slot"]), int(intent["to_slot"]))
		DROP:
			outcome = await _drop(int(intent["uid"]))
	trace("%s %s -> %s" % [kind, intent_text(intent), outcome])
	report.count(StringName("mouse:%s" % kind))
	await _close_windows()
	if outcome == DONE:
		return DONE
	var why := _detail
	if why.is_empty():
		why = "refused: %s" % last_refusal if outcome == REFUSED else "no round resolved"
	report.gap("mouse: %s" % kind, "%s (%s)" % [why, intent_text(intent)])
	trace("GAP %s: %s" % [kind, why])
	await clean_up()
	if run_over():
		return DONE
	return await api_act(intent)


## Closes what a failed path left open: targeting (a right click), a context menu (Esc-free: a click outside), a modal
## (its cancel button), the windows.
func clean_up() -> void:
	for _i in 6:
		if not alive():
			return
		if ctx.targeting.is_active():
			await click(ctx.map_area_rect().get_center(), MOUSE_BUTTON_RIGHT)
		elif Overlay.is_context_menu_open():
			await click(Vector2(2, 2))
		elif Overlay.has_modal():
			await close_top_modal()
		else:
			break
	await _close_windows()


# The bot's re-bump of the open stash chest (rebumps_open_stash): with the windows closed first (their close buttons),
# a left click on the chest shows the Stash tab for free without the keyboard (WorldInput.show_open_stash; G20, 6.1).
# Counted "mouse:stash_show" when the round stayed and the tab showed; a click that bumped the chest instead (a turn)
# or showed nothing is a gap. Then the windows are closed and the bot's turn, the bump, is played by the api door (the
# core accepts it), so the run plays the same rounds as through the api.
func _show_open_stash(intent: Dictionary) -> StringName:
	await _close_windows()
	var before := round_index()
	begin_watch()
	var clicked := await click_cell(intent["cell"])
	if clicked:
		report.count(&"mouse:cell_click")
		await until(func() -> bool: return run_over() or round_index() > before or stash_shown(before, false), 1.0)
	end_watch()
	if run_over():
		return DONE
	if round_index() > before:
		report.gap("mouse: stash_show", "a click bumped the open stash chest again (a turn) instead of showing its tab"
				+ " (%s)" % intent_text(intent))
		trace("GAP stash_show: a click bumped the open stash")
		await _close_windows()
		return DONE
	if stash_shown(before, false):
		report.count(&"mouse:stash_show")
		trace("stash_show by a click %s" % intent_text(intent))
	else:
		var why := _detail if not clicked else "a click showed no Stash tab (%s%s)" % [character_text(),
			", refused: %s" % _refusal if not _refusal.is_empty() else ""]
		report.gap("mouse: stash_show", "%s (%s)" % [why, intent_text(intent)])
		trace("GAP stash_show: %s" % why)
		await clean_up()
	await _close_windows()
	if run_over():
		return DONE
	report.count(&"api:stash_rebump")
	var outcome := await api_act(intent)
	trace("%s %s -> %s (the bump, by the api door)" % [intent["kind"], intent_text(intent), outcome])
	return outcome


func _click_and_finish(cell: Vector2i, shift: bool) -> StringName:
	var before := round_index()
	begin_watch()
	if not await click_cell(cell, MOUSE_BUTTON_LEFT, shift):
		end_watch()
		return NOTHING
	report.count(&"mouse:shift_click" if shift else &"mouse:cell_click")
	return await finish(before)


# Way [param way] to wait (WAIT_BY_SLOT, WAIT_BY_SLOT_MENU, WAIT_BY_CELL_MENU), else the Wait slot or now and then the
# own cell's menu. Each way is counted ("mouse:wait_slot", "mouse:slot_menu_wait", "mouse:menu_wait") once its round
# resolved.
func _wait(way: int) -> StringName:
	var choice := way % 3 if way >= 0 else (WAIT_BY_CELL_MENU if _rng.chance(0.2) else WAIT_BY_SLOT)
	var before := round_index()
	begin_watch()
	var slot := ctx.hud.hotbar().wait_control()
	match choice:
		WAIT_BY_CELL_MENU:
			if not await click_cell(run.player.cell, MOUSE_BUTTON_RIGHT) or not await _menu_click("Wait a turn"):
				_detail = "the own cell's menu did not wait (%s)" % _detail
				return NOTHING
		WAIT_BY_SLOT_MENU:
			if not await click_control(slot, MOUSE_BUTTON_RIGHT) or not await _menu_click("Wait a turn"):
				_detail = "the Wait slot's menu did not wait"
				return NOTHING
		_:
			if not await click_control(slot):
				_detail = "the Wait slot is not on screen"
				return NOTHING
	var outcome := await finish(before)
	if outcome == DONE:
		report.count(WAIT_TALLIES[choice])
	return outcome


# A click on the own cell (the stairs), then the descend prompt's Go down.
func _descend() -> StringName:
	var before := round_index()
	begin_watch()
	if not await click_cell(run.player.cell):
		return NOTHING
	var prompt := await _await_dialog(&"descend", 0.3)
	if prompt != null:
		report.count(&"descend_prompt")
		await wait_real(GRACE)
		await click_control(prompt.button_node(&"down"))
	return await finish(before)


# A hotbar slot, else the Skills tab's row double-click; aimed skills then point at the target and click.
func _cast(skill: SkillDef, cell: Vector2i) -> StringName:
	var bar := ctx.hud.hotbar()
	var index := bar.index_of_skill(skill) if bar != null else -1
	var before := round_index()
	begin_watch()
	var by_slot := index >= 0 and _rng.chance(0.85)
	if spec.tour and not _skills_cast and not skill.is_basic and run.player.skills.available().has(skill):
		by_slot = false
	if by_slot:
		await click_control(bar.slot_control(index))
		report.count(&"mouse:hotbar")
	else:
		var tab := await _open_tab(&"skills")
		var skills := tab.skills_tab() if tab != null else null
		var row := skills.listed_skills().find(skill) if skills != null else -1
		if row < 0 or not await double_click_control(skills.row_view(row)):
			_detail = "the Skills tab shows no row for %s" % skill.id
			return NOTHING
		report.count(&"mouse:skills_row")
		_skills_cast = true
	if skill.needs_aim() and not await _aim_and_click(cell):
		return NOTHING
	return await finish(before)


# Targeting is open: the pointer over the target cell, then a left click aims and confirms (7.6). When the target's
# cell takes no click, the wheel aims at it and a click where the wheel turned confirms (or the slot again).
func _aim_and_click(cell: Vector2i) -> bool:
	if not await until(func() -> bool: return alive() and ctx.targeting.is_active(), 1.0):
		_detail = "targeting did not open%s" % (" (%s)" % _refusal if not _refusal.is_empty() else "")
		return false
	var quick := _rng.chance(0.25) or (spec.tour and not _quick_cast)
	if quick and _aimed_at(cell) and await _click_slot_again():
		return true
	if spec.tour and not _wheel_confirmed and _quick_cast:
		# A tour also aims once with the wheel alone and confirms where it turned (7.6, play decision 24: a click, or
		# the slot again), the path an off-canvas target needs, so the gate plays it on every seed. A cast the wheel
		# cannot aim (a blast's empty cell is no target) is aimed by pointing instead and the next one tries again.
		if await _wheel_and_confirm(cell, "a tour's wheel aim"):
			_wheel_confirmed = true
			return true
		_detail = ""
	if _rng.chance(0.3):
		# The wheel cycles the targets while aiming (6.5); the click then aims at the target itself.
		await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
		report.count(&"mouse:wheel_cycle")
	if await click_cell(cell):
		report.count(&"mouse:aim_click")
		return true
	return await _wheel_and_confirm(cell, _detail)


# The quick cast (U5, 7.7): the aimed skill's or item's hotbar slot clicked again confirms the aim targeting opened
# with. True when targeting closed on it (counted "mouse:quick_cast"); false when no slot holds it, quick cast is off,
# or targeting stayed open (the caller then aims with a click).
func _click_slot_again() -> bool:
	var bar := ctx.hud.hotbar()
	if bar == null or not bool(Settings.get_value(Settings.QUICK_CAST)):
		return false
	var stack_uid := ctx.targeting.current_stack_uid()
	var index := bar.index_of_stack(stack_uid) if stack_uid != 0 else bar.index_of_skill(ctx.targeting.current_skill())
	if index < 0 or not await click_control(bar.slot_control(index)):
		return false
	if not alive():
		return true
	if ctx.targeting.is_active():
		return false
	report.count(&"mouse:quick_cast")
	_quick_cast = true
	return true


# The target's cell takes no click ([param blocked] says why: off the canvas beside a docked window, or under an edge
# arrow). The wheel is the mouse's Tab and a left click right after it, before the pointer moves, the mouse's Enter
# (UI_DESIGN 7.6, play decision 24): the wheel turns at least one notch (a click confirms only the aim a notch chose,
# even when the initial aim already sat on the target) until the aim is on [param cell], then a click where it turned
# confirms. Now and then, when the aimed skill or item sits on the hotbar, its slot clicked again confirms instead
# (the quick cast, U5). True once targeting closed on the confirm.
func _wheel_and_confirm(cell: Vector2i, blocked: String) -> bool:
	var at := ctx.map_area_rect().get_center()
	for _i in 10:
		await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
		if _aimed_at(cell):
			break
	if not _aimed_at(cell):
		_detail = "%s; the wheel never aimed at it" % blocked
		return false
	var bar := ctx.hud.hotbar()
	var stack_uid := ctx.targeting.current_stack_uid()
	var index := bar.index_of_stack(stack_uid) if stack_uid != 0 else bar.index_of_skill(ctx.targeting.current_skill())
	if index >= 0 and (not ctx.targeting.is_wheel_armed() or _rng.chance(0.5)):
		await click_control(bar.slot_control(index))
		report.count(&"mouse:wheel_quick_cast")
	elif ctx.targeting.is_wheel_armed():
		# The click stays where the wheel turned: no motion event, so the pointer does not take the aim back (7.2).
		trace("click where the wheel turned, at %s, confirms the aim on %s" % [at, cell])
		await button(at, MOUSE_BUTTON_LEFT, true)
		await button(at, MOUSE_BUTTON_LEFT, false)
		report.count(&"mouse:wheel_click_confirm")
	else:
		_detail = ("%s; the wheel aims at it, but a click would not confirm the aim (not armed) and no hotbar slot"
				+ " holds it") % blocked
		return false
	if alive() and ctx.targeting.is_active():
		_detail = "%s; the wheel aimed at it, but the confirm left targeting open" % blocked
		return false
	return true


# One wheel notch over the map area's centre (the pointer goes there first; a pointer already there does not move).
func _wheel(wheel: MouseButton) -> void:
	var centre := ctx.map_area_rect().get_center()
	if to_screen(centre) != _pointer:
		await pointer_to(centre)
	await button(centre, wheel, true)
	await button(centre, wheel, false)


func _aimed_at(cell: Vector2i) -> bool:
	if not alive() or not ctx.targeting.is_active():
		return false
	var preview := ctx.targeting.preview()
	return preview != null and preview.has_aim and preview.aim == cell


# A bag item: its hotbar slot when the bar holds it, else the Bag tab's double-click; aimed ones then point and click.
func _use_item(uid: int, cell: Vector2i, aimed: bool) -> StringName:
	var bar := ctx.hud.hotbar()
	var index := bar.index_of_stack(uid) if bar != null else -1
	var before := round_index()
	begin_watch()
	if index >= 0 and _rng.chance(0.5):
		await click_control(bar.slot_control(index))
		report.count(&"mouse:hotbar_item")
		trace("hotbar slot %d for uid %d" % [index, uid])
	else:
		var window := await _open_tab(&"bag")
		var slot := run.player.inventory.find_uid(uid)
		if window == null or slot < 0:
			_detail = "the Bag shows no slot for uid %d" % uid
			return NOTHING
		var def := run.player.inventory.stack_at(slot).def
		var target := run.player.equipment.target_slot(def) if ItemUse.kind_of(def) == Enums.ItemUseKind.EQUIP else -1
		if target >= 0 and _rng.chance(0.3):
			# 6.6: a bag item dragged onto a legal paperdoll slot is equipped there.
			var tab := window.bag_tab()
			await drag(center_of(tab.grid().slot(slot)), center_of(tab.equip_slot(target)))
			report.count(&"mouse:equip_drag")
		elif await double_click_control(window.bag_tab().grid().slot(slot)):
			report.count(&"mouse:bag_double_click")
		else:
			_detail = "the bag slot of uid %d is not on screen" % uid
			return NOTHING
	if aimed and not await _aim_and_click(cell):
		return NOTHING
	return await finish(before)


# The paperdoll slot's double-click (4.9).
func _take_off(slot: int) -> StringName:
	var window := await _open_tab(&"bag")
	if window == null:
		_detail = "the Bag did not open"
		return NOTHING
	var before := round_index()
	begin_watch()
	var empty := run.player.inventory.slots.find(null)
	if empty >= 0 and _rng.chance(0.3):
		# 6.6: a paperdoll slot dragged onto an empty bag slot is taken off into it.
		var tab := window.bag_tab()
		await drag(center_of(tab.equip_slot(slot)), center_of(tab.grid().slot(empty)))
		report.count(&"mouse:unequip_drag")
	elif await double_click_control(window.bag_tab().equip_slot(slot)):
		report.count(&"mouse:paperdoll_double_click")
	else:
		_detail = "the paperdoll slot is not on screen"
		return NOTHING
	return await finish(before)


# A drag from the paperdoll slot to the other one (6.6), or its context menu's "Move to the other hand/ring".
func _move_equipped(from_slot: int, to_slot: int) -> StringName:
	var window := await _open_tab(&"bag")
	if window == null:
		_detail = "the Bag did not open"
		return NOTHING
	var tab := window.bag_tab()
	var before := round_index()
	begin_watch()
	if _rng.chance(0.5):
		await drag(center_of(tab.equip_slot(from_slot)), center_of(tab.equip_slot(to_slot)))
		report.count(&"mouse:paperdoll_drag")
	else:
		await click_control(tab.equip_slot(from_slot), MOUSE_BUTTON_RIGHT)
		var noun := "ring" if from_slot in [Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING] else "hand"
		if not await _menu_click("Move to the other %s" % noun):
			_detail = "the paperdoll menu had no move entry"
			return NOTHING
		report.count(&"mouse:paperdoll_menu")
	return await finish(before)


# The bag slot's context menu "Drop…", the quantity picker's OK, the confirmation's Drop; or a drag onto the map.
func _drop(uid: int) -> StringName:
	var window := await _open_tab(&"bag")
	var slot := run.player.inventory.find_uid(uid)
	if window == null or slot < 0:
		_detail = "the Bag shows no slot for uid %d" % uid
		return NOTHING
	var view := window.bag_tab().grid().slot(slot)
	var before := round_index()
	begin_watch()
	var target := cell_point(run.player.cell) + Vector2(0, -40)
	var by_drag := _rng.chance(0.4)
	if by_drag:
		by_drag = await reaches_map(target)
	if by_drag:
		await drag(center_of(view), target)
		report.count(&"mouse:drop_drag")
	else:
		await click_control(view, MOUSE_BUTTON_RIGHT)
		if not await _menu_click("Drop…"):
			_detail = "the bag slot's menu had no Drop…"
			return NOTHING
		report.count(&"mouse:drop_menu")
	await _answer_picker()
	await _answer_dialog(&"confirm")
	return await finish(before)


# A quantity picker on top: its OK after the confirm grace.
func _answer_picker() -> void:
	if not await until(func() -> bool: return Overlay.top_modal() is QuantityPicker, 0.2):
		return
	await wait_real(GRACE)
	var ok := _button_with_text(Overlay.top_modal(), "OK")
	if ok != null:
		await click_control(ok)
		report.count(&"mouse:picker_ok")


# A GameDialog on top: the button [param id] after the grace.
func _answer_dialog(id: StringName) -> void:
	if not await until(func() -> bool: return Overlay.top_modal() is GameDialog, 0.2):
		return
	await wait_real(GRACE)
	var dialog := Overlay.top_modal() as GameDialog
	await click_control(dialog.button_node(id))
	report.count(&"mouse:dialog_button")


# --- flows --------------------------------------------------------------------------------------------------------


## A click on the hero's own cell (the exit door) opens the leave dialog; Stay, a second click, then Leave.
func leave(stay_first: bool) -> bool:
	if run_over():
		return true
	await _close_windows()
	if stay_first:
		var first := await _click_own_for(&"leave")
		if first == null:
			return await super.leave(false)
		await wait_real(GRACE)
		await click_control(first.button_node(&"stay"))
		report.count(&"leave_stay")
		await until(func() -> bool: return alive() and ctx.dialogs.dialog_of(&"leave") == null, 1.0)
	var dialog := await _click_own_for(&"leave")
	if dialog == null:
		return await super.leave(false)
	await wait_real(GRACE)
	await click_control(dialog.button_node(&"leave"))
	report.count(&"mouse:leave")
	return await until(run_over, 5.0)


# Clicks the hero's own cell and returns the dialog of [param kind] it opened (a gap and null when none).
func _click_own_for(kind: StringName) -> GameDialog:
	if not await click_cell(run.player.cell):
		report.gap("mouse: %s" % kind, _detail)
		return null
	var dialog := await _await_dialog(kind)
	if dialog == null:
		report.gap("mouse: %s" % kind, "a click on the hero's cell opened no %s dialog" % kind)
	return dialog


## The Menu button, Abandon run, then the confirmation's button (held for ironman).
func abandon() -> bool:
	if run_over():
		return true
	await clean_up()
	await click_control(_command(CommandButtons.COMMAND_MENU))
	var menu := await _await_dialog(&"menu")
	if menu == null:
		report.gap("mouse: abandon", "the Menu button opened no escape menu")
		return await super.abandon()
	await wait_real(GRACE)
	await click_control(menu.button_node(&"abandon"))
	var confirm := await _await_dialog(&"abandon")
	if confirm == null:
		report.gap("mouse: abandon", "Abandon run opened no confirmation")
		await clean_up()
		return await super.abandon()
	await wait_real(GRACE)
	var hold_button := confirm.button_node(&"abandon")
	if hold_button.hold_seconds > 0.0:
		await hold_click(center_of(hold_button), hold_button.hold_seconds + 0.3)
		report.count(&"mouse:hold_abandon")
	else:
		await click_control(hold_button)
	report.count(&"mouse:abandon")
	return await until(run_over, 5.0)


# --- free commands -----------------------------------------------------------------------------------------------


## The Stats button, the attribute's + stepper, Apply.
func allocate(attribute: StringName) -> bool:
	var before := run.profile.skill_points
	var window := await _open_tab(&"stats")
	if window == null:
		report.gap("mouse: allocate", "the Stats button opened no Stats tab")
		return await super.allocate(attribute)
	var tab := window.stats_tab()
	var plus := _stepper(tab, StatTooltips.ATTRIBUTES.find(attribute), true)
	var apply := _button_with_text(tab, "Apply")
	if plus == null or apply == null:
		report.gap("mouse: allocate", "no + stepper or Apply on screen")
		await _close_windows()
		return await super.allocate(attribute)
	await click_control(plus)
	await click_control(apply)
	await _close_windows()
	if run.profile.skill_points < before:
		report.count(&"mouse:allocate")
		return true
	report.gap("mouse: allocate", "+ and Apply spent no point")
	return await super.allocate(attribute)


## The Bag's Sort button.
func bag_sort() -> bool:
	var window := await _open_tab(&"bag")
	var sort := _button_with_text(window.bag_tab(), "Sort") if window != null else null
	if sort == null:
		report.gap("mouse: bag_sort", "no Sort button on screen")
		await _close_windows()
		return await super.bag_sort()
	await click_control(sort)
	await _close_windows()
	report.count(&"mouse:bag_sort")
	return true


## The bag slot's context menu Split…, then the quantity picker's OK.
func bag_split(slot: int) -> bool:
	var stacks := run.player.inventory.stacks().size()
	var window := await _open_tab(&"bag")
	if window == null:
		return false
	await click_control(window.bag_tab().grid().slot(slot), MOUSE_BUTTON_RIGHT)
	if not await _menu_click("Split…"):
		report.gap("mouse: bag_split", "the bag slot's menu had no Split…")
		await clean_up()
		return false
	await _answer_picker()
	await _close_windows()
	if run.player.inventory.stacks().size() > stacks:
		report.count(&"mouse:bag_split")
		return true
	report.gap("mouse: bag_split", "Split… and OK split nothing")
	return false


## A drag from one bag slot to another (6.6: move, merge or swap).
func bag_move(from_slot: int, to_slot: int) -> bool:
	var before := str(run.player.inventory.to_records())
	var window := await _open_tab(&"bag")
	if window == null:
		return false
	var grid := window.bag_tab().grid()
	await drag(center_of(grid.slot(from_slot)), center_of(grid.slot(to_slot)))
	await _close_windows()
	if str(run.player.inventory.to_records()) != before:
		report.count(&"mouse:bag_drag")
		return true
	report.gap("mouse: bag_move", "a drag between bag slots moved nothing")
	return false


## A click on the bag stack in the Stash tab moves it across.
func stash_deposit(slot: int) -> bool:
	return await _stash_click(SlotPayload.KIND_BAG, slot, &"stash_deposit")


## A click on the stash stack moves it into the bag.
func stash_withdraw(slot: int) -> bool:
	return await _stash_click(SlotPayload.KIND_STASH, slot, &"stash_withdraw")


## The Stash tab's Deposit all button.
func stash_deposit_all() -> bool:
	var window := await _open_tab(&"stash")
	var button_node := _button_with_text(window.stash_tab(), "Deposit all") if window != null else null
	if button_node == null:
		report.gap("mouse: stash_deposit_all", "no Deposit all button on screen")
		await _close_windows()
		return false
	await click_control(button_node)
	await _close_windows()
	report.count(&"mouse:deposit_all")
	return true


func _stash_click(grid: StringName, slot: int, kind: StringName) -> bool:
	var before := str(run.stash.to_records())
	var window := await _open_tab(&"stash")
	if window == null:
		report.gap("mouse: %s" % kind, "the Stash tab is not on screen")
		return false
	var tab := window.stash_tab()
	var view := tab.stash_grid().slot(slot) if grid == SlotPayload.KIND_STASH else tab.bag_grid().slot(slot)
	var stack := run.stash.stack_at(slot) if grid == SlotPayload.KIND_STASH else run.player.inventory.stack_at(slot)
	if stack != null and stack.count > 1 and _rng.chance(0.3):
		# Shift+click moves some (the quantity picker, 4.12).
		await click_control(view, MOUSE_BUTTON_LEFT, true)
		await _answer_picker()
		report.count(&"mouse:stash_shift_click")
	else:
		await click_control(view)
	await _close_windows()
	if str(run.stash.to_records()) != before:
		report.count(StringName("mouse:%s" % kind))
		return true
	return false


# --- the other actions of 6.2 -------------------------------------------------------------------------------------


## Shift+click on the Wait slot; waits until resting stops.
func rest() -> StringName:
	await clean_up()
	var before := round_index()
	begin_watch()
	await click_control(ctx.hud.hotbar().wait_control(), MOUSE_BUTTON_LEFT, true)
	if not await until(func() -> bool: return round_index() > before or not _refusal.is_empty(), 1.0):
		end_watch()
		return NOTHING
	end_watch()
	await settle(30.0)
	report.count(&"mouse:rest")
	return DONE if round_index() > before else REFUSED


## Travels to [param cell] through way [param way] (TRAVEL_BY_OVERLAY, TRAVEL_BY_CELL, TRAVEL_BY_MINIMAP; -1: the
## run's first travel takes the overlay, later ones are drawn among the three): a click on the map overlay (4.15), a
## click on a distant cell (6.5: the goal itself when it is on screen, else the farthest cell of its path that is), or
## a click on the minimap; a way that cannot show the goal falls to the next. Then waits until the travel stops; the
## way is counted ("mouse:map_travel", "mouse:travel_click", "mouse:minimap_travel") once the travel played a round. A
## click on the map overlay must reach the overlay only: a world command submitted in the same frame (a step, an
## attack, an opened chest, a second travel) is flagged.
func travel(cell: Vector2i, target_id: int, act_on_arrival: bool, way: int = -1) -> StringName:
	await clean_up()
	var before := round_index()
	var choice := way % 3 if way >= 0 else TRAVEL_BY_OVERLAY
	if way < 0:
		# The path most likely to leak a click (4.15) first; later ones drawn among the three ways.
		var roll := _rng.next_float() if _map_travelled else 1.0
		choice = TRAVEL_BY_CELL if roll < 0.5 else (TRAVEL_BY_MINIMAP if roll < 0.75 else TRAVEL_BY_OVERLAY)
	_map_travelled = true
	var tally := &""
	if choice == TRAVEL_BY_CELL:
		var goal := await _on_screen_goal(cell)
		if goal != DungeonView.NO_CELL and await click_cell(goal, MOUSE_BUTTON_LEFT,
				not act_on_arrival or goal != cell):
			tally = &"mouse:travel_click"
		else:
			choice = TRAVEL_BY_MINIMAP
	if choice == TRAVEL_BY_MINIMAP:
		if await _minimap_click(cell):
			tally = &"mouse:minimap_travel"
		else:
			choice = TRAVEL_BY_OVERLAY
	if choice == TRAVEL_BY_OVERLAY:
		if not await _map_overlay_click(cell):
			report.gap("mouse: travel", "cell %s could not be clicked on the map overlay" % cell)
			await clean_up()
			return await super.travel(cell, target_id, act_on_arrival)
		tally = &"mouse:map_travel"
	await settle(30.0)
	if round_index() <= before:
		return NOTHING
	report.count(tally)
	return DONE


# The cell a click travels toward [param cell] by (6.5): the cell itself when a click reaches it, else the farthest
# cell of the travel path a click reaches, two or more cells from the hero (NO_CELL when none).
func _on_screen_goal(cell: Vector2i) -> Vector2i:
	await camera_still()
	if not alive():
		return DungeonView.NO_CELL
	if Dir8.chebyshev(run.player.cell, cell) >= 2 and await reaches_map(cell_point(cell)):
		return cell
	var path := run.queries.travel_path(cell)
	for i in range(path.size() - 2, -1, -1):
		if Dir8.chebyshev(run.player.cell, path[i]) >= 2 and await reaches_map(cell_point(path[i])):
			return path[i]
	return DungeonView.NO_CELL


# A click on [param cell] of the minimap; false when the minimap does not show it.
func _minimap_click(cell: Vector2i) -> bool:
	var minimap := ctx.hud.sidebar().minimap()
	var local := minimap.map_origin() + (Vector2(cell) + Vector2(0.5, 0.5)) * minimap.pitch()
	if minimap.cell_at(local) != cell:
		return false
	await click(minimap.get_global_transform_with_canvas() * local)
	return true


# The Map button, then a click on [param cell] of the map overlay (it travels there). The click must not reach the
# world under the overlay as well.
func _map_overlay_click(cell: Vector2i) -> bool:
	await click_control(_command(CommandButtons.COMMAND_MAP))
	var overlay := ctx.windows.map_overlay() if alive() else null
	if overlay == null:
		return false
	var map := overlay.get_node("%Map") as Control
	await control_still(map)
	var at := map.get_global_transform_with_canvas() * ((Vector2(cell) + Vector2(0.5, 0.5)) * overlay.pitch())
	# Hovering the cell shows the travel's path (4.15): the steps along it are the overlay's own travel.
	await pointer_to(at)
	var path: Array[Vector2i] = overlay.shown_path() if is_instance_valid(overlay) else []
	path.append(cell)
	# What the click set off: the travel the overlay starts is one travel and its steps along the shown path, and the
	# travel's own stop reasons ("You stop: ..."); anything else (a second travel, another command, a step off the path,
	# a refusal such as "No known path.") came from the world under the overlay.
	var seen := {"travels": 0, "stray": PackedStringArray(), "lines": PackedStringArray()}
	var on_submit := func(action: Action, _result: SubmitResult) -> void:
		if action is MoveAction and path.has((action as MoveAction).to):
			return
		var named := String((action.get_script() as Script).get_global_name())
		if action is MoveAction:
			named += " to %s" % (action as MoveAction).to
		(seen["stray"] as PackedStringArray).append(named)
	var on_travel := func(_mode: StringName) -> void: seen["travels"] = int(seen["travels"]) + 1
	var on_line := func(entry: Dictionary) -> void:
		var text := str(entry.get("text", ""))
		if StringName(str(entry.get("tone", ""))) == DungeonContext.TONE_WARNING and not text.begins_with("You stop:"):
			(seen["lines"] as PackedStringArray).append(text)
	ctx.input.action_submitted.connect(on_submit)
	ctx.travel.travel_started.connect(on_travel)
	ctx.messages.line_added.connect(on_line)
	await click(at)
	if alive():
		ctx.input.action_submitted.disconnect(on_submit)
		ctx.travel.travel_started.disconnect(on_travel)
		ctx.messages.line_added.disconnect(on_line)
	var stray: PackedStringArray = seen["stray"]
	var lines: PackedStringArray = seen["lines"]
	if int(seen["travels"]) > 1 or not stray.is_empty() or not lines.is_empty():
		flag("the click that chose %s on the map overlay also reached the world under it: %d travels, other commands %s,"
				% [cell, seen["travels"], stray] + " lines %s" % [lines])
	return true


## Run has no mouse path (UI_DESIGN 6.2 lists none): recorded, and run by the api door.
func run_toward(direction: Vector2i) -> StringName:
	report.gap("mouse: run", "no mouse path (UI_DESIGN 6.2 lists none for Run)")
	return await super.run_toward(direction)


## Hovering cells (the world tooltip, the hint chip, the path preview: the mouse's look, 7.12) and the wheel over the
## sidebar log (the extras run with no hostile in view; the In-view row is [method look_nearest]'s).
func look() -> bool:
	await clean_up()
	var hero := run.player.cell
	for d: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-1, -1)]:
		await pointer_to(cell_point(hero + d))
	await wait_real(0.1)
	report.count(&"mouse:hover")
	var log_view := ctx.hud.sidebar().log_view()
	if log_view != null and log_view.is_visible_in_tree():
		var at := center_of(log_view)
		await pointer_to(at)
		await button(at, MOUSE_BUTTON_WHEEL_UP, true)
		await button(at, MOUSE_BUTTON_WHEEL_UP, false)
		await button(at, MOUSE_BUTTON_WHEEL_DOWN, true)
		await button(at, MOUSE_BUTTON_WHEEL_DOWN, false)
		report.count(&"mouse:log_wheel")
	return true


## Whether the hero's own cell holds something a left click acts on (UI_DESIGN 6.5: a pile picks up, the stairs go
## down, the exit door opens the leave dialog), as WorldInput.act_on_cell reads it; else a click there does nothing.
static func own_cell_acts(p_run: RunSession) -> bool:
	if p_run == null or p_run.player == null or p_run.queries == null:
		return false
	for e: Entity in p_run.queries.perceived_at(p_run.player.cell):
		if e.is_pile() or e.is_feature():
			return true
	return false


## The mouse leaves look mode by a left click on a map cell, which ends it and then acts on that cell
## (LookMode.handle_input); the hero's own cell is the only cell where that click does nothing, and only when no pile,
## stairs or exit door lies there ([method own_cell_acts]). Elsewhere the look waits for another moment.
func can_look_nearest() -> bool:
	return alive() and not own_cell_acts(run)


## A click on the nearest hostile's In-view row (6.2 "Look at the nearest enemy": look mode on it), left by a click on
## the hero's own cell (6.5: nothing happens there, look mode ends). Not played (false, no gap) while the own cell holds
## a pile, the stairs or the exit door ([method can_look_nearest]: that click would pick up, go down or open the leave
## dialog). A row that starts no look mode, an own-cell click that does not end it, or one that played a turn or opened
## a modal is a gap (the modal is closed).
func look_nearest() -> bool:
	await clean_up()
	if not alive():
		return false
	if not can_look_nearest():
		trace("look_nearest not played: a click on the hero's own cell %s would act" % run.player.cell)
		return false
	var order := LookMode.hostile_order(run)
	var rows := ctx.hud.in_view().rows()
	if order.is_empty() or rows.is_empty() or not rows[0].is_visible_in_tree():
		return false
	var before := round_index()
	await click_control(rows[0])
	if not alive() or not ctx.look.is_active():
		report.gap("mouse: look_nearest", "a click on an In-view row started no look mode")
		return false
	await click_cell(run.player.cell)
	if not alive():
		return false
	if ctx.look.is_active():
		report.gap("mouse: look_nearest", "a click on the hero's own cell did not end look mode")
		ctx.look.end_look()
		return false
	if round_index() != before or Overlay.has_modal():
		var top := Overlay.top_modal()
		report.gap("mouse: look_nearest", "the click on the hero's own cell %s that ended look mode %s" % [
			run.player.cell, "played a turn" if round_index() != before else "opened %s" % (
				describe_control(top) if top != null else "a modal")])
		await clean_up()
		return false
	report.count(&"mouse:row_look")
	return true


## The hotbar slot dragged off the bar (6.6: the binding is removed), then the skill's row dragged from the Skills tab
## back onto that slot.
func hotbar_binding() -> bool:
	var pick := hotbar_pick()
	if pick.is_empty():
		return false
	var index: int = pick["index"]
	var skill: SkillDef = pick["skill"]
	await clean_up()
	var bar := ctx.hud.hotbar()
	await drag(center_of(bar.slot_control(index)), ctx.map_area_rect().get_center())
	var removed := ctx.hotbar.is_empty(index)
	var window := await _open_tab(&"skills")
	var row := window.skills_tab().listed_skills().find(skill) if window != null else -1
	if row >= 0:
		await drag(center_of(window.skills_tab().row_view(row)), center_of(bar.slot_control(index)))
	var back := ctx.hotbar.skill_at(index, run) == skill
	await _close_windows()
	if removed and back:
		report.count(&"mouse:hotbar_binding")
		return true
	report.gap("mouse: hotbar_binding", "dragging slot %d off the bar %s %s, dragging its Skills row back %s" % [
		index + 1, "removed" if removed else "kept", skill.id, "bound it" if back else "did not bind it"])
	if not back:
		ctx.hotbar.assign(index, HotbarModel.KIND_SKILL, String(skill.id))
	return false


## A click on the distant stairs: travel there, then go down (the descend prompt's Go down).
func descend_far() -> StringName:
	var stairs := run.queries.known_interactable(Enums.InteractKind.STAIRS_DOWN)
	if stairs == null:
		return NOTHING
	await clean_up()
	var floor_before := run.floor_index
	if not await click_cell(stairs.cell):
		return NOTHING
	var prompt := await settle_or_dialog(&"descend", 30.0)
	if prompt != null:
		report.count(&"descend_prompt")
		await wait_real(GRACE)
		await click_control(prompt.button_node(&"down"))
	await settle(30.0)
	report.count(&"mouse:descend_far")
	return DONE if run_over() or run.floor_index != floor_before else NOTHING


## A click on the distant exit door: travel there, then the leave dialog's Leave.
func leave_far() -> bool:
	var door := run.queries.known_interactable(Enums.InteractKind.EXIT)
	if door == null:
		return false
	await clean_up()
	if not await click_cell(door.cell):
		return false
	var dialog := await settle_or_dialog(&"leave", 30.0)
	if dialog == null:
		return run_over()
	await wait_real(GRACE)
	await click_control(dialog.button_node(&"leave"))
	report.count(&"mouse:leave_far")
	return await until(run_over, 5.0)


## A click on a distant visible hostile (6.5): travel next to it, then attack; waits until the travel stops. DONE when
## a round resolved.
func attack_far(target_id: int) -> StringName:
	var target := run.registry.get_entity(target_id)
	if target == null or not target.is_alive():
		return NOTHING
	await clean_up()
	var before := round_index()
	if not await click_cell(target.cell):
		return NOTHING
	await settle(30.0)
	report.count(&"mouse:travel_attack")
	return DONE if round_index() > before else NOTHING


## A double-click on the nearest hostile's In-view row opens Inspect; its close button closes it.
func inspect() -> bool:
	await clean_up()
	var rows := ctx.hud.in_view().rows()
	if rows.is_empty():
		return false
	await double_click_control(rows[0])
	var window := ctx.windows.inspect() if alive() else null
	var ok := window != null and window.is_open()
	if ok:
		await click_control(_close_button(window))
		report.count(&"mouse:inspect")
	return ok and not window.is_open()


## The Map button opens the map; a right click closes it.
func toggle_map() -> bool:
	await clean_up()
	await click_control(_command(CommandButtons.COMMAND_MAP))
	var ok := alive() and ctx.windows.is_map_open()
	if ok:
		await click(ctx.map_area_rect().get_center(), MOUSE_BUTTON_RIGHT)
		report.count(&"mouse:map")
		if Overlay.is_context_menu_open():
			flag("the right click that closed the map overlay also opened the world's context menu under it"
					+ " (UI_DESIGN 6.7: a modal consumes the right click)")
			Overlay.close_context_menu()
	return ok and not ctx.windows.is_map_open()


## The log's "+" opens the Messages window; its close button closes it.
func messages() -> bool:
	await clean_up()
	await click_control(ctx.hud.sidebar().log_view().plus_button())
	var window := ctx.windows.messages() if alive() else null
	var ok := window != null and window.is_open()
	if ok:
		await click_control(_close_button(window))
		report.count(&"mouse:messages")
	return ok and not window.is_open()


## Menu, Help and controls, its close button, Resume.
func help() -> bool:
	await clean_up()
	await click_control(_command(CommandButtons.COMMAND_MENU))
	var menu := await _await_dialog(&"menu")
	if menu == null:
		return false
	await wait_real(GRACE)
	await click_control(menu.button_node(&"help"))
	var ok := Overlay.top_modal() is HelpOverlay
	if ok:
		await click_control((Overlay.top_modal() as HelpOverlay).close_button())
	menu = ctx.dialogs.dialog_of(&"menu") if alive() else null
	if menu != null:
		await wait_real(GRACE)
		await click_control(menu.button_node(&"resume"))
	report.count(&"mouse:help")
	return ok and not Overlay.has_modal()


## The danger map has no mouse path (UI_DESIGN 6.2 lists none).
func danger_map() -> bool:
	report.gap("mouse: danger_map", "no mouse path (UI_DESIGN 6.2 lists none for the danger map)")
	return await super.danger_map()


## The Menu button, then Resume.
func escape_menu() -> bool:
	await clean_up()
	await click_control(_command(CommandButtons.COMMAND_MENU))
	var menu := await _await_dialog(&"menu")
	if menu == null:
		return false
	await wait_real(GRACE)
	await click_control(menu.button_node(&"resume"))
	report.count(&"mouse:escape_menu")
	return await until(func() -> bool: return alive() and ctx.dialogs.dialog_of(&"menu") == null, 1.0)


# --- windows ------------------------------------------------------------------------------------------------------


# The Character window showing [param tab], opened by its command button (the Stash tab by its tab title), or null.
func _open_tab(tab: StringName) -> CharacterWindow:
	var window := ctx.windows.character()
	for _i in 4:
		if not alive():
			return null
		if window.is_open() and window.current_tab() == tab:
			return window
		if tab == &"stash":
			if not window.is_stash_available():
				return null
			if not window.is_open():
				await click_control(_command(CommandButtons.COMMAND_BAG))
				continue
			var index := CharacterWindow.TAB_ORDER.find(&"stash")
			var bar := window.tabs
			await click(bar.get_global_transform_with_canvas() * bar.get_tab_rect(index).get_center())
			report.count(&"mouse:stash_tab")
		else:
			var command := {&"bag": CommandButtons.COMMAND_BAG, &"stats": CommandButtons.COMMAND_STATS,
				&"skills": CommandButtons.COMMAND_SKILLS}
			await click_control(_command(command[tab]))
			if alive() and window.is_open() and window.current_tab() == tab:
				# 6.2 "Bag / Stats / Skills": the command button opened its tab.
				report.count(StringName("mouse:window_%s" % tab))
	return window if window.is_open() and window.current_tab() == tab else null


# Closes every open window by its close button (the mouse's way to put them away).
func _close_windows() -> void:
	if not alive():
		return
	for _i in 4:
		var open := ctx.windows.open_windows()
		if open.is_empty():
			return
		var close := _close_button(open[0])
		if close == null:
			open[0].close()
		else:
			await click_control(close)


func _command(command: StringName) -> Control:
	return ctx.hud.sidebar().commands().button(command)


# The context menu's row whose text is [param text], clicked.
func _menu_click(text: String) -> bool:
	var menu := Overlay.menu()
	if not await until(func() -> bool: return menu.is_open(), 0.5):
		return false
	for row: Button in menu.row_buttons(0):
		if _text_of(row) == text and not row.disabled:
			await click_control(row)
			report.count(&"mouse:context_menu")
			return true
	await click(Vector2(2, 2))
	return false


# The visible Button under [param root] whose text (or a Label child's) is [param text], or null.
static func _button_with_text(root: Node, text: String) -> Button:
	if root == null:
		return null
	for node: Node in root.find_children("*", "Button", true, false):
		var found := node as Button
		if found.is_visible_in_tree() and _text_of(found) == text:
			return found
	return null


static func _text_of(row: Button) -> String:
	if not row.text.is_empty():
		return row.text
	for node: Node in row.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.text.is_empty():
			return label.text
	return ""


# The window's close button (GameWindow's WindowCloseButton), or null.
static func _close_button(window: Control) -> Button:
	if window == null:
		return null
	for node: Node in window.find_children("*", "Button", true, false):
		var found := node as Button
		if found.theme_type_variation == &"WindowCloseButton" and found.is_visible_in_tree():
			return found
	return null


# The Stats tab's − or + stepper of attribute row [param row]: the text-less buttons on that row, left to right.
static func _stepper(tab: StatsTab, row: int, plus: bool) -> Button:
	var y := StatsTab.ATTRIBUTE_Y + StatsTab.ATTRIBUTE_PITCH * row
	var found: Array[Button] = []
	for node: Node in tab.find_children("*", "Button", true, false):
		var candidate := node as Button
		if candidate.is_visible_in_tree() and candidate.text.is_empty() and absf(candidate.position.y - y) < 2.0:
			found.append(candidate)
	found.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	if found.size() < 2:
		return null
	return found[found.size() - 1] if plus else found[found.size() - 2]
