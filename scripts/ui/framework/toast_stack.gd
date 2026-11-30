class_name ToastStack
extends Control
## The toast stack on the Overlay's Toasts layer (UI_DESIGN 3.4, 4.21, 8.4), behind Overlay.toast(text, tone): up
## to three toasts, newest at the bottom, growing upward with 4-px gaps and centred in the toast region (the dungeon's
## free rect above the feature chip, else the canvas). A fourth pushes the oldest out; an identical toast (same text
## and tone) merges into the visible one ("×2") and restarts its timer. Each shows for its kind's time (info and
## success 2.5 s, warnings 2.0 s, system notes 3.5 s, errors 6.0 s, tips 5.0 s), then fades out over 0.30 s; it comes
## in over 0.12 s with a 6-px rise. Toasts sit above modals (a save error stays readable) and never take the mouse.
## Milestone 20 step 6 (DECISIONS JU15; UI_DESIGN 32.6): the rise eases BACK out (a 1-px overshoot on whole pixels),
## and every new toast plays the `toast` cue at the end of its frame unless something else asked for a cue after it
## (a refusal's ui_error, a tip's own toast cue), so a toast never sounds twice.

## The most toasts shown at once.
const MAX_VISIBLE := 3
## Space between toasts.
const GAP := 4.0
## The entry rise in pixels.
const RISE := 6.0
## Seconds of the entry motion.
const IN_SECONDS := 0.12
## Seconds of the exit fade.
const OUT_SECONDS := 0.30
## The narrowest toast.
const MIN_WIDTH := 120.0
## The widest toast.
const MAX_WIDTH := 360.0
## Distance of the bottom toast from the canvas bottom when no region is set (UI_DESIGN 3.4: H - 16).
const DEFAULT_BOTTOM_MARGIN := 16.0
## Visible seconds per tone.
const DURATIONS := {
	&"info": 2.5, &"success": 2.5, &"warning": 2.0, &"system": 3.5, &"danger": 6.0, &"tip": 5.0,
}

## Where toasts go: centred horizontally in it, the bottom toast's bottom edge on its bottom edge. Empty = the canvas
## minus the default bottom margin.
var region: Rect2 = Rect2():
	set(value):
		region = value
		_layout()

var _toasts: Array[ToastView] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Shows [param text] in [param tone]; an identical visible toast merges instead. Returns the toast shown or merged.
func push(text: String, tone: StringName = &"info") -> ToastView:
	for toast: ToastView in _toasts:
		if toast.message == text and toast.tone == tone:
			toast.set_count(toast.count + 1)
			toast.remaining = duration_for(tone)
			if toast.leaving:
				toast.leaving = false
				UiMotion.stop_fade(toast)
				toast.modulate.a = 1.0
			_layout()
			return toast
	while _toasts.size() >= MAX_VISIBLE:
		var oldest: ToastView = _toasts.pop_front()
		remove_child(oldest)
		oldest.queue_free()
	var view := ToastView.new(text, tone)
	view.remaining = duration_for(tone)
	add_child(view)
	_toasts.append(view)
	_layout()
	view.modulate.a = 0.0
	var rest := view.position
	# Milestone 21 step 1 (DECISIONS MJ11): Interface motion Off fades the toast in place; Calm rises without the
	# BACK out overshoot.
	view.position = rest + Vector2(0, 0.0 if UiMotion.motion_off() else RISE)
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, ^"position:y", rest.y, IN_SECONDS) \
			.set_trans(Tween.TRANS_QUAD if UiMotion.motion_calm() else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, ^"modulate:a", 1.0, IN_SECONDS).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	view.entry_tween = tween
	_cue_after(Audio.request_count())
	return view


## Addition (milestone 20 step 6): the cue of a new toast.
const CUE := &"toast"


# Plays the toast cue at the end of the frame, unless a cue was asked for after [param requests_before].
func _cue_after(requests_before: int) -> void:
	var check := func() -> void:
		if is_instance_valid(self) and Audio.request_count() == requests_before:
			Audio.play(CUE)
	check.call_deferred()


## Removes every toast at once.
func clear() -> void:
	for toast: ToastView in _toasts:
		remove_child(toast)
		toast.queue_free()
	_toasts.clear()


## The toasts shown, oldest first.
func toasts() -> Array[ToastView]:
	return _toasts.duplicate()


## The visible seconds of [param tone].
static func duration_for(tone: StringName) -> float:
	return float(DURATIONS.get(tone, DURATIONS[&"info"]))


func _process(delta: float) -> void:
	advance(delta)


## Advances every toast's timer by [param delta] seconds: expired toasts start fading, faded ones are removed.
func advance(delta: float) -> void:
	var expired: Array[ToastView] = []
	for toast: ToastView in _toasts:
		toast.remaining -= delta
		if toast.leaving:
			if toast.remaining <= -OUT_SECONDS:
				expired.append(toast)
		elif toast.remaining <= 0.0:
			toast.leaving = true
			UiMotion.fade_out(toast, OUT_SECONDS)
	if expired.is_empty():
		return
	for toast: ToastView in expired:
		_toasts.erase(toast)
		remove_child(toast)
		toast.queue_free()
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _area() -> Rect2:
	if region.has_area():
		return region
	var canvas := get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, size)
	return Rect2(canvas.position, Vector2(canvas.size.x, canvas.size.y - DEFAULT_BOTTOM_MARGIN))


func _layout() -> void:
	if not is_inside_tree():
		return
	var area := _area()
	var max_width := minf(MAX_WIDTH, area.size.x - 16.0)
	var bottom := area.end.y
	for i in range(_toasts.size() - 1, -1, -1):
		var toast := _toasts[i]
		if toast.entry_tween != null and toast.entry_tween.is_valid():
			# A newer toast moved this one: finish its entry at once, or the tween would pull it back.
			toast.entry_tween.kill()
			toast.entry_tween = null
			if not toast.leaving:
				toast.modulate.a = 1.0
		toast.fit_width(MIN_WIDTH, max_width)
		var toast_size := toast.get_combined_minimum_size()
		toast.size = toast_size
		# Whole pixels: a font's line height can carry a float error (15.00003), which must not shift the top edge.
		toast.position = Vector2(floorf(area.position.x + (area.size.x - toast_size.x) / 2.0),
				roundf(bottom - toast_size.y))
		bottom = toast.position.y - GAP
