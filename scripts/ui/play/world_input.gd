class_name WorldInput
extends Node
## The world's keys and mouse (GDD §4.4, §4.5, §4.7, §15.7; DD UI_DESIGN 4.19, 6.2, 6.5, 6.7 state 9): movement and
## bumps read from the displayed picture, wait and rest, the verbs and their prompts, the digits, the window keys
## (I, C, S, L, M, P, F1), `>` (travel to the flag), look, inspect and the danger map, the hotbar menu (Shift+Enter,
## Menu), left clicks on cells (move, attack, open, travel and act) and right clicks (the cell's context menu), and E's
## direction prompt when two or more things are in reach. It turns input into commands for PlayerInput, Travel,
## Targeting, LookMode, the HUD, the windows and the dialogs, at the InputRouter's world priority.
##
## Why "the displayed picture": during a replay the simulation is already a round ahead of the screen, so a key toward
## a creature drawn next to the hero means "attack that creature", even if it has since moved; the command names the
## creature and its drawn cell, and the core refuses it ("The Ogre Brute is out of reach.") rather than turning it into
## a step (GDD §4.1). The mouse and the keyboard reach every action: the context menu of a cell offers the same verbs
## as the keys, with their turn cost.
##
## BE phase C3 (GDD §4.4-4.5): a POI is bumped, E-used or clicked into its arrival act (PlayActs.arrive: a dialog opens
## free, a trader opens for 1 turn, a landmark refuses with its line); a far click on a POI or a chest travels there
## and acts; Shift+click only travels. E uses the one thing in reach at once and asks for a direction when two or more
## are (the props are outlined and the feature chip asks "Interact: which direction? (Esc cancels)"); clicks never
## prompt. DD's stairs, exit door and their keys are gone: `>` travels to the flag, `<` does nothing.

## The feature chip's status while the direction prompt waits (GDD §4.4).
const PROMPT_TEXT := "Interact: which direction? (Esc cancels)"
## The refusal of V with nothing to inspect.
const NOTHING_TO_INSPECT := "There is nothing in view to inspect."
## DD's refusal of `<` (kept for the tools; the key does nothing on the island).
const EXIT_UNKNOWN_REASON := "You haven't found the exit yet."
## The context-menu hints.
const HINT_TURN := "1 TURN"
const HINT_FREE := "FREE"
## BE phase C3: the InputMap actions of the Quest Log and the travel flag (GDD §15.7). Until the project's input map
## has them (requested of C5's tools/dev/write_project_input.gd), L and `>` (DD's descend binding) stand in.
const QUESTS_ACTION := &"toggle_quests"
const FLAG_ACTION := &"travel_flag"

var _ctx: WorldContext = null
var _prompting: bool = false
var _candidates: Array[Dictionary] = []


## Binds the handler and registers it with the router.
func bind(ctx: WorldContext) -> void:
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


## The world handler; true when consumed.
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
			# The click's ripple, danger red when the click was refused at once.
			var refusals := _ctx.reject_count
			act_on_cell(cell, button.shift_pressed)
			if _ctx.hints != null and cell != WorldView.NO_CELL:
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
	elif is_quests_key(key):
		if _ctx.hud != null:
			_ctx.hud.toggle_quests(true)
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
	else:
		return perform(_world_action_of(key))
	return true


## BE phase C3: whether [param key] opens the Quest Log: the toggle_quests action, or L while the input map has none.
static func is_quests_key(key: InputEventKey) -> bool:
	if InputMap.has_action(QUESTS_ACTION):
		return InputRouter.matches(key, QUESTS_ACTION)
	return key != null and key.pressed and not key.echo and key.keycode == KEY_L and not key.shift_pressed \
			and not key.ctrl_pressed and not key.alt_pressed and not key.meta_pressed


## Runs the world meaning of an InputMap action as if its key were pressed (the feature chip, the Wait slot, context
## menus); false when it does nothing here. These callers are clicks: [code]&"interact"[/code] acts on the thing the
## feature chip names without the keyboard's direction prompt.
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
		&"interact":
			_interact(false)
		&"pick_up":
			_ctx.input.request_action(PickupAction.new())
		FLAG_ACTION, &"descend":
			# GDD §4.5, §4.7: `>` travels to the flag (DD's descend binding until the input map names travel_flag).
			if _ctx.travel != null:
				_ctx.travel.resume_flag()
		&"look":
			_ctx.input.skip_replay(false)
			if _ctx.look != null:
				_ctx.look.begin()
		&"inspect":
			_inspect_key()
		_:
			return false
	return true


## A left click on [param cell] (GDD §4.5, §4.7; Enter in look mode reuses it): the own cell picks up a pile; an
## adjacent cell steps, attacks, opens a chest or performs a POI's arrival act (from the displayed picture; Shift: only
## a step); a distant cell, creature, chest or POI travels there and acts on arrival (Shift: travel only). Unexplored or
## unreachable: "No known path.".
func act_on_cell(cell: Vector2i, shift_held: bool = false) -> void:
	if _ctx == null or not _ctx.is_active():
		return
	var dfloor := _ctx.run.current_floor
	if cell == WorldView.NO_CELL or dfloor == null or not dfloor.in_bounds(cell):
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
		return
	var usable := PlayActs.usable_at(_ctx.run, cell)
	var adjacent := Dir8.is_adjacent(hero.cell, cell)
	if adjacent:
		_unpin()
		if usable != null and not (top != null and top.is_combatant() and top != usable):
			if not shift_held and dfloor.corner_ok(hero.cell, cell):
				PlayActs.arrive(_ctx, usable)
			elif not shift_held:
				_ctx.reject(MoveAction.CORNER_REASON, null, true)
			return
		if top != null and top.is_pile():
			_ctx.input.request_action(_command_toward(cell))
			return
		var command := _command_toward(cell)
		if shift_held and not (command is MoveAction):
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
		if top.is_combatant() or usable == top or top.is_pile():
			target_id = top.id
	elif usable != null:
		target_id = usable.id
	_ctx.travel.travel_to(cell, target_id, not shift_held)


## The context-menu entries of [param cell] (GDD §4.7 "Right click").
func context_entries(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _ctx == null or not _ctx.is_active():
		return out
	var dfloor := _ctx.run.current_floor
	if cell == WorldView.NO_CELL or dfloor == null or not dfloor.in_bounds(cell) or not dfloor.is_explored(cell):
		return out
	var hero := _ctx.player()
	var top := _ctx.queries.entity_at(cell)
	if cell == hero.cell:
		out.append(_entry("Wait a turn", HINT_TURN, perform.bind(&"wait"), true))
		# BE phase D4 (GDD §4.7 "Own cell: Wait · Rest (≈ N turns) · Pick up"): the rest's estimate ("~" for "≈").
		var rounds := RestPlan.estimate(_ctx.run)
		var rest_text := "Rest (~%s)" % UiFormat.count_noun(rounds, "turn") if rounds > 0 else "Rest"
		out.append(_entry(rest_text, UiFormat.action_text(&"rest").to_upper(), perform.bind(&"rest")))
		for e: Entity in _ctx.queries.perceived_at(cell):
			if e.is_pile():
				out.append(_entry("Pick up", HINT_TURN, perform.bind(&"pick_up")))
		return out
	var adjacent := Dir8.is_adjacent(hero.cell, cell) and dfloor.corner_ok(hero.cell, cell)
	var look_entry := _entry("Look", HINT_FREE, _look_at.bind(cell, top.id if top != null else 0))
	if top != null and top.is_combatant() and top != hero and top.is_alive():
		var provokes := not hero.is_hostile_to(top)
		var verb := "Attack (provokes)" if provokes else "Attack"
		if adjacent:
			out.append(_entry(verb, HINT_TURN, act_on_cell.bind(cell, false), true))
		else:
			out.append(_entry("Travel and attack", "", _travel.bind(cell, top.id, true), true))
		out.append(look_entry)
		out.append(_entry("Inspect", HINT_FREE, _inspect.bind(top.id)))
		return out
	var usable := PlayActs.usable_at(_ctx.run, cell)
	if usable != null:
		var word := PlayActs.chip_text(_ctx.run, usable)
		if adjacent:
			out.append(_entry(word, HINT_TURN if _costs_turn(usable) else HINT_FREE, _arrive_at.bind(usable.id), true))
		else:
			out.append(_entry("Go there: %s" % word, "", _travel.bind(cell, usable.id, true), true))
			out.append(_entry("Travel next to it", "", _travel.bind(cell, usable.id, false)))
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
	return out


## Opens [param cell]'s context menu at [param at] (canvas coordinates).
func open_cell_menu(cell: Vector2i, at: Vector2) -> void:
	var entries := context_entries(cell)
	if entries.is_empty():
		return
	Overlay.context_menu(at, entries)


## Whether E's direction prompt waits for a direction.
func is_prompting_direction() -> bool:
	return _prompting


## Cancels the direction prompt.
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


## Casts or uses hotbar slot [param index] as its digit does (Hotbar.activate; the HotbarModel when the HUD has no
## hotbar).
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


## The command a step or a bump toward the neighbouring [param cell] means on the displayed picture: an attack naming
## the creature drawn there (a non-hostile one is provoked) and its drawn cell, an interaction with the chest drawn
## there, else a step to the cell (refused with its reason when the core disagrees). A POI's bump is PlayActs.arrive's.
func command_toward(cell: Vector2i) -> Action:
	return _command_toward(cell)


# --- Keys -----------------------------------------------------------------------------------------------------------


func _move_key(dir: Vector2i, key: InputEventKey) -> void:
	var hero := _ctx.player()
	var cell := hero.cell + dir
	# GDD §4.4: a move key toward a POI bumps it (its dialog, its 1-turn act or its line); never a walk or a run.
	var poi := _displayed_poi(cell)
	if poi != null:
		if _ctx.run.current_floor.corner_ok(hero.cell, cell):
			PlayActs.arrive(_ctx, poi, true)
		else:
			_ctx.input.mark_key_request()
			_ctx.input.request_action(MoveAction.new(cell))
		return
	if key.shift_pressed or key.ctrl_pressed:
		if _ctx.travel != null and _ctx.travel.run_toward(dir):
			return
	var command := _command_toward(cell)
	if command is MoveAction and not (key.shift_pressed or key.ctrl_pressed) and _ctx.travel != null:
		_ctx.travel.walk(dir, InputRouter.move_action_of(key))
	_ctx.input.mark_key_request()
	_ctx.input.request_action(command)


func _command_toward(cell: Vector2i) -> Action:
	var hero := _ctx.player()
	var occupant_id := _ctx.world.displayed_occupant(cell) if _ctx.world != null else 0
	var occupant := _ctx.run.registry.find_any(occupant_id) if occupant_id != 0 else null
	if occupant != null and occupant != hero:
		# GDD §4.4: any creature is attacked (a non-hostile one is provoked, no confirmation).
		if occupant.stats != null and occupant.is_combatant() and occupant.is_alive() and hero.skills != null \
				and hero.skills.basic_attack() != null:
			var basic := hero.skills.basic_attack()
			var plan := CastPlan.new()
			plan.skill = basic
			plan.selections.append(TargetSelection.make(cell, PackedInt32Array([occupant.id])))
			return UseSkillAction.new(basic, plan)
		if occupant.interact == Enums.InteractKind.CHEST:
			return InteractAction.new(occupant.id)
	return MoveAction.new(cell)


# The POI prop drawn (or remembered) on [param cell], else null.
func _displayed_poi(cell: Vector2i) -> Entity:
	var usable := PlayActs.usable_at(_ctx.run, cell)
	return usable if PlayActs.is_poi(usable) else null


func _world_action_of(key: InputEventKey) -> StringName:
	var flag := FLAG_ACTION if InputMap.has_action(FLAG_ACTION) else &"descend"
	for action: StringName in [&"wait", &"rest", &"interact", &"pick_up", flag, &"look"]:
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


# V in the world: with the pointer on the boss tracker, the boss's Inspect page (GDD §15.2 H2, once open); else
# Inspect the nearest visible threat.
func _inspect_key() -> void:
	var tracker := _ctx.hud.boss_tracker() if _ctx.hud != null else null
	if tracker != null and tracker.is_visible_in_tree() \
			and tracker.get_global_rect().has_point(tracker.get_global_mouse_position()):
		tracker.open_details()
		return
	var order := LookMode.hostile_order(_ctx.run)
	if order.is_empty():
		_ctx.reject(NOTHING_TO_INSPECT)
		return
	_inspect(order[0].id)


func _inspect(entity_id: int) -> void:
	if _ctx.windows != null:
		_ctx.windows.open_inspect(entity_id, true)


# Shift+Enter or Menu in the world: the hotbar menu by key (one row per slot, each that slot's menu as a submenu).
# Look mode ends first: the menu takes the arrow keys.
func _open_hotbar_menu() -> void:
	var bar := _ctx.hud.hotbar() if _ctx.hud != null else null
	if bar == null:
		return
	if _ctx.look != null and _ctx.look.is_active():
		_ctx.look.end_look()
	bar.open_bar_menu(true)


# Ctrl+1-9 in the world: the hovered skill or usable item goes on the hotbar.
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


# --- E and its direction prompt (GDD §4.4) ---------------------------------------------------------------------------


# E: one thing in reach is used at once; two or more open the direction prompt; none: "There is nothing here to use."
# Without [param by_key] (the feature chip's click) the first thing in reach is used, never the prompt. The prompt
# ends look mode first: both read the direction keys and Esc.
func _interact(by_key: bool) -> void:
	var found := _interact_candidates()
	if found.is_empty():
		_ctx.reject(PlayActs.NOTHING_REASON)
		return
	if found.size() == 1:
		_use_candidate(found[0], by_key)
		return
	if not by_key:
		_use_candidate(found[0], false)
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


## What E can use now: the POIs and chests on the hero's legal neighbours (PlayActs.reach), as
## [code]{"cell", "id", "kind"}[/code] in Dir8 order.
func interact_candidates() -> Array[Dictionary]:
	return _interact_candidates()


func _interact_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Entity in PlayActs.reach(_ctx.run):
		out.append({"cell": e.cell, "id": e.id, "kind": e.interact})
	return out


# Uses [param candidate]; [param by_key] marks the request as a key's.
func _use_candidate(candidate: Dictionary, by_key: bool) -> void:
	var target := _ctx.run.registry.get_entity(int(candidate.get("id", 0))) if _ctx.run.registry != null else null
	if target != null:
		PlayActs.arrive(_ctx, target, by_key)


# The direction prompt's keys (router priority PROMPT): a direction chooses, Esc or E cancels (free); a direction with
# nothing to use is refused (free).
func _handle_prompt(event: InputEvent) -> bool:
	if not _prompting:
		return false
	if InputRouter.matches(event, &"cancel") or InputRouter.matches(event, &"interact"):
		cancel_direction_prompt()
		return true
	var hero := _ctx.player()
	var cell := WorldView.NO_CELL
	var dir := InputRouter.direction_of(event)
	if dir != Vector2i.ZERO:
		cell = hero.cell + dir
	if cell == WorldView.NO_CELL:
		return false
	var chosen: Dictionary = {}
	for candidate: Dictionary in _candidates:
		if candidate["cell"] == cell:
			chosen = candidate
			break
	cancel_direction_prompt()
	if chosen.is_empty():
		_ctx.reject(PlayActs.NOTHING_REASON)
	else:
		_use_candidate(chosen, true)
	return true


# --- Helpers --------------------------------------------------------------------------------------------------------


# Whether bumping [param e] costs a turn now: a chest, a trader without an open session (the context menu's hint).
func _costs_turn(e: Entity) -> bool:
	if not PlayActs.is_poi(e):
		return true
	var session := _ctx.run as WorldSession
	if session == null:
		return false
	return not bool(session.poi_interaction(e.id).get("free", true))


func _entry(text: String, hint: String, callback: Callable, is_default: bool = false) -> Dictionary:
	return {"text": text, "hint": hint, "callback": callback, "disabled": false, "default": is_default}


func _request(action: Action) -> void:
	_ctx.input.request_action(action)


# A context menu's POI or chest row: its arrival act, if it is still there.
func _arrive_at(entity_id: int) -> void:
	var target := _ctx.run.registry.get_entity(entity_id) if _ctx != null and _ctx.run != null else null
	if target != null:
		PlayActs.arrive(_ctx, target)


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
