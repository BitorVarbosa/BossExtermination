class_name HuntBlock
extends VBoxContainer
## The HUNT block (GDD §14.5, §15.4; review change 1: the full home of the hunt's numbers): the boss's portrait and
## names in its colour, "LAIR INTEL" with its pips, the Hunt objective with the gate chip, the "Next" line, every boss
## counter, then the clue counts. The World Map's legend column shows it full (a 64-px portrait); the Quest Log shows
## it compact (a 32-px chip, the counters on the Intel line). Parts in the hunt's colour are the theme's white Hunt*
## variations tinted with the boss's colour (UiPalette.hunt() / BossDef.color). An information panel: it never scales
## (review change 3).

## Whether the block is the Quest Log's compact one.
var compact: bool = false
## The block's width: its wrapped lines are measured at it (an autowrapped label measured narrower reports a tall
## minimum height and stretches its window).
var block_width: float = 148.0

var _portrait: TextureRect
var _name: Label
var _title: Label
var _region: Label
var _intel_label: Label
var _pips: HBoxContainer
var _intel_row: HBoxContainer
var _intel_count: Label
var _objective: Label
var _chip: UiChip
var _next: Label
var _counters: VBoxContainer
var _counts: Label


func _init(compact_block: bool = false, width: float = 148.0) -> void:
	compact = compact_block
	block_width = width
	custom_minimum_size = Vector2(width, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 2)
	_build()


func _ready() -> void:
	UiMotion.lock_scale(self)


## Rebuilds the block from [param run] (hidden on a bare arena run).
func refresh(run: RunSession) -> void:
	visible = HuntInfo.is_hunt(run)
	if not visible:
		return
	var tint := HuntInfo.color(run)
	_portrait.texture = HuntInfo.portrait(run)
	_name.text = HuntInfo.full_name(run) if compact else HuntInfo.boss_name(run)
	_name.self_modulate = tint
	var session := HuntInfo.session_of(run)
	_title.text = session.boss_def.title.to_upper() if not compact else ""
	_title.visible = not compact
	var region := session.boss_def.exclusive_region_name
	_region.text = region.to_upper() if HuntInfo.intel_level(run) >= 1 else "UNKNOWN LAND"
	_region.visible = not compact
	_region.self_modulate = tint
	var level := HuntInfo.intel_level(run)
	var pips := HuntInfo.pip_row(level, tint)
	_intel_row.remove_child(_pips)
	_pips.queue_free()
	_pips = pips
	_intel_row.add_child(_pips)
	_intel_row.move_child(_pips, 1)
	_intel_count.text = "%d/%d" % [level, LairIntel.MAX_LEVEL]
	_objective.text = HuntInfo.objective_line(run)
	_objective.self_modulate = tint
	_chip.text = HuntInfo.gate_chip(run)
	_chip.tint = tint
	_next.text = HuntInfo.next_line(run)
	for child: Node in _counters.get_children():
		_counters.remove_child(child)
		child.queue_free()
	for line: String in HuntInfo.counter_lines(run):
		var counter := _line(line, &"BodyLabel", true)
		counter.custom_minimum_size.x = block_width
		_counters.add_child(counter)
	_counters.visible = _counters.get_child_count() > 0
	_counts.text = HuntInfo.counts_line(run).to_upper()


## The block's lines as plain text, top to bottom (tests, captures).
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for label: Label in [_name, _title, _region, _intel_label, _intel_count, _objective, _next, _counts]:
		if label.visible and not label.text.is_empty():
			out.append(label.text)
	if _chip.visible:
		out.append(_chip.text)
	for child: Node in _counters.get_children():
		if child is Label and not (child as Label).is_queued_for_deletion():
			out.append((child as Label).text)
	return out


func _build() -> void:
	var header := _line("THE HUNT", &"SectionHeader")
	header.uppercase = true
	add_child(header)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var well := PanelContainer.new()
	well.theme_type_variation = &"InsetPanel"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(well)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var side := 32.0 if compact else 64.0
	_portrait.custom_minimum_size = Vector2(side, side)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_portrait)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 1)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(names)
	_name = _line("", &"HuntHeadingLabel" if not compact else &"HuntLabel", true)
	names.add_child(_name)
	_title = _line("", &"MicroDimLabel", true)
	names.add_child(_title)
	_region = _line("", &"HuntMicroLabel", true)
	names.add_child(_region)
	if compact:
		_chip = UiChip.new("", &"ChipHunt")
		_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		names.add_child(_chip)
	_intel_row = HBoxContainer.new()
	_intel_row.add_theme_constant_override(&"separation", 4)
	_intel_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(names if compact else self).add_child(_intel_row)
	_intel_label = _line("LAIR INTEL", &"MicroBoldLabel")
	_intel_row.add_child(_intel_label)
	_pips = HBoxContainer.new()
	_intel_row.add_child(_pips)
	_intel_count = _line("", &"MicroBoldLabel")
	_intel_row.add_child(_intel_count)
	var objective_row := HBoxContainer.new()
	objective_row.add_theme_constant_override(&"separation", 4)
	objective_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(objective_row)
	_objective = _line("", &"HuntLabel", true)
	_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	objective_row.add_child(_objective)
	if not compact:
		_chip = UiChip.new("", &"ChipHunt")
		_chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		objective_row.add_child(_chip)
	_next = _line("", &"MutedLabel", true)
	add_child(_next)
	_counters = VBoxContainer.new()
	_counters.add_theme_constant_override(&"separation", 0)
	_counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_counters)
	_counts = _line("", &"MicroDimLabel", true)
	add_child(_counts)
	# The wrapped lines measured at their real widths: beside the portrait, beside the chip, or the whole block.
	var beside := side + 14.0
	for label: Label in [_name, _title, _region]:
		label.custom_minimum_size.x = block_width - beside
	_objective.custom_minimum_size.x = block_width - (0.0 if compact else 56.0)
	for label: Label in [_next, _counts]:
		label.custom_minimum_size.x = block_width


func _line(text: String, variation: StringName, wrapped: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrapped:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(40, 0)
	return label
