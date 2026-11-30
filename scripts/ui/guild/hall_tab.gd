class_name HallTab
extends Control
## The Guild screen's Hall tab (UI_DESIGN 18.2; DECISIONS HL2 to HL9; ARCHITECTURE §25.5): the guild hall's rooms as a
## 2 × 2 grid of cards (each built once, no upkeep) and the chosen room's panel: what it does, what it would do for this
## guild today, and its cost against the treasury, with [Build Enter]. GuildScreen builds it, refreshes it with the
## selected profile and the save's shared rooms, places it in its content area, and opens the build dialog when it asks
## ([signal build_requested]). It reads the save and changes nothing.

## The player asked to build [param room_id] (Enter on a card, a double-click, the Build button).
signal build_requested(room_id: String)

## A room card's size, regular and compact (UI_DESIGN 18.2).
const CARD_SIZE := Vector2(264, 188)
const CARD_SIZE_COMPACT := Vector2(236, 162)
## The gap between cards.
const GAP := 8
## The panel's x inside the content block, regular and compact.
const PANEL_X := 544
const PANEL_X_COMPACT := 488
## The rows "for your guild today" lists at most (2 on a compact canvas, UI_DESIGN 18.2).
const MAX_ROWS := 3
const MAX_ROWS_COMPACT := 2
## The card's sub-line of a room not built yet, by effect.
const SUB_LINES := {
	HallRoomDef.Effect.KITCHEN: "FOR EVERY DUNGEON RUN",
	HallRoomDef.Effect.INFIRMARY: "FOR THE WOUNDED",
	HallRoomDef.Effect.VAULT: "SHARED BY EVERY PROFILE",
	HallRoomDef.Effect.YARD: "FOR THE MEMBERS AT HOME",
}

var _cards: Array[GuildRow] = []
var _card_parts: Array[Dictionary] = []
var _panel: Panel
var _panel_lines: VBoxContainer
var _build: PixelButton
var _unavailable: Label
var _profile: PlayerProfile
var _shared: Dictionary = {}
var _guild: GuildConfig
var _rules: HallRules
var _stash_used: int = 0
var _chosen: int = 0
var _compact: bool = false
var _area: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Panel.new()
	_panel.theme_type_variation = &"CardPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel_lines = VBoxContainer.new()
	_panel_lines.add_theme_constant_override(&"separation", 1)
	_panel_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_panel_lines)
	_build = MenuScreen.make_button("Build", &"PrimaryButton", "Enter")
	_build.confirmed.connect(_on_build_pressed)
	_panel.add_child(_build)
	_unavailable = MenuScreen.make_label("The hall is not available.", &"MutedLabel")
	_unavailable.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unavailable.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_unavailable)


## Shows [param rules]' rooms for [param profile] (the save's shared rooms [param shared], [param stash_used] slots of
## the stash in use) under [param guild].
func refresh(profile: PlayerProfile, shared: Dictionary, guild: GuildConfig, rules: HallRules,
		stash_used: int = 0) -> void:
	_profile = profile
	_shared = shared
	_guild = guild
	_rules = rules
	_stash_used = stash_used
	var count := rules.rooms.size() if rules != null else 0
	if _cards.size() != count:
		_rebuild_cards(count)
	_chosen = clampi(_chosen, 0, maxi(0, count - 1))
	for i: int in count:
		_fill_card(i)
	_fill_panel()
	_unavailable.visible = count == 0
	_panel.visible = count > 0
	if _area != Vector2.ZERO:
		place_panels(_area, _compact)


## Places the cards and the panel in an area of [param area] (the Guild's content block), compact on a small canvas.
func place_panels(area: Vector2, compact: bool) -> void:
	_area = area
	var changed := compact != _compact
	_compact = compact
	if changed:
		_fill_panel()
	var card_size := CARD_SIZE_COMPACT if compact else CARD_SIZE
	for i: int in _cards.size():
		_cards[i].custom_minimum_size = card_size
		var at := Vector2((card_size.x + GAP) * (i % 2), (card_size.y + GAP) * floorf(i / 2.0))
		MenuScreen.place(_cards[i], at, card_size)
		_place_card(i, card_size)
	var panel_x := float(PANEL_X_COMPACT if compact else PANEL_X)
	var panel_height := area.y if compact else minf(area.y, 384.0)
	var panel_size := Vector2(maxf(160.0, area.x - panel_x), panel_height)
	MenuScreen.place(_panel, Vector2(panel_x, 0), panel_size)
	MenuScreen.place(_panel_lines, Vector2(10, 8), Vector2(panel_size.x - 20, panel_size.y - 8 - 25 - 12))
	for line: Node in _panel_lines.get_children():
		(line as Control).custom_minimum_size.x = panel_size.x - 20
	MenuScreen.place(_build, Vector2(10, panel_size.y - 8 - 25), Vector2(panel_size.x - 20, 25))
	MenuScreen.place(_unavailable, Vector2.ZERO, area)


## Chooses the room [param index] (the panel follows); with [param focus] its card takes the focus.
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


## The chosen room's index.
func chosen_index() -> int:
	return _chosen


## The chosen room (null without rooms).
func chosen() -> HallRoomDef:
	if _rules == null or _chosen >= _rules.rooms.size():
		return null
	return _rules.rooms[_chosen]


## The card of room [param index] (the tab's focus), or null.
func card(index: int) -> GuildRow:
	return _cards[index] if index >= 0 and index < _cards.size() else null


## The texts of card [param index], in order (tests: the name, the state, the effect lines, the bottom row).
func card_texts(index: int) -> PackedStringArray:
	var out := PackedStringArray()
	if index < 0 or index >= _card_parts.size():
		return out
	for key: String in ["name", "state", "effect", "note", "left", "right"]:
		var label := _card_parts[index][key] as Label
		if label.visible and not label.text.is_empty():
			out.append(label.text)
	return out


## The panel's texts, in order (tests).
func panel_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_panel_lines, out)
	return out


## The Build button (hidden for a built room; disabled when the treasury is short).
func build_button() -> PixelButton:
	return _build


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
		row.activated.connect(_request.bind(i))
		row.gui_input.connect(_on_card_input.bind(i))
		add_child(row)
		var parts := {}
		var well := Panel.new()
		well.theme_type_variation = &"InsetPanel"
		row.put(well, Vector2.ZERO)
		parts["well"] = well
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.put(icon, Vector2.ZERO)
		parts["icon"] = icon
		parts["name"] = row.put(MenuScreen.make_label("", &"HeadingLabel"), Vector2.ZERO)
		parts["state"] = row.put(MenuScreen.make_label("", &"MicroLabel"), Vector2.ZERO)
		for key: String in ["effect", "note"]:
			var label := MenuScreen.make_label("", &"BodyLabel" if key == "effect" else &"MutedLabel")
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.max_lines_visible = 2
			label.clip_text = true
			parts[key] = row.put(label, Vector2.ZERO)
		parts["left"] = row.put(MenuScreen.make_label("ONCE · NO UPKEEP", &"MicroLabel"), Vector2.ZERO)
		var right := MenuScreen.make_label("", &"GoldHeadingLabel")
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
	MenuScreen.place(parts["name"], Vector2(text_x, 8 if _compact else 10), Vector2(card_size.x - text_x - 8, 22))
	var state := parts["state"] as Label
	MenuScreen.place(state, Vector2(text_x, 32 if _compact else 34), state.get_combined_minimum_size())
	var effect_y := 8 + well_side + 6
	MenuScreen.place(parts["effect"], Vector2(8, effect_y), Vector2(inner, 30))
	(parts["note"] as Label).visible = not _compact and not (parts["note"] as Label).text.is_empty()
	MenuScreen.place(parts["note"], Vector2(8, effect_y + 32), Vector2(inner, 30))
	var bottom := card_size.y - 8 - 22
	MenuScreen.place(parts["left"], Vector2(8, bottom + 6), Vector2(inner * 0.6, 11))
	var right := parts["right"] as Label
	var right_width := minf(inner * 0.6, right.get_combined_minimum_size().x)
	var right_y := bottom + (6 if right.theme_type_variation == &"MicroSuccessLabel" else 0)
	MenuScreen.place(right, Vector2(8 + inner - right_width, right_y), Vector2(right_width, 22))


func _fill_card(index: int) -> void:
	var room := _rules.rooms[index]
	var parts := _card_parts[index]
	(parts["icon"] as TextureRect).texture = room.icon if room != null else null
	(parts["name"] as Label).text = room.display_name if room != null else ""
	_cards[index].tooltip_text = room.description if room != null else ""
	var built := GuildHall.is_built(_profile, _shared, room)
	var state := parts["state"] as Label
	if built:
		state.text = "BUILT"
		state.theme_type_variation = &"BadgeOnline"
	else:
		state.text = str(SUB_LINES.get(room.effect, ""))
		state.theme_type_variation = &"MicroLabel"
	var lines := GuildText.room_card(room, _profile, _shared, _guild, _rules)
	(parts["effect"] as Label).text = lines[0] if lines.size() > 0 else ""
	(parts["note"] as Label).text = lines[1] if lines.size() > 1 else ""
	var right := parts["right"] as Label
	if built:
		right.text = GuildText.room_built_short(room, _profile, _shared)
		right.theme_type_variation = &"MicroSuccessLabel"
	else:
		right.text = str(maxi(0, room.cost))
		right.theme_type_variation = &"GoldHeadingLabel" if _profile != null and _profile.gold >= room.cost \
				else &"DimLabel"


# --- The room panel ------------------------------------------------------------------------------------------------


func _fill_panel() -> void:
	for child: Node in _panel_lines.get_children():
		child.queue_free()
		_panel_lines.remove_child(child)
	var room := chosen()
	if room == null:
		_build.visible = false
		return
	_panel_lines.add_child(_head(room))
	_section("WHAT IT DOES")
	var does := GuildText.room_rule(room, _profile, _rules)
	# A compact panel keeps the rule and drops its muted second line (UI_DESIGN 18.2).
	for i: int in (mini(1, does.size()) if _compact else does.size()):
		_line(does[i], &"BodyLabel" if i == 0 else &"MutedLabel")
	_section("FOR YOUR GUILD TODAY")
	_fill_today(room)
	_section("THE COST")
	var built := GuildHall.is_built(_profile, _shared, room)
	var cost := maxi(0, room.cost)
	var gold := _profile.gold if _profile != null else 0
	_pair("Once · no upkeep", str(cost), &"GoldLabel")
	if built:
		_line(GuildText.room_built_long(room, _profile, _shared), &"SuccessLabel")
	elif gold < cost:
		_line("Your treasury holds %d." % gold, &"DangerLabel")
	else:
		_pair("Treasury", "%d » %d" % [gold, gold - cost], &"GoldLabel")
	_build.visible = not built
	_build.text = "Build · %d" % cost
	_build.disabled = built or gold < cost


func _fill_today(room: HallRoomDef) -> void:
	match room.effect:
		HallRoomDef.Effect.KITCHEN:
			_line(GuildText.kitchen_today(room, _profile), &"BodyLabel")
		HallRoomDef.Effect.VAULT:
			var base := GuildHall.stash_slots(DB.config.limits, {}, null)
			if GuildHall.is_built(_profile, _shared, room):
				_line("The stash holds %d of %d." % [_stash_used, base + maxi(0, room.amount)], &"BodyLabel")
			else:
				_pair("The stash holds %d of %d." % [_stash_used, base], "» %d" % (base + maxi(0, room.amount)),
						&"GoldLabel")
		HallRoomDef.Effect.INFIRMARY:
			_fill_infirmary(room)
		HallRoomDef.Effect.YARD:
			_fill_yard(room)


func _fill_infirmary(room: HallRoomDef) -> void:
	if _profile == null or _profile.companions.is_empty():
		_line("Your guild has no members yet.", &"MutedLabel")
		return
	var shown := 0
	for member: CompanionRecord in _profile.companions:
		if member == null or not member.is_wounded() or shown >= _max_rows():
			continue
		var fee := Payroll.recovery_fee(member, _guild)
		var halved := Payroll.recovery_fee(member, _guild, maxi(0, room.amount))
		_member_row(member, GuildText.class_line(member, _guild), "recovery %d » %d" % [fee, halved], &"GoldLabel")
		shown += 1
	if shown == 0:
		_line("Nobody is wounded.", &"MutedLabel")


func _fill_yard(room: HallRoomDef) -> void:
	if _profile == null or _profile.companions.is_empty():
		_line("Your guild has no members yet.", &"MutedLabel")
		return
	var curve := DB.config.progression.level_curve if DB.config.progression != null else null
	var shown := 0
	var first: CompanionRecord = null
	var first_gain := 0
	for member: CompanionRecord in _profile.companions:
		if member == null or _profile.party_last.has(member.uid) or shown >= _max_rows():
			continue
		var gain := GuildHall.yard_gain(member, room, curve, _profile, _guild)
		if Payroll.leaves_at_payday(member, _guild):
			_member_row(member, GuildText.class_line(member, _guild), "LEAVING", &"DangerBadge")
		elif member.is_wounded():
			_member_row(member, GuildText.class_line(member, _guild), "WOUNDED", &"BadgePractice")
		elif not member.is_learning():
			_member_row(member, GuildText.class_line(member, _guild), "HOLDING", &"BadgePractice")
		elif gain <= 0:
			_member_row(member, GuildText.class_line(member, _guild), "AT %s'S LEVEL" % _profile.name.to_upper(),
					&"MicroDimLabel")
		else:
			_member_row(member, GuildText.class_line(member, _guild) + " · learning", "+%d XP a run" % gain,
					&"SuccessLabel")
			if first == null:
				first = member
				first_gain = gain
		shown += 1
	if shown == 0:
		_line("Everyone came on the last run: nobody is at home to train.", &"MutedLabel")
	elif first != null and curve != null:
		_line(GuildText.yard_forecast(first, first_gain, curve, _guild), &"MicroLabel")


func _head(room: HallRoomDef) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(40, 40)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = room.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(icon)
	MenuScreen.place(icon, Vector2(4, 4), Vector2(32, 32))
	row.add_child(well)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(MenuScreen.make_label(room.display_name, &"HeadingLabel"))
	names.add_child(MenuScreen.make_label("A room of the hall · built once", &"MutedLabel"))
	row.add_child(names)
	return row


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


func _member_row(member: CompanionRecord, line: String, right: String, variation: StringName) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	row.custom_minimum_size.y = 36
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait(member))
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(MenuScreen.make_label(member.name, &"BodyLabel"))
	var sub := MenuScreen.make_label(line, &"MicroLabel")
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(sub)
	row.add_child(names)
	var value := MenuScreen.make_label(right, variation)
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	_panel_lines.add_child(row)


func _portrait(member: CompanionRecord) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel" if member.is_wounded() else &"AllyFrame"
	well.custom_minimum_size = Vector2(34, 34)
	well.clip_contents = true
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var doll := DollView.new()
	doll.pixel_scale = 1
	doll.set_from_member(member, DB.config, DB.get_def)
	if member.is_wounded():
		doll.modulate.a = 0.5
	well.add_child(doll)
	MenuScreen.place(doll, ((Vector2(34, 34) - doll.custom_minimum_size) / 2.0).floor(), doll.custom_minimum_size)
	return well


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Label and not (child as Label).text.is_empty():
			out.append((child as Label).text)
		_collect_texts(child, out)


# --- Input ---------------------------------------------------------------------------------------------------------


func _on_card_input(event: InputEvent, index: int) -> void:
	if event.is_action_pressed(&"ui_accept", false, true):
		choose(index)
		_request(index)
		accept_event()


func _on_card_focused(index: int) -> void:
	if _chosen != index:
		choose(index)


func _on_build_pressed() -> void:
	_request(_chosen)


func _request(index: int) -> void:
	if _rules == null or index < 0 or index >= _rules.rooms.size():
		return
	var room := _rules.rooms[index]
	if GuildHall.is_built(_profile, _shared, room):
		return
	build_requested.emit(String(room.id))


func _max_rows() -> int:
	return MAX_ROWS_COMPACT if _compact else MAX_ROWS
