class_name Endings
extends Control
## The hunt's ending sequences (GDD §2 S10-S11, §3 "End sequences", §16.10, §15.9 screens 19-20; phase C5): Victory
## (the boss falls), YOU DIED and THE WORLD IS CORRUPTED, played over the map area once the ending round's last beats
## have played, then [signal finished] (the world scene then runs the Hunter's Curtain to the Run Summary). An abandoned
## hunt has no sequence: a 0.4-s fade. Scene: scenes/ui/endings/endings.tscn; the world scene instantiates it on its
## curtain layer (25) and calls [method play_ending] on run_ended (the seam with phase C3).
##
## Victory (≈ 3 s, skippable from 0.6 s): the finale's trauma, the corruption wash (through the world view when it
## offers [code]wash_corruption(seconds)[/code]), the boss's `victory_banner` dropping 6 px over its subtitle with
## `fanfare_bout`, the VICTORY stamp landing (2-px drop, `ui_stamp`) and "{N} turns to spare" counting up.
## YOU DIED (≈ 2.5 s, skippable from 0.4 s): the trauma, the map area darkening to 50 % over 0.8 s with `jingle_death`,
## then "YOU DIED" (Doto 900 at display size, danger) and the cause line fading in over 0.3 s.
## CORRUPTED (≈ 4 s, skippable from 0.6 s): `toll` three times 0.6 s apart, the map area tinting to 100 % of the boss's
## colour over 1.5 s (a multiply in the boss's colour, QUAD in), the boss's 128-px portrait rising 24 px as it fades in
## at 1.6 s, then §3's three lines 0.2 s apart: "THE WORLD IS CORRUPTED" (display, the boss's colour), the boss's
## `loss_line` and DH's "Too late! The world is already lost." (danger).
##
## [param context] is the world scene's context object (WorldContext): the sequence reads its [code]world[/code] (the
## camera's trauma, the wash) and its [code]map_area_rect()[/code], duck-typed so the context's class may change; without
## one it plays over the whole canvas. Before its skip time a key or click is swallowed (the hunt is over); after it,
## one finishes the sequence at once. Colours come from the theme's variations, UiPalette tokens and the BossDef.

## The sequence ended (played out or skipped).
signal finished

## Victory's beats (s).
const VICTORY_TRAUMA := 0.9
const VICTORY_BANNER_AT := 0.45
const VICTORY_STAMP_AT := 0.5
const VICTORY_COUNT_AT := 0.8
const VICTORY_END := 3.0
const VICTORY_SKIP := 0.6
const WASH_SECONDS := 1.2
## Gate D (GDD §16.10 0.30): the victory's ambience swell (dB) and its length (s).
const VICTORY_SWELL_DB := 6.0
const VICTORY_SWELL_SECONDS := 3.0
const BANNER_DROP := 6.0
const STAMP_DROP := 2.0
## YOU DIED's beats (s) and darkness.
const DIED_DARKEN_AT := 0.3
const DIED_DARKEN := 0.8
const DIED_ALPHA := 0.5
const DIED_TEXT_AT := 0.8
const DIED_FADE := 0.3
const DIED_END := 2.5
const DIED_SKIP := 0.4
## CORRUPTED's beats (s).
const CORRUPT_TINT_AT := 0.1
const CORRUPT_TINT := 1.5
const CORRUPT_TOLL_GAP := 0.6
const CORRUPT_PORTRAIT_AT := 1.6
const CORRUPT_PORTRAIT_FADE := 0.8
const CORRUPT_PORTRAIT_RISE := 24.0
const CORRUPT_LINES_AT := 2.0
const CORRUPT_LINE_GAP := 0.2
const CORRUPT_LINE_FADE := 0.3
const CORRUPT_END := 4.0
const CORRUPT_SKIP := 0.6
const CORRUPT_TRAUMA := 0.4
## How dark the world goes under the corruption tint.
const CORRUPT_DARKEN := 0.45
## ABANDONED's fade (s).
const ABANDON_FADE := 0.4
## The portrait's side (content art at 128 canvas px).
const PORTRAIT := 128

## The result being played (null when idle).
var result: RunResult = null

var _context: Object = null
var _playing: bool = false
var _clock: float = 0.0
var _end_at: float = 0.0
var _skip_at: float = 0.0
var _beats: Array[Dictionary] = []
var _area: Control
var _shade: ColorRect
var _tint: ColorRect
var _banner: PanelContainer
var _stack: VBoxContainer
var _portrait: TextureRect
var _title: MenuHeadline
var _subtitle: Label
var _closing: Label
var _stamp_row: HBoxContainer
var _stamp_panel: PanelContainer
var _stamp: MenuHeadline
var _spare: Label
var _spare_target: int = 0
# The colour fades running now ({tween, rect, to}): a finish lands them at their end.
var _fades: Array[Dictionary] = []


func _init() -> void:
	name = "Endings"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_area = Control.new()
	_area.name = "Area"
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.clip_contents = true
	add_child(_area)
	_tint = ColorRect.new()
	_tint.name = "Tint"
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_tint.material = multiply
	_area.add_child(_tint)
	_shade = ColorRect.new()
	_shade.name = "Shade"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(_shade)
	_stack = VBoxContainer.new()
	_stack.name = "Lines"
	_stack.theme_type_variation = &"GapColumn"
	_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Victory's fanfare banner (BannerPanel) behind the lines; the other endings show the lines bare over their shade.
	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.theme_type_variation = &"BannerPanel"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.lock_scale(_banner)
	_area.add_child(_banner)
	_banner.add_child(_stack)
	_portrait = TextureRect.new()
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(_portrait)
	_title = MenuHeadline.new()
	_title.font_variation = &"DisplayLabel"
	_title.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stack.add_child(_title)
	_subtitle = _label(&"BodyLabel")
	_stack.add_child(_subtitle)
	_closing = _label(&"DangerLabel")
	_closing.uppercase = true
	_stack.add_child(_closing)
	_stamp_row = HBoxContainer.new()
	_stamp_row.theme_type_variation = &"GapRow"
	_stamp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stamp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(_stamp_row)
	_stamp_panel = PanelContainer.new()
	_stamp_panel.theme_type_variation = &"CardPanel"
	_stamp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp_row.add_child(_stamp_panel)
	_stamp = MenuHeadline.new()
	_stamp.font_variation = &"TitleLabel"
	_stamp_panel.add_child(_stamp)
	_spare = _label(&"SuccessLabel")
	_spare.autowrap_mode = TextServer.AUTOWRAP_OFF
	_spare.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stamp_row.add_child(_spare)
	resized.connect(_place)


## Plays the ending of [param ended] over the map area of [param context] (see the class description). Awaitable
## through [signal finished]; a second call while one plays is ignored.
func play_ending(ended: RunResult, context: Object = null) -> void:
	if _playing:
		return
	result = ended
	_context = context
	_clock = 0.0
	_beats.clear()
	_fades.clear()
	visible = true
	_reset_parts()
	_place()
	var end := ended.end if ended != null else Enums.RunEnd.ABANDONED
	match end:
		Enums.RunEnd.BOSS_SLAIN:
			_plan_victory()
		Enums.RunEnd.DIED:
			_plan_death()
		Enums.RunEnd.CORRUPTED:
			_plan_corruption()
		_:
			_plan_abandon()
	_playing = true
	if UiMotion.motion_off() and end == Enums.RunEnd.ABANDONED:
		finish()


## Whether a sequence plays now.
func is_playing() -> bool:
	return _playing


## Seconds since the sequence began.
func elapsed() -> float:
	return _clock


## When a key or click may end the sequence (s after it began).
func skip_time() -> float:
	return _skip_at


## How long the sequence runs when nothing skips it (s).
func length() -> float:
	return _end_at


## The lines shown now, top to bottom (tests).
func shown_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for item: Control in [_title, _subtitle, _closing, _stamp, _spare]:
		if not item.visible or item.modulate.a <= 0.01 or not _stack.visible:
			continue
		var text := (item as MenuHeadline).shown_text() if item is MenuHeadline else (item as Label).text
		if not text.is_empty():
			out.append(text)
	return out


## The map-area shade's alpha now (YOU DIED's darkness; the abandon's fade).
func shade_alpha() -> float:
	return _shade.color.a


## The tint's colour now (CORRUPTED: white turning into the boss's colour).
func tint_color() -> Color:
	return _tint.color


## Ends the sequence at once: every line in place, the shade and tint at their end, [signal finished] emitted.
func finish() -> void:
	if not _playing:
		return
	for beat: Dictionary in _beats:
		if not bool(beat["done"]):
			beat["done"] = true
			(beat["run"] as Callable).call(true)
	_land_motion()
	_clock = maxf(_clock, _end_at)
	_playing = false
	finished.emit()


# Every motion still running lands at its end: the colour fades, the lines' fades, the portrait's rise, the count.
func _land_motion() -> void:
	for fade: Dictionary in _fades:
		var tween := fade["tween"] as Tween
		if tween != null and tween.is_valid():
			tween.kill()
		var rect := fade["rect"] as ColorRect
		if is_instance_valid(rect):
			rect.color = fade["to"] as Color
	_fades.clear()
	for item: Control in [_title, _subtitle, _closing, _portrait, _stamp_panel]:
		if item.visible:
			UiMotion.finish(item)
			UiMotion.stop_fade(item)
			item.modulate.a = 1.0
	if _spare.visible:
		UiMotion.stop_count(_spare)
		_spare.text = "%s turns to spare" % MenuText.thousands(_spare_target)


func _process(delta: float) -> void:
	if not _playing:
		return
	_clock += delta
	for beat: Dictionary in _beats:
		if bool(beat["done"]) or _clock < float(beat["at"]):
			continue
		beat["done"] = true
		(beat["run"] as Callable).call(false)
	if _clock >= _end_at:
		finish()


func _input(event: InputEvent) -> void:
	if not _playing:
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()
	if _clock >= _skip_at:
		finish()


# --- The plans ------------------------------------------------------------------------------------------------------


func _plan_victory() -> void:
	_end_at = VICTORY_END
	_skip_at = VICTORY_SKIP
	_beat(0.0, _victory_blow)
	_beat(0.3, _victory_wash)
	_beat(VICTORY_BANNER_AT, _victory_banner)
	_beat(VICTORY_STAMP_AT, _victory_stamp)
	_beat(VICTORY_COUNT_AT, _victory_count)


func _plan_death() -> void:
	_end_at = DIED_END
	_skip_at = DIED_SKIP
	_beat(0.0, _death_blow)
	_beat(DIED_DARKEN_AT, _death_darken)
	_beat(DIED_TEXT_AT, _death_text)


func _plan_corruption() -> void:
	_end_at = CORRUPT_END
	_skip_at = CORRUPT_SKIP
	for i: int in 3:
		_beat(i * CORRUPT_TOLL_GAP, _corruption_toll)
	_beat(CORRUPT_TINT_AT, _corruption_tint)
	_beat(CORRUPT_PORTRAIT_AT, _corruption_portrait)
	var lines: Array[Control] = [_title, _subtitle, _closing]
	for i: int in lines.size():
		_beat(CORRUPT_LINES_AT + i * CORRUPT_LINE_GAP, _corruption_line.bind(lines[i]))


func _plan_abandon() -> void:
	_end_at = ABANDON_FADE
	_skip_at = 0.0
	_beat(0.0, _abandon_fade)


# --- The beats (each takes [param skip]: true when the sequence is skipped and the beat lands at once) ------------


# Gate D (D2's request): the boss's death cue is the replay's, at its death beat (GDD §16.10 t 0); the sequence only
# shakes.
func _victory_blow(_skip: bool) -> void:
	_trauma(VICTORY_TRAUMA)


# GDD §16.10 0.30: the corruption tint washes away; gate D: the ambience swells +6 dB for 3 s (the world scene keeps it
# playing for a victory).
func _victory_wash(skip: bool) -> void:
	if not skip:
		Audio.swell_ambience(VICTORY_SWELL_DB, VICTORY_SWELL_SECONDS)
	var world := _world()
	if world != null and world.has_method(&"wash_corruption"):
		world.call(&"wash_corruption", 0.0 if skip else WASH_SECONDS)


func _victory_banner(skip: bool) -> void:
	var boss := _boss()
	_title.visible = true
	var banner := boss.victory_banner if boss != null and not boss.victory_banner.is_empty() else result.headline
	_title.set_text(banner, &"HuntLabel")
	_title.self_modulate = boss.color if boss != null else UiPalette.hunt()
	_subtitle.text = boss.victory_line if boss != null else result.subline
	_subtitle.visible = not _subtitle.text.is_empty()
	_place()
	if not skip:
		UiMotion.spring_in(_title, Vector2(0.0, -BANNER_DROP), UiSpring.Preset.BOUNCE)
		MenuMotion.cue(&"fanfare_bout")


func _victory_stamp(skip: bool) -> void:
	_stamp_row.visible = true
	_stamp.set_text("VICTORY", &"SuccessLabel")
	_spare_target = result.turns_to_spare if result != null else 0
	_spare.text = "%s turns to spare" % MenuText.thousands(_spare_target)
	_spare.visible = _spare_target > 0
	_place()
	if not skip:
		UiMotion.spring_in(_stamp_panel, Vector2(0.0, -STAMP_DROP), UiSpring.Preset.SNAP)
		MenuMotion.cue(&"ui_stamp")


func _victory_count(skip: bool) -> void:
	if not _spare.visible:
		return
	if not skip and _spare.is_inside_tree():
		UiMotion.count_up(_spare, 0, _spare_target, 0.5, "%d turns to spare")
		return
	UiMotion.stop_count(_spare)
	_spare.text = "%s turns to spare" % MenuText.thousands(_spare_target)


func _death_blow(_skip: bool) -> void:
	_trauma(VICTORY_TRAUMA)


func _death_darken(skip: bool) -> void:
	_fade_rect(_shade, Color(UiPalette.STAGE, DIED_ALPHA), 0.0 if skip else DIED_DARKEN, Tween.TRANS_LINEAR)
	if not skip:
		MenuMotion.cue(&"jingle_death")


func _death_text(skip: bool) -> void:
	_title.visible = true
	var headline := result.headline if result != null and not result.headline.is_empty() else "YOU DIED"
	_title.set_text(headline, &"DangerLabel")
	var cause := result.subline if result != null else ""
	if cause.is_empty() and result != null:
		cause = result.cause_of_death
	_subtitle.text = cause
	_subtitle.visible = not cause.is_empty()
	_place()
	_fade_in(_title, 0.0 if skip else DIED_FADE)
	if _subtitle.visible:
		_fade_in(_subtitle, 0.0 if skip else DIED_FADE)


func _corruption_toll(skip: bool) -> void:
	if not skip:
		MenuMotion.cue(&"toll")


func _corruption_tint(skip: bool) -> void:
	_trauma(CORRUPT_TRAUMA)
	_fade_rect(_tint, _hunt_colour(), 0.0 if skip else CORRUPT_TINT, Tween.TRANS_QUAD, Tween.EASE_IN)
	# The world darkens under the tint, so the portrait and the lines rise over it (GDD §2 S11b).
	_fade_rect(_shade, Color(UiPalette.STAGE, CORRUPT_DARKEN), 0.0 if skip else CORRUPT_TINT, Tween.TRANS_QUAD,
			Tween.EASE_IN)


func _corruption_portrait(skip: bool) -> void:
	var boss := _boss()
	_portrait.visible = boss != null
	if boss != null:
		_portrait.texture = boss.portrait if boss.portrait != null else boss.sprite
	_place()
	if skip or boss == null:
		UiMotion.finish(_portrait)
		_portrait.modulate.a = 1.0
		return
	UiMotion.slide_in(_portrait, Vector2(0.0, CORRUPT_PORTRAIT_RISE), CORRUPT_PORTRAIT_FADE, 0.0, true)


func _corruption_line(skip: bool, item: Control) -> void:
	_fill_corruption_lines(_hunt_colour())
	_place()
	if item.visible:
		_fade_in(item, 0.0 if skip else CORRUPT_LINE_FADE)


func _abandon_fade(skip: bool) -> void:
	_fade_rect(_shade, Color(UiPalette.STAGE, 1.0), 0.0 if skip else ABANDON_FADE, Tween.TRANS_LINEAR)


func _hunt_colour() -> Color:
	var boss := _boss()
	return boss.color if boss != null else UiPalette.hunt()


func _fill_corruption_lines(colour: Color) -> void:
	var boss := _boss()
	_title.visible = true
	_title.set_text(result.headline if result != null and not result.headline.is_empty()
			else CorruptionClock.CORRUPTED_TITLE, &"HuntLabel")
	_title.self_modulate = colour
	var loss := result.subline if result != null else ""
	if loss.is_empty() and boss != null:
		loss = boss.loss_line
	_subtitle.text = loss
	_subtitle.visible = not loss.is_empty()
	var closing := result.closing_line if result != null else ""
	_closing.text = closing if not closing.is_empty() else CorruptionClock.TOO_LATE_LINE
	_closing.visible = true


# --- Helpers ---------------------------------------------------------------------------------------------------------


func _beat(at: float, run: Callable) -> void:
	_beats.append({"at": at, "run": run, "done": false})


func _reset_parts() -> void:
	_shade.color = Color(UiPalette.STAGE, 0.0)
	_tint.color = Color.WHITE
	for item: Control in [_portrait, _title, _subtitle, _closing, _stamp_row, _spare]:
		item.visible = false
		item.modulate.a = 1.0
	for item: Control in [_title, _subtitle, _closing]:
		item.modulate.a = 0.0 if result != null and result.end != Enums.RunEnd.BOSS_SLAIN else 1.0
	_stamp_panel.modulate.a = 1.0


func _fade_rect(rect: ColorRect, to: Color, seconds: float, trans: Tween.TransitionType,
		ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	if seconds <= 0.0:
		rect.color = to
		return
	var tween := rect.create_tween()
	tween.tween_property(rect, ^"color", to, seconds).set_trans(trans).set_ease(ease_type)
	_fades.append({"tween": tween, "rect": rect, "to": to})


func _fade_in(item: Control, seconds: float) -> void:
	item.visible = true
	if seconds <= 0.0:
		UiMotion.stop_fade(item)
		item.modulate.a = 1.0
		return
	UiMotion.fade_in(item, seconds)


func _trauma(amount: float) -> void:
	var world := _world()
	if world != null and world.camera() != null:
		world.camera().add_trauma(amount, Vector2.ZERO)


func _world() -> WorldView:
	if _context == null or not is_instance_valid(_context):
		return null
	return _context.get(&"world") as WorldView


func _boss() -> BossDef:
	if result == null or result.boss_id == &"":
		return null
	return DB.hunt_boss(result.boss_id)


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# The map area (the context's, else the canvas) holds the shade, the tint and the centred lines.
func _place() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if _context != null and is_instance_valid(_context) and _context.has_method(&"map_area_rect"):
		var rect: Variant = _context.call(&"map_area_rect")
		if rect is Rect2 and (rect as Rect2).has_area():
			area = rect as Rect2
	_area.position = area.position.floor()
	_area.size = area.size.floor()
	_shade.position = Vector2.ZERO
	_shade.size = _area.size
	_tint.position = Vector2.ZERO
	_tint.size = _area.size
	var width := minf(_area.size.x - 32.0, 560.0)
	for item: Label in [_subtitle, _closing]:
		item.custom_minimum_size = Vector2(width, 0.0)
	var box := _banner.get_combined_minimum_size()
	_banner.size = Vector2(maxf(box.x, width + 32.0), box.y)
	_banner.position = ((_area.size - _banner.size) / 2.0).floor()
	var victory := result != null and result.end == Enums.RunEnd.BOSS_SLAIN
	_banner.self_modulate = Color(1.0, 1.0, 1.0, 1.0 if victory else 0.0)
