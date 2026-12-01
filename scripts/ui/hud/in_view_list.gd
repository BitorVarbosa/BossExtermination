class_name InViewList
extends Control
## The In-view list S16 (UI_DESIGN 3.6, 6.11, 7.5; DECISIONS G26): the visible hostiles nearest first, then lower HP,
## then spawn order (also the Tab order of look mode and targeting), each row with its awareness stripe, threat chip,
## mini HP bar and distance, and while aiming the predicted damage and KILL chips. Row cap by layout class (2, 4, 6)
## with "+N more · Tab"; a click looks, a double-click inspects, a right click opens Look · Inspect · Aim.
##
## Geometry (3.6): a 13-px "IN VIEW n" header (MicroBoldLabel), then 224×16 rows: awareness stripe (0, 2, 2, 12), name
## (5, 0, 92, 15), threat chip (100, 1, <= 44, 13), mini HP bar (148, 6, 44, 5), distance (196, 0, 28, 15) right-aligned;
## while aiming the predicted damage (100, 0, 24, 15) in the element colour and the KILL chip at (126, 1), the bar
## shrunk to 28 px at (168, 6). The list follows the replayed picture: its HP bars take the replayed HP, a death removes
## its row at the death beat, and the rows are rebuilt from the simulation when the replay has caught up.

## Proposed: A row was clicked (look mode on it).
signal row_clicked(entity_id: int)

## Proposed: A row was double-clicked (the Inspect window).
signal row_double_clicked(entity_id: int)

## Proposed: The list's height changed (the sidebar moves the log).
signal layout_changed

## Proposed addition: The header's height.
const HEADER_HEIGHT := 13
## Proposed addition: A row's height.
const ROW_HEIGHT := 16
## Proposed addition: The list's width.
const LIST_WIDTH := 224
## Proposed addition: The row cap of the compact layout (H < 500).
const CAP_COMPACT := 2
## Proposed addition: The row cap of the regular layout (500 <= H < 720).
const CAP_REGULAR := 4
## Addition (UI_DESIGN 26.4): the chip of a champion's row when it has no threat chip (the slot is 44 wide).
const CHAMPION_CHIP := "CHAMP"
## Proposed addition: The row cap of the tall layout (H >= 720).
const CAP_TALL := 6
## Proposed addition: The footer of a row's enemy tooltip: what the row's own gestures do (3.6), not the world click.
const ROW_FOOTER := "CLICK: LOOK · DOUBLE-CLICK: DETAILS\nRIGHT-CLICK: LOOK · INSPECT · AIM"

var _ctx: WorldContext = null
var _header: Label
var _rows: Array[InViewRow] = []
var _ids := PackedInt32Array()
var _highlight: int = 0
var _preview: TargetPreview = null
var _height: int = 0
var _canvas_height: int = 0
# BE phase D4: each row's last data (an unchanged row is not refilled).
var _row_keys: Dictionary[InViewRow, Array] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_header = Label.new()
	_header.theme_type_variation = &"MicroBoldLabel"
	_header.uppercase = true
	_header.mouse_filter = Control.MOUSE_FILTER_PASS
	_header.position = Vector2.ZERO
	_header.size = Vector2(LIST_WIDTH, HEADER_HEIGHT)
	add_child(_header)


## Proposed: Binds the list.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	HudHover.attach(_header, _header_tip)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	refresh()


## Proposed: Rebuilds the rows from the run (at replay beats and batch ends).
func refresh() -> void:
	var order := PackedInt32Array()
	if _ctx != null and _ctx.run != null:
		for e: Entity in hostiles_in_order(_ctx.run):
			order.append(e.id)
	_show(order)


## Proposed addition: Removes [param entity_id] from the list at once (its death beat replayed); the next refresh
## rebuilds from the simulation.
func drop(entity_id: int) -> void:
	var index := _ids.find(entity_id)
	if index < 0:
		return
	var order := _ids.duplicate()
	order.remove_at(index)
	_show(order)


## Proposed addition: Updates the mini HP bar of [param entity_id] to the replayed HP (an HP beat).
func update_hp(entity_id: int) -> void:
	for row: InViewRow in _rows:
		if row.entity_id == entity_id:
			row.set_hp(_hp_of(entity_id))
			_refresh_row_tip(row)


## Proposed: The listed hostiles' ids, in order (every visible hostile, also those folded into "+N more").
func entity_ids() -> PackedInt32Array:
	return _ids.duplicate()


## Proposed: Highlights the looked-at or aimed row; 0 clears.
func set_highlighted(entity_id: int) -> void:
	_highlight = entity_id
	_update_highlights()


## Proposed: Aiming: the predicted damage and KILL chips of [param preview]; null clears them (a hover-only preview
## changes nothing here).
func set_predictions(preview: TargetPreview) -> void:
	_preview = preview if preview != null and not preview.hover_only else null
	for row: InViewRow in _rows:
		row.set_prediction(_prediction_for(row.entity_id))
	_update_highlights()


## Proposed: The list's height in pixels (13 + 16 per row, 0 when hidden).
func list_height() -> int:
	return _height


## Proposed addition: The number of rows drawn (the "+N more" row included).
func row_count() -> int:
	var count := 0
	for row: InViewRow in _rows:
		if row.visible:
			count += 1
	return count


## Proposed addition: The row cap for a canvas [param height] tall (UI_DESIGN 2.3 layout classes).
static func cap_for(height: int) -> int:
	if height < 500:
		return CAP_COMPACT
	if height < 720:
		return CAP_REGULAR
	return CAP_TALL


## Proposed addition: The rows (tests and captures).
func rows() -> Array[InViewRow]:
	return _rows


## Proposed addition: The header's text ("IN VIEW 3").
func header_text() -> String:
	return _header.text


## Proposed: The visible living hostiles in In-view order: Chebyshev distance to the hero, then lower HP, then spawn
## order. The Tab order of LookMode and Targeting (M15).
static func hostiles_in_order(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.player == null or run.current_floor == null or run.registry == null:
		return out
	var hero := run.player
	var dfloor := run.current_floor
	for e: Entity in run.registry.live():
		if e == hero or not e.is_combatant() or not hero.is_hostile_to(e):
			continue
		if not dfloor.occupancy.has(e) or not dfloor.is_visible(e.cell) or e.lurking:
			continue
		out.append(e)
	out.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Dir8.chebyshev(hero.cell, a.cell)
		var db := Dir8.chebyshev(hero.cell, b.cell)
		if da != db:
			return da < db
		var ha := a.stats.hp.current
		var hb := b.stats.hp.current
		if not is_equal_approx(ha, hb):
			return ha < hb
		return a.spawn_seq < b.spawn_seq
	)
	return out


func _show(order: PackedInt32Array) -> void:
	_ids = order
	var cap := cap_for(_layout_height())
	var total := order.size()
	var row_total := mini(total, cap)
	while _rows.size() < row_total:
		var row := InViewRow.new()
		row.position = Vector2(0, HEADER_HEIGHT + ROW_HEIGHT * _rows.size())
		row.size = Vector2(LIST_WIDTH, ROW_HEIGHT)
		row.clicked_row.connect(_on_row_clicked)
		row.double_clicked_row.connect(_on_row_double_clicked)
		row.context_row.connect(_on_row_context)
		row.tooltip_provider = _row_tip
		add_child(row)
		_rows.append(row)
	var folded := total > cap
	for i in _rows.size():
		var row := _rows[i]
		row.visible = i < row_total
		if not row.visible:
			_row_keys.erase(row)
			row.set_entity(0)
			continue
		if folded and i == row_total - 1:
			_row_keys.erase(row)
			row.set_more(total - (cap - 1), order[i])
			continue
		_fill(row, order[i])
	var header := "In view %d" % total
	if _header.text != header:
		_header.text = header
	visible = total > 0
	var height := HEADER_HEIGHT + ROW_HEIGHT * row_total if total > 0 else 0
	_update_highlights()
	if height != _height:
		_height = height
		size = Vector2(LIST_WIDTH, maxi(height, HEADER_HEIGHT))
		layout_changed.emit()


func _fill(row: InViewRow, id: int) -> void:
	var run := _ctx.run
	var e := run.registry.get_entity(id) if run.registry != null else null
	row.set_entity(id)
	if e == null:
		return
	var threat := _threat_of(id)
	var look := stripe_of(e, run, threat)
	var chip: Dictionary = look["chip"]
	var distance := Dir8.chebyshev(run.player.cell, e.cell) if run.player != null else 0
	var show_chip := bool(Settings.get_value(Settings.THREAT_PREVIEW))
	# BE phase D4: a calm non-hostile's disposition word and a structure's chip are no threat preview: they always show.
	var shown_chip := chip if show_chip or bool(look["fixed_chip"]) else {}
	# UI_DESIGN 26.4: a champion's row keeps the threat chip when it has one (it wins on width); else the slot reads
	# CHAMPION.
	if e.is_champion() and shown_chip.is_empty():
		shown_chip = {"text": CHAMPION_CHIP, "danger": true, "variation": &"DangerBadge"}
	var prediction := _prediction_for(id)
	var tone := EntityTooltips.level_tone(e, run)
	# BE phase D4: an unchanged row is left as it is (the list refreshes every round).
	var key := [e.display_name(), look["variation"], look["pattern"], look["color"], shown_chip, distance, _hp_of(id),
			e.level, tone, e.rank == Enums.Rank.BOSS, prediction]
	if _row_keys.get(row, []) == key:
		_refresh_row_tip(row)
		return
	_row_keys[row] = key
	row.set_data(e.display_name(), look["variation"], shown_chip, distance, _hp_of(id), look["pattern"], look["color"])
	# UI_DESIGN 34.2: the level badge after the name, the BOSS chip on a boss's row.
	row.set_level(e.level, tone, e.rank == Enums.Rank.BOSS)
	row.set_prediction(prediction)
	_refresh_row_tip(row)


## BE phase D4 (GDD §15.2 "In-view row"): the stripe and chip of [param e] in [param run] for its [param threat]
## (RunQueries.threat_of): {variation (the stripe's label variation), pattern (InViewRow.PATTERN_*), color (the hunt's
## for the boss and structures, else alpha 0), chip ({} for none), fixed_chip (a chip the threat-preview setting does
## not hide)}. Island creatures: Hostile hunting and Provoked disp_hostile solid, searching warning, unaware text_dim,
## Passive disp_passive dashed, Timid and Skittish disp_flee dotted (a calm non-hostile's chip is its disposition word,
## dimmed), evading warning in its disposition's pattern; the boss and structures in the hunt's colour (a structure's
## chip "AURA 2" or "–"); anything else (DD's arena monsters) DD's awareness stripe.
static func stripe_of(e: Entity, run: RunSession, threat: Dictionary) -> Dictionary:
	var chip := HudTooltips.threat_chip(threat)
	var kind: StringName = threat.get("kind", &"")
	var out := {"variation": &"DangerLabel", "pattern": InViewRow.PATTERN_SOLID, "color": Color(0, 0, 0, 0),
			"chip": chip, "fixed_chip": false}
	if e.is_structure():
		var aura := e.structure_def.aura as AuraPassive if e.structure_def != null else null
		out["variation"] = &"HuntLabel"
		out["color"] = UiPalette.hunt()
		out["chip"] = {"text": "AURA %d" % aura.radius if aura != null else "–", "danger": aura != null}
		out["fixed_chip"] = true
		return out
	if EntityTooltips.is_hunt_boss(e, run):
		out["variation"] = &"HuntLabel"
		out["color"] = UiPalette.hunt()
		return out
	if not EntityTooltips.is_island(e, run):
		if kind == RunQueries.THREAT_UNAWARE:
			out["variation"] = &"DimLabel"
		elif kind == RunQueries.THREAT_SEARCH:
			out["variation"] = &"WarningLabel"
		return out
	var pattern := InViewRow.PATTERN_SOLID
	var own := &"DispositionHostileLabel"
	var calm_chip := &""
	match e.disposition:
		Enums.Disposition.PASSIVE:
			pattern = InViewRow.PATTERN_DASHED
			own = &"DispositionPassiveLabel"
			calm_chip = &"DispositionChipPassive"
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			pattern = InViewRow.PATTERN_DOTTED
			own = &"DispositionFleeLabel"
			calm_chip = &"DispositionChipFlee"
	out["pattern"] = pattern
	var word := Dispositions.header_word(e)
	match word:
		"PASSIVE", "TIMID", "SKITTISH":
			out["variation"] = own
			out["chip"] = {"text": word, "danger": false, "variation": calm_chip, "dim": true}
			out["fixed_chip"] = true
		"FLEEING", "CORNERED":
			out["variation"] = own
		"EVADING", "SEARCHING":
			out["variation"] = &"WarningLabel"
		"UNAWARE":
			out["variation"] = &"DimLabel"
		_:
			# HUNTING YOU and PROVOKED.
			out["variation"] = &"DispositionHostileLabel"
	return out


# The threat answer of [param id]: the HUD's snapshot of this refresh when there is one (HudThreats), else the core's.
func _threat_of(id: int) -> Dictionary:
	if _ctx == null or _ctx.run == null:
		return {}
	if _ctx.hud != null and is_instance_valid(_ctx.hud):
		return _ctx.hud.threats().of(id, _ctx.run)
	return _ctx.run.queries.threat_of(id) if _ctx.run.queries != null else {}


func _prediction_for(id: int) -> Dictionary:
	if _preview == null or id == 0:
		return {}
	var hit := hit_of(_preview, id)
	if hit.is_empty():
		return {}
	var heal := float(hit.get("heal", 0.0))
	if heal > 0.0:
		return {"text": "+" + UiFormat.amount(heal), "color": UiPalette.HEAL, "lethal": ""}
	if bool(hit.get("immune", false)):
		return {"text": "IMMUNE", "color": UiPalette.TEXT_MUTED, "lethal": ""}
	var lethal := ""
	if bool(hit.get("kill", false)):
		lethal = "KILL"
	elif bool(hit.get("kill_crit", false)):
		lethal = "KILL?"
	var ink: Color = hit.get("color", element_color(_preview.skill))
	return {"text": "-" + UiFormat.amount(float(hit.get("damage_min", 0.0))), "color": ink,
			"lethal": lethal}


## Proposed addition: The predicted hit of entity [param entity_id] in [param preview]'s hits ({} when it is not
## affected), read from the data itself.
static func hit_of(preview: TargetPreview, entity_id: int) -> Dictionary:
	if preview == null or entity_id == 0:
		return {}
	for hit: Dictionary in preview.hits:
		if int(hit.get("id", 0)) == entity_id:
			return hit
	return {}


## Proposed addition: The number colour of [param skill]'s first damage element (ElementDef.number_color), else text.
static func element_color(skill: SkillDef) -> Color:
	if skill != null:
		for effect: SkillEffect in skill.effects:
			var damage := effect as DealDamageEffect
			if damage != null and damage.element != null:
				return damage.element.number_color
	return UiPalette.TEXT


## Proposed addition: The id of the row with the aimed fill while aiming (0 for none): the entity the target card
## describes (TargetCard.aimed_entity), so a blast aimed at an enemy marks its row too (UI_DESIGN 3.6, 3.9).
func aimed_id() -> int:
	if _preview == null or _ctx == null:
		return 0
	var target := TargetCard.aimed_entity(_preview, _ctx.run)
	return target.id if target != null else 0


# The aimed or looked-at row gets the fill; when that hostile is folded into "+N more", the "+N more" row does.
func _update_highlights() -> void:
	var aimed := aimed_id()
	for i in _rows.size():
		var row := _rows[i]
		var marked := row.entity_id != 0 and (row.entity_id == _highlight or row.entity_id == aimed)
		if row.visible and not row.more_text().is_empty():
			var folded := _ids.slice(i)
			marked = (_highlight != 0 and folded.has(_highlight)) or (aimed != 0 and folded.has(aimed))
		row.set_aimed(marked, _preview != null)


func _hp_of(id: int) -> Vector2:
	if _ctx == null:
		return Vector2.ZERO
	if _ctx.replay != null:
		return _ctx.replay.displayed_hp(id)
	var e := _ctx.run.registry.get_entity(id) if _ctx.run != null and _ctx.run.registry != null else null
	if e == null or e.stats == null:
		return Vector2.ZERO
	return Vector2(e.stats.hp.current, e.stats.hp.maximum())


func _layout_height() -> int:
	if _canvas_height > 0:
		return _canvas_height
	return int(get_viewport_rect().size.y) if is_inside_tree() else 540


## Proposed addition: Overrides the canvas height used for the row cap (tests); 0 = the viewport's.
func set_canvas_height(height: int) -> void:
	_canvas_height = height


func _header_tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_IN_VIEW, _ctx)


## Proposed addition: The tooltip of [param row] (5.6.4 with the row's own footer and the replayed HP), or null.
func row_tip(row: InViewRow) -> TooltipContent:
	return _row_tip(row)


func _row_tip(row: InViewRow) -> TooltipContent:
	if _ctx == null or _ctx.run == null or row.entity_id == 0:
		return null
	var e := _ctx.run.registry.get_entity(row.entity_id) if _ctx.run.registry != null else null
	if e == null:
		return null
	var content := HudTooltips.enemy_tip(e, _ctx, ROW_FOOTER)
	if content == null:
		return null
	return content.placed(TooltipContent.Placement.SIDEBAR, HudTooltips.sidebar_frame(_ctx))


# The shown tooltip of [param row] is rebuilt in place (UI_DESIGN 5.4: never stale), e.g. at an HP beat.
func _refresh_row_tip(row: InViewRow) -> void:
	if row.entity_id != 0 and Overlay.is_tooltip_owner(row):
		var content := _row_tip(row)
		if content != null:
			Overlay.refresh_tooltip(row, content)
		else:
			Overlay.hide_tooltip(row)


func _on_row_clicked(id: int) -> void:
	row_clicked.emit(id)


func _on_row_double_clicked(id: int) -> void:
	row_double_clicked.emit(id)


func _on_row_context(id: int, at: Vector2, row: InViewRow) -> void:
	if _ctx == null or _ctx.run == null:
		return
	var aim: Array[Dictionary] = []
	for skill: SkillDef in ready_aimed_skills(id):
		aim.append({"text": CombatText.def_name(skill), "hint": "1 TURN", "callback": _aim.bind(skill, id, row)})
	var entries: Array[Dictionary] = [
		{"text": "Look", "hint": "FREE", "callback": _on_row_clicked.bind(id), "default": true},
		{"text": "Inspect", "hint": UiFormat.action_text(&"inspect"), "callback": _on_row_double_clicked.bind(id)},
	]
	if aim.is_empty():
		entries.append({"text": "Aim", "hint": "NONE READY", "disabled": true})
	else:
		entries.append({"text": "Aim", "submenu": aim})
	Overlay.context_menu(at, entries, row)


## Proposed addition: The hero's non-basic aimed skills that are ready now and accept entity [param id] as a target
## (UI_DESIGN 3.6: the In-view row menu's Aim ▸).
func ready_aimed_skills(id: int) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var run := _ctx.run
	var hero := run.player
	if hero == null or hero.skills == null or run.queries == null:
		return out
	for skill: SkillDef in hero.skills.available():
		if skill == null or skill.is_basic or not skill.needs_aim():
			continue
		if not run.queries.skill_ready(skill).is_empty():
			continue
		var info := run.queries.targeting(skill, 0, false)
		if info != null and info.valid_target_ids.has(id):
			out.append(skill)
	return out


func _aim(skill: SkillDef, id: int, row: InViewRow) -> void:
	if _ctx != null and _ctx.input != null:
		_ctx.input.request_skill(skill, row, id)


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.THREAT_PREVIEW:
		_show(_ids)
	elif String(key).begins_with(Settings.CONTROLS_SECTION):
		# "+N more · Tab" is drawn from the live key of cycle_target (6.10).
		for row: InViewRow in _rows:
			row.queue_redraw()
