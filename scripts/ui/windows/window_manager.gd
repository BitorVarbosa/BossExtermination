class_name WindowManager
extends CanvasLayer
## The dungeon's windows on CanvasLayer 20 (UI_DESIGN 2.4, 3.8, 4.7, 4.8, 7.1, 7.10; DECISIONS U7, G24): the Character
## window in the RIGHT dock, Inspect and Messages in the LEFT dock (one window per dock; both only while the free rect
## stays at least 80 px wide), and the map overlay and the verb prompts on the Overlay's modal stack. It owns the free
## rect the camera and the HUD follow, the targeting hide and restore and the stash session's tab; the InputRouter (M15)
## owns which window has the keyboard. Root of scenes/ui/windows/windows.tscn, instanced by dungeon.tscn as Windows.
##
## Windows show the simulation's state at idle (FILE_MANIFEST contract 7): a change the round causes (a pickup, a
## drink, a stash session that opens or ends) waits for the replay to catch up (ReplayPlayer.caught_up), while the
## windows' own free commands refresh at once. A window dragged out of its dock keeps its place and never changes the
## free rect.

## Proposed: The free rect (canvas coordinates) changed because a docked window opened or closed (3.8); DungeonScene
## forwards it to the CameraRig and the HUD.
signal free_rect_changed(rect: Rect2)

## Proposed: The Character window's Bag tab.
const TAB_BAG := &"bag"

## Proposed: The Stats tab.
const TAB_STATS := &"stats"

## Proposed: The Skills tab.
const TAB_SKILLS := &"skills"

## Proposed: The Stash tab (only during a stash session).
const TAB_STASH := &"stash"

## The toast when a stash session ends (4.12).
const STASH_CLOSED_TEXT := "Stash closed: you walked away."

var _ctx: DungeonContext = null
var _free_rect: Rect2 = Rect2()
var _hidden: Array[DungeonWindow] = []
var _hidden_states: Dictionary = {}
var _hidden_owner: DungeonWindow = null
var _map_overlay: MapOverlay = null
var _verb_prompt: VerbPrompt = null
var _dirty: bool = false
var _refresh_queued: bool = false
var _stash_events: Array[bool] = []
var _stash_opened_window: bool = false
var _tab_before_stash: StringName = TAB_BAG
# The use cue of the action being submitted (use_cue, read before it ran), played once the core accepts it.
var _submitting_cue: StringName = &""


func _ready() -> void:
	get_viewport().size_changed.connect(_on_canvas_resized)
	map_area().resized.connect(_on_map_area_resized)
	for window: DungeonWindow in _windows():
		window.opened.connect(_on_window_opened.bind(window))
		window.closed.connect(_on_window_closed.bind(window))
		window.docked_changed.connect(_on_docked_changed)
		window.focus_requested.connect(_on_focus_requested.bind(window))
	character().tab_changed.connect(_on_character_tab_changed)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_on_canvas_resized()


## Proposed: Binds every window and follows RunSession.stash_changed (the Stash tab, 4.12).
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	for window: DungeonWindow in _windows():
		window.bind(ctx)
	var run := ctx.run
	if run != null:
		run.stash_changed.connect(_on_stash_changed)
		run.profile_changed.connect(_on_model_changed)
		run.round_resolved.connect(_on_round_resolved)
		var hero := run.player
		if hero != null:
			if hero.inventory != null:
				hero.inventory.changed.connect(_on_model_changed)
			if hero.equipment != null:
				hero.equipment.changed.connect(_on_model_changed)
			if hero.skills != null:
				hero.skills.available_changed.connect(_on_model_changed)
				hero.skills.basic_changed.connect(_on_model_changed)
			if hero.conditions != null:
				hero.conditions.changed.connect(_on_model_changed)
			if hero.stats != null:
				hero.stats.changed.connect(_on_model_changed)
		if run.stash != null:
			run.stash.changed.connect(_on_model_changed)
		character().set_stash_available(run.stash_open)
	if ctx.replay != null:
		if ctx.replay.has_signal(&"caught_up"):
			ctx.replay.caught_up.connect(_on_caught_up)
		else:
			ctx.replay.batch_finished.connect(_on_caught_up)
		ctx.replay.event_played.connect(_on_event_played)
	if ctx.look != null:
		ctx.look.look_moved.connect(_on_look_moved)
	if ctx.input != null and not ctx.input.action_submitted.is_connected(_on_action_submitted):
		ctx.input.action_submitted.connect(_on_action_submitted)
	if ctx.input != null and ctx.input.has_signal(&"action_submitting") \
			and not ctx.input.is_connected(&"action_submitting", _on_action_submitting):
		ctx.input.connect(&"action_submitting", _on_action_submitting)
	_update_free_rect(true)


## Proposed: The I / C / S keys ([param by_key] true) and the sidebar buttons (false), per the table of 4.8. While
## aiming, the aim is cancelled first (every window command does so: [method leave_targeting]).
func toggle_character(tab: StringName, by_key: bool) -> void:
	leave_targeting()
	var window := character()
	if tab == TAB_STASH and not window.is_stash_available():
		tab = TAB_BAG
	if not window.is_open():
		open_character(tab, by_key)
		return
	var focused := _keyboard_owner() == window
	if by_key:
		if not focused:
			window.show_tab(tab)
			_give_keyboard(window)
		elif window.current_tab() != tab:
			window.show_tab(tab)
		else:
			window.close()
		return
	if window.current_tab() == tab:
		window.close()
	else:
		window.show_tab(tab)


## Proposed: Opens the Character window on [param tab], giving it the keyboard when [param focus]. During a stash
## session a closed window opened on the Stash tab (a bump, the free show of the open stash chest, the HUD chip) counts
## as opened by the stash: it closes when the session ends (4.12).
func open_character(tab: StringName, focus: bool) -> void:
	leave_targeting()
	var window := character()
	if tab == TAB_STASH:
		window.show_member(0)
	window.show_tab(tab)
	_open(window, focus)


## Proposed addition (UI_DESIGN 13.12, 13.13): opens the Character window on the guild member [param member_id] (F3…F5,
## a party frame's click) with the keyboard; 0 shows the hero.
func open_member(member_id: int) -> void:
	leave_targeting()
	var window := character()
	window.show_member(member_id)
	if not window.is_open():
		_open(window, true)
	else:
		_give_keyboard(window)


## Proposed: The Character window.
func character() -> CharacterWindow:
	return get_node("%Character") as CharacterWindow


## Proposed: Inspects [param entity_id] in the LEFT dock (v, an In-view double-click, a context entry; 4.13).
func open_inspect(entity_id: int, focus: bool) -> void:
	leave_targeting()
	var window := inspect()
	window.inspect(entity_id)
	_open(window, focus)


## Proposed: The Inspect window.
func inspect() -> InspectWindow:
	return get_node("%Inspect") as InspectWindow


## Addition: the Messages window.
func messages() -> MessagesWindow:
	return get_node("%Messages") as MessagesWindow


## Proposed: Opens or closes the Messages window (P, the log's "+"; 4.14).
func toggle_messages(by_key: bool) -> void:
	leave_targeting()
	var window := messages()
	if not window.is_open():
		_open(window, by_key)
		window.scroll_to_end()
	elif by_key and _keyboard_owner() != window:
		_give_keyboard(window)
	else:
		window.close()


## Proposed: Opens or closes the map overlay (M, the Map button; 4.15).
func toggle_map() -> void:
	if is_map_open():
		_map_overlay.close_overlay()
		return
	if _ctx == null:
		return
	leave_targeting()
	if _ctx.replay != null and _ctx.replay.is_busy():
		_ctx.replay.skip_to_end()
	_map_overlay = MapOverlay.open_modal(_ctx)
	_map_overlay.closed.connect(_on_map_closed)
	_map_overlay.travel_chosen.connect(_on_travel_chosen)


## Proposed: Whether the map overlay is open.
func is_map_open() -> bool:
	return _map_overlay != null and is_instance_valid(_map_overlay)


## Addition: the open map overlay, or null.
func map_overlay() -> MapOverlay:
	return _map_overlay if is_map_open() else null


## Proposed: The verb prompt of [param verb], an InputMap action (quaff, read, apply, wear, take_off, drop; 4.19); false
## after the "You have nothing to drink." toast when nothing matches.
func open_verb_prompt(verb: StringName) -> bool:
	if _verb_prompt != null and is_instance_valid(_verb_prompt):
		_verb_prompt.close_prompt()
	_verb_prompt = VerbPrompt.open_for(_ctx, verb)
	return _verb_prompt != null


## Addition: the open verb prompt, or null.
func verb_prompt() -> VerbPrompt:
	return _verb_prompt if _verb_prompt != null and is_instance_valid(_verb_prompt) else null


## Proposed: Closes the most recently raised window (Esc while the world has the keyboard, 6.7 state 9); false when none
## is open.
func close_most_recent() -> bool:
	var area := map_area()
	for i in range(area.get_child_count() - 1, -1, -1):
		var window := area.get_child(i) as DungeonWindow
		if window != null and window.visible:
			window.close()
			return true
	return false


## Proposed: Whether a window is open.
func any_open() -> bool:
	for window: DungeonWindow in _windows():
		if window.is_open():
			return true
	return false


## Proposed: The open windows in Tab order: the RIGHT dock, the LEFT dock, then undocked windows in raise order (6.1).
func open_windows() -> Array[DungeonWindow]:
	var docked_right: Array[DungeonWindow] = []
	var docked_left: Array[DungeonWindow] = []
	var undocked: Array[DungeonWindow] = []
	var area := map_area()
	for i in area.get_child_count():
		var window := area.get_child(i) as DungeonWindow
		if window == null or not window.visible:
			continue
		if window.undocked:
			undocked.append(window)
		elif window.dock == GameWindow.Dock.RIGHT:
			docked_right.append(window)
		else:
			docked_left.append(window)
	var out: Array[DungeonWindow] = []
	out.append_array(docked_right)
	out.append_array(docked_left)
	out.append_array(undocked)
	return out


## Proposed: Saves and hides every open window (GameWindow.suspend: open state, tab, position, scroll, cursor and
## keyboard owner kept; 7.1 step 4). The free rect does not change, so the camera does not move.
func hide_for_targeting() -> void:
	if not _hidden.is_empty():
		return
	_hidden_owner = _keyboard_owner()
	for window: DungeonWindow in _windows():
		if window.visible:
			_hidden_states[window] = window.save_state()
			window.suspend()
			_hidden.append(window)


## Proposed: Brings the hidden windows back with a 0.06 s fade and restores the keyboard owner (Targeting calls it after
## the cast's replay, or at once on a cancel; 7.10). Addition: [param fade] false brings them back at once (a
## cancelled aim, 7.10 "the windows come back at once").
func restore_after_targeting(fade: bool = true) -> void:
	var owner_window := _hidden_owner
	for window: DungeonWindow in _hidden:
		if window.is_suspended():
			window.resume(fade)
			window.restore_state(_hidden_states.get(window, {}))
			window.refresh()
	_hidden.clear()
	_hidden_states.clear()
	_hidden_owner = null
	if owner_window != null and owner_window.visible:
		_give_keyboard(owner_window)
	_update_free_rect()


## Addition: whether windows are hidden for targeting.
func is_hidden_for_targeting() -> bool:
	return not _hidden.is_empty()


## Addition: a window command while aiming (a command button, the log's "+", an In-view double-click, a window key the
## router let through) cancels the aim first, free, and the hidden windows come back at once (7.10, like a lost
## context); during a cast's replay the hidden windows come back first. So no window ever opens over the aim, and the
## free rect never changes because of targeting (3.8, 3.9).
func leave_targeting() -> void:
	if _ctx != null and _ctx.targeting != null and _ctx.targeting.is_active():
		_ctx.targeting.cancel()
	if is_hidden_for_targeting():
		restore_after_targeting(false)


## Proposed: The current free rect in canvas coordinates.
func free_rect() -> Rect2:
	return _free_rect


## Proposed: The map-area Control the windows live in (their drag and clamp bounds).
func map_area() -> Control:
	return get_node("%MapArea") as Control


## Proposed: Refreshes every open window from the run.
func refresh_all() -> void:
	_dirty = false
	for window: DungeonWindow in _windows():
		if window.is_open():
			window.refresh()


# --- Docks and the free rect (3.8) ---------------------------------------------------------------------------------


func _windows() -> Array[DungeonWindow]:
	var out: Array[DungeonWindow] = [character(), inspect(), messages()]
	return out


# Opens [param window] and applies the dock rules: one window per dock (the other LEFT window closes), and both docks
# only while the free rect stays 80 px wide (else the other dock's window closes). Undocked windows are left alone.
func _open(window: DungeonWindow, focus: bool) -> void:
	window.open()
	_apply_dock_rules(window)
	if focus:
		_give_keyboard(window)
	_update_free_rect()


func _apply_dock_rules(window: DungeonWindow) -> void:
	if window.undocked or not window.is_open():
		return
	for other: DungeonWindow in _windows():
		if other == window or not other.is_open() or other.undocked:
			continue
		if other.dock == window.dock:
			other.close()
			continue
		var left_width := window.window_size.x if window.dock == GameWindow.Dock.LEFT else other.window_size.x
		var right_width := window.window_size.x if window.dock == GameWindow.Dock.RIGHT else other.window_size.x
		if not WindowDocks.can_coexist(map_area().size.x, left_width, right_width):
			other.close()


func _update_free_rect(force: bool = false) -> void:
	var area := map_area()
	var left_width := 0.0
	var right_width := 0.0
	for window: DungeonWindow in _windows():
		if not window.is_open() or window.undocked:
			continue
		if window.dock == GameWindow.Dock.LEFT:
			left_width = window.window_size.x
		elif window.dock == GameWindow.Dock.RIGHT:
			right_width = window.window_size.x
	var rect := WindowDocks.free_rect(Rect2(area.global_position, area.size), left_width, right_width)
	if force or rect != _free_rect:
		_free_rect = rect
		free_rect_changed.emit(rect)


func _on_canvas_resized() -> void:
	inspect().fit_canvas()
	messages().fit_canvas()
	_update_free_rect()


# The map area changed size (a canvas or factor change, an OS window resize): the dock rules hold again (3.8: both
# docks only while the free rect stays 80 px wide; at 800×450 every LEFT window is exclusive with the Character
# window), so a shrink closes the LEFT window rather than leaving the two overlapping.
func _on_map_area_resized() -> void:
	enforce_docks()


## Addition: re-applies the dock rules to the open docked windows (after the map area changed size): when the LEFT
## and RIGHT windows no longer leave an 80-px free rect, the LEFT one closes; then the free rect is updated.
func enforce_docks() -> void:
	var left: DungeonWindow = null
	var right: DungeonWindow = null
	for window: DungeonWindow in _windows():
		if not window.is_open() or window.undocked:
			continue
		if window.dock == GameWindow.Dock.LEFT:
			left = window
		else:
			right = window
	if left != null and right != null \
			and not WindowDocks.can_coexist(map_area().size.x, left.window_size.x, right.window_size.x):
		left.close()
	_update_free_rect()


func _on_setting_changed(key: StringName) -> void:
	if not DungeonWindow.is_controls_key(key):
		return
	for window: DungeonWindow in _windows():
		window.refresh_key_texts()
	if is_map_open():
		_map_overlay.refresh_key_texts()


func _on_window_opened(window: DungeonWindow) -> void:
	Audio.play(&"ui_open")
	# 4.12: a window that opens on the Stash tab was opened by the stash, whoever asked (the bump at caught-up,
	# WorldInput.show_open_stash, the HUD chip, a toggle onto the Stash tab): the session's end closes it.
	var shown := character()
	if window == shown and shown.current_tab() == TAB_STASH and shown.is_stash_available():
		_stash_opened_window = true
	window.refresh()
	_update_free_rect()


func _on_window_closed(window: DungeonWindow) -> void:
	Audio.play(&"ui_close")
	if _keyboard_owner() == window:
		_give_keyboard(null)
	if window == character():
		var bag := character().bag_tab()
		if bag != null:
			bag.remember_items()
		_stash_opened_window = false
		for tab: CharacterTab in [character().bag_tab(), character().stats_tab(), character().skills_tab(),
				character().stash_tab()]:
			if tab != null:
				tab.on_hidden()
	_update_free_rect()


## Addition (DECISIONS JU5; UI_DESIGN 32.2 "Use"): the world cue of the hero's [param action] on the items of
## [param run], read before the action runs (the item is still in the bag): drink for a potion drunk, read_scroll for
## a scroll or a book read, equip_weapon or equip_armour for a weapon or an armour put on from the bag; empty for any
## other action, and when that cue has no sound yet (the caller then keeps ui_equip for an equip).
static func use_cue(run: RunSession, action: Action) -> StringName:
	if run == null or run.player == null or run.player.inventory == null:
		return &""
	var bag := run.player.inventory
	var cue := &""
	if action is UseItemAction:
		var stack := bag.stack_at(bag.find_uid((action as UseItemAction).stack_uid))
		var def := stack.def if stack != null else null
		match ItemUse.verb(def):
			"Drink":
				cue = &"drink"
			"Read":
				cue = &"read_scroll"
			"Equip":
				cue = _equip_cue(def)
	elif action is EquipAction and (action as EquipAction).from_slot < 0:
		var stack := bag.stack_at(bag.find_uid((action as EquipAction).stack_uid))
		cue = _equip_cue(stack.def if stack != null else null)
	if cue == &"":
		return cue
	var cue_def := Audio.cue_def(cue)
	return cue if cue_def != null and not cue_def.is_silent() else &""


# The equip cue of [param def]: a weapon's or an armour's, else none (rings and amulets keep ui_equip).
static func _equip_cue(def: ItemDef) -> StringName:
	if def == null:
		return &""
	if def.category == Enums.ItemCategory.WEAPON:
		return &"equip_weapon"
	if ReplayCues.item_kind_of(def) == ReplayCues.ITEM_ARMOUR:
		return &"equip_armour"
	return &""


func _on_action_submitting(action: Action) -> void:
	_submitting_cue = use_cue(_ctx.run if _ctx != null else null, action)


# UI_DESIGN 8.6 (P7): ui_equip sounds when the core accepts an equip, an unequip or a move between hands or rings,
# whatever surface asked for it (the bag, the paperdoll, a drag, the w and t prompts, a buffered command when it runs).
# A refusal already sounds ui_error through DungeonContext.reject. Addition (JU5): a weapon or an armour put on plays
# its world cue instead, a potion drunk or a scroll read its own (use_cue, read as the action was submitted).
func _on_action_submitted(action: Action, result: SubmitResult) -> void:
	var cue := _submitting_cue
	_submitting_cue = &""
	if result == null or not result.accepted:
		return
	if cue != &"":
		Audio.play(cue)
	elif action is EquipAction or action is UnequipAction:
		Audio.play(&"ui_equip")


func _on_docked_changed(_docked: bool) -> void:
	_update_free_rect()


func _on_character_tab_changed(tab: StringName) -> void:
	# The tab a session's end returns to (4.12) is the one shown just before the Stash tab, however the window reached
	# the Stash tab (a bump, a free show, Ctrl+Tab, a click on the tab bar): every other tab shown is remembered.
	if tab != TAB_STASH:
		_tab_before_stash = tab
	_apply_dock_rules(character())
	_update_free_rect()


func _on_focus_requested(window: DungeonWindow) -> void:
	_give_keyboard(window)


func _give_keyboard(window: DungeonWindow) -> void:
	if _ctx != null and _ctx.router != null:
		_ctx.router.set_keyboard_owner(window)


func _keyboard_owner() -> DungeonWindow:
	if _ctx != null and _ctx.router != null:
		return _ctx.router.keyboard_owner()
	return null


# --- Refresh at idle (contract 7) ----------------------------------------------------------------------------------


func _on_model_changed() -> void:
	if _round_in_flight():
		_dirty = true
		return
	if not _refresh_queued:
		_refresh_queued = true
		_refresh_later.call_deferred()


func _refresh_later() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	if _round_in_flight():
		_dirty = true
		return
	refresh_all()


func _round_in_flight() -> bool:
	if _ctx == null or _ctx.run == null:
		return false
	if _ctx.run.turns != null and _ctx.run.turns.phase == Enums.TurnPhase.RESOLVING:
		return true
	return _ctx.replay != null and (_ctx.replay.is_busy() or _ctx.replay.pending_batches() > 0)


# Without a replay (tests, a scene without one) a resolved round is shown at once.
# Fix (milestone 26, the user's report of 2026-11-13): with a replay, a shown member page or Skills tab is refreshed
# once the round has been shown, as a model change would be ([method _round_dependent_shown]).
func _on_round_resolved(_batch: VisualBatch) -> void:
	if _ctx == null or _ctx.replay == null:
		_apply_stash_events()
		refresh_all()
		return
	if _round_dependent_shown():
		_on_model_changed()


# True when the Character window shows what changes every round without a signal of the hero's: a member's page (its
# health, mana, cooldowns, distance and request, DECISIONS MS7) or the Skills tab (its cooldown chips count down).
func _round_dependent_shown() -> bool:
	var window := character()
	if window == null or not window.is_open():
		return false
	return window.shown_member() != 0 or window.current_tab() == TAB_SKILLS


func _on_caught_up() -> void:
	_apply_stash_events()
	if _dirty:
		refresh_all()
	inspect().on_caught_up()


func _on_event_played(ev: VisualEvent) -> void:
	inspect().on_event_played(ev)
	# 4.22 step 6: at the replayed level-up, an open Stats tab shows its new points and pulses its [+] buttons.
	if ev != null and ev.kind == Enums.VisualKind.LEVEL_UP and character().visible \
			and character().current_tab() == TAB_STATS:
		character().stats_tab().pulse_points()


func _on_look_moved(_cell: Vector2i, entity_id: int) -> void:
	if entity_id != 0 and inspect().is_open() and inspect().visible:
		inspect().inspect(entity_id)


# --- The stash session (4.12, G24) ---------------------------------------------------------------------------------


func _on_stash_changed(open: bool) -> void:
	_stash_events.append(open)
	if not _round_in_flight():
		_apply_stash_events()


func _apply_stash_events() -> void:
	if _stash_events.is_empty() or _ctx == null or _ctx.run == null:
		return
	_stash_events.clear()
	var open := _ctx.run.stash_open
	var window := character()
	if open:
		# Every bump shows the stash again (RunSession.open_stash emits on each one): the window opens on the Stash tab,
		# or switches to it.
		var first := not window.is_stash_available()
		window.set_stash_available(true)
		var by_key := _ctx.input != null and _ctx.input.last_request_by_key()
		# The tab to return to is tracked by _on_character_tab_changed, and a window opened here on the Stash tab is
		# marked as the stash's by _on_window_opened.
		if window.is_open():
			window.show_tab(TAB_STASH)
			if by_key:
				_give_keyboard(window)
		else:
			open_character(TAB_STASH, by_key)
		if first and _ctx.tips != null:
			_ctx.tips.show_tip(Tips.TIP_FIRST_STASH)
		return
	if not window.is_stash_available():
		return
	var showing := window.is_open() and window.current_tab() == TAB_STASH
	# set_stash_available(false) moves a window off the Stash tab to Bag, which _on_character_tab_changed records:
	# read the tab to return to first.
	var back := _tab_before_stash
	window.set_stash_available(false)
	if showing:
		if _stash_opened_window:
			window.close()
		else:
			window.show_tab(back)
	_stash_opened_window = false
	if _ctx.run.player != null and _ctx.run.player.is_alive():
		_ctx.toast(STASH_CLOSED_TEXT, &"info")


func _on_map_closed() -> void:
	_map_overlay = null


func _on_travel_chosen(cell: Vector2i) -> void:
	if _ctx != null and _ctx.travel != null:
		_ctx.travel.travel_to(cell)
