class_name CharacterTab
extends Control
## The base of the Character window's four tabs (UI_DESIGN 4.8-4.12): what the window asks of the tab it shows (bind,
## refresh, its borrowed keys, its two footers, its state around targeting) and the two notices it sends (the window
## gained or lost the keyboard; the tab was hidden). Every tab is laid out at fixed content-relative rects, uses
## FOCUS_NONE and draws its own keyboard cursor (UI_DESIGN 2.4, 6.1).

## The run's context (null before [method bind]).
var ctx: DungeonContext = null
## The window holding the tab (the tooltip frame, whether it has the keyboard).
var window: DungeonWindow = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Binds the tab to the run.
func bind(context: DungeonContext) -> void:
	ctx = context


## Rebuilds the tab from the run.
func refresh() -> void:
	pass


## The tab's borrowed keys (UI_DESIGN 6.4); true when consumed.
func handle_input(_event: InputEvent) -> bool:
	return false


## The footer pair: [key hints, mouse hints] (UI_DESIGN 4.7).
func footers() -> PackedStringArray:
	return PackedStringArray(["", ""])


## The tab's state around targeting (UI_DESIGN 7.10: cursor, scroll).
func save_state() -> Dictionary:
	return {}


## Restores [method save_state].
func restore_state(_state: Dictionary) -> void:
	pass


## The window gained or lost the keyboard: cursors show only while it has it.
func on_focus_changed() -> void:
	pass


## The tab was hidden (a tab switch, the window closing): hover previews end.
func on_hidden() -> void:
	pass


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the tab's sections in the window's staged opening and a tab switch's
## replay (UiOpening's entries). The default: the tab's own children, top to bottom (a grid by rows, a list's rows in
## view).
func opening_sections() -> Array:
	return [self]


## Whether the window holding the tab has the keyboard.
func has_keyboard() -> bool:
	return window != null and window.keyboard_focused and is_visible_in_tree()


## The run, or null.
func run_session() -> RunSession:
	return ctx.run if ctx != null else null


## The hero, or null.
func hero_entity() -> Entity:
	return ctx.run.player if ctx != null and ctx.run != null else null


## [param content] placed beside the window (UI_DESIGN 5.3), or as it is without a window.
func placed(content: TooltipContent) -> TooltipContent:
	return window.placed(content) if window != null and content != null else content
