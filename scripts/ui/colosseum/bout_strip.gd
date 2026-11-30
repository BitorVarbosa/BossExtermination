class_name BoutStrip
extends PanelContainer
## The bout strip across the top of the map (UI_DESIGN 15.5; DECISIONS CO7, CO8): the tier chip, the arena's name, one
## pip per enemy of the roster (filled while it stands), "3 of 4 left", the purse, the clean chip (CLEAN · +15, or NOT
## CLEAN with a tooltip saying why) and the hint "ESC MENU · YIELD". It reads the run's state when the HUD refreshes
## it (after each replayed batch), never ahead of the replay's picture by more than that batch, and never takes the
## mouse but for the clean chip's tooltip.

## The strip's height (UI_DESIGN 15.5).
const HEIGHT := 24
## A pip's side and gap.
const PIP := 8
const PIP_GAP := 3
## The hint at the right end.
const HINT := "ESC MENU · YIELD"

var _tier: UiChip
var _arena: Label
var _pips: HBoxContainer
var _left: Label
var _purse: Label
var _clean: UiChip
var _hint: Label
var _clean_tip: String = ""


func _init() -> void:
	theme_type_variation = &"BoutStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_tier = UiChip.new("", &"BadgeNovice")
	_tier.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_tier)
	_arena = _label(row, &"BodyLabel")
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override(&"separation", PIP_GAP)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_pips)
	_left = _label(row, &"BodyLabel")
	_purse = _label(row, &"GoldLabel")
	_clean = UiChip.new("", &"BadgeOnline")
	_clean.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clean.mouse_filter = Control.MOUSE_FILTER_STOP
	_clean.mouse_entered.connect(_show_clean_tip)
	_clean.mouse_exited.connect(Overlay.hide_tooltip.bind(_clean))
	row.add_child(_clean)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_hint = _label(row, &"MicroLabel")
	_hint.text = HINT


## Shows [param run]'s bout as it stands now.
func refresh(run: RunSession) -> void:
	if run == null or not run.is_bout():
		visible = false
		return
	visible = true
	var card := run.selection.bout
	var rules := run.game.colosseum if run.game != null else null
	_tier.text = Enums.tier_name(card.tier).to_upper()
	_tier.theme_type_variation = ColosseumText.tier_chip(card.tier)
	_arena.text = card.arena.display_name if card.arena != null else ""
	var standing := _standing(run, card)
	for child: Node in _pips.get_children():
		_pips.remove_child(child)
		child.queue_free()
	for i: int in card.enemy_count():
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(PIP, PIP)
		pip.color = UiPalette.DANGER if i < standing else UiPalette.BORDER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)
	_left.text = "%d of %d left" % [standing, card.enemy_count()]
	var purse := rules.purse_for(card) if rules != null else 0
	_purse.text = "Purse %d" % purse
	var clean := run.tracker.is_clean(run.party) if run.tracker != null else true
	if clean:
		_clean.text = "CLEAN · +%d" % (rules.clean_bonus_for(card) if rules != null else 0)
		_clean.theme_type_variation = &"BadgeOnline"
		_clean_tip = "Clean so far: nothing used up, nobody fell. A win pays %d more." % (
				rules.clean_bonus_for(card) if rules != null else 0)
	else:
		_clean.text = "NOT CLEAN"
		_clean.theme_type_variation = &"BadgeQuiet"
		_clean_tip = "Not clean: %s A win still pays the purse, %d." % [run.tracker.clean_note(run.party), purse]


## The strip's texts (tests): tier, arena, left, purse, clean, hint, and the pips standing.
func texts() -> Dictionary:
	var standing := 0
	for pip: Node in _pips.get_children():
		standing += int((pip as ColorRect).color == UiPalette.DANGER)
	return {"tier": _tier.text, "arena": _arena.text, "left": _left.text, "purse": _purse.text, "clean": _clean.text,
		"hint": _hint.text, "pips": _pips.get_child_count(), "standing": standing, "clean_tip": _clean_tip}


# The roster's enemies still standing (summons are not pips: at most the roster's count).
static func _standing(run: RunSession, card: BoutCard) -> int:
	var count := 0
	for foe: Entity in run.living_enemies():
		if not foe.is_summon:
			count += 1
	return mini(count, card.enemy_count())


func _show_clean_tip() -> void:
	var tip := TooltipContent.new()
	tip.titled("Clean fight")
	tip.section()
	tip.row(_clean_tip)
	tip.anchor_rect = _clean.get_global_rect()
	Overlay.show_tooltip(_clean, tip)


static func _label(parent: Control, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label
