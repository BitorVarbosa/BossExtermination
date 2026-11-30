class_name TooltipContent
extends RefCounted
## What one tooltip says (UI_DESIGN 5.1, 5.5): a header (icon, title in its colour, uppercase subtitle), sections
## (an optional header and rows of text in a colour, a small bar, or chips), a description and a footer, plus how the
## Overlay places it (the owner kind of UI_DESIGN 5.3). The tooltip builders of M13/M14 fill it from game objects
## with UiFormat texts; the Overlay's presenter lays it out and keeps it fresh (refresh_tooltip). Text is plain:
## the presenter escapes it for rich text, so content names can never inject BBCode.
##
## A content may carry a comparison content (the equipped item, UI_DESIGN 5.6.1) shown beside it while Shift is
## held, and rows marked [code]shift[/code] (formula lines, 5.6.2) that only show while Shift is held.
##
## Lines of several colours (the 5.6 templates): [method row_parts] builds one line from coloured parts ("Attack  4 »
## 8" in text and "+4" in success; "Resists: " and "Cold 40%" in its element colour), and [method with_title_suffix]
## adds a suffix after the title in its own colour (" ×5" in text_muted after a rarity-coloured name).
##
## Builder style: [code]TooltipContent.new().titled("Long Sword", rarity_color, "Uncommon sword · right hand")
## .section().row("+4 Attack", UiPalette.TIP_STAT).with_footer("Double-click: equip (1 turn)")[/code].

## How a tooltip is placed relative to its owner (UI_DESIGN 5.3): the order in which sides are tried.
enum Placement {
	## A sidebar element: left of the sidebar (top-aligned with the anchor), then below, then above.
	SIDEBAR,
	## A hotbar slot: left of the sidebar (top-aligned with the slot), then above, then below.
	HOTBAR,
	## A slot or row in the RIGHT dock: left of the window, then right, then below, then above.
	RIGHT_DOCK,
	## A slot or row in the LEFT dock: right of the window, then left, then below, then above.
	LEFT_DOCK,
	## A world entity or cell: right of the cell, then left, above, below; never over the sidebar or the hero's cell.
	WORLD,
	## A menu control (and the default): right, then left, then below, then above.
	MENU,
}

## Row kind: a line of text.
const ROW_TEXT := &"text"
## Row kind: a small bar with a label ("HP [####--] 9/14", UI_DESIGN 5.6.4).
const ROW_BAR := &"bar"
## Row kind: a line of chips (condition chips).
const ROW_CHIPS := &"chips"
## Row kind: one line of text parts, each in its own colour.
const ROW_PARTS := &"parts"
## "No colour": the row uses the panel's default text colour.
const DEFAULT_COLOR := Color(0, 0, 0, 0)

## Optional 32×32 icon at the left of the header.
var icon: Texture2D = null
## The title (heading font).
var title: String = ""
## The title colour (a rarity, element or condition colour); [constant DEFAULT_COLOR] = the theme's text colour.
var title_color: Color = DEFAULT_COLOR
## Text drawn right after the title in the title's font, in [member title_suffix_color] (" ×5" for a stack, 5.6.1).
var title_suffix: String = ""
## The suffix colour; [constant DEFAULT_COLOR] = the muted text colour (text_muted).
var title_suffix_color: Color = DEFAULT_COLOR
## The subtitle, shown in uppercase micro text under the title.
var subtitle: String = ""
## The sections in order: each [code]{"header": String, "rows": Array[Dictionary]}[/code]. A row is
## [code]{"kind": ROW_TEXT, "text": String, "color": Color, "shift": bool}[/code], or a bar
## [code]{"kind": ROW_BAR, "fraction": float, "text": String, "color": Color, "shift": bool}[/code], or chips
## [code]{"kind": ROW_CHIPS, "chips": Array[Dictionary] ({"text", "color"}), "shift": bool}[/code], or a line of
## coloured parts [code]{"kind": ROW_PARTS, "parts": Array[Dictionary] ({"text", "color"}), "shift": bool}[/code].
var sections: Array[Dictionary] = []
## A longer text after the sections (muted, wrapped).
var description: String = ""
## Key and mouse hints at the bottom (micro, muted, wrapped).
var footer: String = ""
## How the Overlay places the panel ([enum Placement]).
var placement: Placement = Placement.MENU
## Optional anchor in canvas coordinates. It replaces the owner's own rect (needed for owners that are not
## CanvasItems, such as an entity id, and for world cells).
var anchor_rect: Rect2 = Rect2()
## Optional rect whose sides are tried for SIDEBAR, HOTBAR and the docks (the sidebar or the window); empty = the
## anchor itself.
var frame_rect: Rect2 = Rect2()
## Optional area the panel must stay inside (a world tooltip uses the map area: never over the sidebar); empty = the
## whole canvas.
var bounds_rect: Rect2 = Rect2()
## Rects the panel must not cover (the hero's cell for world tooltips).
var avoid_rects: Array[Rect2] = []
## The comparison panel shown beside this one while Shift is held (an equipped item), or null.
var compare: TooltipContent = null
## The 13-px header strip of the comparison panel ("EQUIPPED · RIGHT HAND").
var compare_header: String = ""
## Addition (UI_DESIGN 34.2; DECISIONS LV6): the level shown in a LevelBadge right-aligned on the title row ("Lv 4",
## an enemy's); 0 = no badge.
var title_level: int = 0
## Addition (34.2): the Enums.GapTone of [member title_level] (its colour; UNKNOWN shows the skull and "Lv ??").
var title_level_tone: int = Enums.GapTone.EVEN
## Addition (milestone 22 step 4, UI_DESIGN 34.7; DECISIONS LV16): an item's quality numeral boxed at the right of the
## title row ("3" for Superior, a QualityPip); 0 = none (Basic).
var title_quality: int = 0


## Sets the header; returns this content for chaining.
func titled(title_text: String, color: Color = DEFAULT_COLOR, subtitle_text: String = "",
		icon_texture: Texture2D = null) -> TooltipContent:
	title = title_text
	title_color = color
	subtitle = subtitle_text
	icon = icon_texture
	return self


## Sets the title suffix ([param text] in [param color]; the default colour is text_muted): " ×5" after a stack's
## name (UI_DESIGN 5.6.1). Returns this content.
func with_title_suffix(text: String, color: Color = DEFAULT_COLOR) -> TooltipContent:
	title_suffix = text
	title_suffix_color = color
	return self


## Starts a new section with an optional [param header]; following rows go into it. Returns this content.
func section(header: String = "") -> TooltipContent:
	var rows: Array[Dictionary] = []
	sections.append({"header": header, "rows": rows})
	return self


## Adds a text row to the last section (one is started when there is none). [param shift_only] shows it only while
## Shift is held. Returns this content. Addition (DECISIONS UL3): [param icon_name] (a StatIcons name, "" for none) is
## drawn before the text.
func row(text: String, color: Color = DEFAULT_COLOR, shift_only: bool = false, icon_name: String = "") -> TooltipContent:
	_rows().append({"kind": ROW_TEXT, "text": text, "color": color, "shift": shift_only, "icon": icon_name})
	return self


## Addition (DECISIONS UL3; UI_DESIGN 40.3): a text row in [param style]'s colour and icon (TipStyle: [code]{"color",
## "icon"}[/code]). Returns this content.
func styled_row(text: String, style: Dictionary, shift_only: bool = false) -> TooltipContent:
	return row(text, style.get("color", DEFAULT_COLOR), shift_only, str(style.get("icon", "")))


## Adds one line made of [param parts] ([code]{"text": String, "color": Color}[/code] each, in order; a part without
## a colour uses the panel's text colour; addition, DECISIONS UL3: a part's [code]"icon"[/code], a StatIcons name, is
## drawn before its text) to the last section: "Attack  4 » 8  " in text then "+4" in success, or
## "Resists: " then "Cold 40%" and "Shadow 50%" in their element colours. Each part is escaped for BBCode on its own.
## [param shift_only] shows it only while Shift is held. Returns this content.
func row_parts(parts: Array[Dictionary], shift_only: bool = false) -> TooltipContent:
	_rows().append({"kind": ROW_PARTS, "parts": parts, "shift": shift_only})
	return self


## The plain text of a [constant ROW_PARTS] row (its parts joined), for measuring and tests.
static func parts_text(parts: Array) -> String:
	var text := ""
	for part: Variant in parts:
		if part is Dictionary:
			text += str((part as Dictionary).get("text", ""))
	return text


## Adds a bar row ([param fraction] 0..1 filled, [param text] after it) to the last section. Returns this content.
func bar_row(fraction: float, text: String, color: Color = DEFAULT_COLOR) -> TooltipContent:
	_rows().append({"kind": ROW_BAR, "fraction": clampf(fraction, 0.0, 1.0), "text": text, "color": color,
			"shift": false})
	return self


## Adds a row of chips ([code]{"text": String, "color": Color}[/code] each) to the last section. Returns this content.
func chips_row(chips: Array[Dictionary]) -> TooltipContent:
	_rows().append({"kind": ROW_CHIPS, "chips": chips, "shift": false})
	return self


## Addition (UI_DESIGN 34.2): shows [param level] in a LevelBadge of [param tone] (an Enums.GapTone) at the right of
## the title row; a level of 0 shows none. Returns this content.
func with_level_badge(level: int, tone: int) -> TooltipContent:
	title_level = level
	title_level_tone = tone
	return self


## Addition (UI_DESIGN 34.7): shows [param q] (an Enums.Quality index) as the title row's QualityPip; 0 shows none.
## Returns this content.
func with_quality_pip(q: int) -> TooltipContent:
	title_quality = maxi(0, q)
	return self


## Sets the description; returns this content.
func described(text: String) -> TooltipContent:
	description = text
	return self


## Sets the footer; returns this content.
func with_footer(text: String) -> TooltipContent:
	footer = text
	return self


## Sets the placement (and optionally the frame rect); returns this content.
func placed(kind: Placement, frame: Rect2 = Rect2()) -> TooltipContent:
	placement = kind
	frame_rect = frame
	return self


## Sets the comparison panel; returns this content.
func compared_with(other: TooltipContent, header: String) -> TooltipContent:
	compare = other
	compare_header = header
	return self


## Whether any row only shows while Shift is held (the presenter then rebuilds when Shift changes).
func has_shift_rows() -> bool:
	for part: Dictionary in sections:
		for line: Dictionary in part.get("rows", []):
			if bool(line.get("shift", false)):
				return true
	return false


## Whether the content shows nothing at all.
func is_empty() -> bool:
	return title.is_empty() and title_suffix.is_empty() and subtitle.is_empty() and sections.is_empty() \
			and description.is_empty() and footer.is_empty() and icon == null


func _rows() -> Array[Dictionary]:
	if sections.is_empty():
		section()
	var rows: Array[Dictionary] = sections[sections.size() - 1]["rows"]
	return rows
