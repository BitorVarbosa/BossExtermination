class_name AutoplayDriver
extends RefCounted
## The door of the presentation an autoplay run plays through (M17 integration; ARCHITECTURE §10.2; UI_DESIGN 6.2,
## 6.8, 7.1). This base class is the "api" mode: every turn command goes through the entry point the UI itself uses
## (PlayerInput.request_action for steps, bumps and gear; request_skill and request_item, the 7.1 entries, which open
## targeting for aimed casts that Targeting then confirms; WorldInput.perform for wait, pick up, descend and leave; the
## RunDialogs buttons for the descend prompt, the leave dialog and the abandon), never straight into the TurnSystem.
## AutoplayKeys and AutoplayMouse replace each verb with real InputMap key events or real mouse events; a verb they
## cannot play that way is recorded as a gap and played here instead, so the run goes on.
##
## It also owns the frame-level waiting every mode needs: until a round resolved (with the core's refusal or the UI's
## rejection noticed), until the screen is at rest (the replay caught up, no mover, the run awaiting the player: a
## soft-lock when that never comes), and real-time waits for the dialogs' confirm grace.

## A round resolved (or the run ended).
const DONE := &"done"
## The core refused the command, or the UI rejected it (a warning line).
const REFUSED := &"refused"
## Nothing happened in time.
const NOTHING := &"nothing"

## The intents the bot's actions become (see [method intent_of]).
const STEP := &"step"
const MELEE := &"melee"
const INTERACT := &"interact"
const PICKUP := &"pickup"
const WAIT := &"wait"
const DESCEND := &"descend"
const CAST_SELF := &"cast_self"
const CAST_AT := &"cast_at"
const USE := &"use"
const USE_AT := &"use_at"
const EQUIP := &"equip"
const UNEQUIP := &"unequip"
const MOVE_EQUIPPED := &"move_equipped"
const DROP := &"drop"

## The longest wait for a command's round, in real seconds (the replay is skipped or instant for most commands).
const ROUND_WAIT := 4.0
## The confirm grace of dialogs and the quantity picker (0.25 s) plus a margin.
const GRACE := 0.3

## Prints a TRACE line for every intent, gap and refusal (the command line's --trace).
static var tracing: bool = false

## The run's spec.
var spec: AutoplaySpec = null
## The stage (scene, context, run, sink).
var stage: AutoplayStage = null
## The context (its fields are dropped when the run ends: check [method alive]).
var ctx: DungeonContext = null
## The run.
var run: RunSession = null
## The tree.
var tree: SceneTree = null
## The run's report (tally and gaps).
var report: AutoplayReport = null
## The last refusal or rejection seen by a verb.
var last_refusal: String = ""
## The refusals of the run's own commands that the core gave (a validated command refused is a defect).
var core_refusals: PackedStringArray = PackedStringArray()
## The problems the driver itself saw while playing (a click that reached a second layer...); the player moves them into
## the run's checks.
var issues: PackedStringArray = PackedStringArray()

var _watching: bool = false
var _refusal: String = ""
var _core_refused: bool = false


## Binds the driver to [param p_stage]'s run.
func setup(p_spec: AutoplaySpec, p_stage: AutoplayStage, p_report: AutoplayReport, p_tree: SceneTree) -> void:
	spec = p_spec
	stage = p_stage
	ctx = p_stage.ctx
	run = p_stage.run
	report = p_report
	tree = p_tree
	ctx.input.action_submitted.connect(_on_action_submitted)
	ctx.messages.line_added.connect(_on_line_added)
	ctx.messages.line_merged.connect(_on_line_added)


## Drops the driver's connections (before the scene is freed).
func teardown() -> void:
	if alive():
		if ctx.input.action_submitted.is_connected(_on_action_submitted):
			ctx.input.action_submitted.disconnect(_on_action_submitted)
		if ctx.messages.line_added.is_connected(_on_line_added):
			ctx.messages.line_added.disconnect(_on_line_added)
		if ctx.messages.line_merged.is_connected(_on_line_added):
			ctx.messages.line_merged.disconnect(_on_line_added)


## The mode's name ("api", "keys", "mouse").
func mode_name() -> StringName:
	return AutoplaySpec.MODE_API


# --- state ----------------------------------------------------------------------------------------------------------


## Whether the context still holds the run (the scene drops it once the run ended).
func alive() -> bool:
	return ctx != null and ctx.run != null and ctx.input != null


## Whether the run ended.
func run_over() -> bool:
	return run == null or run.ended or not alive()


## The round counter.
func round_index() -> int:
	return run.turns.round_index if run != null and run.turns != null else -1


## The screen shows the run at rest: no batch queued or playing, no mover, the run awaits the player.
func is_idle() -> bool:
	if run_over():
		return true
	var replay := ctx.replay
	if replay.is_busy() or replay.pending_batches() > 0:
		return false
	if ctx.travel != null and ctx.travel.is_active():
		return false
	return run.turns.is_awaiting_player()


## Waits until [method is_idle] (or the run ended); false when [param seconds] pass with no round resolving meanwhile
## (a soft-lock: input never returns).
func settle(seconds: float) -> bool:
	var last_round := round_index()
	var deadline := _now() + seconds
	while not is_idle():
		if round_index() != last_round:
			last_round = round_index()
			deadline = _now() + seconds
		if _now() > deadline:
			return false
		await tree.process_frame
	return true


## Waits one frame.
func frame() -> void:
	await tree.process_frame


## Waits [param count] frames.
func frames(count: int) -> void:
	for _i in count:
		await tree.process_frame


## Waits [param seconds] of real time (frames keep running).
func wait_real(seconds: float) -> void:
	var deadline := _now() + seconds
	while _now() < deadline:
		await tree.process_frame


## Waits until [param condition] returns true, at most [param seconds]; returns whether it did.
func until(condition: Callable, seconds: float = 2.0) -> bool:
	var deadline := _now() + seconds
	while not bool(condition.call()):
		if _now() > deadline:
			return false
		await tree.process_frame
	return true


## Prints [param text] as a TRACE line with the run and the round when [member tracing] is on.
func trace(text: String) -> void:
	if tracing:
		print("TRACE run %d r%d %s: %s" % [spec.index if spec != null else -1, round_index(), mode_name(), text])


## Starts noticing refusals of the driver's own commands.
func begin_watch() -> void:
	_watching = true
	_refusal = ""
	_core_refused = false


## Waits for the round after [param before] (or the run's end, or a refusal) and returns DONE, REFUSED or NOTHING.
func finish(before: int, seconds: float = ROUND_WAIT) -> StringName:
	var deadline := _now() + seconds
	while true:
		if run_over() or round_index() > before:
			_watching = false
			return DONE
		if not _refusal.is_empty():
			# A refusal never resolves a round; one more frame lets a late round show (a buffered command).
			await tree.process_frame
			if run_over() or round_index() > before:
				_watching = false
				return DONE
			last_refusal = _refusal
			_watching = false
			return REFUSED
		if _now() > deadline:
			_watching = false
			return NOTHING
		await tree.process_frame
	return NOTHING


## Records a problem the driver saw while playing an action.
func flag(text: String) -> void:
	issues.append(text)
	trace("PROBLEM " + text)


## Stops noticing refusals (a path gave up before its round).
func end_watch() -> void:
	_watching = false


## Whether the last REFUSED came from the core (action_submitted), not a UI rejection.
func refused_by_core() -> bool:
	return _core_refused


# --- intents ----------------------------------------------------------------------------------------------------


## The intent of the bot's [param action]: {kind, action, cell, target_id, skill, uid, slot, to_slot, count, way}
## ("way": the door's way to play it, see [method ways]; -1 lets the door choose).
func intent_of(action: Action) -> Dictionary:
	var intent := {"kind": WAIT, "action": action, "cell": DungeonView.NO_CELL, "target_id": 0, "skill": null,
		"uid": 0, "slot": -1, "to_slot": -1, "count": 0, "way": -1}
	if action is MoveAction:
		intent["kind"] = STEP
		intent["cell"] = (action as MoveAction).to
	elif action is UseSkillAction:
		var cast := action as UseSkillAction
		intent["skill"] = cast.skill
		var selection: TargetSelection = cast.plan.selections[0] if cast.plan != null \
				and not cast.plan.selections.is_empty() else null
		if selection != null:
			intent["cell"] = selection.aim
			intent["target_id"] = _target_of(selection)
		if cast.skill.is_basic:
			intent["kind"] = MELEE
		elif cast.skill.needs_aim():
			intent["kind"] = CAST_AT
		else:
			intent["kind"] = CAST_SELF
	elif action is UseItemAction:
		var use := action as UseItemAction
		intent["uid"] = use.stack_uid
		if use.plan != null and not use.plan.selections.is_empty():
			intent["kind"] = USE_AT
			var selection := use.plan.selections[0]
			intent["cell"] = selection.aim
			intent["target_id"] = _target_of(selection)
		elif ItemUse.kind_of(_def_of(use.stack_uid)) == Enums.ItemUseKind.EQUIP:
			intent["kind"] = EQUIP
		else:
			intent["kind"] = USE
	elif action is InteractAction:
		intent["kind"] = INTERACT
		intent["target_id"] = (action as InteractAction).target_id
		var target := run.registry.get_entity(intent["target_id"])
		intent["cell"] = target.cell if target != null else DungeonView.NO_CELL
	elif action is PickupAction:
		intent["kind"] = PICKUP
	elif action is DropAction:
		intent["kind"] = DROP
		intent["uid"] = (action as DropAction).stack_uid
		intent["count"] = (action as DropAction).count
	elif action is EquipAction:
		var equip := action as EquipAction
		if equip.from_slot >= 0:
			intent["kind"] = MOVE_EQUIPPED
			intent["slot"] = equip.from_slot
			intent["to_slot"] = equip.slot
		else:
			intent["kind"] = EQUIP
			intent["uid"] = equip.stack_uid
			intent["slot"] = equip.slot
	elif action is UnequipAction:
		intent["kind"] = UNEQUIP
		intent["slot"] = (action as UnequipAction).slot
	elif action is DescendAction:
		intent["kind"] = DESCEND
	return intent


## Whether [param intent] uses the stash chest of the open stash session again (DECISIONS G24; RunPlayBot's second
## visit, "stash_rebump"): an InteractAction on the living stash chest while [member RunSession.stash_open]. The keys
## and the mouse show the Stash tab there for free instead of bumping the chest again (WorldInput.show_open_stash; G20:
## opening a window is free; the feature chip's "[E] Show the stash"), so no round resolves through them; the api door
## still submits the bump, which the core accepts (a turn: the session shows again).
func rebumps_open_stash(intent: Dictionary) -> bool:
	if StringName(intent.get("kind", &"")) != INTERACT or run_over() or not run.stash_open or run.registry == null:
		return false
	var target := run.registry.get_entity(int(intent.get("target_id", 0)))
	return target != null and target.is_alive() and target.interact == Enums.InteractKind.STASH


## Whether the free show of the open stash happened: the round is still [param before] and the Character window is
## open on its Stash tab, with the keyboard when [param by_key] and without it otherwise (6.1: a key's window takes the
## keyboard, a click's does not).
func stash_shown(before: int, by_key: bool) -> bool:
	if not alive() or round_index() != before or ctx.windows == null:
		return false
	var window := ctx.windows.character()
	if window == null or not window.is_open() or window.current_tab() != WindowManager.TAB_STASH:
		return false
	return (ctx.router.keyboard_owner() == window) == by_key


## The Character window's state as a short text for gap lines ("open on stash, keyboard: world").
func character_text() -> String:
	if not alive() or ctx.windows == null or ctx.windows.character() == null:
		return "no Character window"
	var window := ctx.windows.character()
	var holder := ctx.router.keyboard_owner()
	return "%s, keyboard: %s" % ["open on %s" % window.current_tab() if window.is_open() else "closed",
		"world" if holder == null else ("the Character window" if holder == window else String(holder.name))]


## Whether this door can play [method look_nearest] now and leave look mode without acting (the api door and the keys
## always can: they end it directly or with Esc).
func can_look_nearest() -> bool:
	return true


## How many ways this door has to play the extra [param kind] of AutoplayChores (&"wait", &"travel"; 1 for the
## others): the chores rotate through them, the n-th time an extra is played in a run taking way n. The api door has one
## way for each.
func ways(_kind: StringName) -> int:
	return 1


## The intent of waiting one turn through way [param way] of this door (see [method ways]).
func wait_intent(way: int) -> Dictionary:
	var intent := intent_of(WaitAction.new())
	intent["way"] = way
	return intent


## Plays [param intent] through this mode's door; returns DONE, REFUSED or NOTHING. The base class plays every intent
## through the UI's own entry points (the api mode). The keys and the mouse play a re-bump of the open stash
## ([method rebumps_open_stash]) as its free show, checked, and then the bump through [method api_act], so a run plays
## the same rounds in every door.
func act(intent: Dictionary) -> StringName:
	report.count(StringName("api:%s" % intent["kind"]))
	var outcome := await api_act(intent)
	trace("%s %s -> %s" % [intent["kind"], intent_text(intent), outcome])
	return outcome


## The api door for [param intent] (the subclasses fall back to it after a gap).
func api_act(intent: Dictionary) -> StringName:
	if run_over():
		return DONE
	var before := round_index()
	begin_watch()
	match intent["kind"]:
		CAST_SELF:
			ctx.input.request_skill(intent["skill"] as SkillDef)
		CAST_AT:
			ctx.input.request_skill(intent["skill"] as SkillDef, null, int(intent["target_id"]))
			_aim_and_confirm(intent["cell"])
		USE, EQUIP:
			ctx.input.request_item(int(intent["uid"]))
		USE_AT:
			ctx.input.request_item(int(intent["uid"]))
			_aim_and_confirm(intent["cell"])
		WAIT:
			ctx.world_input.perform(&"wait")
		PICKUP:
			ctx.world_input.perform(&"pick_up")
		DESCEND:
			ctx.world_input.perform(&"descend")
			var prompt := ctx.dialogs.dialog_of(&"descend") if alive() else null
			if prompt != null:
				report.count(&"descend_prompt")
				prompt.press(&"down")
		_:
			ctx.input.request_action(intent["action"] as Action)
	return await finish(before)


# --- flows ----------------------------------------------------------------------------------------------------------


## The leave flow on the exit door (DECISIONS S3, UI_DESIGN 4.17): the request opens the dialog; with [param
## stay_first] the player first answers Stay and asks again; then Leave. True once the run ended.
func leave(stay_first: bool) -> bool:
	if run_over():
		return true
	if stay_first:
		ctx.world_input.perform(&"leave")
		var first := await _await_dialog(&"leave")
		if first == null:
			return false
		first.press(&"stay")
		report.count(&"leave_stay")
		await frame()
	if run_over():
		return true
	ctx.world_input.perform(&"leave")
	var dialog := await _await_dialog(&"leave")
	if dialog == null:
		return false
	dialog.press(&"leave")
	return await until(run_over, 5.0)


## Abandons the run through the escape menu (UI_DESIGN 4.16): Menu, Abandon run, then the confirmation (the held
## button for ironman). True once the run ended.
func abandon() -> bool:
	if run_over():
		return true
	ctx.dialogs.open_escape_menu()
	var menu := await _await_dialog(&"menu")
	if menu == null:
		return false
	menu.press(&"abandon")
	var confirm := await _await_dialog(&"abandon")
	if confirm == null:
		return false
	confirm.press(&"abandon")
	return await until(run_over, 5.0)


# --- free commands and the other actions of 6.2 (the subclasses play them by keys or clicks) ---------------------


## Spends one attribute point on [param attribute] (the Stats tab's Apply; free). True when it was spent.
func allocate(attribute: StringName) -> bool:
	await frame()
	return run.allocate_points({attribute: 1}).is_empty()


## Sorts the bag (free).
func bag_sort() -> bool:
	await frame()
	run.bag_sort()
	return true


## Splits the stack in bag slot [param slot] (the quantity picker's default, half; free).
func bag_split(slot: int) -> bool:
	await frame()
	var stack := run.player.inventory.stack_at(slot)
	if stack == null or stack.count < 2:
		return false
	return run.bag_split(slot, maxi(1, floori(stack.count / 2.0))).is_empty()


## Moves the stack in bag slot [param from_slot] to [param to_slot] (free).
func bag_move(from_slot: int, to_slot: int) -> bool:
	await frame()
	return run.bag_move(from_slot, to_slot).is_empty()


## Moves the whole stack of bag slot [param slot] into the open stash (free).
func stash_deposit(slot: int) -> bool:
	await frame()
	var stack := run.player.inventory.stack_at(slot)
	return stack != null and run.stash_deposit(slot, stack.count, -1).is_empty()


## Moves the whole stack of stash slot [param slot] into the bag (free).
func stash_withdraw(slot: int) -> bool:
	await frame()
	var stack := run.stash.stack_at(slot)
	return stack != null and run.stash_withdraw(slot, stack.count).is_empty()


## Deposits everything the stash takes (free).
func stash_deposit_all() -> bool:
	await frame()
	return run.stash_deposit_all().is_empty()


## Starts resting (Shift+R; UI_DESIGN 6.9) and waits until it stops. DONE when at least one round rested.
func rest() -> StringName:
	var before := round_index()
	var reason := ctx.travel.rest()
	if not reason.is_empty():
		last_refusal = reason
		return REFUSED
	await settle(30.0)
	return DONE if round_index() > before else NOTHING


## Travels to [param cell] (acting on [param target_id] on arrival when [param act_on_arrival]) through way
## [param way] of this door ([method ways]; -1: the door chooses) and waits until it stops.
func travel(cell: Vector2i, target_id: int, act_on_arrival: bool, _way: int = -1) -> StringName:
	var before := round_index()
	if not ctx.travel.travel_to(cell, target_id, act_on_arrival):
		return REFUSED
	await settle(30.0)
	return DONE if round_index() > before else NOTHING


## Runs in [param direction] (Shift + a move key; UI_DESIGN 6.9) and waits until it stops.
func run_toward(direction: Vector2i) -> StringName:
	var before := round_index()
	if not ctx.travel.run_toward(direction):
		return REFUSED
	await settle(30.0)
	return DONE if round_index() > before else NOTHING


## Hold-to-walk needs a held key: only the keys mode plays it (the api and the mouse travel instead).
func hold_walk(_direction: Vector2i, _seconds: float) -> StringName:
	await frame()
	return NOTHING


## Takes a bound skill off the hotbar and puts it back on the same slot (free; UI_DESIGN 6.2 "Remove from the hotbar",
## "Put on the hotbar"): true when both steps showed in the bar's model.
func hotbar_binding() -> bool:
	var pick := hotbar_pick()
	if pick.is_empty():
		return false
	await frame()
	var index: int = pick["index"]
	var skill: SkillDef = pick["skill"]
	ctx.hotbar.clear_slot(index)
	var removed := ctx.hotbar.is_empty(index)
	ctx.hotbar.assign(index, HotbarModel.KIND_SKILL, String(skill.id))
	return removed and ctx.hotbar.skill_at(index, run) == skill


## The first hotbar slot holding a skill the Skills tab lists (a non-basic skill the hero has now), as {index, skill},
## or {} when none. A binding whose skill the hero lost (the Fire Staff that grants Fireball taken off) stays on the bar
## in the Unavailable state (UI_DESIGN 3.5) and the Skills tab no longer lists it, so its row cannot put it back: it is
## skipped.
func hotbar_pick() -> Dictionary:
	if not alive() or ctx.hotbar == null or run.player == null or run.player.skills == null:
		return {}
	var available := run.player.skills.available()
	for index in HotbarModel.SLOT_COUNT:
		var skill := ctx.hotbar.skill_at(index, run)
		if skill != null and not skill.is_basic and available.has(skill):
			return {"index": index, "skill": skill}
	return {}


## `>` from afar (UI_DESIGN 6.2): travel to the known stairs, then go down (the descend prompt answered Go down).
## DONE once the floor changed.
func descend_far() -> StringName:
	var floor_before := run.floor_index
	ctx.world_input.perform(&"descend")
	var prompt := await settle_or_dialog(&"descend", 30.0)
	if prompt != null:
		report.count(&"descend_prompt")
		prompt.press(&"down")
	await settle(30.0)
	return DONE if run_over() or run.floor_index != floor_before else NOTHING


## `<` from afar (UI_DESIGN 6.2, 4.17): travel to the exit door, then the leave dialog's Leave. True once the run
## ended; false when the travel stopped short (a hostile came into view) and the run goes on.
func leave_far() -> bool:
	ctx.world_input.perform(&"leave")
	var dialog := await settle_or_dialog(&"leave", 30.0)
	if dialog == null:
		return run_over()
	dialog.press(&"leave")
	return await until(run_over, 5.0)


## Travel next to the distant visible hostile [param target_id], then attack it (6.5's click; the keyboard's look mode
## Enter); waits until the travel stops. DONE when a round resolved.
func attack_far(target_id: int) -> StringName:
	var target := run.registry.get_entity(target_id)
	if target == null or not target.is_alive():
		return NOTHING
	var before := round_index()
	if not ctx.travel.travel_to(target.cell, target_id, true):
		return REFUSED
	await settle(30.0)
	return DONE if round_index() > before else NOTHING


## Waits until the dialog of [param kind] shows (returned), or the screen is at rest or the run ended (null); also
## null after [param seconds] without a round resolving (a soft-lock the caller's settle reports).
func settle_or_dialog(kind: StringName, seconds: float) -> GameDialog:
	var last_round := round_index()
	var deadline := _now() + seconds
	while _now() < deadline:
		if not alive():
			return null
		var dialog := ctx.dialogs.dialog_of(kind)
		if dialog != null:
			return dialog
		if is_idle():
			return null
		if round_index() != last_round:
			last_round = round_index()
			deadline = _now() + seconds
		await tree.process_frame
	return null


## Look mode on the nearest hostile (Tab) or the hero, a few cursor moves, then out (free; UI_DESIGN 7.12).
func look() -> bool:
	await frame()
	ctx.look.begin()
	ctx.look.move_cursor(Vector2i(1, 0))
	var ok := ctx.look.is_active()
	ctx.look.end_look()
	return ok


## Look mode on the nearest visible hostile, then out (free; 6.2 "Look at the nearest enemy": Tab, or a click on its
## In-view row). True when look mode started on that hostile.
func look_nearest() -> bool:
	await frame()
	var order := LookMode.hostile_order(run)
	if order.is_empty():
		return false
	ctx.look.begin(order[0].cell, order[0].id)
	var ok := ctx.look.is_active() and ctx.look.looked_entity_id() == order[0].id
	ctx.look.end_look()
	return ok


## Inspects the nearest visible hostile (v) and closes the window (free; 4.13).
func inspect() -> bool:
	await frame()
	var order := LookMode.hostile_order(run)
	if order.is_empty():
		return false
	ctx.windows.open_inspect(order[0].id, false)
	var window := ctx.windows.inspect()
	var ok := window != null and window.is_open()
	if ok:
		window.close()
	return ok


## Opens and closes the map overlay (m; 4.15).
func toggle_map() -> bool:
	await frame()
	ctx.windows.toggle_map()
	var ok := ctx.windows.is_map_open()
	ctx.windows.toggle_map()
	return ok and not ctx.windows.is_map_open()


## Opens and closes the Messages window (p; 4.14).
func messages() -> bool:
	await frame()
	ctx.windows.toggle_messages(false)
	var window := ctx.windows.messages()
	var ok := window != null and window.is_open()
	if ok:
		window.close()
	return ok


## Opens and closes the help overlay (F1; 4.24).
func help() -> bool:
	HelpOverlay.open_modal()
	var ok := Overlay.has_modal()
	await close_top_modal()
	return ok and not Overlay.has_modal()


## Turns the danger map on and off (f; 3.7).
func danger_map() -> bool:
	await frame()
	ctx.hints.set_danger_map(true)
	var ok := ctx.hints.is_danger_map_on()
	ctx.hints.set_danger_map(false)
	return ok


## Opens the escape menu and resumes (Esc; 4.16).
func escape_menu() -> bool:
	ctx.dialogs.open_escape_menu()
	var menu := await _await_dialog(&"menu")
	if menu == null:
		return false
	menu.press(&"resume")
	await frame()
	return ctx.dialogs.dialog_of(&"menu") == null


# --- helpers for every mode -------------------------------------------------------------------------------------


## The live dialog of [param kind] (RunDialogs.dialog_of) once it shows, or null after [param seconds].
func _await_dialog(kind: StringName, seconds: float = 2.0) -> GameDialog:
	var deadline := _now() + seconds
	while _now() < deadline:
		if not alive():
			return null
		var dialog := ctx.dialogs.dialog_of(kind)
		if dialog != null:
			return dialog
		await tree.process_frame
	return null


## Closes the top modal by its own cancel path (Overlay.pop_modal when it has none).
func close_top_modal() -> void:
	var top := Overlay.top_modal()
	if top == null:
		return
	if top is GameDialog:
		var dialog := top as GameDialog
		if dialog.spec != null and dialog.spec.cancel_id != &"":
			dialog.press(dialog.spec.cancel_id)
		else:
			dialog.close()
	elif top.has_method(&"close_overlay"):
		top.call(&"close_overlay")
	elif top.has_method(&"close_prompt"):
		top.call(&"close_prompt")
	else:
		Overlay.pop_modal(top)
	await tree.process_frame


# Aims the open targeting at [param cell] when it is not aimed there, then confirms (the api door of 7.5-7.7).
func _aim_and_confirm(cell: Vector2i) -> void:
	if not alive() or not ctx.targeting.is_active():
		return
	var preview := ctx.targeting.preview()
	if preview == null or not preview.has_aim or preview.aim != cell:
		ctx.targeting.set_aim(cell)
	ctx.targeting.confirm()


## The intent as a short text for gap and problem lines ("cell (3, 4), skill.fireball, uid 12").
static func intent_text(intent: Dictionary) -> String:
	var parts := PackedStringArray()
	if intent["cell"] != DungeonView.NO_CELL:
		parts.append("cell %s" % intent["cell"])
	if intent["skill"] != null:
		parts.append(String((intent["skill"] as SkillDef).id))
	if int(intent["uid"]) != 0:
		parts.append("uid %d" % intent["uid"])
	if int(intent["slot"]) >= 0:
		parts.append("slot %d" % intent["slot"])
	return ", ".join(parts)


# The entity a selection names, else the combatant on its aim.
func _target_of(selection: TargetSelection) -> int:
	return selection.entity_ids[0] if not selection.entity_ids.is_empty() else _id_at(selection.aim)


func _id_at(cell: Vector2i) -> int:
	var e := run.current_floor.occupancy.combatant_at(cell) if run.current_floor != null else null
	return e.id if e != null else 0


func _def_of(uid: int) -> ItemDef:
	var bag := run.player.inventory
	var stack := bag.stack_at(bag.find_uid(uid))
	return stack.def if stack != null else null


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _on_action_submitted(action: Action, result: SubmitResult) -> void:
	if result == null or result.accepted or not _watching:
		return
	_refusal = result.reason
	_core_refused = true
	var script := action.get_script() as Script if action != null else null
	core_refusals.append("%s: %s" % [String(script.get_global_name()) if script != null else "?", result.reason])


func _on_line_added(entry: Dictionary) -> void:
	if not _watching:
		return
	if StringName(str(entry.get("tone", ""))) == DungeonContext.TONE_WARNING and _refusal.is_empty():
		_refusal = str(entry.get("text", ""))
