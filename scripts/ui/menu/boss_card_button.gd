class_name BossCardButton
extends Button
## One card of Boss Selection (GDD §2 S3 "Boss card fields", §16.2 S9 and S17, §16.12; phase C5): a toggle button whose
## pressed state is the selection (BossCard<Boss>: the selection frame in the boss's colour; BossCardRandom in the
## accent). It shows the hunt-style tag, the portrait (128 px; the Random card's back), the name and epithet, the gate
## chip, the clock ("1,200 TURNS · 6 STAGES" over a 6-tick bar in the boss's colour; Expert's 2,400 and an EXPERT
## ribbon when the mode is on) and the lore line. A boss this build cannot hunt wears a LOCKED chip; it can still be
## focused and selected to read its details.
##
## Motion (S9): hover or focus springs the card to 1.2 with a tilt kick toward the pointer's side, a press dips it
## ≈ 5 %, a selected card bobs its portrait 2 px on a 1.6-s sine under a pulsing focus frame. The drawing moves, never
## the card. Every colour comes from the theme's variations and the BossDef's own colour (tinted chips and bar).

## Emitted on a double click (choose and go on).
signal activated

## The Random card's id (RunSelection.RANDOM_BOSS).
const RANDOM := &"random"
## The portrait's side (content art at 128 canvas px).
const PORTRAIT := 128
## The clock bar's ticks and height.
const TICKS := 6
const BAR_HEIGHT := 3
## The selected frame's pulse period (s).
const PULSE_PERIOD := 1.2
## The Random card's "?" sigil cycles through the four boss colours, one a second (GDD §2 S3).
const RANDOM_CYCLE := 1.0
const RANDOM_KEYS: Array[StringName] = [&"morvath", &"glacius", &"pyraxis", &"gleaming"]

## The card's data (null for the Random card).
var card: BossCardDef = null
## The boss id this card picks (RANDOM for the Random card).
var boss_id: StringName = RANDOM

var _tag: Label
var _locked: Label
var _ribbon: Label
var _portrait: TextureRect
var _name: Label
var _title: Label
var _gate: Label
var _timer: Label
var _bar: Control
var _lore: Label
var _expert: bool = false
var _compact: bool = false
var _clock: float = 0.0
var _place_queued: bool = false


func _init(card_def: BossCardDef = null) -> void:
	card = card_def
	boss_id = card_def.boss.id if card_def != null and card_def.boss != null else RANDOM
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	clip_text = true
	theme_type_variation = _variation()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build()
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_on_focus.bind(true))
	focus_exited.connect(_on_focus.bind(false))
	button_down.connect(func() -> void: MenuMotion.press(self))
	resized.connect(_place)
	# A wrapped chip learns its height a frame after its width changes: the card is laid out again then.
	_gate.minimum_size_changed.connect(_queue_place)


## Whether this is the Random card.
func is_random() -> bool:
	return card == null


## Whether the boss can be hunted in this build (Random: always).
func is_locked() -> bool:
	return card != null and card.is_locked()


## The boss's colour (the accent for Random).
func boss_color() -> Color:
	if card != null and card.boss != null:
		return card.boss.color
	return UiPalette.ACCENT


## Shows the Expert mode (the 2,400-turn clock and an EXPERT ribbon) or Standard.
func set_expert(on: bool) -> void:
	_expert = on
	_refresh_texts()


## Hides the lore line on a compact canvas (the detail panel still shows it).
func set_compact(on: bool) -> void:
	_compact = on
	_lore.visible = not on
	_place()


## The card's text lines as shown (tests): tag, name, epithet, gate chip, timer, lore.
func shown_lines() -> PackedStringArray:
	return PackedStringArray([_tag.text, _name.text, _title.text, _gate.text, _timer.text, _lore.text])


## The clock's text ("1,200 TURNS · 6 STAGES").
func timer_text() -> String:
	return _timer.text


## Whether the EXPERT ribbon shows.
func shows_expert() -> bool:
	return _ribbon.visible


func _process(delta: float) -> void:
	_clock += delta
	if button_pressed:
		UiMotion.set_visual_offset(_portrait, Vector2(0.0, MenuMotion.selected_bob(_clock)))
	elif UiMotion.visual_offset(_portrait) != Vector2.ZERO:
		UiMotion.set_visual_offset(_portrait, Vector2.ZERO)
	if is_random() or button_pressed:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.double_click:
		activated.emit()
		accept_event()


func _draw() -> void:
	# The clock's 6-tick bar in the boss's colour (§2 S3), under the timer line.
	var bar := _bar.get_rect()
	if _bar.visible and bar.size.x > 0.0:
		var colour := boss_color()
		var gap := 2.0
		var tick := floorf((bar.size.x - gap * (TICKS - 1)) / TICKS)
		for i: int in TICKS:
			draw_rect(Rect2(bar.position.x + i * (tick + gap), bar.position.y, tick, BAR_HEIGHT), colour)
	# The Random card's sigil frame cycles the four boss colours; a selected card's frame pulses.
	if is_random():
		var index := int(floorf(_clock / RANDOM_CYCLE)) % RANDOM_KEYS.size()
		var frame := _portrait.get_rect().grow(2.0)
		draw_rect(frame, UiPalette.boss(RANDOM_KEYS[index]), false, 2.0)
	if button_pressed and not UiMotion.reduce_flashing():
		var pulse := UiMotion.pulse(_clock, PULSE_PERIOD, 0.25)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2.0, 2.0)), Color(UiPalette.ACCENT, pulse), false, 1.0)
	# BE phase D4: the chips on the card's top edge (the tag, LOCKED) sit on an opaque backing, so the selected card's
	# bright frame and its pulse no longer run through their tinted, see-through fill (the tag read as clipped).
	for chip: Label in [_tag, _locked]:
		if chip != null and chip.visible:
			draw_rect(chip.get_rect(), UiPalette.STAGE)


func _build() -> void:
	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	if card != null and card.boss != null:
		_portrait.texture = card.boss.portrait if card.boss.portrait != null else card.boss.sprite
	else:
		_portrait.texture = RandomReveal.CARD_BACK
	add_child(_portrait)
	_tag = _label(&"ChipHunt")
	_tag.text = card.style_tag() if card != null else "RANDOM"
	_tag.self_modulate = boss_color()
	_locked = _label(&"LockedChip")
	_locked.text = "LOCKED"
	_locked.visible = is_locked()
	_ribbon = _label(&"ChipWarn")
	_ribbon.text = "EXPERT"
	_ribbon.visible = false
	_name = _label(&"HeadingLabel")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.text = card.boss.display_name if card != null and card.boss != null else "Random"
	_title = _label(&"MicroDimLabel")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.uppercase = true
	if card != null and card.boss != null:
		_title.text = card.boss.title.to_upper() if not card.boss.title.is_empty() \
				else card.boss.exclusive_region_name.to_upper()
	else:
		_title.text = "LET FATE PICK YOUR QUARRY"
	_gate = _label(&"ChipHunt")
	_gate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gate.self_modulate = boss_color()
	_gate.text = card.boss.gate_chip.to_upper() if card != null and card.boss != null \
			else "HUNTER'S GAMBLE +10 % XP AND GOLD"
	_timer = _label(&"MicroDimLabel")
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_lore = _label(&"BodyLabel")
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.text = card.boss.lore_line if card != null and card.boss != null \
			else "The boss is drawn when the hunt begins and revealed by a card flip."
	_refresh_texts()


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _refresh_texts() -> void:
	var turns := 1200
	var stages := 6
	if card != null and card.boss != null:
		turns = card.boss.max_turns_for(Enums.Mode.EXPERT if _expert else Enums.Mode.STANDARD)
		stages = card.boss.stages
	elif _expert:
		turns = 2400
	_timer.text = "%s TURNS · %d STAGES" % [MenuText.thousands(turns), stages]
	_ribbon.visible = _expert
	_place()


func _queue_place() -> void:
	if _place_queued:
		return
	_place_queued = true
	_place_later.call_deferred()


func _place_later() -> void:
	_place_queued = false
	if is_inside_tree():
		_place()


# Lays the card out top to bottom (whole pixels; the card's own size comes from the screen).
func _place() -> void:
	var inner := size.x - 12.0
	var y := 10.0
	_portrait.position = Vector2(floorf((size.x - PORTRAIT) / 2.0), y)
	_portrait.size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.pivot_offset = _portrait.size / 2.0
	y += PORTRAIT + 2.0
	var tag := _tag.get_combined_minimum_size()
	_tag.position = Vector2(8.0, -floorf(tag.y / 2.0))
	_tag.size = tag
	var locked := _locked.get_combined_minimum_size()
	_locked.position = Vector2(size.x - locked.x - 8.0, -floorf(locked.y / 2.0))
	_locked.size = locked
	var ribbon := _ribbon.get_combined_minimum_size()
	_ribbon.position = Vector2(size.x - ribbon.x - 8.0, _portrait.position.y + PORTRAIT - ribbon.y)
	_ribbon.size = ribbon
	y = _stack(_name, y, inner)
	y = _stack(_title, y, inner)
	y += 4.0
	# The chip keeps one line when it fits the card, else wraps at the card's inner width.
	var gate_width := minf(_text_width(_gate), inner - 8.0)
	_gate.custom_minimum_size = Vector2(gate_width, 0.0)
	_gate.size = Vector2(gate_width, 0.0)
	var gate := Vector2(gate_width, _gate.get_combined_minimum_size().y)
	_gate.position = Vector2(floorf((size.x - gate.x) / 2.0), y)
	_gate.size = gate
	y += gate.y + 4.0
	y = _stack(_timer, y, inner)
	_bar.position = Vector2(12.0, y + 1.0)
	_bar.size = Vector2(size.x - 24.0, BAR_HEIGHT)
	y += BAR_HEIGHT + 5.0
	if _lore.visible:
		_lore.position = Vector2(6.0, y)
		_lore.size = Vector2(inner, 0.0)
		_lore.custom_minimum_size = Vector2(inner, 0.0)
	queue_redraw()


# The width [param label] needs for its text on one line (its font and its style's margins).
func _text_width(label: Label) -> float:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	if font == null:
		return label.get_combined_minimum_size().x
	var shown := label.text.to_upper() if label.uppercase else label.text
	var box := label.get_theme_stylebox(&"normal")
	var margins := box.get_minimum_size().x if box != null else 0.0
	return ceilf(font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + margins) + 2.0


func _stack(label: Label, y: float, width: float) -> float:
	var height := label.get_combined_minimum_size().y
	label.position = Vector2(6.0, y)
	label.size = Vector2(width, height)
	return y + height


func _variation() -> StringName:
	if card == null or card.boss == null:
		return &"BossCardRandom"
	match String(card.boss.id):
		"boss.morvath":
			return &"BossCardMorvath"
		"boss.glacius":
			return &"BossCardGlacius"
		"boss.pyraxis":
			return &"BossCardPyraxis"
		"boss.gleaming_one":
			return &"BossCardGleaming"
	return &"BossCard"


func _on_hover(on: bool) -> void:
	var side := signf(get_local_mouse_position().x - size.x / 2.0) if on else 0.0
	MenuMotion.hover(self, on or has_focus() or button_pressed, _grown(on), side)
	z_index = 1 if on or button_pressed or has_focus() else 0
	if on:
		Audio.play(&"ui_hover")


func _on_focus(on: bool) -> void:
	MenuMotion.hover(self, on or button_pressed or is_hovered(), _grown(on), MenuMotion.random_side() if on else 0.0)
	z_index = 1 if on or button_pressed or is_hovered() else 0


# Hover and focus grow the card to 1.2; a selected card left alone stays lifted at 1.1 (so it never covers the detail
# panel under it).
func _grown(active: bool) -> float:
	return UiSpring.CARD_HOVER if active else UiSpring.BUTTON_HOVER


## Re-applies the lift after a selection change (the screen calls it).
func refresh_lift() -> void:
	var active := is_hovered() or has_focus()
	MenuMotion.hover(self, active or button_pressed, _grown(active))
	z_index = 1 if active or button_pressed else 0
