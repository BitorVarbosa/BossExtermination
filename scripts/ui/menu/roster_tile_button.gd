class_name RosterTileButton
extends Button
## One tile of the Character Selection roster (GDD §2 S4 "Roster", review change 5, §16.2 S9; phase C5): a toggle
## button (RosterTile: the selection frame in the accent) with the character's 64-px portrait (its 128-px sprite at 1:2),
## its name in Doto (TileNameLabel) and its difficulty as 1-3 skulls in DD's gap tones (green, yellow, red). A locked
## tile (RosterTileLocked) keeps its place: the portrait as a dark silhouette, a lock glyph, the name and LOCKED; its
## tooltip names the requirement. An empty tile (RosterTileEmpty, "???") fills the grid and never selects.
##
## Motion (S9): DH's card spring (1.2 on hover or focus, a tilt kick toward the pointer) and the firm press; only the
## drawing moves. Colours come from the theme's variations and UiPalette tokens.

## Emitted on a double click (choose and begin).
signal activated

## The portrait's side (canvas px).
const PORTRAIT := 64
## The skulls' glyph side and gap.
const SKULL := 8
const SKULL_GAP := 3

## The tile's character (null for an empty tile).
var card: RosterCardDef = null

var _portrait: TextureRect
var _name: Label
var _locked_chip: Label
var _lock: TextureRect


func _init(card_def: RosterCardDef = null) -> void:
	card = card_def
	toggle_mode = true
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	focus_mode = Control.FOCUS_ALL if card != null else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if card != null else Control.CURSOR_ARROW
	if card == null:
		theme_type_variation = &"RosterTileEmpty"
		disabled = true
	elif card.is_locked():
		theme_type_variation = &"RosterTileLocked"
	else:
		theme_type_variation = &"RosterTile"
	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_portrait)
	_name = Label.new()
	_name.theme_type_variation = &"TileNameLabel"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	_locked_chip = Label.new()
	_locked_chip.theme_type_variation = &"LockedChip"
	_locked_chip.text = "LOCKED"
	_locked_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_locked_chip)
	_lock = TextureRect.new()
	_lock.texture = UiGlyphs.texture(&"lock")
	_lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lock)
	if card != null:
		_portrait.texture = card.sprite_texture()
		_name.text = card.name_text()
	else:
		_name.text = "???"
	var locked := card != null and card.is_locked()
	_locked_chip.visible = locked
	_lock.visible = locked
	if locked:
		# The dark silhouette of GDD §2 S4: the sprite's shape in the silhouette token.
		_portrait.self_modulate = UiPalette.SILHOUETTE
	_portrait.visible = card != null
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_on_focus.bind(true))
	focus_exited.connect(_on_focus.bind(false))
	button_down.connect(func() -> void: MenuMotion.press(self))
	resized.connect(_place)


## Whether the tile's character is locked.
func is_locked() -> bool:
	return card == null or card.is_locked()


## Whether this is an empty filler tile.
func is_empty() -> bool:
	return card == null


## The tile's name as shown.
func shown_name() -> String:
	return _name.text


## The portrait's colour (the silhouette token when locked; tests).
func portrait_modulate() -> Color:
	return _portrait.self_modulate


## The skulls' tone for a difficulty of [param skulls]: DD's gap tones (green Easy, yellow Medium, red Hard).
static func skull_tone(skulls: int) -> Color:
	match clampi(skulls, 1, 3):
		1:
			return UiPalette.GAP_EASY
		2:
			return UiPalette.GAP_EVEN
	return UiPalette.GAP_DEADLY


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.double_click \
			and card != null:
		activated.emit()
		accept_event()


func _draw() -> void:
	if card == null or card.is_locked():
		return
	# The difficulty's skulls in DD's gap tones (green Easy, yellow Medium, red Hard), filled up to the count.
	var skull := UiGlyphs.texture(&"skull")
	var count := card.skulls()
	var tone := skull_tone(count)
	var row := 3 * SKULL + 2 * SKULL_GAP
	var at := Vector2(floorf((size.x - row) / 2.0), size.y - SKULL - 7.0)
	for i: int in 3:
		var colour := tone if i < count else Color(UiPalette.TEXT_DIM, 0.45)
		if skull != null:
			draw_texture_rect(skull, Rect2(at + Vector2(i * (SKULL + SKULL_GAP), 0.0), Vector2(SKULL, SKULL)), false,
					colour)


func _place() -> void:
	_portrait.size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.position = Vector2(floorf((size.x - PORTRAIT) / 2.0), 8.0)
	var name_size := _name.get_combined_minimum_size()
	_name.position = Vector2(2.0, _portrait.position.y + PORTRAIT + 2.0)
	_name.size = Vector2(size.x - 4.0, name_size.y)
	if card == null:
		_name.position.y = floorf((size.y - name_size.y) / 2.0)
	var chip := _locked_chip.get_combined_minimum_size()
	_locked_chip.size = chip
	_locked_chip.position = Vector2(floorf((size.x - chip.x) / 2.0), size.y - chip.y - 6.0)
	_lock.size = Vector2(8, 8)
	_lock.position = Vector2(size.x - 14.0, 6.0)
	queue_redraw()


func _on_hover(on: bool) -> void:
	if card == null:
		return
	var side := signf(get_local_mouse_position().x - size.x / 2.0) if on else 0.0
	MenuMotion.hover(self, on or has_focus(), UiSpring.CARD_HOVER, side)
	z_index = 1 if on or has_focus() else 0
	if on:
		Audio.play(&"ui_hover")


func _on_focus(on: bool) -> void:
	if card == null:
		return
	MenuMotion.hover(self, on or is_hovered(), UiSpring.CARD_HOVER, MenuMotion.random_side() if on else 0.0)
	z_index = 1 if on or is_hovered() else 0
