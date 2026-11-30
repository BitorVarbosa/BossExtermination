class_name UiFormat
extends RefCounted
## The UI's number and text formats (UI_DESIGN 5.5), so the tooltips, sheets, bars, toasts and the log write every
## value the same way: integers without ".0", at most one decimal, damage and heals as whole numbers (half up, with
## "<1" for a non-zero value below 0.5), health rounded up while alive (a living hero never shows 0), "1 turn" /
## "2 turns", signed deltas with an ASCII minus, the three modifier forms ("+4 Attack", "+20% Strength",
## "×1.2 Strength"), "»" for "becomes", "×N" counts, " · " separators and BBCode escaping of content names. The
## tooltip builders and HUD texts never format numbers themselves (UI_DESIGN 5.1). Never instantiated.
##
## Plain decimals reuse [Num] (half-even rounding, like the simulation's stats), so the sheet shows the value the
## core computed; damage and heal amounts round half up, as UI_DESIGN 5.5 specifies for them.

## The separator between parts of a line (U+00B7 with spaces).
const SEPARATOR := " · "
## The "becomes" sign (U+00BB with spaces).
const BECOMES := " » "
## The times sign (U+00D7).
const TIMES := "×"
## The ellipsis (U+2026).
const ELLIPSIS := "…"

## Display names of the keys whose OS names are long or unclear, keyed by [enum Key] (UI_DESIGN 6.3 key labels).
const _KEY_NAMES := {
	KEY_ESCAPE: "Esc", KEY_ENTER: "Enter", KEY_KP_ENTER: "Num Enter", KEY_TAB: "Tab", KEY_BACKSPACE: "Backspace",
	KEY_DELETE: "Del", KEY_INSERT: "Ins", KEY_SPACE: "Space", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down",
	KEY_HOME: "Home", KEY_END: "End", KEY_UP: "Up", KEY_DOWN: "Down", KEY_LEFT: "Left", KEY_RIGHT: "Right",
	KEY_MENU: "Menu", KEY_KP_0: "Num 0", KEY_KP_1: "Num 1", KEY_KP_2: "Num 2", KEY_KP_3: "Num 3", KEY_KP_4: "Num 4",
	KEY_KP_5: "Num 5", KEY_KP_6: "Num 6", KEY_KP_7: "Num 7", KEY_KP_8: "Num 8", KEY_KP_9: "Num 9",
	KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /",
	KEY_KP_PERIOD: "Num .",
}
## The characters Shift gives on the punctuation keys UI_DESIGN 6.3 binds with Shift (">" descend, "<" leave, "?"
## help), shown instead of "Shift+." on English layouts (and headless runs, which name the physical US keys). Godot
## exposes only a layout's unshifted labels, so other layouts show "Shift+" and their own unshifted character.
const _SHIFTED := {".": ">", ",": "<", "/": "?"}


## A plain value with at most [param max_decimals] decimals and no trailing zeros ("7.2", "12", "0.25").
static func number(value: float, max_decimals: int = 1) -> String:
	return Num.fmt(value, max_decimals)


## A signed value ("+4", "-1.5", "+0"); the minus is ASCII.
static func signed(value: float, max_decimals: int = 1) -> String:
	return Num.fmt_signed(value, max_decimals)


## A fraction as a percentage with at most [param max_decimals] decimals ("16.6%" for 0.166, "40%").
static func percent(fraction: float, max_decimals: int = 1) -> String:
	return Num.fmt_pct(fraction, max_decimals)


## A signed percentage ("+21.6%", "-5%").
static func signed_percent(fraction: float, max_decimals: int = 1) -> String:
	return signed(fraction * 100.0, max_decimals) + "%"


## A damage or heal amount: rounded half up to a whole number; a non-zero amount below 0.5 is "<1" (UI_DESIGN 5.5).
## Negative amounts keep their sign ("-3").
static func amount(value: float) -> String:
	var size := absf(value)
	if size > 0.0 and size < 0.5:
		return "<1"
	var whole := floori(size + 0.5)
	return ("-%d" % whole) if value < 0.0 and whole > 0 else str(whole)


## A health value as shown: rounded up while [param alive] (so a living hero never shows 0), never below 0.
static func health(value: float, alive: bool = true) -> String:
	if alive:
		return str(maxi(1, ceili(value - 0.000001)) if value > 0.0 else 0)
	return str(maxi(0, ceili(value - 0.000001)))


## "current/maximum" for a bar ("24/30"); the current value follows [method health] when [param is_health], never
## above the maximum as shown: a full pool of a fractional maximum (30.2, a Human's 6 Strength under a +20 % vest) reads
## "30/30", not "31/30".
static func pair(current: float, maximum: float, is_health: bool = false, alive: bool = true) -> String:
	var shown_max := number(maximum, 0)
	var shown := health(current, alive) if is_health else number(current, 0)
	if is_health and shown.is_valid_int() and shown_max.is_valid_int() and int(shown) > int(shown_max) \
			and int(shown_max) >= 1:
		shown = shown_max
	return "%s/%s" % [shown, shown_max]


## "1 turn" / "2 turns".
static func turns(count: int) -> String:
	return "%d %s" % [count, "turn" if absi(count) == 1 else "turns"]


## [param count] followed by the singular or plural noun ("1 point", "3 points"); the plural defaults to noun + "s".
static func count_noun(count: int, singular: String, plural_form: String = "") -> String:
	var noun := singular if absi(count) == 1 else (plural_form if not plural_form.is_empty() else singular + "s")
	return "%d %s" % [count, noun]


## "a » b" ("24 » 30", "13 » 8").
static func becomes(before: String, after: String) -> String:
	return before + BECOMES + after


## "×N" (a stack count, a multiplier).
static func times(count: float) -> String:
	return TIMES + number(count, 1)


## A name with its stack count: "Health Potion ×2"; a count of 1 or less shows the name alone.
static func with_count(item_name: String, count: int) -> String:
	return item_name if count <= 1 else "%s %s%d" % [item_name, TIMES, count]


## The text of a stat modifier (UI_DESIGN 5.5): flat "+4 Attack", additive percent "+20% Strength", multiplicative
## "×1.2 Strength". [param value] is the modifier's raw value (0.2 for +20 %, 0.2 for ×1.2); [param mod_type] an
## [enum Enums.StatModType].
static func modifier(value: float, mod_type: int, stat_name: String) -> String:
	var text := ""
	match mod_type:
		Enums.StatModType.PERCENT_ADD:
			text = signed_percent(value, 1)
		Enums.StatModType.PERCENT_MULT:
			text = TIMES + number(1.0 + value, 2)
		_:
			text = signed(value, 1)
	return text if stat_name.is_empty() else "%s %s" % [text, stat_name]


## [param parts] joined with " · ", skipping empty parts.
static func join(parts: PackedStringArray) -> String:
	var kept := PackedStringArray()
	for part: String in parts:
		if not part.is_empty():
			kept.append(part)
	return SEPARATOR.join(kept)


## [param text] made safe for BBCode: every "[" becomes "[lb]" (content names in rich text, UI_DESIGN 5.5 and 8.5).
static func escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


## [param text] cut with "…" so it is at most [param max_width] pixels wide in [param font] at [param font_size]
## (labels that cannot use Label.text_overrun_behavior, such as custom-drawn ones).
static func ellipsize(text: String, font: Font, font_size: int, max_width: float) -> String:
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
		return text
	var cut := text.length()
	while cut > 0:
		cut -= 1
		var candidate := text.left(cut).rstrip(" ") + ELLIPSIS
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			return candidate
	return ELLIPSIS


## A countdown as "H:MM:SS" ("13:42:05"), or "M:SS" under an hour (UI_DESIGN 4.2); negative values read as 0.
static func clock(seconds: int) -> String:
	var left := maxi(seconds, 0)
	var hours := floori(left / 3600.0)
	var minutes := floori((left % 3600) / 60.0)
	var secs := left % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%d:%02d" % [minutes, secs]


## The readable name of a key event ("Esc", "Num 5", "Shift+R", "Ctrl+1", ".", ">"), using the current keyboard
## layout's label for the physical key (UI_DESIGN 6.10), or of a mouse button ("Left click"); "" for other events.
## Printable keys show their character ("." not "Period", "/" not "Slash"); Shift with ".", "," or "/" shows ">",
## "<" or "?" on English layouts.
static func event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var code := key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		var label := ""
		var shift_shown := false
		if _KEY_NAMES.has(code):
			label = _KEY_NAMES[code]
		else:
			var layout_key := code
			# The layout's label of a physical key (AZERTY "<" and ">", UI_DESIGN 6.10); headless runs have no layout.
			if key_event.physical_keycode != KEY_NONE and DisplayServer.get_name() != "headless":
				layout_key = DisplayServer.keyboard_get_label_from_physical(code)
			label = key_label(layout_key)
			if label.is_empty():
				label = key_label(code)
			if key_event.shift_pressed and _SHIFTED.has(label) and _english_layout():
				label = _SHIFTED[label]
				shift_shown = true
		var mods := PackedStringArray()
		if key_event.ctrl_pressed or key_event.command_or_control_autoremap:
			mods.append("Ctrl")
		if key_event.alt_pressed:
			mods.append("Alt")
		if key_event.shift_pressed and not shift_shown:
			mods.append("Shift")
		mods.append(label)
		return "+".join(mods)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "Left click"
			MOUSE_BUTTON_RIGHT:
				return "Right click"
			MOUSE_BUTTON_MIDDLE:
				return "Middle click"
	return ""


## The label of the key [param key_code] (a layout's key or a physical one): a printable character as itself,
## upper-cased ("A", "1", ".", "/", "Ç"), any other key by its name ("F1", "Tab"); "" for KEY_NONE.
static func key_label(key_code: int) -> String:
	if key_code == KEY_NONE:
		return ""
	# Characters are their own Unicode code points below the special-key range (Key.KEY_SPECIAL = 1 << 22).
	if key_code > KEY_SPACE and key_code < KEY_SPECIAL and key_code != 127:
		return String.chr(key_code).to_upper()
	return OS.get_keycode_string(key_code)


## Whether the current keyboard layout is an English one (headless runs, without a layout, count as one).
static func _english_layout() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	var index := DisplayServer.keyboard_get_current_layout()
	if index < 0:
		return true
	return DisplayServer.keyboard_get_layout_language(index).to_lower().begins_with("en")


## The name of the [param index]-th key bound to the InputMap action [param action] ("" when there is none), for
## key caps and the help overlay, so they always show the live bindings (UI_DESIGN 6.10).
static func action_text(action: StringName, index: int = 0) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	if index < 0 or index >= events.size():
		return ""
	return event_text(events[index])
