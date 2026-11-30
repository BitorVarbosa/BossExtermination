class_name Tips
extends Node
## The one-time tips (UI_DESIGN 4.21): each shown once per device (Settings.tip_shown, mark_tip_shown; the Show tips
## setting) as a ToastTip and an info log line, at the moments the table names (the first run, the exit door at the
## start, the first hostile in view, the first targeting, the first pickup, the first window taking the arrow keys, the
## first stairs in view, low health). It follows the context's signals itself; other modules
## may call show_tip. A child of hud.tscn (%Tips).
##
## Triggers it follows itself: the run start (first run, and the exit door when the hero starts beside it), Targeting
## (first targeting), InputRouter.keyboard_owner_changed (first window
## taking the arrow keys) and the replayed PICKUP of the hero (first pickup). The HUD calls [method check_state] when
## the replay has caught up: the first hostile in view, the first stairs in view, low health.
##
## Modals: toasts sit above modals (2.4, so a save error stays readable), so a tip shown just before a modal opens (F1
## right after the run starts) would cover the modal's footer until it timed out. When a modal opens (Overlay.
## modal_changed) the tip toasts on screen are hidden at once, and once the last modal closes each shows again for the
## time it had left (at least [constant RESUME_MIN] s): the modal pauses them, as it holds the queued tips. The tip was
## already logged and marked shown, so nothing is logged twice.
##
## The run's end: the HUD keeps processing through the end transition (the leave fade, the death darkening) and the
## summary follows, so a tip still queued then (the exit-door tip held behind the leave dialog) would show over them and
## be marked shown without any run having shown it. Once the run ended (RunSession.run_ended, or [member RunSession.
## ended] when a check comes first) the queue and the hidden tips are dropped unmarked and no tip shows: the next run
## shows them.

## Proposed: The first run start.
const TIP_FIRST_RUN := &"first_run"

## Proposed: The first time the hero stands next to the exit door at a run start.
const TIP_EXIT_DOOR := &"exit_door"

## Proposed: The first hostile in view.
const TIP_FIRST_HOSTILE := &"first_hostile"

## Proposed: The first targeting.
const TIP_FIRST_TARGETING := &"first_targeting"

## Proposed: The first pickup.
const TIP_FIRST_PICKUP := &"first_pickup"

## Proposed: The first window that takes the arrow keys.
const TIP_WINDOW_KEYS := &"window_keys"


## Proposed: The first stairs in view.
const TIP_FIRST_STAIRS := &"first_stairs"


## Proposed: The first time at 25 % HP or less.
const TIP_LOW_HEALTH := &"low_health"

## Proposed: The tip texts of UI_DESIGN 4.21, by tip id.
const TEXTS := {
	TIP_FIRST_RUN: "Click a cell to walk there, or use the arrow keys. Walk into an enemy to attack it.",
	TIP_EXIT_DOOR: "This door is the exit. Leaving through it ends the run with your finds.",
	TIP_FIRST_HOSTILE: "Enemies act after you. Press 1-9 or click the hotbar to cast; Tab looks at the nearest enemy.",
	TIP_FIRST_TARGETING: "Aim with the mouse or the arrow keys. Enter or the same key again casts; Esc cancels.",
	TIP_FIRST_PICKUP: "Items go to your bag (I). Double-click an item to use or equip it.",
	TIP_WINDOW_KEYS: "The window has the arrow keys now. Tab or a click on the map gives them back.",
	TIP_FIRST_STAIRS: "Stairs down (>): you can't come back up, and items left on this floor are lost.",
	TIP_LOW_HEALTH: "Low health: drink a potion (q), or rest (Shift+R) when no enemy is in view.",
}

## Proposed addition: The health fraction at or below which the low-health tip shows.
const LOW_HEALTH := 0.25
## Proposed addition: Seconds between two tip toasts.
const TIP_GAP := 3.0
## Addition: the shortest time a tip a modal hid shows again for when the modal closes.
const RESUME_MIN := 1.5

var _ctx: DungeonContext = null
var _queue: Array[StringName] = []
var _next_at: float = 0.0
# True until the replay has played its first batch (the opening), so the run start's tips follow its lines.
var _waiting: bool = false
# The tip toasts a modal hid, shown again when the last modal closes: text -> the seconds they had left.
var _interrupted: Dictionary[String, float] = {}


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)
	_interrupted.clear()


## Proposed: Connects to the signals that trigger tips and queues the run-start tips (shown once the replay has played
## the opening batch).
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx == null:
		return
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)
	_link(ctx.run.run_ended if ctx.run != null else Signal(), _on_run_ended)
	if ctx.targeting != null:
		_link(ctx.targeting.targeting_started, _on_targeting_started)
	if ctx.router != null:
		_link(ctx.router.keyboard_owner_changed, _on_keyboard_owner_changed)
	if ctx.replay != null:
		_link(ctx.replay.event_played, _on_event_played)
		_link(ctx.replay.caught_up, _on_caught_up)
		_waiting = true
	_on_run_started()


## Proposed: Shows [param tip_id] if tips are on and it was never shown on this device; returns whether it will show.
## Tips come one at a time ([constant TIP_GAP] apart) and only while the replay is idle, so the run start's tips follow
## the opening lines instead of piling up three toasts on the first frame; and never while a modal is open (the map
## overlay, a dialog): toasts sit above modals (2.4, for save errors), and a tip there would cover the modal's own
## key hints for a hint about the map behind it. Never once the run ended.
func show_tip(tip_id: StringName) -> bool:
	var text := text_for(tip_id)
	if text.is_empty() or not _allowed(tip_id):
		return false
	if _run_over():
		_drop()
		return false
	if not _queue.has(tip_id):
		_queue.append(tip_id)
	_pump()
	return true


## Proposed addition: Shows every queued tip now, ignoring the gap and the replay (tests); after the run's end it only
## drops them.
func flush() -> void:
	while not _queue.is_empty():
		_display(_queue.pop_front())


## Proposed addition: The tips waiting for their turn, in order.
func pending() -> Array[StringName]:
	return _queue.duplicate()


## Addition: the texts of the tip toasts the open modal hid, to be shown again when it closes (tests).
func interrupted() -> PackedStringArray:
	return PackedStringArray(_interrupted.keys())


func _process(_delta: float) -> void:
	if not _queue.is_empty():
		_pump()


func _pump() -> void:
	if _queue.is_empty():
		return
	if _run_over():
		_drop()
		return
	if _waiting or UiMotion.now() < _next_at or Overlay.has_modal():
		return
	if _ctx != null and _ctx.replay != null and is_instance_valid(_ctx.replay) \
			and (_ctx.replay.is_busy() or _ctx.replay.pending_batches() > 0):
		return
	_display(_queue.pop_front())
	_next_at = UiMotion.now() + TIP_GAP


func _display(tip_id: StringName) -> void:
	var text := text_for(tip_id)
	if text.is_empty() or not _allowed(tip_id):
		return
	if _run_over():
		_drop()
		return
	Settings.mark_tip_shown(tip_id)
	Overlay.toast(text, &"tip")
	Audio.play(&"toast")
	if _ctx != null and _ctx.messages != null:
		var round_index := 0
		if _ctx.hud != null:
			round_index = _ctx.hud.log_round()
		elif _ctx.run != null and _ctx.run.turns != null:
			round_index = _ctx.run.turns.round_index
		_ctx.messages.add(text, &"info", round_index)


## Proposed addition: The state tips (UI_DESIGN 4.21) checked when the replay has caught up: the first hostile in
## view ([param hostiles] > 0), the first stairs in view, low health.
func check_state(hostiles: int) -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.player == null or not is_inside_tree():
		return
	var run := _ctx.run
	if hostiles > 0:
		show_tip(TIP_FIRST_HOSTILE)
	var stairs := run.queries.known_interactable(Enums.InteractKind.STAIRS_DOWN) if run.queries != null else null
	if stairs != null and run.current_floor != null and run.current_floor.is_visible(stairs.cell):
		show_tip(TIP_FIRST_STAIRS)
	if run.player.stats != null:
		check_health(run.player.stats.hp.current, run.player.stats.hp.maximum())


## Proposed addition: The low-health tip when [param current] of [param maximum] is at or below 25 % (a living hero).
func check_health(current: float, maximum: float) -> void:
	if maximum > 0.0 and current > 0.0 and current / maximum <= LOW_HEALTH:
		show_tip(TIP_LOW_HEALTH)


## Proposed: The text of [param tip_id] ("" when unknown).
static func text_for(tip_id: StringName) -> String:
	return str(TEXTS.get(tip_id, ""))


# Whether [param tip_id] may show: while tips are on and it was never shown here.
static func _allowed(tip_id: StringName) -> bool:
	return bool(Settings.get_value(Settings.SHOW_TIPS)) and not Settings.tip_shown(tip_id)


func _on_run_started() -> void:
	if not is_inside_tree() or _ctx == null or _ctx.run == null or _ctx.run.player == null:
		return
	show_tip(TIP_FIRST_RUN)
	var run := _ctx.run
	var door := run.queries.known_interactable(Enums.InteractKind.EXIT) if run.queries != null else null
	if door != null and Dir8.chebyshev(door.cell, run.player.cell) <= 1:
		show_tip(TIP_EXIT_DOOR)


func _on_run_ended(_result: RunResult) -> void:
	_drop()


# Whether the bound run has ended (no tip shows after it: the end transition and the summary follow).
func _run_over() -> bool:
	return _ctx != null and _ctx.run != null and _ctx.run.ended


# Forgets the queued tips and the tips a modal hid, unmarked: a later run shows them.
func _drop() -> void:
	_queue.clear()
	_interrupted.clear()


func _on_targeting_started(_skill: SkillDef, _stack_uid: int) -> void:
	show_tip(TIP_FIRST_TARGETING)


func _on_keyboard_owner_changed(window: DungeonWindow) -> void:
	if window != null:
		show_tip(TIP_WINDOW_KEYS)


func _on_event_played(ev: VisualEvent) -> void:
	if ev.kind == Enums.VisualKind.PICKUP and _ctx != null and _ctx.run != null and _ctx.run.player != null \
			and ev.entity_id == _ctx.run.player.id:
		show_tip(TIP_FIRST_PICKUP)


static func _link(sig: Signal, handler: Callable) -> void:
	if not sig.is_null() and not sig.is_connected(handler):
		sig.connect(handler)


func _on_caught_up() -> void:
	_waiting = false
	_pump()


# A modal opened: the tip toasts on screen go at once (they would cover the modal's key hints); the last modal closed:
# each comes back for the time it had left, the modal having paused it (the queue keeps its own pace).
func _on_modal_changed(top: Control) -> void:
	if top != null:
		_hide_shown_tips()
		return
	if _interrupted.is_empty():
		return
	var paused := _interrupted.duplicate()
	_interrupted.clear()
	if not is_inside_tree() or _ctx == null or not _ctx.is_active() or not bool(Settings.get_value(Settings.SHOW_TIPS)):
		return
	var stack := Overlay.toast_stack()
	if stack == null:
		return
	for text: String in paused:
		var left := maxf(float(paused[text]), RESUME_MIN)
		var hidden := _hidden_toast(text)
		if hidden == null:
			hidden = stack.push(text, &"tip")
		else:
			# The modal came and went before the stack let the hidden toast go: it shows again in its place.
			hidden.visible = true
			hidden.leaving = false
			hidden.modulate.a = 1.0
		hidden.remaining = left


# The tip toast showing [param text] that a modal hid and the stack still holds, or null.
static func _hidden_toast(text: String) -> ToastView:
	var stack := Overlay.toast_stack()
	if stack == null:
		return null
	for toast: ToastView in stack.toasts():
		if toast.tone == &"tip" and toast.message == text and not toast.visible:
			return toast
	return null


func _hide_shown_tips() -> void:
	var stack := Overlay.toast_stack()
	if stack == null:
		return
	var known := TEXTS.values()
	for toast: ToastView in stack.toasts():
		if toast.tone != &"tip" or toast.leaving or not toast.visible or not known.has(toast.message):
			continue
		_interrupted[toast.message] = maxf(toast.remaining, 0.0)
		# Gone now; the stack frees it on its next step (an expired toast past its fade).
		toast.visible = false
		toast.leaving = true
		toast.remaining = -ToastStack.OUT_SECONDS
