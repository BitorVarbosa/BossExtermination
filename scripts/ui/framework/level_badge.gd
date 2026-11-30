class_name LevelBadge
extends HBoxContainer
## The "Lv 42" chip (UI_DESIGN 34.1, 34.2; DECISIONS LV6; ARCHITECTURE §41.6, M4): micro text in the gap's colour on a
## dark inset with a 1-px border of the same colour, its look from the Theme's LevelBadge variations (one a tone);
## more than 10 levels above the hero it reads "Lv ??" after the 8×8 skull glyph, tinted with the variation's own font
## colour. The enemy tooltip, the In-view rows, the target card, Inspect and the champion door's window show it; the
## level and its tone come from the core (MonsterLevels.tone_for), so the badge never computes a gap itself.

## The Theme variation of each Enums.GapTone.
const VARIATIONS := {
	Enums.GapTone.TRIVIAL: &"LevelBadgeTrivial",
	Enums.GapTone.EASY: &"LevelBadgeEasy",
	Enums.GapTone.EVEN: &"LevelBadge",
	Enums.GapTone.HARD: &"LevelBadgeHard",
	Enums.GapTone.DEADLY: &"LevelBadgeDeadly",
	Enums.GapTone.UNKNOWN: &"LevelBadgeUnknown",
}
## The micro label variation of each Enums.GapTone (plain text in the gap's colour).
const GAP_LABELS := {
	Enums.GapTone.TRIVIAL: &"GapLabelTrivial",
	Enums.GapTone.EASY: &"GapLabelEasy",
	Enums.GapTone.EVEN: &"GapLabelEven",
	Enums.GapTone.HARD: &"GapLabelHard",
	Enums.GapTone.DEADLY: &"GapLabelDeadly",
	Enums.GapTone.UNKNOWN: &"GapLabelDeadly",
}
## Addition (milestone 22 step 2; UI_DESIGN 34.3, 34.4): the heading-sized and the banner-sized (micro bold 2x)
## labels in the gap's colours: the descent dialog's title, the floor banner's band line.
const GAP_HEADINGS := {
	Enums.GapTone.TRIVIAL: &"GapHeadingTrivial",
	Enums.GapTone.EASY: &"GapHeadingEasy",
	Enums.GapTone.EVEN: &"GapHeadingEven",
	Enums.GapTone.HARD: &"GapHeadingHard",
	Enums.GapTone.DEADLY: &"GapHeadingDeadly",
	Enums.GapTone.UNKNOWN: &"GapHeadingDeadly",
}
const GAP_BANNERS := {
	Enums.GapTone.TRIVIAL: &"GapBannerTrivial",
	Enums.GapTone.EASY: &"GapBannerEasy",
	Enums.GapTone.EVEN: &"GapBannerEven",
	Enums.GapTone.HARD: &"GapBannerHard",
	Enums.GapTone.DEADLY: &"GapBannerDeadly",
	Enums.GapTone.UNKNOWN: &"GapBannerDeadly",
}
## Addition (step 2): the gap's colour token of each tone, for BBCode spans (the descent dialog's party line).
const GAP_COLORS := {
	Enums.GapTone.TRIVIAL: UiPalette.GAP_TRIVIAL,
	Enums.GapTone.EASY: UiPalette.GAP_EASY,
	Enums.GapTone.EVEN: UiPalette.GAP_EVEN,
	Enums.GapTone.HARD: UiPalette.GAP_HARD,
	Enums.GapTone.DEADLY: UiPalette.GAP_DEADLY,
	Enums.GapTone.UNKNOWN: UiPalette.GAP_DEADLY,
}
## The gap of 1 px between the skull and the chip.
const SKULL_GAP := 1

## The level shown (0 hides the badge).
var level: int = 0
## Its Enums.GapTone.
var tone: int = Enums.GapTone.EVEN

var _skull: TextureRect
var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_theme_constant_override(&"separation", SKULL_GAP)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skull = TextureRect.new()
	_skull.texture = UiGlyphs.texture(&"skull")
	_skull.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skull.visible = false
	add_child(_skull)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_label)
	visible = false


## A badge showing [param level_value] in [param tone_value] (an Enums.GapTone).
static func make(level_value: int, tone_value: int) -> LevelBadge:
	var badge := LevelBadge.new()
	badge.show_level(level_value, tone_value)
	return badge


## The Theme variation of [param tone_value] (the even one for an unknown tone).
static func variation_of(tone_value: int) -> StringName:
	return VARIATIONS.get(tone_value, &"LevelBadge")


## The micro label variation in the colour of [param tone_value] (UI_DESIGN 34.2: GapLabelTrivial to GapLabelDeadly;
## "Lv ??" reads as deadly): the target card's "Level gap -16%", the bestiary's range.
static func label_variation_of(tone_value: int) -> StringName:
	return GAP_LABELS.get(tone_value, &"GapLabelEven")


## Addition (step 2): the heading label variation in the colour of [param tone_value] (GapHeadingTrivial to
## GapHeadingDeadly; "Lv ??" reads as deadly).
static func heading_variation_of(tone_value: int) -> StringName:
	return GAP_HEADINGS.get(tone_value, &"GapHeadingEven")


## Addition (step 2): the floor banner's line variation in the colour of [param tone_value] (GapBannerTrivial to
## GapBannerDeadly).
static func banner_variation_of(tone_value: int) -> StringName:
	return GAP_BANNERS.get(tone_value, &"GapBannerEven")


## Addition (step 2): [param content] in a BBCode span of [param tone_value]'s colour token, escaped.
static func tinted(content: String, tone_value: int) -> String:
	var color: Color = GAP_COLORS.get(tone_value, UiPalette.GAP_EVEN)
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), UiFormat.escape_bbcode(content)]


## Shows [param level_value] in [param tone_value]: "Lv 42" in the tone's variation, or the skull and "Lv ??" for
## UNKNOWN; a level of 0 or below hides the badge.
func show_level(level_value: int, tone_value: int) -> void:
	level = level_value
	tone = tone_value
	visible = level > 0
	_label.theme_type_variation = variation_of(tone)
	_label.text = Levels.level_text(level, tone)
	_skull.visible = tone == Enums.GapTone.UNKNOWN and level > 0
	_tint_skull()


## The chip's text ("Lv 42", "Lv ??"; tests and measures).
func text() -> String:
	return _label.text


## The chip's Label (tests).
func label() -> Label:
	return _label


## True when the skull shows ("Lv ??").
func has_skull() -> bool:
	return _skull.visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_tint_skull()


# The skull takes the unknown chip's own font colour from the Theme (gap_deadly), so no colour is written here.
func _tint_skull() -> void:
	if _skull == null or _label == null:
		return
	_skull.self_modulate = _label.get_theme_color(&"font_color", variation_of(Enums.GapTone.UNKNOWN))
