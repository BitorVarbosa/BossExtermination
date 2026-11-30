class_name LibraryTile
extends BaseButton
## A page tile of the Library's grid (UI_DESIGN 20.3, 33.8; fix/library-first-show, ARCHITECTURE §40.10): a toggle
## button (pressed: the chosen page) that draws the theme's GoodsTile boxes itself, exactly as a Button of that variation
## draws them (normal, hover, pressed, hover_pressed), without a Button's text and icon machinery. The Library's tiles
## were GuildRow buttons, and building a Button costs about 0.2 ms (its theme items and text buffer): a book's ~500
## tiles took over 0.1 s to build. This tile costs about a sixth of that, so a book builds in a few frames' time. Its
## children (the picture, an item's well, the initials, the corner square) are placed by the Library with [method put]
## and react to its hover as GuildRow's did; the framework dresses it as any button (UiSounds' hover cue).

## The page's index (as text) this tile shows.
var key: String = ""


func _init(tile_size: Vector2 = Vector2.ZERO) -> void:
	toggle_mode = true
	theme_type_variation = &"GoodsTile"
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = tile_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true


## Adds [param control] at [param at] with [param box] size (zero keeps its size), never taking the mouse; an item well
## (GoodsTile.well, marked with UiMotion.HOVER_ICON_META) gets the item icons' hover reaction while this tile is hovered
## (UiMotion.hover_icon), as GuildRow.put does.
func put(control: Control, at: Vector2, box: Vector2 = Vector2.ZERO) -> Control:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	MenuScreen.place(control, at, box)
	if control.has_meta(UiMotion.HOVER_ICON_META):
		var well_icon: Variant = control.get_meta(UiMotion.HOVER_ICON_META)
		if well_icon is TextureRect and is_instance_valid(well_icon):
			UiMotion.hover_icon(self, well_icon as TextureRect)
	return control


## The theme box drawn now, by the button's state as Button chooses it: hover_pressed (pressed when the theme has none)
## while the chosen page is hovered, pressed, hover, disabled, else normal.
func style_name() -> StringName:
	match get_draw_mode():
		DRAW_PRESSED:
			return &"pressed"
		DRAW_HOVER:
			return &"hover"
		DRAW_HOVER_PRESSED:
			return &"hover_pressed" if has_theme_stylebox(&"hover_pressed") else &"pressed"
		DRAW_DISABLED:
			return &"disabled"
	return &"normal"


func _draw() -> void:
	var box := get_theme_stylebox(style_name())
	if box != null:
		draw_style_box(box, Rect2(Vector2.ZERO, size))
