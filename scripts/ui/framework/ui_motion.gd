class_name UiMotion
extends RefCounted
## Small UI motions shared by every widget (UI_DESIGN 8.4): the rejected-control shake (±2 px horizontally, 4
## half-cycles of 0.04 s), fades, and the blink and pulse phases of cost ghosts, low-HP frames and active slots.
## Addition (milestone 20 step 4): the counters' count-up (UI_DESIGN 32.6).
## One tween per channel: starting a motion kills the previous one on the same control (CLAUDE.md), and every step
## sets its transition and easing. Never instantiated.
##
## Addition (milestone 20 step 6; DECISIONS JU15; ARCHITECTURE §39.7; UI_DESIGN 32.6): the motion table's helpers.
## They move what is drawn, never the control: a [b]visual offset[/b] ([method set_visual_offset]) shifts a canvas
## item's drawing by whole pixels through RenderingServer (re-applied just before every frame is drawn, so a container
## sorting the control in the same frame cannot undo it), while the control's position, rect, hit area and layout
## stay where they are. So a window rising into place, a tab page sliding, a button slid in at the first boot or a
## slot's drop bump never moves a click target, never delays input and never changes what a test reads.
## - [method slide_in]: the drawing starts [param offset] away and eases into place (windows rise 4 px, dialogs pop
##   from 4 px below, tab pages slide 6 px, the home screen's buttons come from 6 px left), optionally fading in.
## - [method vanish]: a control already hidden (its [code]visible[/code] false: it takes no input, its signals have
##   fired, the logic moved on) leaves a picture of its last frame ([method ghost_of], a GPU copy of its rect) that
##   fades out and slides, then goes (and the control is freed if asked): a window's close (fade 0.06 s, sink 2 px)
##   and the main menu's cross-fade (the old screen's picture over the new screen). A picture, because Godot clears a
##   hidden control's drawing whenever it redraws (a hover ending, a slot refreshing).
## - [method press]: a Button's content (its text and icon, through its pressed boxes' content margins) sits 1 px
##   lower while the button is held; the Overlay dresses every Button the tree adds.
## - [method bump], [method jolt], [method slide_page]: a 1-px drop and back (a drop on a slot), a 1-px shake (the HP
##   bar's frame on a heavy hit), a tab page's slide from the tab's side.
##
## Addition (milestone 21 step 1; DECISIONS MJ6, MJ11; ARCHITECTURE §40.2; UI_DESIGN 33.2, 33.9): the spring helpers
## and the motion level. A control's drawing rides a UiSpring on its visual offset ([method spring_in]: SNAP from 4 px
## for windows and dialogs, from 6 px for tab pages; [method knock]: KNOCK by 1 to 3 px; [method hop]: a HOP in
## place), and [method hover_icon] gives a TextureRect icon the item icons' hover reaction (a HOP lift held at 1 px
## over a 1-px shadow, one glint sweep). Every UI motion reads [method motion_level] (Settings.MOTION, Interface
## motion): Calm keeps the offsets without overshoot or stagger, Off draws none (fades stay: a fade is not motion).
##
## Addition (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3): the staged openings of the complex
## menus ([method open_staged], [method cascade], [method stage_page], [method finish_opening]), run by UiOpening.
##
## Addition (phase C1, GDD §16.2-16.3, §16.12; review changes 2-4): DyingHero's springs on the drawing's scale and
## rotation. [method set_visual_scale] and [method set_visual_rotation] draw an item scaled and turned about its centre
## by named channels (their product and sum), unrounded, never moving its rect; [method press_kick] is S9's firm press
## (−3 /s on a k 300 / c 24 channel: a 5 % dip, no loose rebound) and [method hover_grow] S9's hover (1.1 for buttons,
## 1.2 for cards, with a tilt kick). Information panels never scale: [method lock_scale] locks a panel, and
## [method panel_rise], [method panel_sink], [method content_refresh] and [method block_in] move panels by offset and
## fade only (S19, S20, S22). [method make_static] marks a static screen (Settings, Help) where nothing springs.

## The shake's amplitude in pixels.
const SHAKE_PIXELS := 2.0
## The duration of one shake half-cycle.
const SHAKE_STEP := 0.04
## The text caret's blink (UI_DESIGN 8.4: "blinks every 0.6 s"), as LineEdit.caret_blink_interval: the caret
## toggles every 0.6 s, a 1.2-s on/off cycle (the reading closest to Godot's and the OS's defaults). Every text field
## (the quantity field, M16's PixelLineEdits) sets caret_blink and this interval.
const CARET_BLINK := 0.6

## Addition (milestone 20 step 4; UI_DESIGN 32.6): the shortest count-up, in seconds.
const COUNT_MIN := 0.3
## Addition: the longest count-up, in seconds.
const COUNT_MAX := 0.8
## Addition: the cue of a count-up's step (UI_DESIGN 32.2: its pitch rises over the count).
const COUNT_TICK := &"ui_count_tick"
## Addition: how far a count's last tick's pitch rises above its first (×1.0 to ×1.4).
const COUNT_PITCH_RISE := 0.4
## Addition (milestone 20 step 5; UI_DESIGN 32.7): a Rare or Epic item's glint sweeps its icon every 3 s, a
## Legendary's every 1.5 s, each sweep taking GLINT_SWEEP seconds.
const GLINT_PERIOD := 3.0
const GLINT_PERIOD_LEGENDARY := 1.5
const GLINT_SWEEP := 0.35
## Addition (UI_DESIGN 32.6 "Logo"): the logo's shine crosses it every 8 s, taking LOGO_SHINE_SWEEP seconds.
const LOGO_SHINE_PERIOD := 8.0
const LOGO_SHINE_SWEEP := 0.9
## Addition: the shader of both (scripts/view/fx/rarity_glint.gdshader).
const GLINT_SHADER := preload("res://scripts/view/fx/rarity_glint.gdshader")

## Addition (milestone 20 step 6; UI_DESIGN 32.6): a window's open (fade and a 4-px rise, QUAD out) and close (fade
## and a 2-px sink).
const WINDOW_OPEN := 0.08
const WINDOW_RISE := 4
const WINDOW_CLOSE := 0.06
const WINDOW_SINK := 2
## Addition: a dialog's pop from 4 px below.
const DIALOG_POP := 0.08
const DIALOG_RISE := 4
## Addition: the main menu's screen cross-fade.
const SCREEN_FADE := 0.12
## Addition: a tab page's slide from the tab's side.
const TAB_SLIDE := 0.08
const TAB_PIXELS := 6
## Addition: the home screen's buttons on a session's first boot: from 6 px left, 0.03 s apart (each takes
## [constant BOOT_SLIDE]).
const BOOT_PIXELS := 6
const BOOT_STAGGER := 0.03
const BOOT_SLIDE := 0.12
## Addition: a button's content drops this far while it is held.
const PRESS_PIXELS := 1
## Addition: a slot's bump on a drop (as the Bag button's, 39.5): 1 px down for 0.08 s.
const BUMP_PIXELS := 1
const BUMP_HOLD := 0.08
## Addition: the HP bar's frame shake on a heavy hit: ±1 px, half-cycles of SHAKE_STEP.
const JOLT_PIXELS := 1

const _SHAKE_META := &"_ui_shake"
const _SHAKE_BASE_META := &"_ui_shake_base"
const _FADE_META := &"_ui_fade"
const _COUNT_META := &"_ui_count"
const _SLIDE_META := &"_ui_slide"
const _VANISH_META := &"_ui_vanish"
const _VANISH_FREE_META := &"_ui_vanish_free"
const _GHOST_META := &"_ui_vanish_ghost"
const _PRESS_META := &"_ui_press"
const _PRESS_DRESSED := &"_ui_press_dressed"
const _PRESS_STATES: Array[StringName] = [&"pressed", &"hover_pressed"]
const _SCALE_LOCK_META := &"_ui_scale_locked"
const _STATIC_META := &"_ui_static"

## Addition (phase C1, GDD §16.2 S9): the channels of a button's or a card's springs: its hover scale, its press (a
## separate stiff channel, k 300 / c 24) and its tilt.
const HOVER_CHANNEL := &"hover_scale"
const PRESS_CHANNEL := &"press_scale"
const TILT_CHANNEL := &"tilt"
## Addition (phase C1): the channel of a Run Summary block's DH offset spring ([method block_in]).
const BLOCK_CHANNEL := &"block_offset"
## Addition (phase C1, GDD §16.2 S9): a menu button's tilt kick toward the pointer's side (°/s).
const MENU_TILT_KICK := 75.0
## Addition (phase C1, GDD §16.2 S19, S20, S22): the popups' rise (from 159 px below in 0.45 s, an overshooting ease)
## and sink (193 px in 0.45 s), a detail panel's content refresh (rising 6 px while it fades in over 0.10 s) and the
## Run Summary blocks' arrival (rising 16 px on a DH spring while they fade in).
const POPUP_RISE := 159.0
const POPUP_SINK := 193.0
const POPUP_SECONDS := 0.45
const DETAIL_RISE := 6.0
const DETAIL_SECONDS := 0.10
const BLOCK_RISE := 16.0
const BLOCK_FADE := 0.12

# Milestone 20 step 6: the visual offsets by canvas item instance id: {ref: WeakRef, offset: Vector2}.
static var _offsets: Dictionary = {}
static var _pre_draw_hook: Callable = Callable()
# The pressed-content boxes made from a theme box (by its instance id), so a press allocates nothing after the first.
static var _pressed_boxes: Dictionary = {}


## Shakes [param control] horizontally (+2, -2, +2, back), returning to where it was. Returns the tween.
static func shake(control: Control) -> Tween:
	var base := control.position.x
	if control.has_meta(_SHAKE_META):
		var previous: Tween = control.get_meta(_SHAKE_META)
		if previous != null and previous.is_valid():
			previous.kill()
			base = float(control.get_meta(_SHAKE_BASE_META, base))
			control.position.x = base
	control.set_meta(_SHAKE_BASE_META, base)
	var tween := control.create_tween()
	for offset: float in shake_offsets():
		tween.tween_property(control, ^"position:x", base + offset, SHAKE_STEP) \
				.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	control.set_meta(_SHAKE_META, tween)
	return tween


## The shake's keyframe offsets, one per half-cycle (for custom-drawn controls that shake their drawing).
static func shake_offsets() -> Array[float]:
	return [SHAKE_PIXELS, -SHAKE_PIXELS, SHAKE_PIXELS, 0.0]


## The horizontal shake offset [param elapsed] seconds into a shake (0 after it ended), for custom-drawn controls.
static func shake_offset_at(elapsed: float) -> float:
	var offsets := shake_offsets()
	var total := SHAKE_STEP * offsets.size()
	if elapsed <= 0.0 or elapsed >= total:
		return 0.0
	var phase := int(elapsed / SHAKE_STEP)
	var from := 0.0 if phase == 0 else offsets[phase - 1]
	var to := offsets[phase]
	var t := (elapsed - phase * SHAKE_STEP) / SHAKE_STEP
	return roundf(lerpf(from, to, t))


## Fades [param item] from transparent to opaque over [param seconds] (window open, toasts). Returns the tween.
static func fade_in(item: CanvasItem, seconds: float) -> Tween:
	_stop_vanish(item)
	_kill_fade(item)
	item.modulate.a = 0.0
	var tween := item.create_tween()
	tween.tween_property(item, ^"modulate:a", 1.0, maxf(seconds, 0.001)) \
			.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	item.set_meta(_FADE_META, tween)
	return tween


## Fades [param item] to transparent over [param seconds]. Returns the tween.
static func fade_out(item: CanvasItem, seconds: float) -> Tween:
	_kill_fade(item)
	var tween := item.create_tween()
	tween.tween_property(item, ^"modulate:a", 0.0, maxf(seconds, 0.001)) \
			.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	item.set_meta(_FADE_META, tween)
	return tween


## Stops a fade started by [method fade_in] or [method fade_out], leaving the alpha where it is.
static func stop_fade(item: CanvasItem) -> void:
	_kill_fade(item)


## A square blink: true for the first [param on_fraction] of every [param period] seconds of [param time_s].
static func blink(time_s: float, period: float, on_fraction: float = 0.5) -> bool:
	if period <= 0.0:
		return true
	return fmod(time_s, period) < period * on_fraction


## A triangle pulse between [param low] and 1.0 with [param period] seconds (aim cursors, the Active slot).
static func pulse(time_s: float, period: float, low: float) -> float:
	if period <= 0.0:
		return 1.0
	var phase := fmod(time_s, period) / period
	var wave := 1.0 - absf(phase * 2.0 - 1.0)
	return lerpf(low, 1.0, wave)


## Seconds since the engine started (the clock every blink and pulse uses), or [member clock]'s when one is set.
static func now() -> float:
	if clock.is_valid():
		return float(clock.call())
	return Time.get_ticks_msec() / 1000.0


## Addition (milestone 20 step 3; DECISIONS JU17): whether Reduce flashing is on (Settings.REDUCE_FLASHING): blinks and
## pulses are held still (drawn on, at full strength) and flashes are dropped.
static func reduce_flashing() -> bool:
	return bool(Settings.get_value(Settings.REDUCE_FLASHING))


## Addition (milestone 20 step 5; DECISIONS JU13, JU17): whether the motion that runs on an unseeded clock or RNG (the
## glints' sweeps, the logo's shine, the dungeon's torch flicker) is held still whatever the settings: the screenshot
## tool sets it so its captures compare between runs, as it holds the menu hall still.
static var motion_held: bool = false
## Addition (milestone 20 step 8): the clock [method now] reads when valid (seconds). The screenshot tool's movie
## captures set the frame clock: under Movie Maker the engine runs slower or faster than real time, and the blinks,
## pulses, glints and area blasts must follow the frames the movie records. Never set in the game.
static var clock: Callable = Callable()


## Addition (milestone 20 step 5; UI_DESIGN 32.7 "rarity_glint", 32.6 "Logo"): how far a sweep that takes
## [param sweep_seconds] and starts every [param period] seconds (shifted by [param phase] seconds) has crossed its
## sprite at [param time_s], 0 to 1; -1 between two sweeps, for a period of 0, and always while Reduce flashing or
## [member motion_held] holds the glints still (a glint held still is no glint: the rarity frame still shows).
static func sweep_at(time_s: float, period: float, sweep_seconds: float, phase: float = 0.0) -> float:
	if period <= 0.0 or sweep_seconds <= 0.0 or motion_held or reduce_flashing():
		return -1.0
	var into := fposmod(time_s + phase, period)
	return into / sweep_seconds if into < sweep_seconds else -1.0


## Addition (UI_DESIGN 32.7): the glint's period of an item of [param rarity] (Enums.Rarity): every 3 s for Rare and
## Epic, every 1.5 s for Legendary, 0 (none) below Rare.
static func glint_period(rarity: int) -> float:
	if rarity >= Enums.Rarity.LEGENDARY:
		return GLINT_PERIOD_LEGENDARY
	if rarity >= Enums.Rarity.RARE:
		return GLINT_PERIOD
	return 0.0


## Addition (milestone 20 step 4, ahead of step 6's counters; ARCHITECTURE §39.7; UI_DESIGN 32.6 "Counters"): counts
## [param label] up from [param from] to [param to] over [param duration] seconds (QUAD out), writing
## [code]format % value[/code] at each new whole number with a rising ui_count_tick; [param on_step]
## ([code]func(value: int)[/code], optional) runs after each new number (a caller that lays out by the text's width).
## A count down, a count to where it is, a zero duration or a label outside the tree sets the end at once (and runs
## on_step). One count per label: a new one kills the last. Returns the tween, or null when set at once.
static func count_up(label: Label, from: int, to: int, duration: float, format: String,
		on_step: Callable = Callable()) -> Tween:
	stop_count(label)
	if to <= from or duration <= 0.0 or not label.is_inside_tree():
		label.text = format % to
		if on_step.is_valid():
			on_step.call(to)
		return null
	label.text = format % from
	if on_step.is_valid():
		on_step.call(from)
	var last := [from]
	var step := func(t: float) -> void:
		var value := from + roundi((to - from) * t)
		if value == last[0]:
			return
		last[0] = value
		label.text = format % value
		if on_step.is_valid():
			on_step.call(value)
		Audio.play_pitched(COUNT_TICK, 1.0 + COUNT_PITCH_RISE * t)
	var tween := label.create_tween()
	tween.tween_method(step, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	label.set_meta(_COUNT_META, tween)
	return tween


## Addition: whether [param label] is counting now.
static func is_counting(label: Label) -> bool:
	if not label.has_meta(_COUNT_META):
		return false
	var tween: Tween = label.get_meta(_COUNT_META)
	return tween != null and tween.is_valid() and tween.is_running()


## Addition: stops [param label]'s count where it is.
static func stop_count(label: Label) -> void:
	if label.has_meta(_COUNT_META):
		var previous: Tween = label.get_meta(_COUNT_META)
		if previous != null and previous.is_valid():
			previous.kill()
		label.remove_meta(_COUNT_META)


## Addition: a count-up's length for a rise of [param delta]: 0.3 s plus 0.05 s per √delta, at most 0.8 s (a coin
## 0.35 s, 25 gold 0.55 s, 100 or more 0.8 s).
static func count_seconds(delta: int) -> float:
	return clampf(COUNT_MIN + 0.05 * sqrt(float(maxi(delta, 0))), COUNT_MIN, COUNT_MAX)


# --- Visual offsets and the motion table (milestone 20 step 6) -------------------------------------------------------


## Addition (milestone 20 step 6): draws [param item] [param offset] away from where it is (rounded to whole pixels),
## without moving it: its position, rect and hit area stay. [code]Vector2.ZERO[/code] gives the drawing back.
static func set_visual_offset(item: CanvasItem, offset: Vector2) -> void:
	if item == null or not is_instance_valid(item):
		return
	var entry := _entry_of(item)
	entry["offset"] = offset.round()
	_store(item, entry)


## Addition: the visual offset [param item] is drawn at now (ZERO without one).
static func visual_offset(item: CanvasItem) -> Vector2:
	if item == null:
		return Vector2.ZERO
	var entry: Dictionary = _offsets.get(item.get_instance_id(), {})
	return entry.get("offset", Vector2.ZERO)


## Addition (phase C1, GDD §16.3 "Pivots"): draws [param item] scaled by [param factor] on its [param channel] (an
## item's drawn scale is the product of its channels: a hover's 1.1 times a press's dip), about its centre (a
## Control's) or its origin (a Node2D's), unrounded, without moving it: its rect, hit area and layout stay. (1, 1) gives
## the channel back. An item whose scale is locked ([method lock_scale]: information panels, GDD review change 3)
## never scales.
static func set_visual_scale(item: CanvasItem, factor: Vector2, channel: StringName = &"scale") -> void:
	if item == null or not is_instance_valid(item):
		return
	var entry := _entry_of(item)
	var scales: Dictionary = entry["scales"]
	if factor.is_equal_approx(Vector2.ONE) or is_scale_locked(item):
		scales.erase(channel)
	else:
		scales[channel] = factor
	_store(item, entry)


## Addition (phase C1): the scale [param item] is drawn at now (the product of its channels; (1, 1) without one).
static func visual_scale(item: CanvasItem) -> Vector2:
	if item == null:
		return Vector2.ONE
	var entry: Dictionary = _offsets.get(item.get_instance_id(), {})
	var out := Vector2.ONE
	for factor: Vector2 in (entry.get("scales", {}) as Dictionary).values():
		out *= factor
	return out


## Addition (phase C1, GDD §16.2 S1-S2, S8-S9): draws [param item] turned [param degrees] (clockwise; an item's drawn
## rotation is the sum of its channels) about the same pivot as [method set_visual_scale], unrounded, without moving
## it. 0 gives the channel back. A scale-locked item never turns either.
static func set_visual_rotation(item: CanvasItem, degrees: float, channel: StringName = &"rotation") -> void:
	if item == null or not is_instance_valid(item):
		return
	var entry := _entry_of(item)
	var turns: Dictionary = entry["rotations"]
	if is_zero_approx(degrees) or is_scale_locked(item):
		turns.erase(channel)
	else:
		turns[channel] = degrees
	_store(item, entry)


## Addition (phase C1): the rotation [param item] is drawn at now, in degrees (0 without one).
static func visual_rotation(item: CanvasItem) -> float:
	if item == null:
		return 0.0
	var entry: Dictionary = _offsets.get(item.get_instance_id(), {})
	var out := 0.0
	for degrees: float in (entry.get("rotations", {}) as Dictionary).values():
		out += degrees
	return out


## Addition (phase C1, GDD §16.12 "What may scale", review change 3): locks [param item]'s scale: an information panel
## (boss and character details, descriptions, Settings and Help pages, popups and dialogs, windows, Run Summary
## blocks) moves by offset and fades only; [method set_visual_scale] and [method set_visual_rotation] leave it alone.
## Its children (the buttons and cards inside) keep their own springs. [param locked] false lifts the lock.
static func lock_scale(item: CanvasItem, locked: bool = true) -> void:
	if item == null:
		return
	if locked:
		item.set_meta(_SCALE_LOCK_META, true)
		var entry: Dictionary = _offsets.get(item.get_instance_id(), {})
		if not entry.is_empty():
			(entry["scales"] as Dictionary).clear()
			(entry["rotations"] as Dictionary).clear()
			_store(item, entry)
	elif item.has_meta(_SCALE_LOCK_META):
		item.remove_meta(_SCALE_LOCK_META)


## Addition (phase C1): whether [param item]'s scale is locked ([method lock_scale]).
static func is_scale_locked(item: CanvasItem) -> bool:
	return item != null and item.has_meta(_SCALE_LOCK_META)


## Addition: slides [param control]'s drawing in from [param offset] to its place over [param duration] seconds
## (QUAD out unless [param trans] and [param ease_type] say otherwise), after [param delay] seconds spent at the
## offset; with [param fade] it also fades in (from transparent, waiting invisible through the delay). The control
## never moves (a visual offset). One slide per control: a new one, [method stop_slide] or [method finish] ends it.
## Returns the tween.
static func slide_in(control: CanvasItem, offset: Vector2, duration: float, delay: float = 0.0, fade: bool = false,
		trans: Tween.TransitionType = Tween.TRANS_QUAD, ease_type: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	_stop_vanish(control)
	stop_slide(control)
	if fade:
		_kill_fade(control)
		control.modulate.a = 0.0
	# Milestone 21 (DECISIONS MJ11): Interface motion Off draws no offset (the fade stays); Calm never overshoots.
	if motion_off():
		offset = Vector2.ZERO
	elif motion_calm() and trans == Tween.TRANS_BACK:
		trans = Tween.TRANS_QUAD
	set_visual_offset(control, offset)
	var tween := control.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	var place_at := func(t: float) -> void:
		set_visual_offset(control, offset * (1.0 - t))
	tween.tween_method(place_at, 0.0, 1.0, maxf(duration, 0.001)).set_trans(trans).set_ease(ease_type)
	if fade:
		tween.parallel().tween_property(control, ^"modulate:a", 1.0, maxf(duration, 0.001)) \
				.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void: set_visual_offset(control, Vector2.ZERO))
	control.set_meta(_SLIDE_META, tween)
	return tween


## Addition: whether [param control] is sliding now (a slide, a bump or a jolt; since milestone 21 also its drawing's
## spring while it moves: [method spring_in], [method knock], [method hop]).
static func is_sliding(control: CanvasItem) -> bool:
	if control == null:
		return false
	var spring := UiSpring.find(control, SPRING_CHANNEL)
	if spring != null and spring.is_live():
		return true
	if not control.has_meta(_SLIDE_META):
		return false
	var tween: Tween = control.get_meta(_SLIDE_META)
	return tween != null and tween.is_valid() and tween.is_running()


## Addition: stops [param control]'s slide (a bump, a jolt, its drawing's spring) and gives its drawing back to its
## place.
static func stop_slide(control: CanvasItem) -> void:
	if control == null:
		return
	if control.has_meta(_SLIDE_META):
		var previous: Tween = control.get_meta(_SLIDE_META)
		if previous != null and previous.is_valid():
			previous.kill()
		control.remove_meta(_SLIDE_META)
	var spring := UiSpring.find(control, SPRING_CHANNEL)
	if spring != null:
		spring.target = Vector2.ZERO
		spring.settle()
	set_visual_offset(control, Vector2.ZERO)


## Addition: ends every motion of this table on [param control] at once, at its end state: in place, opaque, a vanish
## hidden for good (or freed) (a skip; a test).
static func finish(control: CanvasItem) -> void:
	if control == null or not is_instance_valid(control):
		return
	var faded := control.has_meta(_SLIDE_META) and is_sliding(control)
	stop_slide(control)
	if faded:
		_kill_fade(control)
		control.modulate.a = 1.0
	if control.has_meta(_VANISH_META):
		var tween: Tween = control.get_meta(_VANISH_META)
		var free_after := bool(control.get_meta(_VANISH_FREE_META, false))
		if tween != null and tween.is_valid():
			tween.kill()
		_end_vanish(control, free_after)


## Addition: shows [param control], which its owner has just hidden ([code]visible = false[/code]: it takes no input
## from now on, its signals have fired, the logic moved on), as it was last drawn for [param duration] seconds more,
## fading out while it slides by [param offset] (whole pixels): a picture of it ([method ghost_of], taken from the
## frame on screen, so whatever its controls do once hidden cannot blank it) on top of it, which takes no input. Then
## the picture goes, and with [param free_after] the control is freed (a window freed when it closes frees after its
## motion). With [param on_top] the picture is raised over every later sibling (the main menu's cross-fade lays the
## old screen's picture over the new one). Showing the control again (a fade or a slide in) cancels it. Nothing waits
## for it. Where no picture can be taken (headless), the motion still runs its time without one. [param picture] is
## the one the owner took with [method ghost_of] just before hiding the control (a hidden control gives none); it is
## used or freed. Returns
## the tween, or null when the control is visible or outside the tree (it is then freed at once with
## [param free_after]).
static func vanish(control: CanvasItem, offset: Vector2, duration: float, free_after: bool = false,
		on_top: bool = false, picture: TextureRect = null) -> Tween:
	if control == null or not is_instance_valid(control):
		if picture != null:
			picture.free()
		return null
	_stop_vanish(control)
	stop_slide(control)
	if control.visible or not control.is_inside_tree() or duration <= 0.0:
		if picture != null:
			picture.free()
		if free_after:
			control.queue_free()
		return null
	var ghost := picture
	if ghost == null and control is Control:
		ghost = ghost_of(control as Control)
	if ghost != null:
		control.add_sibling(ghost)
		if on_top:
			ghost.get_parent().move_child(ghost, -1)
	var start := ghost.position if ghost != null else Vector2.ZERO
	var tween := control.create_tween()
	var fade_at := func(t: float) -> void:
		if ghost != null and is_instance_valid(ghost):
			ghost.position = (start + offset * t).round()
			ghost.modulate.a = 1.0 - t
	tween.tween_method(fade_at, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _end_vanish(control, free_after))
	control.set_meta(_VANISH_META, tween)
	control.set_meta(_VANISH_FREE_META, free_after)
	control.set_meta(_GHOST_META, ghost)
	return tween


## Addition: a picture of [param control] as the last frame drew it (a TextureRect of the screen's pixels over its
## rect, nearest filtering, at its place in its parent's coordinates, taking no input), or null where the screen
## cannot be read (headless), the control is not shown (take it before hiding the control) or it lies off the screen.
## The copy stays on the GPU (fix/window-close-hitch, 2026-11-07): the picture's child [code]Copy[/code], a
## SubViewport the size of the control's rect in window pixels, draws that rect of the viewport's texture once
## ([constant SubViewport.UPDATE_ONCE]). Godot draws a SubViewport before the viewport it sits in, so the copy is made
## at the next frame's start, while the viewport's texture still holds the frame the control was last drawn in. Step 6
## read the whole frame back to the CPU instead ([code]get_image()[/code]), which stalled the frame: 37 to 49 ms a close
## at 1920×1080 (docs/status/juice_tune.md). The picture must enter the tree in the frame it is taken
## ([method vanish] adds it at once).
static func ghost_of(control: Control) -> TextureRect:
	if control == null or not control.is_visible_in_tree() or DisplayServer.get_name() == "headless":
		return null
	var viewport := control.get_viewport()
	var screen := viewport.get_texture()
	if screen == null:
		return null
	var canvas := control.get_global_transform_with_canvas()
	var to_window := viewport.get_final_transform() * canvas
	var corner := to_window * Vector2.ZERO
	var far := to_window * control.size
	var region := Rect2i(Vector2i(corner.round()), Vector2i((far - corner).round())).intersection(
			Rect2i(Vector2i.ZERO, Vector2i(screen.get_size())))
	if region.size.x <= 0 or region.size.y <= 0:
		return null
	var source := Sprite2D.new()
	source.texture = screen
	source.centered = false
	source.region_enabled = true
	source.region_rect = Rect2(region)
	source.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var copy := SubViewport.new()
	copy.name = "Copy"
	copy.size = region.size
	copy.disable_3d = true
	copy.transparent_bg = false
	copy.render_target_update_mode = SubViewport.UPDATE_ONCE
	copy.add_child(source)
	var ghost := TextureRect.new()
	ghost.name = "Ghost"
	ghost.add_child(copy)
	ghost.texture = copy.get_texture()
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_SCALE
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.focus_mode = Control.FOCUS_NONE
	ghost.position = control.position
	ghost.size = control.size
	return ghost


## Addition: the picture a [method vanish] shows now, or null (tests).
static func vanish_ghost(control: CanvasItem) -> TextureRect:
	if control == null or not control.has_meta(_GHOST_META):
		return null
	var ghost: Variant = control.get_meta(_GHOST_META)
	return ghost as TextureRect if ghost is TextureRect and is_instance_valid(ghost) else null


## Addition: whether [param control] is still drawn by a [method vanish].
static func is_vanishing(control: CanvasItem) -> bool:
	if control == null or not control.has_meta(_VANISH_META):
		return false
	var tween: Tween = control.get_meta(_VANISH_META)
	return tween != null and tween.is_valid() and tween.is_running()


## Addition: a 1-px drop of [param control]'s drawing for [param hold] seconds, then back (a drop landing on a slot).
static func bump(control: CanvasItem, pixels: int = BUMP_PIXELS, hold: float = BUMP_HOLD) -> Tween:
	stop_slide(control)
	set_visual_offset(control, Vector2.ZERO if motion_off() else Vector2(0, pixels))
	var tween := control.create_tween()
	tween.tween_interval(hold)
	tween.tween_callback(func() -> void: set_visual_offset(control, Vector2.ZERO))
	control.set_meta(_SLIDE_META, tween)
	return tween


## Addition: shakes [param control]'s drawing by [param pixels] horizontally (+, -, +, back, a half-cycle of
## [constant SHAKE_STEP] each) without moving it (the HP bar's frame on a heavy hit).
static func jolt(control: CanvasItem, pixels: int = JOLT_PIXELS) -> Tween:
	stop_slide(control)
	var tween := control.create_tween()
	var reach := 0 if motion_off() else pixels
	for side: float in [1.0, -1.0, 1.0, 0.0]:
		tween.tween_callback(func() -> void: set_visual_offset(control, Vector2(side * reach, 0)))
		tween.tween_interval(SHAKE_STEP)
	control.set_meta(_SLIDE_META, tween)
	return tween


## Addition: slides each of [param pages] in from the side of the tab chosen: from the right when [param direction] is
## positive (a tab to the right of the last), from the left when negative ([constant TAB_PIXELS]); 0 does nothing.
## **Changed** (milestone 21 step 1; UI_DESIGN 33.2): on SNAP from 6 px (6 3 0 −1 −1 0) in place of the 0.08 s QUAD
## out tween ([method spring_in]).
static func slide_page(pages: Array, direction: int) -> void:
	if direction == 0:
		return
	var from := Vector2(TAB_PIXELS * signi(direction), 0)
	for page: Variant in pages:
		var item := page as CanvasItem
		if item != null and is_instance_valid(item) and item.is_visible_in_tree():
			spring_in(item, from)


# --- Springs and the motion level (milestone 21 step 1) -------------------------------------------------------------


## Addition (milestone 21 step 1): the channel of a control's drawing spring (its visual offset).
const SPRING_CHANNEL := &"offset"
## Addition: the shadow under a lifted icon: its silhouette 1 px down and right, at this alpha in `border_lo` (as the
## drag ghost's).
const ICON_SHADOW_ALPHA := 0.5
## Addition: the hover glint's sweep across an icon (UI_DESIGN 33.2: one sweep, 0.35 s, any rarity).
const HOVER_GLINT := 0.35
## Addition: the metadata naming the TextureRect icon of an item well (GoodsTile.well) that hops when the row or tile
## holding it is hovered (GuildRow.put hooks it through [method hover_icon]).
const HOVER_ICON_META := &"_ui_hover_icon"
const _ICON_HOVER_META := &"_ui_icon_hover"
const _ICON_HOSTS_META := &"_ui_icon_hosts"
const _ICON_HOOKED_META := &"_ui_icon_hooked"


## Addition (milestone 21; DECISIONS MJ11): the Interface motion level (Settings.MOTION_OFF, _CALM or _FULL).
static func motion_level() -> int:
	return int(Settings.get_value(Settings.MOTION))


## Addition: whether Interface motion is Off (no offsets: things fade in place).
static func motion_off() -> bool:
	return motion_level() == Settings.MOTION_OFF


## Addition: whether Interface motion is Calm (no overshoot, half kicks, no stagger).
static func motion_calm() -> bool:
	return motion_level() == Settings.MOTION_CALM


## Addition: [param seconds] apart for a stagger, or 0 when Interface motion is Calm or Off (everything at once).
static func stagger(seconds: float) -> float:
	return seconds if motion_level() == Settings.MOTION_FULL else 0.0


## Addition (milestone 21 step 1; UI_DESIGN 33.2): [param control]'s drawing spring (its visual offset), of
## [param spring_preset].
static func spring_of(control: CanvasItem, spring_preset: UiSpring.Preset = UiSpring.Preset.SNAP) -> UiSpring:
	return UiSpring.of(control, SPRING_CHANNEL, spring_preset)


## Addition: [param control]'s drawing starts [param offset] px away and springs into place with
## [param spring_preset] (SNAP from 4 px: a window's open, a dialog's pop; SNAP from 6 px: a tab page; BOUNCE from 6
## to 8 px: an arrival). The control never moves (a visual offset). Calm springs without overshoot; Off draws it in
## place at once. Returns the spring.
static func spring_in(control: CanvasItem, offset: Vector2,
		spring_preset: UiSpring.Preset = UiSpring.Preset.SNAP) -> UiSpring:
	_stop_vanish(control)
	if control.has_meta(_SLIDE_META):
		var previous: Tween = control.get_meta(_SLIDE_META)
		if previous != null and previous.is_valid():
			previous.kill()
		control.remove_meta(_SLIDE_META)
	var spring := spring_of(control, spring_preset)
	spring.target = Vector2.ZERO
	spring.displace(offset)
	return spring


## Addition (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3): the staged opening of a complex
## menu ([param owner]: the screen, window or dialog): [param frame] first (one block fading in over 0.08 s and rising
## from 4 px below; empty when the owner pops by itself), then [param sections] from 0.04 s, 0.03 s apart (the rows of a
## list or grid 0.02 s apart from their section's start; UiOpening's entries), then [param bottom] with the last
## section; nothing starts after [param latest] (UiOpening.CAP_MENU 0.20 s, CAP_WINDOW 0.10 s). Only drawings move and
## fade; the first key, click or wheel tick finishes it. [param with_owner]: the owner pops by itself (Calm and Off then
## stage nothing). Returns the opening (null when nothing is staged).
static func open_staged(owner: Control, frame: Array, sections: Array, bottom: Array = [],
		latest: float = UiOpening.CAP_MENU, with_owner: bool = false) -> UiOpening:
	return UiOpening.stage(owner, frame, sections, bottom, latest, UiOpening.FIRST_SECTION,
			Vector2(0, UiOpening.STAGE_RISE), with_owner)


## Addition (milestone 21 step 2): [param items] of [param owner] fade in and spring in from [param offset] (4 px below
## by default), one after another from [param start] seconds, [param gap] apart (the escape menu's buttons 0.02 s
## apart), none after [param latest]; the first key, click or wheel tick finishes them. [param with_owner]: the owner
## pops by itself (Calm and Off then stage nothing). Returns the opening (null when nothing is staged).
static func cascade(owner: Control, items: Array, start: float = 0.0, gap: float = UiOpening.ROW_GAP,
		offset: Vector2 = Vector2(0, UiOpening.STAGE_RISE), latest: float = UiOpening.CAP_MENU,
		with_owner: bool = false) -> UiOpening:
	return UiOpening.stage(owner, [], [UiOpening.each(items, gap, offset)], [], latest, start, offset,
			with_owner)


## Addition (milestone 21 step 2; UI_DESIGN 33.3 "Tabs"): a tab switch replays stage 2 for the new page only: its
## [param sections] (UiOpening's entries) cascade from 0, sliding from the side of the tab chosen ([param direction]
## > 0 from the right, < 0 from the left; SNAP from 6 px) as they fade in; 0 does nothing. Returns the opening.
static func stage_page(owner: Control, sections: Array, direction: int,
		latest: float = UiOpening.CAP_MENU) -> UiOpening:
	if direction == 0:
		return null
	return UiOpening.stage(owner, [], sections, [], latest, 0.0, Vector2(TAB_PIXELS * signi(direction), 0))


## Addition: finishes [param owner]'s staged opening at once (every part in place and opaque). Returns whether one ran.
static func finish_opening(owner: Control) -> bool:
	return UiOpening.finish_of(owner)


## Addition: knocks [param control]'s drawing [param pixels] px (1 to 3) along [param direction] (down by default)
## with KNOCK: 0 1 1 0, 0 2 1 0, 0 3 2 1 −1 −1 0. A knock adds to a running one. Returns the spring.
static func knock(control: CanvasItem, pixels: int, direction: Vector2 = Vector2.DOWN) -> UiSpring:
	var spring := spring_of(control, UiSpring.Preset.KNOCK)
	spring.kick(direction.normalized() * UiSpring.knock_kick(pixels))
	return spring


## Addition: a hop of [param control]'s drawing in place with HOP: [param impulse] px/s upward (UiSpring.HOP_KICK:
## 0 −2 −2 −1 0; HOP_KICK_STRONG: 0 −3 −3 −2 −1 0 1 1 0). Returns the spring.
static func hop(control: CanvasItem, impulse: float = UiSpring.HOP_KICK) -> UiSpring:
	var spring := spring_of(control, UiSpring.Preset.HOP)
	spring.kick(Vector2(0.0, -impulse))
	return spring


## Addition (UI_DESIGN 33.2 "Item icons on hover"): gives [param icon] (a TextureRect item icon: the Market's and the
## Smith's goods, the Library's item tiles) the item icons' hover reaction while the pointer is over [param host] (the
## tile or row that takes the hover): the icon lifts with HOP (0 −1 −2 −2 −1, held at −1) over a 1-px shadow (its
## silhouette in `border_lo` at 50 %, 1 px down and right, drawn behind it), and one glint sweep crosses it as the
## hover starts (not with Reduce flashing, nor on an icon wearing a material of its own: a sold good's grey); on
## leaving it drops back. Only the drawing moves. A host may carry several icons.
static func hover_icon(host: Control, icon: TextureRect) -> void:
	if host == null or icon == null:
		return
	var shadow := TextureRect.new()
	shadow.name = "Shadow"
	shadow.texture = icon.texture
	shadow.stretch_mode = icon.stretch_mode
	shadow.expand_mode = icon.expand_mode
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true
	shadow.self_modulate = Color(UiPalette.BORDER_LO, ICON_SHADOW_ALPHA)
	shadow.position = Vector2(1, 1)
	shadow.size = icon.size
	shadow.visible = false
	icon.add_child(shadow)
	icon.resized.connect(func() -> void:
		if is_instance_valid(shadow):
			shadow.size = icon.size)
	icon.set_meta(_ICON_HOVER_META, shadow)
	var hosted: Array = (host.get_meta(_ICON_HOSTS_META, []) as Array).filter(
			func(ref: Variant) -> bool: return (ref as WeakRef).get_ref() != null)
	hosted.append(weakref(icon))
	host.set_meta(_ICON_HOSTS_META, hosted)
	if host.has_meta(_ICON_HOOKED_META):
		return
	host.set_meta(_ICON_HOOKED_META, true)
	host.mouse_entered.connect(func() -> void: _hover_icons(host, true))
	host.mouse_exited.connect(func() -> void: _hover_icons(host, false))


## Addition: lifts ([param on]) or drops [param icon] as [method hover_icon] does (the host's hover; tests).
static func lift_icon(icon: TextureRect, on: bool) -> void:
	if icon == null or not is_instance_valid(icon):
		return
	var shadow: TextureRect = icon.get_meta(_ICON_HOVER_META) if icon.has_meta(_ICON_HOVER_META) else null
	var spring := UiSpring.of(icon, SPRING_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_UI,
			func(offset: Vector2) -> void:
				if is_instance_valid(icon):
					set_visual_offset(icon, offset)
					if shadow != null and is_instance_valid(shadow):
						shadow.visible = offset.y < 0.0)
	if on:
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
		_glint_once(icon)
	else:
		spring.set_target(Vector2.ZERO)


## Addition (UI_DESIGN 33.2 "The sidebar's HP bar on a hit", "The party frames' HP bars"): how many pixels a fall from
## [param before] to [param after] of [param maximum] knocks an HP bar down: 1 for 10 to 25 % of the maximum, 2 for 25
## to 50 %, 3 for half or more, 0 below 10 % (or for a rise).
static func loss_knock(before: float, after: float, maximum: float) -> int:
	if maximum <= 0.0 or after >= before:
		return 0
	var share := (before - after) / maximum
	if share >= 0.5:
		return 3
	if share >= 0.25:
		return 2
	if share >= 0.1:
		return 1
	return 0


## Addition: whether [param icon] is lifted now (drawn above its place).
static func is_icon_lifted(icon: CanvasItem) -> bool:
	return visual_offset(icon).y < 0.0


static func _hover_icons(host: Control, on: bool) -> void:
	if not is_instance_valid(host):
		return
	var hosted: Array = host.get_meta(_ICON_HOSTS_META, [])
	for ref: Variant in hosted:
		var icon := (ref as WeakRef).get_ref() as TextureRect
		if icon != null and icon.is_inside_tree():
			lift_icon(icon, on and not (host is BaseButton and (host as BaseButton).disabled))


# One glint sweep across [param icon] (UI_DESIGN 33.2): a rarity_glint material for HOVER_GLINT seconds, then none.
static func _glint_once(icon: TextureRect) -> void:
	if reduce_flashing() or not icon.is_inside_tree():
		return
	var current := icon.material as ShaderMaterial
	if icon.material != null and (current == null or current.shader != GLINT_SHADER):
		return
	var glint := current if current != null else ShaderMaterial.new()
	glint.shader = GLINT_SHADER
	icon.material = glint
	glint.set_shader_parameter(&"sweep", 0.0)
	var tween := icon.create_tween()
	tween.tween_method(func(t: float) -> void: glint.set_shader_parameter(&"sweep", t), 0.0, 1.0, HOVER_GLINT) \
			.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if is_instance_valid(icon) and icon.material == glint:
			icon.material = null)


## Addition: makes [param button]'s content (its text and icon) sit [constant PRESS_PIXELS] px lower while it is
## held, through copies of its pressed boxes with the content moved down (UI_DESIGN 32.6 "Buttons"). Toggle buttons
## (their pressed box means selected) and check boxes are left alone. Called once per button (the Overlay dresses
## every Button the tree adds).
static func press(button: Button) -> void:
	if button == null or button.has_meta(_PRESS_DRESSED) or button is CheckBox or button is CheckButton:
		return
	button.set_meta(_PRESS_DRESSED, true)
	button.button_down.connect(func() -> void: _press_down(button))
	button.button_up.connect(func() -> void: _press_up(button))


## Addition (phase C1, GDD §16.2 S9, review change 2): [param control]'s firm press: a −3 /s kick on its own stiff
## scale channel (k 300 / c 24, DH's 1/60-s step), a dip of about 5 % at 0.05 s that settles in about 0.22 s with no
## visible rebound, drawn on top of the hover's scale (the channels multiply). Nothing on a static screen
## ([method make_static]), a scale-locked panel, or at Interface motion Off. Returns the spring (null when nothing moves).
static func press_kick(control: CanvasItem) -> UiSpring:
	if control == null or is_static(control) or is_scale_locked(control):
		return null
	var spring := UiSpring.of_dh(control, PRESS_CHANNEL, UiSpring.DH_PRESS.x, UiSpring.DH_PRESS.y)
	spring.kick(Vector2.ONE * UiSpring.PRESS_KICK)
	return spring


## Addition (phase C1, GDD §16.2 S9): [param control]'s hover: its scale springs toward [param grown] (buttons
## UiSpring.BUTTON_HOVER 1.1, cards UiSpring.CARD_HOVER 1.2) on DH's 150 / 10 when [param on], back to 1 when not;
## [param tilt] (°/s; menu buttons [constant MENU_TILT_KICK], its sign the pointer's side: positive leans the top right)
## kicks its tilt on the same spring constants. A hover within 0.15 s of the last is not kicked again (UiSpring.try_kick),
## though its target still moves. Nothing on a static screen or a scale-locked panel. Returns the scale spring.
static func hover_grow(control: CanvasItem, on: bool, grown: float = UiSpring.BUTTON_HOVER,
		tilt: float = 0.0) -> UiSpring:
	if control == null or is_static(control) or is_scale_locked(control):
		return null
	var spring := UiSpring.of_dh(control, HOVER_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	spring.set_target(Vector2.ONE * (grown if on else 1.0))
	if on and tilt != 0.0 and UiSpring.try_kick(control):
		var turn := UiSpring.of_dh(control, TILT_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
				UiSpring.Kind.ROTATION)
		turn.kick(Vector2(tilt, 0.0))
	return spring


## Addition (phase C1, GDD §16.12 "Settings and Help are static", review change 4): marks [param root] static: nothing
## inside it springs or bounces ([method press_kick], [method hover_grow] and PixelButton's press look up the tree for
## the mark); hovered rows, toggles and steppers keep DD's static highlight. [param on] false lifts it.
static func make_static(root: Node, on: bool = true) -> void:
	if root == null:
		return
	if on:
		root.set_meta(_STATIC_META, true)
	elif root.has_meta(_STATIC_META):
		root.remove_meta(_STATIC_META)


## Addition (phase C1): whether [param node] lies in a static screen ([method make_static]: it or an ancestor is marked).
static func is_static(node: Node) -> bool:
	var at := node
	while at != null:
		if at.has_meta(_STATIC_META):
			return true
		at = at.get_parent()
	return false


## Addition (phase C1, GDD §16.2 S19, review change 3): a popup or modal panel rises into place from [param from] below
## (159 px) over [param seconds] (0.45 s) with an overshooting ease (BACK out), fading in with [param fade]; it never
## scales (the panel's scale is locked). The panel itself never moves (a visual offset). Returns the tween.
static func panel_rise(panel: Control, from: float = POPUP_RISE, seconds: float = POPUP_SECONDS,
		fade: bool = false) -> Tween:
	lock_scale(panel)
	return slide_in(panel, Vector2(0.0, from), seconds, 0.0, fade, Tween.TRANS_BACK, Tween.EASE_OUT)


## Addition (phase C1, GDD §16.2 S19): a popup or modal panel the owner has just hidden sinks [param by] px (193) over
## [param seconds] (0.45 s, BACK in) as a fading picture ([method vanish]: closing never blocks input); it never scales.
## [param picture] is the one taken with [method ghost_of] before hiding it. Returns the tween.
static func panel_sink(panel: Control, by: float = POPUP_SINK, seconds: float = POPUP_SECONDS,
		picture: TextureRect = null) -> Tween:
	lock_scale(panel)
	return vanish(panel, Vector2(0.0, by), seconds, false, false, picture)


## Addition (phase C1, GDD §16.2 S20): a detail panel's new content (boss or character details after a selection
## change) rises [param rise] px (6) and fades in over [param seconds] (0.10 s); the panel around it stays still and
## nothing scales. Returns the tween.
static func content_refresh(content: Control, rise: float = DETAIL_RISE, seconds: float = DETAIL_SECONDS) -> Tween:
	lock_scale(content)
	return slide_in(content, Vector2(0.0, rise), seconds, 0.0, true, Tween.TRANS_QUAD, Tween.EASE_OUT)


## Addition (phase C1, GDD §16.2 S22): a Run Summary block arrives after [param delay] s (0.12 s apart): it rises
## [param rise] px (16) on DH's 150 / 10 spring while it fades in over [constant BLOCK_FADE] s; it never scales. The
## block itself never moves. Returns the offset spring.
static func block_in(block: Control, delay: float = 0.0, rise: float = BLOCK_RISE) -> UiSpring:
	lock_scale(block)
	_kill_fade(block)
	var spring := UiSpring.of_dh(block, BLOCK_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
			UiSpring.Kind.OFFSET)
	if motion_off():
		block.modulate.a = 1.0
		spring.settle()
		return spring
	block.modulate.a = 0.0
	var tween := block.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func() -> void: spring.displace(Vector2(0.0, rise)))
	tween.tween_property(block, ^"modulate:a", 1.0, BLOCK_FADE).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	block.set_meta(_FADE_META, tween)
	return spring


## Addition: whether [param control]'s content is pressed down now ([method press]).
static func is_pressed_down(control: Control) -> bool:
	return control != null and control.has_meta(_PRESS_META)


## Addition: the press offset of [param control]'s content ([constant PRESS_PIXELS] while held, else 0), for
## controls that draw part of their content themselves (PixelButton's key cap).
static func press_offset(control: Control) -> int:
	return PRESS_PIXELS if is_pressed_down(control) else 0


static func _press_down(button: Button) -> void:
	if not is_instance_valid(button) or button.toggle_mode or button.has_meta(_PRESS_META):
		return
	var kept := {}
	for state: StringName in _PRESS_STATES:
		if button.has_theme_stylebox_override(state):
			kept[state] = button.get_theme_stylebox(state)
		var box := button.get_theme_stylebox(state)
		if box == null:
			continue
		button.add_theme_stylebox_override(state, _pressed_box(box))
	button.set_meta(_PRESS_META, kept)
	button.queue_redraw()


static func _press_up(button: Button) -> void:
	if not is_instance_valid(button) or not button.has_meta(_PRESS_META):
		return
	var kept: Dictionary = button.get_meta(_PRESS_META)
	button.remove_meta(_PRESS_META)
	for state: StringName in _PRESS_STATES:
		if kept.has(state):
			button.add_theme_stylebox_override(state, kept[state])
		else:
			button.remove_theme_stylebox_override(state)
	button.queue_redraw()


# A copy of [param box] whose content sits PRESS_PIXELS lower (its height kept: the bottom margin gives what the top
# takes), cached by the box.
static func _pressed_box(box: StyleBox) -> StyleBox:
	var key := box.get_instance_id()
	if _pressed_boxes.has(key):
		return _pressed_boxes[key]
	var copy := box.duplicate() as StyleBox
	var top := box.get_margin(SIDE_TOP)
	var bottom := box.get_margin(SIDE_BOTTOM)
	var moved := minf(float(PRESS_PIXELS), bottom)
	copy.content_margin_top = top + moved
	copy.content_margin_bottom = bottom - moved
	copy.content_margin_left = box.get_margin(SIDE_LEFT)
	copy.content_margin_right = box.get_margin(SIDE_RIGHT)
	_pressed_boxes[key] = copy
	return copy


static func _stop_vanish(control: CanvasItem) -> void:
	if control == null or not control.has_meta(_VANISH_META):
		return
	var tween: Tween = control.get_meta(_VANISH_META)
	if tween != null and tween.is_valid():
		tween.kill()
	control.remove_meta(_VANISH_META)
	control.remove_meta(_VANISH_FREE_META)
	_drop_ghost(control)


static func _end_vanish(control: CanvasItem, free_after: bool) -> void:
	if not is_instance_valid(control):
		return
	control.remove_meta(_VANISH_META)
	control.remove_meta(_VANISH_FREE_META)
	_drop_ghost(control)
	if free_after:
		control.queue_free()


static func _drop_ghost(control: CanvasItem) -> void:
	var ghost := vanish_ghost(control)
	if ghost != null:
		ghost.queue_free()
	if control.has_meta(_GHOST_META):
		control.remove_meta(_GHOST_META)


# Sets [param item]'s canvas transform to its own plus [param entry]'s visual offset (whole pixels), and (phase C1) its
# channels' scale and rotation about the pivot (a Control's centre, a Node2D's origin), unrounded, as Control and Node2D
# would.
static func _apply_transform(item: CanvasItem, entry: Dictionary) -> void:
	if not is_instance_valid(item) or not item.is_inside_tree():
		return
	var xform := item.get_transform()
	var factor := Vector2.ONE
	for channel_scale: Vector2 in (entry.get("scales", {}) as Dictionary).values():
		factor *= channel_scale
	var degrees := 0.0
	for channel_turn: float in (entry.get("rotations", {}) as Dictionary).values():
		degrees += channel_turn
	if factor != Vector2.ONE or degrees != 0.0:
		var pivot := (item as Control).size / 2.0 if item is Control else Vector2.ZERO
		var local := Transform2D(deg_to_rad(degrees), factor, 0.0, pivot) * Transform2D(0.0, -pivot)
		xform = xform * local
	var offset: Vector2 = entry.get("offset", Vector2.ZERO)
	xform.origin = (xform.origin + offset).round() if factor == Vector2.ONE and degrees == 0.0 \
			else xform.origin + offset
	RenderingServer.canvas_item_set_transform(item.get_canvas_item(), xform)


# [param item]'s visual entry (a copy to fill and [method _store]): offset, scales and rotations by channel.
static func _entry_of(item: CanvasItem) -> Dictionary:
	var kept: Dictionary = _offsets.get(item.get_instance_id(), {})
	if not kept.is_empty():
		return kept
	return {"ref": weakref(item), "offset": Vector2.ZERO, "scales": {}, "rotations": {}}


# Keeps [param entry] for [param item] and applies it; an entry that draws nothing (no offset, scale or rotation) is
# dropped and the item's own transform given back.
static func _store(item: CanvasItem, entry: Dictionary) -> void:
	var key := item.get_instance_id()
	var idle: bool = (entry["offset"] as Vector2) == Vector2.ZERO and (entry["scales"] as Dictionary).is_empty() \
			and (entry["rotations"] as Dictionary).is_empty()
	if idle:
		if _offsets.has(key):
			_offsets.erase(key)
			_apply_transform(item, entry)
		return
	_offsets[key] = entry
	_hook_pre_draw()
	_apply_transform(item, entry)


# Connects the offsets' re-application to RenderingServer.frame_pre_draw once. BE phase E2: the hook is the script's
# own static method (a plain object callable, no lambda) and is dropped when the scene tree's root leaves: the
# RenderingServer outlives the scripting language at exit, and a GDScript lambda still connected to it was freed after
# the language, which crashed every build at exit once the menu had used an offset.
static func _hook_pre_draw() -> void:
	if _pre_draw_hook.is_valid():
		return
	_pre_draw_hook = Callable(UiMotion, &"_apply_offsets")
	RenderingServer.frame_pre_draw.connect(_pre_draw_hook)
	var tree := Engine.get_main_loop() as SceneTree
	var unhook := Callable(UiMotion, &"_unhook_pre_draw")
	if tree != null and tree.root != null and not tree.root.tree_exiting.is_connected(unhook):
		tree.root.tree_exiting.connect(unhook, CONNECT_ONE_SHOT)


# Disconnects [method _hook_pre_draw]'s hook (the root leaving the tree at exit).
static func _unhook_pre_draw() -> void:
	if _pre_draw_hook.is_valid() and RenderingServer.frame_pre_draw.is_connected(_pre_draw_hook):
		RenderingServer.frame_pre_draw.disconnect(_pre_draw_hook)
	_pre_draw_hook = Callable()


# Re-applies every visual offset just before the frame is drawn (a layout pass this frame may have set the item's
# transform back) and forgets the freed items.
static func _apply_offsets() -> void:
	if _offsets.is_empty():
		return
	for key: int in _offsets.keys():
		var entry: Dictionary = _offsets[key]
		var item := (entry["ref"] as WeakRef).get_ref() as CanvasItem
		if item == null:
			_offsets.erase(key)
			continue
		_apply_transform(item, entry)


static func _kill_fade(item: CanvasItem) -> void:
	if item.has_meta(_FADE_META):
		var previous: Tween = item.get_meta(_FADE_META)
		if previous != null and previous.is_valid():
			previous.kill()
