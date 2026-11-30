class_name BoutCardView
extends GuildRow
## One bout card of the Colosseum screen (UI_DESIGN 15.3.1; DECISIONS CO2, CO22): the tier chip, the state chip and
## the key, the arena drawn small, its name and note, the enemies' portraits and names, the fee, the purse and its
## clean bonus, and the suggested level. Amended (milestone 22 step 6, UI_DESIGN 34.9): with level rules the last line
## reads "Difficulty 22" in the gap's tone against the hero (" · Aria is 9" when the hero is more than 3 levels off),
## each portrait's well carries a 1-px border in its enemy's level's tone, and a boss bout adds the BOSS chip after
## the tier's and reads its purse "611 (×3)". A toggle Button (a GuildRow of the GoodsTile look: pressed = selected) whose
## children the card lays out itself; a double click fights ([signal GuildRow.activated]).

## The regular card's size (UI_DESIGN 15.3).
const SIZE := Vector2(180, 322)
## The content inset.
const PAD := 7
## A portrait well's size and its gap.
const WELL := 32
const WELL_GAP := 4

## The tier this card shows (an [enum Enums.BoutTier]).
var tier: int = -1

var _compact: bool = false
var _tier_chip: UiChip
var _boss_chip: UiChip
var _state_chip: UiChip
var _key: UiChip
var _thumb_well: Panel
var _thumb: ArenaThumb
var _name: Label
var _note: Label
var _wells: HBoxContainer
var _names: Label
var _rule: ColorRect
var _fee: Label
var _fee_value: Label
var _purse: Label
var _purse_value: Label
var _bonus: Label
var _level: Label


func _init() -> void:
	super(&"GoodsTile", SIZE)
	_tier_chip = UiChip.new("", &"BadgeNovice")
	_boss_chip = UiChip.new("BOSS", &"BossBadge")
	_boss_chip.visible = false
	_state_chip = UiChip.new("", &"BadgeOnline")
	_key = UiChip.new("1", &"KeyCap")
	_thumb_well = Panel.new()
	_thumb_well.theme_type_variation = &"InsetPanel"
	_thumb = ArenaThumb.new()
	_name = MenuScreen.make_label("", &"HeadingLabel")
	_note = _clipped(MenuScreen.make_label("", &"MutedLabel"))
	_wells = HBoxContainer.new()
	_wells.add_theme_constant_override(&"separation", WELL_GAP)
	_names = _clipped(MenuScreen.make_label("", &"MicroLabel"))
	_rule = ColorRect.new()
	_rule.color = UiPalette.BORDER
	_fee = MenuScreen.make_label("Entry fee", &"BodyLabel")
	_fee_value = MenuScreen.make_label("", &"GoldLabel")
	_fee_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_purse = MenuScreen.make_label("Purse", &"BodyLabel")
	_purse_value = MenuScreen.make_label("", &"GoldLabel")
	_purse_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bonus = MenuScreen.make_label("", &"MicroSuccessLabel")
	_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level = _clipped(MenuScreen.make_label("", &"MutedLabel"))
	for part: Control in [_tier_chip, _boss_chip, _state_chip, _key, _thumb_well, _name, _note, _wells, _names, _rule,
			_fee, _fee_value, _purse, _purse_value, _bonus, _level]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thumb_well.add_child(_thumb)


## Fills the card with [param card] for [param profile] (its state, the hero's level) under [param rules];
## [param compact] uses the 800×450 layout (narrower, no portraits).
func show_card(card: BoutCard, profile: PlayerProfile, rules: ColosseumRules, compact: bool) -> void:
	tier = card.tier if card != null else -1
	_compact = compact
	if card == null:
		return
	_tier_chip.text = Enums.tier_name(card.tier).to_upper()
	_tier_chip.theme_type_variation = ColosseumText.tier_chip(card.tier)
	_key.text = str(card.tier + 1)
	var state := ColosseumOps.state_of(profile, card, rules)
	var chip := ColosseumText.state_chip(state, profile, card, rules)
	var chip_text := str(chip["text"])
	if compact:
		# The compact card has no room for "WON · CLEAN +26": the net alone ("WON +26").
		chip_text = chip_text.replace(" · clean", "")
	_state_chip.text = chip_text.to_upper()
	_state_chip.visible = not _state_chip.text.is_empty()
	if _state_chip.visible:
		_state_chip.theme_type_variation = chip["variation"]
	_thumb.cell_size = 7 if compact else 8
	_thumb.show_card(card, state == ColosseumOps.STATE_WON)
	_name.text = card.arena.display_name if card.arena != null else ""
	_note.text = card.arena.note if card.arena != null else ""
	for child: Node in _wells.get_children():
		_wells.remove_child(child)
		child.queue_free()
	_wells.visible = not compact
	if not compact:
		var gap := WELL_GAP if card.enemy_count() < 5 else 1
		_wells.add_theme_constant_override(&"separation", gap)
		for i: int in card.enemies.size():
			var well := _well(card.enemies[i], card.level_at(i), profile)
			if i == 0 and card.is_boss_bout() and card.boss.look() != null:
				# Milestone 22 step 6: a boss bout's boss in its named form's drawing.
				(well.get_child(well.get_child_count() - 1) as TextureRect).texture = card.boss.look()
			_wells.add_child(well)
	_names.text = UiFormat.SEPARATOR.join(card.enemy_names())
	var fee := rules.fee_of(card.tier) if rules != null else 0
	_fee_value.text = str(fee)
	_fee_value.theme_type_variation = &"DangerLabel" if state == ColosseumOps.STATE_TOO_DEAR else &"GoldLabel"
	# Milestone 22 step 6 (UI_DESIGN 34.9): the card's purse (grown with its difficulty, "611 (×3)" for a boss bout).
	_purse_value.text = ColosseumText.purse_text(card, rules)
	_bonus.text = "+%d clean" % (rules.clean_bonus_for(card) if rules != null else 0)
	_boss_chip.visible = card.is_boss_bout()
	if card.difficulty > 0:
		var line := ColosseumText.difficulty_line(card, profile)
		_level.text = str(line["text"])
		_level.theme_type_variation = line["variation"]
	else:
		var suggested := card.tier_def.suggested_level if card.tier_def != null else 1
		var below := profile != null and profile.level < suggested
		_level.text = "Suggested level %d+%s" % [suggested,
			(" · %s is %d" % [profile.name, profile.level]) if below else ""]
		_level.theme_type_variation = &"WarningLabel" if below else &"MutedLabel"
	disabled = false
	tooltip_text = ""
	_layout()


## The card's texts top to bottom (tests): tier, state, name, note, enemies, fee, purse, bonus, level; step 6: the BOSS
## chip ("" without it) and the level line's variation.
func texts() -> Dictionary:
	return {"tier": _tier_chip.text, "state": _state_chip.text if _state_chip.visible else "", "name": _name.text,
		"note": _note.text, "enemies": _names.text, "fee": _fee_value.text, "purse": _purse_value.text,
		"bonus": _bonus.text, "level": _level.text, "portraits": _wells.get_child_count() if _wells.visible else 0,
		"boss": _boss_chip.text if _boss_chip.visible else "", "level_variation": _level.theme_type_variation}


## Addition (step 6; tests): the portrait wells' border variations in roster order (empty for no portraits).
func well_tones() -> Array[StringName]:
	var out: Array[StringName] = []
	for well: Node in _wells.get_children():
		var border: Label = well.get_child(0) as Label if well.get_child_count() > 1 else null
		out.append(border.theme_type_variation if border != null else &"")
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


# Places the parts top to bottom inside the padding (whole pixels).
func _layout() -> void:
	if _name == null:
		return
	var inner := int(size.x) - 2 * PAD
	var y := PAD
	var chip_size := _tier_chip.get_combined_minimum_size()
	MenuScreen.place(_tier_chip, Vector2(PAD, y), chip_size)
	var chips_end := PAD + chip_size.x
	if _boss_chip.visible:
		var boss_size := _boss_chip.get_combined_minimum_size()
		MenuScreen.place(_boss_chip, Vector2(chips_end + 4, y), boss_size)
		chips_end += 4 + boss_size.x
	if _state_chip.visible:
		var state_size := _state_chip.get_combined_minimum_size()
		MenuScreen.place(_state_chip, Vector2(chips_end + 4, y), state_size)
	var key_size := _key.get_combined_minimum_size()
	MenuScreen.place(_key, Vector2(PAD + inner - key_size.x, y), key_size)
	y += int(maxf(chip_size.y, key_size.y)) + 4
	var drawn := _thumb.drawn_size()
	var well_height := int(drawn.y) + 8
	MenuScreen.place(_thumb_well, Vector2(PAD, y), Vector2(inner, well_height))
	MenuScreen.place(_thumb, Vector2(floorf((inner - drawn.x) / 2.0), 4), drawn)
	y += well_height + 4
	MenuScreen.place(_name, Vector2(PAD, y), Vector2(inner, _name.get_combined_minimum_size().y))
	y += int(_name.get_combined_minimum_size().y)
	MenuScreen.place(_note, Vector2(PAD, y), Vector2(inner, _note.get_combined_minimum_size().y))
	y += int(_note.get_combined_minimum_size().y) + 3
	if _wells.visible:
		MenuScreen.place(_wells, Vector2(PAD, y), Vector2(inner, WELL))
		y += WELL + 3
	MenuScreen.place(_names, Vector2(PAD, y), Vector2(inner, _names.get_combined_minimum_size().y))
	y += int(_names.get_combined_minimum_size().y) + 3
	MenuScreen.place(_rule, Vector2(PAD, y), Vector2(inner, 1))
	y += 4
	var line := int(_fee.get_combined_minimum_size().y)
	MenuScreen.place(_fee, Vector2(PAD, y), Vector2(inner, line))
	MenuScreen.place(_fee_value, Vector2(PAD, y), Vector2(inner, line))
	y += line
	MenuScreen.place(_purse, Vector2(PAD, y), Vector2(inner, line))
	MenuScreen.place(_purse_value, Vector2(PAD, y), Vector2(inner, line))
	y += line
	MenuScreen.place(_bonus, Vector2(PAD, y), Vector2(inner, _bonus.get_combined_minimum_size().y))
	y += int(_bonus.get_combined_minimum_size().y) + 2
	MenuScreen.place(_level, Vector2(PAD, y), Vector2(inner, _level.get_combined_minimum_size().y))


# A portrait's well; step 6 (UI_DESIGN 34.9): with a [param level] its 1-px border in the level's tone against the
# hero of [param profile] (the level chip's look: an empty Label of the tone's LevelBadge variation under the picture).
func _well(template: EntityTemplate, level: int = 0, profile: PlayerProfile = null) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(WELL, WELL)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if level > 0:
		var border := Label.new()
		border.theme_type_variation = LevelBadge.variation_of(ColosseumText.tone_of(level, profile))
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		well.add_child(border)
	var picture := TextureRect.new()
	picture.texture = template.texture if template != null else null
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.add_child(picture)
	return well


static func _clipped(label: Label) -> Label:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label
