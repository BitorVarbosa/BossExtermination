class_name MenuMotion
extends RefCounted
## The menus' motion of GDD §16.12 in one place (phase C5; §16.2 S15-S23, the user's direction for springy menus): the
## panel swap between menu screens (S16), the staged arrival of a screen's children (S17, through MenuStage), the DH
## popup of modals (S19), the detail panels' calm refresh (S20), the shared cards (S23) and the tumble of the cards left
## behind. Every value is DyingHero's, on UiSpring's DH channels (k / c at the fixed 1/60-s step). Never instantiated.
##
## Motion moves drawings, never targets (GDD §16.1): every helper moves a control's drawing (UiMotion's visual offset,
## scale and rotation), so clicks and keys work from the first frame at the final layout. Interface motion: Calm springs
## critically damped with half kicks (UiSpring's own rule) and drops the tumble; Off draws everything in place at once.
## Information panels never scale (review change 3): only cards, buttons and chips take the scale and tilt channels.

## S16: the incoming panel starts this far below its place when going deeper (px).
const SWAP_IN_FROM := 346.0
## S16: the incoming panel's target eases to rest over this (s).
const SWAP_IN_TIME := 0.20
## S16: the outgoing panel flies this far up when going deeper (px).
const SWAP_OUT_UP := 620.0
## S16: its flight's time (s).
const SWAP_OUT_TIME := 0.10
## S16 Back: the outgoing panel sinks this far (px) over [constant BACK_OUT_TIME].
const BACK_OUT_DOWN := 193.0
## S16 Back: the sink's time (s).
const BACK_OUT_TIME := 0.40
## S16 Back: the incoming panel drops from this far above (px).
const BACK_IN_FROM := 615.0
## The panel swap's spring channel.
const SWAP_CHANNEL := &"menu_swap"
## S17: the staged children start this long after the panel (s) ...
const STAGE_DELAY := 0.08
## ... this far apart (s).
const STAGE_GAP := 0.05
## S17: a card or row starts this far below its place (px).
const STAGE_FROM := 24.0
## S17: a card's scale pop starts here (300 / 10).
const CARD_POP_FROM := 0.6
## S17: a card's tilt kick (°/s, a random side).
const CARD_TILT := 120.0
## §16.12: the button row springs up from this far below (px) on DH's menu button spring (70 / 6) ...
const BUTTONS_FROM := 60.0
## ... this long after the last card (s).
const BUTTONS_AFTER := 0.10
## S23: the boss card's flight scale into Character Selection's chip.
const SHARED_CHIP_SCALE := 0.5
## S23: the character card's scale at the canvas centre.
const SHARED_CENTER_SCALE := 1.5
## §16.12: the cards left behind tumble with this gravity (px/s²) ...
const TUMBLE_GRAVITY := 1600.0
## ... and this spin (°/s, a random side) ...
const TUMBLE_SPIN := 240.0
## ... one after another, this far apart (s).
const TUMBLE_GAP := 0.03
## How long a tumble runs before its picture is gone (s).
const TUMBLE_TIME := 0.6
## The S9 press channel's kick for a keyboard submit ("pressed" 0.07 s).
const KEY_PRESS_HOLD := 0.07
## Selected cards bob this far (px) ...
const SELECTED_BOB := 2.0
## ... on this period (s).
const SELECTED_BOB_PERIOD := 1.6

# Presentation randomness (a tilt's side, a tumble's spin): never seeded, never fed back to the game (rule 3).
static var _rng: RandomNumberGenerator = null


## S16: [param screen] arrives: going deeper ([param deeper]) it springs up from [constant SWAP_IN_FROM] below while its
## spring's target eases to rest in [constant SWAP_IN_TIME] s (OUT overhead: BACK); going back it drops in from
## [constant BACK_IN_FROM] above. The screen itself never moves (its drawing does). Off: nothing moves.
static func swap_in(screen: Control, deeper: bool) -> void:
	if screen == null:
		return
	var spring := UiSpring.of_dh(screen, SWAP_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.OFFSET)
	if UiMotion.motion_off():
		spring.settle()
		return
	var start := Vector2(0.0, SWAP_IN_FROM if deeper else -BACK_IN_FROM)
	spring.settle()
	spring.displace(start)
	spring.set_target(start)
	var ease_target := func(t: float) -> void:
		spring.set_target(start * (1.0 - t))
	var rest := func() -> void:
		spring.set_target(Vector2.ZERO)
	var tween := screen.create_tween()
	# Calm never overshoots (GDD §16.3): the target eases without the overhead BACK.
	var trans := Tween.TRANS_BACK if UiMotion.motion_level() == Settings.MOTION_FULL else Tween.TRANS_QUAD
	tween.tween_method(ease_target, 0.0, 1.0, SWAP_IN_TIME).set_trans(trans).set_ease(Tween.EASE_OUT)
	tween.tween_callback(rest)


## S16: [param screen], which its owner has just hidden (it takes no input), leaves as a picture: going deeper it flies
## [constant SWAP_OUT_UP] up; back, it sinks [constant BACK_OUT_DOWN]. [param picture] is the one taken with
## UiMotion.ghost_of before hiding it. Nothing waits for it.
static func swap_out(screen: Control, deeper: bool, picture: TextureRect = null) -> void:
	if screen == null:
		if picture != null:
			picture.free()
		return
	var spring := UiSpring.find(screen, SWAP_CHANNEL)
	if spring != null:
		spring.settle()
	if UiMotion.motion_off():
		UiMotion.vanish(screen, Vector2.ZERO, UiMotion.SCREEN_FADE, false, true, picture)
		return
	if deeper:
		UiMotion.vanish(screen, Vector2(0.0, -SWAP_OUT_UP), SWAP_OUT_TIME * 3.0, false, true, picture)
	else:
		UiMotion.vanish(screen, Vector2(0.0, BACK_OUT_DOWN), BACK_OUT_TIME, false, true, picture)


## Whether [param screen]'s panel swap still moves (tests).
static func is_swapping(screen: Control) -> bool:
	var spring := UiSpring.find(screen, SWAP_CHANNEL)
	return spring != null and spring.is_live()


## Ends [param screen]'s panel swap at once (a skip).
static func finish_swap(screen: Control) -> void:
	var spring := UiSpring.find(screen, SWAP_CHANNEL)
	if spring != null:
		spring.set_target(Vector2.ZERO)
		spring.settle()


## S19 (review change 3): a popup or modal panel rises from 159 px below with an overhead ease and never scales
## (UiMotion.panel_rise); it replaces the Overlay's DD pop for Pause, Settings, Help and the confirmations.
static func popup_rise(panel: Control) -> void:
	if panel == null:
		return
	UiMotion.panel_rise(panel)


## S20 (review change 3): a detail panel's new content rises 6 px and fades in over 0.10 s; it never scales.
static func refresh(content: Control) -> void:
	if content == null or not content.is_visible_in_tree():
		return
	UiMotion.content_refresh(content)


## S9: a card's hover (target 1.2, a tilt kick toward the pointer's side) or a menu button's (1.1); [param on] false
## returns the target to 1. [param side] > 0 leans the top right.
static func hover(control: Control, on: bool, grown: float, side: float = 0.0) -> void:
	UiMotion.hover_grow(control, on, grown, side * UiMotion.MENU_TILT_KICK if on else 0.0)


## S9: the firm press of a card or button (review change 2: a ≈ 5 % dip that settles in ≈ 0.2 s).
static func press(control: Control) -> void:
	UiMotion.press_kick(control)


## S23: [param card]'s picture flies from where it is drawn now to [param to_center] (canvas coordinates of the target's
## centre) and to [param to_scale] on DH's 150 / 10, fading out at the end, on a layer above the menu. [param host] holds
## the picture (the menu's top layer). Returns the picture (null when no picture can be taken: headless, Off).
static func fly_card(card: Control, host: Control, to_center: Vector2, to_scale: float,
		seconds: float = 0.45) -> TextureRect:
	if card == null or host == null or UiMotion.motion_off():
		return null
	var picture := UiMotion.ghost_of(card)
	if picture == null:
		return null
	host.add_child(picture)
	var start := card.get_global_rect()
	picture.global_position = start.position
	picture.pivot_offset = start.size / 2.0
	var from_center := start.get_center()
	var place := func(drawn: Vector2) -> void:
		if is_instance_valid(picture):
			picture.global_position = start.position + drawn
	var size_to := func(drawn: Vector2) -> void:
		if is_instance_valid(picture):
			picture.scale = drawn
	var spring := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.OFFSET, place, picture)
	spring.set_target(to_center - from_center)
	var grow := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.SCALE, size_to, picture)
	grow.set_target(Vector2.ONE * to_scale)
	var tween := picture.create_tween()
	tween.tween_interval(maxf(0.0, seconds - 0.15))
	tween.tween_property(picture, ^"modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(picture.queue_free)
	return picture


## §16.12: [param cards] (the ones not chosen) tumble away as pictures: each falls with [constant TUMBLE_GRAVITY] and
## spins ±[constant TUMBLE_SPIN] °/s, [constant TUMBLE_GAP] s after the last, fading out. Calm and Off: no tumble.
## [param host] holds the pictures. Returns how many tumble.
static func tumble(cards: Array, host: Control) -> int:
	if host == null or UiMotion.motion_level() != Settings.MOTION_FULL:
		return 0
	var count := 0
	for value: Variant in cards:
		var card := value as Control
		if card == null or not card.is_visible_in_tree():
			continue
		var picture := UiMotion.ghost_of(card)
		if picture == null:
			continue
		host.add_child(picture)
		var rect := card.get_global_rect()
		picture.global_position = rect.position
		picture.pivot_offset = rect.size / 2.0
		var spin := TUMBLE_SPIN * (1.0 if rng().randf() < 0.5 else -1.0)
		var delay := TUMBLE_GAP * count
		var origin := rect.position
		var fall := func(t: float) -> void:
			if not is_instance_valid(picture):
				return
			var seconds := maxf(0.0, t - delay)
			picture.global_position = origin + Vector2(0.0, 0.5 * TUMBLE_GRAVITY * seconds * seconds)
			picture.rotation_degrees = spin * seconds
			picture.modulate.a = clampf(1.0 - seconds / TUMBLE_TIME, 0.0, 1.0)
		var tween := picture.create_tween()
		tween.tween_method(fall, 0.0, TUMBLE_TIME + delay, TUMBLE_TIME + delay)
		tween.tween_callback(picture.queue_free)
		count += 1
	return count


## Plays the cue [param id] when the audio content has it, else [param fallback] (GDD §17.9's new cues arrive with
## phase D: `card_flip` falls back on `ui_page`, a boss's roar on DD's `champion_roar`); nothing when neither exists.
static func cue(id: StringName, fallback: StringName = &"") -> void:
	if id != &"" and Audio.has_cue(id):
		Audio.play(id)
	elif fallback != &"" and Audio.has_cue(fallback):
		Audio.play(fallback)


## The menus' presentation RNG (unseeded; never the game's streams).
static func rng() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	return _rng


## A random side, -1 or 1 (a tilt kick's).
static func random_side() -> float:
	return 1.0 if rng().randf() < 0.5 else -1.0


## The bob of a selected card now (px, 0 at Off or with Reduce flashing): 2 px on a 1.6-s sine.
static func selected_bob(time_s: float) -> float:
	if UiMotion.motion_off() or UiMotion.reduce_flashing():
		return 0.0
	return roundf(sin(time_s * TAU / SELECTED_BOB_PERIOD) * SELECTED_BOB)
