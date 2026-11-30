class_name RandomDungeonDialog
extends PanelContainer
## The random dungeon dialog (UI_DESIGN 4.3, 4.25; DECISIONS S7, S3, S6, T4): a seed field prefilled with a fresh seed
## (selected, so typing replaces it; the seed comes from an unseeded presentation RNG), [New seed] (N, or Ctrl+N), the
## revisit warning when the character already completed config#seed, and the line that disables Start: an invalid
## seed, or a daily's seed. Seeds are whole numbers in the int32 range (-2147483648 to 2147483647, forwarded from
## core_util: only 32 bits reach the streams). A daily's seed is its UTC date as yyyymmdd (DailySeed), and random and
## daily runs share the visited ids (spec Q17), so a random run on 20261024 would be that day's daily: the same map
## learnt ahead of time, and its leave would mark the online daily completed. The dialog therefore refuses every seed
## that is a calendar date from 2000 on (wave-5 decision, see docs/status/menus.md), and a rolled seed is never one.
## Enter starts, Esc cancels; confirm inputs are ignored for 0.25 s after it opens. A 360-px DialogPanel on the
## Overlay's modal stack: the menu routes nothing to it, so it reads its keys in _input while it is the top modal, and
## the dungeon's InputRouter could call [method handle_input] the same way.

## Proposed: Start was chosen with a valid [param run_seed].
signal start_requested(run_seed: int)

## Proposed: The dialog was cancelled.
signal cancelled

## The dialog's width (UI_DESIGN 4.3).
const WIDTH := 360
## The smallest seed (S7).
const SEED_MIN := -2147483648
## The largest seed (S7).
const SEED_MAX := 2147483647
## Characters the seed field accepts ("-2147483648" is 11).
const MAX_CHARS := 11
## The invalid-seed line (danger).
const INVALID_TEXT := "Seeds are whole numbers from -2147483648 to 2147483647."
## Addition: the line for a daily's seed (danger; %s is the date as the menus print it, "Sat 24 Oct 2026").
const DAILY_SEED_TEXT := "Seeds that are dates belong to the dailies: this one is the daily of %s."
## Addition: the first year whose dates count as daily seeds (yyyymmdd from 20000101 on).
const DAILY_FROM_YEAR := 2000
## Addition: the largest daily seed (31 Dec 9999): every later number has more than eight digits.
const DAILY_SEED_MAX := 99991231
## Addition: draws [method first_free_seed] makes before it gives up on its source (a real RNG needs one).
const MAX_DRAWS := 64
## Seconds after opening during which confirm inputs are ignored (4.25).
const CONFIRM_GRACE := 0.25

var _profile: PlayerProfile = null
var _config_id: StringName = &""
var _multiplier: float = 1.0
var _field: LineEdit
var _new_button: PixelButton
var _cancel_button: PixelButton
var _start_button: PixelButton
var _warning: Label
var _error: Label
var _body: Label
var _opened_ms: int = 0
var _closing: bool = false
var _rng := RandomNumberGenerator.new()
var _sanitizing: bool = false


func _init() -> void:
	theme_type_variation = &"DialogPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, 0)
	_rng.randomize()
	_build()


func _ready() -> void:
	_opened_ms = Time.get_ticks_msec()
	_focus_field.call_deferred()


## Proposed: Opens the dialog for [param profile] on the run config [param config_id].
static func open_modal(profile: PlayerProfile, config_id: StringName) -> RandomDungeonDialog:
	var dialog := RandomDungeonDialog.new()
	dialog.setup(profile, config_id)
	Overlay.push_modal(dialog, &"ModalScrim", true)
	return dialog


## Addition: the character and the run config the dialog is for, and a fresh seed in the field.
func setup(profile: PlayerProfile, config_id: StringName) -> void:
	_profile = profile
	_config_id = config_id
	var game := DB.config
	if game != null and game.progression != null:
		_multiplier = game.progression.multiplier_for(Enums.DungeonKind.RANDOM, false)
	_body.text = "A dungeon built from a seed. XP %s." % UiFormat.times(_multiplier)
	set_seed(roll_seed(_rng))


## Proposed: Puts [param run_seed] in the field, selected.
func set_seed(run_seed: int) -> void:
	_field.text = str(clampi(run_seed, SEED_MIN, SEED_MAX))
	_field.select_all()
	_field.caret_column = _field.text.length()
	_validate()


## Addition: the seed in the field, or null-equivalent {ok: false} (see [method parse_seed]).
func current_seed() -> Dictionary:
	return parse_seed(_field.text)


## Addition: the seed field (tests).
func seed_field() -> LineEdit:
	return _field


## Addition: the Start button (tests).
func start_button() -> PixelButton:
	return _start_button


## Addition: the New seed button (tests).
func new_seed_button() -> PixelButton:
	return _new_button


## Addition: the revisit warning shown ("" when hidden).
func warning_text() -> String:
	return _warning.text if _warning.visible else ""


## Addition: the invalid-seed line shown ("" when hidden).
func error_text() -> String:
	return _error.text if _error.visible else ""


## Addition: a fresh seed from [param rng] over the whole int32 range (presentation randomness, T4), never a daily's
## seed ([method daily_date_of]), so a rolled seed can always start.
static func roll_seed(rng: RandomNumberGenerator) -> int:
	return first_free_seed(func() -> int: return int(rng.randi()) + SEED_MIN)


## Addition: the first value of [param source] (a Callable returning a seed) that is not a daily's seed; after
## [constant MAX_DRAWS] daily seeds in a row (a broken source), the negation of the last one, which is never a date.
static func first_free_seed(source: Callable) -> int:
	var value := int(source.call())
	for _i in MAX_DRAWS:
		if daily_date_of(value).is_empty():
			return value
		value = int(source.call())
	return value if daily_date_of(value).is_empty() else -value


## Addition: the date whose daily has [param run_seed] as its seed (DailySeed: 2026-10-24 gives 20261024), as {year,
## month, day}, when the seed is a real calendar date from [constant DAILY_FROM_YEAR] on; {} for any other seed.
static func daily_date_of(run_seed: int) -> Dictionary:
	if run_seed < DAILY_FROM_YEAR * 10000 + 101 or run_seed > DAILY_SEED_MAX:
		return {}
	var year := floori(run_seed / 10000.0)
	var month := floori(run_seed / 100.0) % 100
	var date := {"year": year, "month": month, "day": run_seed % 100}
	if not MenuText.is_valid_date(date) or DailySeed.from_dict(date) != run_seed:
		return {}
	return date


## Addition: why [param seed_text] cannot start a random run: [constant INVALID_TEXT] when it is not a seed (S7), the
## [constant DAILY_SEED_TEXT] line when it is a daily's seed; "" when Start may go.
static func seed_refusal(seed_text: String) -> String:
	var parsed := parse_seed(seed_text)
	if not bool(parsed["ok"]):
		return INVALID_TEXT
	var date := daily_date_of(int(parsed["value"]))
	if not date.is_empty():
		return DAILY_SEED_TEXT % MenuText.date_long(date)
	return ""


## Proposed: {ok: bool, value: int}: a whole number from -2147483648 to 2147483647 (S7): digits with at most one
## leading "-", no spaces, no sign alone.
static func parse_seed(seed_text: String) -> Dictionary:
	var text := seed_text
	if text.is_empty() or text.length() > MAX_CHARS:
		return {"ok": false, "value": 0}
	var digits := text.substr(1) if text.begins_with("-") else text
	if digits.is_empty():
		return {"ok": false, "value": 0}
	for i in digits.length():
		var code := digits.unicode_at(i)
		if code < 0x30 or code > 0x39:
			return {"ok": false, "value": 0}
	var value := text.to_int()
	if value < SEED_MIN or value > SEED_MAX:
		return {"ok": false, "value": 0}
	return {"ok": true, "value": value}


## Addition: what typing leaves in the field: digits, and one "-" only as the first character.
static func sanitize(seed_text: String) -> String:
	var out := ""
	for i in seed_text.length():
		var ch := seed_text[i]
		if ch >= "0" and ch <= "9":
			out += ch
		elif ch == "-" and out.is_empty() and not seed_text.left(i).contains("-"):
			out += ch
	return out.left(MAX_CHARS)


## Addition: rolls a new seed into the field (New seed, N, Ctrl+N).
func roll_new_seed() -> void:
	set_seed(roll_seed(_rng))


## Addition: starts the run with the seed in the field when it may start (Start, Enter): not an invalid seed, not a
## daily's seed ([method seed_refusal]).
func try_start() -> void:
	if _closing or not seed_refusal(_field.text).is_empty():
		_start_button.shake()
		return
	var parsed := parse_seed(_field.text)
	_close()
	start_requested.emit(int(parsed["value"]))


## Addition: closes the dialog without starting (Cancel, Esc).
func cancel() -> void:
	if _closing:
		return
	_close()
	cancelled.emit()


## Addition: whether confirm inputs are still ignored (the grace after opening).
func in_grace() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(CONFIRM_GRACE * 1000.0)


## Proposed: The dialog's keys (the Overlay routes the top modal's input here): Esc cancels; N (or Ctrl+N while typing)
## rolls a new seed; Enter and clicks during the grace are swallowed. True when the event was used.
func handle_input(event: InputEvent) -> bool:
	if _closing:
		return false
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed and in_grace()
	if not (event is InputEventKey) or not event.is_pressed():
		return false
	var key_event := event as InputEventKey
	if key_event.is_action_pressed(&"ui_cancel", false, true):
		cancel()
		return true
	if key_event.is_action_pressed(&"ui_accept", false, true) and in_grace():
		return true
	var code := key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
	if code == KEY_N and not key_event.echo and not key_event.alt_pressed and not key_event.meta_pressed:
		roll_new_seed()
		return true
	return false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Overlay.top_modal() != self:
		return
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"DialogColumn"
	add_child(column)
	var title := MenuScreen.make_label("Random dungeon", &"HeadingLabel")
	column.add_child(title)
	_body = _wrapped("", &"BodyLabel")
	column.add_child(_body)
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	column.add_child(row)
	var caption := MenuScreen.make_label("Seed", &"BodyLabel")
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	_field = LineEdit.new()
	_field.theme_type_variation = &"PixelLineEdit"
	_field.custom_minimum_size = Vector2(180, 21)
	_field.max_length = MAX_CHARS
	_field.caret_blink = true
	_field.caret_blink_interval = UiMotion.CARET_BLINK
	_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_field.select_all_on_focus = true
	# A refused Enter (an invalid or a daily's seed) must leave the field editable: Godot's LineEdit otherwise stops
	# editing on submit and ignores typing until a second Enter. A started run closes the dialog anyway.
	_field.keep_editing_on_text_submit = true
	_field.text_changed.connect(_on_text_changed)
	_field.text_submitted.connect(_on_text_submitted)
	row.add_child(_field)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_new_button = MenuScreen.make_button("New seed", &"ActionButton", "N")
	_new_button.confirmed.connect(roll_new_seed)
	row.add_child(_new_button)
	column.add_child(_wrapped("Type a seed to replay a run, or roll one.", &"MutedLabel"))
	_warning = _wrapped("", &"WarningLabel")
	_warning.visible = false
	column.add_child(_warning)
	_error = _wrapped(INVALID_TEXT, &"DangerLabel")
	_error.visible = false
	column.add_child(_error)
	var buttons := HBoxContainer.new()
	buttons.theme_type_variation = &"ButtonRow"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	_cancel_button = MenuScreen.make_button("Cancel", &"ActionButton", "Esc")
	_cancel_button.confirmed.connect(_on_cancel_pressed)
	buttons.add_child(_cancel_button)
	_start_button = MenuScreen.make_button("Start", &"PrimaryButton", "Enter")
	_start_button.confirmed.connect(_on_start_pressed)
	buttons.add_child(_start_button)
	var order: Array[Control] = [_field, _new_button, _cancel_button, _start_button]
	MenuScreen.chain_focus(order, true)
	_field.focus_neighbor_bottom = _field.get_path_to(_cancel_button)
	_new_button.focus_neighbor_bottom = _new_button.get_path_to(_start_button)
	_cancel_button.focus_neighbor_top = _cancel_button.get_path_to(_field)
	_start_button.focus_neighbor_top = _start_button.get_path_to(_new_button)


func _wrapped(text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 24, 0)
	return label


func _validate() -> void:
	var parsed := parse_seed(_field.text)
	var refusal := seed_refusal(_field.text)
	var ok := refusal.is_empty()
	_error.text = refusal
	_error.visible = not ok
	_field.theme_type_variation = &"PixelLineEdit" if ok else &"PixelLineEditError"
	_start_button.disabled = not ok
	_start_button.focus_mode = Control.FOCUS_ALL if ok else Control.FOCUS_NONE
	var revisit := ok and _profile != null \
			and _profile.has_visited(DungeonId.make(String(_config_id), int(parsed["value"]), false))
	_warning.visible = revisit
	_warning.text = "%s already completed this seed: a replay saves nothing." % _profile.name if revisit else ""
	reset_size()


func _focus_field() -> void:
	if not is_inside_tree() or Overlay.top_modal() != self:
		return
	_field.grab_focus()
	_field.select_all()


func _close() -> void:
	_closing = true
	Overlay.pop_modal(self)
	queue_free()


func _on_text_changed(new_text: String) -> void:
	if _sanitizing:
		return
	var clean := sanitize(new_text)
	if clean != new_text:
		_sanitizing = true
		var caret := _field.caret_column - (new_text.length() - clean.length())
		_field.text = clean
		_field.caret_column = clampi(caret, 0, clean.length())
		_sanitizing = false
	_validate()


func _on_text_submitted(_text: String) -> void:
	if in_grace():
		return
	try_start()


func _on_start_pressed() -> void:
	if not in_grace():
		try_start()


func _on_cancel_pressed() -> void:
	cancel()
