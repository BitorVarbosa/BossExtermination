class_name GoodsTile
extends GuildRow
## One tile of the Market's goods shelf (UI_DESIGN 14.4): the good's icon in a well framed in its rarity colour, the
## rarity word, the name in the rarity colour, the price and the news arrow, and its states (selected, SOLD, too dear;
## reserved and the estate sale in step 2). Rarity is a data colour from the content (9.2), never a filled tile. A
## toggle button (GuildRow) of the GoodsTile variation: the owner keeps one pressed, the selection.

## The tile's size.
const SIZE := Vector2(72, 106)
## The icon shader of a SOLD good (SlotView's).
const _DESATURATE := preload("res://scripts/ui/framework/desaturate.gdshader")
## The reservation icon (UI_DESIGN 14.4).
const KEY_ICON_PATH := "res://assets/dcss/item/misc/key.png"
## A SOLD tile's alpha.
const SOLD_ALPHA := 0.45
## Addition (DECISIONS UL4): the price row's left edge (the coin, then the price).
const PRICE_X := 3

## The slot this tile shows.
var slot: int = -1

var _well: Control
var _word: Label
var _name: Label
var _price: Label
var _arrow: HBoxContainer
var _note: Label
var _sold: Label
var _coin: TextureRect


func _init() -> void:
	super(&"GoodsTile", SIZE)


## Shows [param good] (null clears the tile); [param shortfall] above 0 marks it too dear (its price in danger),
## [param sold] marks it SOLD for this profile, [param _news_on] showed the news arrow (step 2). Addition (milestone 22
## step 4, UI_DESIGN 34.7): [param wear_note] is what the selected hero lacks to wear it ("LV 20", "STR 27";
## MarketText.wear_note), shown in danger in the note's place. Amended (2026-11-14, DECISIONS UL4, the user's word):
## the "NEED 80" note is gone (a large price pushed it out of the tile); the price stands alone behind the gold coin
## (StatIcons.GOLD), in danger while too dear.
## Amended (2026-11-14, DECISIONS UL4 as amended): the news's percent shows on the Market's header only (the user's
## third list), so [param _news_on] and [param _news_note] no longer draw anything on the tile.
func show_good(good: MarketGood, game: GameConfig, sold: bool, shortfall: int, _news_on: bool,
		wear_note: String = "", _news_note: String = "") -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	theme_type_variation = &"GoodsTile"
	slot = good.slot if good != null else -1
	key = str(slot)
	modulate.a = SOLD_ALPHA if sold else 1.0
	if good == null or good.item == null:
		return
	var color := ItemText.rarity_color(good.item, game)
	_well = put(well(good.item, game, Vector2(40, 40), sold), Vector2(16, 4), Vector2(40, 40))
	_word = _centred(Enums.rarity_name(int(good.item.rarity)).to_upper(), &"MicroLabel", 46, 11)
	_word.add_theme_color_override(&"font_color", color)
	_name = _centred(good.item.display_name, &"BodyLabel", 56, 30, true)
	_name.add_theme_color_override(&"font_color", color)
	_price = MenuScreen.make_label(str(good.price), &"MutedLabel" if sold else (&"DangerLabel" if shortfall > 0
			else &"GoldLabel"))
	var coin := StatIcons.rect(StatIcons.GOLD)
	if coin != null:
		_coin = put(coin, Vector2(PRICE_X, 88), Vector2(StatIcons.SIZE, StatIcons.SIZE)) as TextureRect
		put(_price, Vector2(PRICE_X + StatIcons.SIZE + 2, 87), Vector2(_price.get_combined_minimum_size().x, 15))
	else:
		put(_price, Vector2(PRICE_X, 87), Vector2(_price.get_combined_minimum_size().x, 15))
	if sold:
		_sold = MenuScreen.make_label("SOLD", &"BadgeSold")
		var chip := _sold.get_combined_minimum_size()
		put(_sold, Vector2(floorf((SIZE.x - chip.x) / 2.0), 44), chip)
	elif not wear_note.is_empty():
		_note = MenuScreen.make_label(wear_note, &"MicroDangerLabel")
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		put(_note, Vector2(30, 89), Vector2(38, 11))
	elif good.estate:
		_note = MenuScreen.make_label("+1 SLOT", &"MicroInfoLabel")
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		put(_note, Vector2(30, 89), Vector2(38, 11))
	# Amended (2026-11-14, DECISIONS UL4 as amended, the user's third list): no news tag on the tile; the header's news
	# chips say what moves (MarketText.news_effect).
	if good.estate:
		# The estate sale's tile wears its rarity on its own border too (UI_DESIGN 14.4, step 2): a data colour.
		var frame := ReferenceRect.new()
		frame.editor_only = false
		frame.border_width = 1.0
		frame.border_color = color
		put(frame, Vector2.ZERO, SIZE)


## The slot this profile reserved today (UI_DESIGN 14.4, step 2): a dashed tile, the key in a plain well, "RESERVED"
## and "moved to your shelf", no price.
func show_reserved(good: MarketGood) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	theme_type_variation = &"GoodsTileDashed"
	slot = good.slot
	key = str(slot)
	modulate.a = 1.0
	var picture := TextureRect.new()
	picture.texture = load(KEY_ICON_PATH) as Texture2D
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var holder := Panel.new()
	holder.theme_type_variation = &"InsetPanel"
	put(holder, Vector2(16, 4), Vector2(40, 40))
	put(picture, Vector2(16, 4), Vector2(40, 40))
	_word = _centred("RESERVED", &"MicroGoldLabel", 46, 11)
	_name = _centred("moved to your shelf", &"MutedLabel", 56, 30, true)


## Addition (DECISIONS UL4; tests): whether the price shows the gold coin.
func has_coin() -> bool:
	return _coin != null and is_instance_valid(_coin) and _coin.get_parent() == self


## Addition (DECISIONS UL4; tests): the price label's right end, in the tile's pixels (0 without a price).
func price_end() -> float:
	if _price == null or not is_instance_valid(_price) or _price.get_parent() != self:
		return 0.0
	return _price.position.x + _price.size.x


## The texts of the tile, top to bottom (tests): the rarity word, the name, the price and the state or arrow.
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for label: Label in [_word, _name, _price, _note, _sold]:
		if label != null and is_instance_valid(label) and label.get_parent() == self:
			out.append(label.text)
	if _arrow != null and is_instance_valid(_arrow) and _arrow.get_parent() == self:
		out.append(arrow_text(_arrow))
	return out


## A well of [param box] size holding [param def]'s icon, framed in its rarity colour (UI_DESIGN 14.4); a desaturated
## icon when [param dim].
static func well(def: ItemDef, game: GameConfig, box: Vector2, dim: bool = false) -> Control:
	var panel := Panel.new()
	panel.theme_type_variation = &"InsetPanel"
	panel.custom_minimum_size = box
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = def.icon if def != null else null
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if box.x < 64 else TextureRect.STRETCH_SCALE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := 64.0 if box.x >= 68 else 32.0
	picture.position = ((box - Vector2(side, side)) / 2.0).floor()
	picture.size = Vector2(side, side)
	if dim:
		var grey := ShaderMaterial.new()
		grey.shader = _DESATURATE
		picture.material = grey
	panel.add_child(picture)
	# Milestone 21 step 1 (UI_DESIGN 33.2): the icon hops when the tile or row holding the well is hovered (GuildRow.put).
	if def != null:
		panel.set_meta(UiMotion.HOVER_ICON_META, picture)
	if def != null:
		var frame := ReferenceRect.new()
		frame.editor_only = false
		frame.border_width = 1.0
		frame.border_color = ItemText.rarity_color(def, game)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.position = Vector2.ZERO
		frame.size = box
		panel.add_child(frame)
	return panel


## A news arrow: the tri_up or tri_down glyph and "20%"; a rise is `warning` and a fall `success` on the Buy tab,
## swapped when [param selling] (UI_DESIGN 14.1, 14.7).
static func arrow(percent: int, selling: bool) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rise := percent > 0
	var good_news := rise == selling
	var glyph := TextureRect.new()
	glyph.texture = UiGlyphs.texture(&"tri_up" if rise else &"tri_down")
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	glyph.custom_minimum_size = Vector2(8, 11)
	glyph.modulate = UiPalette.SUCCESS if good_news else UiPalette.WARNING
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(glyph)
	var label := MenuScreen.make_label("%d%%" % absi(percent), &"MicroSuccessLabel" if good_news
			else &"MicroWarningLabel")
	box.add_child(label)
	box.set_meta(&"text", ("+" if rise else "-") + label.text)
	return box


## The text an [method arrow] stands for ("+20%", "-15%").
static func arrow_text(box: HBoxContainer) -> String:
	return str(box.get_meta(&"text", ""))


# A centred label across the tile at [param y]; [param two_lines] breaks it into two lines at most, clipped with "…" (set
# before it is placed, so the label takes the tile's width instead of its one-line width).
func _centred(words: String, variation: StringName, y: float, height: float, two_lines: bool = false) -> Label:
	var label := MenuScreen.make_label(words, variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if two_lines:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
	put(label, Vector2(4, y), Vector2(SIZE.x - 8, height))
	return label
