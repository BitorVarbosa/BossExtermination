class_name AutoplayKeys
extends AutoplayDriver
## The keys mode of the autoplay (M17 integration; UI_DESIGN 6.1-6.4, 6.7, 7.6, 7.7, Appendix B 11): every action is
## played with real key events built from the InputMap (the default bindings, all three keys of an action in turn) and
## sent through Input.parse_input_event (press, a frame, release), exactly as a keyboard-only player would: move keys
## for steps and bump attacks, `e` with its direction prompt, `g`, `.`, `>` with the descend prompt, the digits with
## Tab and Enter targeting (or the Skills tab's Enter), the verb prompts (q r a w t d) with their item letters, the
## quantity picker, the Bag, Stats and Stash tabs with their cursors and borrowed keys, the context menus by
## Shift+Enter, `<` and the leave dialog, Esc and the escape menu's abandon; and the other actions of 6.2 (rest, run,
## look, inspect, the map with its travel cursor, the messages, help, the danger map).
##
## An intent the keys cannot play is a gap of Appendix B 11: it is recorded with what went wrong, and the api door
## plays it instead so the run goes on.

## The move action of each Dir8 vector (InputRouter.MOVE_ACTIONS inverted).
const MOVE_OF := {
	Vector2i(0, -1): &"move_n", Vector2i(1, -1): &"move_ne", Vector2i(1, 0): &"move_e", Vector2i(1, 1): &"move_se",
	Vector2i(0, 1): &"move_s", Vector2i(-1, 1): &"move_sw", Vector2i(-1, 0): &"move_w", Vector2i(-1, -1): &"move_nw",
}
## The window key of each Character tab.
const TAB_KEYS := {&"bag": &"toggle_bag", &"stats": &"toggle_character", &"skills": &"toggle_skills"}
## The most key presses one navigation may take.
const MAX_PRESSES := 40

## The ways the keyboard travels (6.2 "Travel"): the map overlay's cursor and Enter, look mode's cursor and Enter.
const TRAVEL_BY_MAP := 0
const TRAVEL_BY_LOOK := 1

var _rng: SeededRng = null
var _detail: String = ""
# Whether this run already aimed with the arrow keys alone (the first aim of a run does, 7.6), cast from the Skills tab
# and quick cast (a tour takes both at its first chance).
var _arrows_aimed: bool = false
var _skills_cast: bool = false
var _quick_cast: bool = false


## Binds the driver; its key choices follow the run seed (the "autoplay.keys" stream).
func setup(p_spec: AutoplaySpec, p_stage: AutoplayStage, p_report: AutoplayReport, p_tree: SceneTree) -> void:
	super.setup(p_spec, p_stage, p_report, p_tree)
	_rng = SeedService.new(p_spec.run_seed).stream("autoplay.keys")


## The mode's name.
func mode_name() -> StringName:
	return AutoplaySpec.MODE_KEYS


## The keyboard's ways: every key of the "wait" action (`.`, Numpad 5, Space) and two ways to travel (the map cursor,
## look mode's cursor).
func ways(kind: StringName) -> int:
	match kind:
		&"wait":
			return maxi(1, key_events(&"wait").size())
		&"travel":
			return 2
	return 1


# --- key events ---------------------------------------------------------------------------------------------------


## The key events bound to [param action] (InputMap, keys only).
static func key_events(action: StringName) -> Array[InputEventKey]:
	var out: Array[InputEventKey] = []
	if not InputMap.has_action(action):
		return out
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			out.append(event as InputEventKey)
	return out


## Taps the [param variant]-th key of [param action] (cycled), with Shift held when [param shift]; false when the action
## has no key.
func tap(action: StringName, variant: int = 0, shift: bool = false) -> bool:
	var events := key_events(action)
	if events.is_empty():
		return false
	var event := events[variant % events.size()].duplicate() as InputEventKey
	if shift:
		event.shift_pressed = true
	await send(event)
	return true


## Taps the key [param keycode] (logical and physical) with the given modifiers.
func tap_key(keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	await send(event)


## Sends [param event] as a press, a frame, then its release, a frame (a real keyboard sets the logical keycode too:
## US layout, so it is the physical one).
func send(event: InputEventKey) -> void:
	var press := event.duplicate() as InputEventKey
	if press.keycode == KEY_NONE:
		press.keycode = press.physical_keycode
	press.pressed = true
	press.echo = false
	Input.parse_input_event(press)
	await tree.process_frame
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await tree.process_frame


## Holds the key of [param action] for [param seconds] (a hold button, 4.16).
func hold(keycode: Key, seconds: float) -> void:
	var press := InputEventKey.new()
	press.keycode = keycode
	press.physical_keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	await wait_real(seconds)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await tree.process_frame


## The move action toward [param direction] (each component -1, 0 or 1).
static func move_action(direction: Vector2i) -> StringName:
	return MOVE_OF.get(Vector2i(signi(direction.x), signi(direction.y)), &"")


## Closes every open window with Esc (6.7 state 9: Esc closes the most recently raised window first), so the next Esc
## reaches the escape menu.
func close_windows() -> void:
	for _i in 6:
		if not alive() or not ctx.windows.any_open():
			return
		await tap(&"cancel")


## Gives the keyboard back to the world: a focused window is closed with Esc or passed by with Tab (6.1).
func to_world() -> void:
	for _i in 6:
		if not alive() or ctx.router.keyboard_owner() == null:
			return
		if _rng.chance(0.3):
			await tap(&"cycle_target")
			report.count(&"keys:tab_to_world")
		else:
			await tap(&"cancel")
			report.count(&"keys:esc_window")


# --- turn actions -------------------------------------------------------------------------------------------------


## Plays [param intent] with keys; a gap and the api door when they cannot.
func act(intent: Dictionary) -> StringName:
	if run_over():
		return DONE
	await to_world()
	_detail = ""
	if rebumps_open_stash(intent):
		return await _show_open_stash(intent)
	var kind: StringName = intent["kind"]
	var outcome := NOTHING
	match kind:
		STEP, MELEE:
			outcome = await _move_key(intent["cell"])
		INTERACT:
			outcome = await _interact(intent["cell"])
		PICKUP:
			outcome = await _world_key(&"pick_up")
		WAIT:
			outcome = await _wait_key(int(intent.get("way", -1)))
		DESCEND:
			outcome = await _descend()
		CAST_SELF, CAST_AT:
			outcome = await _cast(intent["skill"] as SkillDef, intent["cell"])
		USE, USE_AT, EQUIP:
			outcome = await _verb_item(int(intent["uid"]), intent["cell"], kind == USE_AT)
		UNEQUIP:
			outcome = await _take_off(int(intent["slot"]))
		MOVE_EQUIPPED:
			outcome = await _move_equipped(int(intent["slot"]), int(intent["to_slot"]))
		DROP:
			outcome = await _drop(int(intent["uid"]))
	trace("%s %s -> %s" % [kind, intent_text(intent), outcome])
	report.count(StringName("keys:%s" % kind))
	if outcome == DONE:
		return DONE
	return await _fallback(intent, outcome)


# A key path that did not resolve the round: the gap is recorded, the leftovers closed, the api door plays it.
func _fallback(intent: Dictionary, outcome: StringName) -> StringName:
	var why := _detail
	if why.is_empty():
		why = "refused: %s" % last_refusal if outcome == REFUSED else "no round resolved"
	report.gap("keys: %s" % intent["kind"], "%s (%s)" % [why, intent_text(intent)])
	trace("GAP %s: %s" % [intent["kind"], why])
	await clean_up()
	if run_over():
		return DONE
	return await api_act(intent)


## Closes what a failed path left open (targeting, a prompt, a dialog, a menu, a focused window) with Esc.
func clean_up() -> void:
	for _i in 6:
		if not alive():
			return
		var busy := ctx.targeting.is_active() or Overlay.has_modal() or Overlay.is_context_menu_open() \
				or ctx.router.keyboard_owner() != null or ctx.look.is_active() \
				or ctx.world_input.is_prompting_direction()
		if not busy:
			return
		await tap(&"cancel")


## The move key toward the neighbouring [param cell], pressed now (during a replay it is buffered, 6.8); DONE once its
## round resolved, REFUSED with the reason, never played another way.
func step_now(cell: Vector2i) -> StringName:
	report.count(&"keys:buffered_key")
	return await _move_key(cell)


func _move_key(cell: Vector2i) -> StringName:
	var direction := cell - run.player.cell
	var action := move_action(direction)
	if action == &"" or Dir8.chebyshev(cell, run.player.cell) != 1:
		_detail = "not a neighbouring cell"
		return NOTHING
	var before := round_index()
	begin_watch()
	await tap(action, _rng.next_int(0, 3))
	return await finish(before)


func _interact(cell: Vector2i) -> StringName:
	if not _rng.chance(0.5):
		return await _move_key(cell)
	var before := round_index()
	begin_watch()
	await tap(&"interact")
	if alive() and ctx.world_input.is_prompting_direction():
		report.count(&"keys:direction_prompt")
		await tap(move_action(cell - run.player.cell))
	report.count(&"keys:e")
	return await finish(before)


# The bot's re-bump of the open stash chest (rebumps_open_stash): with the windows closed first (Esc), e (and the
# direction prompt's key when a chest is in reach too) or the move key into the chest shows the Stash tab for free with
# the keyboard (WorldInput.show_open_stash; G20, 6.1); the intent's "way" picks e (even) or the move key (odd), else a
# seeded one. Counted "keys:stash_show" when the round stayed and the focused tab showed; a key that bumped the chest
# instead (a turn) or showed nothing is a gap. Then the keyboard goes back to the world and the bot's turn, the bump,
# is played by the api door (the core accepts it), so the run plays the same rounds as through the api.
func _show_open_stash(intent: Dictionary) -> StringName:
	var cell: Vector2i = intent["cell"]
	var by_e := _rng.chance(0.5)
	var way := int(intent.get("way", -1))
	if way >= 0:
		by_e = way % 2 == 0
	await close_windows()
	var before := round_index()
	begin_watch()
	var used := "e"
	if by_e:
		await tap(&"interact")
		if alive() and ctx.world_input.is_prompting_direction():
			report.count(&"keys:direction_prompt")
			used = "e and the prompt's direction"
			await tap(move_action(cell - run.player.cell))
		report.count(&"keys:e")
	else:
		used = "the move key"
		await tap(move_action(cell - run.player.cell), _rng.next_int(0, 3))
	await until(func() -> bool: return run_over() or round_index() > before or stash_shown(before, true), 1.0)
	end_watch()
	if run_over():
		return DONE
	if round_index() > before:
		report.gap("keys: stash_show", "%s bumped the open stash chest again (a turn) instead of showing its tab (%s)"
				% [used, intent_text(intent)])
		trace("GAP stash_show: %s bumped the open stash" % used)
		return DONE
	if stash_shown(before, true):
		report.count(&"keys:stash_show")
		trace("stash_show by %s %s" % [used, intent_text(intent)])
	else:
		var why := "%s showed no focused Stash tab (%s%s)" % [used, character_text(),
			", refused: %s" % _refusal if not _refusal.is_empty() else ""]
		report.gap("keys: stash_show", "%s (%s)" % [why, intent_text(intent)])
		trace("GAP stash_show: %s" % why)
	await to_world()
	await clean_up()
	if run_over():
		return DONE
	report.count(&"api:stash_rebump")
	var outcome := await api_act(intent)
	trace("%s %s -> %s (the bump, by the api door)" % [intent["kind"], intent_text(intent), outcome])
	return outcome


func _world_key(action: StringName) -> StringName:
	var before := round_index()
	begin_watch()
	await tap(action, _rng.next_int(0, 3))
	return await finish(before)


# The wait key of [param way] (its index among the "wait" action's keys; -1: a seeded one), counted per key
# ("keys:wait_key_<n>") once its round resolved.
func _wait_key(way: int) -> StringName:
	var count := maxi(1, key_events(&"wait").size())
	var variant := (way if way >= 0 else _rng.next_int(0, 3)) % count
	var before := round_index()
	begin_watch()
	await tap(&"wait", variant)
	var outcome := await finish(before)
	if outcome == DONE:
		report.count(StringName(AutoplayCoverage.WAIT_KEY_TALLY % variant))
	return outcome


func _descend() -> StringName:
	var before := round_index()
	begin_watch()
	await tap(&"descend")
	var prompt := await _await_dialog(&"descend", 0.3)
	if prompt != null:
		report.count(&"descend_prompt")
		await wait_real(GRACE)
		await tap_key(KEY_ENTER)
	return await finish(before)


# A skill by its hotbar digit, else by the Skills tab's Enter; an aimed one is then aimed with Tab (and the arrows)
# and confirmed with Enter (7.6, 7.7).
func _cast(skill: SkillDef, cell: Vector2i) -> StringName:
	var bar := ctx.hud.hotbar()
	var index := bar.index_of_skill(skill) if bar != null else -1
	var before := round_index()
	begin_watch()
	var by_digit := index >= 0 and _rng.chance(0.85)
	if spec.tour and not _skills_cast and _skill_listed(skill):
		by_digit = false
	if by_digit:
		await tap(StringName("hotbar_%d" % (index + 1)))
		report.count(&"keys:digit")
	else:
		if not await _select_skill(skill):
			_detail = "the Skills tab did not select %s" % skill.id
			return NOTHING
		await tap(&"confirm")
		report.count(&"keys:skills_enter")
		_skills_cast = true
	if skill.needs_aim():
		var opened := await until(func() -> bool: return alive() and ctx.targeting.is_active(), 1.0)
		var quick := _rng.chance(0.5) or (spec.tour and not _quick_cast)
		if opened and by_digit and _aimed_at(cell) and _arrows_aimed and quick:
			# Quick cast (U5, 7.7): the same digit again confirms the aim targeting opened with.
			await tap(StringName("hotbar_%d" % (index + 1)))
			report.count(&"keys:quick_cast")
			_quick_cast = true
			return await finish(before)
		if not await _aim(cell):
			return NOTHING
		await tap(&"confirm")
	return await finish(before)


# Aims the open targeting at [param cell]: Tab or Shift+Tab through the valid targets, then the arrow keys. The run's
# first aim uses the arrow keys alone (7.6: Tab would reach every target first, so the arrows were never pressed): an
# aim the initial aim already put on the target is first moved off it by one arrow, then back.
func _aim(cell: Vector2i) -> bool:
	if not await until(func() -> bool: return alive() and ctx.targeting.is_active(), 1.0):
		_detail = "targeting did not open"
		return false
	var backwards := _rng.chance(0.3)
	if not _arrows_aimed:
		_arrows_aimed = true
		if _aimed_at(cell):
			var away := _off_direction(cell)
			if away != Vector2i.ZERO:
				await _arrow(away)
		return await _arrows_to(cell)
	for _i in 10:
		if _aimed_at(cell):
			return true
		await tap(&"cycle_target_back" if backwards else &"cycle_target")
		report.count(&"keys:tab_target")
	return await _arrows_to(cell)


# Moves the open aim to [param cell] with the arrow keys (one cell per press, diagonals with the corner keys).
func _arrows_to(cell: Vector2i) -> bool:
	for _i in MAX_PRESSES:
		if _aimed_at(cell):
			return true
		if not alive() or not ctx.targeting.is_active():
			break
		var preview := ctx.targeting.preview()
		var from := preview.aim if preview != null and preview.has_aim else run.player.cell
		await _arrow(cell - from)
	if _aimed_at(cell):
		return true
	_detail = "the aim never reached %s" % cell
	return false


# One arrow press toward [param direction] while aiming, counted ("keys:aim_key") when the aim moved.
func _arrow(direction: Vector2i) -> void:
	var preview := ctx.targeting.preview()
	var before: Vector2i = preview.aim if preview != null and preview.has_aim else DungeonView.NO_CELL
	await tap(move_action(direction))
	if not alive() or not ctx.targeting.is_active():
		return
	preview = ctx.targeting.preview()
	if preview != null and preview.has_aim and preview.aim != before:
		report.count(&"keys:aim_key")


# A direction that moves the aim off [param cell] and stays in the keys' range (7.6: the keyboard aim never leaves
# it): toward the hero, never onto the hero's own cell; ZERO when there is none.
func _off_direction(cell: Vector2i) -> Vector2i:
	var dfloor := run.current_floor
	var hero := run.player.cell
	var best := Vector2i.ZERO
	var best_distance := Dir8.chebyshev(hero, cell)
	for d: Vector2i in Dir8.ALL8:
		var next := cell + d
		if dfloor == null or not dfloor.in_bounds(next) or next == hero:
			continue
		var distance := Dir8.chebyshev(hero, next)
		if distance <= best_distance and (best == Vector2i.ZERO or distance < Dir8.chebyshev(hero, cell + best)):
			best = d
	return best


# Whether the Skills tab lists [param skill] (a skill the hero has, not the basic attack).
func _skill_listed(skill: SkillDef) -> bool:
	return skill != null and not skill.is_basic and run.player.skills.available().has(skill)


func _aimed_at(cell: Vector2i) -> bool:
	if not alive() or not ctx.targeting.is_active():
		return false
	var preview := ctx.targeting.preview()
	return preview != null and preview.has_aim and preview.aim == cell


# A bag item by its verb prompt (q r a w) and its letter (sometimes Up/Down and Enter); aimed ones are then aimed.
func _verb_item(uid: int, cell: Vector2i, aimed: bool) -> StringName:
	var def := _def_of(uid)
	var verb := _verb_for(def)
	if verb == &"":
		_detail = "no verb prompt lists %s" % (def.id if def != null else &"?")
		return NOTHING
	var before := round_index()
	begin_watch()
	var slot := run.player.inventory.find_uid(uid)
	if slot >= 0 and _rng.chance(0.2):
		# The Bag tab's Enter: the item's default action (4.9, 6.2 "Use from the bag").
		if not await _open_tab(&"bag") or not await _bag_cursor_to(_bag_cell(slot)):
			_detail = "the Bag cursor did not reach the item"
			return NOTHING
		await tap(&"confirm")
		report.count(&"keys:bag_enter")
	elif not await _choose_in_prompt(verb, func(entry: Dictionary) -> bool: return int(entry["uid"]) == uid):
		return NOTHING
	if aimed:
		if not await _aim(cell):
			return NOTHING
		await tap(&"confirm")
	return await finish(before)


func _take_off(slot: int) -> StringName:
	var before := round_index()
	begin_watch()
	if not await _choose_in_prompt(&"take_off", func(entry: Dictionary) -> bool: return int(entry["slot"]) == slot):
		return NOTHING
	return await finish(before)


func _drop(uid: int) -> StringName:
	var before := round_index()
	begin_watch()
	if not await _choose_in_prompt(&"drop", func(entry: Dictionary) -> bool: return int(entry["uid"]) == uid):
		return NOTHING
	await _answer_picker(true)
	await _answer_dialog()
	return await finish(before)


# The paperdoll move (6.6) has no drag on the keyboard: the Bag tab's cursor on the slot, Shift+Enter, then the
# context menu's "Move to the other hand/ring".
func _move_equipped(from_slot: int, _to_slot: int) -> StringName:
	if not await _open_tab(&"bag"):
		_detail = "the Bag tab did not take the keyboard"
		return NOTHING
	var tab := ctx.windows.character().bag_tab()
	if not await _bag_cursor_to(_paperdoll_cell(from_slot)):
		_detail = "the Bag cursor did not reach the paperdoll slot"
		return NOTHING
	var before := round_index()
	begin_watch()
	await tap(&"item_menu")
	var entries := ItemCommands.equipped_entries(ctx, tab.cursor_equip_slot())
	var noun := "ring" if from_slot in [Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING] else "hand"
	if not await _menu_choose(entries, "Move to the other %s" % noun):
		_detail = "the context menu had no move entry"
		return NOTHING
	var outcome := await finish(before)
	await to_world()
	return outcome


# Opens [param verb]'s prompt and chooses the row [param pick] accepts: by its letter, or now and then by Up/Down and
# Enter (and q q for the default heal when that row is the default).
func _choose_in_prompt(verb: StringName, pick: Callable) -> bool:
	await tap(verb)
	if not await until(func() -> bool: return Overlay.top_modal() is VerbPrompt, 0.5):
		_detail = "the %s prompt did not open" % verb
		return false
	var prompt := Overlay.top_modal() as VerbPrompt
	var entries := prompt.row_entries()
	var row := -1
	for i in entries.size():
		if pick.call(entries[i]):
			row = i
			break
	if row < 0:
		_detail = "the %s prompt does not list the item" % verb
		await tap(&"cancel")
		return false
	var letter := str(entries[row]["letter"])
	if verb == &"quaff" and prompt.default_row() == row and not prompt.verb_key_is_row_letter() and _rng.chance(0.3):
		await tap(verb)
		report.count(&"keys:verb_again")
	elif letter.is_empty() or _rng.chance(0.25):
		for _i in MAX_PRESSES:
			if not is_instance_valid(prompt) or prompt.selected_index() == row:
				break
			await tap(&"move_s" if prompt.selected_index() < row else &"move_n")
		await tap(&"confirm")
		report.count(&"keys:prompt_enter")
	else:
		await tap_key((KEY_A + letter.unicode_at(0) - 97) as Key)
		report.count(&"keys:prompt_letter")
	report.count(StringName("keys:verb_%s" % verb))
	return true


# The verb whose prompt lists [param def] (VerbPrompt.matches).
static func _verb_for(def: ItemDef) -> StringName:
	if def == null:
		return &""
	for verb: StringName in [VerbPrompt.VERB_QUAFF, VerbPrompt.VERB_READ, VerbPrompt.VERB_APPLY, VerbPrompt.VERB_WEAR]:
		if VerbPrompt.matches(verb, def):
			return verb
	return &""


# A quantity picker on top: Home (one) when [param one], then Enter after its confirm grace.
func _answer_picker(one: bool) -> void:
	if not await until(func() -> bool: return Overlay.top_modal() is QuantityPicker, 0.2):
		return
	if one:
		await tap_key(KEY_HOME)
	await wait_real(GRACE)
	await tap_key(KEY_ENTER)
	report.count(&"keys:picker")


# A confirmation dialog on top: Enter (its focused confirm) after the grace.
func _answer_dialog() -> void:
	if not await until(func() -> bool: return Overlay.top_modal() is GameDialog, 0.2):
		return
	await wait_real(GRACE)
	await tap_key(KEY_ENTER)
	report.count(&"keys:dialog_enter")


# --- flows --------------------------------------------------------------------------------------------------------


## `<` on the exit door opens the leave dialog; Esc is Stay; `<` again and Enter leaves.
func leave(stay_first: bool) -> bool:
	if run_over():
		return true
	await to_world()
	if stay_first:
		await tap(&"leave")
		if await _await_dialog(&"leave") == null:
			report.gap("keys: leave", "< opened no leave dialog")
			return await super.leave(false)
		await wait_real(GRACE)
		await tap(&"cancel")
		report.count(&"leave_stay")
		await until(func() -> bool: return alive() and ctx.dialogs.dialog_of(&"leave") == null, 1.0)
	await tap(&"leave")
	if await _await_dialog(&"leave") == null:
		report.gap("keys: leave", "< opened no leave dialog")
		return await super.leave(false)
	await wait_real(GRACE)
	await tap_key(KEY_ENTER)
	report.count(&"keys:leave")
	return await until(run_over, 5.0)


## Esc opens the escape menu, A the abandon dialog; Tab moves the focus to the abandon button, Enter (held for
## ironman) confirms.
func abandon() -> bool:
	if run_over():
		return true
	await to_world()
	await close_windows()
	await tap(&"cancel")
	if await _await_dialog(&"menu") == null:
		report.gap("keys: abandon", "Esc opened no escape menu")
		return await super.abandon()
	await wait_real(GRACE)
	await tap_key(KEY_A)
	var confirm := await _await_dialog(&"abandon")
	if confirm == null:
		report.gap("keys: abandon", "A opened no abandon dialog")
		await clean_up()
		return await super.abandon()
	await wait_real(GRACE)
	var button := confirm.button_node(&"abandon")
	for _i in 3:
		if tree.root.gui_get_focus_owner() == button:
			break
		await tap_key(KEY_TAB)
	if tree.root.gui_get_focus_owner() != button:
		report.gap("keys: abandon", "Tab never focused the abandon button")
		await clean_up()
		return await super.abandon()
	if button.hold_seconds > 0.0:
		await hold(KEY_ENTER, button.hold_seconds + 0.3)
		report.count(&"keys:hold_abandon")
	else:
		await tap_key(KEY_ENTER)
	report.count(&"keys:abandon")
	return await until(run_over, 5.0)


# --- free commands -----------------------------------------------------------------------------------------------


## The Stats tab (C): the cursor to the attribute's row, Right plans a point, Enter applies.
func allocate(attribute: StringName) -> bool:
	var before := run.profile.skill_points
	if not await _open_tab(&"stats"):
		report.gap("keys: allocate", "C did not give the Stats tab the keyboard")
		return await super.allocate(attribute)
	var tab := ctx.windows.character().stats_tab()
	var row := StatTooltips.ATTRIBUTES.find(attribute)
	for _i in 6:
		if tab.selected_row() == row:
			break
		await tap(&"move_s" if tab.selected_row() < row else &"move_n")
	if _rng.chance(0.5):
		await tap(&"move_e")
	else:
		await tap_key(KEY_EQUAL)
	await tap(&"confirm")
	await to_world()
	if run.profile.skill_points < before:
		report.count(&"keys:allocate")
		return true
	report.gap("keys: allocate", "Right and Enter in the Stats tab spent no point")
	return await super.allocate(attribute)


## The Bag tab (I) and Shift+S.
func bag_sort() -> bool:
	if not await _open_tab(&"bag"):
		report.gap("keys: bag_sort", "I did not give the Bag tab the keyboard")
		return await super.bag_sort()
	await tap(&"list_sort")
	await to_world()
	report.count(&"keys:bag_sort")
	return true


## The Bag tab's cursor on the stack, `/`, the quantity picker's Enter.
func bag_split(slot: int) -> bool:
	var stacks := run.player.inventory.stacks().size()
	if not await _open_tab(&"bag") or not await _bag_cursor_to(_bag_cell(slot)):
		report.gap("keys: bag_split", "the Bag cursor did not reach the slot")
		await clean_up()
		return await super.bag_split(slot)
	await tap(&"slot_split")
	await _answer_picker(false)
	await to_world()
	if run.player.inventory.stacks().size() > stacks:
		report.count(&"keys:bag_split")
		return true
	report.gap("keys: bag_split", "/ and Enter split nothing")
	return false


## The Bag tab's cursor on the stack, then Shift + a direction carries it one cell.
func bag_move(from_slot: int, _to_slot: int) -> bool:
	var before := str(run.player.inventory.to_records())
	if not await _open_tab(&"bag") or not await _bag_cursor_to(_bag_cell(from_slot)):
		report.gap("keys: bag_move", "the Bag cursor did not reach the slot")
		await clean_up()
		return false
	var cell := _bag_cell(from_slot)
	var direction := Vector2i(1, 0) if cell.x < BagTab.CURSOR_COLUMNS - 1 else Vector2i(-1, 0)
	await tap(move_action(direction), 0, true)
	await to_world()
	if str(run.player.inventory.to_records()) != before:
		report.count(&"keys:bag_carry")
		return true
	report.gap("keys: bag_move", "Shift + a direction moved nothing")
	return false


## The Stash tab: the cursor on the bag stack, Enter moves it across.
func stash_deposit(slot: int) -> bool:
	return await _stash_enter(SlotPayload.KIND_BAG, slot, &"stash_deposit")


## The Stash tab: the cursor on the stash stack, Enter moves it across.
func stash_withdraw(slot: int) -> bool:
	return await _stash_enter(SlotPayload.KIND_STASH, slot, &"stash_withdraw")


## The Stash tab: Shift+Enter on a bag stack, then the context menu's Deposit all (6.2 gives it no key of its own).
func stash_deposit_all() -> bool:
	var bag := run.player.inventory
	var slot := -1
	for i in bag.slots.size():
		if bag.stack_at(i) != null:
			slot = i
			break
	if slot < 0 or not await _open_tab(&"stash") or not await _stash_cursor_to(SlotPayload.KIND_BAG, slot):
		await clean_up()
		return false
	var before := run.stash.stacks().size()
	await tap(&"item_menu")
	var ok := await _menu_choose(ItemCommands.bag_in_stash_entries(ctx, slot), "Deposit all")
	await to_world()
	if ok and run.stash.stacks().size() >= before:
		report.count(&"keys:deposit_all")
		return true
	report.gap("keys: stash_deposit_all", "the Stash tab's context menu did not deposit all")
	return false


func _stash_enter(grid: StringName, slot: int, kind: StringName) -> bool:
	var before := str(run.stash.to_records())
	if not await _open_tab(&"stash") or not await _stash_cursor_to(grid, slot):
		report.gap("keys: %s" % kind, "the Stash cursor did not reach the slot")
		await clean_up()
		return false
	await tap(&"confirm")
	await to_world()
	if str(run.stash.to_records()) != before:
		report.count(StringName("keys:%s" % kind))
		return true
	return false


# --- the other actions of 6.2 -------------------------------------------------------------------------------------


## The Skills tab (S): the bound skill selected, Delete takes it off the bar, Ctrl + its digit puts it back (6.4).
func hotbar_binding() -> bool:
	var pick := hotbar_pick()
	if pick.is_empty():
		return false
	var index: int = pick["index"]
	var skill: SkillDef = pick["skill"]
	await to_world()
	if not await _select_skill(skill):
		report.gap("keys: hotbar_binding", "the Skills tab did not select %s" % skill.id)
		await clean_up()
		return await super.hotbar_binding()
	await tap(&"slot_drop")
	var removed := ctx.hotbar.is_empty(index)
	await tap(StringName("assign_%d" % (index + 1)))
	var back := ctx.hotbar.skill_at(index, run) == skill
	await to_world()
	if removed and back:
		report.count(&"keys:hotbar_binding")
		return true
	report.gap("keys: hotbar_binding", "in the Skills tab Delete %s %s and Ctrl+%d %s it" % [
		"took" if removed else "did not take", skill.id, index + 1, "put back" if back else "did not put back"])
	if not back:
		ctx.hotbar.assign(index, HotbarModel.KIND_SKILL, String(skill.id))
	return false


## `>` from afar: travel to the known stairs, then the descend prompt's Enter.
func descend_far() -> StringName:
	await to_world()
	var floor_before := run.floor_index
	await tap(&"descend")
	var prompt := await settle_or_dialog(&"descend", 30.0)
	if prompt != null:
		report.count(&"descend_prompt")
		await wait_real(GRACE)
		await tap_key(KEY_ENTER)
	await settle(30.0)
	report.count(&"keys:descend_far")
	return DONE if run_over() or run.floor_index != floor_before else NOTHING


## `<` from afar: travel to the exit door, then the leave dialog's Enter.
func leave_far() -> bool:
	await to_world()
	await tap(&"leave")
	var dialog := await settle_or_dialog(&"leave", 30.0)
	if dialog == null:
		return run_over()
	await wait_real(GRACE)
	await tap_key(KEY_ENTER)
	report.count(&"keys:leave_far")
	return await until(run_over, 5.0)


## Look mode (x), Tab to the hostile, Enter (it acts like a left click on its cell: travel next to it and attack).
func attack_far(target_id: int) -> StringName:
	await to_world()
	var before := round_index()
	# Tab in the world looks at the nearest hostile (6.2); x starts look mode on the hero.
	var by_tab := _rng.chance(0.5)
	await tap(&"cycle_target" if by_tab else &"look")
	if not alive() or not ctx.look.is_active():
		return NOTHING
	if by_tab:
		report.count(&"keys:tab_look")
	for _i in 8:
		if ctx.look.looked_entity_id() == target_id:
			break
		await tap(&"cycle_target")
	if ctx.look.looked_entity_id() != target_id:
		await tap(&"cancel")
		return NOTHING
	await tap(&"confirm")
	await settle(30.0)
	report.count(&"keys:look_attack")
	return DONE if round_index() > before else NOTHING


## Shift+R; waits until resting stops.
func rest() -> StringName:
	await to_world()
	var before := round_index()
	begin_watch()
	await tap(&"rest")
	if not await until(func() -> bool: return round_index() > before or not _refusal.is_empty(), 1.0):
		end_watch()
		return NOTHING
	end_watch()
	await settle(30.0)
	report.count(&"keys:rest")
	return DONE if round_index() > before else REFUSED


## The map overlay's travel cursor (M, the arrows with Shift for 5 cells, Enter) or look mode's (x, Enter): way
## [constant TRAVEL_BY_MAP] or [constant TRAVEL_BY_LOOK], else a seeded one. Counted ("keys:map_travel",
## "keys:look_travel") once the travel played a round.
func travel(cell: Vector2i, _target_id: int, _act_on_arrival: bool, way: int = -1) -> StringName:
	await to_world()
	var before := round_index()
	var by_map := _rng.chance(0.5)
	if way >= 0:
		by_map = way % 2 == TRAVEL_BY_MAP
	if by_map:
		await tap(&"toggle_map")
		var overlay := ctx.windows.map_overlay() if alive() else null
		if overlay == null:
			report.gap("keys: travel", "M opened no map")
			return NOTHING
		for _i in MAX_PRESSES:
			if not is_instance_valid(overlay) or overlay.cursor_cell() == cell:
				break
			var delta := cell - overlay.cursor_cell()
			var far := maxi(absi(delta.x), absi(delta.y)) >= MapOverlay.FAST_STEP
			await tap(move_action(delta), 0, far)
		if not is_instance_valid(overlay) or overlay.cursor_cell() != cell:
			report.gap("keys: travel", "the map cursor never reached %s" % cell)
			await clean_up()
			return NOTHING
		await tap(&"confirm")
	else:
		await tap(&"look")
		if not alive() or not ctx.look.is_active():
			report.gap("keys: travel", "x started no look mode")
			return NOTHING
		for _i in MAX_PRESSES:
			if not ctx.look.is_active() or ctx.look.cursor_cell() == cell:
				break
			var delta := cell - ctx.look.cursor_cell()
			var far := maxi(absi(delta.x), absi(delta.y)) >= LookMode.FAST_STEP
			await tap(move_action(delta), 0, far)
		if not ctx.look.is_active() or ctx.look.cursor_cell() != cell:
			report.gap("keys: travel", "the look cursor never reached %s" % cell)
			await clean_up()
			return NOTHING
		await tap(&"confirm")
	await settle(30.0)
	if round_index() <= before:
		return NOTHING
	report.count(&"keys:map_travel" if by_map else &"keys:look_travel")
	return DONE


## Tab in the world: look mode on the nearest hostile (6.2 "Look at the nearest enemy"), then Esc.
func look_nearest() -> bool:
	await to_world()
	var order := LookMode.hostile_order(run)
	if order.is_empty():
		return false
	await tap(&"cycle_target")
	var ok := alive() and ctx.look.is_active() and ctx.look.looked_entity_id() == order[0].id
	if alive() and ctx.look.is_active():
		await tap(&"cancel")
	if ok:
		report.count(&"keys:tab_look")
	return ok and alive() and not ctx.look.is_active()


## Holds a move key for [param seconds] (hold-to-walk, UI_DESIGN 6.9: a step at once, then one each time the gate
## opens at least 0.20 s after the press, with the key's repeats as a keyboard sends them), releases it and waits
## until the walk stops.
func hold_walk(direction: Vector2i, seconds: float) -> StringName:
	await to_world()
	var before := round_index()
	var press := key_events(move_action(direction))[0].duplicate() as InputEventKey
	press.keycode = press.physical_keycode
	press.pressed = true
	Input.parse_input_event(press)
	var deadline := _now() + seconds
	var next_repeat := _now() + 0.25
	while _now() < deadline:
		await tree.process_frame
		if _now() >= next_repeat:
			var repeat := press.duplicate() as InputEventKey
			repeat.echo = true
			Input.parse_input_event(repeat)
			next_repeat = _now() + 0.033
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await tree.process_frame
	await settle(30.0)
	report.count(&"keys:hold_walk")
	return DONE if round_index() > before else NOTHING


## Shift + a move key: runs until a stop (6.9).
func run_toward(direction: Vector2i) -> StringName:
	await to_world()
	var before := round_index()
	await tap(move_action(direction), 0, true)
	await settle(30.0)
	report.count(&"keys:run")
	return DONE if round_index() > before else NOTHING


## x, two cursor moves, Tab, then Esc (7.12).
func look() -> bool:
	await to_world()
	await tap(&"look")
	if not alive() or not ctx.look.is_active():
		return false
	await tap(&"move_e")
	await tap(&"move_s")
	await tap(&"cycle_target")
	await tap(&"cancel")
	report.count(&"keys:look")
	return not ctx.look.is_active()


## v opens Inspect on the nearest hostile (with the keyboard); Esc closes it.
func inspect() -> bool:
	await to_world()
	await tap(&"inspect")
	var window := ctx.windows.inspect() if alive() else null
	var ok := window != null and window.is_open()
	if ok:
		await tap(&"move_s")
		await tap(&"cancel")
		report.count(&"keys:inspect")
	return ok and not window.is_open()


## M opens the map, M closes it.
func toggle_map() -> bool:
	await to_world()
	await tap(&"toggle_map")
	var ok := alive() and ctx.windows.is_map_open()
	await tap(&"toggle_map" if _rng.chance(0.5) else &"cancel")
	report.count(&"keys:map")
	return ok and not ctx.windows.is_map_open()


## P opens the Messages window with the keyboard; Esc closes it.
func messages() -> bool:
	await to_world()
	await tap(&"toggle_messages")
	var window := ctx.windows.messages() if alive() else null
	var ok := window != null and window.is_open()
	if ok:
		await tap(&"move_n")
		await tap(&"cancel")
		report.count(&"keys:messages")
	return ok and not window.is_open()


## F1 (or ?) opens help; Esc closes it.
func help() -> bool:
	await to_world()
	await tap(&"toggle_help", _rng.next_int(0, 2))
	var ok := Overlay.top_modal() is HelpOverlay
	await tap(&"cancel")
	report.count(&"keys:help")
	return ok and not Overlay.has_modal()


## F twice.
func danger_map() -> bool:
	await to_world()
	await tap(&"toggle_danger")
	var ok := alive() and ctx.hints.is_danger_map_on()
	await tap(&"toggle_danger")
	report.count(&"keys:danger")
	return ok and not ctx.hints.is_danger_map_on()


## Esc opens the escape menu, Esc resumes.
func escape_menu() -> bool:
	await to_world()
	await close_windows()
	await tap(&"cancel")
	var menu := await _await_dialog(&"menu", 0.5)
	if menu == null:
		return false
	await wait_real(GRACE)
	await tap(&"cancel")
	report.count(&"keys:escape_menu")
	return await until(func() -> bool: return alive() and ctx.dialogs.dialog_of(&"menu") == null, 1.0)


# --- windows ------------------------------------------------------------------------------------------------------


# Gives the Character window's [param tab] the keyboard: its window key (I, C, S); the Stash tab by Ctrl+Tab.
func _open_tab(tab: StringName) -> bool:
	var window := ctx.windows.character()
	var cycle := &"prev_tab" if _rng.chance(0.5) else &"next_tab"
	for _i in 8:
		if not alive():
			return false
		var focused := window.is_open() and ctx.router.keyboard_owner() == window
		if focused and window.current_tab() == tab:
			return true
		if tab == &"stash":
			if not window.is_stash_available():
				trace("the Stash tab is not available (stash open %s)" % run.stash_open)
				return false
			if focused:
				await tap(cycle)
			else:
				# From the world Tab looks at a hostile (6.2); I gives the window the keyboard (on its Bag tab).
				await tap(&"toggle_bag")
		else:
			await tap(TAB_KEYS[tab])
			if alive() and window.is_open() and ctx.router.keyboard_owner() == window and window.current_tab() == tab:
				# 6.2 "Bag / Stats / Skills": I, C or S opened its tab with the keyboard.
				report.count(StringName("keys:window_%s" % tab))
	var ok := window.is_open() and ctx.router.keyboard_owner() == window and window.current_tab() == tab
	if not ok:
		trace("the %s tab did not take the keyboard: open %s, focused %s, tab %s, stash available %s, stash open %s"
				% [tab, window.is_open(), ctx.router.keyboard_owner() == window, window.current_tab(),
				window.is_stash_available(), run.stash_open])
	return ok


# The Skills tab with [param skill] selected (Up/Down).
func _select_skill(skill: SkillDef) -> bool:
	if not await _open_tab(&"skills"):
		return false
	var tab := ctx.windows.character().skills_tab()
	var listed := tab.listed_skills()
	var target := listed.find(skill)
	if target < 0:
		return false
	for _i in MAX_PRESSES:
		var current := listed.find(tab.selected_skill())
		if current == target:
			return true
		await tap(&"move_s" if current < target else &"move_n")
	return tab.selected_skill() == skill


# Moves the Bag tab's cursor to [param cell] of its 7×5 grid with the arrow keys.
func _bag_cursor_to(cell: Vector2i) -> bool:
	var tab := ctx.windows.character().bag_tab()
	for _i in MAX_PRESSES:
		var at := tab.cursor()
		if at == cell:
			return true
		var delta := cell - at
		await tap(move_action(Vector2i(delta.x, 0) if delta.x != 0 else Vector2i(0, delta.y)))
	return tab.cursor() == cell


# Moves the Stash tab's cursor to [param slot] of [param grid] (KIND_STASH, KIND_BAG) with the arrow keys.
func _stash_cursor_to(grid: StringName, slot: int) -> bool:
	var tab := ctx.windows.character().stash_tab()
	for _i in MAX_PRESSES:
		var at := tab.cursor()
		if at["grid"] == grid and int(at["index"]) == slot:
			return true
		var columns := StashTab.STASH_COLUMNS if grid == SlotPayload.KIND_STASH else StashTab.BAG_COLUMNS
		var target := Vector2i(slot % columns, floori(float(slot) / columns))
		var here_columns := StashTab.STASH_COLUMNS if at["grid"] == SlotPayload.KIND_STASH else StashTab.BAG_COLUMNS
		var here := Vector2i(int(at["index"]) % here_columns, floori(float(at["index"]) / here_columns))
		var direction := Vector2i.ZERO
		if at["grid"] != grid:
			direction = Vector2i(1, 0) if grid == SlotPayload.KIND_BAG else Vector2i(-1, 0)
		elif here.x != target.x:
			direction = Vector2i(signi(target.x - here.x), 0)
		else:
			direction = Vector2i(0, signi(target.y - here.y))
		await tap(move_action(direction))
	var final := tab.cursor()
	trace("the Stash cursor stopped at %s, wanted %s %d" % [final, grid, slot])
	return final["grid"] == grid and int(final["index"]) == slot


# Chooses the entry of the open context menu whose text is [param text] (entries as built for it) with Up/Down and
# Enter.
func _menu_choose(entries: Array[Dictionary], text: String) -> bool:
	var menu := Overlay.menu()
	if not await until(func() -> bool: return menu.is_open(), 0.5):
		return false
	var row := -1
	var rows := 0
	for entry: Dictionary in entries:
		if bool(entry.get("separator", false)):
			continue
		if str(entry.get("text", "")) == text:
			row = rows
		rows += 1
	if row < 0:
		await tap(&"cancel")
		return false
	for _i in MAX_PRESSES:
		if menu.selected_index(0) == row:
			break
		await tap(&"move_s" if menu.selected_index(0) < row else &"move_n")
	if menu.selected_index(0) != row:
		await tap(&"cancel")
		return false
	await tap(&"confirm")
	report.count(&"keys:context_menu")
	return true


# The Bag tab's grid cell of bag slot [param slot] (columns 2-6).
static func _bag_cell(slot: int) -> Vector2i:
	return Vector2i(2 + slot % 5, floori(slot / 5.0))


# The Bag tab's grid cell of paperdoll slot [param slot] (columns 0-1).
static func _paperdoll_cell(slot: int) -> Vector2i:
	var left := BagTab.LEFT_COLUMN.find(slot)
	if left >= 0:
		return Vector2i(0, left)
	return Vector2i(1, maxi(BagTab.RIGHT_COLUMN.find(slot), 0))


