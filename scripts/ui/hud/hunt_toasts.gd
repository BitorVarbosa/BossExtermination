class_name HuntToasts
extends RefCounted
## BE phase C3 (GDD §15.3 "Toasts"): the hunt's toasts on the Overlay's stack with BE's kinds and times. A **hunt**
## toast (Lair Intel, structures, gates, the boss) is the theme's ToastHunt panel with its stripe in the hunt's colour
## (UiPalette.hunt(): the theme's ToastHunt stripes Morvath's, so the live boss's colour is set on the toast) and shows
## 3.5 s; the stage change's warning toast 3.5 s; the 75 % and 90 % warnings danger 6.0 s; a level-up success 2.5 s;
## "You learned Charge! — slot 2" 3.5 s. Identical toasts merge "×2" (the stack's rule). Never instantiated.
##
## Why here: the framework's ToastStack knows DD's tones only; a native &"hunt" tone (its variation, stripe and time)
## is requested of the framework's owner (docs/build/status/c3_hud.md), and these helpers restyle the toast it returns.

## The hunt toast's tone (the stack merges by text and tone).
const TONE_HUNT := &"hunt"
## Seconds a hunt toast shows (GDD §15.3).
const HUNT_SECONDS := 3.5
## Seconds the stage change's warning toast shows.
const STAGE_SECONDS := 3.5
## Seconds an ability-unlock toast shows.
const LEARNED_SECONDS := 3.5


## A hunt toast: the ToastHunt panel striped in the hunt's colour, 3.5 s. Returns it (null without a stack).
static func hunt(text: String) -> ToastView:
	var toast := _push(text, TONE_HUNT, HUNT_SECONDS)
	if toast != null:
		toast.theme_type_variation = &"ToastHunt"
		toast.add_theme_color_override(&"stripe", UiPalette.hunt())
		toast.queue_redraw()
	return toast


## A toast of DD's [param tone] shown for [param seconds] instead of its tone's time.
static func timed(text: String, tone: StringName, seconds: float) -> ToastView:
	return _push(text, tone, seconds)


static func _push(text: String, tone: StringName, seconds: float) -> ToastView:
	if text.is_empty() or Overlay == null:
		return null
	var stack := Overlay.toast_stack()
	if stack == null:
		return null
	var toast := stack.push(text, tone)
	if toast != null and not toast.leaving:
		toast.remaining = maxf(toast.remaining, seconds)
	return toast
