class_name EncounterWindow
extends RefCounted
## The encounter window (UI_DESIGN 25.2; DECISIONS EN7, EN21; ARCHITECTURE §32.7): the modal dialog a bump, a click or
## [e] opens beside an encounter's prop, built on the Overlay's dialogs (4.25: the grace, Esc, focus) from
## RunQueries.encounter_view. Opening it is free; its act validates first, shows a refusal inline and keeps the window
## open, else closes it and submits the EncounterAction (one turn). The view never changes the run itself.

## Emitted once when the window's dialog closes (by an act, Leave or Esc).
signal closed

## The window's width (UI_DESIGN 25.2).
const WIDTH := 408
## The window's width at 800×450.
const WIDTH_COMPACT := 376
## The story's line limit at 800×450.
const COMPACT_STORY_LINES := 3
## The section headers by kind.
const HEADERS := {
	Enums.EncounterKind.PRISONER: "THE PRISONER", Enums.EncounterKind.MERCHANT: "WARES",
	Enums.EncounterKind.FOUNTAIN: "THE WATER", Enums.EncounterKind.ALTAR: "THE OFFERING",
}
## The prisoner's promise line.
const PRISONER_NOTE := "WAITS AMONG YOUR APPLICANTS AT A SAVED LEAVE · GRATEFUL: WAGE -25 %"
## The fountain's gift.
const FOUNTAIN_HEAL := "Restores your health and mana in full."
## The fountain's price.
const FOUNTAIN_CURSE := "Then: Cursed, -2 Attack until the run ends. A cleanse lifts it."
## The altar's price: the HP.
const ALTAR_COST := "Costs %d HP"
## The altar's share line: the percent, the max HP, the hero's HP.
const ALTAR_SHARE := " · %d %% of your %d HP. You have %d."
## The merchant's purse header.
const PURSE_TEXT := "YOU CARRY %d GOLD"
## The Leave button's id (Esc).
const LEAVE_ID := &"leave"
## The act button's id (Enter).
const ACT_ID := &"act"
## The prefix of the merchant's Buy buttons' ids ("buy_0").
const BUY_PREFIX := "buy_"

## The dialog on screen (null once closed).
var dialog: GameDialog = null
## The prop's entity id.
var target_id: int = 0

var _run: RunSession = null
var _submit: Callable = Callable()
var _view: Dictionary = {}


## Opens the window of the prop [param p_target_id] in [param run]; [param submit] receives the EncounterAction to
## request ([code]func(action: Action) -> void[/code]). Null when the prop is no encounter's or is used up.
static func open(run: RunSession, p_target_id: int, submit: Callable) -> EncounterWindow:
	if run == null or run.queries == null:
		return null
	var view := run.queries.encounter_view(p_target_id)
	if view.is_empty() or bool(view.get("used", false)):
		return null
	var window := EncounterWindow.new()
	window._run = run
	window._submit = submit
	window._view = view
	window.target_id = p_target_id
	window.dialog = Overlay.dialog(window._spec())
	# Milestone 21 step 2 (UI_DESIGN 33.3): the dialog pops (the frame), then the encounter's picture drops in, the text
	# and the choice buttons follow.
	UiMotion.open_staged(window.dialog, [], window.dialog.opening_sections(), [], UiOpening.CAP_WINDOW, true)
	window.dialog.closed.connect(window._on_closed)
	return window


## True while the dialog is on screen.
func is_open() -> bool:
	return dialog != null and is_instance_valid(dialog) and dialog.is_inside_tree() and not dialog.is_queued_for_deletion()


## Does the act ([param choice]: the merchant's ware index): "" after the window closed and the EncounterAction was
## submitted, else the reason, shown inline over the buttons with the window kept open.
func act(choice: int = 0) -> String:
	if not is_open():
		return Encounters.NOWHERE_REASON
	var prop := _run.registry.get_entity(target_id) if _run != null and _run.registry != null else null
	var reason := Encounters.reason(_run, prop, choice)
	if not reason.is_empty():
		dialog.set_error(reason)
		return reason
	dialog.close(ACT_ID)
	if _submit.is_valid():
		_submit.call(EncounterAction.new(target_id, choice))
	return ""


## The window's view data (RunQueries.encounter_view, as it was when the window opened).
func view_data() -> Dictionary:
	return _view


## Closes the window without acting.
func close() -> void:
	if is_open():
		dialog.close(LEAVE_ID)


# The dialog's spec: the tile and title, the story, the offer as extra content, Leave and the act (or a Buy a ware).
func _spec() -> DialogSpec:
	var kind: int = _view.get("kind", Enums.EncounterKind.PRISONER)
	var spec := DialogSpec.new(str(_view.get("title", "")))
	spec.width = WIDTH_COMPACT if _compact() else WIDTH
	var prop := _run.registry.get_entity(target_id) if _run.registry != null else null
	if prop != null and prop.template != null:
		spec.icon = prop.template.texture
	spec.extra = _content(kind)
	spec.button(LEAVE_ID, "Leave", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	if kind == Enums.EncounterKind.MERCHANT:
		var rows: Array = _view.get("rows", [])
		for i: int in rows.size():
			if bool((rows[i] as Dictionary).get("sold", false)):
				continue
			var id := StringName(BUY_PREFIX + str(i))
			spec.button(id, "Buy", DialogSpec.STYLE_ACTION, act.bind(i), str(i + 1), true)
			spec.shortcut(id, (KEY_1 + i) as Key).shortcut(id, (KEY_KP_1 + i) as Key)
		spec.focused(LEAVE_ID)
	else:
		spec.button(ACT_ID, act_text(_view), DialogSpec.STYLE_PRIMARY, act.bind(0), "Enter", true)
		spec.focused(ACT_ID)
	spec.cancelled_by(LEAVE_ID)
	return spec


## The act button's words for [param view] (UI_DESIGN 25.1): "Free Garrick", "Drink", "Offer 12 HP".
static func act_text(view: Dictionary) -> String:
	match int(view.get("kind", -1)):
		Enums.EncounterKind.PRISONER:
			return "Free %s" % str(view.get("name", ""))
		Enums.EncounterKind.FOUNTAIN:
			return "Drink"
		Enums.EncounterKind.ALTAR:
			return "Offer %d HP" % int(view.get("hp_price", 0))
	return "Buy"


# The offer under its section header (25.2).
func _content(kind: int) -> Control:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	var story := _label(str(_view.get("story", "")), &"BodyLabel", true)
	if _compact():
		story.max_lines_visible = COMPACT_STORY_LINES
	column.add_child(story)
	var header := HBoxContainer.new()
	header.theme_type_variation = &"GapRow"
	var title := _label(str(HEADERS.get(kind, "")), &"SectionHeader")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	column.add_child(header)
	match kind:
		Enums.EncounterKind.PRISONER:
			column.add_child(_label("%s · %s · %s" % [str(_view.get("name", "")), str(_view.get("archetype", "")),
					str(_view.get("body", ""))], &"BodyLabel"))
			column.add_child(_label(PRISONER_NOTE, &"MicroLabel", true))
		Enums.EncounterKind.MERCHANT:
			header.add_child(_label(PURSE_TEXT % int(_view.get("purse", 0)), &"GoldLabel"))
			var rows: Array = _view.get("rows", [])
			for i: int in rows.size():
				column.add_child(_ware_row(rows[i], i, true))
		Enums.EncounterKind.FOUNTAIN:
			var hero := _run.player
			if hero != null and hero.stats != null:
				header.add_child(_label("HP %d/%d · MP %d/%d" % [roundi(hero.stats.hp.current),
						roundi(hero.stats.hp.maximum()), roundi(hero.stats.mana.current),
						roundi(hero.stats.mana.maximum())], &"MutedLabel"))
			column.add_child(_label(FOUNTAIN_HEAL, &"SuccessLabel", true))
			column.add_child(_label(FOUNTAIN_CURSE, &"WarningLabel", true))
		Enums.EncounterKind.ALTAR:
			var rows: Array = _view.get("rows", [])
			if not rows.is_empty():
				var def: ItemDef = (rows[0] as Dictionary).get("def")
				if def != null:
					header.add_child(_label(Enums.Rarity.keys()[def.rarity].to_upper(), &"MicroLabel"))
				column.add_child(_ware_row(rows[0], 0, false))
			column.add_child(_altar_line())
	return column


# One ware (or the altar's offer): its icon, its name in its rarity's colour over its category and properties, and the
# merchant's price or SOLD.
func _ware_row(row: Dictionary, index: int, priced: bool) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	panel.add_child(line)
	var def: ItemDef = row.get("def")
	var sold := priced and bool(row.get("sold", false))
	if sold:
		panel.modulate = Color(1, 1, 1, 0.5)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = def.icon if def != null else null
	line.add_child(icon)
	var names := VBoxContainer.new()
	names.theme_type_variation = &"StackColumn"
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var item_name := _label(ItemPiles.item_name(def) if def != null else "", &"BodyLabel")
	if def != null and DB.config.rarity != null:
		item_name.add_theme_color_override(&"font_color", DB.config.rarity.color_for(int(def.rarity)))
	names.add_child(item_name)
	names.add_child(_label(ware_line(def), &"MicroLabel"))
	line.add_child(names)
	if priced:
		if sold:
			line.add_child(_label("SOLD", &"BadgeDone"))
		else:
			var price := int(row.get("price", 0))
			var affordable := price <= int(_view.get("purse", 0))
			line.add_child(_label(str(price), &"GoldLabel" if affordable else &"DangerLabel"))
			line.add_child(_label(str(index + 1), &"KeyCap"))
	return panel


## The micro line of a ware (25.2): its category and its properties' lines, "WEAPON · +1 STRENGTH".
static func ware_line(def: ItemDef) -> String:
	if def == null:
		return ""
	var parts := PackedStringArray([Enums.category_name(def.category)])
	for entry: Dictionary in ItemForge.property_lines(def):
		parts.append(str(entry.get("text", "")))
	return " · ".join(parts).to_upper()


# The altar's price line: "Costs 12 HP" in danger, then the share and what the hero has, muted.
func _altar_line() -> Control:
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	var price := int(_view.get("hp_price", 0))
	line.add_child(_label(ALTAR_COST % price, &"DangerLabel"))
	var hero := _run.player
	if hero != null and hero.stats != null:
		var prop := _run.registry.get_entity(target_id)
		var percent := prop.encounter.hp_percent if prop != null and prop.encounter != null else 0
		line.add_child(_label(ALTAR_SHARE % [percent, roundi(hero.stats.hp.maximum()), roundi(hero.stats.hp.current)],
				&"MutedLabel"))
	return line


func _label(text: String, variation: StringName, wrapped: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	if wrapped:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1
	return label


# True on the 800×450 canvas.
static func _compact() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root != null and tree.root.get_visible_rect().size.x < 960


func _on_closed(_result: StringName) -> void:
	dialog = null
	closed.emit()
