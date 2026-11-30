class_name RandomReveal
extends Control
## The Random reveal (GDD §2 S5 beat 2, §3 "Random boss", §16.11 "Random reveal"; phase C5): a face-down card whose "?"
## sigil cycles through §12.1's four boss colours (0.25 s each), which flips to the drawn boss (its portrait, its name
## and the Hunter's Gamble chip): scale x 1 → 0 in 0.15 s (QUAD in), the face swap, 0 → 1 in 0.15 s (QUAD out) with an
## 8-px bounce, `card_flip` and the boss's roar; the Gamble chip stamps in at 0.9 s; about 1.5 s in all. The first key or
## click only skips the reveal (it finishes at once and [signal finished] fires).
##
## App shows it in the held Hunter's Curtain of a Random hunt, once the island is built and the boss is known (the
## menu side of S5, before the curtain lifts onto C3's arrival). It reads the BossDef and changes nothing.

## The reveal ended (played out or skipped).
signal finished

## The card back (GDD §17.5 batch 1: 96 × 128, drawn at 1:1 canvas px).
const CARD_BACK := preload("res://assets/ui/random_card_back.png")
## The colours the sigil cycles through, in §12.1's order, and how long each holds (s).
const CYCLE: Array[StringName] = [&"morvath", &"glacius", &"pyraxis", &"gleaming"]
const CYCLE_STEP := 0.25
## The flip's halves (s) and its bounce (px).
const FLIP_HALF := 0.15
const FLIP_BOUNCE := 8.0
## When the flip starts (s after [method play]), when the Gamble chip stamps in, when the reveal ends.
const FLIP_AT := 0.45
const GAMBLE_AT := 0.9
const END_AT := 1.5
## The face's portrait side (content art at 128 canvas px, GDD §15.1).
const PORTRAIT := 128
## The glow frame around the card (px).
const FRAME := 2.0

var _boss: BossDef = null
var _gamble: bool = false
var _clock: float = 0.0
var _playing: bool = false
var _flipped: bool = false
var _gamble_shown: bool = false
var _card: Control
var _back: TextureRect
var _face: VBoxContainer
var _portrait: TextureRect
var _name: Label
var _chip: Label


func _init() -> void:
	name = "RandomReveal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(PORTRAIT + 40, PORTRAIT + 60)
	_card = Control.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_back = TextureRect.new()
	_back.texture = CARD_BACK
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_back)
	_face = VBoxContainer.new()
	_face.theme_type_variation = &"GapColumn"
	_face.alignment = BoxContainer.ALIGNMENT_CENTER
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.visible = false
	_card.add_child(_face)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(_portrait)
	_name = Label.new()
	_name.theme_type_variation = &"HuntHeadingLabel"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(_name)
	_chip = Label.new()
	_chip.theme_type_variation = &"ChipGold"
	_chip.text = "HUNTER'S GAMBLE +10 % XP AND GOLD"
	_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.modulate.a = 0.0
	_face.add_child(_chip)
	resized.connect(_place)


## Plays the reveal of [param drawn] ([param gamble]: its chip stamps in). Awaitable through [signal finished].
func play(drawn: BossDef, gamble: bool = true) -> void:
	_boss = drawn
	_gamble = gamble
	_clock = 0.0
	_flipped = false
	_gamble_shown = false
	_playing = true
	_back.visible = true
	_face.visible = false
	_chip.modulate.a = 0.0
	if drawn != null:
		_portrait.texture = drawn.portrait if drawn.portrait != null else drawn.sprite
		_name.text = drawn.full_name()
		_name.self_modulate = drawn.color
	_place()
	if UiMotion.motion_off():
		skip()


## Whether the reveal plays now.
func is_playing() -> bool:
	return _playing


## Whether the card shows its face (the boss).
func is_flipped() -> bool:
	return _flipped


## The boss revealed (tests).
func boss() -> BossDef:
	return _boss


## Ends the reveal at once: the face shown, the chip in place, [signal finished] emitted.
func skip() -> void:
	if not _playing:
		return
	_show_face()
	_card.scale = Vector2.ONE
	if _gamble:
		_chip.modulate.a = 1.0
	_playing = false
	finished.emit()


## The sigil's colour now (it cycles through the four bosses, 0.25 s each).
func sigil_color() -> Color:
	var index := int(floorf(_clock / CYCLE_STEP)) % CYCLE.size()
	return UiPalette.boss(CYCLE[index])


func _process(delta: float) -> void:
	if not _playing:
		return
	_clock += delta
	if _clock >= FLIP_AT and _clock < FLIP_AT + FLIP_HALF:
		var t := (_clock - FLIP_AT) / FLIP_HALF
		_card.scale = Vector2(1.0 - t * t, 1.0)
	elif _clock >= FLIP_AT + FLIP_HALF and _clock < FLIP_AT + 2.0 * FLIP_HALF:
		if not _flipped:
			_show_face()
			MenuMotion.cue(&"card_flip", &"ui_page")
			MenuMotion.cue(_boss.roar_cue if _boss != null else &"", &"champion_roar")
			UiMotion.spring_in(_card, Vector2(0.0, -FLIP_BOUNCE), UiSpring.Preset.BOUNCE)
		var t := (_clock - FLIP_AT - FLIP_HALF) / FLIP_HALF
		_card.scale = Vector2(1.0 - (1.0 - t) * (1.0 - t), 1.0)
	elif _clock >= FLIP_AT + 2.0 * FLIP_HALF:
		# A long frame may jump past the second half: the face still shows.
		if not _flipped:
			_show_face()
			MenuMotion.cue(&"card_flip", &"ui_page")
		_card.scale = Vector2.ONE
	if _gamble and not _gamble_shown and _clock >= GAMBLE_AT:
		_gamble_shown = true
		_chip.modulate.a = 1.0
		UiMotion.spring_in(_chip, Vector2(0.0, -4.0), UiSpring.Preset.KNOCK)
		MenuMotion.cue(&"ui_stamp")
	queue_redraw()
	if _clock >= END_AT:
		_playing = false
		finished.emit()


func _input(event: InputEvent) -> void:
	if not _playing:
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		get_viewport().set_input_as_handled()
		skip()


func _show_face() -> void:
	_flipped = true
	_back.visible = false
	_face.visible = true
	_place()


func _place() -> void:
	var face := _face.get_combined_minimum_size()
	var card_size := Vector2(maxf(face.x, CARD_BACK.get_width()), maxf(face.y, CARD_BACK.get_height()))
	_card.size = card_size
	_card.position = ((size - card_size) / 2.0).floor()
	_card.pivot_offset = card_size / 2.0
	_back.size = card_size
	_back.position = Vector2.ZERO
	_face.size = card_size
	_face.position = Vector2.ZERO


func _draw() -> void:
	if _flipped or not _back.visible:
		return
	# The "?" sigil's glow: a frame round the card back in the colour of the moment.
	var back_size := Vector2(CARD_BACK.get_width(), CARD_BACK.get_height()) * _card.scale
	var at := _card.position + (_card.size - back_size) / 2.0
	draw_rect(Rect2(at - Vector2(FRAME, FRAME), back_size + Vector2(FRAME, FRAME) * 2.0), sigil_color(), false,
			FRAME)
