class_name WindowManager
extends CanvasLayer
## The dungeon's windows on CanvasLayer 20 (UI_DESIGN 2.4, 3.8, 4.7, 4.8, 7.1, 7.10; DECISIONS U7, G24): the Character
## window in the RIGHT dock, Inspect and Messages in the LEFT dock (one window per dock; both only while the free rect
## stays at least 80 px wide), and the map overlay and the verb prompts on the Overlay's modal stack. It owns the free
## rect the camera and the HUD follow and the targeting hide and restore (DD's stash session went with the shared stash
## in BE phase A2); the InputRouter (M15)
## owns which window has the keyboard. Root of scenes/ui/windows/windows.tscn, instanced by dungeon.tscn as Windows.
##
## Windows show the simulation's state at idle (FILE_MANIFEST contract 7): a change the round causes (a pickup, a
## drink) waits for the replay to catch up (ReplayPlayer.caught_up), while the
## windows' own free commands refresh at once. A window dragged out of its dock keeps its place and never changes the
## free rect.
##
## BE phase C4 (GDD §15.4, §14.2, §13): the Quest Log in the LEFT dock ([method toggle_quests]), the World Map with its
## Recall mode ([method toggle_map], [method open_map_at], [method open_recall]), the POI dialogs
## ([method interact_poi], [method open_poi]) and the Trade tab (a trader's 1-turn opening adds it to the Character
## window once the round shows; walking away removes it; Esc closes the window, not the session; [method open_trade]
## reopens it free while adjacent). The World Map and the POI dialogs are exclusive windows on the Overlay's modal
## stack (they take every key and click); the tooltip layer lifts over them while they are open.

## Proposed: The free rect (canvas coordinates) changed because a docked window opened or closed (3.8); WorldScene
## forwards it to the CameraRig and the HUD.
signal free_rect_changed(rect: Rect2)

## Proposed: The Character window's Bag tab.
const TAB_BAG := &"bag"

## Proposed: The Stats tab.
const TAB_STATS := &"stats"

## Proposed: The Skills tab.
const TAB_SKILLS := &"skills"

## BE phase C4: the Trade tab (a trader's stall, GDD §15.4).
const TAB_TRADE := &"trade"


var _ctx: WorldContext = null
var _free_rect: Rect2 = Rect2()
var _hidden: Array[DungeonWindow] = []
var _hidden_states: Dictionary = {}
var _hidden_owner: DungeonWindow = null
var _map_overlay: WorldMapWindow = null
var _poi_dialog: PoiDialog = null
var _map_flag: Vector2i = Vector2i(-1, -1)
var _trade_shown: bool = false
var _verb_prompt: VerbPrompt = null
var _dirty: bool = false
var _refresh_queued: bool = false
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


## Proposed: Binds every window and follows the hero's models.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	for window: DungeonWindow in _windows():
		window.bind(ctx)
	var run := ctx.run
	if run != null:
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


## Proposed: Opens the Character window on [param tab], giving it the keyboard when [param focus].
func open_character(tab: StringName, focus: bool) -> void:
	leave_targeting()
	var window := character()
	window.show_tab(tab)
	_open(window, focus)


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


## Proposed: Opens or closes the World Map (M, the MAP button, the minimap; GDD §14.2). Opening is free and skips the
## replay to its end first.
func toggle_map() -> void:
	if is_map_open():
		_map_overlay.close_map()
		return
	_open_map(0)


## BE phase C4: opens the World Map with its cursor on [param cell] (the Quest Log's Show on map, the boss tracker's
## click on the nearest Hunt marker).
func open_map_at(cell: Vector2i) -> void:
	if not is_map_open():
		_open_map(0)
	if is_map_open():
		_map_overlay.view().set_zoom(WorldMapView.Zoom.REGION)
		_map_overlay.view().center_on(cell)
		_map_overlay.view().set_cursor(cell, true)


## BE phase C4 (GDD §14.2 "Recall mode"): opens the World Map in Recall mode for the Scroll of Recall of bag stack
## [param stack_uid]: only the camp and the discovered unscorched fountains can be chosen; the choice reads the scroll
## (1 turn); Esc cancels free. False when the map could not open.
func open_recall(stack_uid: int) -> bool:
	if is_map_open():
		_map_overlay.close_map()
	_open_map(stack_uid)
	return is_map_open()


## BE phase C4: true for an item whose use is the Scroll of Recall's teleport (it opens the World Map's Recall mode
## instead of the world's targeting).
static func is_recall_item(def: ItemDef) -> bool:
	var skill := ItemUse.use_skill_of(def) if def != null else null
	if skill == null:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is RecallEffect:
			return true
	return false


## Proposed: Whether the World Map is open.
func is_map_open() -> bool:
	return _map_overlay != null and is_instance_valid(_map_overlay)


## Addition: the open World Map, or null.
func map_overlay() -> WorldMapWindow:
	return _map_overlay if is_map_open() else null


## Gate C (C3's request, GDD §15.1): whether an exclusive window holds the map area: the World Map or a POI dialog.
## The map-area HUD hides under it and the banners wait.
func is_exclusive_open() -> bool:
	return is_map_open() or poi_dialog() != null


## BE phase C4: the travel flag the World Map placed (Vector2i(-1, -1): none). Seam for C3's `>` (travel_flag).
func map_flag() -> Vector2i:
	return _map_flag


## BE phase C4: places (or clears with (-1, -1)) the travel flag.
func set_map_flag(cell: Vector2i) -> void:
	_map_flag = cell


# --- The Quest Log (GDD §15.4) ----------------------------------------------------------------------------------


## BE phase C4: the Quest Log.
func quests() -> QuestLogWindow:
	return get_node("%Quests") as QuestLogWindow


## BE phase C4: whether the Quest Log is open (C3's QUEST button reads it).
func is_quests_open() -> bool:
	return quests().is_open()


## BE phase C4: opens or closes the Quest Log (L, the QUEST button, a tracker click), the Messages window's rule.
func toggle_quests(by_key: bool = false) -> void:
	leave_targeting()
	var window := quests()
	if not window.is_open():
		_open(window, by_key)
	elif by_key and _keyboard_owner() != window:
		_give_keyboard(window)
	else:
		window.close()


## BE phase C4: opens the Quest Log on quest [param quest_id] (a tracker row's click).
func open_quests(quest_id: StringName = &"", focus: bool = false) -> void:
	leave_targeting()
	var window := quests()
	if not window.is_open():
		_open(window, focus)
	if quest_id != &"":
		window.select(quest_id)


# --- POIs and the Trade tab (GDD §13, §15.4) ---------------------------------------------------------------------


## BE phase C4: the one entry for a POI prop (a bump, E or a click arriving at it; C3's input calls it): its free
## window opens (a quest giver's, a fountain's, a clue site's or the campfire's dialog; a trader's TRADE tab while its
## session is already open), a trader's 1-turn opening act is requested (the tab opens once the round shows), a
## landmark's line or a reach refusal is shown. True when it did something.
func interact_poi(prop_id: int) -> bool:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null or session.hunt == null:
		return false
	var how := session.poi_interaction(prop_id)
	if how.is_empty():
		return false
	var reason := str(how.get("reason", ""))
	var window: StringName = how.get("window", &"")
	if not reason.is_empty() and window != &"trade":
		_ctx.reject(reason)
		return true
	if window == &"trade":
		if bool(how.get("free", false)):
			return open_trade()
		var action: Action = how.get("action")
		if not reason.is_empty() or action == null:
			_ctx.reject(reason if not reason.is_empty() else Pois.NOWHERE_REASON)
			return true
		if _ctx.input != null:
			_ctx.input.request_action(action)
		return true
	if window == &"":
		return false
	open_poi(prop_id, window)
	return true


## BE phase C4: opens the dialog [param window] (&"quest", &"fountain", &"clue", &"camp") of POI prop [param prop_id]
## (free). The replay is skipped first, so the dialog shows the round's end.
func open_poi(prop_id: int, window: StringName) -> PoiDialog:
	if _ctx == null:
		return null
	leave_targeting()
	if _ctx.replay != null and _ctx.replay.is_busy():
		_ctx.replay.skip_to_end()
	if poi_dialog() != null:
		_poi_dialog.close_dialog()
	_poi_dialog = PoiDialog.open_for(_ctx, prop_id, window)
	_poi_dialog.closed.connect(_on_poi_closed)
	Audio.play(&"ui_open")
	return _poi_dialog


## BE phase C4: the open POI dialog, or null.
func poi_dialog() -> PoiDialog:
	if _poi_dialog == null or not is_instance_valid(_poi_dialog) or _poi_dialog.is_queued_for_deletion():
		return null
	return _poi_dialog


## BE phase C4: shows the Trade tab while a trade session is open (reopening the window is free while adjacent,
## GDD §4.2); false when no session is open.
func open_trade() -> bool:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null or session.hunt == null or not session.hunt.trade.is_active():
		return false
	if not session.hunt.trade.window_open:
		var reason := session.trade_reopen()
		if not reason.is_empty():
			_ctx.reject(reason)
			return false
	leave_targeting()
	var window := character()
	# Gate D (GDD §16.13, D2's request): the TRADE tab appearing sounds trade_open.
	if not window.is_trading():
		HuntMoments.play_cue(&"trade_open")
	window.begin_trade(true)
	_open(window, true)
	_trade_shown = true
	window.refresh()
	return true


## BE phase C4: follows the trade session after a shown round: a session that opened shows the TRADE tab, one that
## ended (the hero walked away) removes it.
func sync_trade() -> void:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	var active := session != null and session.hunt != null and session.hunt.trade.is_active()
	var window := character()
	if active and session.hunt.trade.window_open and not window.is_trading():
		open_trade()
	elif not active and window.is_trading():
		window.end_trade()
		_trade_shown = false
		_apply_dock_rules(window)
		_update_free_rect()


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
	var out: Array[DungeonWindow] = [character(), inspect(), messages(), quests()]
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
	quests().fit_canvas()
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
		for tab: CharacterTab in [character().bag_tab(), character().stats_tab(), character().skills_tab(),
				character().trade_tab()]:
			if tab != null:
				tab.on_hidden()
		# GDD §15.4: Esc closes the window, not the trade session (reopening it while adjacent is free).
		if character().is_trading():
			var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
			if session != null and session.hunt != null and session.hunt.trade.is_active():
				session.trade_close_window()
			character().end_trade()
			_trade_shown = false
	_update_free_rect()


## Addition (DECISIONS JU5; UI_DESIGN 32.2 "Use"): the world cue of the hero's [param action] on the items of
## [param run], read before the action runs (the item is still in the bag): drink for a potion drunk, read_scroll for
## a scroll or a book read, equip_weapon or equip_armor for a weapon or an armor put on from the bag; empty for any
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


# The equip cue of [param def]: a weapon's or an armor's, else none (rings and amulets keep ui_equip).
static func _equip_cue(def: ItemDef) -> StringName:
	if def == null:
		return &""
	if def.category == Enums.ItemCategory.WEAPON:
		return &"equip_weapon"
	if ReplayCues.item_kind_of(def) == ReplayCues.ITEM_ARMOR:
		return &"equip_armor"
	return &""


func _on_action_submitting(action: Action) -> void:
	_submitting_cue = use_cue(_ctx.run if _ctx != null else null, action)


# UI_DESIGN 8.6 (P7): ui_equip sounds when the core accepts an equip, an unequip or a move between hands or rings,
# whatever surface asked for it (the bag, the paperdoll, a drag, the w and t prompts, a buffered command when it runs).
# A refusal already sounds ui_error through WorldContext.reject. Addition (JU5): a weapon or an armor put on plays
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


func _on_character_tab_changed(_tab: StringName) -> void:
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
# Fix (milestone 26, the user's report of 2026-11-13): with a replay, a shown Skills tab is refreshed
# once the round has been shown, as a model change would be ([method _round_dependent_shown]).
func _on_round_resolved(_batch: VisualBatch) -> void:
	if _ctx == null or _ctx.replay == null:
		sync_trade()
		refresh_all()
		return
	if _round_dependent_shown():
		_on_model_changed()


# True when the Character window shows what changes every round without a signal of the hero's: the Skills tab (its
# cooldown chips count down; BE phase A3 removed DD's guild members' pages).
func _round_dependent_shown() -> bool:
	var window := character()
	if window == null or not window.is_open():
		return false
	return window.current_tab() == TAB_SKILLS


func _on_caught_up() -> void:
	sync_trade()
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


func _on_map_closed() -> void:
	_map_overlay = null
	Audio.play(&"ui_close")


func _on_poi_closed() -> void:
	_poi_dialog = null
	Audio.play(&"ui_close")


# Opens the World Map (recall mode for a non-zero [param recall_uid]); the replay is skipped first (GDD §14.2).
func _open_map(recall_uid: int) -> void:
	if _ctx == null:
		return
	leave_targeting()
	if _ctx.replay != null and _ctx.replay.is_busy():
		_ctx.replay.skip_to_end()
	_map_overlay = WorldMapWindow.open_modal(_ctx, recall_uid)
	_map_overlay.closed.connect(_on_map_closed)
	Audio.play(&"ui_open")
