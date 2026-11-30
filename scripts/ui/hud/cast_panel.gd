class_name CastPanel
extends PanelContainer
## The cast panel S15' (UI_DESIGN 3.9, 7.5, 7.8; DECISIONS G11): while aiming it replaces the hotbar caption with the
## skill or item and its real cost, the range and area or the step prompt, the predicted outcome or the refusal reason,
## and the targeting keys. It reads Targeting's TargetPreview and computes no gameplay number.
##
## The panel is 224×64 at sidebar-local (8, 270) (CastPanel: inset fill, 1-px accent frame, content 4/2/4/2) with four
## lines: "Fireball · 5 MP (13 » 8)"; "Range 6 · 3×3 blast · needs sight" (or "Step 1/2: " + the step's prompt); the
## outcome "Hits 2: Goblin 14 » 4 · Rat 10 » DEAD" (ellipsized to the width with "+N more"), the refusal reason in
## danger or "No target in range: choose a cell" in warning; and the keys "ENTER/1 CAST · TAB NEXT · ESC CANCEL" from
## the live bindings.

## Proposed addition: The panel's size (UI_DESIGN 3.3 S15').
const PANEL_SIZE := Vector2(224, 64)
## Proposed addition: The width the text lines may use (224 minus the 4/4 content margins).
const LINE_WIDTH := 216
## Proposed addition: The no-aim line of 7.2 step 4.
const NO_TARGET_TEXT := "No target in range: choose a cell"
## Proposed addition: Seconds of each half of the outcome line's flash (2 × 0.10 s, 7.7).
const FLASH_STEP := 0.10

var _ctx: DungeonContext = null
var _title: Label
var _detail: Label
var _outcome: Label
var _keys: Label
var _preview: TargetPreview = null
var _flash_tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"CastPanel"
	clip_contents = true
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_title = _line(column, &"BodyLabel")
	_detail = _line(column, &"MutedLabel")
	_outcome = _line(column, &"BodyLabel")
	_keys = _line(column, &"MicroLabel")
	_keys.uppercase = true


## Proposed: Binds the panel.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx


## Proposed: Shows [param preview] (Targeting.preview_changed).
func show_preview(preview: TargetPreview) -> void:
	_preview = preview
	if preview == null or preview.skill == null:
		hide_panel()
		return
	visible = true
	_title.text = title_text(preview)
	_detail.text = detail_text(preview)
	var outcome := outcome_line(preview)
	_outcome.text = _fit(outcome["text"], _outcome)
	_outcome.theme_type_variation = outcome["variation"]
	_keys.text = keys_text(preview)


## Proposed: Hides the panel (targeting ended).
func hide_panel() -> void:
	visible = false
	_preview = null
	_stop_flash()


## Proposed: Flashes line 3 (2 × 0.10 s; static with Reduce flashing): an invalid confirm in danger, the no-target and
## no-valid-target notices in warning (UI_DESIGN 7.2, 7.6, 7.7). [param reason] (optional, an addition), when given
## for a danger flash, replaces the line, so a refusal is explained where it happened.
func flash_outcome(danger: bool = true, reason: String = "") -> void:
	_stop_flash()
	if not visible:
		return
	if danger and not reason.is_empty():
		_outcome.text = _fit(reason, _outcome)
	if danger and _preview != null and _preview.has_aim:
		_outcome.theme_type_variation = &"DangerLabel"
	if bool(Settings.get_value(Settings.REDUCE_FLASHING)):
		return
	_flash_tween = create_tween()
	for _i in 2:
		_flash_tween.tween_property(_outcome, ^"modulate:a", 0.2, FLASH_STEP).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
		_flash_tween.tween_property(_outcome, ^"modulate:a", 1.0, FLASH_STEP).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)


## Proposed addition: The four lines shown (tests and captures).
func lines() -> PackedStringArray:
	return PackedStringArray([_title.text, _detail.text, _outcome.text, _keys.text])


## Proposed addition: The outcome line's variation (BodyLabel, DangerLabel or WarningLabel).
func outcome_variation() -> StringName:
	return _outcome.theme_type_variation


## Proposed addition: Whether line 3's flash is running (tests).
func is_flashing() -> bool:
	return _flash_tween != null and _flash_tween.is_valid() and _flash_tween.is_running()


## Proposed addition: Re-reads the live keys of line 4 (a rebind while aiming, UI_DESIGN 6.10).
func refresh_keys() -> void:
	if visible and _preview != null:
		_keys.text = keys_text(_preview)


## Proposed addition: Line 1: the skill or item and its real cost (G11): "Fireball · 5 MP (13 » 8)", "Scroll of
## Fireball · uses up 1 scroll".
static func title_text(preview: TargetPreview) -> String:
	var source := CombatText.def_name(preview.item) if preview.item != null else CombatText.def_name(preview.skill)
	var cost := preview.cost_text
	if cost.is_empty():
		if preview.is_item_cast() and preview.item != null and ItemUse.mana_cost_of(preview.item) > 0:
			cost = "%d MP" % ItemUse.mana_cost_of(preview.item)
		elif preview.is_item_cast() and preview.item != null and ItemUse.consumes(preview.item):
			var noun := preview.item.type_name.to_lower() if not preview.item.type_name.is_empty() else "item"
			cost = "uses up 1 %s" % noun
		elif preview.mana_cost > 0:
			cost = "%d MP" % preview.mana_cost
	return UiFormat.join(PackedStringArray([source, cost]))


## Proposed addition: Line 2: "Range 6 · 3×3 blast · needs sight", or "Step 1/2: " + the step's prompt (7.8).
static func detail_text(preview: TargetPreview) -> String:
	var step := TargetResolver.step_of(preview.skill, preview.step_index)
	if preview.step_count > 1:
		var prompt := preview.step_prompt
		if prompt.is_empty() and step != null:
			prompt = step.prompt
		return "Step %d/%d: %s" % [preview.step_index + 1, preview.step_count, prompt]
	if step == null:
		return ""
	var parts := PackedStringArray()
	if step.mode == Enums.TargetMode.SELF:
		parts.append("On you")
	else:
		parts.append("Range %d" % step.max_range)
	var area := area_text(preview.skill, preview.step_index)
	parts.append(area if not area.is_empty() else "single target")
	if step.requires_los:
		parts.append("needs sight")
	return UiFormat.join(parts)


## Proposed addition: "3×3 blast" for a square area of the step (its own shape, else the skill's), "" for one cell.
static func area_text(skill: SkillDef, step_index: int) -> String:
	var step := TargetResolver.step_of(skill, step_index)
	var shape: AoeShape = step.aoe if step != null and step.aoe != null else skill.aoe
	if shape != null and not shape.shape_line().is_empty():
		return shape.describe()
	var square := shape as RadiusAoe
	if square == null or square.radius <= 0:
		return ""
	var side := 2 * square.radius + 1
	return "%d%s%d blast" % [side, UiFormat.TIMES, side]


## Proposed addition: Line 3 as [code]{text, variation}[/code]: Targeting's notice ("No valid targets in range.") or
## the no-aim line (WarningLabel), the refusal reason (DangerLabel), or the hits (BodyLabel): "Hits 2: Goblin 14 » 4 ·
## Rat 10 » DEAD"; heals "+6".
static func outcome_line(preview: TargetPreview) -> Dictionary:
	if not preview.notice.is_empty():
		return {"text": preview.notice, "variation": &"WarningLabel"}
	if not preview.has_aim:
		return {"text": NO_TARGET_TEXT, "variation": &"WarningLabel"}
	if not preview.valid:
		var reason := preview.reason if not preview.reason.is_empty() else "You can't aim there."
		return {"text": reason, "variation": &"DangerLabel"}
	if preview.hits.is_empty():
		return {"text": "Hits nothing", "variation": &"MutedLabel"}
	var parts := PackedStringArray()
	for hit: Dictionary in preview.hits:
		parts.append(hit_text(hit))
	return {"text": "Hits %d: %s" % [preview.hits.size(), UiFormat.SEPARATOR.join(parts)], "variation": &"BodyLabel"}


## Proposed addition: One hit of the outcome line: "Goblin 14 » 4", "Rat 10 » DEAD", "Goblin IMMUNE", "You +6".
static func hit_text(hit: Dictionary) -> String:
	var who := str(hit.get("name", "?"))
	var hp := float(hit.get("hp", 0.0))
	var heal := float(hit.get("heal", 0.0))
	if heal > 0.0:
		return "%s +%s" % [who, UiFormat.amount(heal)]
	if bool(hit.get("immune", false)):
		return "%s IMMUNE" % who
	var after := "DEAD" if bool(hit.get("kill", false)) \
			else UiFormat.health(maxf(hp - float(hit.get("damage_min", 0.0)), 0.0))
	return "%s %s" % [who, UiFormat.becomes(UiFormat.health(hp), after)]


## Proposed addition: Line 4 from the live keys: "ENTER/1 CAST · TAB NEXT · ESC CANCEL" (the slot's key only when the
## aimed skill sits on the hotbar).
func keys_text(preview: TargetPreview) -> String:
	var confirm := _key(&"confirm", "Enter")
	var slot := -1
	if _ctx != null and _ctx.hud != null and _ctx.hud.hotbar() != null:
		var bar := _ctx.hud.hotbar()
		slot = bar.index_of_stack(preview.stack_uid) if preview.is_item_cast() else bar.index_of_skill(preview.skill)
	var cast := confirm
	if slot >= 0:
		cast += "/" + _key(StringName("hotbar_%d" % (slot + 1)), str(slot + 1))
	var parts := PackedStringArray(["%s CAST" % cast, "%s NEXT" % _key(&"cycle_target", "Tab"), "ESC CANCEL"])
	if preview.step_index > 0:
		parts.insert(2, "%s BACK" % _key(&"step_back", "Backspace"))
	return UiFormat.join(parts).to_upper()


func _fit(text: String, label: Label) -> String:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	if font == null or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= LINE_WIDTH:
		return text
	# Drop whole hits from the end and say how many are left out ("+2 more").
	if _preview != null and _preview.valid and _preview.hits.size() > 1:
		var hits := _preview.hits
		for keep in range(hits.size() - 1, 0, -1):
			var parts := PackedStringArray()
			for i in keep:
				parts.append(hit_text(hits[i]))
			var candidate := "Hits %d: %s%s+%d more" % [hits.size(), UiFormat.SEPARATOR.join(parts), UiFormat.SEPARATOR,
					hits.size() - keep]
			if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= LINE_WIDTH:
				return candidate
	return UiFormat.ellipsize(text, font, font_size, LINE_WIDTH)


func _line(parent: Control, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(LINE_WIDTH, 0)
	parent.add_child(label)
	return label


func _stop_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	if _outcome != null:
		_outcome.modulate.a = 1.0


static func _key(action: StringName, fallback: String) -> String:
	var text := UiFormat.action_text(action)
	return text if not text.is_empty() else fallback
