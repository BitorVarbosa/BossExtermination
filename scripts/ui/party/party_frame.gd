class_name PartyFrame
extends Button
## One guild member's frame in the sidebar (UI_DESIGN 13.9; ARCHITECTURE §20.8, M20): a custom-drawn Button of the
## PartyFrame variation, 224×26 (a 72×26 cell on compact canvases). The portrait window shows the member's doll at 1:1
## (its head and chest), then the name and level, the order chip, the HP bar with its numbers and the MP strip. Low HP
## (25 % or less) turns the portrait frame and the numbers `danger` and adds a LOW chip; a fallen member's frame fades
## to 60 % with "CARRIED OUT · WOUNDED" and a FALLEN chip, an ironman death reads DEAD. A click asks for the member's
## Character window, a right click or a click on the chip for the orders menu (PartyFrames relays both).
## Addition (UI_DESIGN 24.5; DECISIONS PE12): the run's pet has the same frame with its kind's tile in the portrait
## window, an AllyBadge "PET" before the order chip, no MP strip (it has no mana), "RAN HOME · WOUNDED" when it fell,
## and a click opens the orders menu (it has no Character page).
## Addition (DECISIONS MS8; UI_DESIGN 38.3): while a cast request waits, the chip reads CAST (the tooltip-free frame
## names no skill; the orders menu's Cast… row and the member's skill book do).
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): a replayed hit knocks the HP bar's drawing down by the
## share of the health it took (10–25 % 1 px, 25–50 % 2 px, half or more 3 px), as the sidebar's.

## Addition (milestone 21 step 1): the HP bar's knock spring's channel.
const KNOCK_CHANNEL := &"hp_knock"

## A click on the frame.
signal character_requested(member_id: int)
## A right click, or a click on the order chip.
signal orders_requested(member_id: int)

## Proposed: the regular frame's size.
const FRAME_SIZE := Vector2(224.0, 26.0)
## Proposed: the compact cell's size.
const CELL_SIZE := Vector2(72.0, 26.0)
## Proposed: the portrait window (frame-local).
const PORTRAIT := Rect2(0.0, 1.0, 24.0, 24.0)
## Proposed: the HP bar and MP strip (regular).
const HP_BAR := Rect2(30.0, 16.0, 150.0, 5.0)
const MP_BAR := Rect2(30.0, 22.0, 150.0, 2.0)
## Proposed: the HP and MP strips of a compact cell.
const HP_CELL := Rect2(28.0, 13.0, 44.0, 4.0)
const MP_CELL := Rect2(28.0, 19.0, 44.0, 2.0)
## Proposed: the HP fraction at or below which the frame reads LOW.
const LOW_FRACTION := 0.25
## Proposed: the opacity of a fallen or dead member's frame.
const FALLEN_ALPHA := 0.6
## Addition (DECISIONS MS8): the chip of a member with a cast request waiting.
const REQUEST_CHIP := "CAST"
## Proposed: the order letters of a compact cell.
const LETTERS := {
	Enums.CompanionOrder.FOLLOW: "F", Enums.CompanionOrder.HOLD: "H", Enums.CompanionOrder.ATTACK: "A",
	Enums.CompanionOrder.REGROUP: "R", Enums.CompanionOrder.GO_TO: "G", Enums.CompanionOrder.SCOUT: "S",
}

## The member's entity id.
var member_id: int = 0
## Proposed: true for the compact cell.
var compact: bool = false
## Addition (UI_DESIGN 24.5): the compact cell's width (72, narrower when four frames share the row).
var cell_width: float = 72.0

var _status: Dictionary = {}
# Milestone 21 step 1: the HP bar's drawn knock.
var _hp_knock: Vector2 = Vector2.ZERO
var _hp: float = 0.0
var _hp_max: float = 0.0
var _mp: float = 0.0
var _mp_max: float = 0.0
var _portrait: Control
var _doll: DollView
var _tile: TextureRect
var _pet_chip: Label
var _name: Label
var _level: Label
var _chip: Label
var _numbers: Label
var _note: Label


func _init() -> void:
	theme_type_variation = &"PartyFrame"
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	_portrait = Control.new()
	_portrait.clip_contents = true
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.position = PORTRAIT.position + Vector2(1.0, 1.0)
	_portrait.size = PORTRAIT.size - Vector2(2.0, 2.0)
	add_child(_portrait)
	_doll = DollView.new()
	_doll.pixel_scale = 1
	_doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doll.position = Vector2(-5.0, -2.0)
	_portrait.add_child(_doll)
	_tile = TextureRect.new()
	_tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.position = Vector2(-4.0, -6.0)
	_tile.size = Vector2(32.0, 32.0)
	_tile.visible = false
	_portrait.add_child(_tile)
	_name = _label(&"BodyLabel")
	_level = _label(&"MicroLabel")
	_level.clip_text = false
	_chip = _label(&"OrderChipFollow")
	_chip.clip_text = false
	_pet_chip = _label(&"AllyBadge")
	_pet_chip.clip_text = false
	_pet_chip.text = "PET"
	_pet_chip.visible = false
	_numbers = _label(&"MicroLabel")
	_numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note = _label(&"MicroLabel")
	gui_input.connect(_on_gui_input)
	pressed.connect(_on_pressed)


## Shows [param entry] (one entry of RunQueries.party_status) for [param member] (its doll; null keeps the last).
func set_status(entry: Dictionary, member: Entity) -> void:
	_status = entry
	member_id = int(entry.get("id", 0))
	_hp = float(entry.get("hp", 0.0))
	_hp_max = float(entry.get("hp_max", 0.0))
	_mp = float(entry.get("mp", 0.0))
	_mp_max = float(entry.get("mp_max", 0.0))
	if member != null and member.is_alive():
		_doll.set_from_entity(member)
	if member != null and member.is_pet() and member.template != null:
		_tile.texture = member.template.texture
	_layout()


## Proposed: the replayed HP of the member (ReplayPlayer's HP event, before the batch ends). Milestone 21 step 1
## (UI_DESIGN 33.2): a fall knocks the HP bar down by the share lost, as the sidebar's (UiMotion.loss_knock).
func set_hp(current: float, maximum: float) -> void:
	var pixels := UiMotion.loss_knock(_hp, current, maximum)
	_hp = current
	_hp_max = maximum
	_layout()
	if pixels > 0 and is_inside_tree():
		UiSpring.of(self, KNOCK_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_UI, _on_hp_knock) \
				.kick(Vector2(0.0, UiSpring.knock_kick(pixels)))


## Addition (milestone 21 step 1): the HP bar's drawn knock now (tests; zero at rest).
func hp_knock() -> Vector2:
	return _hp_knock


func _on_hp_knock(offset: Vector2) -> void:
	_hp_knock = offset
	queue_redraw()


## Proposed: the replayed mana of the member.
func set_mana(current: float, maximum: float) -> void:
	_mp = current
	_mp_max = maximum
	queue_redraw()


## Proposed: the status this frame shows (tests).
func status() -> Dictionary:
	return _status


## Proposed: true while the frame reads LOW (tests).
func is_low() -> bool:
	return _alive() and _hp_max > 0.0 and _hp / _hp_max <= LOW_FRACTION


## Proposed: the order chip's text (tests).
func chip_text() -> String:
	return _chip.text


func _alive() -> bool:
	return bool(_status.get("alive", true))


# The width [param label]'s text takes in its theme font (a clipping label reports no minimum width).
func _text_width(label: Label) -> float:
	var font := label.get_theme_font(&"font")
	if font == null:
		return 0.0
	return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	add_child(label)
	return label


func _layout() -> void:
	custom_minimum_size = Vector2(cell_width, CELL_SIZE.y) if compact else FRAME_SIZE
	size = custom_minimum_size
	var alive := _alive()
	var is_pet := bool(_status.get("pet", false))
	modulate.a = 1.0 if alive else FALLEN_ALPHA
	var order := Enums.order_from_key(StringName(_status.get("order", &"follow")))
	var member_name := str(_status.get("name", ""))
	_doll.visible = alive and not is_pet
	_doll.modulate = Color.WHITE
	_tile.visible = alive and is_pet
	_pet_chip.visible = is_pet and not compact
	if compact:
		_name.theme_type_variation = &"MicroLabel"
		_name.text = "%s %s" % [member_name, LETTERS.get(order, "F") if alive else "×"]
		MenuScreen.place(_name, Vector2(28.0, 0.0), Vector2(cell_width - 28.0, 11.0))
		_level.visible = false
		_chip.visible = false
		_numbers.visible = false
		_note.visible = false
		queue_redraw()
		return
	_name.theme_type_variation = &"BodyLabel"
	_name.text = member_name
	_name.add_theme_color_override(&"font_color", get_theme_color(&"name_color" if alive else &"name_color_fallen",
			&"PartyFrame"))
	var name_width := _text_width(_name)
	MenuScreen.place(_name, Vector2(30.0, -1.0), Vector2(minf(name_width, 110.0), 15.0))
	_level.visible = alive
	var scouting := Enums.order_from_key(StringName(str(_status.get("order", "")))) == Enums.CompanionOrder.SCOUT
	var away := " · %d CELLS" % int(_status.get("distance", 0)) if scouting else ""
	_level.text = str(int(_status.get("level", 1))) + away + ("  LOW" if is_low() else "")
	_level.add_theme_color_override(&"font_color", UiPalette.DANGER if is_low() else UiPalette.TEXT_MUTED)
	MenuScreen.place(_level, Vector2(30.0 + minf(name_width, 110.0) + 4.0, 1.0), Vector2(60.0, 11.0))
	_chip.visible = true
	if alive and _status.get("request") != null:
		# DECISIONS MS8: a waiting cast request reads CAST in place of the order.
		_chip.text = REQUEST_CHIP
		_chip.theme_type_variation = &"OrderChip"
	elif alive:
		var word := PartyMarks.chip_word(order)
		_chip.text = word if not word.is_empty() else "FOLLOW"
		_chip.theme_type_variation = PartyMarks.chip_variation(order)
	else:
		_chip.text = "DEAD" if bool(_status.get("died", false)) else "FALLEN"
		_chip.theme_type_variation = &"DangerBadge"
	var chip_width := _chip.get_minimum_size().x
	MenuScreen.place(_chip, Vector2(FRAME_SIZE.x - chip_width, 0.0), Vector2(chip_width, 13.0))
	if is_pet:
		var pet_width := _pet_chip.get_minimum_size().x
		MenuScreen.place(_pet_chip, Vector2(FRAME_SIZE.x - chip_width - 2.0 - pet_width, 0.0),
				Vector2(pet_width, 13.0))
	_numbers.visible = alive
	_numbers.text = "%s/%s" % [UiFormat.number(_hp), UiFormat.number(_hp_max)]
	_numbers.add_theme_color_override(&"font_color", UiPalette.DANGER if is_low() else UiPalette.TEXT)
	MenuScreen.place(_numbers, Vector2(HP_BAR.end.x + 2.0, 13.0), Vector2(FRAME_SIZE.x - HP_BAR.end.x - 2.0, 11.0))
	_note.visible = not alive
	var died := bool(_status.get("died", false))
	if is_pet:
		_note.text = "" if died else "RAN HOME · WOUNDED"
	else:
		_note.text = "GEAR LIES WHERE THEY FELL" if died else "CARRIED OUT · WOUNDED"
	MenuScreen.place(_note, Vector2(30.0, 14.0), Vector2(190.0, 11.0))
	queue_redraw()


func _draw() -> void:
	var alive := _alive()
	var frame_color := get_theme_color(&"portrait_border", &"PartyFrame")
	if not alive:
		frame_color = get_theme_color(&"portrait_border_fallen", &"PartyFrame")
	elif is_low():
		frame_color = get_theme_color(&"portrait_border_low", &"PartyFrame")
		draw_rect(Rect2(Vector2.ZERO, size), frame_color, false, 1.0)
	draw_rect(PORTRAIT, UiPalette.INSET)
	draw_rect(PORTRAIT, frame_color, false, 1.0)
	if not alive:
		return
	var hp_rect := Rect2(HP_CELL.position, Vector2(cell_width - HP_CELL.position.x, HP_CELL.size.y)) if compact \
			else HP_BAR
	var mp_rect := Rect2(MP_CELL.position, Vector2(cell_width - MP_CELL.position.x, MP_CELL.size.y)) if compact \
			else MP_BAR
	if _mp_max > 0.0:
		draw_rect(mp_rect, UiPalette.MANA_BACK)
		if _mp > 0.0:
			var mp_width := maxf(1.0, roundf(mp_rect.size.x * clampf(_mp / _mp_max, 0.0, 1.0)))
			draw_rect(Rect2(mp_rect.position, Vector2(mp_width, mp_rect.size.y)), UiPalette.MANA)
	# Milestone 21 step 1 (UI_DESIGN 33.2): the HP bar's knock (drawn after the MP strip, which a 3-px knock reaches).
	hp_rect.position += _hp_knock
	draw_rect(hp_rect, UiPalette.BAR_BACK)
	if _hp_max > 0.0 and _hp > 0.0:
		var width := maxf(1.0, roundf(hp_rect.size.x * clampf(_hp / _hp_max, 0.0, 1.0)))
		var fill := UiPalette.DANGER if is_low() else UiPalette.HP
		draw_rect(Rect2(hp_rect.position, Vector2(width, hp_rect.size.y)), fill)


func _on_gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		orders_requested.emit(member_id)
	elif button.button_index == MOUSE_BUTTON_LEFT and _chip.visible and _chip.get_rect().has_point(button.position):
		accept_event()
		orders_requested.emit(member_id)


# A click: the member's Character window, or the pet's orders (it has no Character page, UI_DESIGN 24.5).
func _on_pressed() -> void:
	if bool(_status.get("pet", false)):
		orders_requested.emit(member_id)
	else:
		character_requested.emit(member_id)
