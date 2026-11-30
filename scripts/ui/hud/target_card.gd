class_name TargetCard
extends PanelContainer
## The target card (UI_DESIGN 3.4, 3.9, 5.3, 7.5): beside the aimed entity its name and HP, the predicted damage with
## the KILL chip, its resistance and the crit outcome, or the reason an aim is invalid. Shown only while aiming; it reads
## Targeting's TargetPreview.
##
## Card (TargetCard variation, at most 200 wide, auto height): the name (heading) and "9/14 HP"; "-10 Fire" in the
## element's colour with the KILL / KILL? chip ("+6" in heal for a heal, "IMMUNE" at full resistance); "resists
## nothing" or "Cold 40%"; "crit 16.6%: -20". On an invalid aim it shows the reason in danger (and the name when an
## entity is aimed); on no aim nothing. The numbers are the core's (RunQueries.predict through the preview, the
## entity's resistances, CombatFormulas.crit_chance). It follows its cell every frame (the camera may move).
## Addition (UI_DESIGN 34.2; DECISIONS LV4, LV6): the target's LevelBadge follows its name (before the HP), and a gap
## beyond 3 levels adds "Level gap -16%" (or "+12%") under the hit range in the gap's colour; the predicted damage
## already includes the gap (the core's preview).
##
## Placement ([method place_for], the 5.3 world order): beside the aimed cell and its whole area, with the predicted-
## damage labels drawn over them ([method anchor_rect]), right, left, above or below, the side away from the hero
## first, inside the free rect and never over the hero's cell (the free rect keeps a docked window's width while aiming,
## so a plain flip would often land on the hero, who stands at its centre); clamped only when no side fits. The entity
## it describes ([method aimed_entity]) is also the In-view list's aimed row, so the two never disagree.

## Proposed addition: The widest card.
const MAX_WIDTH := 200
## Proposed addition: The gap between the aimed cell and the card.
const GAP := 4
## Addition (UI_DESIGN 22.6): the chip after the damage line when the aimed hostile has not noticed the party.
const SNEAK_TEXT := "Sneak ×2"
## Addition (UI_DESIGN 34.2; DECISIONS LV4): the line under the hit range when the level gap changes the hero's hit.
const GAP_TEXT := "Level gap %+d%%"

var _ctx: DungeonContext = null
var _preview: TargetPreview = null
var _name: Label
var _hp: Label
var _level: LevelBadge
var _gap: Label
var _champion: Label
var _damage: HudText
var _lethal: UiChip
var _sneak: UiChip
var _resist: Label
var _crit: Label
var _more: Label
var _reason: Label
var _free: Rect2 = Rect2()
var _cell := Vector2i(-1, -1)
var _area: Array[Vector2i] = []


func _init() -> void:
	theme_type_variation = &"TargetCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"GapRow"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	_name = _label(head, &"HeadingLabel")
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# UI_DESIGN 34.2: the level badge follows the name, before the HP.
	_level = LevelBadge.new()
	head.add_child(_level)
	_hp = _label(head, &"MutedLabel")
	_hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# UI_DESIGN 26.4: a champion's line under the name, "CHAMPION · VAMPIRIC · THORNY".
	_champion = _label(column, &"MicroDangerLabel")
	_champion.visible = false
	var hit := HBoxContainer.new()
	hit.theme_type_variation = &"GapRow"
	hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(hit)
	_damage = HudText.new()
	_damage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hit.add_child(_damage)
	_lethal = UiChip.new("KILL", &"LethalChip")
	_lethal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hit.add_child(_lethal)
	_sneak = UiChip.new(SNEAK_TEXT, &"SneakChip")
	_sneak.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sneak.visible = false
	hit.add_child(_sneak)
	# UI_DESIGN 34.2: "Level gap -16%" under the hit range, in the gap's colour.
	_gap = _label(column, &"GapLabelEven")
	_gap.visible = false
	_resist = _label(column, &"MutedLabel")
	_crit = _label(column, &"MutedLabel")
	_more = _label(column, &"MutedLabel")
	_reason = _label(column, &"DangerLabel")
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Proposed: Binds the card.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx


## Proposed: Shows [param preview] beside its aim.
func show_preview(preview: TargetPreview) -> void:
	_preview = preview
	if preview == null or preview.hover_only or preview.skill == null or not preview.has_aim:
		hide_card()
		return
	_cell = preview.aim
	_area = preview.area_cells.duplicate()
	var target := aimed_entity(preview, _ctx.run if _ctx != null else null)
	var hit: Dictionary = InViewList.hit_of(preview, target.id) if target != null else {}
	_name.visible = target != null
	_hp.visible = target != null
	_champion.visible = target != null and EntityTooltips.is_marked(target)
	if _champion.visible:
		_champion.text = EntityTooltips.champion_line(target)
	if target != null:
		_name.text = target.display_name()
		var hp := _hp_of(target)
		_hp.text = "%s HP" % UiFormat.pair(hp.x, hp.y, true)
	var run: RunSession = _ctx.run if _ctx != null else null
	_level.show_level(target.level if target != null else 0, EntityTooltips.level_tone(target, run))
	var show_hit := preview.valid and not hit.is_empty()
	_damage.get_parent().visible = show_hit
	_resist.visible = show_hit
	_fill_gap(target, run, show_hit)
	_crit.visible = false
	_more.visible = show_hit and preview.hits.size() > 1
	if _more.visible:
		_more.text = "+%d more in the blast" % (preview.hits.size() - 1)
	_reason.visible = not preview.valid
	if not preview.valid:
		_reason.text = preview.reason if not preview.reason.is_empty() else "You can't aim there."
	if show_hit:
		_fill_hit(preview, target, hit)
	elif preview.valid and target == null:
		_damage.get_parent().visible = false
		_reason.visible = false
		_name.visible = false
		_hp.visible = false
	visible = _name.visible or _reason.visible or show_hit
	_fit_widths()
	_layout()


## Addition (UI_DESIGN 22.6): true while the card shows its "SNEAK ×2" chip, for tests.
func shows_sneak() -> bool:
	return visible and _sneak.visible and _sneak.is_visible_in_tree()


## Proposed: Hides the card.
func hide_card() -> void:
	visible = false
	_preview = null
	_cell = Vector2i(-1, -1)
	_area.clear()


## Proposed addition: The free rect the card stays in (canvas coordinates; the HUD sets it).
func set_bounds(free_rect: Rect2) -> void:
	_free = free_rect
	if visible:
		_layout()


## Proposed addition: The texts shown (tests): name, hp, damage, lethal, resist, crit, reason ("" when hidden);
## addition (UI_DESIGN 34.2): the level badge's and the gap line's.
func texts() -> Dictionary:
	return {"name": _name.text if _name.visible else "", "hp": _hp.text if _hp.visible else "",
			"damage": _damage.text if _damage.get_parent().visible else "",
			"lethal": _lethal.text if _lethal.visible and _damage.get_parent().visible else "",
			"resist": _resist.text if _resist.visible else "", "crit": _crit.text if _crit.visible else "",
			"more": _more.text if _more.visible else "", "reason": _reason.text if _reason.visible else "",
			"champion": _champion.text if _champion.visible else "",
			"level": _level.text() if _level.visible else "", "gap": _gap.text if _gap.visible else ""}


## Proposed addition: Where the card goes (its top-left) for [param anchor] (the aimed cell and its area, canvas
## coordinates), a card of [param card_size], the free rect [param bounds] and the hero's cell rect [param hero] (pure,
## tests). The sides of the 5.3 world order are tried with the one away from the hero first: right or left (top-
## aligned with the anchor, else bottom-aligned), then above or below (left-aligned, else right-aligned), each slid
## along its side to stay inside the bounds; the first that stays inside and misses the hero wins. When none does, the
## first side clamped inside the bounds that misses the hero, else the first side clamped.
static func place_for(anchor: Rect2, card_size: Vector2, bounds: Rect2, hero: Rect2 = Rect2()) -> Vector2:
	var low := bounds.position + Vector2(GAP, GAP)
	var high := Vector2(maxf(low.x, bounds.end.x - GAP - card_size.x), maxf(low.y, bounds.end.y - GAP - card_size.y))
	var right := Vector2(anchor.end.x + GAP, 0.0)
	var left := Vector2(anchor.position.x - GAP - card_size.x, 0.0)
	var above := Vector2(0.0, anchor.position.y - GAP - card_size.y)
	var below := Vector2(0.0, anchor.end.y + GAP)
	var horizontal: Array[Vector2] = [right, left]
	var vertical: Array[Vector2] = [above, below]
	if hero.has_area():
		if hero.get_center().x > anchor.get_center().x:
			horizontal.reverse()
		if hero.get_center().y < anchor.get_center().y:
			vertical.reverse()
	var candidates: Array[Vector2] = []
	for side: Vector2 in horizontal:
		candidates.append(Vector2(side.x, anchor.position.y))
		candidates.append(Vector2(side.x, anchor.end.y - card_size.y))
	for side: Vector2 in vertical:
		candidates.append(Vector2(anchor.position.x, side.y))
		candidates.append(Vector2(anchor.end.x - card_size.x, side.y))
	for i in candidates.size():
		var spot := candidates[i]
		# Slide along the side only: right and left keep their x, above and below their y.
		if i < 4:
			spot.y = clampf(spot.y, low.y, high.y)
		else:
			spot.x = clampf(spot.x, low.x, high.x)
		var inside := spot.x >= low.x - 0.01 and spot.x <= high.x + 0.01 and spot.y >= low.y - 0.01 \
				and spot.y <= high.y + 0.01
		if inside and not _covers(spot, card_size, hero):
			return spot.floor()
	for spot: Vector2 in candidates:
		var clamped := spot.clamp(low, high)
		if not _covers(clamped, card_size, hero):
			return clamped.floor()
	return candidates[0].clamp(low, high).floor()


## Proposed addition: The entity the card describes and the In-view list marks as aimed (UI_DESIGN 3.6, 3.9): the
## aimed entity of a single-target step, else the combatant on the aimed cell (a blast aimed at an enemy), else, for a
## blast aimed at a cell, the first entity it hits (not the hero); null when none.
static func aimed_entity(preview: TargetPreview, run: RunSession) -> Entity:
	if preview == null or run == null or run.registry == null or not preview.has_aim:
		return null
	if preview.aimed_id != 0:
		return run.registry.get_entity(preview.aimed_id)
	var top := run.queries.entity_at(preview.aim) if run.queries != null else null
	if top != null and top.is_combatant() and top != run.player:
		return top
	for hit: Dictionary in preview.hits:
		var e := run.registry.get_entity(int(hit.get("id", 0)))
		if e != null and e != run.player:
			return e
	return null


static func _covers(spot: Vector2, card_size: Vector2, hero: Rect2) -> bool:
	return hero.has_area() and Rect2(spot, card_size).intersects(hero)


func _process(_delta: float) -> void:
	if visible and _cell.x >= 0:
		_layout()


func _fill_hit(preview: TargetPreview, target: Entity, hit: Dictionary) -> void:
	var heal := float(hit.get("heal", 0.0))
	var element := _element_of(preview.skill)
	_lethal.visible = false
	_sneak.visible = false
	if heal <= 0.0 and not bool(hit.get("immune", false)) and target != null and _ctx != null and _ctx.run != null \
			and _ctx.run.queries != null:
		# UI_DESIGN 22.6: the predicted numbers already include the ×2 (RunQueries.predict).
		_sneak.visible = _ctx.run.queries.sneak_attack_on(target.id)
	if heal > 0.0:
		_damage.set_line("+%s HP" % UiFormat.amount(heal), UiPalette.HEAL)
		_resist.visible = false
		return
	if bool(hit.get("immune", false)):
		_damage.set_line("IMMUNE", UiPalette.TEXT_MUTED)
	else:
		var element_name := CombatText.def_name(element) if element != null else ""
		var text := ("-%s %s" % [UiFormat.amount(float(hit.get("damage_min", 0.0))), element_name]).strip_edges()
		var ink: Color = hit.get("color", element.number_color if element != null else UiPalette.TEXT)
		_damage.set_line(text, ink)
		if bool(hit.get("kill", false)):
			_lethal.visible = true
			_lethal.text = "KILL"
			_lethal.theme_type_variation = &"LethalChip"
		elif bool(hit.get("kill_crit", false)):
			_lethal.visible = true
			_lethal.text = "KILL?"
			_lethal.theme_type_variation = &"LethalChipCrit"
	_resist.text = _resist_text(target, element)
	# UI_DESIGN 29.3: "Goblin dodges 10%" beside the hit when the aimed skill can be dodged (DECISIONS AT9).
	var dodge := dodge_text(target, preview.skill)
	if not dodge.is_empty():
		_resist.text = dodge if _resist.text == "resists nothing" else "%s · %s" % [_resist.text, dodge]
	var hero: Entity = _ctx.run.player if _ctx != null and _ctx.run != null else null
	var damage_max := float(hit.get("damage_max", 0.0))
	if hero != null and damage_max > float(hit.get("damage_min", 0.0)):
		var chance := CombatFormulas.crit_chance(hero, preview.skill)
		if chance > 0.0:
			_crit.visible = true
			_crit.text = "crit %s: -%s" % [UiFormat.percent(chance), UiFormat.amount(damage_max)]


## Addition (UI_DESIGN 29.3; DECISIONS AT9): "Goblin dodges 10%" when [param target] has Evasion and [param skill]
## can be dodged (EffectContext.dodgeable_step); "" otherwise.
static func dodge_text(target: Entity, skill: SkillDef) -> String:
	if target == null or not EffectContext.dodgeable_step(skill, 0):
		return ""
	var evasion := CombatFormulas.evasion(target)
	if not (evasion > 0.0):
		return ""
	return "%s dodges %s" % [target.display_name(), UiFormat.percent(evasion)]


func _resist_text(target: Entity, element: ElementDef) -> String:
	if target == null or target.stats == null or element == null:
		return "resists nothing"
	var resist := target.stats.resistance(element)
	if resist <= 0.0:
		return "resists nothing"
	if resist >= 1.0:
		return "immune to %s" % CombatText.def_name(element)
	return "%s %s" % [CombatText.def_name(element), UiFormat.percent(resist)]


func _hp_of(e: Entity) -> Vector2:
	if _ctx != null and _ctx.replay != null:
		return _ctx.replay.displayed_hp(e.id)
	return Vector2(e.stats.hp.current, e.stats.hp.maximum()) if e.stats != null else Vector2.ZERO


static func _element_of(skill: SkillDef) -> ElementDef:
	if skill == null:
		return null
	for effect: SkillEffect in skill.effects:
		var damage := effect as DealDamageEffect
		if damage != null and damage.element != null:
			return damage.element
	return null


func _layout() -> void:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or _cell.x < 0:
		return
	reset_size()
	var card_size := get_combined_minimum_size()
	card_size.x = minf(maxf(card_size.x, 96.0), MAX_WIDTH)
	size = card_size
	var bounds := _free if _free.has_area() else get_parent_area_rect()
	position = place_for(anchor_rect(), card_size, bounds, hero_rect())


# The clipped name and the wrapping reason have no natural width: give them their text's, within the card's 200 px.
# UI_DESIGN 34.2: the level gap's line under the hit range: the hero's hit on [param target] changes by the gap's
# percent (Levels.gap_percent, the core's), in the target's tone; hidden within 3 levels, without a hit or levels.
func _fill_gap(target: Entity, run: RunSession, show_hit: bool) -> void:
	var percent := 0.0
	if show_hit and target != null and run != null and run.player != null and run.game != null:
		percent = Levels.gap_percent(run.player.level, target.level, run.game.levels)
	_gap.visible = roundi(percent) != 0
	if _gap.visible:
		_gap.text = GAP_TEXT % roundi(percent)
		_gap.theme_type_variation = LevelBadge.label_variation_of(EntityTooltips.level_tone(target, run))


func _fit_widths() -> void:
	var inner := float(MAX_WIDTH) - get_theme_stylebox(&"panel").get_minimum_size().x
	var hp_width := _hp.get_combined_minimum_size().x + 4.0 if _hp.visible else 0.0
	# UI_DESIGN 34.2: the level badge keeps its width; the name is clipped first.
	var badge_width := _level.get_combined_minimum_size().x + 4.0 if _level.visible else 0.0
	_name.custom_minimum_size.x = maxf(0.0, minf(_text_width(_name), inner - hp_width - badge_width))
	_reason.custom_minimum_size.x = minf(_text_width(_reason), inner)


func _text_width(label: Label) -> float:
	var font := label.get_theme_font(&"font")
	if font == null:
		return 0.0
	return ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size(&"font_size")).x)


## Proposed addition: What the card stands beside (canvas coordinates): the aimed cell and, for a blast, every cell of
## its area, so the card never covers the entities it describes; and the predicted-damage labels drawn over those
## cells ([method label_rects]): a label wider than its cell ("-9 KILL?") spills over the cell's sides, and one lifted
## above a neighbour's rises above the cells, so a card beside the cells alone cut the number it repeats. A label joins
## when it meets (or touches) the anchor grown so far, so the lifted ones join through the label below them, and a
## hit's label away from the aim (the hero's own) does not stretch the anchor across the map.
func anchor_rect() -> Rect2:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or _cell.x < 0:
		return Rect2()
	var anchor := _ctx.world.cell_canvas_rect(_cell)
	for c: Vector2i in _area:
		anchor = anchor.merge(_ctx.world.cell_canvas_rect(c))
	return merge_labels(anchor, label_rects())


## Addition: [param anchor] merged with every rect of [param labels] that meets it or touches it, again and again
## until none does (pure, tests).
static func merge_labels(anchor: Rect2, labels: Array[Rect2]) -> Rect2:
	var rest: Array[Rect2] = labels.duplicate()
	var grown := true
	while grown and not rest.is_empty():
		grown = false
		for i in range(rest.size() - 1, -1, -1):
			if anchor.grow(1.0).intersects(rest[i]):
				anchor = anchor.merge(rest[i])
				rest.remove_at(i)
				grown = true
	return anchor


## Addition: the predicted-damage labels Targeting drew for this preview (CellOverlays.label_rects: numbers, chips and
## outlines), in canvas coordinates, widened to whole pixels; empty without a world.
func label_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or _cell.x < 0:
		return out
	var overlays := _ctx.world.overlays()
	if overlays == null or not overlays.is_inside_tree():
		return out
	var xf := overlays.get_global_transform_with_canvas()
	for rect: Rect2 in overlays.label_rects():
		var on_canvas := xf * rect
		var top_left := on_canvas.position.floor()
		out.append(Rect2(top_left, on_canvas.end.ceil() - top_left))
	return out


## Proposed addition: The hero's cell (canvas coordinates; its view's cell, the replay is idle while aiming), which the
## card never covers (UI_DESIGN 5.3); empty without a hero or a world.
func hero_rect() -> Rect2:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or _ctx.run == null \
			or _ctx.run.player == null:
		return Rect2()
	return _ctx.world.cell_canvas_rect(_ctx.run.player.cell)


## Proposed addition: The parent's rect (the map area), the fallback bounds.
func get_parent_area_rect() -> Rect2:
	var parent := get_parent() as Control
	return parent.get_global_rect() if parent != null else Rect2()


func _label(parent: Control, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
