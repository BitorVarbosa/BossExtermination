class_name PlayerInput
extends Node
## The single gate for turn actions (ARCHITECTURE §10.2; DECISIONS U3, P2, G4, G18; UI_DESIGN 6.8, 6.12, 7.1): every
## source (keys, clicks, the hotbar, windows, prompts, context menus, drags, travel) calls request_action, request_skill
## or request_item. It ignores requests when the run ended or a modal is open, submits at idle, buffers one command
## while the replay plays (fast-forwarding it) and submits it when the replay ends, and shows every refusal where it
## happened. Commands are recorded as the player meant them and never turn into another command; free commands never
## come here.
##
## Why one gate: Unity let the hotbar, the bag and a click each submit on their own, so two rounds could resolve in one
## frame and input was dropped during playback (port spec ui_play #3, #25, #43). Here a command is either submitted now,
## held as the one buffered command (a newer one replaces it, Esc clears it, damage never discards it), or refused with
## the core's reason. A buffered step into a cell a hostile has since entered is refused ("Stopped: the Goblin moved
## into your path."), never turned into an attack, because the command names the cell, not the direction.

## Proposed: An action reached the core (accepted or refused).
signal action_submitted(action: Action, result: SubmitResult)

## Addition (DECISIONS JU5): an action is about to reach the core: what it acts on is still where it was (an item to
## drink is still in the bag), so a listener can read it before the round resolves.
signal action_submitting(action: Action)

## Proposed: The buffered command changed; null when cleared or submitted (the hotbar's Queued state and the queued-cell
## marker follow it).
signal buffer_changed(action: Action, source: Control)

## Addition: the fast-forward reasons (UI_DESIGN 6.8): a buffered command, an active mover, a held move key.
const FAST_BUFFER := &"buffer"
const FAST_MOVER := &"mover"
const FAST_HELD := &"held"

## Addition: the refusal a mover gets when it steps while the replay plays or a modal is open.
const NOT_IDLE_REASON := TurnSystem.BUSY_REASON

var _ctx: WorldContext = null
var _buffered: Action = null
var _buffered_source: Control = null
var _buffered_by_key: bool = false
var _buffered_cell: Vector2i = WorldView.NO_CELL
var _next_by_key: bool = false
var _last_by_key: bool = false
var _fast: Dictionary = {}


## Proposed: Binds the gate and follows ReplayPlayer.busy_changed.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"buffer", InputRouter.PRIORITY_BUFFER, _handle_buffer)
	if ctx.replay != null and not ctx.replay.busy_changed.is_connected(_on_busy_changed):
		ctx.replay.busy_changed.connect(_on_busy_changed)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)


## Submits [param action] now, buffers it while the replay plays, or ignores it (run ended, modal open); a refusal shows
## its reason (WorldContext.reject, shaking [param source]).
func request_action(action: Action, source: Control = null) -> void:
	var by_key := _next_by_key
	_next_by_key = false
	if action == null or not _accepting():
		return
	if _ctx.targeting != null and _ctx.targeting.is_active():
		return
	if _replay_busy():
		_set_buffer(action, source, by_key)
		return
	_last_by_key = by_key
	_submit(action, source, false, false)


## Proposed: The 7.1 entry of a skill: the pre-check (RunQueries.skill_ready), then a self skill is requested as a
## UseSkillAction and an aimed one opens targeting (a playing replay is skipped to its end), aimed at [param aim_at_id]
## when it is a valid target. The same skill again while it is aimed confirms (quick cast, U5); another aimed skill
## switches to it; a self skill pressed while aiming leaves targeting and is requested (digits always cast).
func request_skill(skill: SkillDef, source: Control = null, aim_at_id: int = 0) -> void:
	_next_by_key = false
	if skill == null or not _accepting():
		return
	var targeting := _ctx.targeting
	var aiming := targeting != null and targeting.is_active()
	if aiming and targeting.current_skill() == skill and targeting.current_stack_uid() == 0:
		if bool(Settings.get_value(Settings.QUICK_CAST)):
			targeting.confirm()
		return
	var reason := _ctx.queries.skill_ready(skill) if _ctx.queries != null else TurnSystem.UNABLE_REASON
	if not reason.is_empty():
		_ctx.reject(reason, source)
		return
	if not skill.needs_aim():
		if aiming:
			targeting.cancel()
		request_action(UseSkillAction.new(skill, null), source)
		return
	if targeting == null:
		return
	if aiming:
		targeting.begin_skill(skill, source, aim_at_id)
		return
	skip_replay(true)
	targeting.begin_skill(skill, source, aim_at_id)


## Proposed: The 7.1 entry of a bag item (RunQueries.item_check): equip, read, drink and eat are requested as actions;
## scrolls and wands open targeting. The same item again while it is aimed confirms (quick cast).
func request_item(stack_uid: int, source: Control = null) -> void:
	_next_by_key = false
	if not _accepting():
		return
	if stack_uid == 0:
		_ctx.reject(ItemUse.GONE_REASON, source)
		return
	# Gate C (GDD §14.2 "Recall mode"): the Scroll of Recall chooses its destination on the World Map, from the
	# hotbar's digit or click as from the Bag (ItemCommands.default_action).
	if _open_recall(stack_uid, source):
		return
	var targeting := _ctx.targeting
	var aiming := targeting != null and targeting.is_active()
	if aiming and targeting.current_stack_uid() == stack_uid:
		if bool(Settings.get_value(Settings.QUICK_CAST)):
			targeting.confirm()
		return
	var info := _ctx.queries.item_check(stack_uid) if _ctx.queries != null else {}
	var reason: String = info.get("reason", ItemUse.GONE_REASON)
	if not reason.is_empty():
		_ctx.reject(reason, source)
		return
	var kind: int = info.get("kind", Enums.ItemUseKind.NONE)
	if kind == Enums.ItemUseKind.CAST_AIMED:
		var skill: SkillDef = info.get("skill")
		if targeting == null or skill == null:
			return
		if not aiming:
			skip_replay(true)
		targeting.begin_item(stack_uid, skill, source)
		return
	if aiming:
		targeting.cancel()
	request_action(UseItemAction.new(stack_uid), source)


# Gate C: opens the World Map's Recall mode for the Scroll of Recall [param stack_uid] (its refusals other than "no
# destination chosen" are said instead); false for any other item, outside a hunt, or without the windows.
func _open_recall(stack_uid: int, source: Control) -> bool:
	if _ctx.windows == null or _ctx.session() == null or _ctx.run.player == null or _ctx.run.player.inventory == null:
		return false
	var bag := _ctx.run.player.inventory
	var stack := bag.stack_at(bag.find_uid(stack_uid))
	if stack == null or not WindowManager.is_recall_item(stack.def):
		return false
	var reason := str(_ctx.queries.item_check(stack_uid).get("reason", "")) if _ctx.queries != null else ""
	if not reason.is_empty() and reason != RecallEffect.NOT_A_DESTINATION:
		_ctx.reject(reason, source)
		return true
	if _ctx.targeting != null and _ctx.targeting.is_active():
		_ctx.targeting.cancel()
	_ctx.windows.open_recall(stack_uid)
	return true


## Proposed: Whether a command waits for the replay to end.
func has_buffered() -> bool:
	return _buffered != null


## Proposed: The buffered command, or null.
func buffered_action() -> Action:
	return _buffered


## Addition: the control the buffered command came from (a slot shows Queued), or null.
func buffered_source() -> Control:
	return _buffered_source


## Addition: the cell the queued marker outlines (a step, a bump, an attack), or (-1, -1).
func buffered_cell() -> Vector2i:
	return _buffered_cell


## Proposed: Drops the buffered command (Esc, 6.7 state 7).
func clear_buffer() -> void:
	if _buffered == null:
		return
	_buffered = null
	_buffered_source = null
	_buffered_by_key = false
	_set_queued(WorldView.NO_CELL)
	set_fast_forward_reason(FAST_BUFFER, false)
	buffer_changed.emit(null, null)


## Proposed: No replay plays, the run awaits the player and no modal is open.
func is_idle() -> bool:
	if _ctx == null or not _ctx.is_active() or Overlay.has_modal():
		return false
	if _replay_busy():
		return false
	return _ctx.run.turns != null and _ctx.run.turns.is_awaiting_player()


## Proposed: Tells the gate that the next request comes from a key (WorldInput), so a window it opens takes the
## keyboard (4.12, 6.1).
func mark_key_request() -> void:
	_next_by_key = true


## Proposed: Whether the last request came from a key.
func last_request_by_key() -> bool:
	return _last_by_key


## Addition: turns one reason of the ×2.5 fast-forward on or off (UI_DESIGN 6.8): a buffered command, an active mover
## (travel, walk, run, rest) or a held move key. The replay fast-forwards while any reason holds.
func set_fast_forward_reason(reason: StringName, on: bool) -> void:
	if on:
		_fast[reason] = true
	else:
		_fast.erase(reason)
	if _ctx != null and _ctx.replay != null:
		_ctx.replay.set_fast_forward(not _fast.is_empty())


## Addition: whether [param reason] keeps the fast-forward on.
func is_fast_forward_reason(reason: StringName) -> bool:
	return _fast.has(reason)


## Addition: the movers' door to the gate (Travel): submits [param action] only at idle and returns the core's answer
## without showing a refusal (the mover stops with its own reason). [param chained] makes the replay compile the next
## move wave with the chained timing (UI_DESIGN 8.2).
func submit_step(action: Action, chained: bool = true) -> SubmitResult:
	if action == null or not is_idle():
		return SubmitResult.rejected(NOT_IDLE_REASON)
	_last_by_key = false
	return _submit(action, null, chained, false, true)


## Addition: finishes the playing replay at once for a request that needs the post-round picture (UI_DESIGN 6.8: an
## aimed skill or item, the descend prompt, the leave dialog). With [param replace_buffer] the buffered command is
## dropped first: the new request replaces it.
func skip_replay(replace_buffer: bool = false) -> void:
	if replace_buffer:
		clear_buffer()
	if _ctx != null and _ctx.replay != null and _ctx.replay.is_busy():
		_ctx.replay.skip_to_end()


# --- Internals ------------------------------------------------------------------------------------------------------


func _accepting() -> bool:
	return _ctx != null and _ctx.is_active() and not Overlay.has_modal()


func _replay_busy() -> bool:
	return _ctx != null and _ctx.replay != null and _ctx.replay.is_busy()


func _set_buffer(action: Action, source: Control, by_key: bool) -> void:
	_buffered = action
	_buffered_source = source
	_buffered_by_key = by_key
	_set_queued(_marker_cell(action))
	set_fast_forward_reason(FAST_BUFFER, true)
	buffer_changed.emit(action, source)


# Submits [param action] to the core: the replay's chained timing first, then RunSession.submit, the refusal feedback
# (unless [param quiet]) and action_submitted.
func _submit(action: Action, source: Control, chained: bool, buffered: bool, quiet: bool = false) -> SubmitResult:
	if _ctx.replay != null:
		_ctx.replay.set_chained(chained)
	action_submitting.emit(action)
	var result := _ctx.run.submit(action)
	if not result.accepted and not quiet:
		_show_refusal(action, result.reason, source, buffered)
	action_submitted.emit(action, result)
	return result


# UI_DESIGN 6.12: plain movement refusals (a wall, a corner squeeze, a neutral blocker) only log; a buffered step into
# a cell a hostile has since entered names it (the buffered command changed under the player).
func _show_refusal(action: Action, reason: String, source: Control, _was_buffered: bool) -> void:
	var movement := false
	var text := reason
	if action is MoveAction:
		var foe := _hostile_on((action as MoveAction).to)
		if foe != null:
			text = "Stopped: %s moved into your path." % foe.the_name(false)
		else:
			movement = reason in [MoveAction.WALL_REASON, MoveAction.CORNER_REASON, MoveAction.BLOCKED_REASON,
				MoveAction.FAR_REASON]
	_ctx.reject(text, source, movement)


func _hostile_on(cell: Vector2i) -> Entity:
	var hero := _ctx.player()
	var dfloor := _ctx.run.current_floor if _ctx.run != null else null
	if hero == null or dfloor == null:
		return null
	var foe := dfloor.occupancy.combatant_at(cell)
	if foe != null and foe != hero and hero.is_hostile_to(foe) and dfloor.is_visible(cell):
		return foe
	return null


# The cell a buffered command acts on: a step's destination, a bump's or a basic attack's aim, an interaction's target.
func _marker_cell(action: Action) -> Vector2i:
	if action is MoveAction:
		return (action as MoveAction).to
	if action is UseSkillAction:
		var cast := action as UseSkillAction
		if cast.skill != null and cast.skill.is_basic and cast.plan != null and not cast.plan.selections.is_empty():
			return cast.plan.selections[0].aim
	if action is InteractAction and _ctx.run != null and _ctx.run.registry != null:
		var target := _ctx.run.registry.get_entity((action as InteractAction).target_id)
		if target != null:
			return target.cell
	return WorldView.NO_CELL


func _set_queued(cell: Vector2i) -> void:
	_buffered_cell = cell
	if _ctx != null and _ctx.world != null and _ctx.world.overlays() != null:
		_ctx.world.overlays().set_queued(cell)


# The replay stopped blocking: the buffered command goes through the same gate, as the player meant it (6.8).
func _on_busy_changed(busy: bool) -> void:
	if busy or _buffered == null or _replay_busy():
		return
	var action := _buffered
	var source := _buffered_source
	var by_key := _buffered_by_key
	clear_buffer()
	if not _accepting():
		return
	if _ctx.targeting != null and _ctx.targeting.is_active():
		return
	_last_by_key = by_key
	_submit(action, source, action is MoveAction, true)


# 6.7 state 7: Esc clears the buffered command.
func _handle_buffer(event: InputEvent) -> bool:
	if InputRouter.matches(event, &"cancel") and has_buffered():
		clear_buffer()
		return true
	return false


# A modal takes the player's attention: the buffered command is dropped (it would otherwise run behind the dialog).
func _on_modal_changed(top: Control) -> void:
	if top != null:
		clear_buffer()


func _on_run_ended(_result: RunResult) -> void:
	clear_buffer()
	_fast.clear()
	if _ctx != null and _ctx.replay != null:
		_ctx.replay.set_fast_forward(false)
