class_name UiSounds
extends RefCounted
## The interface cues the framework plays by itself (UI_DESIGN 32.2, ARCHITECTURE §39.2), so no screen has to wire
## them: a quiet ui_hover when the pointer, or a focus key, reaches an enabled button, slot, row or tab; ui_toggle_on
## and ui_toggle_off when the user flips a checkbox; ui_type for a character typed in a text field. The Overlay dresses
## every node the tree adds ([method dress] on SceneTree.node_added, like RuleOrnament), so new screens get the cues
## for free. Two cues are played where they happen instead: PixelButton's ui_click (a press whose handlers played no
## cue of their own, [method click_if_silent]) and ui_tab (each screen's tab switch, mouse and Ctrl+Tab alike).
## Only user actions sound: a value set by a script ([code]set_pressed_no_signal[/code], [code]text =[/code]) is silent.

## The cue of a pointer or focus reaching a control (-20 dB).
const HOVER := &"ui_hover"
## The cue of a PixelButton press without a cue of its own.
const CLICK := &"ui_click"
## The cue of a checkbox turned on.
const TOGGLE_ON := &"ui_toggle_on"
## The cue of a checkbox turned off.
const TOGGLE_OFF := &"ui_toggle_off"
## The cue of a character typed in a text field (-22 dB).
const TYPE := &"ui_type"
## The cue of a payment at the Market, the Smith or the Guild.
const BUY := &"ui_buy"
## The cue of a sale at the Market.
const SELL := &"ui_sell"
## The coins layered on a big payment.
const COIN := &"ui_coin"
## The payment from which [constant COIN] is layered on (UI_DESIGN 32.2: heavier at 100 gold or more).
const BIG_PAYMENT := 100
## Meta: a control that carries it plays none of the framework's cues (it plays its own).
const QUIET_META := &"ui_sounds_quiet"
## The keyboard actions that move the focus: a focus they bring sounds like a hover (a focus a script grabs does not).
const FOCUS_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next",
		&"ui_focus_prev"]

const _DRESSED := &"ui_sounds_dressed"


## Connects the framework's cues to [param node] when it is a button, a tab bar or a text field (once per node).
static func dress(node: Node) -> void:
	if not (node is BaseButton or node is TabBar or node is LineEdit) or node.has_meta(_DRESSED):
		return
	node.set_meta(_DRESSED, true)
	if node is BaseButton:
		var button := node as BaseButton
		button.mouse_entered.connect(func() -> void: _hover(button, false))
		button.focus_entered.connect(func() -> void: _hover(button, true))
		if button is CheckBox or button is CheckButton:
			button.pressed.connect(func() -> void: _toggled(button))
	elif node is TabBar:
		var bar := node as TabBar
		bar.tab_hovered.connect(func(_tab: int) -> void: _hover(bar, false))
	else:
		var field := node as LineEdit
		field.text_changed.connect(func(_text: String) -> void: _typed(field))


## Plays ui_click unless a cue was asked for since [param requests_before] (Audio.request_count() taken before the
## press's handlers ran): a button whose handler plays its own cue keeps it.
static func click_if_silent(control: Control, requests_before: int) -> void:
	if is_instance_valid(control) and not control.has_meta(QUIET_META) and Audio.request_count() == requests_before:
		Audio.play(CLICK)


## Plays a payment of [param gold] (a cost or a gain; the sign is ignored): ui_sell for a sale, else ui_buy, with the
## coins of ui_coin on top from [constant BIG_PAYMENT] gold.
static func payment(gold: int, selling: bool = false) -> void:
	Audio.play(SELL if selling else BUY)
	if absi(gold) >= BIG_PAYMENT:
		Audio.play(COIN)


static func _hover(control: Control, by_focus: bool) -> void:
	if not is_instance_valid(control) or control.has_meta(QUIET_META) or not control.is_visible_in_tree():
		return
	if control is BaseButton and (control as BaseButton).disabled:
		return
	if by_focus and not _focus_key_held():
		return
	Audio.play(HOVER)


static func _toggled(button: BaseButton) -> void:
	if is_instance_valid(button) and not button.has_meta(QUIET_META):
		Audio.play(TOGGLE_ON if button.button_pressed else TOGGLE_OFF)


static func _typed(field: LineEdit) -> void:
	if is_instance_valid(field) and not field.has_meta(QUIET_META):
		Audio.play(TYPE)


static func _focus_key_held() -> bool:
	for action: StringName in FOCUS_ACTIONS:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false
