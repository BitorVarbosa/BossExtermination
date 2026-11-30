class_name CharacterCreateScreen
extends MenuScreen
## Character creation (UI_DESIGN 4.5, 29.2; DECISIONS S2, S5, C2, P4, AT17, AT18): the name with live validation, a
## counter and a dice suggestion; the body grid of every BodyDef in catalog order, with the chosen body's race and its
## bonuses under it; the 4× preview wearing the chosen class's kit, with the HP, MP and five attributes the race and
## the class give; the class card: a row of the offered classes (HeroRules.offered, never the Adventurer), the chosen
## one's name, read and bonuses, and its kit read from the class (never hard-coded) where every item and skill shows its
## tooltip on hover or focus; and the ironman option with its consequence always visible. Create writes the profile
## through SaveManager.create_profile with the chosen class. Scene: scenes/menu/character_create_screen.tscn.
##
## Usability over Unity (the user named character creation): the name is focused and empty on every visit and checked
## on every keystroke (Unity overwrote a same-named profile silently, Q1); every body shows at once instead of a
## </> carousel; the preview wears the kit; the class card shows exactly what the new character gets. Keys: Tab follows
## name, dice, body grid, class row, kit, Ironman, Back, Create; the arrows move inside the body grid and inside the
## class row (choosing as they go), Right from the grid's last column enters the class row, Down from it the kit (its
## entries show their tooltips when focused), and Left from the class row's first button or the kit comes back to the
## chosen body. Every way into the grid or the class row from outside it lands on the chosen body or class, so moving
## the focus around never changes a choice: only the arrows inside them and clicks choose. Enter creates when the name
## is valid (from the name field, the body grid, the class row and the kit); Esc goes back to where the screen was
## opened from.

## Names the dice suggests (presentation randomness, T4); taken names are skipped.
const SUGGESTIONS: Array[String] = ["Aria", "Borin", "Cedric", "Dara", "Eldrin", "Fenna", "Garrick", "Hilda", "Ivo",
		"Jora", "Kael", "Liora", "Magnus", "Nessa", "Orrin", "Perrin", "Quill", "Rowan", "Sable", "Tamsin", "Ulric",
		"Vesna", "Wren", "Yorick", "Zara", "Brannoc", "Corwin", "Elspeth", "Isolde", "Thane", "Maren", "Odo"]
## Columns of the body grid (UI_DESIGN 4.5).
const BODY_COLUMNS := 6
## A body thumb's, a class button's and a kit thumb's side (UI_DESIGN 9.7: 36×36 with a 32-px icon).
const THUMB := 36
## The gap between body thumbs.
const THUMB_GAP := 2
## The gap between class buttons (UI_DESIGN 29.2).
const CLASS_GAP := 4
## Rows of thumbs visible before the grid scrolls.
const VISIBLE_ROWS := 4
## The ironman explanation (UI_DESIGN 4.5, always visible).
const IRONMAN_TEXT := "One life: if this character dies, abandons a run, or the game closes during a run, " \
		+ "it is deleted for good. Without ironman a death only loses the run: your saved character stays, " \
		+ "and a failed daily can be tried again."
## The cards' height.
const CARD_HEIGHT := 248
## Where the kit starts inside the class card (under the class row, its name, read and bonus line).
const KIT_TOP := 112

## Addition: builds item tooltips: (def, run, count, context, stack_uid) -> TooltipContent (ItemTooltips.build;
## tests may swap it).
var item_tooltip: Callable = func(def: ItemDef, run: RunSession, count: int, context: StringName,
		uid: int) -> TooltipContent: return ItemTooltips.build(def, run, count, context, uid)
## Addition: builds skill tooltips: (skill, run, context, item) -> TooltipContent (SkillTooltips.build).
var skill_tooltip: Callable = func(skill: SkillDef, run: RunSession, context: StringName,
		item: ItemDef) -> TooltipContent: return SkillTooltips.build(skill, run, context, item)

var _back_to: StringName = &"home"
var _body_index: int = 0
var _class_index: int = 0
var _title: Label
var _name_caption: Label
var _name_field: LineEdit
var _dice: Button
var _counter: Label
var _validation: Label
var _body_card: Panel
var _body_title: Label
var _body_scroll: PixelScroll
var _body_grid: Control
var _thumbs: Array[Button] = []
var _thumb_group := ButtonGroup.new()
var _body_name: Label
var _race_line: Label
var _race_specials: Label
var _preview_card: Panel
var _preview_doll: DollView
var _preview_name: Label
var _preview_vitals: Label
var _preview_attributes: Label
var _preview_badge: UiChip
var _kit_card: Panel
var _class_title: Label
var _class_row: Control
var _class_buttons: Array[Button] = []
var _class_group := ButtonGroup.new()
var _class_name: Label
var _class_blurb: Label
var _class_bonus: Label
var _kit_column: VBoxContainer
var _kit_entries: Array[Control] = []
var _ironman: CheckBox
var _ironman_text: Label
var _back: PixelButton
var _create: PixelButton
var _name_ok: bool = false


func _init() -> void:
	super()
	_build()


func on_shown(data: Dictionary) -> void:
	_back_to = StringName(data.get("back", MainMenu.SCREEN_HOME))
	reset_form()
	super(data)


func default_focus() -> Control:
	return _name_field


func handle_cancel() -> bool:
	go_back()
	return true


## Proposed: Empties the name, unchecks ironman and selects the first body and the first offered class (every time the
## screen opens).
func reset_form() -> void:
	_name_field.text = ""
	_ironman.set_pressed_no_signal(false)
	_choose_class(0)
	_choose_body(0)
	_on_ironman_toggled(false)
	_validate()


## Proposed: A name for the dice button (unseeded presentation RNG, T4), never one a stored character has.
static func suggest_name() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for _attempt in 24:
		var candidate := SUGGESTIONS[rng.randi_range(0, SUGGESTIONS.size() - 1)]
		if SaveManager.check_name(candidate).is_empty():
			return candidate
	for candidate: String in SUGGESTIONS:
		for number in range(2, 100):
			var numbered := "%s %d" % [candidate, number]
			if SaveManager.check_name(numbered).is_empty():
				return numbered
	return SUGGESTIONS[0]


## Addition: creates the character from the form (Create, Enter) with the chosen body and class: on success the menu
## selects it and returns home with the focus on Daily; a failure shows "Could not save: …" on the validation line and
## the form stays.
func create() -> void:
	var feedback := MenuText.create_name_feedback(_name_field.text, SaveManager.check_name)
	if not bool(feedback["ok"]):
		_show_line(str(feedback["text"]), MenuText.TONE_DANGER if not _name_field.text.strip_edges().is_empty() \
				else MenuText.TONE_MUTED)
		_create.shake()
		Audio.play(&"ui_error")
		if is_visible_in_tree():
			_name_field.grab_focus()
		return
	var new_name := SaveService.trim_name(_name_field.text)
	var hero_class := chosen_class()
	var error := SaveManager.create_profile(new_name, chosen_body_id(), _ironman.button_pressed,
			String(hero_class.id) if hero_class != null else "")
	if not error.is_empty():
		_show_line("Could not save: %s" % error, MenuText.TONE_DANGER)
		Audio.play(&"ui_error")
		return
	Audio.play(&"ui_confirm")
	Overlay.toast("%s is ready for the dungeon." % new_name, &"success")
	if main_menu != null:
		main_menu.select_profile(new_name)
		main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_DAILY})


## Addition: back to where the screen was opened from (Esc, Back).
func go_back() -> void:
	if main_menu == null:
		return
	if _back_to == MainMenu.SCREEN_CHARACTERS:
		main_menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	else:
		main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_CHARACTERS})


## Addition: the id of the chosen body.
func chosen_body_id() -> StringName:
	var bodies := _bodies()
	if bodies.is_empty():
		return &""
	return bodies[clampi(_body_index, 0, bodies.size() - 1)].id


## Addition: chooses the body at [param index] of the catalog (the grid, the preview, its name and the race line
## follow).
func choose_body(index: int) -> void:
	_choose_body(index)


## Addition (UI_DESIGN 29.2): the chosen class (one of HeroRules.offered), or null in a config without classes.
func chosen_class() -> HeroClassDef:
	var classes := _classes()
	if classes.is_empty():
		return null
	return classes[clampi(_class_index, 0, classes.size() - 1)]


## Addition: chooses the offered class at [param index] (the row, the card, the kit and the preview follow).
func choose_class(index: int) -> void:
	_choose_class(index)


## Addition: the name field (tests).
func name_field() -> LineEdit:
	return _name_field


## Addition: the validation line's text and tone: {text, tone} (tests).
func validation() -> Dictionary:
	return {"text": _validation.text, "variation": _validation.theme_type_variation}


## Addition: the counter's text ("4/20").
func counter_text() -> String:
	return _counter.text


## Addition: the ironman checkbox (tests).
func ironman_box() -> CheckBox:
	return _ironman


## Addition: the Create button (tests).
func create_button() -> PixelButton:
	return _create


## Addition: the dice button (tests).
func dice_button() -> Button:
	return _dice


## Addition: the body thumbs in catalog order (tests).
func body_thumbs() -> Array[Button]:
	return _thumbs.duplicate()


## Addition (UI_DESIGN 29.2): the class buttons in creation order (tests).
func class_buttons() -> Array[Button]:
	return _class_buttons.duplicate()


## Addition (UI_DESIGN 29.2): the body card's race lines: "Dwarf: VIT +3, STR +2, WIL +1, DEX -1", "Armour +1 · Poison
## resist 20%" (tests).
func race_lines() -> PackedStringArray:
	return PackedStringArray([_race_line.text, _race_specials.text])


## Addition (UI_DESIGN 29.2): the class card's lines: the name, its read, its bonuses (tests).
func class_lines() -> PackedStringArray:
	return PackedStringArray([_class_name.text, _class_blurb.text, _class_bonus.text])


## Addition: the preview's lines: body name, vitals, attributes (tests).
func preview_lines() -> PackedStringArray:
	return PackedStringArray([_preview_name.text, _preview_vitals.text, _preview_attributes.text])


## Addition: whether the preview shows the IRONMAN badge.
func preview_shows_ironman() -> bool:
	return _preview_badge.visible


## Addition: the preview doll (tests).
func preview_doll() -> DollView:
	return _preview_doll


## Addition: the kit's focusable entries in order: the equipped thumbs, the bag thumbs, the skill buttons (tests).
func kit_entries() -> Array[Control]:
	return _kit_entries.duplicate()


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var compact := is_compact()
	var side := 16 if compact else 24
	var block := mini(int(size.x) - 2 * side, 912)
	var bx := floori((size.x - block) / 2.0)
	MenuScreen.place(_title, Vector2(bx, row_y(16, 12)), _title.get_combined_minimum_size())
	var name_y := row_y(72, 60)
	MenuScreen.place(_name_caption, Vector2(bx, name_y + 4), _name_caption.get_combined_minimum_size())
	MenuScreen.place(_name_field, Vector2(bx + 40, name_y), Vector2(200, 21))
	MenuScreen.place(_dice, Vector2(bx + 244, name_y), Vector2(21, 21))
	MenuScreen.place(_counter, Vector2(bx + 270, name_y + 5), _counter.get_combined_minimum_size())
	MenuScreen.place(_validation, Vector2(bx + 306, name_y + 3), Vector2(block - 306, 15))
	var cards_y := row_y(104, 88)
	MenuScreen.place(_body_card, Vector2(bx, cards_y), Vector2(248, CARD_HEIGHT))
	MenuScreen.place(_preview_card, Vector2(bx + (260 if compact else 264), cards_y), Vector2(176, CARD_HEIGHT))
	var kit_x := 448 if compact else 456
	MenuScreen.place(_kit_card, Vector2(bx + kit_x, cards_y), Vector2(block - kit_x, CARD_HEIGHT))
	_layout_body_card()
	_layout_preview_card()
	_layout_class_card(block - kit_x)
	var ironman_y := row_y(368, 344)
	var box := _ironman.get_combined_minimum_size()
	MenuScreen.place(_ironman, Vector2(bx, ironman_y - floorf((box.y - 15.0) / 2.0)), box)
	var text_x := bx + int(box.x) + 12
	_ironman_text.custom_minimum_size = Vector2(bx + block - text_x, 0)
	MenuScreen.place(_ironman_text, Vector2(text_x, ironman_y), Vector2(bx + block - text_x, 30))
	var buttons_y := size.y - (40 if compact else 52)
	var create_size := _create.get_combined_minimum_size()
	MenuScreen.place(_create, Vector2(bx + block - create_size.x, buttons_y), Vector2(create_size.x, 21))
	var back_size := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + block - create_size.x - 8 - back_size.x, buttons_y),
			Vector2(back_size.x, 21))


## The Back and Create row (H − 52, H − 40 compact): toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_back, _create]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the title.
func opening_frame() -> Array:
	return [_title]


## Addition (UI_DESIGN 33.3): stage 2: the doll's card in the middle, then the class cards and the body and race card
## together on either side of it (the screen opens from its middle: one after the other, the right card before the
## left read as parts arriving at random), then the fields (the name row, the ironman row).
func opening_sections() -> Array:
	return [_preview_card, [_kit_card, _body_card], [_name_caption, _name_field, _dice, _counter, _validation],
			[_ironman, _ironman_text]]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_title = MenuScreen.make_label("NEW CHARACTER", &"TitleLabel")
	add_child(_title)
	_name_caption = MenuScreen.make_label("Name", &"MicroBoldLabel")
	add_child(_name_caption)
	_name_field = LineEdit.new()
	_name_field.theme_type_variation = &"PixelLineEdit"
	_name_field.max_length = SaveService.NAME_MAX_LENGTH
	_name_field.caret_blink = true
	_name_field.caret_blink_interval = UiMotion.CARET_BLINK
	_name_field.placeholder_text = "Name"
	# Enter on an empty or taken name says why and the player types on: Godot's LineEdit otherwise stops editing on
	# submit and ignores typing until a second Enter.
	_name_field.keep_editing_on_text_submit = true
	_name_field.text_changed.connect(_on_name_changed)
	_name_field.text_submitted.connect(_on_name_submitted)
	_name_field.gui_input.connect(_on_name_field_input)
	add_child(_name_field)
	_dice = PixelButton.glyph_button(&"dice", &"IconButtonSmall", 21)
	_dice.focus_mode = Control.FOCUS_ALL
	_dice.pressed.connect(_on_dice)
	add_child(_dice)
	_counter = MenuScreen.make_label("0/20", &"MicroLabel")
	add_child(_counter)
	_validation = MenuScreen.make_label("", &"MutedLabel")
	_validation.clip_text = true
	_validation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_validation)
	_build_body_card()
	_build_preview_card()
	_build_class_card()
	_ironman = CheckBox.new()
	_ironman.theme_type_variation = &"PixelCheckBox"
	_ironman.text = "Ironman"
	_ironman.focus_mode = Control.FOCUS_ALL
	_ironman.toggled.connect(_on_ironman_toggled)
	add_child(_ironman)
	_ironman_text = MenuScreen.make_label(IRONMAN_TEXT, &"BodyLabel")
	_ironman_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_ironman_text)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(go_back)
	add_child(_back)
	_create = MenuScreen.make_button("Create character", &"PrimaryButton", "Enter")
	_create.confirmed.connect(create)
	add_child(_create)
	_rebuild_kit()


func _build_body_card() -> void:
	_body_card = _card()
	_body_title = MenuScreen.make_label("Body", &"CardTitle")
	_body_card.add_child(_body_title)
	_body_scroll = PixelScroll.new()
	_body_card.add_child(_body_scroll)
	_body_grid = Control.new()
	_body_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_scroll.add_child(_body_grid)
	var bodies := _bodies()
	for i in bodies.size():
		var thumb := _thumb_button(_thumb_group, PaperDoll.body_texture_of(bodies[i]))
		thumb.position = Vector2((i % BODY_COLUMNS) * (THUMB + THUMB_GAP), floori(i / float(BODY_COLUMNS))
				* (THUMB + THUMB_GAP))
		thumb.focus_entered.connect(_choose_body.bind(i))
		thumb.pressed.connect(_on_thumb_pressed.bind(i))
		_body_grid.add_child(thumb)
		_thumbs.append(thumb)
	var rows := ceili(bodies.size() / float(BODY_COLUMNS))
	_body_grid.custom_minimum_size = Vector2(BODY_COLUMNS * THUMB + (BODY_COLUMNS - 1) * THUMB_GAP,
			maxi(0, rows * (THUMB + THUMB_GAP) - THUMB_GAP))
	_body_name = MenuScreen.make_label("", &"BodyLabel")
	_body_card.add_child(_body_name)
	# UI_DESIGN 29.2: the race's two lines replace "Bodies are cosmetic only.".
	_race_line = _clipped_label(&"BodyLabel")
	_body_card.add_child(_race_line)
	_race_specials = _clipped_label(&"BodyLabel")
	_body_card.add_child(_race_specials)


func _build_preview_card() -> void:
	_preview_card = _card()
	_preview_doll = DollView.new()
	_preview_doll.pixel_scale = 4
	_preview_card.add_child(_preview_doll)
	_preview_name = _centred(&"BodyLabel")
	_preview_vitals = _centred(&"BodyLabel")
	_preview_attributes = _centred(&"MutedLabel")
	_preview_badge = UiChip.new("IRONMAN", &"BadgeIronman")
	_preview_card.add_child(_preview_badge)


# UI_DESIGN 29.2: the kit card became the class card: the row of offered classes, the chosen one's name, read and
# bonuses, then its kit (rebuilt by _rebuild_kit whenever the choice changes).
func _build_class_card() -> void:
	_kit_card = _card()
	_class_title = MenuScreen.make_label("Class", &"CardTitle")
	_kit_card.add_child(_class_title)
	_class_row = Control.new()
	_class_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_card.add_child(_class_row)
	var classes := _classes()
	for i in classes.size():
		var button := _thumb_button(_class_group, classes[i].icon)
		button.position = Vector2(i * (THUMB + CLASS_GAP), 0)
		button.focus_entered.connect(_choose_class.bind(i))
		button.pressed.connect(_on_class_pressed.bind(i))
		_class_row.add_child(button)
		_class_buttons.append(button)
	_class_name = MenuScreen.make_label("", &"HeadingLabel")
	_kit_card.add_child(_class_name)
	_class_blurb = _clipped_label(&"BodyLabel")
	_kit_card.add_child(_class_blurb)
	_class_bonus = _clipped_label(&"MicroAccentLabel")
	_kit_card.add_child(_class_bonus)
	_kit_column = VBoxContainer.new()
	_kit_column.theme_type_variation = &"StackColumn"
	_kit_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_card.add_child(_kit_column)


# A 36×36 toggle thumb of [param group] showing [param texture] at 32 px (the body grid's and the class row's).
func _thumb_button(group: ButtonGroup, texture: Texture2D) -> Button:
	var thumb := Button.new()
	thumb.theme_type_variation = &"BodyThumb"
	thumb.toggle_mode = true
	thumb.button_group = group
	thumb.focus_mode = Control.FOCUS_ALL
	thumb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	thumb.custom_minimum_size = Vector2(THUMB, THUMB)
	thumb.size = Vector2(THUMB, THUMB)
	var picture := TextureRect.new()
	picture.texture = texture
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(2, 2)
	picture.size = Vector2(32, 32)
	thumb.add_child(picture)
	thumb.gui_input.connect(_on_entry_input.bind(thumb))
	return thumb


# The chosen class's kit (UI_DESIGN 29.2): EQUIPPED and IN THE BAG as two rows of 36×36 thumbs side by side, then
# SKILLS: one button per starting skill, then each active skill the worn kit grants with its item; every entry shows
# its tooltip on hover or focus.
func _rebuild_kit() -> void:
	for entry: Control in _kit_entries:
		Overlay.hide_tooltip(entry)
	_kit_entries.clear()
	for child: Node in _kit_column.get_children():
		_kit_column.remove_child(child)
		child.queue_free()
	var game := DB.config
	var hero_class := chosen_class()
	var kit := MenuText.kit_profile(game, "", hero_class)
	var thumbs := HBoxContainer.new()
	thumbs.theme_type_variation = &"GapRow"
	thumbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_column.add_child(thumbs)
	var worn := _thumb_column("Equipped", thumbs)
	for record: Dictionary in kit.equipment:
		var def := MenuText.kit_item(game, StringName(str(record.get("item", ""))), hero_class)
		if def != null:
			worn.add_child(_kit_thumb(def, 1, game))
	var bag := _thumb_column("In the bag", thumbs)
	for record: Dictionary in kit.bag:
		var def := MenuText.kit_item(game, StringName(str(record.get("item", ""))), hero_class)
		if def != null:
			bag.add_child(_kit_thumb(def, int(record.get("count", 1)), game))
	var skills := HFlowContainer.new()
	skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit_column.add_child(skills)
	var caption := MenuScreen.make_label("Skills", &"MicroLabel")
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skills.add_child(caption)
	if game != null:
		for skill: SkillDef in MenuText.kit_skills(game, hero_class):
			if skill != null:
				skills.add_child(_skill_entry(skill.display_name, skill))
	for item: ItemDef in MenuText.kit_equipped_items(game, hero_class):
		for skill: SkillDef in item.equippable().active_skills():
			skills.add_child(_skill_entry("%s (%s)" % [skill.display_name, item.display_name], skill))
	_link_focus()


# A captioned column ("Equipped", "In the bag") inside [param parent]; returns the row its thumbs go in.
func _thumb_column(caption: String, parent: Control) -> HBoxContainer:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	column.add_child(MenuScreen.make_label(caption, &"MicroLabel"))
	var row := HBoxContainer.new()
	row.theme_type_variation = &"StackRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	return row


# A 36×36 kit thumb of [param def] ([param count] for a stack) whose tooltip is the item's.
func _kit_thumb(def: ItemDef, count: int, game: GameConfig) -> SlotView:
	var slot := SlotView.new(&"ItemSlot")
	slot.custom_minimum_size = Vector2(THUMB, THUMB)
	slot.focus_mode = Control.FOCUS_ALL
	slot.item_icon = def.icon
	slot.count = count
	slot.rarity_color = _rarity_color(def, game)
	slot.tooltip_provider = _item_tip.bind(def, count)
	_add_kit_entry(slot, Callable(slot, &"show_tooltip"))
	return slot


func _card() -> Panel:
	var card := Panel.new()
	card.theme_type_variation = &"CardPanel"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	return card


func _centred(variation: StringName) -> Label:
	var label := MenuScreen.make_label("", variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_card.add_child(label)
	return label


# A one-line label that trims with an ellipsis rather than widening its card.
func _clipped_label(variation: StringName) -> Label:
	var label := MenuScreen.make_label("", variation)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


## A skill button of the kit: a 21-px row button whose tooltip is the skill's (on hover and on focus). No item is
## passed to the builder: a gear-granted or learned skill keeps its own cost (G11); only scrolls and wands cast at
## their item's cost.
func _skill_entry(text: String, skill: SkillDef) -> Button:
	var entry := Button.new()
	entry.theme_type_variation = &"ListRowCompact"
	entry.text = text
	entry.focus_mode = Control.FOCUS_ALL
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var reveal := _show_skill_tip.bind(entry, skill, null)
	entry.mouse_entered.connect(reveal.bind(false))
	entry.mouse_exited.connect(_hide_tip.bind(entry))
	_add_kit_entry(entry, reveal)
	return entry


## Registers a focusable kit entry: focus shows its tooltip at once, losing it hides the tooltip.
func _add_kit_entry(entry: Control, reveal: Callable) -> void:
	_kit_entries.append(entry)
	entry.focus_entered.connect(reveal.bind(true))
	entry.focus_exited.connect(_hide_tip.bind(entry))
	entry.gui_input.connect(_on_entry_input.bind(entry))
	if entry is SlotView:
		entry.focus_entered.connect(func() -> void: (entry as SlotView).selected = true)
		entry.focus_exited.connect(func() -> void: (entry as SlotView).selected = false)


func _link_focus() -> void:
	# The body grid, the class row and the kit sit between the dice and Ironman in the Tab order; the links into the
	# grid and the class row are set by _link_entrances (they follow the chosen body and class).
	var tab_order: Array[Control] = [_name_field, _dice, _ironman, _back, _create]
	for i in tab_order.size():
		var node := tab_order[i]
		if i + 1 < tab_order.size():
			node.focus_next = node.get_path_to(tab_order[i + 1])
		if i > 0:
			node.focus_previous = node.get_path_to(tab_order[i - 1])
	_name_field.focus_neighbor_right = _name_field.get_path_to(_dice)
	_dice.focus_neighbor_left = _dice.get_path_to(_name_field)
	_dice.focus_neighbor_right = _dice.get_path_to(_dice)
	_back.focus_neighbor_right = _back.get_path_to(_create)
	_create.focus_neighbor_left = _create.get_path_to(_back)
	_ironman.focus_neighbor_bottom = _ironman.get_path_to(_create)
	_back.focus_neighbor_top = _back.get_path_to(_ironman)
	_create.focus_neighbor_top = _create.get_path_to(_ironman)
	var count := _thumbs.size()
	for i in count:
		var thumb := _thumbs[i]
		var col := i % BODY_COLUMNS
		var up: Control = _name_field
		if i >= BODY_COLUMNS:
			up = _thumbs[i - BODY_COLUMNS]
		var down: Control = _ironman
		if i + BODY_COLUMNS < count:
			down = _thumbs[i + BODY_COLUMNS]
		thumb.focus_neighbor_left = thumb.get_path_to(_thumbs[i - 1] if col > 0 else thumb)
		if col < BODY_COLUMNS - 1 and i + 1 < count:
			thumb.focus_neighbor_right = thumb.get_path_to(_thumbs[i + 1])
		thumb.focus_neighbor_top = thumb.get_path_to(up)
		thumb.focus_neighbor_bottom = thumb.get_path_to(down)
		thumb.focus_previous = thumb.get_path_to(_dice)
	# The class row: Left and Right walk it (choosing as they go); Up goes to the name field, Down and Tab to the kit.
	var kit_first: Control = _kit_entries[0] if not _kit_entries.is_empty() else _ironman
	for i in _class_buttons.size():
		var button := _class_buttons[i]
		if i > 0:
			button.focus_neighbor_left = button.get_path_to(_class_buttons[i - 1])
		button.focus_neighbor_right = button.get_path_to(_class_buttons[i + 1] if i + 1 < _class_buttons.size()
				else button)
		button.focus_neighbor_top = button.get_path_to(_name_field)
		button.focus_neighbor_bottom = button.get_path_to(kit_first)
		button.focus_next = button.get_path_to(kit_first)
	# The kit: the thumbs (equipped, then the bag) and the skill buttons each walk Left and Right; Up from the thumbs
	# goes to the chosen class, Down to the first skill; Up from a skill to the first thumb, Down to Ironman.
	var thumbs: Array[Control] = []
	var skills: Array[Control] = []
	for entry: Control in _kit_entries:
		if entry is SlotView:
			thumbs.append(entry)
		else:
			skills.append(entry)
	for group: Array[Control] in [thumbs, skills]:
		for i in group.size():
			var entry := group[i]
			if i > 0:
				entry.focus_neighbor_left = entry.get_path_to(group[i - 1])
			entry.focus_neighbor_right = entry.get_path_to(group[i + 1] if i + 1 < group.size() else entry)
	var first_skill: Control = skills[0] if not skills.is_empty() else _ironman
	for entry: Control in thumbs:
		entry.focus_neighbor_bottom = entry.get_path_to(first_skill)
	for entry: Control in skills:
		entry.focus_neighbor_top = entry.get_path_to(thumbs[0] if not thumbs.is_empty() else entry)
		entry.focus_neighbor_bottom = entry.get_path_to(_ironman)
	for entry: Control in _kit_entries:
		entry.focus_next = entry.get_path_to(_ironman)
	_link_entrances()


## Points every way into the body grid and the class row from outside them at the chosen thumb and class: Down from the
## name field, Tab and Down from the dice, Up from Ironman, Left from the class row's first button, from the first
## thumb and from the first skill (the grid); Tab and Right from the grid's last column, Shift+Tab and Up from the kit
## (the class row). A thumb or a class button chooses when it takes the focus, so a link to a fixed one would silently
## change the choice; re-pointed whenever a choice changes. Without bodies or classes the links skip them.
func _link_entrances() -> void:
	var has_grid := not _thumbs.is_empty()
	var grid: Control = _name_field
	if has_grid:
		grid = _thumbs[clampi(_body_index, 0, _thumbs.size() - 1)]
	var kit_first: Control = _kit_entries[0] if not _kit_entries.is_empty() else null
	var row: Control = null
	if not _class_buttons.is_empty():
		row = _class_buttons[clampi(_class_index, 0, _class_buttons.size() - 1)]
	var after_grid: Control = row if row != null else (kit_first if kit_first != null else _ironman)
	_name_field.focus_neighbor_bottom = _name_field.get_path_to(grid if has_grid else _ironman)
	_dice.focus_neighbor_bottom = _dice.get_path_to(grid if has_grid else _ironman)
	_dice.focus_next = _dice.get_path_to(grid if has_grid else after_grid)
	_ironman.focus_neighbor_top = _ironman.get_path_to(grid)
	_ironman.focus_previous = _ironman.get_path_to(kit_first if kit_first != null else after_grid)
	for i in _thumbs.size():
		var thumb := _thumbs[i]
		thumb.focus_next = thumb.get_path_to(after_grid)
		var last_in_row := i % BODY_COLUMNS == BODY_COLUMNS - 1 or i + 1 == _thumbs.size()
		if last_in_row:
			thumb.focus_neighbor_right = thumb.get_path_to(after_grid if row != null or kit_first != null else thumb)
	if not _class_buttons.is_empty():
		_class_buttons[0].focus_neighbor_left = _class_buttons[0].get_path_to(grid if has_grid else _class_buttons[0])
		for button: Button in _class_buttons:
			button.focus_previous = button.get_path_to(grid if has_grid else _dice)
	var back_from_kit: Control = row if row != null else (grid if has_grid else _dice)
	var first_thumb_seen := false
	var first_skill_seen := false
	for entry: Control in _kit_entries:
		entry.focus_previous = entry.get_path_to(back_from_kit)
		if entry is SlotView:
			entry.focus_neighbor_top = entry.get_path_to(back_from_kit)
			if not first_thumb_seen:
				entry.focus_neighbor_left = entry.get_path_to(grid)
			first_thumb_seen = true
		else:
			if not first_skill_seen:
				entry.focus_neighbor_left = entry.get_path_to(grid)
			first_skill_seen = true


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _bodies() -> Array[BodyDef]:
	var out: Array[BodyDef] = []
	var game := DB.config
	if game != null:
		for body: BodyDef in game.bodies:
			if body != null:
				out.append(body)
	return out


func _classes() -> Array[HeroClassDef]:
	return HeroRules.offered(DB.config)


func _choose_body(index: int) -> void:
	var bodies := _bodies()
	if bodies.is_empty():
		return
	_body_index = clampi(index, 0, bodies.size() - 1)
	var body := bodies[_body_index]
	for i in _thumbs.size():
		_thumbs[i].set_pressed_no_signal(i == _body_index)
	_body_name.text = body.display_name
	_preview_name.text = body.display_name
	_race_line.text = MenuText.race_line(body.race)
	_race_specials.text = MenuText.race_specials(body.race)
	_refresh_preview()
	_link_entrances()
	if _body_index < _thumbs.size() and is_inside_tree():
		keep_in_view(_body_scroll, _thumbs[_body_index])


func _choose_class(index: int) -> void:
	var classes := _classes()
	if classes.is_empty():
		return
	var changed := clampi(index, 0, classes.size() - 1) != _class_index or _kit_entries.is_empty()
	_class_index = clampi(index, 0, classes.size() - 1)
	var hero_class := classes[_class_index]
	for i in _class_buttons.size():
		_class_buttons[i].set_pressed_no_signal(i == _class_index)
	_class_name.text = hero_class.display_name
	_class_blurb.text = hero_class.blurb
	_class_bonus.text = MenuText.class_line(hero_class)
	if changed:
		_rebuild_kit()
	else:
		_link_entrances()
	_refresh_preview()


# The preview (UI_DESIGN 29.2): the doll wears the chosen class's kit on the chosen body; HP, MP and the five
# attributes after the race and the class.
func _refresh_preview() -> void:
	var game := DB.config
	if game == null or _preview_vitals == null:
		return
	var bodies := _bodies()
	if not bodies.is_empty():
		_preview_doll.set_from_items(bodies[clampi(_body_index, 0, bodies.size() - 1)],
				MenuText.kit_equipped_items(game, chosen_class()))
	var values := MenuText.kit_stats(game, String(chosen_body_id()), chosen_class())
	var parts := PackedStringArray()
	for stat_def: StatDef in [game.stat_max_health, game.stat_max_mana]:
		if stat_def != null and values.has(stat_def):
			parts.append("%s %s" % [stat_def.short_name, UiFormat.number(float(values[stat_def]))])
	_preview_vitals.text = UiFormat.join(parts)
	_preview_attributes.text = MenuText.attributes_line(game, values)


func _validate() -> void:
	var feedback := MenuText.create_name_feedback(_name_field.text, SaveManager.check_name)
	_name_ok = bool(feedback["ok"])
	_show_line(str(feedback["text"]), StringName(feedback["tone"]))
	_counter.text = MenuText.name_counter(_name_field.text)
	var refused: bool = not _name_ok and feedback["tone"] == MenuText.TONE_DANGER
	_name_field.theme_type_variation = &"PixelLineEditError" if refused else &"PixelLineEdit"
	_create.disabled = not _name_ok
	_create.focus_mode = Control.FOCUS_ALL if _name_ok else Control.FOCUS_NONE


func _show_line(text: String, tone: StringName) -> void:
	_validation.text = text
	_validation.theme_type_variation = MenuText.tone_variation(tone)


func _layout_body_card() -> void:
	MenuScreen.place(_body_title, Vector2(8, 6), _body_title.get_combined_minimum_size())
	var grid_height := VISIBLE_ROWS * THUMB + (VISIBLE_ROWS - 1) * THUMB_GAP
	MenuScreen.place(_body_scroll, Vector2(8, 22), Vector2(232, grid_height))
	MenuScreen.place(_body_name, Vector2(8, 22 + grid_height + 6), Vector2(232, 15))
	MenuScreen.place(_race_line, Vector2(8, 22 + grid_height + 23), Vector2(232, 15))
	MenuScreen.place(_race_specials, Vector2(8, 22 + grid_height + 38), Vector2(232, 15))


func _layout_preview_card() -> void:
	MenuScreen.place(_preview_doll, Vector2(24, 8), Vector2(128, 128))
	MenuScreen.place(_preview_name, Vector2(0, 140), Vector2(176, 15))
	MenuScreen.place(_preview_vitals, Vector2(0, 157), Vector2(176, 15))
	MenuScreen.place(_preview_attributes, Vector2(0, 172), Vector2(176, 15))
	var badge := _preview_badge.get_combined_minimum_size()
	MenuScreen.place(_preview_badge, Vector2(floorf((176 - badge.x) / 2.0), 191), badge)


# The class card's insides (UI_DESIGN 29.2; [param width] is the card's: 456, or 320 at 800×450).
func _layout_class_card(width: int) -> void:
	var inner := width - 16
	MenuScreen.place(_class_title, Vector2(8, 6), _class_title.get_combined_minimum_size())
	var row_width := maxi(0, _class_buttons.size() * (THUMB + CLASS_GAP) - CLASS_GAP)
	MenuScreen.place(_class_row, Vector2(8, 22), Vector2(row_width, THUMB))
	MenuScreen.place(_class_name, Vector2(8, 61), Vector2(inner, 22))
	MenuScreen.place(_class_blurb, Vector2(8, 83), Vector2(inner, 15))
	MenuScreen.place(_class_bonus, Vector2(8, 99), Vector2(inner, 10))
	MenuScreen.place(_kit_column, Vector2(8, KIT_TOP), Vector2(inner, CARD_HEIGHT - KIT_TOP - 6))


func _item_tip(def: ItemDef, count: int) -> TooltipContent:
	if not item_tooltip.is_valid():
		return null
	var content: Variant = item_tooltip.call(def, null, count, ItemTooltips.CONTEXT_KIT, 0)
	return content as TooltipContent if content is TooltipContent else null


func _show_skill_tip(immediate: bool, entry: Control, skill: SkillDef, item: ItemDef) -> void:
	if not skill_tooltip.is_valid():
		return
	var content: Variant = skill_tooltip.call(skill, null, SkillTooltips.CONTEXT_KIT, item)
	if content is TooltipContent:
		Overlay.show_tooltip(entry, content as TooltipContent, immediate)


func _hide_tip(entry: Control) -> void:
	Overlay.hide_tooltip(entry)


func _rarity_color(def: ItemDef, game: GameConfig) -> Color:
	# ItemText (M14) owns the rule; until it answers, the same rule from content (gold for currency).
	var shared := ItemText.rarity_color(def, game)
	if shared.a > 0.0:
		return shared
	if def.is_currency:
		return UiPalette.GOLD
	if game != null and game.rarity != null:
		return game.rarity.color_for(def.rarity)
	return UiPalette.TEXT


# --- Events --------------------------------------------------------------------------------------------------------


func _on_name_changed(_text: String) -> void:
	_validate()


func _on_name_submitted(_text: String) -> void:
	create()


func _on_dice() -> void:
	_name_field.text = suggest_name()
	_name_field.caret_column = _name_field.text.length()
	_validate()


func _on_thumb_pressed(index: int) -> void:
	_choose_body(index)
	if index < _thumbs.size() and not _thumbs[index].has_focus():
		_thumbs[index].grab_focus()


func _on_class_pressed(index: int) -> void:
	_choose_class(index)
	if index < _class_buttons.size() and not _class_buttons[index].has_focus():
		_class_buttons[index].grab_focus()


## Enter on a body thumb, a class button or a kit entry creates the character (UI_DESIGN 4.5: Enter creates when the
## name is valid; an invalid name says why and takes the focus). The signal runs before the control's own input, so
## accepting the event keeps the thumb from re-choosing itself; its echo and release are taken too. Ironman, the dice
## and Back keep Enter.
func _on_entry_input(event: InputEvent, entry: Control) -> void:
	if not (event is InputEventKey) or not event.is_action(&"ui_accept", true):
		return
	entry.accept_event()
	if event.is_pressed() and not event.is_echo():
		create()


func _on_ironman_toggled(on: bool) -> void:
	_preview_badge.visible = on
	_create.text = "Create ironman character" if on else "Create character"
	_create.theme_type_variation = &"DangerButton" if on else &"PrimaryButton"
	layout()


## Addition: where a part of the screen sits (&"name", &"body_card", &"preview_card", &"kit_card" (the class card),
## &"class_row", &"kit", &"ironman", &"back", &"create"), in the screen's coordinates for the screen's own children and
## in the class card's for &"class_row" and &"kit" (tests: the regular and compact layouts of 4.5 and 29.2).
func part_rect(part: StringName) -> Rect2:
	var node: Control = null
	match part:
		&"name":
			node = _name_field
		&"body_card":
			node = _body_card
		&"preview_card":
			node = _preview_card
		&"kit_card":
			node = _kit_card
		&"class_row":
			node = _class_row
		&"kit":
			node = _kit_column
		&"ironman":
			node = _ironman_text
		&"back":
			node = _back
		&"create":
			node = _create
	return Rect2(node.position, node.size) if node != null else Rect2()


## Down in the name field goes to the chosen body (a one-line field has no use for it), so the arrows reach the grid.
func _on_name_field_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed(&"ui_down", false, true) \
			and _body_index < _thumbs.size():
		_name_field.accept_event()
		_thumbs[_body_index].grab_focus()
