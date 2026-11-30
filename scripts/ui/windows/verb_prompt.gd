class_name VerbPrompt
extends PanelContainer
## The verb prompts (UI_DESIGN 4.19, the keyboard fast path; DECISIONS G4, G12): q, r, a, w, t and d list only the
## matching items as lettered ListRowViews with their summary lines, refused uses dimmed with their reason; a letter,
## Up/Down and Enter, a click, or the verb key again (the default: for q the first heal that would succeed now) chooses,
## and an aimed choice enters targeting. A modal on the Overlay's stack (a 260-px PromptPanel centred in the map area).
##
## Bag items keep their bag letter (a letter is a slot, 4.9), so `q` then `c` always means the item in slot c; for `t`
## the equipped items are lettered a-j in paperdoll order. A listed row's letter wins over the verb key (in the `d`
## prompt, D is the item in slot d; the hint then leaves out "D AGAIN"), and letters are read as the key's label
## (AZERTY and QWERTZ players type the letter they see). Up to six rows show; more scroll. Items are named by their
## stack uid until the choice, and the choice goes through ItemCommands and PlayerInput like a click in the bag.

## Proposed: q: drink or eat.
const VERB_QUAFF := &"quaff"

## Proposed: r: read a scroll or a book.
const VERB_READ := &"read"

## Proposed: a: apply a wand.
const VERB_APPLY := &"apply"

## Proposed: w: wear or wield.
const VERB_WEAR := &"wear"

## Proposed: t: take off (the equipped items, lettered a-j in paperdoll order).
const VERB_TAKE_OFF := &"take_off"

## Proposed: d: drop.
const VERB_DROP := &"drop"

## The prompt's width (UI_DESIGN 4.19).
const WIDTH := 260
## The rows shown before the list scrolls.
const VISIBLE_ROWS := 6
## The prompt titles by verb.
const TITLES := {
	&"quaff": "Drink or eat which?", &"read": "Read which?", &"apply": "Apply which?",
	&"wear": "Wear or wield which?", &"take_off": "Take off which?", &"drop": "Drop which?",
}
## The toast when nothing matches, by verb (4.19).
const NOTHING := {
	&"quaff": "You have nothing to drink.", &"read": "You have nothing to read.",
	&"apply": "You have nothing to apply.", &"wear": "You have nothing to wear.",
	&"take_off": "You have nothing to take off.", &"drop": "You have nothing to drop.",
}

var _ctx: DungeonContext = null
var _verb: StringName = &""
## One entry per row: {letter, uid (bag stacks), slot (equipment), def, refused, reason}.
var _entries: Array[Dictionary] = []
var _rows: Array[ListRowView] = []
var _selected: int = 0
var _default_index: int = -1
var _scroll: PixelScroll
var _list: VBoxContainer
var _title: Label
var _hint: Label
var _closing: bool = false


## Proposed: Opens the prompt of [param verb], or returns null after the "You have nothing to drink." toast (and its
## siblings) when nothing matches.
static func open_for(ctx: DungeonContext, verb: StringName) -> VerbPrompt:
	var entries := entries_for(ctx, verb)
	if entries.is_empty():
		if ctx != null:
			ctx.toast(str(NOTHING.get(verb, "You have nothing to use.")), &"warning")
		return null
	var prompt := VerbPrompt.new()
	prompt.setup(ctx, verb, entries)
	Overlay.push_modal(prompt)
	return prompt


## Addition: the rows of [param verb]'s prompt for the hero: {letter, uid, slot, def, count, title, summary,
## refused, reason, heals}, in letter order.
static func entries_for(ctx: DungeonContext, verb: StringName) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var run: RunSession = ctx.run if ctx != null else null
	var hero: Entity = run.player if run != null else null
	if hero == null or hero.inventory == null:
		return entries
	if verb == VERB_TAKE_OFF:
		if hero.equipment == null:
			return entries
		for i in ItemText.PAPERDOLL_ORDER.size():
			var slot: int = ItemText.PAPERDOLL_ORDER[i]
			var def := hero.equipment.item_in(slot)
			if def == null:
				continue
			var reason := UnequipAction.new(slot).validate(run, hero)
			entries.append({"letter": ItemGrid.letter_for(i), "uid": 0, "slot": slot, "def": def, "count": 1,
					"title": ItemText.item_name(def), "summary": ItemText.slot_name(slot) if reason.is_empty() else reason,
					"refused": not reason.is_empty(), "reason": reason, "heals": false})
		return entries
	var bag := hero.inventory
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack == null or stack.def == null or not matches(verb, stack.def):
			continue
		var reason := ""
		if verb != VERB_DROP:
			reason = str(run.queries.item_check(stack.uid).get("reason", "")) if run.queries != null else ""
		var skill := ItemUse.use_skill_of(stack.def)
		entries.append({"letter": ItemGrid.letter_for(i), "uid": stack.uid, "slot": -1, "def": stack.def,
				"count": stack.count, "title": ItemText.name_with_count(stack.def, stack.count),
				"summary": ItemText.summary(stack.def, run, stack.uid) if reason.is_empty() else reason,
				"refused": not reason.is_empty(), "reason": reason,
				"heals": ItemUse.is_pure_self_heal(skill) and ItemUse.kind_of(stack.def) != Enums.ItemUseKind.RESPEC})
	return entries


## Addition: whether [param def] belongs in [param verb]'s prompt: q what is drunk or eaten, r what is read (scrolls,
## books), a what is applied (wands), w what is worn, d everything.
static func matches(verb: StringName, def: ItemDef) -> bool:
	match verb:
		VERB_QUAFF:
			var word := ItemUse.verb(def)
			return word == "Drink" or word == "Eat"
		VERB_READ:
			return ItemUse.verb(def) == "Read"
		VERB_APPLY:
			return ItemUse.verb(def) == "Apply"
		VERB_WEAR:
			return ItemUse.kind_of(def) == Enums.ItemUseKind.EQUIP
		VERB_DROP:
			return true
	return false


## Addition: the default row of [param entries] (the verb key again, 4.19): for q the first row whose use heals and
## would succeed now (never the Respec Potion), for the other verbs the first enabled row; -1 when none.
static func default_index(verb: StringName, entries: Array[Dictionary]) -> int:
	for i in entries.size():
		var entry := entries[i]
		if bool(entry["refused"]):
			continue
		if verb == VERB_QUAFF and not bool(entry["heals"]):
			continue
		return i
	return -1


## Addition: builds the prompt for [param verb] with [param entries] (open_for calls it).
func setup(ctx: DungeonContext, verb: StringName, entries: Array[Dictionary]) -> void:
	_ctx = ctx
	_verb = verb
	_entries = entries
	_default_index = default_index(verb, entries)
	_title.text = str(TITLES.get(verb, "Which?")).to_upper()
	for i in entries.size():
		var entry := entries[i]
		var view := ListRowView.new()
		view.letter = str(entry["letter"])
		var def: ItemDef = entry["def"]
		view.row_icon = def.icon
		view.title = str(entry["title"])
		view.summary = str(entry["summary"])
		view.refused = bool(entry["refused"])
		view.clicked.connect(_on_row_clicked.bind(i))
		_list.add_child(view)
		_rows.append(view)
	var rows := mini(VISIBLE_ROWS, entries.size())
	_scroll.custom_minimum_size = Vector2(WIDTH - 24, ListRowView.ROW_HEIGHT * rows)
	_hint.text = _hint_text()
	_select(maxi(0, _first_enabled()))


## Proposed: The prompt's keys (the Overlay routes the top modal's input here).
func handle_input(event: InputEvent) -> bool:
	if _closing or not (event is InputEventKey) or not event.is_pressed():
		return false
	var key := event as InputEventKey
	if event.is_action_pressed(&"ui_cancel", false, true) or _exact(event, &"cancel"):
		close_prompt()
		return true
	# A listed row's letter comes first (4.19 "choose with the item's letter"; 4.9 "a letter is a slot"): in the d
	# prompt the item in slot d answers to D, and the vi keys j and k choose slots j and k when they are listed.
	if not key.echo and not key.shift_pressed:
		var row := row_for_key(key)
		if row >= 0:
			choose(row)
			return true
	if not key.echo and _exact(event, _verb):
		if _default_index >= 0:
			choose(_default_index)
		elif not _entries.is_empty() and _ctx != null:
			var reason := str(_entries[0]["reason"])
			_ctx.reject(reason if not reason.is_empty() else "Nothing here would heal you now.", null)
		return true
	if not key.echo and (_exact(event, &"confirm") or event.is_action_pressed(&"ui_accept", false, true)):
		choose(_selected)
		return true
	var action := DungeonWindow.action_of(event)
	if action == &"move_n":
		_select(_selected - 1)
		return true
	if action == &"move_s":
		_select(_selected + 1)
		return true
	if not key.echo:
		var shifted := row_for_key(key)
		if shifted >= 0:
			choose(shifted)
	return true


## Addition: the row whose letter [param key] types (the letter the key's label shows, its logical keycode, so an
## AZERTY "A" is row a), or -1: none listed, not a letter, or Ctrl, Alt or Meta held.
func row_for_key(key: InputEventKey) -> int:
	if key == null or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return -1
	var code := DungeonWindow.logical_keycode(key)
	if code < KEY_A or code > KEY_Z:
		return -1
	var letter := String.chr(97 + code - KEY_A)
	for i in _entries.size():
		if str(_entries[i]["letter"]) == letter:
			return i
	return -1


## Proposed: Chooses the row [param row_index] (ignored when refused).
func choose(row_index: int) -> void:
	if row_index < 0 or row_index >= _entries.size() or _closing:
		return
	var entry := _entries[row_index]
	if bool(entry["refused"]):
		_select(row_index)
		if _ctx != null:
			_ctx.reject(str(entry["reason"]), null)
		return
	var ctx := _ctx
	var verb := _verb
	close_prompt()
	if ctx == null:
		return
	match verb:
		VERB_TAKE_OFF:
			ItemCommands.unequip(ctx, int(entry["slot"]))
		VERB_WEAR:
			ItemCommands.equip(ctx, int(entry["uid"]))
		VERB_DROP:
			ItemCommands.drop(ctx, int(entry["uid"]), true)
		_:
			if ctx.input != null:
				ctx.input.request_item(int(entry["uid"]))


## Proposed: Pops the prompt.
func close_prompt() -> void:
	if _closing:
		return
	_closing = true
	Overlay.pop_modal(self)
	queue_free()


## Addition: the verb.
func prompt_verb() -> StringName:
	return _verb


## Addition: the rows' entries.
func row_entries() -> Array[Dictionary]:
	return _entries.duplicate()


## Addition: the selected row.
func selected_index() -> int:
	return _selected


## Addition: the default row (-1: none).
func default_row() -> int:
	return _default_index


## Addition: the row views.
func row_views() -> Array[ListRowView]:
	return _rows.duplicate()


## Addition: the hint's two lines ("LETTER OR ENTER · Q AGAIN: HEAL", "ESC CANCEL"; the label upper-cases them).
func hint_text() -> String:
	return _hint.text


func _init() -> void:
	theme_type_variation = &"PromptPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(WIDTH, 0)
	var column := VBoxContainer.new()
	column.theme_type_variation = &"GapColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_title = Label.new()
	_title.theme_type_variation = &"MicroBoldLabel"
	_title.uppercase = true
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_title)
	_scroll = PixelScroll.new()
	column.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"StackColumn"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var separator := HSeparator.new()
	separator.theme_type_variation = &"MenuSeparator"
	column.add_child(separator)
	_hint = Label.new()
	_hint.theme_type_variation = &"MicroLabel"
	_hint.uppercase = true
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.clip_text = true
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.custom_minimum_size = Vector2(WIDTH - 24, 0)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_hint)


func _input(event: InputEvent) -> void:
	# The InputRouter routes the top modal's keys here (Overlay.handle_input); without one the prompt reads them itself.
	if _closing or Overlay.top_modal() != self or not is_visible_in_tree():
		return
	# The viewport first: a key that closes the prompt pops it out of the tree, where get_viewport() is null.
	var viewport := get_viewport()
	if event is InputEventKey and handle_input(event):
		viewport.set_input_as_handled()


func _select(index: int) -> void:
	if _rows.is_empty():
		return
	_selected = clampi(index, 0, _rows.size() - 1)
	for i in _rows.size():
		_rows[i].selected = i == _selected
	_scroll.keep_visible(_rows[_selected])


func _first_enabled() -> int:
	for i in _entries.size():
		if not bool(_entries[i]["refused"]):
			return i
	return 0


func _on_row_clicked(_shift: bool, index: int) -> void:
	choose(index)


# Two explicit lines (the 4.19 mockup): "LETTER OR ENTER · Q AGAIN: HEAL" (trimmed with "…" when too long), then "ESC
# CANCEL". The AGAIN part shows only when the verb key is not a listed row's letter (letters come first).
func _hint_text() -> String:
	var parts := PackedStringArray(["Letter or %s" % DungeonWindow.key_text(&"confirm", "Enter")])
	if _default_index >= 0 and not verb_key_is_row_letter():
		var key := DungeonWindow.key_text(_verb, String(_verb).to_upper())
		var target := "heal" if _verb == VERB_QUAFF else ItemText.item_name(_entries[_default_index]["def"])
		parts.append("%s again: %s" % [key, target])
	return UiFormat.join(parts) + "\n" + "Esc cancel"


## Addition: whether the verb's key types the letter of a listed row (then that key chooses the row, not the default).
func verb_key_is_row_letter() -> bool:
	var label := UiFormat.action_text(_verb).to_lower()
	if label.length() != 1:
		return false
	for entry: Dictionary in _entries:
		if str(entry["letter"]) == label:
			return true
	return false


static func _exact(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action, false, true)
