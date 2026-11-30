class_name MemberPage
extends CharacterTab
## A guild member's pages in the Character window (UI_DESIGN 13.13; DECISIONS GU26; ARCHITECTURE §20.8, M20), shown in
## place of the hero's tabs when the party strip chooses a member; the window's four tabs read "Gear · I", "Stats · C",
## "Skills · S" and "Orders".
## - Gear: **changed** (DECISIONS BG6; UI_DESIGN 37.3): a MemberGearPage, the Bag tab's layout for the member (its
##   slots with their icons around its doll, the hero's bag beside them, drag and drop, the stat strip's preview); each
##   equip or take-off is still one of the hero's turns and needs the member next to the hero. This page shows it in
##   place of its own column and passes it the window's keys.
## - Stats: the member's live stats, read-only (UI_DESIGN 29.1: the five attributes with their effects, the derived
##   values, the resistances), with its focus and the attribute its next point goes to.
## - Skills: **changed** (DECISIONS MS1 to MS3, MS7; UI_DESIGN 38.1): a MemberSkillBook, the hero's Skills tab for the
##   member (icons, state chips, the level each skill is learned at, tooltips with the member's numbers and when it
##   casts the skill on its own); Enter, a double click or the row's menu asks the member to cast the skill (free,
##   RunSession.request_cast; an aimed skill opens the orders menu's target page, OrdersMenu.open_cast).
## - Orders: its current order and target, and the orders menu's keys.

## Proposed: the content column's width.
const WIDTH := 376.0
## Proposed: a row's height.
const ROW_HEIGHT := 19.0
## Addition (2026-11-14, DECISIONS UL15): the gap kept between the page's lists and the window's footer line.
const FOOTER_GAP := 4.0
## Proposed (DECISIONS GU21): what each stance means, for the Orders page.
const STANCE_LINES := {
	Enums.Stance.DEFENSIVE: "Stance: Defensive. It fights what comes within 2 cells of the party, or what hit one of you.",
	Enums.Stance.AGGRESSIVE: "Stance: Aggressive. It fights any enemy it knows of within 6 cells.",
	Enums.Stance.PASSIVE: "Stance: Passive. It only fights back an adjacent enemy that hit it.",
}

## The member shown (entity id).
var member_id: int = 0
## The page shown: &"bag" (Gear), &"stats", &"skills" or &"stash" (Orders), the window's tab keys.
var page: StringName = &"bag"

var _scroll: ScrollContainer
var _column: VBoxContainer
var _gear: MemberGearPage
var _book: MemberSkillBook


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_bottom = -(GameWindow.FOOTER_HEIGHT + FOOTER_GAP)
	add_child(_scroll)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", 2)
	_column.custom_minimum_size = Vector2(WIDTH, 0)
	_scroll.add_child(_column)
	_gear = MemberGearPage.new()
	_gear.name = "MemberGear"
	_gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gear.visible = false
	add_child(_gear)
	_book = MemberSkillBook.new()
	_book.name = "MemberSkills"
	_book.interactive = true
	_book.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 2026-11-14 (DECISIONS UL15, the user's word): the book ends above the window's footer (its hint line) and a 4-px
	# gap, as the hero's Skills tab's list does; a long book scrolled under the hint before.
	_book.offset_bottom = -(GameWindow.FOOTER_HEIGHT + FOOTER_GAP)
	_book.visible = false
	_book.tooltip_placer = _place_tooltip
	_book.cast_asked.connect(_on_cast_asked)
	_book.request_cancelled.connect(_on_request_cancelled)
	add_child(_book)


## Binds the page and its Gear page to the run.
func bind(context: DungeonContext) -> void:
	ctx = context
	_gear.bind(context)


## Shows [param id]'s [param page_key] page.
func show_member(id: int, page_key: StringName) -> void:
	member_id = id
	page = page_key
	_gear.window = window
	var gear_shown := page == &"bag"
	var book_shown := page == &"skills"
	if _gear.visible and not gear_shown:
		_gear.on_hidden()
	if _book.visible and not book_shown:
		_book.hide_tooltips()
	_gear.visible = gear_shown
	_book.visible = book_shown
	_scroll.visible = not gear_shown and not book_shown
	if gear_shown:
		_gear.show_member(id)
	refresh()


## The member shown, or null.
func member() -> Entity:
	var run := run_session()
	return run.party.member_by_id(member_id) if run != null and run.party != null else null


## Addition (DECISIONS BG6): the Gear page (tests, captures).
func gear_page() -> MemberGearPage:
	return _gear


## Addition (DECISIONS MS1): the Skills page's book (tests, captures).
func skill_book() -> MemberSkillBook:
	return _book


## Addition: the texts of the page's labels in order (tests); on the Gear page, the Gear page's; on the Skills page
## (MS1), the book's.
func texts() -> PackedStringArray:
	if page == &"bag":
		return _gear.texts()
	if page == &"skills":
		return _book.texts()
	var out := PackedStringArray()
	for node: Node in _column.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func refresh() -> void:
	if page == &"bag":
		_gear.window = window
		_gear.refresh()
		return
	if page == &"skills":
		_refresh_book()
		return
	for child: Node in _column.get_children():
		child.queue_free()
	var e := member()
	if e == null:
		return
	match page:
		&"stats":
			_build_stats(e)
		&"stash":
			_build_orders(e)


func handle_input(event: InputEvent) -> bool:
	if page == &"bag":
		return _gear.handle_input(event)
	if page == &"skills":
		var action := DungeonWindow.action_of(event)
		if action == &"":
			return false
		if _book.handle_action(action):
			return true
		return DungeonWindow.direction_of(action) != Vector2i.ZERO
	return false


func footers() -> PackedStringArray:
	if page == &"bag":
		return _gear.footers()
	if page == &"skills":
		var keys := "%s ASK TO CAST · [ ] MEMBER · O ORDERS" % DungeonWindow.key_text(&"confirm", "ENTER")
		return PackedStringArray([keys, MemberSkillBook.FOOTER_MOUSE])
	return PackedStringArray(["[ ] MEMBER · O ORDERS", ""])


func save_state() -> Dictionary:
	return _gear.save_state() if page == &"bag" else {}


func restore_state(state: Dictionary) -> void:
	if page == &"bag":
		_gear.restore_state(state)


func on_focus_changed() -> void:
	if page == &"bag":
		_gear.on_focus_changed()
	elif page == &"skills":
		_book.set_cursor_visible(has_keyboard())


func on_hidden() -> void:
	_gear.on_hidden()
	_book.hide_tooltips()


func opening_sections() -> Array:
	if page == &"bag":
		return _gear.opening_sections()
	return super()


func _build_stats(e: Entity) -> void:
	var run := run_session()
	var record := run.party.record_of(e)
	var archetype := run.party.archetype_of(e)
	_heading("%s · %s · LEVEL %d" % [e.member_name.to_upper(), archetype.display_name.to_upper() if archetype != null
			else "", record.level if record != null else 1])
	_pair("Health", "%s / %s" % [UiFormat.number(e.stats.hp.current), UiFormat.number(e.stats.hp.maximum())],
			&"BodyLabel", &"max_health")
	_pair("Mana", "%s / %s" % [UiFormat.number(e.stats.mana.current), UiFormat.number(e.stats.mana.maximum())],
			&"BodyLabel", &"max_mana")
	# UI_DESIGN 29.1: the member sheet reads the Stats tab's rows read-only (no steppers, no points row): the five
	# attributes with their effects, the derived values and the resistances.
	_heading("ATTRIBUTES")
	for attribute: StringName in StatTooltips.ATTRIBUTES:
		var def := StatTooltips.attribute_def(run, attribute)
		_pair("%s %s" % [StatTooltips.attribute_name(run, attribute), UiFormat.number(StatTooltips.value_of(e, def))],
				StatTooltips.effect_text(StatTooltips.effect_parts_of(e, attribute)), &"BodyLabel", attribute)
	_heading("DERIVED")
	for key: StringName in StatTooltips.LEFT_DERIVED + StatTooltips.RIGHT_DERIVED:
		if key == StatTooltips.DERIVED_MAX_HEALTH or key == StatTooltips.DERIVED_MAX_MANA:
			continue
		var text := StatTooltips.derived_text_of(run, e, key)
		_pair(StatTooltips.derived_name(key), text, &"DimLabel" if text == "-" else &"BodyLabel", key)
	_heading("RESISTS")
	_resists(e)
	if record != null and archetype != null:
		var focus := archetype.focus(record.focus_id)
		var next := PointAllocator.next_attribute(focus, PointAllocator.points_of(record))
		_line("FOCUS %s · %s · NEXT POINT: %s" % [focus.display_name.to_upper() if focus != null else "",
				focus.ratio_text() if focus != null else "", String(next).to_upper()], &"MicroLabel")
		var curve := run.game.progression.level_curve if run.game.progression != null else null
		if curve != null:
			_line("XP %d / %d" % [record.xp, curve.xp_for_next(record.level)], &"MicroLabel")


# The Skills page (MS1): the member's book, its cursor shown while the window has the keyboard.
func _refresh_book() -> void:
	var e := member()
	var run := run_session()
	if e == null or run == null or run.party == null:
		return
	var record := run.party.record_of(e)
	_book.show_member(e, run.party.archetype_of(e), record.level if record != null else 1, run)
	_book.set_cursor_visible(has_keyboard())


# MS5: a self skill is asked at once; an aimed one opens the orders menu on its target page.
func _on_cast_asked(skill: SkillDef, source: Control) -> void:
	var run := run_session()
	var e := member()
	if run == null or e == null or ctx == null:
		return
	if MemberSkills.kind_of(skill) != MemberSkills.KIND_SELF:
		var menu := OrdersMenu.open_cast(ctx, e.id, skill)
		if menu != null:
			menu.closed.connect(refresh)
		return
	var reason := run.request_cast(e.id, skill)
	if not reason.is_empty():
		ctx.toast(reason, &"danger")
		if source != null and is_instance_valid(source):
			UiMotion.shake(source)
		return
	ctx.log_ui(MemberSkills.asked_line(run, e, skill, null), &"info")
	refresh()


func _on_request_cancelled() -> void:
	var run := run_session()
	var e := member()
	if run == null or e == null or ctx == null:
		return
	var reason := run.cancel_request(e.id)
	if not reason.is_empty():
		ctx.toast(reason, &"danger")
		return
	ctx.log_ui(MemberSkills.cancelled_line(e), &"info")
	refresh()


func _place_tooltip(content: TooltipContent) -> TooltipContent:
	return window.placed(content) if window != null else content


func _build_orders(e: Entity) -> void:
	var run := run_session()
	var orders := run.party.orders
	var order := orders.order_of(e.id)
	var text := OrdersMenu.order_line(run, e.id, order, orders.target_of(e.id))
	_heading("ORDERS · %s" % e.member_name.to_upper())
	_line(text)
	_line(STANCE_LINES.get(orders.stance_of(e.id), STANCE_LINES[Enums.Stance.DEFENSIVE]), &"DimLabel")
	var threshold := e.companion.potion_threshold() if e.companion != null else 0.35
	_line("Drinks a belt potion at %d %% HP or below." % roundi(threshold * 100.0), &"DimLabel")
	var slot := run.party.slot_of(e) + 1
	_line("O, THEN %d AND A LETTER: F FOLLOW · H HOLD · A ATTACK · R REGROUP · TAB STANCE" % slot, &"MicroLabel")


func _heading(text: String) -> void:
	var label := MenuScreen.make_label(text, &"MicroBoldLabel")
	_column.add_child(label)


func _line(text: String, variation: StringName = &"BodyLabel") -> void:
	_column.add_child(_wrapped(text, variation))


func _wrapped(text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 8.0, 0)
	return label


## Amended (DECISIONS UL3 as amended, the user's second list): with a Stats-tab [param key] the row starts with its
## stat's icon and names it in the stat's colour.
func _pair(left: String, right: String, variation: StringName = &"BodyLabel", key: StringName = &"") -> void:
	var row := HBoxContainer.new()
	var stat_id := StatIcons.stat_of_key(key)
	var picture := StatIcons.rect(StatIcons.of_stat(stat_id)) if stat_id != &"" else null
	if picture != null:
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(picture)
	var name_label := MenuScreen.make_label(left, variation)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if stat_id != &"" and variation != &"DimLabel":
		name_label.add_theme_color_override(&"font_color", UiPalette.stat(stat_id))
	row.add_child(name_label)
	row.add_child(MenuScreen.make_label(right, variation))
	_column.add_child(row)


# DECISIONS UL3 as amended: the resistances, each element behind its icon, a resistance in its element's colour (0
# muted, a weakness in danger), in a flow that wraps at the page's width.
func _resists(e: Entity) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Dictionary in StatTooltips.resist_line(e):
		var value := float(entry["value"])
		var label := MenuScreen.make_label("%s %s" % [entry["short"], StatTooltips.resist_value_text(value)],
				&"MicroLabel" if is_zero_approx(value) else (&"MicroDangerLabel" if value < 0.0 else &"MicroBoldLabel"))
		var element := entry["element"] as ElementDef
		if value > 0.0 and element != null:
			label.add_theme_color_override(&"font_color", UiPalette.element_text(element.id))
		flow.add_child(_with_icon(label, StatIcons.of_element(element.id) if element != null else ""))
	_column.add_child(flow)


# [param label] behind the stat icon [param icon_name] in a GapRow (the label alone without the icon). DD's Market
# screen held this helper (MarketScreen.with_icon) until BE phase A2 removed the Market.
static func _with_icon(label: Label, icon_name: String) -> Control:
	var picture := StatIcons.rect(icon_name)
	if picture == null:
		return label
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row
