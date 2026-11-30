class_name DialogSpec
extends RefCounted
## What a modal dialog says and offers (UI_DESIGN 4.25), for Overlay.dialog(spec): a title, body lines in tones,
## optional custom content (a name field), and buttons, secondary first and primary last. Esc activates the
## [member cancel_id] button and Enter the focused one, which starts on [member focus_id] (or on
## [member focus_control], a text field in [member extra]); confirm inputs are ignored for [member confirm_grace]
## seconds after the dialog opens (the misinput guard), and a "hold" button must be held for [member hold_seconds]. A
## button's callback runs after the dialog closed, unless the button keeps it open ([code]close = false[/code], e.g.
## "Leave", which then shows the busy state while saving and an inline error when the save fails).
##
## [member vertical] stacks the buttons full width with Up/Down between them (the escape menu, 4.16), and
## [method shortcut] gives a button keys that activate it directly (the escape menu's letters).
##
## Builder style: [code]DialogSpec.new("Leave the dungeon?").line("Your progress will be saved.", &"success")
## .button(&"stay", "Stay", &"action", Callable(), "Esc").button(&"leave", "Leave", &"primary", save, "Enter", false)
## .focused(&"leave").cancelled_by(&"stay")[/code].

## Button style: the default 21-px button.
const STYLE_ACTION := &"action"
## Button style: the screen's default action (accent).
const STYLE_PRIMARY := &"primary"
## Button style: a destructive action.
const STYLE_DANGER := &"danger"
## Button style: hold to confirm (deletes a character, ironman abandon or quit).
const STYLE_HOLD := &"hold"

## The title (HeadingLabel).
var title: String = ""
## Body lines in order: [code]{"text": String, "tone": StringName}[/code] (tone [code]&""[/code] = body text;
## [code]&"muted"[/code], [code]&"success"[/code], [code]&"warning"[/code], [code]&"danger"[/code], [code]&"accent"[/code]).
var lines: Array[Dictionary] = []
## The buttons in order: [code]{"id": StringName, "text": String, "style": StringName, "callback": Callable,
## "key": String, "close": bool}[/code], plus [code]"shortcut_keys"[/code] (an Array of [enum Key]) and
## [code]"shortcut_actions"[/code] (an Array of action names) once [method shortcut] added some.
var buttons: Array[Dictionary] = []
## The button Esc activates ([code]&""[/code] = Esc does nothing).
var cancel_id: StringName = &""
## The button focused when the dialog opens ([code]&""[/code] = the last button).
var focus_id: StringName = &""
## A control in [member extra] that takes the focus when the dialog opens, instead of a button (a name or seed field:
## a LineEdit is also fully selected, so typing replaces it). After [method GameDialog.set_busy] ends, the focus goes
## back to what had it.
var focus_control: Control = null
## Whether the buttons are stacked, full width, top to bottom (Up/Down move between them; the escape menu, 4.16)
## rather than in one right-aligned row (Left/Right, the default of 4.25).
var vertical: bool = false
## A destructive dialog (DialogPanelDanger frame).
var danger: bool = false
## The dialog's width in pixels (UI_DESIGN 4.25: 320; the random dungeon 360, the escape menu 280).
var width: int = 320
## Seconds a hold button must be held.
var hold_seconds: float = 1.0
## Seconds after opening during which confirm inputs are ignored.
var confirm_grace: float = 0.25
## The scrim variation under the dialog (ModalScrim, ModalScrimDark, ModalScrimClear).
var scrim: StringName = &"ModalScrim"
## Optional icon left of the title (UI_DESIGN 9.8 dialog icons).
var icon: Texture2D = null
## Optional extra content placed between the body and the buttons (a LineEdit, a list).
var extra: Control = null
## Addition (milestone 22 step 2; UI_DESIGN 34.3): the title's Theme variation; empty = HeadingLabel (the descent
## dialog's title takes its band's gap tone, GapHeadingTrivial to GapHeadingDeadly).
var title_variation: StringName = &""
## Called with the result id when the dialog closes ([code]&"cancel"[/code] when closed by Esc without a cancel button
## is not possible: Esc then does nothing).
var on_close: Callable = Callable()


func _init(dialog_title: String = "") -> void:
	title = dialog_title


## Adds a body line; returns this spec.
func line(text: String, tone: StringName = &"") -> DialogSpec:
	lines.append({"text": text, "tone": tone})
	return self


## Addition (milestone 22 step 2; UI_DESIGN 34.3): adds a body line of BBCode, drawn in the body text with its own
## [code][color][/code] spans (UiPalette tokens, never literals): the descent dialog's party, each level in its gap
## tone. Stored as [code]{"text", "tone": &"", "rich": true}[/code]; returns this spec.
func rich_line(text: String) -> DialogSpec:
	lines.append({"text": text, "tone": &"", "rich": true})
	return self


## Adds a button; returns this spec. [param keep_open] keeps the dialog open when it is pressed. [param key] is the
## key cap drawn on the button (display only: [member cancel_id], Enter on the focused button and [method shortcut]
## decide what the keys do).
func button(id: StringName, text: String, style: StringName = STYLE_ACTION, callback: Callable = Callable(),
		key: String = "", keep_open: bool = false) -> DialogSpec:
	buttons.append({"id": id, "text": text, "style": style, "callback": callback, "key": key, "close": not keep_open})
	return self


## Lets [param key_code] (a physical key pressed without modifiers) or the InputMap [param action] (matched exactly)
## activate the button [param id] directly, after the confirm grace and never while a text field of the dialog has the
## focus (the escape menu's letters, 4.16: Help F1, Settings S, Abandon A). Returns this spec.
func shortcut(id: StringName, key_code: Key = KEY_NONE, action: StringName = &"") -> DialogSpec:
	for entry: Dictionary in buttons:
		if entry.get("id", &"") != id:
			continue
		if key_code != KEY_NONE:
			var keys: Array = entry.get("shortcut_keys", [])
			keys.append(key_code)
			entry["shortcut_keys"] = keys
		if action != &"":
			var actions: Array = entry.get("shortcut_actions", [])
			actions.append(action)
			entry["shortcut_actions"] = actions
	return self


## Sets the initially focused button; returns this spec.
func focused(id: StringName) -> DialogSpec:
	focus_id = id
	return self


## Sets the control in [member extra] that takes the focus when the dialog opens (a text field); returns this spec.
func focus_on(control: Control) -> DialogSpec:
	focus_control = control
	return self


## Stacks the buttons vertically, full width (the escape menu); returns this spec.
func stacked() -> DialogSpec:
	vertical = true
	return self


## Sets the button Esc activates; returns this spec.
func cancelled_by(id: StringName) -> DialogSpec:
	cancel_id = id
	return self


## The button entry with [param id] ({} when there is none).
func button_with(id: StringName) -> Dictionary:
	for entry: Dictionary in buttons:
		if entry.get("id", &"") == id:
			return entry
	return {}


## A two-button confirmation: [Cancel Esc] then [Confirm Enter] (focused); [param danger_style] makes the confirm a
## DangerButton in a DialogPanelDanger.
static func confirm(dialog_title: String, body: String, confirm_text: String, on_confirm: Callable,
		cancel_text: String = "Cancel", danger_style: bool = false) -> DialogSpec:
	var spec := DialogSpec.new(dialog_title)
	if not body.is_empty():
		spec.line(body)
	spec.danger = danger_style
	spec.button(&"cancel", cancel_text, STYLE_ACTION, Callable(), "Esc")
	spec.button(&"confirm", confirm_text, STYLE_DANGER if danger_style else STYLE_PRIMARY, on_confirm, "Enter")
	spec.cancel_id = &"cancel"
	spec.focus_id = &"confirm"
	return spec


## A notice with one OK button (startup notices, UI_DESIGN 4.1): Enter and Esc both close it.
static func notice(dialog_title: String, body: String, tone: StringName = &"") -> DialogSpec:
	var spec := DialogSpec.new(dialog_title)
	spec.line(body, tone)
	spec.button(&"ok", "OK", STYLE_PRIMARY, Callable(), "Enter")
	spec.cancel_id = &"ok"
	spec.focus_id = &"ok"
	return spec
