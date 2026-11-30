class_name WorldInput
extends Node
## The world's keys and mouse (UI_DESIGN 4.19, 6.2, 6.5, 6.7 state 9; DECISIONS U1, U2, G13, G16, G22): movement and
## bumps read from the displayed picture, wait and rest, the verbs and their prompts, the digits, the window keys, > and
## <, look, inspect and the danger map, the hotbar menu (Shift+Enter, Menu), left clicks on cells (move, attack, open,
## travel and act) and right clicks (the cell's context menu), and the direction prompt of an ambiguous e. It turns
## input into commands for PlayerInput, Travel, Targeting, LookMode, the HUD, the windows and the dialogs, at the
## InputRouter's world priority.
##
## Why "the displayed picture": during a replay the simulation is already a round ahead of the screen, so a key toward
## a Goblin that is drawn next to the hero means "attack that Goblin", even if it has since moved; the command names the
## Goblin and its drawn cell, and the core refuses it ("The Goblin is out of reach.") rather than turning it into a
## step (UI_DESIGN 6.8). The mouse and the keyboard reach every action of 6.2 (U1): the context menu of a cell offers
## the same verbs as the keys, with their turn cost.
##
## During a stash session (G24) every use of the stash chest (e, a move key, a click, the context menu, Travel's
## arrival) shows the Stash tab for free instead of bumping it again: the bump would cost a turn only to show the tab
## that opening a window shows for nothing (G20), and the feature chip reads "[E] Show the stash" (wave 5).

## Addition: the feature chip's status while the direction prompt waits (4.19).
const PROMPT_TEXT := "Interact: which direction? (Esc cancels)"
## Addition: the refusal of v with nothing to inspect.
const NOTHING_TO_INSPECT := "There is nothing in view to inspect."
## Addition: the refusal of < before the exit door was seen.
const EXIT_UNKNOWN_REASON := "You haven't found the exit yet."
## Addition: the context-menu hints of 4.23.
const HINT_TURN := "1 TURN"
const HINT_FREE := "FREE"

var _ctx: DungeonContext = null
var _prompting: bool = false
var _candidates: Array[Dictionary] = []


## Proposed: Binds the handler and registers it with the router.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"world", InputRouter.PRIORITY_WORLD, handle_input, InputRouter.Phase.UNHANDLED)
		ctx.router.register(&"direction_prompt", InputRouter.PRIORITY_PROMPT, _handle_prompt)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)


## Proposed: The world handler (6.7 state 9); true when consumed.
func handle_input(event: InputEvent) -> bool:
	if _ctx == null or not _ctx.is_active():
		return false
	if _prompting:
		cancel_direction_prompt()
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return false
		var cell := _ctx.world.mouse_cell()
		if button.button_index == MOUSE_BUTTON_LEFT:
			# Milestone 20 step 6 (UI_DESIGN 32.7): the click's ripple, danger red when the click was refused at once.
			var refusals := _ctx.reject_count
			act_on_cell(cell, button.shift_pressed)
			if _ctx.hints != null and cell != DungeonView.NO_CELL:
				_ctx.hints.ripple(cell, _ctx.reject_count != refusals)
			return true
		if button.button_index == MOUSE_BUTTON_RIGHT:
			open_cell_menu(cell, button.position)
			return true
		return false
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return false
	var key := event as InputEventKey
	var dir := InputRouter.direction_of(key)
	if dir != Vector2i.ZERO:
		_move_key(dir, key)
		return true
	for i in HotbarModel.SLOT_COUNT:
		if InputRouter.matches(key, StringName("hotbar_%d" % (i + 1))):
			activate_hotbar(i)
			return true
		if InputRouter.matches(key, StringName("assign_%d" % (i + 1))):
			_assign_hovered(i)
			return true
	for verb: StringName in [&"quaff", &"read", &"apply", &"wear", &"take_off", &"drop"]:
		if InputRouter.matches(key, verb):
			if _ctx.windows != null:
				_ctx.windows.open_verb_prompt(verb)
			return true
	if InputRouter.matches(key, &"cancel"):
		if _ctx.windows == null or not _ctx.windows.close_most_recent():
			if _ctx.dialogs != null:
				_ctx.dialogs.open_escape_menu()
		return true
	if InputRouter.matches(key, &"toggle_bag"):
		_toggle_character(WindowManager.TAB_BAG)
	elif InputRouter.matches(key, &"toggle_character"):
		_toggle_character(WindowManager.TAB_STATS)
	elif InputRouter.matches(key, &"toggle_skills"):
		_toggle_character(WindowManager.TAB_SKILLS)
	elif InputRouter.matches(key, &"toggle_map"):
		_ctx.input.skip_replay(false)
		if _ctx.windows != null:
			_ctx.windows.toggle_map()
	elif InputRouter.matches(key, &"toggle_messages"):
		if _ctx.windows != null:
			_ctx.windows.toggle_messages(true)
	elif InputRouter.matches(key, &"toggle_help"):
		HelpOverlay.open_modal()
	elif InputRouter.matches(key, &"toggle_danger"):
		if _ctx.hints != null:
			_ctx.hints.set_danger_map(not _ctx.hints.is_danger_map_on())
	elif InputRouter.matches(key, &"fullscreen"):
		_toggle_fullscreen()
	elif InputRouter.matches(key, &"cycle_target"):
		_look_at_hostile(false)
	elif InputRouter.matches(key, &"cycle_target_back"):
		_look_at_hostile(true)
	elif InputRouter.matches(key, &"inspect"):
		_inspect_key()
	elif InputRouter.matches(key, &"interact"):
		_interact(true)
	elif InputRouter.matches(key, &"item_menu"):
		_open_hotbar_menu()
	elif InputRouter.matches(key, &"orders"):
		open_orders()
	elif _member_key(key) > 0:
		open_member(_member_key(key))
	else:
		return perform(_world_action_of(key))
	return true


## Proposed: Runs the world meaning of an InputMap action as if its key were pressed (the feature chip, the Wait slot,
## context menus); false when it does nothing here. These callers are clicks: [code]&"interact"[/code] acts on the
## thing the feature chip names (the first chest or stash chest in reach, Hud.feature_for's order) without the
## keyboard's direction prompt, and a stash opened this way does not take the keyboard (6.1).
func perform(action: StringName) -> bool:
	if _ctx == null or not _ctx.is_active():
		return false
	match action:
		&"wait":
			_ctx.input.request_action(WaitAction.new())
		&"rest":
			var reason := _ctx.travel.rest() if _ctx.travel != null else TurnSystem.UNABLE_REASON
			if not reason.is_empty():
				_ctx.reject(reason)
		&"wait_party":
			var reason := _ctx.travel.wait_party() if _ctx.travel != null else TurnSystem.UNABLE_REASON
			if not reason.is_empty():
				_ctx.reject(reason)
		&"toggle_sneak":
			toggle_sneak()
		&"tame":
			tame()
		&"interact":
			_interact(false)
		&"pick_up":
			_ctx.input.request_action(PickupAction.new())
		&"descend":
			_descend()
		&"leave":
			_leave()
		&"look":
			_ctx.input.skip_replay(false)
			if _ctx.look != null:
				_ctx.look.begin()
		&"inspect":
			_inspect_key()
		_:
			return false
	return true


## Proposed: A left click on [param cell] per 6.5 (Enter in look mode reuses it): the own cell picks up, goes down or
## asks to leave; an adjacent cell steps, attacks or opens (from the displayed picture; the stash chest of an open
## session shows its tab for free, [method show_open_stash]); a distant cell, entity or feature travels there and acts
## (Shift: travel only). Unexplored or unreachable: "No known path.".
func act_on_cell(cell: Vector2i, shift_held: bool = false) -> void:
	if _ctx == null or not _ctx.is_active():
		return
	var dfloor := _ctx.run.current_floor
	if cell == DungeonView.NO_CELL or dfloor == null or not dfloor.in_bounds(cell):
		return
	if not dfloor.is_explored(cell):
		_ctx.reject(RunQueries.NO_PATH_REASON)
		return
	var hero := _ctx.player()
	var top := _ctx.queries.entity_at(cell)
	if cell == hero.cell:
		_unpin()
		for e: Entity in _ctx.queries.perceived_at(cell):
			if e.is_pile():
				_ctx.input.request_action(PickupAction.new())
				return
			if e.is_feature():
				if e.interact == Enums.InteractKind.STAIRS_DOWN:
					_descend()
				else:
					_leave()
				return
		return
	# DECISIONS CH20: a click on an unopened champion door opens its window from its outside cell, else walks there first.
	var door := _ctx.queries.champion_door_at(cell)
	if door != null:
		_unpin()
		if hero.cell == door.champion.outside:
			_open_champion_door(door.id)
		elif _ctx.travel != null:
			_ctx.travel.travel_to(door.champion.outside, door.id, true)
		return
	var adjacent := Dir8.is_adjacent(hero.cell, cell)
	if adjacent:
		_unpin()
		# DECISIONS EN7, EN21: a click on an adjacent encounter's prop opens its window (free).
		if top != null and top.is_alive() and top.encounter != null:
			_open_encounter(top.id)
			return
		if top != null and (top.is_feature() or top.is_pile()):
			if top.is_pile():
				_ctx.input.request_action(_command_toward(cell))
			else:
				_ctx.travel.travel_to(cell, top.id, not shift_held)
			return
		var command := _command_toward(cell)
		if shift_held and not (command is MoveAction):
			return
		if command is InteractAction and show_open_stash((command as InteractAction).target_id, false):
			return
		_ctx.input.request_action(command)
		return
	if not dfloor.is_walkable(cell):
		_ctx.reject(RunQueries.NO_PATH_REASON)
		return
	if bool(Settings.get_value(Settings.TRAVEL_CONFIRM)) and _ctx.hints != null and _ctx.hints.pinned_cell() != cell:
		_ctx.hints.pin_path(cell)
		return
	_unpin()
	var target_id := 0
	if top != null and top != hero and top.is_alive():
		var hostile := top.is_combatant() and hero.is_hostile_to(top)
		if hostile or top.interact != Enums.InteractKind.NONE or top.is_pile():
			target_id = top.id
	_ctx.travel.travel_to(cell, target_id, not shift_held)


## Proposed: The context-menu entries of [param cell] (the world rows of 4.23).
func context_entries(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _ctx == null or not _ctx.is_active():
		return out
	var dfloor := _ctx.run.current_floor
	if cell == DungeonView.NO_CELL or dfloor == null or not dfloor.in_bounds(cell) or not dfloor.is_explored(cell):
		return out
	var hero := _ctx.player()
	var top := _ctx.queries.entity_at(cell)
	if cell == hero.cell:
		out.append(_entry("Wait a turn", HINT_TURN, perform.bind(&"wait"), true))
		out.append(_entry("Rest", UiFormat.action_text(&"rest").to_upper(), perform.bind(&"rest")))
		for e: Entity in _ctx.queries.perceived_at(cell):
			if e.is_pile():
				out.append(_entry("Pick up", HINT_TURN, perform.bind(&"pick_up")))
			elif e.is_feature() and e.interact == Enums.InteractKind.STAIRS_DOWN:
				out.append(_entry("Go down", HINT_TURN, perform.bind(&"descend")))
			elif e.is_feature() and e.interact == Enums.InteractKind.EXIT:
				out.append(_entry("Leave…", HINT_FREE, perform.bind(&"leave")))
		return out
	var adjacent := Dir8.is_adjacent(hero.cell, cell) and dfloor.corner_ok(hero.cell, cell)
	var look_entry := _entry("Look", HINT_FREE, _look_at.bind(cell, top.id if top != null else 0))
	# UI_DESIGN 26.3: an unopened champion door opens its window from its outside cell; elsewhere it is TOO FAR.
	var door := _ctx.queries.champion_door_at(cell)
	if door != null:
		var in_front := hero.cell == door.champion.outside
		var door_entry := _entry(RunDialogs.CHAMPION_ACT, RunDialogs.CHAMPION_HINT if in_front else "TOO FAR",
				_open_champion_door.bind(door.id), true)
		door_entry["disabled"] = not in_front
		out.append(door_entry)
		out.append({"separator": true})
		out.append(_entry("Look", HINT_FREE, _look_at.bind(cell, door.id)))
		out.append(_entry("Inspect", HINT_FREE, _inspect.bind(door.id)))
		return out
	if top != null and top.is_combatant() and hero.is_hostile_to(top):
		# UI_DESIGN 24.6: a tameable animal offers taming first (disabled with its short reason), Attack stays the default.
		if _ctx.queries.tame_offered(top.id):
			var short := Taming.short_reason(_ctx.run, top)
			var food := Taming.rules_of(_ctx.run).food_name()
			var tame_entry := _entry("Tame · feed %s" % food, HINT_TURN if short.is_empty() else short,
					_request.bind(TameAction.new(top.id)))
			tame_entry["disabled"] = not short.is_empty()
			out.append(tame_entry)
		if adjacent:
			out.append(_entry("Attack", HINT_TURN, act_on_cell.bind(cell, false), true))
		else:
			out.append(_entry("Travel and attack", "", _travel.bind(cell, top.id, true), true))
		out.append(look_entry)
		out.append(_entry("Inspect", HINT_FREE, _inspect.bind(top.id)))
		var order_menu := _attack_order_entries(top.id)
		if not order_menu.is_empty():
			out.append({"text": "Order: attack", "hint": HINT_FREE, "submenu": order_menu})
		return out
	if top != null and top.is_alive() and _ctx.run.party != null and _ctx.run.party.is_member(top):
		if adjacent:
			out.append(_entry("Swap places", HINT_TURN, _request.bind(SwapAction.new(top.id)), true))
		out.append(_entry("Orders…", HINT_FREE, open_orders.bind(top.id)))
		# DECISIONS PE12: the pet has no Character page.
		if not _ctx.run.party.is_pet(top):
			var slot := _ctx.run.party.slot_of(top) + 1
			var key := UiFormat.action_text(StringName("member_%d" % slot)) if slot <= 3 else ""
			out.append(_entry("Character (%s)" % key if not key.is_empty() else "Character", HINT_FREE,
					_open_member_window.bind(top.id)))
		out.append(look_entry)
		return out
	# UI_DESIGN 25.3: an encounter's act opens its window; disabled when used or out of reach.
	if top != null and top.is_alive() and top.encounter != null:
		var act_label := top.encounter.def.act_label if top.encounter.def != null else "Use"
		var used := top.encounter.is_used()
		var act_entry := _entry(act_label, "USED" if used else (RunDialogs.ENCOUNTER_HINT if adjacent else "TOO FAR"),
				_open_encounter.bind(top.id), true)
		act_entry["disabled"] = used or not adjacent
		out.append(act_entry)
		out.append({"separator": true})
		out.append(look_entry)
		out.append(_entry("Inspect", HINT_FREE, _inspect.bind(top.id)))
		return out
	if top != null and top.is_alive() and (top.interact == Enums.InteractKind.CHEST
			or top.interact == Enums.InteractKind.STASH):
		if adjacent and _is_open_stash(top.id):
			out.append(_entry(Hud.STASH_SHOW_TEXT, HINT_FREE, _show_stash_row.bind(top.id), true))
		elif adjacent:
			out.append(_entry("Open", HINT_TURN, _request.bind(InteractAction.new(top.id)), true))
		else:
			out.append(_entry("Travel and open", "", _travel.bind(cell, top.id, true), true))
		out.append(look_entry)
		return out
	if top != null and top.is_feature():
		var down := top.interact == Enums.InteractKind.STAIRS_DOWN
		out.append(_entry("Travel and go down" if down else "Travel and leave", "", _travel.bind(cell, top.id, true),
				true))
		out.append(look_entry)
		return out
	if top != null and top.is_pile():
		out.append(_entry("Travel here", "", _travel.bind(cell, top.id, true), true))
		out.append(look_entry)
		out.append({"separator": true})
		var listed := 0
		var info := _ctx.queries.describe_cell(cell)
		var pile_items: Array = info.get("pile", [])
		for value: Variant in pile_items:
			var item_entry: Dictionary = value
			var def: ItemDef = item_entry.get("def")
			if def == null:
				continue
			if listed >= 5:
				out.append({"text": "+%d more" % (pile_items.size() - listed), "disabled": true, "hint": ""})
				break
			out.append({"text": UiFormat.with_count(def.display_name, int(item_entry.get("count", 1))),
					"disabled": true, "hint": ""})
			listed += 1
		return out
	if dfloor.is_walkable(cell) and not (top != null and top.is_alive() and top.blocks_movement):
		out.append(_entry("Travel here", "", _travel.bind(cell, 0, true), true))
	out.append(_entry("Look here", HINT_FREE, _look_at.bind(cell, 0)))
	if dfloor.is_walkable(cell):
		var go_menu := _go_order_entries(cell)
		if not go_menu.is_empty():
			out.append({"text": "Order: go here", "hint": HINT_FREE, "submenu": go_menu})
			out.append({"text": "Order: hold here", "hint": HINT_FREE, "submenu": _go_order_entries(cell)})
	return out


## Proposed: Opens [param cell]'s context menu at [param at] (canvas coordinates).
func open_cell_menu(cell: Vector2i, at: Vector2) -> void:
	var entries := context_entries(cell)
	if entries.is_empty():
		return
	Overlay.context_menu(at, entries)


## Proposed: Whether the direction prompt of 4.19 waits for a direction.
func is_prompting_direction() -> bool:
	return _prompting


## Proposed: Cancels the direction prompt.
func cancel_direction_prompt() -> void:
	if not _prompting:
		return
	_prompting = false
	_candidates.clear()
	if _ctx != null and _ctx.world != null:
		_ctx.world.overlays().set_candidates([])
	var chip := _feature_chip()
	if chip != null:
		chip.clear_status()


## Addition: casts or uses hotbar slot [param index] as its digit does (Hotbar.activate; the HotbarModel when the HUD
## has no hotbar).
func activate_hotbar(index: int) -> void:
	if _ctx == null or not _ctx.is_active():
		return
	var bar := _ctx.hud.hotbar() if _ctx.hud != null else null
	if bar != null:
		bar.activate(index)
		return
	var model := _ctx.hotbar
	if model == null:
		return
	var entry := model.entry(index)
	if entry.is_empty():
		return
	var kind: StringName = StringName(str(entry.get("kind", "")))
	if kind == HotbarModel.KIND_SKILL:
		var skill := model.skill_at(index, _ctx.run)
		if skill == null:
			_ctx.reject("That skill is not available.")
			return
		_ctx.input.request_skill(skill)
	elif kind == HotbarModel.KIND_ITEM:
		_ctx.input.request_item(model.stack_uid_at(index, _ctx.run))


## Addition: the command a step or a bump toward the neighbouring [param cell] means on the displayed picture (6.8): an
## attack naming the hostile drawn there and its drawn cell, an interaction with the chest drawn there, else a step to
## the cell (refused with its reason when the core disagrees).
func command_toward(cell: Vector2i) -> Action:
	return _command_toward(cell)


# --- Keys -----------------------------------------------------------------------------------------------------------


func _move_key(dir: Vector2i, key: InputEventKey) -> void:
	var hero := _ctx.player()
	var cell := hero.cell + dir
	if key.shift_pressed or key.ctrl_pressed:
		if _ctx.travel != null and _ctx.travel.run_toward(dir):
			return
	# DECISIONS EN7: a bump toward an encounter's prop opens its window (free), never a move.
	var prop := _ctx.queries.encounter_at(cell)
	if prop != null:
		_open_encounter(prop.id)
		return
	# DECISIONS CH10, CH20: a bump toward a champion door from its outside cell opens its window (free), never a move.
	var door := _ctx.queries.champion_door_at(cell)
	if door != null and hero.cell == door.champion.outside:
		_open_champion_door(door.id)
		return
	var command := _command_toward(cell)
	if command is InteractAction and show_open_stash((command as InteractAction).target_id, true):
		return
	if command is MoveAction and not (key.shift_pressed or key.ctrl_pressed) and _ctx.travel != null:
		_ctx.travel.walk(dir, InputRouter.move_action_of(key))
	_ctx.input.mark_key_request()
	_ctx.input.request_action(command)


func _command_toward(cell: Vector2i) -> Action:
	var hero := _ctx.player()
	var occupant_id := _ctx.world.displayed_occupant(cell) if _ctx.world != null else 0
	var occupant := _ctx.run.registry.find_any(occupant_id) if occupant_id != 0 else null
	if occupant != null and occupant != hero:
		if occupant.is_alive() and _ctx.run.party != null and _ctx.run.party.is_member(occupant):
			return SwapAction.new(occupant.id)
		if occupant.stats != null and hero.is_hostile_to(occupant) and hero.skills != null \
				and hero.skills.basic_attack() != null:
			var basic := hero.skills.basic_attack()
			var plan := CastPlan.new()
			plan.skill = basic
			plan.selections.append(TargetSelection.make(cell, PackedInt32Array([occupant.id])))
			return UseSkillAction.new(basic, plan)
		if occupant.interact == Enums.InteractKind.CHEST or occupant.interact == Enums.InteractKind.STASH:
			return InteractAction.new(occupant.id)
	return MoveAction.new(cell)


## Addition (DECISIONS ST9, UI_DESIGN 22.7): starts or stops the party's sneaking (free: RunSession.set_sneaking); a
## refusal (a bout, no stealth rules) is rejected with its reason (log and warning toast). "" or the reason.
func toggle_sneak() -> String:
	if _ctx == null or _ctx.run == null:
		return TurnSystem.UNABLE_REASON
	var reason := _ctx.run.set_sneaking(not _ctx.run.is_sneaking())
	_ctx.reject(reason)
	return reason


## Addition (DECISIONS PE4, PE20; UI_DESIGN 24.6): Shift+T tames the first tameable animal next to the hero (1 turn:
## TameAction); a refusal, or no animal next to the hero, is rejected with its reason. "" or the reason.
func tame() -> String:
	if _ctx == null or _ctx.run == null or _ctx.queries == null:
		return TurnSystem.UNABLE_REASON
	var target := _ctx.queries.tame_target()
	var reason := Taming.NONE_NEAR_REASON if target == null else _ctx.queries.tame_reason(target.id)
	if not reason.is_empty():
		_ctx.reject(reason)
		return reason
	_ctx.input.request_action(TameAction.new(target.id))
	return ""


func _world_action_of(key: InputEventKey) -> StringName:
	for action: StringName in [&"wait", &"rest", &"wait_party", &"toggle_sneak", &"tame", &"interact", &"pick_up",
			&"descend", &"leave", &"look"]:
		if InputRouter.matches(key, action):
			return action
	return &""


func _toggle_character(tab: StringName) -> void:
	if _ctx.windows != null:
		_ctx.windows.toggle_character(tab, true)


func _toggle_fullscreen() -> void:
	var mode := int(Settings.get_value(Settings.WINDOW_MODE))
	var full := mode == Settings.WINDOW_FULLSCREEN or mode == Settings.WINDOW_EXCLUSIVE
	Settings.set_value(Settings.WINDOW_MODE, Settings.WINDOW_MAXIMIZED if full else Settings.WINDOW_FULLSCREEN)


# Tab in the world: look mode on the nearest hostile (Shift+Tab: the farthest); with none, on the hero.
func _look_at_hostile(backwards: bool) -> void:
	if _ctx.look == null:
		return
	_ctx.input.skip_replay(false)
	var order := LookMode.hostile_order(_ctx.run)
	if order.is_empty():
		_ctx.look.begin()
		return
	var target := order[order.size() - 1] if backwards else order[0]
	_ctx.look.begin(target.cell, target.id)


# v in the world: Inspect the nearest visible hostile (4.13).
func _inspect_key() -> void:
	var order := LookMode.hostile_order(_ctx.run)
	if order.is_empty():
		_ctx.reject(NOTHING_TO_INSPECT)
		return
	_inspect(order[0].id)


func _inspect(entity_id: int) -> void:
	if _ctx.windows != null:
		_ctx.windows.open_inspect(entity_id, true)


# Shift+Enter or Menu in the world (6.3 item_menu; DECISIONS U1, G25; wave 5): the hotbar menu by key
# (Hotbar.open_bar_menu: one row per slot, each that slot's 4.23 menu as a submenu), the keyboard's door to every
# slot's menu, so a binding no window lists (an item with no copy left) leaves the bar without the mouse. The router
# gives a focused window the key first (its cursor's item menu), so this runs only while the world has the keyboard.
# Look mode ends first: the menu takes the arrow keys, as a focused window does (6.1), and the look tooltip must not
# come back over it.
func _open_hotbar_menu() -> void:
	var bar := _ctx.hud.hotbar() if _ctx.hud != null else null
	if bar == null:
		return
	if _ctx.look != null and _ctx.look.is_active():
		_ctx.look.end_look()
	bar.open_bar_menu(true)


# Ctrl+1-9 in the world: the hovered skill or usable item goes on the hotbar (6.3).
func _assign_hovered(index: int) -> void:
	var hovered := get_viewport().gui_get_hovered_control() if is_inside_tree() else null
	var def: Resource = null
	var probe := hovered
	while probe != null and def == null:
		if probe is SlotView:
			def = (probe as SlotView).item_def
		elif probe is ListRowView:
			def = (probe as ListRowView).drag_def
		probe = probe.get_parent() as Control
	if def is SkillDef and _ctx.hotbar != null:
		_ctx.hotbar.assign(index, HotbarModel.KIND_SKILL, String((def as SkillDef).id))
	elif def is ItemDef and ItemCommands.can_put_on_hotbar(def as ItemDef):
		ItemCommands.put_on_hotbar(_ctx, index, def as ItemDef)


# --- Stairs, door and interactions ----------------------------------------------------------------------------------


# > (and the feature chip): on the stairs, the descend prompt or the descend; elsewhere, travel to the known stairs and
# then go down (4.18, 6.2).
func _descend() -> void:
	var hero := _ctx.player()
	if DescendAction.on_stairs(_ctx.run.current_floor, hero):
		_ctx.input.skip_replay(true)
		if _ctx.dialogs != null:
			_ctx.dialogs.try_descend()
		return
	var stairs := _ctx.queries.known_interactable(Enums.InteractKind.STAIRS_DOWN)
	if stairs == null:
		_ctx.reject(RunQueries.STAIRS_UNKNOWN_REASON)
		return
	_ctx.travel.travel_to(stairs.cell, stairs.id, true)


# < (and the feature chip): on the exit door, the leave request (the dialog follows leave_requested); elsewhere, travel
# to the door and then ask (4.17).
func _leave() -> void:
	if _ctx.run.is_on_exit():
		_ctx.input.skip_replay(true)
		var reason := _ctx.run.request_leave()
		if not reason.is_empty():
			_ctx.reject(reason)
		return
	var door := _ctx.queries.known_interactable(Enums.InteractKind.EXIT)
	if door == null:
		_ctx.reject(EXIT_UNKNOWN_REASON)
		return
	_ctx.travel.travel_to(door.cell, door.id, true)


# e: one interactable in reach acts at once; two or more open the direction prompt; none: "There is nothing here to
# use." (4.19). Without [param by_key] (the feature chip's click) the thing the chip names acts, never the prompt. The
# prompt ends look mode first (as targeting does): both read the direction keys and Esc, and look mode outranks the
# prompt (6.7), so while both were open the arrows chose a chest while the look cursor stood still (wave 5).
func _interact(by_key: bool) -> void:
	var found := _interact_candidates()
	if found.is_empty():
		_ctx.reject(InteractAction.NOTHING_REASON)
		return
	if found.size() == 1:
		_use_candidate(found[0], by_key)
		return
	if not by_key:
		_use_candidate(_chip_candidate(found), false)
		return
	if _ctx.look != null and _ctx.look.is_active():
		_ctx.look.end_look()
	_prompting = true
	_candidates = found
	var cells: Array[Vector2i] = []
	for candidate: Dictionary in found:
		cells.append(candidate["cell"])
	_ctx.world.overlays().set_candidates(cells)
	var chip := _feature_chip()
	if chip != null:
		chip.show_status(PROMPT_TEXT)


## Addition: what e can use now: the chests and the stash chest on the hero's legal neighbours, the stairs or the exit
## door under the hero, as [code]{"cell", "id", "kind"}[/code] in Dir8 order after the own cell.
func interact_candidates() -> Array[Dictionary]:
	return _interact_candidates()


func _interact_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hero := _ctx.player()
	var dfloor := _ctx.run.current_floor
	for e: Entity in _ctx.queries.perceived_at(hero.cell):
		if e.is_alive() and e.is_feature():
			out.append({"cell": hero.cell, "id": e.id, "kind": e.interact})
			break
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if not dfloor.in_bounds(c) or not dfloor.corner_ok(hero.cell, c):
			continue
		for e: Entity in _ctx.queries.perceived_at(c):
			if e.is_alive() and (e.interact == Enums.InteractKind.CHEST or e.interact == Enums.InteractKind.STASH):
				out.append({"cell": c, "id": e.id, "kind": e.interact})
				break
			# DECISIONS EN21: an unused encounter's prop in reach is one more thing e can use (its window).
			if e.is_alive() and e.encounter != null and not e.encounter.is_used():
				out.append({"cell": c, "id": e.id, "kind": Enums.InteractKind.ENCOUNTER})
				break
			# DECISIONS CH20: the unopened door the hero stands in front of is one more thing e can use (its window).
			if e.is_alive() and e.champion != null and e.champion.door_id == e.id and not e.champion.opened \
					and hero.cell == e.champion.outside:
				out.append({"cell": c, "id": e.id, "kind": Enums.InteractKind.CHAMPION_DOOR})
				break
	return out


# The candidate a click on the feature chip means: the first chest or stash chest in Dir8 order (the one
# Hud.feature_for names), else the first candidate.
static func _chip_candidate(found: Array[Dictionary]) -> Dictionary:
	for candidate: Dictionary in found:
		var kind: int = candidate.get("kind", Enums.InteractKind.NONE)
		if kind == Enums.InteractKind.CHEST or kind == Enums.InteractKind.STASH:
			return candidate
	# UI_DESIGN 25.3: after a chest and the stash, an encounter's prop (the chip names it next).
	for candidate: Dictionary in found:
		if int(candidate.get("kind", Enums.InteractKind.NONE)) == Enums.InteractKind.ENCOUNTER:
			return candidate
	# UI_DESIGN 26.3: last, a champion door.
	for candidate: Dictionary in found:
		if int(candidate.get("kind", Enums.InteractKind.NONE)) == Enums.InteractKind.CHAMPION_DOOR:
			return candidate
	return found[0]


# Uses [param candidate]; [param by_key] marks the request as a key's, so a stash opened by a key takes the keyboard
# (4.12, 6.1) and one opened by a click does not. The stash chest of an open session is not bumped again: its tab
# shows, free (show_open_stash).
func _use_candidate(candidate: Dictionary, by_key: bool) -> void:
	var kind: int = candidate.get("kind", Enums.InteractKind.NONE)
	match kind:
		Enums.InteractKind.STAIRS_DOWN:
			_descend()
		Enums.InteractKind.EXIT:
			_leave()
		Enums.InteractKind.ENCOUNTER:
			_open_encounter(int(candidate.get("id", 0)))
		Enums.InteractKind.CHAMPION_DOOR:
			_open_champion_door(int(candidate.get("id", 0)))
		_:
			var target_id := int(candidate.get("id", 0))
			if show_open_stash(target_id, by_key):
				return
			if by_key:
				_ctx.input.mark_key_request()
			_ctx.input.request_action(InteractAction.new(target_id))


## Addition: when [param target_id] is the stash chest of the open stash session (G24), shows its Stash tab instead of
## bumping the chest again, and returns true: a bump would cost a turn (the enemies act) only to show the tab once more,
## while opening a window is free (G20; the feature chip's "[E] Show the stash", 3.4). The Character window opens on
## the Stash tab or switches to it, taking the keyboard when [param by_key] (6.1). When the replay still owes the
## session's opening (the simulation is a round ahead, the tab not there yet) it finishes first. Every use of the
## chest goes through it: e and its direction prompt, a move key, a click, the context menu and Travel's arrival.
## False otherwise (another target, no session, no windows): the caller bumps as before.
func show_open_stash(target_id: int, by_key: bool) -> bool:
	if not _is_open_stash(target_id) or _ctx.windows == null:
		return false
	var window := _ctx.windows.character()
	if window == null:
		return false
	if not window.is_stash_available() and _ctx.input != null:
		_ctx.input.skip_replay(false)
	if not window.is_stash_available():
		return false
	_ctx.windows.open_character(WindowManager.TAB_STASH, by_key)
	return true


# Whether [param target_id] is the living stash chest while the stash session is open.
func _is_open_stash(target_id: int) -> bool:
	if _ctx == null or _ctx.run == null or not _ctx.run.stash_open or target_id == 0 or _ctx.run.registry == null:
		return false
	var target := _ctx.run.registry.get_entity(target_id)
	return target != null and target.is_alive() and target.interact == Enums.InteractKind.STASH


# The context menu's "Show the stash" row (a click: no keyboard, 6.1); a bump when the session ended meanwhile.
func _show_stash_row(target_id: int) -> void:
	if not show_open_stash(target_id, false):
		_request(InteractAction.new(target_id))


# The direction prompt's keys (router priority PROMPT): a direction (or . / Numpad 5 for the own cell) chooses, Esc or
# e cancels.
func _handle_prompt(event: InputEvent) -> bool:
	if not _prompting:
		return false
	if InputRouter.matches(event, &"cancel") or InputRouter.matches(event, &"interact"):
		cancel_direction_prompt()
		return true
	var hero := _ctx.player()
	var cell := DungeonView.NO_CELL
	if InputRouter.matches(event, &"wait"):
		cell = hero.cell
	else:
		var dir := InputRouter.direction_of(event)
		if dir != Vector2i.ZERO:
			cell = hero.cell + dir
	if cell == DungeonView.NO_CELL:
		return false
	var chosen: Dictionary = {}
	for candidate: Dictionary in _candidates:
		if candidate["cell"] == cell:
			chosen = candidate
			break
	cancel_direction_prompt()
	if chosen.is_empty():
		_ctx.reject(InteractAction.NOTHING_REASON)
	else:
		_use_candidate(chosen, true)
	return true


# --- Helpers --------------------------------------------------------------------------------------------------------


func _entry(text: String, hint: String, callback: Callable, is_default: bool = false) -> Dictionary:
	return {"text": text, "hint": hint, "callback": callback, "disabled": false, "default": is_default}


func _request(action: Action) -> void:
	_ctx.input.request_action(action)


# DECISIONS EN7: the encounter window of the prop [param target_id] (RunDialogs.open_encounter: free).
func _open_encounter(target_id: int) -> void:
	if _ctx.dialogs != null:
		_ctx.dialogs.open_encounter(target_id)


# DECISIONS CH10: the window of the champion door [param target_id] (RunDialogs.open_champion_door: free).
func _open_champion_door(target_id: int) -> void:
	if _ctx.dialogs != null:
		_ctx.dialogs.open_champion_door(target_id)


func _travel(cell: Vector2i, target_id: int, act: bool) -> void:
	if _ctx.travel != null:
		_ctx.travel.travel_to(cell, target_id, act)


func _look_at(cell: Vector2i, entity_id: int) -> void:
	if _ctx.look != null:
		_ctx.look.begin(cell, entity_id)


func _unpin() -> void:
	if _ctx.hints != null:
		_ctx.hints.unpin()


func _feature_chip() -> FeatureChip:
	if _ctx == null or _ctx.hud == null:
		return null
	return _ctx.hud.feature_chip()


func _on_modal_changed(top: Control) -> void:
	if top != null:
		cancel_direction_prompt()


func _on_run_ended(_result: RunResult) -> void:
	cancel_direction_prompt()


## Proposed addition (UI_DESIGN 13.11): opens the orders menu for [param member_id] (0 = everyone); null on a solo run
## (with its toast).
func open_orders(member_id: int = 0) -> OrdersMenu:
	if _ctx == null or not _ctx.is_active():
		return null
	return OrdersMenu.open_for(_ctx, member_id)


## Proposed addition (UI_DESIGN 13.12): F3…F5 open the Character window on the member in slot [param slot] (1-based),
## nothing when the slot is empty.
func open_member(slot: int) -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.party == null or _ctx.windows == null:
		return
	var members := _ctx.run.party.guild_members()
	if slot < 1 or slot > members.size():
		return
	_ctx.windows.open_member(members[slot - 1].id)


# The slot of a member key (member_1…member_3), or 0.
func _member_key(key: InputEventKey) -> int:
	for slot: int in range(1, 4):
		if InputRouter.matches(key, StringName("member_%d" % slot)):
			return slot
	return 0


# The "Order: attack" submenu of a hostile (UI_DESIGN 13.11): "Everyone 0" and one row per living member, each
# ordering the attack on [param target_id] at once (free). Empty on a solo run.
func _attack_order_entries(target_id: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var party := _ctx.run.party
	if party == null or party.living().is_empty():
		return entries
	entries.append(_entry("Everyone", "0", _order_attack.bind(0, target_id)))
	for i: int in party.members.size():
		var member := party.members[i]
		if member.is_alive():
			entries.append(_entry(member.member_name, str(i + 1), _order_attack.bind(member.id, target_id)))
	return entries


# The "Order: go here" and "Order: hold here" submenu of an explored floor [param cell] (UI_DESIGN 13.11, 13.18; phase
# 3): "Everyone 0" and one row per living member, each a Go to that cell (the member walks there and holds). Empty on a
# solo run or before phase 3.
func _go_order_entries(cell: Vector2i) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var party := _ctx.run.party
	var guild := _ctx.run.game.guild if _ctx.run.game != null else null
	if party == null or party.living().is_empty() or guild == null or not guild.has_phase(3):
		return entries
	entries.append(_entry("Everyone", "0", _order_go.bind(0, cell)))
	for i: int in party.members.size():
		var member := party.members[i]
		if member.is_alive():
			entries.append(_entry(member.member_name, str(i + 1), _order_go.bind(member.id, cell)))
	return entries


func _order_go(member_id: int, cell: Vector2i) -> void:
	var reason := _ctx.run.order(member_id, Enums.CompanionOrder.GO_TO, 0, cell)
	if not reason.is_empty():
		_ctx.reject(reason)
		return
	_ctx.log_ui(OrdersMenu.order_line(_ctx.run, member_id, Enums.CompanionOrder.GO_TO), &"info")


func _order_attack(member_id: int, target_id: int) -> void:
	var reason := _ctx.run.order(member_id, Enums.CompanionOrder.ATTACK, target_id)
	if not reason.is_empty():
		_ctx.reject(reason)
		return
	_ctx.log_ui(OrdersMenu.order_line(_ctx.run, member_id, Enums.CompanionOrder.ATTACK, target_id), &"info")


func _open_member_window(member_id: int) -> void:
	if _ctx.windows != null:
		_ctx.windows.open_member(member_id)
