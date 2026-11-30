class_name ProfileCard
extends Button
## One character card (UI_DESIGN 4.4, 4.2): the 2× doll (DollView, the body plus the saved equipment's doll layers, P4)
## in a 68×68 inset at (2, 2), the name (plain text, S2, cut with "…" before the IRONMAN badge) at (78, 2), "Level 7 ·
## Human (female)" at (78, 26), the dailies line at (78, 43), the IRONMAN badge right-aligned at the top and the TODAY:
## DONE badge at the bottom right when today's daily is completed. A 480×72 toggle button of the ProfileCard
## variation, selected with its 2-px accent border; it takes Godot focus. A double click or Enter on the selected card
## is the list's "play"; the card only reports it ([signal activated]). Addition (milestone 9, UI_DESIGN 21.4): the
## hero's worn title follows the name on its line (AccentLabel), giving way first when the badge needs the room.

## Proposed: the card was double-clicked (play this character).
signal activated

## The card's size (UI_DESIGN 4.4).
const CARD_SIZE := Vector2(480, 72)
## The doll inset's rect inside the card.
const INSET_RECT := Rect2(2, 2, 68, 68)
## Where the text column starts.
const TEXT_X := 78
## The right edge the badges keep to (6 px inside the card).
const BADGE_RIGHT := 474
## The gap between the name and the title, and the narrowest title worth showing (UI_DESIGN 21.4).
const TITLE_GAP := 6
const TITLE_MIN_WIDTH := 24

var _profile: PlayerProfile = null
var _inset: Panel
var _doll: DollView
var _name_label: Label
var _title_label: Label
var _level_label: Label
var _dailies_label: Label
var _ironman_badge: UiChip
var _done_badge: UiChip


func _init() -> void:
	toggle_mode = true
	theme_type_variation = &"ProfileCard"
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = CARD_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_inset = Panel.new()
	_inset.theme_type_variation = &"InsetPanel"
	_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_inset)
	_doll = DollView.new()
	_doll.pixel_scale = 2
	_inset.add_child(_doll)
	_name_label = _label(&"HeadingLabel")
	_title_label = _label(&"AccentLabel")
	_level_label = _label(&"BodyLabel")
	_dailies_label = _label(&"MutedLabel")
	_ironman_badge = UiChip.new("IRONMAN", &"BadgeIronman")
	add_child(_ironman_badge)
	_done_badge = UiChip.new("TODAY: DONE", &"BadgeDone")
	add_child(_done_badge)
	_ironman_badge.visible = false
	_done_badge.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_READY:
		_layout()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.double_click:
			activated.emit()


## Proposed: Shows [param profile]; [param today_done] adds the TODAY: DONE badge.
func set_profile(profile: PlayerProfile, today_done: bool) -> void:
	_profile = profile
	var game := DB.config
	_doll.set_from_profile(profile, game, DB.get_def)
	_name_label.text = profile.name if profile != null else ""
	_title_label.text = Feats.title_text(profile.feats, game.feats if game != null else null) if profile != null else ""
	_level_label.text = MenuText.level_line(profile, game)
	_dailies_label.text = MenuText.dailies_line(profile)
	_ironman_badge.visible = profile != null and profile.ironman
	_done_badge.visible = today_done
	_layout()


## Proposed: The shown character's name.
func profile_name() -> String:
	return _profile.name if _profile != null else ""


## Addition: the shown profile (null before set_profile).
func shown_profile() -> PlayerProfile:
	return _profile


## Addition: whether the IRONMAN badge shows (tests).
func shows_ironman() -> bool:
	return _ironman_badge.visible


## Addition: whether the TODAY: DONE badge shows (tests).
func shows_done() -> bool:
	return _done_badge.visible


## Addition: the texts shown, top to bottom (tests).
func texts() -> PackedStringArray:
	return PackedStringArray([_name_label.text, _level_label.text, _dailies_label.text])


## Addition (UI_DESIGN 21.4): the worn title shown after the name ("" without one, or when it has no room).
func title_text() -> String:
	return _title_label.text if _title_label.visible else ""


## Addition: the title label's rect in the card (tests: it follows the name and keeps clear of the badge).
func title_rect() -> Rect2:
	return Rect2(_title_label.position, _title_label.size)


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
	if _inset == null:
		return
	MenuScreen.place(_inset, INSET_RECT.position, INSET_RECT.size)
	var side := _doll.custom_minimum_size
	MenuScreen.place(_doll, ((INSET_RECT.size - side) / 2.0).floor(), side)
	var badge := _ironman_badge.get_combined_minimum_size()
	MenuScreen.place(_ironman_badge, Vector2(BADGE_RIGHT - badge.x, 6), badge)
	var done := _done_badge.get_combined_minimum_size()
	MenuScreen.place(_done_badge, Vector2(BADGE_RIGHT - done.x, 54), done)
	var name_right: float = (BADGE_RIGHT - badge.x - 6.0) if _ironman_badge.visible else float(BADGE_RIGHT)
	# UI_DESIGN 21.4: the title follows the name; it gives way first, then the name is cut.
	var room := name_right - TEXT_X
	var name_width := minf(_text_width(_name_label), room)
	var title_room := room - name_width - TITLE_GAP
	_title_label.visible = not _title_label.text.is_empty() and title_room >= TITLE_MIN_WIDTH
	if _title_label.visible:
		MenuScreen.place(_name_label, Vector2(TEXT_X, 2), Vector2(name_width, 22))
		var title_x := TEXT_X + name_width + TITLE_GAP
		MenuScreen.place(_title_label, Vector2(title_x, 7), Vector2(minf(_text_width(_title_label), title_room), 15))
	else:
		MenuScreen.place(_name_label, Vector2(TEXT_X, 2), Vector2(room, 22))
	var text_right: float = (BADGE_RIGHT - done.x - 6.0) if _done_badge.visible else float(BADGE_RIGHT)
	MenuScreen.place(_level_label, Vector2(TEXT_X, 26), Vector2(BADGE_RIGHT - TEXT_X, 15))
	MenuScreen.place(_dailies_label, Vector2(TEXT_X, 43), Vector2(text_right - TEXT_X, 15))
