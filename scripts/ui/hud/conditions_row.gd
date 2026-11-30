class_name ConditionsRow
extends Control
## Sidebar row S12 (UI_DESIGN 3.3, 5.6.3): one condition chip per hero condition, newest first ("BURN 2": the stacks are
## the turns left of a decaying condition; a permanent one shows no number), the overflow folded into one "+N" chip; the
## row keeps its height when empty. Each chip shows its ConditionTooltips tooltip.
##
## The row is 224×13 at sidebar-local (8, 161). Chips are ConditionChip UiChips tinted with the content colour of their
## condition (ConditionDef.color, UI_DESIGN 9.2), 4 px apart; the "+N" chip lists the hidden conditions.
##
## Stealth (UI_DESIGN 22.2): while the party sneaks (RunSession.is_sneaking), a SneakChip "SNEAK" comes first, with its
## tooltip; the conditions fold into "+N" in the width it leaves.

## Proposed addition: The space between chips.
const GAP := 4
## Proposed addition: The row's width (UI_DESIGN 3.3 S12).
const ROW_WIDTH := 224
## Addition (UI_DESIGN 22.2): the SNEAK chip's text.
const SNEAK_TEXT := "Sneak"
## Addition (UI_DESIGN 22.2): the SNEAK chip tooltip's four lines.
const SNEAK_LINES: Array[String] = [
	"Enemies that have not noticed you see you from half as far, and only on a second look.",
	"You make no noise; attacks and chests still do.",
	"A step right after a step takes two turns.",
	"Your party sneaks with you and holds its fire.",
]

var _ctx: DungeonContext = null
var _chips: Array[UiChip] = []
var _shown: Array[ConditionInstance] = []
var _hidden: Array[ConditionInstance] = []
var _signature: String = "-"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true


## Proposed: Binds the row.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx


## Proposed: Shows [param instances] (application order; the row lists them newest first), after the SNEAK chip while
## the party sneaks (UI_DESIGN 22.2). The same conditions with the same stacks and mode change nothing (a hovered chip
## keeps its tooltip across rounds).
func set_conditions(instances: Array[ConditionInstance]) -> void:
	var signature := PackedStringArray()
	var sneaking := is_sneaking()
	if sneaking:
		signature.append("sneak")
	for inst: ConditionInstance in instances:
		if inst != null and inst.def != null:
			signature.append("%d:%s:%d" % [inst.uid, inst.def.id, inst.stacks])
	var key := ",".join(signature)
	if key == _signature and (not _chips.is_empty() or key.is_empty()):
		return
	_signature = key
	for chip: UiChip in _chips:
		Overlay.hide_tooltip(chip)
		remove_child(chip)
		chip.queue_free()
	_chips.clear()
	_shown.clear()
	_hidden.clear()
	var room := ROW_WIDTH
	if sneaking:
		var sneak := UiChip.new(SNEAK_TEXT, &"SneakChip")
		_place(sneak, null, _sneak_tip)
		room -= int(sneak.size.x) + GAP
	var newest_first: Array[ConditionInstance] = []
	for i in range(instances.size() - 1, -1, -1):
		var inst := instances[i]
		if inst != null and inst.def != null:
			newest_first.append(inst)
	var texts := PackedStringArray()
	var widths := PackedInt32Array()
	for inst: ConditionInstance in newest_first:
		var text := HudTooltips.condition_chip_text(inst)
		texts.append(text)
		widths.append(chip_width(text))
	var total := 0
	for i in widths.size():
		total += widths[i] + (GAP if i > 0 else 0)
	var count := newest_first.size()
	if total > room:
		count = 0
		var x := 0
		for i in widths.size():
			var more := chip_width("+%d" % (widths.size() - i - 1))
			if x + widths[i] + GAP + more > room:
				break
			x += widths[i] + GAP
			count += 1
	for i in newest_first.size():
		if i < count:
			_place(_make_chip(texts[i], newest_first[i].def.color), newest_first[i])
			_shown.append(newest_first[i])
		else:
			_hidden.append(newest_first[i])
	if not _hidden.is_empty():
		_place(_make_chip("+%d" % _hidden.size(), UiPalette.TEXT_MUTED), null)


## Proposed addition: The width of a ConditionChip showing [param text] (its font and frame from the theme).
func chip_width(text: String) -> int:
	var font := get_theme_font(&"font", &"ConditionChip")
	var box := get_theme_stylebox(&"normal", &"ConditionChip")
	var font_size := get_theme_font_size(&"font_size", &"ConditionChip")
	var width := 0.0
	if font != null:
		width = font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if box != null:
		width += box.get_minimum_size().x
	return ceili(width)


## Addition (UI_DESIGN 22.2): true while the bound run's party sneaks.
func is_sneaking() -> bool:
	return _ctx != null and _ctx.run != null and _ctx.run.is_sneaking()


## Addition (UI_DESIGN 22.2): the SNEAK chip, or null while the party walks.
func sneak_chip() -> UiChip:
	for chip: UiChip in _chips:
		if chip.theme_type_variation == &"SneakChip":
			return chip
	return null


## Addition (UI_DESIGN 22.2): the SNEAK chip's tooltip: "Sneaking" with the live key, the four rules, the footer.
func sneak_tip() -> TooltipContent:
	var key := UiFormat.action_text(&"toggle_sneak")
	var content := TooltipContent.new().titled("Sneaking", UiPalette.SNEAK,
			(key if not key.is_empty() else "Shift+S").to_upper()).section()
	for line: String in SNEAK_LINES:
		content.row(line)
	content.with_footer("%s OR THE WAIT MENU: STOP" % (key if not key.is_empty() else "Shift+S").to_upper())
	if _ctx != null:
		content.placed(TooltipContent.Placement.SIDEBAR, HudTooltips.sidebar_frame(_ctx))
	return content


## Proposed addition: The chip texts shown, in order ("+N" last), for tests and captures.
func chip_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for chip: UiChip in _chips:
		out.append(chip.text)
	return out


## Proposed addition: The chips shown, in order.
func chips() -> Array[UiChip]:
	return _chips


## Proposed addition: The conditions folded into the "+N" chip.
func hidden_conditions() -> Array[ConditionInstance]:
	return _hidden


func _place(chip: UiChip, inst: ConditionInstance, tip: Callable = Callable()) -> void:
	var x := 0
	if not _chips.is_empty():
		var last := _chips[_chips.size() - 1]
		x = int(last.position.x + last.size.x) + GAP
	add_child(chip)
	chip.position = Vector2(x, 0)
	chip.size = Vector2(chip_width(chip.text), 13)
	_chips.append(chip)
	if tip.is_valid():
		HudHover.attach(chip, tip)
	elif inst != null:
		HudHover.attach(chip, _condition_tip.bind(inst))
	else:
		HudHover.attach(chip, _more_tip)


func _sneak_tip() -> TooltipContent:
	return sneak_tip()


func _make_chip(text: String, tint: Color) -> UiChip:
	var chip := UiChip.new(text, &"ConditionChip")
	chip.tint = tint
	return chip


func _condition_tip(inst: ConditionInstance) -> TooltipContent:
	if _ctx == null or _ctx.run == null:
		return null
	var content := ConditionTooltips.build(inst, _ctx.run.player, _ctx.run)
	if content == null or content.is_empty():
		content = TooltipContent.new().titled(CombatText.def_name(inst.def), inst.def.color) \
				.section().row(HudTooltips.condition_chip_text(inst))
	return content.placed(TooltipContent.Placement.SIDEBAR, HudTooltips.sidebar_frame(_ctx))


func _more_tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_MORE_CONDITIONS, _ctx, _hidden)
