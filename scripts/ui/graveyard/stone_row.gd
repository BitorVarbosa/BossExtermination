class_name StoneRow
extends Button
## One stone in the Graveyard's list (UI_DESIGN 27.3.1; DECISIONS GY9, GY19): the hero's body greyed in a 36×36 well,
## its full name (the name, then the title, which gives way first when the row is narrow) and the subline "Level 11 ·
## fell 22 Nov 2026 · Basic Ruins". A 44-px toggle button of the ProfileCard variation (the chosen row has its 2-px
## accent border) that takes Godot focus; the screen keeps one row chosen.

## The row's height (UI_DESIGN 27.3.1).
const ROW_HEIGHT := 44
## The body well inside the row.
const WELL_RECT := Rect2(4, 4, 36, 36)
## Where the text starts, and its right margin.
const TEXT_X := 48
const TEXT_RIGHT_MARGIN := 6
## The gap between the name and the title, and the narrowest title worth showing (as UI_DESIGN 21.4).
const TITLE_GAP := 6
const TITLE_MIN_WIDTH := 24
## The greyed body's alpha (UI_DESIGN 27.3.1).
const GHOST_ALPHA := 0.75

const _DESATURATE := preload("res://scripts/ui/framework/desaturate.gdshader")

var _stone: Dictionary = {}
var _well: Panel
var _doll: DollView
var _name_label: Label
var _title_label: Label
var _sub_label: Label


func _init() -> void:
	toggle_mode = true
	theme_type_variation = &"ProfileCard"
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(0, ROW_HEIGHT)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_well = Panel.new()
	_well.theme_type_variation = &"InsetPanel"
	_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_well.clip_contents = true
	add_child(_well)
	_doll = ghost_doll(1)
	_well.add_child(_doll)
	_name_label = _label(&"HeadingLabel")
	_title_label = _label(&"AccentLabel")
	_sub_label = _label(&"MicroLabel")
	_sub_label.uppercase = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_READY:
		_layout()


## Shows [param stone] (a Graveyard stone).
func set_stone(stone: Dictionary) -> void:
	_stone = stone.duplicate()
	_doll.set_doll(GraveyardText.body_texture(str(stone.get(Graveyard.KEY_BODY, ""))), [] as Array[Texture2D])
	_name_label.text = str(stone.get(Graveyard.KEY_NAME, ""))
	_title_label.text = str(stone.get(Graveyard.KEY_TITLE, ""))
	_sub_label.text = GraveyardText.subline(stone)
	_layout()


## The shown stone.
func shown_stone() -> Dictionary:
	return _stone


## The texts shown (tests): the full name as shown (the title only when it has room) and the subline.
func texts() -> PackedStringArray:
	var shown := _name_label.text
	if _title_label.visible and not _title_label.text.is_empty():
		shown = Feats.join_name(shown, _title_label.text)
	return PackedStringArray([shown, _sub_label.text])


## A DollView drawing a body greyed (the desaturate shader at [constant GHOST_ALPHA]) at [param pixel_scale]: the
## rows' and the stone's picture of a fallen hero.
static func ghost_doll(pixel_scale: int) -> DollView:
	var doll := DollView.new()
	doll.pixel_scale = pixel_scale
	var shader := ShaderMaterial.new()
	shader.shader = _DESATURATE
	doll.material = shader
	doll.modulate.a = GHOST_ALPHA
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return doll


# The width [param label]'s text needs in its font (ceil), 0 when it has none.
static func _text_width(label: Label) -> float:
	var font := label.get_theme_font(&"font")
	if font == null or label.text.is_empty():
		return 0.0
	return ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size(&"font_size")).x)


func _label(variation: StringName) -> Label:
	var label := MenuScreen.make_label("", variation)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label


func _layout() -> void:
	if _well == null:
		return
	MenuScreen.place(_well, WELL_RECT.position, WELL_RECT.size)
	var side := _doll.custom_minimum_size
	MenuScreen.place(_doll, ((WELL_RECT.size - side) / 2.0).floor(), side)
	var room := maxf(0.0, size.x - TEXT_X - TEXT_RIGHT_MARGIN)
	# UI_DESIGN 27.3.1 (as 21.4): the title follows the name; it gives way first, then the name is cut.
	var name_width := minf(_text_width(_name_label), room)
	var title_room := room - name_width - TITLE_GAP
	_title_label.visible = not _title_label.text.is_empty() and title_room >= TITLE_MIN_WIDTH
	if _title_label.visible:
		MenuScreen.place(_name_label, Vector2(TEXT_X, 2), Vector2(name_width, 22))
		var title_x := TEXT_X + name_width + TITLE_GAP
		MenuScreen.place(_title_label, Vector2(title_x, 7), Vector2(minf(_text_width(_title_label), title_room), 15))
	else:
		MenuScreen.place(_name_label, Vector2(TEXT_X, 2), Vector2(room, 22))
	MenuScreen.place(_sub_label, Vector2(TEXT_X, 27), Vector2(room, 11))
