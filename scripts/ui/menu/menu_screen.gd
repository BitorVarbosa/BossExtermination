class_name MenuScreen
extends Control
## The base of the menu's screens (UI_DESIGN 2.4, 4): bound to the MainMenu that switches them, told when it shows (with
## optional data) and hides, asked for its default focus, for what Esc does and for its letter keys, and laid out with
## the menu margins of section 4: the side margin M is 48 px on canvases at least 960 wide, else 32; a screen uses
## its regular y values when the canvas is at least 500 tall and its compact ones below; on canvases taller than 540
## every regular y moves down by floor((H − 540) / 2), except rows anchored to the bottom. Menu screens use Godot
## focus (FOCUS_ALL, explicit neighbours, the 1-px accent focus ring of the theme) and grab their default focus when
## shown. Screens build their controls in code and place them in [method layout], called on every resize.
## Addition (milestone 21 step 2; DECISIONS MJ7; UI_DESIGN 33.3): a complex screen names its staged opening's frame,
## sections and bottom row ([method opening_frame], [method opening_sections], [method opening_bottom]); the MainMenu
## plays it as the screen shows ([method play_opening]) and a tab switch replays its sections.
## Addition (fix/menu-open-stall; ARCHITECTURE §40.9; UI_DESIGN 33.10): a complex screen records what its rows were built
## from ([method content_key], [method mark_built]) and, shown again while that still holds ([method is_built]), keeps
## them instead of rebuilding them, so a switch to it takes less than a frame.
## Addition (fix/library-first-show; ARCHITECTURE §40.10): a screen whose rows take long to build builds them while still
## hidden, a few milliseconds a frame after the menu opens ([method warm_up]), so its first show keeps them too.

## The canvas width from which the side margin is the wide one.
const WIDE_FROM := 960
## The side margin on wide canvases.
const MARGIN_WIDE := 48
## The side margin on narrower canvases.
const MARGIN_NARROW := 32
## Canvases shorter than this use the compact y values.
const COMPACT_BELOW := 500
## The reference canvas height regular y values are written for.
const REFERENCE_HEIGHT := 540
## The widest a menu screen's content block gets; wider canvases centre it (UI_DESIGN 2.3, 3.10).
const MENU_BLOCK_WIDTH := 864
## Addition: the space between the toasts and a screen's bottom row ([method toast_region]).
const TOAST_GAP := 8

## Proposed: The menu that shows this screen (null for a modal SettingsScreen in a run).
var main_menu: MainMenu = null

# fix/menu-open-stall: the content key the screen's rows were last built from ([method mark_built]); empty until then;
# and how many times they were built.
var _built_key: Array = []
var _builds: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		layout()


## Proposed: Keeps the menu.
func bind(menu_root: MainMenu) -> void:
	main_menu = menu_root


## Proposed: The screen became visible with [param data]; it grabs its default focus.
func on_shown(_data: Dictionary) -> void:
	layout()
	focus_default.call_deferred()


## Proposed: The screen was hidden.
func on_hidden() -> void:
	Overlay.hide_all_tooltips()


## Proposed: The control focused when the screen shows.
func default_focus() -> Control:
	return null


## Proposed: Esc: true when the screen handled it (usually going back); the home screen does nothing (4.2).
func handle_cancel() -> bool:
	return false


## Addition: a key the GUI left unhandled while this screen shows and no modal is open (the letters of 4.2 and 4.4,
## Ctrl+Tab in Settings); true when the screen used it.
func handle_key(_event: InputEventKey) -> bool:
	return false


## Addition: places the screen's controls for its current size (called on every resize and when shown).
func layout() -> void:
	pass


## Addition: the top of the screen's bottom-anchored row (its buttons, key hints or footer) in the screen's coordinates,
## as [method layout] placed it; the screen's height when it has none.
func bottom_row_top() -> float:
	return size.y


## Addition: where the toasts go while this screen shows, in the screen's coordinates: the full width, its bottom edge
## [constant TOAST_GAP] above [method bottom_row_top] (Rect2() = the Overlay's default, the whole canvas). The MainMenu
## applies it (Overlay.set_toast_region), so neither a toast carried over from the dungeon (a save error, M4 decision 3)
## nor the menu's own ("Seed copied.") covers the screen's buttons.
func toast_region() -> Rect2:
	var top := bottom_row_top()
	if size.x <= 0.0 or top >= size.y or top - TOAST_GAP <= 0.0:
		return Rect2()
	return Rect2(0.0, 0.0, size.x, top - TOAST_GAP)


## Addition: the top edge of the highest visible control of [param controls] (the screen's own children), or the
## screen's height when none shows (the screens' [method bottom_row_top]).
func row_top(controls: Array[Control]) -> float:
	var top := size.y
	for control: Control in controls:
		if control != null and control.visible:
			top = minf(top, control.position.y)
	return top


## Addition (milestone 20 step 6; UI_DESIGN 32.6 "Tabs"): slides the page under [param bar] (this screen's visible
## children below the tab bar and above the bottom row: [method tab_page]) 6 px in from the side of the tab chosen,
## [param direction] > 0 from the right, < 0 from the left, 0 nothing. The screens' show_tab call it on a switch.
## **Changed** (milestone 21 step 2; UI_DESIGN 33.3 "Tabs"): a staged screen replays stage 2 for the new page only
## ([method opening_sections], cascading from the tab's side, SNAP from 6 px, fading in); the others slide as before.
func slide_tab_page(bar: Control, direction: int) -> void:
	if direction == 0 or bar == null or not is_visible_in_tree():
		return
	if is_staged():
		UiMotion.stage_page(self, opening_sections(), direction)
		return
	UiMotion.slide_page(tab_page(bar), direction)


# --- The staged opening (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3) -----------------


## Addition: stage 1 of the screen's staged opening, the frame (its title, treasury and tab bar), moving as one block;
## empty (the default) for a screen that opens whole (home, the run summary).
func opening_frame() -> Array:
	return []


## Addition: stage 2, in order (UiOpening's entries: a section, a list's or grid's rows, an arrival), for the page shown
## now (a tab switch replays it). The default: this screen's visible children between the frame and the bottom row, top
## to bottom then left to right.
func opening_sections() -> Array:
	var frame := opening_frame()
	var foot := bottom_row_top()
	var out: Array = []
	for child: Control in UiOpening.sorted_children(self):
		if not frame.has(child) and child.position.y < foot:
			out.append(child)
	return out


## Addition: the bottom row (its key hints and buttons), starting with the last section. The default: this screen's
## visible children at or below [method bottom_row_top].
func opening_bottom() -> Array:
	var foot := bottom_row_top()
	var out: Array = []
	if foot >= size.y:
		return out
	for child: Control in UiOpening.sorted_children(self):
		if child.position.y >= foot - 1.0:
			out.append(child)
	return out


## Addition: whether the screen is one of the complex menus that open in stages (it names a frame).
func is_staged() -> bool:
	return not opening_frame().is_empty()


## Addition: plays the screen's staged opening (MainMenu.show_screen after [method on_shown]; a modal Settings as it
## opens): the frame, the sections, the bottom row. A screen shown as a modal pops whole with the Overlay's dialog motion,
## so its frame comes with it and only stage 2 is staged. Returns the opening (null for a screen that opens whole).
func play_opening() -> UiOpening:
	if not is_staged() or not is_visible_in_tree():
		return null
	var modal := Overlay.modals().has(self)
	var frame: Array = [] if modal else opening_frame()
	return UiMotion.open_staged(self, frame, opening_sections(), opening_bottom(), UiOpening.CAP_MENU, modal)


## Addition: the screen's staged opening while it runs, or null (tests, the captures).
func opening() -> UiOpening:
	return UiOpening.of(self)


## Addition (milestone 20 step 6): the controls that make the page of the tab bar [param bar]: this screen's visible
## children whose top lies at or below the bar's bottom and above [method bottom_row_top] (the footer stays still).
func tab_page(bar: Control) -> Array[Control]:
	var out: Array[Control] = []
	var below := bar.position.y + bar.size.y - 1.0
	var foot := bottom_row_top()
	for child: Node in get_children():
		var control := child as Control
		if control == null or control == bar or not control.visible:
			continue
		if control.position.y >= below and control.position.y < foot:
			out.append(control)
	return out


# --- Rebuilding only what changed (fix/menu-open-stall; ARCHITECTURE §40.9; UI_DESIGN 33.10) -------------------------


## Addition: what the screen's rows are built from: the save's revision (SaveManager.revision, which every write
## moves), the selected character, the menu's day, the screen's size and the content. A screen whose rows read more
## appends it. The complex screens record it when they rebuild ([method mark_built]) and, shown again while it still
## holds ([method is_built]), keep their rows instead of rebuilding them.
func content_key() -> Array:
	var day := 0
	if main_menu != null and main_menu.clock != null:
		day = DailySeed.from_dict(main_menu.clock.current_date())
	return [SaveManager.revision(), main_menu.selected_profile_name() if main_menu != null else "", day, size,
			DB.config.get_instance_id() if DB.config != null else 0]


## Addition: records that the screen's rows now show [method content_key] (the screens' refresh calls it last).
func mark_built() -> void:
	_built_key = content_key()
	_builds += 1


## Addition: how many times the screen has rebuilt its rows ([method mark_built]; tests).
func built_count() -> int:
	return _builds


## Addition: whether the screen's rows still show what [method content_key] gives now: built at least once and
## nothing they read has changed since.
func is_built() -> bool:
	return not _built_key.is_empty() and _built_key == content_key()


## Addition: forgets the rows' key, so the next show rebuilds them (tests, a screen whose view state needs it).
func forget_built() -> void:
	_built_key = []


## Addition (fix/library-first-show; ARCHITECTURE §40.10; UI_DESIGN 33.10): builds a part of the rows the screen's
## first show needs while it is still hidden, for about [param budget_usec] microseconds (one step at least, so a step
## may run a little over), so that show finds them built ([method is_built]) and only shows them. Returns true when
## nothing is left to build. The MainMenu calls it on the frames after it opens, for the hidden screens of
## [constant MainMenu.WARM_SCREENS], one a frame. The default: nothing to build.
func warm_up(_budget_usec: int) -> bool:
	return true


## Addition: gives the focus to [method default_focus] when nothing of this screen has it (and no modal covers it).
func focus_default() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or Overlay.has_modal() and not _is_in_modal():
		return
	var target := default_focus()
	if target != null and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()


## Addition: whether the focus is inside this screen.
func has_focus_inside() -> bool:
	if not is_inside_tree():
		return false
	var focus := get_viewport().gui_get_focus_owner()
	return focus != null and is_ancestor_of(focus)


## Addition: the side margin M of a canvas [param width] wide (UI_DESIGN 2.3, 4).
static func side_margin(width: float) -> int:
	return MARGIN_WIDE if width >= WIDE_FROM else MARGIN_NARROW


## Addition: whether the screen uses its compact y values (the canvas is shorter than 500).
func is_compact() -> bool:
	return size.y < COMPACT_BELOW


## Addition: how far regular rows move down on a canvas taller than 540 (0 when compact).
func y_offset() -> int:
	if is_compact():
		return 0
	return maxi(0, floori((size.y - REFERENCE_HEIGHT) / 2.0))


## Addition: the y of a row: [param compact] on a compact canvas, else [param regular] plus [method y_offset].
func row_y(regular: int, compact: int) -> int:
	return compact if is_compact() else regular + y_offset()


## Addition: the side margin of this screen's canvas.
func margin() -> int:
	return side_margin(size.x)


## Addition: the content block of this screen: x = its left edge, y = its width (W − 2M, at most [constant
## MENU_BLOCK_WIDTH], centred; on a 960 or 800 canvas it starts at M).
func content_block() -> Vector2i:
	var width := mini(int(size.x) - 2 * margin(), MENU_BLOCK_WIDTH)
	return Vector2i(floori((size.x - width) / 2.0), width)


## Addition: whether this screen is the top modal of the Overlay (a SettingsScreen opened in a run).
func _is_in_modal() -> bool:
	return Overlay.top_modal() == self


## Places [param control] at whole pixels [param at] with [param box] size (zero keeps its size).
static func place(control: Control, at: Vector2, box: Vector2 = Vector2.ZERO) -> void:
	control.position = at.floor()
	if box != Vector2.ZERO:
		control.size = box.floor()


## A Label of [param variation] with [param text] that never takes the mouse.
static func make_label(text: String, variation: StringName = &"BodyLabel") -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation == &"MicroLabel" or variation == &"MicroDimLabel" or variation == &"MicroBoldLabel" \
			or variation == &"CardTitle":
		label.uppercase = true
	return label


## A menu PixelButton: [param text] in [param variation] with the key cap [param key], taking Godot focus (menu
## screens use FOCUS_ALL: the framework default is FOCUS_NONE for the dungeon, ARCHITECTURE §17).
static func make_button(text: String, variation: StringName = &"ActionButton", key: String = "") -> PixelButton:
	var button := PixelButton.new(text, variation, key)
	button.focus_mode = Control.FOCUS_ALL
	return button


## Links [param controls] for Up/Down (or Left/Right when [param horizontal]) and Tab, in order; [param wrap_ends] joins
## the ends.
static func chain_focus(controls: Array[Control], horizontal: bool = false, wrap_ends: bool = false) -> void:
	var count := controls.size()
	for i in count:
		var node := controls[i]
		var previous: Control = controls[i - 1] if i > 0 else (controls[count - 1] if wrap_ends else null)
		var next: Control = controls[i + 1] if i + 1 < count else (controls[0] if wrap_ends else null)
		var back := node.get_path_to(previous) if previous != null else NodePath("")
		var ahead := node.get_path_to(next) if next != null else NodePath("")
		if horizontal:
			node.focus_neighbor_left = back
			node.focus_neighbor_right = ahead
		else:
			node.focus_neighbor_top = back
			node.focus_neighbor_bottom = ahead
		if previous != null:
			node.focus_previous = back
		if next != null:
			node.focus_next = ahead


## Whether [param event] is a plain press of the letter [param letter] (no Ctrl, Alt or Meta; the logical key, so the
## letter printed on the key works on every layout).
static func is_letter(event: InputEventKey, letter: Key) -> bool:
	if event == null or not event.pressed or event.echo:
		return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return false
	var code := event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	return code == letter


## Addition: scrolls [param scroll] to show [param control] after the layout settled (next frame); nothing happens when
## either was freed meanwhile (a rebuilt list).
func keep_in_view(scroll: PixelScroll, control: Control) -> void:
	_scroll_into_view.call_deferred(weakref(scroll), weakref(control))


func _scroll_into_view(scroll_ref: WeakRef, control_ref: WeakRef) -> void:
	var scroll := scroll_ref.get_ref() as PixelScroll
	var control := control_ref.get_ref() as Control
	if scroll != null and control != null and scroll.is_inside_tree() and control.is_inside_tree():
		scroll.keep_visible(control)
