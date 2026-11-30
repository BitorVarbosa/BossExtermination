class_name WorldFonts
extends RefCounted
## The fonts of the texts drawn in world space (UI_DESIGN 8.3, 7.5, 3.7, 9.4, 11.3): floating combat text, the
## predicted-damage labels, the KILL chips, step markers and danger-map numbers. They come from the project Theme's
## label variations, never from font files named here, so the skin changes them in one place (U8); the
## outline sizes are the values that draw exactly 1 px. BE phase C3 (C1's request): the Kelp & Coral theme's vector
## fonts (Doto, Handjet) draw 1 px at an outline size of 2 for every token (theme_recipes.OUTLINE_1PX). Internal to
## the world view (M11).

## Doto 900 (heading): hits, heals, conditions, alerts, predicted damage.
const HEADING := &"HeadingLabel"
## Doto 900 (title): crits and "Level 4!".
const TITLE := &"TitleLabel"
## Handjet (the body token): pickups and XP.
const BODY := &"BodyLabel"
## Handjet 600 (micro): tags under a number, danger-map numbers.
const MICRO := &"MicroLabel"
## Handjet 700 (micro bold): chips (KILL, KILL?, IMMUNE).
const MICRO_BOLD := &"MicroBoldLabel"
## Doto 900 at 18 (micro bold 2×): IMMUNE, WARDED, BLOCKED and the step markers.
const MICRO_BOLD_2X := &"MicroBold2xLabel"

## The outline size that draws exactly 1 px with each variation's font (UI_DESIGN 9.4).
const OUTLINES := {
	HEADING: 2, TITLE: 2, BODY: 2, MICRO: 2, MICRO_BOLD: 2, MICRO_BOLD_2X: 2,
}

static var _theme: Theme = null


## The project theme (gui/theme/custom), else Godot's default theme.
static func theme() -> Theme:
	if _theme == null:
		_theme = ThemeDB.get_project_theme()
		if _theme == null:
			_theme = ThemeDB.get_default_theme()
	return _theme


## The font of the label variation [param variation] (one of the constants), else the fallback font.
static func font(variation: StringName) -> Font:
	var t := theme()
	if t != null and t.has_font(&"font", variation):
		return t.get_font(&"font", variation)
	if t != null and t.has_default_font():
		return t.default_font
	return ThemeDB.fallback_font


## The font size of [param variation].
static func font_size(variation: StringName) -> int:
	var t := theme()
	if t != null and t.has_font_size(&"font_size", variation):
		return t.get_font_size(&"font_size", variation)
	return ThemeDB.fallback_font_size


## The 1-px outline size of [param variation]'s font (9.4).
static func outline_size(variation: StringName) -> int:
	return int(OUTLINES.get(variation, 2))


## The outline colour of [param variation] (border_lo in the placeholder skin).
static func outline_color(variation: StringName) -> Color:
	var t := theme()
	if t != null and t.has_color(&"font_outline_color", variation):
		return t.get_color(&"font_outline_color", variation)
	return UiPalette.BORDER_LO


## The text colour of a chip variation such as LethalChip (its "normal" box is [method chip_box]).
static func chip_font_color(variation: StringName) -> Color:
	var t := theme()
	if t != null and t.has_color(&"font_color", variation):
		return t.get_color(&"font_color", variation)
	return UiPalette.TEXT


## The background box of a chip variation (LethalChip, LethalChipCrit), or null.
static func chip_box(variation: StringName) -> StyleBox:
	var t := theme()
	if t != null and t.has_stylebox(&"normal", variation):
		return t.get_stylebox(&"normal", variation)
	return null
