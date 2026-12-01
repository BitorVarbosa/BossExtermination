class_name Tips
extends Node
## The one-time tips (UI_DESIGN 4.21; BE phase D4: GDD §2 "First-run onboarding hints"): each shown once per device
## (Settings.tip_shown, mark_tip_shown; the Show tips setting) as a ToastTip and an info log line, one at a time, at
## least 3 s apart, only while idle, never over a modal. A child of hud.tscn (%Tips).
##
## BE phase D4 replaced DD's eight tips (the exit door, the stairs, the first targeting...) by GDD §2's twelve:
##  1 the arrival in the first hunt · 2 the first Hostile in view · 3 the first non-hostile creature in view · 4 the
##  first POI within reach · 5 the first pick-up that beats worn gear · 6 the first level-up · 7 the first active ability
##  learned after level 1 · 8 HP at or under 25 % · 9 the first rest · 10 the first Lair Intel · 11 the first stage
##  change · 12 the first 75 % warning.
## Triggers it follows itself: the run's start (1), the replayed PICKUP of the hero (5), the replayed LEVEL_UP of the
## hero (6), Travel.travel_started for a rest (9) and the hunt's ANNOUNCE events (10-12), replayed or announced by a
## free command (a rumor's Intel). The HUD calls [method check_state] when the replay has caught up (2, 3, 4, 8) and
## [method show_tip] for an active ability learned (7). A tip names the hunted boss and the live keys.
##
## Modals: toasts sit above modals (2.4, so a save error stays readable), so a tip shown just before a modal opens (F1
## right after the run starts) would cover the modal's footer until it timed out. When a modal opens (Overlay.
## modal_changed) the tip toasts on screen are hidden at once, and once the last modal closes each shows again for the
## time it had left (at least [constant RESUME_MIN] s): the modal pauses them, as it holds the queued tips. The tip was
## already logged and marked shown, so nothing is logged twice.
##
## The run's end: the HUD keeps processing through the end transition and the summary follows, so a tip still queued
## then would show over them and be marked shown without any run having shown it. Once the run ended (RunSession.
## run_ended, or [member RunSession.ended] when a check comes first) the queue and the hidden tips are dropped unmarked
## and no tip shows: the next run shows them.

## GDD §2 tip 1: the arrival in the first hunt.
const TIP_FIRST_RUN := &"first_run"
## GDD §2 tip 2: the first Hostile creature in view.
const TIP_FIRST_HOSTILE := &"first_hostile"
## GDD §2 tip 3: the first non-hostile creature in view.
const TIP_NON_HOSTILE := &"first_non_hostile"
## GDD §2 tip 4: the first POI within reach.
const TIP_POI_REACH := &"first_poi"
## GDD §2 tip 5: the first pick-up that beats worn gear.
const TIP_BETTER_GEAR := &"better_gear"
## GDD §2 tip 6: the first level-up.
const TIP_LEVEL_UP := &"first_level_up"
## GDD §2 tip 7: the first active ability learned after level 1.
const TIP_ABILITY := &"first_ability"
## GDD §2 tip 8: HP at or under 25 %.
const TIP_LOW_HEALTH := &"low_health"
## GDD §2 tip 9: the first rest.
const TIP_REST := &"first_rest"
## GDD §2 tip 10: the first Lair Intel.
const TIP_INTEL := &"first_intel"
## GDD §2 tip 11: the first stage change.
const TIP_STAGE := &"first_stage"
## GDD §2 tip 12: the first 75 % warning.
const TIP_WARNING := &"first_warning"

## GDD §2's tip texts by tip id: {boss} is the hunted boss's name, {stats} and {map} the live keys of the Stats tab and
## the World Map.
const TEXTS := {
	TIP_FIRST_RUN: "Hunt {boss} before the corruption bar fills. Every action costs 1 turn; windows, the map and your"
			+ " bag are free.",
	TIP_FIRST_HOSTILE: "Hostiles hunt you once they notice you. Hover one to see what it can do to you; V inspects it.",
	TIP_NON_HOSTILE: "Not every creature is hostile: Passive ones fight back, Timid ones flee, Skittish ones bolt when"
			+ " you get close.",
	TIP_POI_REACH: "Bump it, click it or press E. Opening a trader costs 1 turn; trading is then free while you stay"
			+ " beside it.",
	TIP_BETTER_GEAR: "Hold Shift over an item to compare. Sorting the bag is free; equipping costs 1 turn.",
	TIP_LEVEL_UP: "Your 2 attribute points went to your focus. Turn off Auto-assign in Stats ({stats}) to spend them"
			+ " yourself.",
	TIP_ABILITY: "New ability on your hotbar: press its number, then pick a target.",
	TIP_LOW_HEALTH: "Low health: drink a potion, eat, or reach a fountain.",
	TIP_REST: "Resting refills Mana/Energy and costs corruption turns. It restores health only with Health Regen gear,"
			+ " or within 2 cells of the Hunter's Camp campfire (+2 % Max HP a round). Tonics and fountains are faster.",
	TIP_INTEL: "You learned something about {boss}'s lair. Press {map}: the World Map marks what you know in the"
			+ " boss's color.",
	TIP_STAGE: "Stage 2: {boss} grows stronger every 200 turns (400 on Expert). Watch the corruption bar.",
	TIP_WARNING: "A quarter of the hunt is left. Head for the lair.",
}
## The name a tip gives the boss outside a hunt.
const NO_BOSS := "the boss"

## Proposed addition: The health fraction at or below which the low-health tip shows.
const LOW_HEALTH := 0.25
## Proposed addition: Seconds between two tip toasts.
const TIP_GAP := 3.0
## Addition: the shortest time a tip a modal hid shows again for when the modal closes.
const RESUME_MIN := 1.5
## BE phase D4 (GDD §2 tip 12): the warning that shows tip 12 (the 75 % one; CorruptionClock's int_value).
const WARNING_PERCENT := 75

var _ctx: WorldContext = null
var _queue: Array[StringName] = []
var _next_at: float = 0.0
# True until the replay has played its first batch (the opening), so the run start's tips follow its lines.
var _waiting: bool = false
# The tip toasts a modal hid, shown again when the last modal closes: text -> the seconds they had left.
var _interrupted: Dictionary[String, float] = {}
# BE phase D4: the texts this instance showed (a modal hides them; the boss's name and the keys are filled in).
var _shown_texts: Dictionary[String, bool] = {}


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)
	_interrupted.clear()


## Proposed: Connects to the signals that trigger tips and queues the run-start tips (shown once the replay has played
## the opening batch).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx == null:
		return
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)
	_link(ctx.run.run_ended if ctx.run != null else Signal(), _on_run_ended)
	if ctx.replay != null:
		_link(ctx.replay.event_played, _on_event_played)
		_link(ctx.replay.caught_up, _on_caught_up)
		_waiting = true
	if ctx.travel != null:
		_link(ctx.travel.travel_started, _on_travel_started)
	var session := ctx.run as WorldSession
	if session != null:
		_link(session.announced, _on_announced)
	_on_run_started()


## Proposed: Shows [param tip_id] if tips are on and it was never shown on this device; returns whether it will show.
## Tips come one at a time ([constant TIP_GAP] apart) and only while the replay is idle, so the run start's tips follow
## the opening lines instead of piling up three toasts on the first frame; and never while a modal is open. Never once
## the run ended.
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
	var text := shown_text(tip_id)
	if text.is_empty() or not _allowed(tip_id):
		return
	if _run_over():
		_drop()
		return
	Settings.mark_tip_shown(tip_id)
	_shown_texts[text] = true
	Overlay.toast(text, &"tip")
	Audio.play(&"toast")
	if _ctx != null and _ctx.messages != null:
		var round_index := 0
		if _ctx.hud != null:
			round_index = _ctx.hud.log_round()
		elif _ctx.run != null and _ctx.run.turns != null:
			round_index = _ctx.run.turns.round_index
		_ctx.messages.add(text, &"info", round_index)


## Proposed addition: The state tips checked when the replay has caught up (GDD §2 tips 2, 3, 4 and 8): the first
## Hostile and the first non-hostile creature in view, the first POI within reach, low health. [param hostiles] is
## the In-view count (nothing in view skips the creature tips). Once those tips were shown it costs nothing.
func check_state(hostiles: int) -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.player == null or not is_inside_tree():
		return
	var run := _ctx.run
	var want_hostile := _wanted(TIP_FIRST_HOSTILE)
	var want_calm := _wanted(TIP_NON_HOSTILE)
	if hostiles > 0 and (want_hostile or want_calm):
		var listed := _ctx.hud.in_view().entity_ids() if _ctx.hud != null else PackedInt32Array()
		for id: int in listed:
			var e := run.registry.get_entity(id) if run.registry != null else null
			if e == null or e.is_structure():
				continue
			var calm := e.disposition != Enums.Disposition.HOSTILE and EntityTooltips.is_island(e, run)
			if calm and want_calm:
				show_tip(TIP_NON_HOSTILE)
				want_calm = false
			elif not calm and want_hostile:
				show_tip(TIP_FIRST_HOSTILE)
				want_hostile = false
			if not want_calm and not want_hostile:
				break
	if _wanted(TIP_POI_REACH):
		for e: Entity in PlayActs.reach(run):
			if PlayActs.is_poi(e):
				show_tip(TIP_POI_REACH)
				break
	if run.player.stats != null:
		check_health(run.player.stats.hp.current, run.player.stats.hp.maximum())


## Proposed addition: The low-health tip when [param current] of [param maximum] is at or below 25 % (a living hero).
func check_health(current: float, maximum: float) -> void:
	if maximum > 0.0 and current > 0.0 and current / maximum <= LOW_HEALTH:
		show_tip(TIP_LOW_HEALTH)


## Proposed: The text of [param tip_id] ("" when unknown), naming [param boss_name] (else "the boss") and the live keys.
static func text_for(tip_id: StringName, boss_name: String = "") -> String:
	var text := str(TEXTS.get(tip_id, ""))
	if text.is_empty():
		return ""
	var stats := UiFormat.action_text(&"toggle_character")
	var map := UiFormat.action_text(&"toggle_map")
	return text.replace("{boss}", boss_name if not boss_name.is_empty() else NO_BOSS) \
			.replace("{stats}", stats if not stats.is_empty() else "C").replace("{map}", map if not map.is_empty() else "M")


## BE phase D4: the text [param tip_id] shows in this run (the hunted boss's name filled in).
func shown_text(tip_id: StringName) -> String:
	var session := _ctx.run as WorldSession if _ctx != null else null
	var boss_name := session.boss_def.display_name if session != null and session.boss_def != null else ""
	return text_for(tip_id, boss_name)


## BE phase D4 (GDD §2 tip 5): whether [param def], just picked up by [param hero], beats the gear worn where it goes:
## an equippable item for an empty slot, or of a higher item level or rarity than the item worn there.
static func beats_worn(hero: Entity, def: ItemDef) -> bool:
	if hero == null or hero.equipment == null or def == null or not hero.equipment.can_equip(def).is_empty():
		return false
	var slot := hero.equipment.target_slot(def)
	if slot < 0:
		return false
	var worn := hero.equipment.item_in(slot)
	if worn == null:
		return true
	return ItemLevel.of(def) > ItemLevel.of(worn) or def.rarity > worn.rarity


# BE phase D4: whether a state check still needs to look for [param tip_id] (allowed and not queued yet): once queued
# or shown the HUD's per-round check skips it.
func _wanted(tip_id: StringName) -> bool:
	return not _queue.has(tip_id) and _allowed(tip_id)


# Whether [param tip_id] may show: while tips are on and it was never shown here.
static func _allowed(tip_id: StringName) -> bool:
	return bool(Settings.get_value(Settings.SHOW_TIPS)) and not Settings.tip_shown(tip_id)


func _on_run_started() -> void:
	if not is_inside_tree() or _ctx == null or _ctx.run == null or _ctx.run.player == null:
		return
	show_tip(TIP_FIRST_RUN)


func _on_run_ended(_result: RunResult) -> void:
	_drop()


# Whether the bound run has ended (no tip shows after it: the end transition and the summary follow).
func _run_over() -> bool:
	return _ctx != null and _ctx.run != null and _ctx.run.ended


# Forgets the queued tips and the tips a modal hid, unmarked: a later run shows them.
func _drop() -> void:
	_queue.clear()
	_interrupted.clear()


func _on_travel_started(mode: StringName) -> void:
	if mode == Travel.MODE_REST:
		show_tip(TIP_REST)


func _on_event_played(ev: VisualEvent) -> void:
	if ev == null or _ctx == null or _ctx.run == null or _ctx.run.player == null:
		return
	var hero := _ctx.run.player
	match ev.kind:
		Enums.VisualKind.PICKUP:
			if ev.entity_id == hero.id and _allowed(TIP_BETTER_GEAR):
				var def := DB.get_def(ev.tag) as ItemDef if not String(ev.tag).is_empty() else null
				if beats_worn(hero, def):
					show_tip(TIP_BETTER_GEAR)
		Enums.VisualKind.LEVEL_UP:
			if ev.entity_id == hero.id or ev.entity_id == 0:
				show_tip(TIP_LEVEL_UP)
		Enums.VisualKind.ANNOUNCE:
			_on_announced(ev)


# GDD §2 tips 10-12: the hunt's first Lair Intel, first stage change and first 75 % warning.
func _on_announced(ev: VisualEvent) -> void:
	if ev == null or ev.kind != Enums.VisualKind.ANNOUNCE:
		return
	match ev.tag:
		LairIntel.ANNOUNCE_ID:
			show_tip(TIP_INTEL)
		CorruptionClock.STAGE_ID:
			show_tip(TIP_STAGE)
		CorruptionClock.WARNING_ID:
			if ev.int_value == WARNING_PERCENT:
				show_tip(TIP_WARNING)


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
	for toast: ToastView in stack.toasts():
		if toast.tone != &"tip" or toast.leaving or not toast.visible or not _shown_texts.has(toast.message):
			continue
		_interrupted[toast.message] = maxf(toast.remaining, 0.0)
		# Gone now; the stack frees it on its next step (an expired toast past its fade).
		toast.visible = false
		toast.leaving = true
		toast.remaining = -ToastStack.OUT_SECONDS
