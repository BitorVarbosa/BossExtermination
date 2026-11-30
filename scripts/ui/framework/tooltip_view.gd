class_name TooltipView
extends PanelContainer
## Lays out one TooltipContent as a tooltip panel (UI_DESIGN 5.1, 5.5): TipPanel > column of the header (icon,
## title, uppercase subtitle), the sections (separator, optional header, rows), the description and the footer,
## separated by 1-px rules and never with a blank first or last line. The panel is as wide as its widest line,
## between [constant MIN_WIDTH] and [constant MAX_WIDTH] px, and its text wraps at [constant WRAP_WIDTH]; the height
## follows the wrapped text (RichTextLabel.fit_content). The TooltipPresenter places it; the UI gallery and tests
## build it directly. Every look comes from the Theme (TipPanel, TipTitle, TipSubtitle, TipBody, TipSeparator,
## SectionHeader, TipFooter, ConditionChip, MiniHpBar); row colours come from the content.
##
## Text is escaped for BBCode, so content names cannot inject markup. Call [method show_content] once the view is in
## the tree, so its fonts resolve through the project theme.

## The narrowest panel.
const MIN_WIDTH := 96
## The widest panel.
const MAX_WIDTH := 248
## Where text wraps (the widest panel minus its 8 + 8 px content margins).
const WRAP_WIDTH := 232
## The header icon's side.
const ICON_SIZE := 32
## Space between the header icon and the titles.
const ICON_GAP := 4
## The width of a bar row's bar (UI_DESIGN 9.7: the 120×5 mini HP bar of tooltips).
const BAR_WIDTH := 120
## The height of a bar row's bar.
const BAR_HEIGHT := 5

## The content shown (null before [method show_content]).
var shown: TooltipContent = null
## Whether the rows marked [code]shift[/code] are shown.
var shift_rows: bool = false
## The inner width chosen for the current content.
var inner_width: int = 0


func _init() -> void:
	theme_type_variation = &"TipPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Rebuilds the panel for [param tip]. [param with_shift_rows] includes the rows marked shift; a non-empty
## [param compare_header] makes this the comparison panel (TipComparePanel with its header strip).
func show_content(tip: TooltipContent, with_shift_rows: bool = false, compare_header: String = "") -> void:
	shown = tip
	shift_rows = with_shift_rows
	theme_type_variation = &"TipComparePanel" if not compare_header.is_empty() else &"TipPanel"
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if tip == null:
		return
	inner_width = _measure_width(tip, compare_header)
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size = Vector2(inner_width, 0)
	add_child(column)
	var blocks := 0
	if not compare_header.is_empty():
		var strip := _label(compare_header, &"SectionHeader", true)
		column.add_child(strip)
		blocks += 1
	if not tip.title.is_empty() or not tip.subtitle.is_empty() or tip.icon != null:
		if blocks > 0:
			column.add_child(_spacer(4))
		column.add_child(_header(tip))
		blocks += 1
	for part: Dictionary in tip.sections:
		var rows := _visible_rows(part)
		var header := str(part.get("header", ""))
		if rows.is_empty() and header.is_empty():
			continue
		if blocks > 0:
			column.add_child(_separator())
		if not header.is_empty():
			column.add_child(_label(header, &"SectionHeader", true))
		_add_rows(column, rows)
		blocks += 1
	if not tip.description.is_empty():
		if blocks > 0:
			column.add_child(_separator())
		var muted := get_theme_color(&"muted_color", &"TipBody")
		column.add_child(_rich("[color=%s]%s[/color]" % [UiPalette.hex(muted), UiFormat.escape_bbcode(tip.description)]))
		blocks += 1
	if not tip.footer.is_empty():
		if blocks > 0:
			column.add_child(_separator())
		var footer := _label(tip.footer, &"TipFooter", true)
		footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		footer.custom_minimum_size = Vector2(inner_width, 0)
		column.add_child(footer)
	reset_size()


## The panel size the content needs (valid after [method show_content]; RichTextLabel heights settle a frame later).
func needed_size() -> Vector2:
	return get_combined_minimum_size()


# --- Building ------------------------------------------------------------------------------------------------------


func _header(tip: TooltipContent) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tip.icon != null:
		var picture := TextureRect.new()
		picture.texture = tip.icon
		picture.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# Gate C: BE's 128-px item art fits the 32-px well (DD's 32-px icons draw 1:1 as before).
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(picture)
	var titles := VBoxContainer.new()
	titles.theme_type_variation = &"StackColumn"
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(titles)
	if not tip.title.is_empty():
		var tinted := tip.title_color.a > 0.0
		var title_label := _label(tip.title, &"TipTitleTinted" if tinted else &"TipTitle", false)
		if tinted:
			title_label.self_modulate = tip.title_color
		if tip.title_suffix.is_empty():
			title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			title_label.custom_minimum_size = Vector2(_title_space(tip), 0)
			titles.add_child(title_label)
		else:
			titles.add_child(_title_line(tip, title_label))
	if not tip.subtitle.is_empty():
		var subtitle_label := _label(tip.subtitle, &"TipSubtitle", true)
		subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle_label.custom_minimum_size = Vector2(_title_space(tip), 0)
		titles.add_child(subtitle_label)
	# UI_DESIGN 34.2: an enemy's level badge, right-aligned on the title row.
	if tip.title_level > 0:
		var badge := LevelBadge.make(tip.title_level, tip.title_level_tone)
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(badge)
	# Milestone 22 step 4 (UI_DESIGN 34.7): an item's quality numeral, boxed at the right of the title row.
	if tip.title_quality > 0:
		var pip := _label(str(tip.title_quality), &"QualityPip", false)
		pip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(pip)
	return row


## The title and its suffix (" ×5", in the suffix colour, text_muted by default) on one line, both in the title font.
## A title too long for the line wraps; the suffix then follows its block, bottom-aligned.
func _title_line(tip: TooltipContent, title_label: Label) -> Control:
	var line := HBoxContainer.new()
	line.theme_type_variation = &"StackRow"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var space := _title_space(tip)
	var suffix_width := _text_width(tip.title_suffix, &"TipTitle", false)
	if _text_width(tip.title, &"TipTitle", false) + suffix_width > space:
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.custom_minimum_size = Vector2(maxf(1.0, space - suffix_width), 0)
	line.add_child(title_label)
	var suffix := _label(tip.title_suffix, &"TipTitleTinted", false)
	suffix.self_modulate = tip.title_suffix_color if tip.title_suffix_color.a > 0.0 \
			else get_theme_color(&"muted_color", &"TipBody")
	suffix.size_flags_vertical = Control.SIZE_SHRINK_END
	line.add_child(suffix)
	return line


## The title-suffix label of the shown content (null without a suffix; tests).
func title_suffix_label() -> Label:
	for node: Node in find_children("*", "Label", true, false):
		var label := node as Label
		if shown != null and not shown.title_suffix.is_empty() and label.text == shown.title_suffix:
			return label
	return null


func _add_rows(column: VBoxContainer, rows: Array[Dictionary]) -> void:
	var text_lines := PackedStringArray()
	for line: Dictionary in rows:
		var kind: StringName = line.get("kind", TooltipContent.ROW_TEXT)
		if kind == TooltipContent.ROW_TEXT:
			text_lines.append(StatIcons.bbcode(str(line.get("icon", "")))
					+ _bbcode_line(str(line.get("text", "")), line.get("color", TooltipContent.DEFAULT_COLOR)))
			continue
		if kind == TooltipContent.ROW_PARTS:
			text_lines.append(_bbcode_parts(line.get("parts", [])))
			continue
		if not text_lines.is_empty():
			column.add_child(_rich("\n".join(text_lines)))
			text_lines.clear()
		if kind == TooltipContent.ROW_BAR:
			column.add_child(_bar_row(line))
		elif kind == TooltipContent.ROW_CHIPS:
			column.add_child(_chips_row(line))
	if not text_lines.is_empty():
		column.add_child(_rich("\n".join(text_lines)))


func _bar_row(line: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"MiniHpBar"
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = float(line.get("fraction", 0.0))
	bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var text := str(line.get("text", ""))
	if not text.is_empty():
		row.add_child(_rich(_bbcode_line(text, line.get("color", TooltipContent.DEFAULT_COLOR)),
				inner_width - BAR_WIDTH - 4))
	return row


func _chips_row(line: Dictionary) -> Control:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.custom_minimum_size = Vector2(inner_width, 0)
	for chip: Dictionary in line.get("chips", []):
		var tag := UiChip.new()
		tag.theme_type_variation = &"ConditionChip"
		tag.text = str(chip.get("text", ""))
		tag.tint = chip.get("color", Color.WHITE)
		flow.add_child(tag)
	return flow


func _rich(bbcode: String, width: int = -1) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.theme_type_variation = &"TipBody"
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.selection_enabled = false
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rich.focus_mode = Control.FOCUS_NONE
	rich.custom_minimum_size = Vector2(inner_width if width < 0 else width, 0)
	rich.text = bbcode
	return rich


func _label(text: String, variation: StringName, upper: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.uppercase = upper
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _separator() -> HSeparator:
	var rule := HSeparator.new()
	rule.theme_type_variation = &"TipSeparator"
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _spacer(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _bbcode_line(text: String, color: Color) -> String:
	var safe := UiFormat.escape_bbcode(text)
	if color.a <= 0.0:
		return safe
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), safe]


## One rich-text line of coloured parts, each escaped and coloured on its own.
func _bbcode_parts(parts: Array) -> String:
	var out := ""
	for part: Variant in parts:
		if part is Dictionary:
			var entry := part as Dictionary
			out += StatIcons.bbcode(str(entry.get("icon", ""))) 					+ _bbcode_line(str(entry.get("text", "")), entry.get("color", TooltipContent.DEFAULT_COLOR))
	return out


func _visible_rows(part: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: Dictionary in part.get("rows", []):
		if bool(line.get("shift", false)) and not shift_rows:
			continue
		out.append(line)
	return out


# --- Measuring -----------------------------------------------------------------------------------------------------


## The width left for the titles beside the icon (and, addition UI_DESIGN 34.2, beside the level badge).
func _title_space(tip: TooltipContent) -> int:
	return inner_width - (ICON_SIZE + ICON_GAP if tip.icon != null else 0) - ceili(_badge_space(tip))


## Addition (UI_DESIGN 34.2): the width the title row's level badge takes with its gap (0 without one): the chip's
## text in its variation, its margins and, for "Lv ??", the skull.
func _badge_space(tip: TooltipContent) -> float:
	var pip := _pip_space(tip)
	if tip.title_level <= 0:
		return pip
	var variation := LevelBadge.variation_of(tip.title_level_tone)
	var width := _text_width(Levels.level_text(tip.title_level, tip.title_level_tone), variation, false)
	var box := get_theme_stylebox(&"normal", variation)
	if box != null:
		width += box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	if tip.title_level_tone == Enums.GapTone.UNKNOWN:
		width += UiGlyphs.CELL + LevelBadge.SKULL_GAP
	var gap := get_theme_constant(&"separation", &"GapRow")
	return width + float(gap) + pip


## Addition (milestone 22 step 4, UI_DESIGN 34.7): the width the title row's quality numeral takes with its gap (0 for
## none).
func _pip_space(tip: TooltipContent) -> float:
	if tip.title_quality <= 0:
		return 0.0
	var width := _text_width(str(tip.title_quality), &"QualityPip", false)
	var box := get_theme_stylebox(&"normal", &"QualityPip")
	if box != null:
		width += box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	return width + float(get_theme_constant(&"separation", &"GapRow"))


## The inner width: the widest unwrapped line, clamped to [MIN_WIDTH - margins, WRAP_WIDTH].
func _measure_width(tip: TooltipContent, compare_header: String) -> int:
	var widest := 0.0
	var icon_space := ICON_SIZE + ICON_GAP if tip.icon != null else 0
	widest = maxf(widest, _text_width(tip.title, &"TipTitle", false) + _text_width(tip.title_suffix, &"TipTitle", false)
			+ icon_space + _badge_space(tip))
	# Addition (UI_DESIGN 34.2): the subtitle shares the titles' column beside the level badge.
	widest = maxf(widest, _text_width(tip.subtitle, &"TipSubtitle", true) + icon_space + _badge_space(tip))
	widest = maxf(widest, _text_width(compare_header, &"SectionHeader", true))
	for part: Dictionary in tip.sections:
		widest = maxf(widest, _text_width(str(part.get("header", "")), &"SectionHeader", true))
		for line: Dictionary in _visible_rows(part):
			var kind: StringName = line.get("kind", TooltipContent.ROW_TEXT)
			if kind == TooltipContent.ROW_TEXT:
				widest = maxf(widest, _rich_width(str(line.get("text", ""))) + _icon_width(str(line.get("icon", ""))))
			elif kind == TooltipContent.ROW_PARTS:
				var icons := 0.0
				for piece: Variant in line.get("parts", []):
					if piece is Dictionary:
						icons += _icon_width(str((piece as Dictionary).get("icon", "")))
				widest = maxf(widest, _rich_width(TooltipContent.parts_text(line.get("parts", []))) + icons)
			elif kind == TooltipContent.ROW_BAR:
				widest = maxf(widest, BAR_WIDTH + 4 + _rich_width(str(line.get("text", ""))))
			elif kind == TooltipContent.ROW_CHIPS:
				var chips_width := 0.0
				for chip: Dictionary in line.get("chips", []):
					chips_width += _text_width(str(chip.get("text", "")), &"ConditionChip", true) + 8 + 4
				widest = maxf(widest, chips_width - 4)
	widest = maxf(widest, _rich_width(tip.description))
	widest = maxf(widest, _text_width(tip.footer, &"TipFooter", true))
	var margins := _panel_margins()
	return clampi(ceili(widest), MIN_WIDTH - margins, WRAP_WIDTH)


# Addition (DECISIONS UL3): the room an inline icon takes on a line: its side and the space after it (0 for none).
func _icon_width(icon_name: String) -> float:
	if StatIcons.bbcode(icon_name).is_empty():
		return 0.0
	return StatIcons.SIZE + _rich_width(" ")


func _panel_margins() -> int:
	var box := get_theme_stylebox(&"panel", theme_type_variation)
	if box == null:
		return 16
	return int(box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT))


func _text_width(text: String, variation: StringName, upper: bool) -> float:
	if text.is_empty():
		return 0.0
	var font := get_theme_font(&"font", variation)
	var size_px := get_theme_font_size(&"font_size", variation)
	if font == null:
		return 0.0
	var shown_text := text.to_upper() if upper else text
	var widest := 0.0
	for part: String in shown_text.split("\n"):
		widest = maxf(widest, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x)
	return widest


func _rich_width(text: String) -> float:
	if text.is_empty():
		return 0.0
	var font := get_theme_font(&"normal_font", &"TipBody")
	var size_px := get_theme_font_size(&"normal_font_size", &"TipBody")
	if font == null:
		return 0.0
	var widest := 0.0
	for part: String in text.split("\n"):
		widest = maxf(widest, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x)
	return widest
