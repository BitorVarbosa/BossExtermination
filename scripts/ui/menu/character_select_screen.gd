class_name CharacterSelectScreen
extends MenuScreen
## Character select, rename and delete (UI_DESIGN 4.4, 4.25; DECISIONS S2, S5): profile cards sorted by last played
## with their 2× dolls, level, dailies and badges; Play, New, Rename (live validation through SaveManager.check_name)
## and Delete (hold to delete), every outcome reported (inline in the dialog on failure, a toast on success), names
## shown as plain text. Scene: scenes/menu/character_select_screen.tscn.
##
## Keys: Up/Down move the selection (the focused card is the selected one), Enter on a card or Play plays (the menu
## selects the character and returns home with the focus on Daily), N new (Back from creation returns here), F2 or R
## rename, Del delete, Esc back. Mouse: a click selects, a double click plays. Focus order: list, Play, New, Rename,
## Delete, Back. Moving the selection here does not change the menu's character until Play.

## The list's width (the cards are 480; the scroll bar takes 6 more and a 2-px gap).
const LIST_WIDTH := 488
## The gap between cards (UI_DESIGN 4.4).
const CARD_GAP := 4
## Addition (2026-11-14, DECISIONS UL12; UI_DESIGN 40.12): the gap between the list and the side card, and the side
## card's narrowest width (narrower, it hides).
const PREVIEW_GAP := 16
const PREVIEW_MIN_WIDTH := 180

var _title: Label
var _scroll: PixelScroll
var _list: VBoxContainer
var _cards: Array[ProfileCard] = []
var _group := ButtonGroup.new()
var _selected: String = ""
var _play: PixelButton
var _new: PixelButton
var _rename: PixelButton
var _delete: PixelButton
var _back: PixelButton
var _empty_card: PanelContainer
var _empty_button: PixelButton
var _dialog: GameDialog = null
var _preview: ProfilePreview


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)


func on_shown(data: Dictionary) -> void:
	refresh()
	var wanted := str(data.get("select", ""))
	if wanted.is_empty() and main_menu != null:
		wanted = main_menu.selected_profile_name()
	select(wanted)
	super(data)


func default_focus() -> Control:
	var card := _card_of(_selected)
	if card != null:
		return card
	return _empty_button if _empty_card.visible else _back


func handle_cancel() -> bool:
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if MenuScreen.is_letter(event, KEY_N):
		new_character()
		return true
	if MenuScreen.is_letter(event, KEY_F2) or MenuScreen.is_letter(event, KEY_R):
		open_rename()
		return true
	if MenuScreen.is_letter(event, KEY_DELETE):
		open_delete()
		return true
	return false


## Proposed: Rebuilds the cards from SaveManager.profiles().
func refresh() -> void:
	for card: ProfileCard in _cards:
		_list.remove_child(card)
		card.queue_free()
	_cards.clear()
	var date := main_menu.clock.current_date() if main_menu != null and main_menu.clock != null \
			else Time.get_datetime_dict_from_system(true)
	var config_id := _config_id()
	for profile: PlayerProfile in MenuText.sorted_profiles(SaveManager.profiles()):
		var card := ProfileCard.new()
		card.button_group = _group
		card.set_profile(profile, MenuText.daily_done_any(profile, config_id, date))
		card.focus_entered.connect(_on_card_focused.bind(card))
		card.pressed.connect(_on_card_pressed.bind(card))
		card.activated.connect(_on_card_activated.bind(card))
		card.gui_input.connect(_on_card_input.bind(card))
		_list.add_child(card)
		_cards.append(card)
	_link_cards()
	var empty := _cards.is_empty()
	_scroll.visible = not empty
	_empty_card.visible = empty
	for node: Control in [_play, _new, _rename, _delete]:
		node.visible = not empty
	if _card_of(_selected) == null:
		_selected = _cards[0].profile_name() if not empty else ""
	_apply_selection()
	layout()


## Proposed: Selects the card of [param profile_name] (the first card when there is none of that name).
func select(profile_name: String) -> void:
	var card := _card_of(profile_name)
	if card == null and not _cards.is_empty():
		card = _cards[0]
	_selected = card.profile_name() if card != null else ""
	_apply_selection()
	if card != null and is_visible_in_tree() and not Overlay.has_modal():
		card.grab_focus()


## Addition: the selected character's name ("" when the list is empty).
func selected_name() -> String:
	return _selected


## Addition: the cards in list order (tests).
func cards() -> Array[ProfileCard]:
	return _cards.duplicate()


## Addition: the Play, New, Rename, Delete and Back buttons by name (tests).
func action_button(id: StringName) -> PixelButton:
	match id:
		&"play":
			return _play
		&"new":
			return _new
		&"rename":
			return _rename
		&"delete":
			return _delete
		&"back":
			return _back
		&"create_first":
			return _empty_button
	return null


## Addition: the scrolling list of cards (tests: a long list scrolls to the focused card, 4.4).
func list_scroll() -> PixelScroll:
	return _scroll


## Addition: the dialog this screen has open (rename or delete), or null.
func open_dialog() -> GameDialog:
	return _dialog if is_instance_valid(_dialog) else null


## Addition: plays the selected character: the menu selects it and returns home with the focus on Daily (4.4).
func play() -> void:
	if _selected.is_empty() or main_menu == null:
		return
	main_menu.select_profile(_selected)
	main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_DAILY})


## Addition: opens character creation; its Back returns here.
func new_character() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_CREATE, {"back": MainMenu.SCREEN_CHARACTERS})


## Addition: back to the home screen, with the focus on Characters.
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_CHARACTERS})


## Addition: the rename dialog of the selected character (UI_DESIGN 4.4): the name field prefilled and selected, a live
## counter and validation line; Rename stays disabled while the name is invalid, and a failed write keeps the dialog
## open with "Could not save: …".
func open_rename() -> GameDialog:
	var profile := SaveManager.get_profile(_selected) if not _selected.is_empty() else null
	if profile == null or Overlay.has_modal():
		return null
	var old_name := profile.name
	var field := LineEdit.new()
	field.theme_type_variation = &"PixelLineEdit"
	field.custom_minimum_size = Vector2(200, 21)
	field.max_length = SaveService.NAME_MAX_LENGTH
	field.caret_blink = true
	field.caret_blink_interval = UiMotion.CARET_BLINK
	# A refused Enter (an invalid name, a failed write) leaves the field editable (LineEdit stops editing on submit).
	field.keep_editing_on_text_submit = true
	field.text = old_name
	var counter := MenuScreen.make_label(MenuText.name_counter(old_name), &"MicroLabel")
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := MenuScreen.make_label("", &"DangerLabel")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(296, 0)
	line.visible = false
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.add_child(field)
	row.add_child(counter)
	var box := VBoxContainer.new()
	box.theme_type_variation = &"GapColumn"
	box.add_child(row)
	box.add_child(line)
	var spec := DialogSpec.new("Rename %s" % old_name)
	spec.extra = box
	spec.focus_on(field)
	spec.button(&"cancel", "Cancel", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"rename", "Rename", DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	spec.cancelled_by(&"cancel")
	spec.focused(&"rename")
	spec.on_close = _on_dialog_closed
	var dialog := Overlay.dialog(spec)
	_dialog = dialog
	var validate := func(text: String) -> void:
		var feedback := MenuText.rename_name_feedback(text, old_name, SaveManager.check_name)
		counter.text = MenuText.name_counter(text)
		line.text = str(feedback["text"])
		line.visible = not line.text.is_empty()
		field.theme_type_variation = &"PixelLineEdit" if bool(feedback["ok"]) else &"PixelLineEditError"
		dialog.button_node(&"rename").disabled = not bool(feedback["ok"])
		dialog.set_error("")
	var submit := func(_text: String) -> void:
		dialog.press(&"rename")
	var on_button := func(id: StringName) -> void:
		if id == &"rename":
			_confirm_rename(dialog, field, old_name)
	field.text_changed.connect(validate)
	field.text_submitted.connect(submit)
	dialog.button_activated.connect(on_button)
	validate.call(old_name)
	return dialog


## Addition: the delete dialog of the selected character (UI_DESIGN 4.4): a DialogPanelDanger whose confirm is a hold
## button (1.0 s, mouse or Enter); the focus starts on Keep, and errors show inline.
func open_delete() -> GameDialog:
	var profile := SaveManager.get_profile(_selected) if not _selected.is_empty() else null
	if profile == null or Overlay.has_modal():
		return null
	var victim := profile.name
	var spec := DialogSpec.new("Delete %s?" % victim)
	spec.danger = true
	var summary := MenuText.level_line(profile, DB.config)
	var last := MenuText.date_text_short(str(profile.record.get("last_daily", "")))
	if not last.is_empty():
		summary = UiFormat.join(PackedStringArray([summary, "last daily " + last]))
	spec.line(summary + ".")
	spec.line("This cannot be undone. Items in the shared stash stay there.")
	spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"delete", "Hold to delete", DialogSpec.STYLE_HOLD, Callable(), "", true)
	spec.cancelled_by(&"keep")
	spec.focused(&"keep")
	spec.on_close = _on_dialog_closed
	var dialog := Overlay.dialog(spec)
	_dialog = dialog
	var on_button := func(id: StringName) -> void:
		if id == &"delete":
			_confirm_delete(dialog, victim)
	dialog.button_activated.connect(on_button)
	return dialog


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	MenuScreen.place(_title, Vector2(bx, row_y(24, 16)), _title.get_combined_minimum_size())
	var top := row_y(72, 64)
	var bottom := int(size.y) - (56 if is_compact() else 64)
	MenuScreen.place(_scroll, Vector2(bx, top), Vector2(LIST_WIDTH, maxi(76, bottom - top)))
	# DECISIONS UL12: the selected character's save beside the list, in the room the list leaves.
	var preview_width := block.y - LIST_WIDTH - PREVIEW_GAP
	_preview.visible = _preview.visible and preview_width >= PREVIEW_MIN_WIDTH and not _cards.is_empty()
	var preview_box := Vector2(maxi(0, preview_width), maxi(76, bottom - top))
	MenuScreen.place(_preview, Vector2(bx + LIST_WIDTH + PREVIEW_GAP, top), preview_box)
	_preview.fit(preview_box)
	var empty_size := _empty_card.get_combined_minimum_size()
	MenuScreen.place(_empty_card, Vector2(bx + floorf((480 - empty_size.x) / 2.0), top + 40), empty_size)
	var y := size.y - 45
	var x := float(bx)
	for node: PixelButton in [_play, _new, _rename, _delete]:
		var box := node.get_combined_minimum_size()
		MenuScreen.place(node, Vector2(x, y), Vector2(box.x, 21))
		if node.visible:
			x += box.x + 8
	var back := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + block.y - back.x, y), Vector2(back.x, 21))


## Addition (DECISIONS UL12; tests): the side card showing the selected character's save.
func preview() -> ProfilePreview:
	return _preview


## The Play, New, Rename, Delete and Back row (H − 45): toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_play, _new, _rename, _delete, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the title. Stage 2 (MenuScreen's
## default): the profile cards in view, one after another (or the empty card); then the bottom row.
func opening_frame() -> Array:
	return [_title]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_title = MenuScreen.make_label("CHARACTERS", &"TitleLabel")
	add_child(_title)
	_scroll = PixelScroll.new()
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"GapColumn"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)
	_play = MenuScreen.make_button("Play", &"PrimaryButton", "Enter")
	_play.confirmed.connect(play)
	_new = MenuScreen.make_button("New", &"ActionButton", "N")
	_new.confirmed.connect(new_character)
	_rename = MenuScreen.make_button("Rename", &"ActionButton", "F2")
	_rename.confirmed.connect(func() -> void: open_rename())
	_delete = MenuScreen.make_button("Delete", &"DangerButton", "Del")
	_delete.confirmed.connect(func() -> void: open_delete())
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(go_back)
	for node: PixelButton in [_play, _new, _rename, _delete, _back]:
		add_child(node)
	var row: Array[Control] = [_play, _new, _rename, _delete, _back]
	MenuScreen.chain_focus(row, true)
	_empty_card = PanelContainer.new()
	_empty_card.theme_type_variation = &"CardPanel"
	_empty_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.theme_type_variation = &"DialogColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty_card.add_child(column)
	var message := MenuScreen.make_label("No characters yet.", &"BodyLabel")
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(message)
	_empty_button = MenuScreen.make_button("Create your first character", &"PrimaryButton", "N")
	_empty_button.confirmed.connect(new_character)
	column.add_child(_empty_button)
	add_child(_empty_card)
	_empty_card.visible = false
	_preview = ProfilePreview.new()
	add_child(_preview)
	_preview.visible = false
	_empty_button.focus_neighbor_bottom = _empty_button.get_path_to(_back)
	_back.focus_neighbor_top = _back.get_path_to(_empty_button)


func _link_cards() -> void:
	var chain: Array[Control] = []
	for card: ProfileCard in _cards:
		chain.append(card)
	MenuScreen.chain_focus(chain)
	if _cards.is_empty():
		return
	var first := _cards[0]
	var last := _cards[_cards.size() - 1]
	first.focus_neighbor_top = first.get_path_to(first)
	last.focus_neighbor_bottom = last.get_path_to(_play)
	for card: ProfileCard in _cards:
		card.focus_next = card.get_path_to(_play)
		card.focus_neighbor_left = card.get_path_to(card)
		card.focus_neighbor_right = card.get_path_to(card)


func _apply_selection() -> void:
	var selected_card := _card_of(_selected)
	for card: ProfileCard in _cards:
		card.set_pressed_no_signal(card == selected_card)
	var has := selected_card != null
	for node: PixelButton in [_play, _rename, _delete]:
		node.disabled = not has
	# DECISIONS UL12: the side card follows the selection.
	if _preview != null:
		_preview.show_profile(SaveManager.get_profile(_selected) if has else null)
		layout()
	if has:
		for node: PixelButton in [_play, _new, _rename, _delete, _back]:
			node.focus_neighbor_top = node.get_path_to(selected_card)
		_play.focus_previous = _play.get_path_to(selected_card)


func _card_of(profile_name: String) -> ProfileCard:
	if profile_name.is_empty():
		return null
	for card: ProfileCard in _cards:
		if card.profile_name().nocasecmp_to(profile_name) == 0:
			return card
	return null


func _config_id() -> StringName:
	var game := DB.config
	return game.default_run.id if game != null and game.default_run != null else &""


# --- Outcomes ------------------------------------------------------------------------------------------------------


func _confirm_rename(dialog: GameDialog, field: LineEdit, old_name: String) -> void:
	var feedback := MenuText.rename_name_feedback(field.text, old_name, SaveManager.check_name)
	if not bool(feedback["ok"]):
		dialog.set_error(str(feedback["text"]))
		return
	var new_name := SaveService.trim_name(field.text)
	var was_selected := main_menu != null and main_menu.selected_profile_name().nocasecmp_to(old_name) == 0
	var error := SaveManager.rename_profile(old_name, new_name)
	if not error.is_empty():
		dialog.set_error("Could not save: %s" % error)
		Audio.play(&"ui_error")
		return
	dialog.close(&"rename")
	if was_selected:
		main_menu.select_profile(new_name)
	refresh()
	select(new_name)
	if new_name != old_name:
		Overlay.toast("%s is now called %s." % [old_name, new_name], &"success")


func _confirm_delete(dialog: GameDialog, victim: String) -> void:
	var index := _cards.find(_card_of(victim))
	var error := SaveManager.delete_profile(victim)
	if not error.is_empty():
		dialog.set_error("Could not delete: %s" % error)
		Audio.play(&"ui_error")
		return
	dialog.close(&"delete")
	if main_menu != null and main_menu.selected_profile_name().nocasecmp_to(victim) == 0:
		main_menu.select_profile("")
	_selected = ""
	refresh()
	if not _cards.is_empty():
		select(_cards[clampi(index, 0, _cards.size() - 1)].profile_name())
	Overlay.toast("%s was deleted." % victim, &"info")


func _on_dialog_closed(_result: StringName) -> void:
	_dialog = null
	_refocus.call_deferred()


func _refocus() -> void:
	if not is_visible_in_tree() or Overlay.has_modal() or has_focus_inside():
		return
	focus_default()


func _on_card_focused(card: ProfileCard) -> void:
	if _selected != card.profile_name():
		_selected = card.profile_name()
		_apply_selection()
	keep_in_view(_scroll, card)


func _on_card_pressed(card: ProfileCard) -> void:
	_selected = card.profile_name()
	_apply_selection()
	if not card.has_focus():
		card.grab_focus()


func _on_card_activated(card: ProfileCard) -> void:
	_selected = card.profile_name()
	_apply_selection()
	play()


func _on_card_input(event: InputEvent, card: ProfileCard) -> void:
	if event is InputEventKey and event.is_action_pressed(&"ui_accept", false, true):
		card.accept_event()
		_selected = card.profile_name()
		play()


func _on_profiles_changed() -> void:
	# The screen's own rename and delete refresh themselves once the dialog closed.
	if is_visible_in_tree() and open_dialog() == null:
		refresh()


## Addition: where a part of the screen sits (&"title", &"list", &"play", &"back"), in the screen's coordinates
## (tests: the regular and compact layouts of 4.4).
func part_rect(part: StringName) -> Rect2:
	var node: Control = null
	match part:
		&"title":
			node = _title
		&"list":
			node = _scroll
		&"play":
			node = _play
		&"back":
			node = _back
	return Rect2(node.position, node.size) if node != null else Rect2()
