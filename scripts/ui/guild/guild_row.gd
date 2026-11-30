class_name GuildRow
extends Button
## A selectable row or card of the Guild's screens (UI_DESIGN 13.4-13.6): a toggle Button of a theme variation
## (ListRow, ApplicantCard) whose children are placed by its owner. It takes Godot focus; a click selects it, a double
## click is the list's "open" ([signal activated]), as ProfileCard does; the owner turns Enter into the same through the
## gui_input signal (it fires before the button's own handling).

## The row was double-clicked.
signal activated

## The roster member's uid or the applicant's board index (as text) this row shows.
var key: String = ""


func _init(variation: StringName = &"ListRow", row_size: Vector2 = Vector2.ZERO) -> void:
	toggle_mode = true
	theme_type_variation = variation
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = row_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.double_click:
		activated.emit()


## Adds [param control] at [param at] with [param box] size (zero keeps its size), never taking the mouse. Milestone 21
## step 1 (UI_DESIGN 33.2): an item well (GoodsTile.well, marked with UiMotion.HOVER_ICON_META) gets the item icons'
## hover reaction while this row is hovered (UiMotion.hover_icon).
func put(control: Control, at: Vector2, box: Vector2 = Vector2.ZERO) -> Control:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	MenuScreen.place(control, at, box)
	if control.has_meta(UiMotion.HOVER_ICON_META):
		var well_icon: Variant = control.get_meta(UiMotion.HOVER_ICON_META)
		if well_icon is TextureRect and is_instance_valid(well_icon):
			UiMotion.hover_icon(self, well_icon as TextureRect)
	return control
