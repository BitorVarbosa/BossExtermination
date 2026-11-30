class_name FloatingText
extends Label
## One floating combat text (DECISIONS P6; UI_DESIGN 8.2, 8.3, 9.4): a Label with the LabelSettings of its style (Jersey
## 19 or 37, Silkscreen, Pixeloid, with the measured 1-px outlines), rising, holding and fading on the VisualTimings
## curves. Pooled by FxLayer; mouse-transparent. Scene: scenes/world/floating_text.tscn.
##
## The fonts come from the project Theme's label variations (WorldFonts), the colour from the event (element,
## condition, rarity) or the palette; each instance keeps its own LabelSettings per style, made once, so a pooled text
## allocates nothing when it plays again. Positions are whole pixels in world space: a text stays where it was spawned.
##
## Addition (milestone 20 step 3; DECISIONS JU9; UI_DESIGN 32.4): hit and crit numbers pop by position, never by
## scale: drawn VisualTimings.number_pop px higher for their first frame, then settling. A crit rises twice a hit's
## height, shakes ±1 px sideways for 0.12 s and flashes: its fill white for 0.06 s and its 1-px outline light for the
## shake's time. Reduce flashing (EntityView.reduce_flashing) drops both flashes; the shake stays. Heals rise slower.
##
## **Changed** (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): the pop is a HOP world spring (UiSpring on the
## replay's clock: the hit-stop holds it, Fast runs it ×1.5, Instant turns it off) kicked up as the number shows: a
## hit's hop draws 0 −2 −2 −1 0 px over its curve, a crit's stronger one 0 −3 −3 −2 −1 0 1 1 0 and replaces the crit's
## sideways shake (its fill and outline flashes stay).

## Proposed: The text faded out (FxLayer returns it to the pool).
signal finished

## Proposed: FloatHit: a damage number in the element colour.
const STYLE_HIT := &"hit"

## Proposed: FloatCrit: a crit number (Jersey 37) with a 0.06 s white flash.
const STYLE_CRIT := &"crit"

## Proposed: FloatHeal: "+15", the HP actually restored (G12), in heal.
const STYLE_HEAL := &"heal"

## Proposed: FloatWord: IMMUNE, WARDED, BLOCKED (kept when damage numbers are off).
const STYLE_WORD := &"word"

## Proposed: FloatTag: the small caption under a number or word (RESIST, GUARD -3, -1 GOLD).
const STYLE_TAG := &"tag"

## Proposed: FloatCondition: "Burn ×2" in the condition's colour.
const STYLE_CONDITION := &"condition"

## Proposed: FloatPickup: an item name in its rarity colour, "+3 Gold" in gold.
const STYLE_PICKUP := &"pickup"

## Proposed: FloatPickup in xp: "+80 XP" after a kill.
const STYLE_XP := &"xp"

## Proposed: FloatLevelUp: "Level 4!" rising 24 px above the hero over 1.4 s (4.22).
const STYLE_LEVEL_UP := &"level_up"

## Proposed: FloatAlert: the noticed "!" and lost "?" in warning.
const STYLE_ALERT := &"alert"

## Addition: every style, in UI_DESIGN 8.3's order.
const STYLES: Array[StringName] = [STYLE_HIT, STYLE_CRIT, STYLE_HEAL, STYLE_WORD, STYLE_TAG, STYLE_CONDITION,
	STYLE_PICKUP, STYLE_XP, STYLE_LEVEL_UP, STYLE_ALERT]

## Addition: where a text's vertical centre starts, relative to the cell centre (the upper half of the tile).
const START_DY := -8.0
## Addition: how far a tag's top overlaps the text above it (their 1-px outlines touch, not the glyphs).
const TAG_OVERLAP := 3.0
## Addition: how long an early finish fades (the oldest of more than four texts on one entity).
const EARLY_FADE := 0.1
## Addition (milestone 21 step 1): the pop spring's channel (the crit's sideways shake of milestone 20, and its
## CRIT_SHAKE_PATTERN, are gone: the crit's stronger hop replaces them).
const POP_CHANNEL := &"pop"

## Proposed: The style playing.
var text_style: StringName = STYLE_HIT

## Proposed: The entity the text belongs to (stacking), 0 for none.
var subject_id: int = 0

## Addition: the engine time (UiMotion.now) at which the text appears (after its delay).
var start_time: float = 0.0
## Addition: the lift it was spawned with (stacking).
var lift: float = 0.0
## Addition: the cell centre it was spawned at.
var anchor_pos: Vector2 = Vector2.ZERO
## Addition: for a tag, the number or word it sits under (null otherwise).
var anchor_text: FloatingText = null

var _settings: Dictionary = {}
var _tween: Tween = null
var _base: Vector2 = Vector2.ZERO
var _color: Color = Color.WHITE
var _playing: bool = false
var _ending: bool = false
var _rise_now: float = 0.0
var _rise: float = 0.0
var _rise_time: float = 0.0
var _hold: float = 0.0
var _fade: float = 0.0
# Addition (milestone 20 step 3): the crit's sideways offset (0 since milestone 21) and the outline's own colour.
var _shake_x: float = 0.0
var _outline_base: Color = Color.BLACK
# Milestone 21 step 1: the pop spring's drawn offset (px, negative up).
var _spring_y: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	focus_mode = Control.FOCUS_NONE


## Proposed: Shows [param label_text] in [param style_name] at [param world_pos] raised by [param lift_px] px
## (stacking), after [param delay]. WORD and TAG texts are drawn in capitals (the core sends "Immune", "Resist").
func play(style_name: StringName, label_text: String, world_pos: Vector2, color: Color, visual_timings: VisualTimings,
		delay: float = 0.0, lift_px: float = 0.0) -> void:
	var timings := visual_timings if visual_timings != null else VisualTimings.defaults()
	_prepare(style_name, label_text, color)
	anchor_pos = world_pos
	anchor_text = null
	lift = lift_px
	_base = Vector2(roundf(world_pos.x - size.x / 2.0), roundf(world_pos.y + START_DY - lift_px - size.y / 2.0))
	_set_curve(style_name, timings)
	_start(delay, timings)


## Addition: shows [param label_text] as a FloatTag under [param anchor] (a number or word of the same entity), moving
## with it: same start, same curve (UI_DESIGN 8.3 "Partly resisted", "Warded", "Guard reduction").
func play_under(anchor: FloatingText, label_text: String, color: Color, visual_timings: VisualTimings) -> void:
	var timings := visual_timings if visual_timings != null else VisualTimings.defaults()
	_prepare(STYLE_TAG, label_text, color)
	anchor_pos = anchor.anchor_pos
	anchor_text = anchor
	lift = anchor.lift
	_base = Vector2(roundf(anchor.anchor_pos.x - size.x / 2.0), anchor._base.y + anchor.size.y - TAG_OVERLAP)
	_rise = anchor._rise
	_rise_time = anchor._rise_time
	_hold = anchor._hold
	_fade = anchor._fade
	var elapsed := UiMotion.now() - anchor.start_time
	_start(maxf(0.0, -elapsed), timings)
	# The tag runs on its number's clock (offset_at).
	start_time = anchor.start_time
	if elapsed > 0.0 and _tween != null:
		_tween.custom_step(elapsed)


## Addition: moves a text that just started playing to [param lift_px] px above its spawn height (FxLayer's stacking
## decides the lift once the text's size is known).
func relift(lift_px: float) -> void:
	lift = lift_px
	_base.y = roundf(anchor_pos.y + START_DY - lift_px - size.y / 2.0)
	_apply_rise(_rise_now)


## Addition: how far above its spawn height the text is at engine time [param time] (UiMotion.now()): its lift plus the
## rise of its curve so far (CUBIC out); its lift before it starts.
func offset_at(time: float) -> float:
	var elapsed := time - start_time
	if elapsed <= 0.0 or _rise == 0.0:
		return lift
	if elapsed >= _rise_time:
		return lift + _rise
	return lift + float(Tween.interpolate_value(0.0, _rise, elapsed, maxf(_rise_time, 0.001), Tween.TRANS_CUBIC,
			Tween.EASE_OUT))


## Addition: the height above its spawn height where the text ends its rise.
func final_offset() -> float:
	return lift + _rise


## Addition: whether it is fading out early (the oldest of more than four on one entity).
func is_ending() -> bool:
	return _ending


## Addition: the pixels a style rises over its curve (UI_DESIGN 8.2).
static func rise_of(style_name: StringName, visual_timings: VisualTimings) -> float:
	var t := visual_timings if visual_timings != null else VisualTimings.defaults()
	match style_name:
		STYLE_CRIT:
			return t.crit_rise
		STYLE_LEVEL_UP:
			return t.level_up_rise
		STYLE_ALERT:
			return 0.0
		_:
			return t.number_rise


## Proposed: Fades out now (the oldest of more than four texts on one entity).
func finish_early() -> void:
	if not _playing:
		return
	_kill()
	_ending = true
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 0.0, EARLY_FADE).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_on_done)


## Addition: ends at once without fading (a floor change, FxLayer.clear).
func stop() -> void:
	if not _playing:
		return
	_kill()
	_on_done()


## Addition: whether it is playing (pooled texts are not).
func is_playing() -> bool:
	return _playing


## Addition: the total seconds a style stays on screen after its delay (tests, FxLayer).
static func duration_of(style_name: StringName, visual_timings: VisualTimings) -> float:
	var t := visual_timings if visual_timings != null else VisualTimings.defaults()
	match style_name:
		STYLE_CRIT:
			return t.crit_rise_time + t.crit_hold + t.crit_fade
		STYLE_LEVEL_UP:
			return t.level_up_time
		STYLE_ALERT:
			return t.alert_hold + t.alert_fade
		STYLE_HEAL:
			return t.heal_rise_time + t.number_hold + t.number_fade
		_:
			return t.number_rise_time + t.number_hold + t.number_fade


## Proposed: Whether [param style_name] is a number (hidden when Settings damage_numbers is off; words stay).
static func is_number_style(style_name: StringName) -> bool:
	return style_name == STYLE_HIT or style_name == STYLE_CRIT or style_name == STYLE_HEAL


## Addition: the theme label variation whose font a style uses (UI_DESIGN 8.3).
static func variation_of(style_name: StringName) -> StringName:
	match style_name:
		STYLE_CRIT, STYLE_LEVEL_UP:
			return WorldFonts.TITLE
		STYLE_WORD:
			return WorldFonts.MICRO_BOLD_2X
		STYLE_TAG:
			return WorldFonts.MICRO
		STYLE_PICKUP, STYLE_XP:
			return WorldFonts.BODY
		_:
			return WorldFonts.HEADING


func _prepare(style_name: StringName, label_text: String, color: Color) -> void:
	_kill()
	text_style = style_name
	_color = color
	var settings := _settings_for(style_name)
	settings.font_color = color
	_outline_base = WorldFonts.outline_color(variation_of(style_name))
	settings.outline_color = _outline_base
	label_settings = settings
	text = label_text.to_upper() if style_name == STYLE_WORD or style_name == STYLE_TAG else label_text
	modulate = Color.WHITE
	reset_size()
	size = get_minimum_size()


func _set_curve(style_name: StringName, t: VisualTimings) -> void:
	match style_name:
		STYLE_CRIT:
			_rise = t.crit_rise
			_rise_time = t.crit_rise_time
			_hold = t.crit_hold
			_fade = t.crit_fade
		STYLE_LEVEL_UP:
			_rise = t.level_up_rise
			_fade = t.number_fade
			_rise_time = t.level_up_time * 0.6
			_hold = maxf(0.0, t.level_up_time - _rise_time - _fade)
		STYLE_ALERT:
			_rise = 0.0
			_rise_time = 0.0
			_hold = t.alert_hold
			_fade = t.alert_fade
		STYLE_HEAL:
			# UI_DESIGN 32.4: heals rise slower.
			_rise = t.number_rise
			_rise_time = t.heal_rise_time
			_hold = t.number_hold
			_fade = t.number_fade
		_:
			_rise = t.number_rise
			_rise_time = t.number_rise_time
			_hold = t.number_hold
			_fade = t.number_fade


## Addition (UI_DESIGN 32.4): whether a style pops on its first frame (hit and crit numbers).
static func pops(style_name: StringName) -> bool:
	return style_name == STYLE_HIT or style_name == STYLE_CRIT


## Addition (tests): how many pixels the text is drawn above its curve now. **Changed** (milestone 21 step 1): the pop
## spring's hop (0 2 2 1 0 for a hit, 0 3 3 2 1 0 −1 −1 0 for a crit, frame by frame at 60 fps), no longer a single
## frame's 2 px.
func pop_offset() -> float:
	return -_spring_y


## Addition (milestone 21 step 1; tests): the pop spring, or null before the first pop.
func pop_spring() -> UiSpring:
	return UiSpring.find(self, POP_CHANNEL)


## Addition (tests): the crit's sideways offset now (always 0 since milestone 21 step 1: the crit hops instead).
func shake_offset() -> float:
	return _shake_x


func _start(delay: float, t: VisualTimings) -> void:
	_playing = true
	_ending = false
	start_time = UiMotion.now() + maxf(0.0, delay)
	_shake_x = 0.0
	# Milestone 21 step 1: a pooled text starts with its pop spring at rest.
	var spring := UiSpring.find(self, POP_CHANNEL)
	if spring != null:
		spring.settle()
	_apply_rise(0.0)
	var crit := text_style == STYLE_CRIT
	var flashes := crit and not EntityView.reduce_flashing
	if crit:
		_apply_flash(1.0 if flashes else 0.0)
		_apply_outline_flash(1.0 if flashes else 0.0)
	visible = delay <= 0.0
	if not is_inside_tree():
		_on_done.call_deferred()
		return
	if delay <= 0.0:
		_pop_now()
	_tween = create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)
		_tween.tween_callback(_show_popped)
	_tween.tween_method(_apply_rise, 0.0, _rise, maxf(_rise_time, 0.001)).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
	if crit and flashes:
		_tween.parallel().tween_method(_apply_flash, 1.0, 0.0, t.crit_text_flash).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
		_tween.parallel().tween_method(_apply_outline_flash, 1.0, 0.0, maxf(t.crit_shake_time, 0.001)) \
				.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	if _hold > 0.0:
		_tween.tween_interval(_hold)
	_tween.tween_property(self, ^"modulate:a", 0.0, maxf(_fade, 0.001)).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_on_done)


func _apply_rise(value: float) -> void:
	_rise_now = value
	# Milestone 21 step 1: a tag hops with the number it sits under.
	var hop := _spring_y
	if anchor_text != null and is_instance_valid(anchor_text) and anchor_text.is_playing():
		hop += anchor_text._spring_y
	position = Vector2(_base.x + _shake_x, roundf(_base.y - value) + hop)


# A delayed text appears: it pops in the frame it shows.
func _show_popped() -> void:
	show()
	_pop_now()
	_apply_rise(_rise_now)


# Milestone 21 step 1 (UI_DESIGN 33.2): a hit's or a crit's number hops (HOP kick, a crit's stronger), on the replay's
# clock; words, tags and heals do not.
func _pop_now() -> void:
	if not pops(text_style):
		return
	var impulse := UiSpring.HOP_KICK_STRONG if text_style == STYLE_CRIT else UiSpring.HOP_KICK
	UiSpring.of(self, POP_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_WORLD, _on_pop).kick(Vector2(0.0, -impulse))


func _on_pop(offset: Vector2) -> void:
	_spring_y = offset.y
	if _playing:
		_apply_rise(_rise_now)


func _apply_flash(value: float) -> void:
	if label_settings != null:
		label_settings.font_color = _color.lerp(Color.WHITE, value)


# The crit's outline, from light (1) to its own colour (0).
func _apply_outline_flash(value: float) -> void:
	if label_settings != null:
		label_settings.outline_color = _outline_base.lerp(UiPalette.TEXT, value)


func _settings_for(style_name: StringName) -> LabelSettings:
	if _settings.has(style_name):
		return _settings[style_name]
	var variation := variation_of(style_name)
	var settings := LabelSettings.new()
	settings.font = WorldFonts.font(variation)
	settings.font_size = WorldFonts.font_size(variation)
	settings.outline_size = WorldFonts.outline_size(variation)
	settings.outline_color = WorldFonts.outline_color(variation)
	settings.line_spacing = 0.0
	_settings[style_name] = settings
	return settings


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _on_done() -> void:
	if not _playing:
		return
	_playing = false
	_ending = false
	visible = false
	_tween = null
	var spring := UiSpring.find(self, POP_CHANNEL)
	if spring != null:
		spring.settle()
	finished.emit()
