extends Node
## The Overlay autoload (scene res://scenes/ui/overlay/overlay.tscn; ARCHITECTURE §8, §10.1, §16; UI_DESIGN 2.4):
## everything that must draw above the HUD and the windows, on CanvasLayers of its own, so every screen shares one
## tooltip, one context menu, one modal stack, one toast stack and one cursor: Tooltips (layer 30), Context menus
## (40), Modal (50), Toasts (60, above modals so a save error stays readable) and Cursor (70: the drag ghost and the
## hint chip). Every layer root is a full-rect Control that ignores the mouse; only the menu catcher and the modal
## scrim stop it.
##
## API:
## - Tooltips (UI_DESIGN 5): [method show_tooltip], [method hide_tooltip], [method refresh_tooltip] with owner tokens,
##   [method hide_all_tooltips], [method block_tooltips].
## - Context menus (4.23): [method context_menu], [method close_context_menu].
## - Modals (4.25): one stack, [method push_modal] / [method pop_modal]; [method dialog] builds a GameDialog from a
##   DialogSpec; [method quantity_picker]. Pushing a modal hides tooltips, closes the context menu and cancels a drag.
## - Toasts (4.21): [method toast] with merging; [method set_toast_region].
## - Cursor (12.1): [method set_world_cursor], [method show_hint], [method hide_hint].
## - Drags (6.6): [method begin_drag_ghost], [method end_drag_ghost] (ended automatically when a drag ends),
##   [method drags_allowed], [method block_drags]; Esc or a right click cancels a drag. A cancel is told apart from a
##   release over nothing: [method drag_was_cancelled] and [member SlotPayload.cancelled]; a target that refused the
##   payload under the pointer is recorded in [member SlotPayload.refused_by].
## - [method handle_input] lets the InputRouter (M15) route an event through the modal, the menu and the drag at its
##   priority, and [method owns_input] says when nothing below may see an event; [method reset] closes everything.
##
## Modals belong to the scene that pushed them: a scene change pops (and frees) the modals of the old scene only, and
## cancels a drag in progress. A canvas resize closes the context menu (it was placed for the old canvas).

## Emitted when the modal stack changed (a push or a pop); [param top] is the new top modal, or null.
signal modal_changed(top: Control)
## Emitted when the context menu closed.
signal context_menu_closed

## The project theme, applied to the layers explicitly while gui/theme/custom is not set.
const THEME_PATH := "res://ui/theme/game_theme.tres"
## CanvasLayer of the tooltips (UI_DESIGN 2.4).
const LAYER_TOOLTIPS := 30
## CanvasLayer of the context menu and its catcher.
const LAYER_MENUS := 40
## CanvasLayer of the modal stack.
const LAYER_MODAL := 50
## CanvasLayer of the toasts.
const LAYER_TOASTS := 60
## CanvasLayer of the drag ghost and the hint chip.
const LAYER_CURSOR := 70
## Seconds of the scrim fade-in (UI_DESIGN 8.4).
const SCRIM_FADE := 0.10

const _SCENE_META := &"_overlay_scene"

@onready var _tooltip_root: Control = %TooltipRoot
@onready var _menu_root: Control = %MenuRoot
@onready var _modal_root: Control = %ModalRoot
@onready var _toast_root: Control = %ToastRoot
@onready var _cursor_root: Control = %CursorRoot

var _presenter: TooltipPresenter
var _menu: ContextMenu
var _toasts: ToastStack
var _ghost: DragGhost
var _hint: HintChip
var _scrim: Panel
var _scrim_area: Panel
var _modals: Array[Control] = []
var _modal_scrims: Dictionary = {}
var _modal_scrim_rects: Dictionary = {}
var _modal_focus: Dictionary = {}
var _centered: Dictionary = {}
var _exit_hooks: Dictionary = {}
var _modal_region: Rect2 = Rect2()
var _drag_blocks: Dictionary = {}
var _world_kind: StringName = &"arrow"
var _applied_kind: StringName = &""
# Milestone 20 step 6: the KILL hover and when it started (UI_DESIGN 32.7).
var _kill: bool = false
var _kill_since: float = 0.0
var _factor: int = 1
var _cursors_enabled: bool = false
var _drag_cancelled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_theme_fallback()
	warm_theme_fonts()
	# Milestone 18 step 3 (UI_DESIGN 31.3): every separator the tree adds draws its brass diamond in its middle.
	get_tree().node_added.connect(func(node: Node) -> void: RuleOrnament.dress(node))
	# Milestone 20 step 1 (UI_DESIGN 32.2): every button, tab bar and text field the tree adds gets the framework's
	# interface cues (hover, checkbox flips, typing).
	get_tree().node_added.connect(func(node: Node) -> void: UiSounds.dress(node))
	# Milestone 20 step 6 (UI_DESIGN 32.6): every button's content presses 1 px while held.
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is Button:
			UiMotion.press(node as Button))
	_presenter = TooltipPresenter.new()
	_tooltip_root.add_child(_presenter)
	_menu = ContextMenu.new()
	_menu.closed.connect(_on_menu_closed)
	_menu_root.add_child(_menu)
	_scrim = Panel.new()
	_scrim.name = "Scrim"
	_scrim.theme_type_variation = &"ModalScrim"
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	# Wheel events stop here too: by default a STOP control lets scroll events through to _unhandled_input.
	_scrim.mouse_force_pass_scroll_events = false
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.visible = false
	_modal_root.add_child(_scrim)
	# The darkened part of a scrim limited to a rect (the map overlay over the map area only, UI_DESIGN 4.15); the
	# full-rect scrim around it is then clear but still takes the mouse.
	_scrim_area = Panel.new()
	_scrim_area.name = "ScrimArea"
	_scrim_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim_area.visible = false
	_scrim.add_child(_scrim_area)
	_toasts = ToastStack.new()
	_toast_root.add_child(_toasts)
	_ghost = DragGhost.new()
	_cursor_root.add_child(_ghost)
	_hint = HintChip.new()
	_cursor_root.add_child(_hint)
	get_tree().scene_changed.connect(_on_scene_changed)
	get_viewport().size_changed.connect(_on_canvas_resized)
	DisplayScale.scale_changed.connect(_on_scale_changed)
	_factor = maxi(1, DisplayScale.current_factor)
	_install_cursors()


# --- Tooltips ------------------------------------------------------------------------------------------------------


## Shows [param content] for [param tip_owner] (a Control, an entity view or a stable key such as an entity id) after
## the tooltip delay, or at once when [param immediate] (a keyboard cursor) or during a warm sweep. Ignored while a
## modal is open (modal content never shows tooltips, UI_DESIGN 2.4) or tooltips are blocked.
func show_tooltip(tip_owner: Variant, content: TooltipContent, immediate: bool = false) -> void:
	if has_modal():
		return
	_presenter.request(tip_owner, content, immediate)


## Hides [param tip_owner]'s tooltip; another owner's tooltip is left alone (owner tokens).
func hide_tooltip(tip_owner: Variant) -> void:
	_presenter.hide_for(tip_owner)


## Rebuilds [param tip_owner]'s visible tooltip with [param content] (its model changed).
func refresh_tooltip(tip_owner: Variant, content: TooltipContent) -> void:
	_presenter.refresh(tip_owner, content)


## Hides any tooltip, whoever owns it.
func hide_all_tooltips() -> void:
	_presenter.hide_now()


## Blocks tooltips for [param reason] (targeting; a replay with [param world_only]) until unblocked.
func block_tooltips(reason: StringName, blocked: bool, world_only: bool = false) -> void:
	_presenter.block(reason, blocked, world_only)


## Whether [param tip_owner]'s tooltip is shown or waits for its delay: refreshing anyone else's tooltip would build a
## content the presenter throws away (SlotView.refresh_tooltip asks this first).
func is_tooltip_owner(tip_owner: Variant) -> bool:
	return _presenter.owns(tip_owner)


## The tooltip presenter (tests, the gallery).
func tooltips() -> TooltipPresenter:
	return _presenter


# --- Context menu --------------------------------------------------------------------------------------------------


## Opens a context menu of [param entries] ([code]{text, hint, callback, disabled, submenu, default, separator}[/code])
## at [param at] (canvas coordinates). It closes on an outside press (consumed), Esc, when an entry runs, when
## [param menu_owner] is freed or hidden, and when the canvas changes size. Keyboard openers (Shift+Enter, Menu, Enter
## on gold or a gemstone) pass [param select_default] so the default entry starts selected and Enter runs it; a menu
## opened by the pointer starts with nothing selected. Ignored while a modal is open.
func context_menu(at: Vector2, entries: Array[Dictionary], menu_owner: Object = null,
		select_default: bool = false) -> void:
	if has_modal() or entries.is_empty():
		return
	hide_all_tooltips()
	_hint.visible = false
	_menu.open(at, entries, menu_owner, select_default)
	_menu.set_meta(_SCENE_META, _scene_id())


## Closes the context menu.
func close_context_menu() -> void:
	_menu.close()


## Whether the context menu is open.
func is_context_menu_open() -> bool:
	return _menu.is_open()


## The context menu (tests, the gallery).
func menu() -> ContextMenu:
	return _menu


# --- Modals --------------------------------------------------------------------------------------------------------


## Puts [param control] on top of the modal stack, over a scrim of the variation [param scrim] (ModalScrim,
## ModalScrimDark; [code]&""[/code] = a clear scrim that still takes the mouse). When [param centered], the control is
## kept centred in the modal region. A non-empty [param scrim_rect] (canvas coordinates) limits the darkening to that
## rect (the map overlay darkens the map area only and leaves the sidebar readable, UI_DESIGN 4.15); the rest of the
## canvas stays clear but still takes the mouse. Pushing an already stacked control raises it. Only the top modal can
## take the keyboard focus: the modals under it are excluded from focus navigation until they are on top again.
func push_modal(control: Control, scrim: StringName = &"ModalScrim", centered: bool = true,
		scrim_rect: Rect2 = Rect2()) -> void:
	if control == null:
		return
	close_context_menu()
	hide_all_tooltips()
	_cancel_drag()
	_hint.visible = false
	var raised := _modals.has(control)
	if raised:
		_modals.erase(control)
	else:
		var focus := get_viewport().gui_get_focus_owner()
		_modal_focus[control] = weakref(focus) if focus != null else null
		control.set_meta(_SCENE_META, _scene_id())
	_modal_scrims[control] = scrim
	_modal_scrim_rects[control] = scrim_rect
	if control.get_parent() != _modal_root:
		if control.get_parent() != null:
			control.get_parent().remove_child(control)
		_modal_root.add_child(control)
	_modals.append(control)
	if not _exit_hooks.has(control):
		var hook := _on_modal_exiting.bind(control)
		_exit_hooks[control] = hook
		control.tree_exiting.connect(hook)
	if centered and not _centered.has(control):
		var recenter := _center.bind(control)
		_centered[control] = recenter
		control.minimum_size_changed.connect(recenter)
	if centered:
		_center(control)
		_center_later.call_deferred(weakref(control))
	_restack()
	# Milestone 20 step 6 (UI_DESIGN 32.6): a new modal pops up from 4 px below as it fades in (its drawing only: its
	# buttons take clicks and keys at once); the scrim keeps its own fade. Milestone 21 step 1 (UI_DESIGN 33.2): the pop
	# is a SNAP spring from 4 px; the 0.08 s fade stays (Interface motion Off: the fade alone).
	if not raised:
		UiMotion.fade_in(control, UiMotion.DIALOG_POP)
		UiMotion.spring_in(control, Vector2(0, UiMotion.DIALOG_RISE))
	modal_changed.emit(control)


## Removes [param control] from the modal stack (it leaves the Modal layer but is not freed: the caller owns it). The
## focus it took is given back to what had it before.
func pop_modal(control: Control) -> void:
	_remove_modal(control, true)


func _remove_modal(control: Control, detach: bool) -> void:
	if control == null or not _modals.has(control):
		return
	_modals.erase(control)
	var focus_ref: WeakRef = _modal_focus.get(control)
	_modal_focus.erase(control)
	_modal_scrims.erase(control)
	_modal_scrim_rects.erase(control)
	# Focus works again in the popped control (its owner may reuse it) and, at once, in the new top modal: the focus
	# given back below may lie inside it, and a control excluded from focus cannot grab it.
	control.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var new_top := top_modal()
	if new_top != null:
		new_top.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _centered.has(control):
		var recenter: Callable = _centered[control]
		_centered.erase(control)
		if control.minimum_size_changed.is_connected(recenter):
			control.minimum_size_changed.disconnect(recenter)
	if _exit_hooks.has(control):
		var hook: Callable = _exit_hooks[control]
		_exit_hooks.erase(control)
		if control.tree_exiting.is_connected(hook):
			control.tree_exiting.disconnect(hook)
	if detach and control.get_parent() == _modal_root:
		_modal_root.remove_child(control)
	if detach:
		_restack()
	else:
		# The modal root is busy removing the freed modal: reorder once it is done.
		_restack.call_deferred()
	if focus_ref != null:
		var previous := focus_ref.get_ref() as Control
		if previous != null and previous.is_inside_tree() and previous.is_visible_in_tree():
			previous.grab_focus()
	modal_changed.emit(top_modal())


## The top modal, or null.
func top_modal() -> Control:
	return _modals.back() if not _modals.is_empty() else null


## Whether a modal is open.
func has_modal() -> bool:
	return not _modals.is_empty()


## The modal stack, bottom first.
func modals() -> Array[Control]:
	return _modals.duplicate()


## The area modals are centred in (the map area in the dungeon); empty = the canvas.
func set_modal_region(region: Rect2) -> void:
	_modal_region = region
	_recenter_modals()


## Opens a modal dialog built from [param spec] and returns it (set_busy, set_error, close). It closes itself when a
## closing button runs; the Overlay then pops and frees it.
func dialog(spec: DialogSpec) -> GameDialog:
	var view := GameDialog.new(spec)
	view.closed.connect(_on_dialog_closed.bind(view))
	push_modal(view, spec.scrim)
	return view


## Opens the quantity picker for a stack of [param max_count] and calls [param callback] with the chosen count.
## [param options]: [code]title[/code], [code]initial[/code], [code]min[/code], [code]icon[/code], [code]label[/code],
## [code]total[/code] (the whole stack when [param max_count] is less, a split: "max 2 (1 stays)", [Max End]),
## [code]on_cancel[/code] (a Callable without arguments). Returns the picker.
func quantity_picker(max_count: int, callback: Callable, options: Dictionary = {}) -> QuantityPicker:
	var picker := QuantityPicker.new(max_count, options)
	var on_cancel: Callable = options.get("on_cancel", Callable())
	picker.finished.connect(_on_picker_finished.bind(picker, callback, on_cancel))
	push_modal(picker)
	return picker


# --- Toasts --------------------------------------------------------------------------------------------------------


## Shows a toast; [param tone] is [code]&"info"[/code], [code]&"success"[/code], [code]&"warning"[/code] (rejections),
## [code]&"danger"[/code] (errors), [code]&"tip"[/code] or [code]&"system"[/code]. An identical toast merges ("×2").
func toast(text: String, tone: StringName = &"info") -> void:
	if text.is_empty():
		return
	_toasts.push(text, tone)


## The area toasts centre in, the bottom toast on its bottom edge (the dungeon's free rect above the feature chip);
## empty = the canvas.
func set_toast_region(region: Rect2) -> void:
	_toasts.region = region


## Removes every toast.
func clear_toasts() -> void:
	_toasts.clear()


## The toast stack (tests, the gallery).
func toast_stack() -> ToastStack:
	return _toasts


# --- Cursor --------------------------------------------------------------------------------------------------------


## Sets the cursor shown over the map ([code]&"move"[/code], [code]&"attack"[/code], [code]&"interact"[/code],
## [code]&"pickup"[/code], [code]&"descend"[/code], [code]&"exit"[/code], [code]&"look"[/code],
## [code]&"blocked"[/code], [code]&"target"[/code], [code]&"target_invalid"[/code]; anything else is the arrow).
## Over UI controls the arrow shows whatever the world kind is. Addition (milestone 20 step 6; UI_DESIGN 32.7):
## [param kill] marks an attack the hover chip calls KILL: the attack cursor then alternates with its brighter frame
## every UiCursors.KILL_PERIOD s, from the moment the KILL hover starts (held on the bright frame by Reduce flashing
## and UiMotion.motion_held).
func set_world_cursor(kind: StringName, kill: bool = false) -> void:
	_world_kind = kind if UiCursors.is_world_kind(kind) else &"arrow"
	var killing := kill and _world_kind == &"attack"
	if killing and not _kill:
		_kill_since = UiMotion.now()
	_kill = killing
	_update_cursor()


## The world cursor kind last set.
func world_cursor() -> StringName:
	return _world_kind


## Addition (milestone 20 step 6): whether the attack cursor shows the KILL alternation.
func is_kill_cursor() -> bool:
	return _kill


## Addition (milestone 20 step 6; UI_DESIGN 32.7): the cursor image shown now ([code]UiCursors[/code] kind or frame):
## the arrow over a control, else the world kind; the KILL frame of the alternation over a KILL attack; the pressed
## arrow while a mouse button is held over the arrow. [param pressed] overrides the mouse state (-1 reads it; tests
## pass 0 or 1) and [param time_s] the clock (a negative value reads UiMotion.now()).
func cursor_image_name(pressed: int = -1, time_s: float = -1.0) -> StringName:
	var hovered := get_viewport().gui_get_hovered_control() if is_inside_tree() else null
	var kind := _world_kind if hovered == null else &"arrow"
	if kind == &"attack" and _kill:
		var now := time_s if time_s >= 0.0 else UiMotion.now()
		return UiCursors.kill_frame(now - _kill_since, UiMotion.reduce_flashing() or UiMotion.motion_held)
	if kind == &"arrow":
		var held := pressed == 1 if pressed >= 0 else (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
				or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
		if held:
			return &"arrow_pressed"
	return kind


## Shows the hint chip with [param text] beside the pointer, inside [param bounds] (the map area; empty = canvas).
func show_hint(text: String, bounds: Rect2 = Rect2()) -> void:
	if has_modal():
		return
	_hint.show_text(text, bounds)


## Hides the hint chip.
func hide_hint() -> void:
	_hint.visible = false


## The hint chip (tests, the gallery).
func hint_chip() -> HintChip:
	return _hint


# --- Drags ---------------------------------------------------------------------------------------------------------


## Shows the drag ghost: [param texture] at 85 % alpha with [param count_text], following the pointer.
func begin_drag_ghost(texture: Texture2D, count_text: String = "") -> void:
	hide_all_tooltips()
	close_context_menu()
	_ghost.begin(texture, count_text)


## Hides the drag ghost.
func end_drag_ghost() -> void:
	_ghost.end()


## The drag ghost (tests, the gallery).
func drag_ghost() -> DragGhost:
	return _ghost


## Whether drags may start: no modal is open and nobody blocks them (targeting blocks them, UI_DESIGN 6.6).
func drags_allowed() -> bool:
	return _modals.is_empty() and _drag_blocks.is_empty()


## Whether the last drag was cancelled (Esc, a right click, a modal pushed, a drag block, a scene change) rather than
## released: true from the cancel until the next drag starts, so drag sources and targets can read it in their
## NOTIFICATION_DRAG_END (the Overlay, an autoload, sees the notification before them). A cancelled SlotPayload also
## has [member SlotPayload.cancelled] set.
func drag_was_cancelled() -> bool:
	return _drag_cancelled


## Blocks drags for [param reason] while [param blocked].
func block_drags(reason: StringName, blocked: bool) -> void:
	if blocked:
		_drag_blocks[reason] = true
		_cancel_drag()
	else:
		_drag_blocks.erase(reason)


# --- Input ---------------------------------------------------------------------------------------------------------


## Routes [param event] through the drag, the top modal and the context menu (UI_DESIGN 6.7 states 1-3); returns true
## when one of them consumed it. The contract for the InputRouter (M15), which calls this first, in _input:
## - true: mark the event handled.
## - false while [method owns_input] is true (a modal is open): stop routing. Do not offer the event to any lower
##   priority, in _input or in _unhandled_input, and do not mark it handled: Godot's GUI focus delivers it to the
##   modal (Enter to the focused dialog button, digits to the quantity picker's field, arrows and Tab between
##   buttons), and nothing below the modal may see it ("the modal's keys only").
## - During a drag (state 3): Esc and a right press cancel it (true); every other key and every press of another
##   button is consumed and ignored (true); mouse motion and the left button return false and must reach the GUI
##   untouched (they move and drop the drag).
## - false while only the context menu is open: the menu took its keys (Up/Down/Enter/Right/Left/Esc) already; other
##   keys may go on to the lower priorities (an outside press is consumed by the menu's catcher in the GUI phase).
func handle_input(event: InputEvent) -> bool:
	if _drag_cancel(event):
		return true
	if is_inside_tree() and get_viewport().gui_is_dragging():
		if event is InputEventKey:
			return true
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
			return true
		return false
	var top := top_modal()
	if top != null:
		if top.has_method(&"handle_input"):
			return bool(top.call(&"handle_input", event))
		return false
	if _menu.is_open():
		return _menu.handle_input(event)
	return false


## Whether nothing below the Overlay may see input now: a modal is open (state 1 of UI_DESIGN 6.7: the modal's keys
## only) or a drag is in progress (state 3). The InputRouter stops at the Overlay while this is true (see
## [method handle_input]). The context menu is not included: keys it does not use may still reach the router.
func owns_input() -> bool:
	return has_modal() or (is_inside_tree() and get_viewport().gui_is_dragging())


func _input(event: InputEvent) -> void:
	if _drag_cancel(event):
		get_viewport().set_input_as_handled()
		return
	_forget_refusal(event)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_DRAG_BEGIN:
			_drag_cancelled = false
			hide_all_tooltips()
			close_context_menu()
			if _hint != null:
				_hint.visible = false
		NOTIFICATION_DRAG_END:
			if _ghost != null:
				_ghost.end()


func _process(_delta: float) -> void:
	_update_cursor()
	_update_scrim_cursor()


## Cancels a drag, closes the context menu, hides tooltips, the ghost and the hint, pops and frees every modal, lifts
## every block, and with [param with_toasts] removes the toasts (tests; a dungeon left in a hurry).
func reset(with_toasts: bool = true) -> void:
	_cancel_drag()
	close_context_menu()
	hide_all_tooltips()
	_ghost.end()
	_hint.visible = false
	for modal: Control in _modals.duplicate():
		pop_modal(modal)
		modal.queue_free()
	_drag_blocks.clear()
	_drag_cancelled = false
	_presenter.reset()
	_modal_region = Rect2()
	_toasts.region = Rect2()
	_world_kind = &"arrow"
	_kill = false
	if with_toasts:
		_toasts.clear()


## Addition (phase C1, GDD §17.6): the theme's vector fonts (Doto and Handjet, variable) set up each weight and size and
## draw its glyphs the first time they are used, which takes milliseconds on a slow machine; this shapes printable ASCII
## once with every font and size the project theme names, at boot, so the first floating number, tooltip or chip does
## not hitch (and the replay's stacking, which reads the clock between two texts, is not stretched). Returns how many
## (font, size) pairs it warmed.
static func warm_theme_fonts() -> int:
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return 0
	var sample := ""
	for code in range(32, 127):
		sample += String.chr(code)
	var warmed := {}
	for type: StringName in theme.get_type_list():
		for item: StringName in theme.get_font_list(type):
			var size_item := StringName(String(item).replace("font", "font_size"))
			if not theme.has_font_size(size_item, type):
				size_item = &"font_size"
			var font_size := theme.get_font_size(size_item, type) if theme.has_font_size(size_item, type) \
					else theme.default_font_size
			var font := theme.get_font(item, type)
			if font == null:
				continue
			var key := "%d:%d" % [font.get_instance_id(), font_size]
			if warmed.has(key):
				continue
			warmed[key] = true
			font.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	return warmed.size()


# --- Internals -----------------------------------------------------------------------------------------------------


func _apply_theme_fallback() -> void:
	if not str(ProjectSettings.get_setting("gui/theme/custom", "")).is_empty():
		return
	if not ResourceLoader.exists(THEME_PATH):
		return
	var game_theme := load(THEME_PATH) as Theme
	for root: Control in [_tooltip_root, _menu_root, _modal_root, _toast_root, _cursor_root]:
		root.theme = game_theme


func _restack() -> void:
	if _modals.is_empty():
		_scrim.visible = false
		return
	var top: Control = _modals.back()
	var variation: StringName = _modal_scrims.get(top, &"ModalScrim")
	if variation == &"":
		variation = &"ModalScrimClear"
	var area: Rect2 = _modal_scrim_rects.get(top, Rect2())
	if area.has_area():
		_scrim.theme_type_variation = &"ModalScrimClear"
		_scrim_area.theme_type_variation = variation
		_scrim_area.position = area.position
		_scrim_area.size = area.size
		_scrim_area.visible = true
	else:
		_scrim.theme_type_variation = variation
		_scrim_area.visible = false
	for modal: Control in _modals:
		_modal_root.move_child(modal, -1)
		# Only the top modal takes the focus: Tab or a focus neighbour must never reach a covered dialog's buttons.
		modal.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if modal == top \
				else Control.FOCUS_BEHAVIOR_DISABLED
	_modal_root.move_child(_scrim, _modal_root.get_child_count() - 2)
	if not _scrim.visible:
		_scrim.visible = true
		UiMotion.fade_in(_scrim, SCRIM_FADE)


func _center(control: Control) -> void:
	if not is_instance_valid(control) or not _centered.has(control) or not control.is_inside_tree():
		return
	var region := _modal_region if _modal_region.has_area() else _modal_root.get_viewport_rect()
	control.reset_size()
	var panel_size := control.get_combined_minimum_size()
	control.size = panel_size
	control.position = (region.position + (region.size - panel_size) / 2.0).floor()


## Centres a modal again once its first layout settled (a frame later), unless it was freed meanwhile.
func _center_later(ref: WeakRef) -> void:
	var control := ref.get_ref() as Control
	if control != null:
		_center(control)


func _recenter_modals() -> void:
	for modal: Control in _modals:
		_center(modal)


func _cancel_drag() -> void:
	var viewport := get_viewport()
	if viewport != null and viewport.gui_is_dragging():
		# Recorded before the cancel: Godot ends a cancelled drag like a release over nothing (drag_successful false).
		_drag_cancelled = true
		var data: Variant = viewport.gui_get_drag_data()
		if data is SlotPayload:
			(data as SlotPayload).cancelled = true
		viewport.gui_cancel_drag()
	if _ghost != null:
		_ghost.end()


## Clears a payload's refusal before the GUI looks under the pointer again on a drag motion: the target under the
## pointer then sets it anew in its _can_drop_data (and again at the release), so at the drop it names the refusing
## target, if any, and a refusal left behind when the pointer moved off that target is gone.
func _forget_refusal(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion):
		return
	var viewport := get_viewport()
	if viewport == null or not viewport.gui_is_dragging():
		return
	var data: Variant = viewport.gui_get_drag_data()
	if data is SlotPayload:
		(data as SlotPayload).refused_by = null
		(data as SlotPayload).refused_reason = ""


func _drag_cancel(event: InputEvent) -> bool:
	var viewport := get_viewport()
	if viewport == null or not viewport.gui_is_dragging():
		return false
	var cancel := false
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		cancel = event.is_action_pressed(&"ui_cancel")
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		cancel = button.pressed and button.button_index == MOUSE_BUTTON_RIGHT
	if cancel:
		_cancel_drag()
	return cancel


func _scene_id() -> int:
	var scene := get_tree().current_scene
	return scene.get_instance_id() if scene != null else 0


func _on_scene_changed() -> void:
	var current := _scene_id()
	if _menu.is_open() and int(_menu.get_meta(_SCENE_META, 0)) != current:
		close_context_menu()
	hide_all_tooltips()
	_hint.visible = false
	# A drag belongs to the old scene's controls (a death reached while the player drags a bag item).
	_cancel_drag()
	for modal: Control in _modals.duplicate():
		if int(modal.get_meta(_SCENE_META, 0)) != current:
			pop_modal(modal)
			modal.queue_free()


func _on_menu_closed() -> void:
	context_menu_closed.emit()


## A stacked modal left the tree without a pop (freed by its owner): forget it, its parent is removing it already.
func _on_modal_exiting(control: Control) -> void:
	_remove_modal(control, false)


func _on_dialog_closed(_result: StringName, view: GameDialog) -> void:
	pop_modal(view)
	view.queue_free()


func _on_picker_finished(count: int, picker: QuantityPicker, callback: Callable, on_cancel: Callable) -> void:
	pop_modal(picker)
	picker.queue_free()
	if count >= 0:
		if callback.is_valid():
			callback.call(count)
	elif on_cancel.is_valid():
		on_cancel.call()


## The canvas changed size: the context menu was placed for the old canvas (it could end up outside it while its
## catcher still eats the next click), so it closes; modals are centred again.
func _on_canvas_resized() -> void:
	close_context_menu()
	_recenter_modals()


func _on_scale_changed(factor: int) -> void:
	_factor = maxi(1, factor)
	close_context_menu()
	_install_cursors()


## The scrim shows the busy cursor while the top modal is busy (a dialog saving, UI_DESIGN 12.1).
func _update_scrim_cursor() -> void:
	var top := top_modal()
	var busy := top != null and top.has_method(&"is_busy") and bool(top.call(&"is_busy"))
	var shape := Control.CURSOR_BUSY if busy else Control.CURSOR_ARROW
	if _scrim.mouse_default_cursor_shape != shape:
		_scrim.mouse_default_cursor_shape = shape


func _install_cursors() -> void:
	_cursors_enabled = DisplayServer.get_name() != "headless"
	if not _cursors_enabled:
		return
	for kind: StringName in UiCursors.kinds():
		if kind == &"arrow" or UiCursors.is_world_kind(kind):
			continue
		_apply_cursor(kind, UiCursors.shape_for(kind))
	_applied_kind = &""
	_update_cursor()


func _update_cursor() -> void:
	if not _cursors_enabled:
		return
	# Milestone 20 step 6: the image may be a frame (the KILL alternation, the pressed arrow); the ARROW shape's image
	# is swapped only when it changes.
	var image_name := cursor_image_name()
	if image_name == _applied_kind:
		return
	_applied_kind = image_name
	_apply_cursor(image_name, Input.CURSOR_ARROW)


func _apply_cursor(kind: StringName, shape: Input.CursorShape) -> void:
	var image := UiCursors.image_for(kind, _factor)
	if image == null:
		Input.set_custom_mouse_cursor(null, shape)
		return
	Input.set_custom_mouse_cursor(image, shape, UiCursors.hotspot_for(kind, _factor))
