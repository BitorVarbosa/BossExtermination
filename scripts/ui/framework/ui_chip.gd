class_name UiChip
extends Label
## A small chip or badge (UI_DESIGN 10.5): a Label whose look is one of the chip variations (KeyCap, the Badge*
## family, ConditionChip, ThreatChip, LethalChip, CountBadge). A data colour (a condition's) reaches it through
## [member tint], which sets [code]self_modulate[/code]: the ConditionChip variation draws its frame and text in white,
## so the tint colours both and the skin stays replaceable (UI_DESIGN 10.1). Chips never take the mouse or focus.

## The data colour applied to the white parts (white = untinted).
var tint: Color = Color.WHITE:
	set(value):
		tint = value
		self_modulate = value


func _init(chip_text: String = "", variation: StringName = &"KeyCap") -> void:
	text = chip_text
	theme_type_variation = variation
	uppercase = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	vertical_alignment = VERTICAL_ALIGNMENT_TOP
