class_name PetsTab
extends Control
## The Guild screen's Pets tab (UI_DESIGN 24.3; DECISIONS PE4 to PE10; ARCHITECTURE §31.6): the hero's pets as cards in
## the Hall's 2 × 2 grid (in tamed order, the first free cell the How-to-tame card) and the chosen pet's panel: its
## kind and where it was tamed, its level and XP, what it does in the dungeon, its meal, its record, and [Release Del].
## GuildScreen builds it, refreshes it with the selected profile, places it in its content area, and opens the release
## dialog when it asks ([signal release_requested]). It reads the save and changes nothing.

## The player asked to release the pet [param uid] (Del, the Release button).
signal release_requested(uid: String)

## A card's size, regular and compact (the Hall's, UI_DESIGN 18.2, 24.3).
const CARD_SIZE := Vector2(264, 188)
const CARD_SIZE_COMPACT := Vector2(236, 162)
## The gap between cards.
const GAP := 8
## The empty panel's kinds: the columns and the gap between them.
const KIND_COLUMNS := 2
const KIND_GAP := 8
## The panel's x inside the content block, regular and compact.
const PANEL_X := 544
const PANEL_X_COMPACT := 488
## The How-to-tame card's lines (UI_DESIGN 24.3).
const HOW_TITLE := "How to tame"
const HOW_LINES: Array[String] = [
	"Feed %s one %s, standing next to it (Shift+T):",
	"· before it notices you: sneak up out of its sight;",
	"· or once it is at half its health.",
]

var _cards: Array[GuildRow] = []
var _card_parts: Array[Dictionary] = []
var _how: Panel
var _how_lines: VBoxContainer
var _panel: Panel
var _panel_lines: VBoxContainer
var _release: PixelButton
var _profile: PlayerProfile
var _rules: PetRules
var _hall: HallRules
var _chosen: int = 0
var _compact: bool = false
var _area: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_how = Panel.new()
	_how.theme_type_variation = &"RosterTileDashed"
	_how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_how)
	_how_lines = VBoxContainer.new()
	_how_lines.add_theme_constant_override(&"separation", 2)
	_how_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_how.add_child(_how_lines)
	_panel = Panel.new()
	_panel.theme_type_variation = &"CardPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel_lines = VBoxContainer.new()
	_panel_lines.add_theme_constant_override(&"separation", 1)
	_panel_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_panel_lines)
	_release = MenuScreen.make_button("Release", &"DangerButton", "Del")
	_release.confirmed.connect(request_release)
	_panel.add_child(_release)


## Shows [param profile]'s pets under [param rules] ([param hall]: the kitchen feeds them).
func refresh(profile: PlayerProfile, rules: PetRules, hall: HallRules) -> void:
	_profile = profile
	_rules = rules
	_hall = hall
	var count := profile.pets.size() if profile != null and rules != null else 0
	if _cards.size() != count:
		_rebuild_cards(count)
	_chosen = clampi(_chosen, 0, maxi(0, count - 1))
	for i: int in count:
		_fill_card(i)
	_fill_how()
	_fill_panel()
	if _area != Vector2.ZERO:
		place_panels(_area, _compact)


## Places the cards, the How-to-tame card and the panel in an area of [param area] (the Guild's content block),
## compact on a small canvas.
func place_panels(area: Vector2, compact: bool) -> void:
	_area = area
	var changed := compact != _compact
	_compact = compact
	if changed:
		_fill_panel()
	var card_size := CARD_SIZE_COMPACT if compact else CARD_SIZE
	for i: int in _cards.size():
		_cards[i].custom_minimum_size = card_size
		MenuScreen.place(_cards[i], _cell(i, card_size), card_size)
		_place_card(i, card_size)
	MenuScreen.place(_how, _cell(_cards.size(), card_size), card_size)
	MenuScreen.place(_how_lines, Vector2(8, 8), card_size - Vector2(16, 16))
	for line: Node in _how_lines.get_children():
		(line as Control).custom_minimum_size.x = card_size.x - 16
	var panel_x := float(PANEL_X_COMPACT if compact else PANEL_X)
	var panel_height := area.y if compact else minf(area.y, 384.0)
	var panel_size := Vector2(maxf(160.0, area.x - panel_x), panel_height)
	MenuScreen.place(_panel, Vector2(panel_x, 0), panel_size)
	MenuScreen.place(_panel_lines, Vector2(10, 8), Vector2(panel_size.x - 20, panel_size.y - 8 - 25 - 12))
	for line: Node in _panel_lines.get_children():
		(line as Control).custom_minimum_size.x = panel_size.x - 20
	MenuScreen.place(_release, Vector2(10, panel_size.y - 8 - 25), Vector2(panel_size.x - 20, 25))


## Chooses the pet [param index] (the panel follows); with [param focus] its card takes the focus.
func choose(index: int, focus: bool = false) -> void:
	if _cards.is_empty():
		return
	_chosen = clampi(index, 0, _cards.size() - 1)
	for i: int in _cards.size():
		_cards[i].set_pressed_no_signal(i == _chosen)
	_fill_panel()
	if _area != Vector2.ZERO:
		place_panels(_area, _compact)
	if focus and is_visible_in_tree():
		_cards[_chosen].grab_focus()


## The chosen pet's index.
func chosen_index() -> int:
	return _chosen


## The chosen pet (null without pets).
func chosen() -> PetRecord:
	if _profile == null or _chosen >= _profile.pets.size():
		return null
	return _profile.pets[_chosen]


## The card of pet [param index] (the tab's focus), or null.
func card(index: int) -> GuildRow:
	return _cards[index] if index >= 0 and index < _cards.size() else null


## The texts of card [param index], in order (tests: the name, the kind and level, the chip, the lines, the bottom).
func card_texts(index: int) -> PackedStringArray:
	var out := PackedStringArray()
	if index < 0 or index >= _card_parts.size():
		return out
	for key: String in ["name", "kind", "chip", "blurb", "note", "left", "right"]:
		var label := _card_parts[index][key] as Label
		if label.visible and not label.text.is_empty():
			out.append(label.text)
	return out


## The How-to-tame card's texts (tests; empty while it is hidden).
func how_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if _how.visible:
		_collect_texts(_how_lines, out)
	return out


## The panel's texts, in order (tests).
func panel_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_panel_lines, out)
	return out


## The Release button (hidden without pets).
func release_button() -> PixelButton:
	return _release


## Asks to release the chosen pet (Del, the button).
func request_release() -> void:
	var pet := chosen()
	if pet != null:
		release_requested.emit(pet.uid)


# The grid cell of card [param index]: the Hall's 2 × 2 order.
func _cell(index: int, card_size: Vector2) -> Vector2:
	return Vector2((card_size.x + GAP) * (index % 2), (card_size.y + GAP) * floorf(index / 2.0))


# --- Building the cards --------------------------------------------------------------------------------------------


func _rebuild_cards(count: int) -> void:
	for old: GuildRow in _cards:
		old.queue_free()
	_cards.clear()
	_card_parts.clear()
	for i: int in count:
		var row := GuildRow.new(&"ApplicantCard", CARD_SIZE)
		row.key = str(i)
		row.pressed.connect(choose.bind(i, false))
		row.focus_entered.connect(_on_card_focused.bind(i))
		add_child(row)
		var parts := {}
		var well := Panel.new()
		well.theme_type_variation = &"AllyFrame"
		row.put(well, Vector2.ZERO)
		parts["well"] = well
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.put(icon, Vector2.ZERO)
		parts["icon"] = icon
		parts["name"] = row.put(MenuScreen.make_label("", &"HeadingLabel"), Vector2.ZERO)
		parts["kind"] = row.put(MenuScreen.make_label("", &"BodyLabel"), Vector2.ZERO)
		parts["chip"] = row.put(MenuScreen.make_label("", &"AllyBadge"), Vector2.ZERO)
		for key: String in ["blurb", "note"]:
			var label := MenuScreen.make_label("", &"BodyLabel" if key == "blurb" else &"MutedLabel")
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.max_lines_visible = 2
			label.clip_text = true
			parts[key] = row.put(label, Vector2.ZERO)
		parts["left"] = row.put(MenuScreen.make_label("", &"MicroLabel"), Vector2.ZERO)
		var right := MenuScreen.make_label("", &"MicroLabel")
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		parts["right"] = row.put(right, Vector2.ZERO)
		_cards.append(row)
		_card_parts.append(parts)
	choose(_chosen)


func _place_card(index: int, card_size: Vector2) -> void:
	var parts := _card_parts[index]
	var inner := card_size.x - 16
	var well_side := 48.0 if _compact else 64.0
	MenuScreen.place(parts["well"], Vector2(8, 8), Vector2(well_side, well_side))
	MenuScreen.place(parts["icon"], Vector2(8, 8), Vector2(well_side, well_side))
	var text_x := 8 + well_side + 8
	var text_w := card_size.x - text_x - 8
	MenuScreen.place(parts["name"], Vector2(text_x, 8 if _compact else 10), Vector2(text_w, 22))
	MenuScreen.place(parts["kind"], Vector2(text_x, 30 if _compact else 32), Vector2(text_w, 15))
	var chip := parts["chip"] as Label
	MenuScreen.place(chip, Vector2(text_x, 46 if _compact else 50), chip.get_combined_minimum_size())
	var blurb_y := 8 + well_side + 6
	MenuScreen.place(parts["blurb"], Vector2(8, blurb_y), Vector2(inner, 30))
	# The compact card has room for the numbers too (blurb and note end at 124 of 162).
	MenuScreen.place(parts["note"], Vector2(8, blurb_y + 32), Vector2(inner, 30))
	var bottom := card_size.y - 8 - 11
	MenuScreen.place(parts["left"], Vector2(8, bottom), Vector2(inner * 0.7, 11))
	var right := parts["right"] as Label
	var right_width := minf(inner * 0.4, right.get_combined_minimum_size().x)
	MenuScreen.place(right, Vector2(8 + inner - right_width, bottom), Vector2(right_width, 11))


func _fill_card(index: int) -> void:
	var pet := _profile.pets[index]
	var species := _rules.species_def(StringName(pet.species_id))
	var parts := _card_parts[index]
	var icon := parts["icon"] as TextureRect
	icon.texture = species.template.texture if species != null and species.template != null else null
	var wounded := pet.is_wounded()
	icon.modulate = Color(1, 1, 1, 0.55) if wounded else Color.WHITE
	(parts["well"] as Panel).theme_type_variation = &"InsetPanel" if wounded else &"AllyFrame"
	(parts["name"] as Label).text = pet.name
	(parts["kind"] as Label).text = "%s · level %d" % [PetOps.species_name(_rules, pet.species_id), pet.level]
	var chip := parts["chip"] as Label
	if wounded:
		chip.text = "WOUNDED"
		chip.theme_type_variation = &"BadgePractice"
	elif _profile.pet_last == pet.uid:
		chip.text = "LAST PET"
		chip.theme_type_variation = &"AllyBadge"
	else:
		chip.text = ""
	chip.visible = not chip.text.is_empty()
	(parts["blurb"] as Label).text = species.blurb if species != null else ""
	(parts["note"] as Label).text = "Ran home hurt. Sits out the next run, then it is ready." if wounded \
			else GuildText.pet_numbers(pet, species)
	(parts["left"] as Label).text = GuildText.pet_record_line(pet)
	var right := parts["right"] as Label
	right.text = "SITS OUT" if wounded else "READY"
	right.theme_type_variation = &"MicroWarningLabel" if wounded else &"MicroLabel"
	_cards[index].tooltip_text = species.description if species != null else ""


func _fill_how() -> void:
	for child: Node in _how_lines.get_children():
		child.queue_free()
		_how_lines.remove_child(child)
	var kept := _profile.pets.size() if _profile != null else 0
	var keep := _rules.keep if _rules != null else 0
	_how.visible = _rules != null and kept < keep
	if not _how.visible:
		return
	_how_lines.add_child(MenuScreen.make_label(HOW_TITLE, &"HeadingLabel"))
	(_how_lines.get_child(0) as Label).modulate = Color(1, 1, 1, 0.7)
	for i: int in HOW_LINES.size():
		var text := HOW_LINES[i] % [_rules.tameable_text(), _rules.food_name()] if i == 0 else HOW_LINES[i]
		var label := MenuScreen.make_label(text, &"BodyLabel" if i == 0 else &"MutedLabel")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_how_lines.add_child(label)
	var room := keep - kept
	var foot := "YOU KEEP %d PETS · RELEASE ONE TO TAME ANOTHER" % keep if room <= 0 \
			else ("ROOM FOR %d MORE" % room if kept > 0 else "YOU CAN KEEP %d PETS" % keep)
	var foot_label := MenuScreen.make_label(foot, &"MicroDimLabel")
	foot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_how_lines.add_child(foot_label)


# --- The pet panel -------------------------------------------------------------------------------------------------


func _fill_panel() -> void:
	for child: Node in _panel_lines.get_children():
		child.queue_free()
		_panel_lines.remove_child(child)
	var pet := chosen()
	_release.visible = pet != null
	if _rules == null:
		_line("Pets are not available.", &"MutedLabel")
		return
	if pet == null:
		_line("No pets yet.", &"MutedLabel")
		_panel_lines.add_child(_kinds_grid())
		return
	var species := _rules.species_def(StringName(pet.species_id))
	_panel_lines.add_child(_head(pet, species))
	var curve := DB.config.progression.level_curve if DB.config != null and DB.config.progression != null else null
	# Milestone 22 step 6 (DECISIONS LV28): up to the hero's level under level rules (PetRules.max_level without).
	var owner_level := PetProgress.owner_cap(DB.config, _profile.level if _profile != null else 1)
	var cap := PetProgress.cap_of(curve, _rules, owner_level)
	var capped := pet.level >= cap
	_section("LEVEL %d · UP TO %d" % [pet.level, cap])
	if capped:
		_line("Fully grown.", &"MutedLabel")
	else:
		var needed := curve.xp_for_next(pet.level) if curve != null else 0
		_line("XP %d/%d" % [pet.xp, needed], &"XpLabel")
		if not _compact:
			_line(GuildText.pet_growth_line(species), &"MutedLabel")
	_section("IN THE DUNGEON")
	var hp := 0.0
	var attack := 0.0
	if species != null:
		hp = GuildText.pet_hp(pet, species)
		attack = GuildText.pet_hit(pet, species)
	_pair("HP", "%d" % roundi(hp), &"BodyLabel")
	var skill := species.template.basic_skill if species != null and species.template != null else null
	# Milestone 22 step 6 (DECISIONS LV28): under level rules what its attack hits for, a minion of its level.
	var attack_text := ("hits %d" if DB.config != null and DB.config.levels != null else "+%d") % roundi(attack)
	_pair("Attack", "%s · %s" % [attack_text, skill.display_name if skill != null else "-"], &"BodyLabel")
	if not _compact:
		_pair("Orders and stances", "as a member", &"MutedLabel")
		_pair("Party slot", "none: it comes beside them", &"MutedLabel")
	_pair("Each run it comes", "1 %s" % _rules.food_name(), &"BodyLabel")
	if PetOps.meal_source(_profile, _rules, _hall) == PetOps.MEAL_KITCHEN:
		_line("The kitchen is built: it feeds %s for nothing." % pet.name, &"AllyLabel")
	# The record fits the compact panel too (it runs to the content's bottom); only the growth line and the two
	# "as a member" rows give way there.
	_section("RECORD")
	_pair("Runs", str(int(pet.record.get("runs", 0))), &"BodyLabel")
	_pair("Kills", str(int(pet.record.get("kills", 0))), &"BodyLabel")
	_pair("Falls", str(int(pet.record.get("falls", 0))), &"BodyLabel")


func _head(pet: PetRecord, species: PetSpeciesDef) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_tile_well(species, 40))
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(MenuScreen.make_label(pet.name, &"HeadingLabel"))
	var line := MenuScreen.make_label(GuildText.pet_tamed_line(pet, _rules), &"MutedLabel")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(line)
	row.add_child(names)
	return row


# The tameable kinds of the empty panel, two to a row (tile and name, the blurb as the tooltip): one kind a row with its
# blurb no longer fits the panel since the kinds grew past the design's three.
func _kinds_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = KIND_COLUMNS
	grid.add_theme_constant_override(&"h_separation", KIND_GAP)
	grid.add_theme_constant_override(&"v_separation", 2)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for kind: PetSpeciesDef in _rules.species:
		if kind != null:
			grid.add_child(_kind_cell(kind))
	return grid


func _kind_cell(kind: PetSpeciesDef) -> Control:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override(&"separation", 6)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.tooltip_text = kind.blurb
	cell.add_child(_tile_well(kind, 34))
	var label := MenuScreen.make_label(PetOps.species_name(_rules, String(kind.id)), &"BodyLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.add_child(label)
	return cell


func _tile_well(species: PetSpeciesDef, side: int) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"AllyFrame"
	well.custom_minimum_size = Vector2(side, side)
	# Square beside a taller caption (the head's tamed line wraps): the row would stretch it.
	well.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = species.template.texture if species != null and species.template != null else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(icon)
	var inset := floorf((side - 32) / 2.0)
	MenuScreen.place(icon, Vector2(inset, inset), Vector2(32, 32))
	return well


func _section(text: String) -> void:
	_panel_lines.add_child(MenuScreen.make_label(text, &"SectionHeader"))


func _line(text: String, variation: StringName) -> void:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_lines.add_child(label)


func _pair(left: String, right: String, variation: StringName) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := MenuScreen.make_label(left, &"BodyLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	row.add_child(MenuScreen.make_label(right, variation))
	_panel_lines.add_child(row)


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Label and not (child as Label).text.is_empty():
			out.append((child as Label).text)
		_collect_texts(child, out)


func _on_card_focused(index: int) -> void:
	if _chosen != index:
		choose(index)
