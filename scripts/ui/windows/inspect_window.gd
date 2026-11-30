class_name InspectWindow
extends DungeonWindow
## The Inspect window (UI_DESIGN 4.13; DECISIONS G26, G28, G30, G6, S3): a LEFT-docked live view of one entity
## (portrait, awareness, distance, threat, HP, attacks predicted against the hero, resistances, conditions, behaviour,
## reward, lore) or of a feature, pile or chest in consequence-first words; it refreshes on every replayed change, says
## "Slain" or "Out of sight" for 1.0 s and closes. Tab and Shift+Tab inspect the next or previous hostile in In-view
## order. Scene: scenes/ui/windows/inspect_window.tscn.
##
## Layout: (8, 8, 200, min(H − 16, 412)), content 180 wide: a PixelScroll holding a column of TEXT_WIDTH (172), so
## the 6-px scrollbar fits beside it and showing or hiding the bar never re-wraps the text (a column that filled the
## scroll wrapped taller with the bar and shorter without it, and the bar showed and hid forever). The HP bar follows
## the replay (ReplayPlayer.displayed_hp), so it never shows a hit before the picture does; the rest is the
## simulation's state at idle. Every sentence comes from EntityTooltips and ConditionTooltips, so the window and the
## world tooltip agree.
## Addition (UI_DESIGN 34.2; DECISIONS LV6): under the name, a leveled enemy shows its LevelBadge and its rank (where
## the tier was), and under its health what the level gap does to both sides' hits.

## The window's width.
const WIDTH := 200
## The tallest the window grows (UI_DESIGN 3.8).
const MAX_HEIGHT := 412
## Seconds "Slain" or "Out of sight" shows before the window closes (4.13).
const ENDING_SECONDS := 1.0
## The portrait's side (the 32-px sprite at 2×).
const PORTRAIT_SIDE := 64
## The width text wraps at (the content minus the scrollbar): the scrolling column's fixed width, whether the
## scrollbar shows or not.
const TEXT_WIDTH := 172
## Pixels per scroll line (a body line).
const LINE_PIXELS := 15
## The footer while the window has the keyboard.
const FOOTER_KEYS := "UP/DOWN SCROLL · TAB NEXT"
## The footer otherwise.
const FOOTER_MOUSE := "WHEEL SCROLLS · V INSPECTS"
## Addition (UI_DESIGN 34.2; DECISIONS LV4): the level gap's line, your hits' change then its own.
const LEVEL_EFFECT_TEXT := "Its level: %+d%% to your hits, %+d%% to its own."

var _subject: int = 0
var _scroll: PixelScroll
var _lines: VBoxContainer
var _ending: String = ""
var _ending_token: int = 0
var _ending_label: Label = null
var _hp_bar: ValueBar = null


func _init() -> void:
	super()
	window_id = &"inspect"
	title = "INSPECT"
	key_hint = "V"
	dock = GameWindow.Dock.LEFT
	window_size = Vector2(WIDTH, MAX_HEIGHT)
	footer_keys = FOOTER_KEYS
	footer_mouse = FOOTER_MOUSE
	_scroll = PixelScroll.new()
	_scroll.name = "Scroll"
	_lines = VBoxContainer.new()
	_lines.theme_type_variation = &"GapColumn"
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Not EXPAND: a ScrollContainer gives a child without it its minimum width, here TEXT_WIDTH, so the text wraps
	# at one width whether the scrollbar shows or not (an expanding column took the scroll's width minus the bar).
	_lines.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_lines.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	_scroll.add_child(_lines)
	content.add_child(_scroll)
	content.move_child(_scroll, 0)


func _ready() -> void:
	super()
	UiMotion.lock_scale(self)
	fit_canvas()
	refresh_key_texts()


## Addition: the key cap and the footers name the live keys of inspect, the cursor and cycle_target (6.10).
func refresh_key_texts() -> void:
	var key := DungeonWindow.key_text(&"inspect", "V")
	key_hint = key
	footer_keys = "%s SCROLL · %s NEXT" % [DungeonWindow.pair_text(&"move_n", &"move_s"),
			DungeonWindow.key_text(&"cycle_target", "TAB")]
	footer_mouse = "WHEEL SCROLLS · %s INSPECTS" % key


## Proposed: Shows entity [param entity_id].
func inspect(entity_id: int) -> void:
	_subject = entity_id
	_ending = ""
	_ending_token += 1
	_scroll.scroll_vertical = 0
	refresh()


## Proposed: The entity shown (0 for none).
func subject_id() -> int:
	return _subject


## Proposed: Inspects the next (or previous) hostile in In-view order. Addition: returns whether there was a hostile
## to move to (false with none in view, so Tab moves the keyboard on to the next window, 6.1).
func cycle(backwards: bool = false) -> bool:
	var order := hostiles_in_order()
	if order.is_empty():
		return false
	var index := -1
	for i in order.size():
		if order[i].id == _subject:
			index = i
	index = posmod(index + (-1 if backwards else 1), order.size()) if index >= 0 \
			else (order.size() - 1 if backwards else 0)
	inspect(order[index].id)
	return true


## Addition: the visible hostiles in In-view order (InViewList.hostiles_in_order: nearest first, then lower HP, then
## spawn order; the same rule here when that list is empty).
func hostiles_in_order() -> Array[Entity]:
	var run := session()
	if run == null:
		return []
	var order := InViewList.hostiles_in_order(run)
	if not order.is_empty():
		return order
	var hero := run.player
	var found: Array[Entity] = []
	if hero == null or run.current_floor == null:
		return found
	for e: Entity in run.registry.live():
		if e.is_combatant() and e.is_hostile_to(hero) and run.current_floor.is_visible(e.cell) \
				and not e.lurking:
			found.append(e)
	found.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Dir8.chebyshev(a.cell, hero.cell)
		var db := Dir8.chebyshev(b.cell, hero.cell)
		if da != db:
			return da < db
		if a.stats.hp.current != b.stats.hp.current:
			return a.stats.hp.current < b.stats.hp.current
		return a.spawn_seq < b.spawn_seq)
	return found


## Addition: the subject entity, or null when it is gone.
func subject() -> Entity:
	var run := session()
	if run == null or _subject == 0:
		return null
	return run.registry.get_entity(_subject)


## Addition: "Slain", "Out of sight" or "Gone" while the window is about to close, else "".
func ending_text() -> String:
	return _ending


## Addition: the shown lines, in order, as plain text (tests, screenshots).
func shown_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in _lines.find_children("*", "", true, false):
		if node is Label:
			out.append((node as Label).text)
		elif node is RichTextLabel:
			out.append((node as RichTextLabel).get_parsed_text())
		elif node is ValueBar:
			out.append((node as ValueBar).value_text())
	return out


## Addition: sizes the window to the canvas: min(H − 16, 412) tall (3.8).
func fit_canvas() -> void:
	if not is_inside_tree():
		return
	var height := mini(MAX_HEIGHT, int(get_viewport_rect().size.y) - 16)
	window_size = Vector2(WIDTH, maxi(height, 120))
	_scroll.position = Vector2.ZERO
	_scroll.size = content_size() - Vector2(0, GameWindow.FOOTER_HEIGHT + 2)


func refresh() -> void:
	# While "Slain", "Out of sight" or "Gone" shows, the last view stays under it until the window closes: the
	# simulation already holds the corpse (or nothing), which the picture has not shown yet.
	if not _ending.is_empty():
		return
	var run := session()
	var entity := subject()
	if run != null and _subject != 0 and entity == null:
		_end("Gone")
		return
	if entity != null and run.current_floor != null and not run.current_floor.occupancy.has(entity):
		close()
		return
	_rebuild()


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	match action:
		&"move_n":
			_scroll.scroll_vertical -= LINE_PIXELS
			return true
		&"move_s":
			_scroll.scroll_vertical += LINE_PIXELS
			return true
		&"move_ne", &"move_nw":
			_scroll.scroll_vertical -= int(_scroll.size.y)
			return true
		&"move_se", &"move_sw":
			_scroll.scroll_vertical += int(_scroll.size.y)
			return true
		&"cycle_target":
			return cycle(false)
		&"cycle_target_back":
			return cycle(true)
	return false


func save_state() -> Dictionary:
	return {"subject": _subject, "scroll": _scroll.scroll_vertical}


func restore_state(state: Dictionary) -> void:
	_scroll.scroll_vertical = int(state.get("scroll", _scroll.scroll_vertical))


## Addition: the replay played [param ev]: a change of the subject refreshes the window; its death shows "Slain".
## Once the simulation has killed the subject (a lethal round still replaying), only the HP bar follows the replay:
## the rest would describe the corpse before the DEATH beat shows it.
func on_event_played(ev: VisualEvent) -> void:
	if not is_open() or ev == null or ev.entity_id != _subject or _subject == 0 or not _ending.is_empty():
		return
	if ev.kind == Enums.VisualKind.DEATH:
		_end("Slain")
		return
	if not (ev.kind in [Enums.VisualKind.HP, Enums.VisualKind.CONDITIONS, Enums.VisualKind.MOVE]):
		return
	var entity := subject()
	if entity != null and entity.is_alive():
		_rebuild()
	elif ev.kind == Enums.VisualKind.HP:
		_update_hp_bar()


## Addition: the screen caught up with the simulation: a living hostile that left the field of view shows "Out of
## sight" (4.13).
func on_caught_up() -> void:
	if not is_open() or not _ending.is_empty():
		return
	var run := session()
	var entity := subject()
	if entity == null or run == null or run.current_floor == null:
		refresh()
		return
	if entity.is_combatant() and entity.brain != null and not run.current_floor.is_visible(entity.cell):
		_end("Out of sight")
		return
	refresh()


# --- Building ------------------------------------------------------------------------------------------------------


func _rebuild() -> void:
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	_hp_bar = null
	_ending_label = null
	var run := session()
	var entity := subject()
	if run == null:
		return
	if not _ending.is_empty():
		_ending_label = _label(_ending, &"HeadingLabel")
		_lines.add_child(_ending_label)
	if entity == null:
		return
	_lines.add_child(_portrait_row(entity, run))
	if entity.is_combatant() and entity != run.player:
		_hp_bar = ValueBar.new()
		_hp_bar.bar_style = &"HpBar"
		_hp_bar.caption = "HP"
		_hp_bar.is_health = true
		# The scroll area clips: the skin's brass end caps would be cut, so this bar draws without them.
		_hp_bar.end_caps = false
		_hp_bar.custom_minimum_size = Vector2(TEXT_WIDTH, 15)
		_lines.add_child(_hp_bar)
		_update_hp_bar()
		# UI_DESIGN 29.3: "Armor 3 · Evasion 10%" under its health when it has either.
		var defence := EntityTooltips.defence_text(entity)
		if not defence.is_empty():
			_lines.add_child(_label(defence, &"MutedLabel"))
		# UI_DESIGN 34.2: what the level gap does, when it does anything.
		var gap := level_effect_text(entity, run)
		if not gap.is_empty():
			_lines.add_child(_wrapped(gap, LevelBadge.label_variation_of(EntityTooltips.level_tone(entity, run))))
		_enemy_sections(entity, run)
	else:
		var text := EntityTooltips.feature_text(entity, run)
		if not text.is_empty():
			_lines.add_child(_wrapped(text, &"BodyLabel"))
		if entity.kind != null and not entity.kind.description.is_empty():
			_lines.add_child(_wrapped(entity.kind.description, &"MutedLabel"))


func _portrait_row(entity: Entity, run: RunSession) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(PORTRAIT_SIDE + 4, PORTRAIT_SIDE + 4)
	var picture := TextureRect.new()
	picture.texture = _sprite(entity)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(PORTRAIT_SIDE, PORTRAIT_SIDE)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	row.add_child(frame)
	var lines := VBoxContainer.new()
	lines.theme_type_variation = &"StackColumn"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	var title_label := _label(_title_of(entity, run), &"HeadingLabel")
	# Clipped with an ellipsis and no minimum width: the row stays within the TEXT_WIDTH column (a 100-px minimum
	# made it 176 wide, so the scroll grew by the scrollbar's width whenever the bar showed).
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(title_label)
	# UI_DESIGN 34.2 (as built): the level badge and the rank under the name, where the tier was ("Lv 42 · Elite").
	if entity.level > 0:
		lines.add_child(_level_row(entity, run))
	else:
		# UI_DESIGN 28.1, DECISIONS CU33: "Tier 3" under the name.
		var tier := EntityTooltips.tier_text(entity)
		if not tier.is_empty():
			lines.add_child(_label(tier, &"MutedLabel"))
	if entity.is_combatant() and entity.brain != null:
		# BE phase C4 (GDD §15.4 Inspect, §11.11): an island creature's state word (HUNTING YOU, PASSIVE, FLEEING, ...).
		var word := Dispositions.header_word(entity) if EntityTooltips.is_island(entity, run) else ""
		var awareness := word if not word.is_empty() else EntityTooltips.awareness_text(entity, run)
		lines.add_child(_label(awareness, state_variation(awareness)))
		# UI_DESIGN 26.4: "CHAMPION · VAMPIRIC · THORNY" under a champion's name.
		if EntityTooltips.is_marked(entity):
			lines.add_child(_label(EntityTooltips.champion_line(entity), &"MicroDangerLabel"))
		if entity.is_summon:
			var badge := UiChip.new("Summoned", &"BadgeSummoned")
			badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			lines.add_child(badge)
	if run.player != null and entity != run.player:
		var distance := Dir8.chebyshev(run.player.cell, entity.cell)
		lines.add_child(_label("%s away" % UiFormat.count_noun(distance, "cell"), &"MutedLabel"))
	if entity.is_combatant() and entity.brain != null and run.queries != null:
		var threat := EntityTooltips.threat_line(entity, run)
		var damage := float(threat.get("damage", 0.0))
		if damage > 0.0:
			lines.add_child(_label("Can hit you: %s" % UiFormat.amount(damage), &"DangerLabel"))
	return row


## Addition (UI_DESIGN 34.2; DECISIONS LV4): the level gap's effect between the hero and [param entity], "Its level:
## -40% to your hits, +40% to its own." (Levels.gap_percent both ways, the core's numbers); "" within 3 levels, for
## the hero itself or without levels.
static func level_effect_text(entity: Entity, run: RunSession) -> String:
	if entity == null or run == null or run.player == null or entity == run.player or run.game == null:
		return ""
	var rules := run.game.levels
	var yours := roundi(Levels.gap_percent(run.player.level, entity.level, rules))
	var its := roundi(Levels.gap_percent(entity.level, run.player.level, rules))
	if yours == 0 and its == 0:
		return ""
	return LEVEL_EFFECT_TEXT % [yours, its]


# UI_DESIGN 34.2: "Lv 42" in the gap's colour, then the rank from strong up (MicroLabel "Strong", MicroBoldLabel
# "Elite" and "Boss").
func _level_row(entity: Entity, run: RunSession) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(LevelBadge.make(entity.level, EntityTooltips.level_tone(entity, run)))
	var rank := Levels.rank_word(entity.rank)
	if not rank.is_empty():
		var rank_label := _label(rank, &"MicroLabel" if entity.rank == Enums.Rank.STRONG else &"MicroBoldLabel")
		rank_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(rank_label)
	return row


## BE phase C4 (GDD §15.4): the label variation of a state word: danger while it hunts, provoked or cornered; warning
## while it searches or evades; muted otherwise (DD's awareness words keep theirs).
static func state_variation(word: String) -> StringName:
	match word:
		"HUNTING YOU", "PROVOKED", "CORNERED":
			return &"DangerLabel"
		"SEARCHING", "EVADING", "FLEEING":
			return &"WarningLabel"
		"UNAWARE", "PASSIVE", "TIMID", "SKITTISH":
			return &"MutedLabel"
	return EntityTooltips.awareness_variation(word)


# BE phase C4 (GDD §11.11): the Disposition*Label variation of [param entity]'s disposition line.
static func disposition_variation(entity: Entity) -> StringName:
	match entity.disposition:
		Enums.Disposition.PASSIVE:
			return &"DispositionPassiveLabel"
		Enums.Disposition.TIMID, Enums.Disposition.SKITTISH:
			return &"DispositionFleeLabel"
	return &"DispositionHostileLabel"


func _enemy_sections(entity: Entity, run: RunSession) -> void:
	# BE phase C4 (GDD §15.4): the disposition line in its colour, the BOSS section, the structure's lines.
	if EntityTooltips.is_island(entity, run):
		_lines.add_child(_wrapped(Dispositions.disposition_line(entity), disposition_variation(entity)))
		var calm := Dispositions.threat_line(entity)
		if not calm.is_empty():
			_lines.add_child(_wrapped(calm, &"MutedLabel"))
	if EntityTooltips.is_hunt_boss(entity, run):
		_section("Boss")
		var boss_line := _wrapped(HuntInfo.gate_chip(run) + UiFormat.SEPARATOR + HuntInfo.objective_line(run), &"HuntLabel")
		boss_line.self_modulate = HuntInfo.color(run)
		_lines.add_child(boss_line)
		for line: String in EntityTooltips.boss_lines(run):
			var label := _wrapped(line, &"HuntLabel")
			label.self_modulate = HuntInfo.color(run)
			_lines.add_child(label)
	if entity.is_structure():
		_section("Structure")
		var def := entity.structure_def
		for line: String in [def.gate_line.replace("{boss}", HuntInfo.boss_name(run)), def.aura_line]:
			if not line.is_empty():
				_lines.add_child(_wrapped(line, &"WarningLabel"))
	# UI_DESIGN 26.4: a champion's powers come first.
	# Milestone 22 step 3: a boss's too, when it wears any.
	var power_lines := EntityTooltips.champion_power_lines(entity, run)
	if EntityTooltips.is_marked(entity) and not power_lines.is_empty():
		_section("Powers")
		for line: String in power_lines:
			_lines.add_child(_wrapped(line, &"WarningLabel"))
	_section("Attacks")
	for line: String in EntityTooltips.attack_lines(entity, run):
		_lines.add_child(_wrapped(line, &"BodyLabel"))
	# UI_DESIGN 28.1: the passives its kind is born with, under the attacks.
	var passives := EntityTooltips.passive_lines(entity)
	if not passives.is_empty():
		_section("Passives")
		for line: String in passives:
			_lines.add_child(_wrapped(line, &"WarningLabel"))
	_section("Resists")
	var parts := EntityTooltips.resist_parts(entity)
	if parts.is_empty():
		_lines.add_child(_wrapped("none", &"MutedLabel"))
	else:
		var text := ""
		for i in parts.size():
			if i > 0:
				text += UiFormat.escape_bbcode(UiFormat.SEPARATOR)
			text += "[color=%s]%s[/color]" % [UiPalette.hex(parts[i]["color"]), UiFormat.escape_bbcode(parts[i]["text"])]
		_lines.add_child(_rich(text))
	_section("Conditions")
	var instances := entity.conditions.instances() if entity.conditions != null else ([] as Array[ConditionInstance])
	if instances.is_empty():
		_lines.add_child(_wrapped("none", &"MutedLabel"))
	for i in range(instances.size() - 1, -1, -1):
		var inst := instances[i]
		var text := "[color=%s]%s[/color]" % [UiPalette.hex(inst.def.color),
				UiFormat.escape_bbcode(ConditionTooltips.effect_line(inst, entity, run))]
		_lines.add_child(_rich(text))
	var behaviour := EntityTooltips.behaviour_text(entity)
	if not behaviour.is_empty():
		_section("Behaviour")
		_lines.add_child(_wrapped(behaviour, &"BodyLabel"))
	_section("Reward")
	_lines.add_child(_wrapped(_reward_text(entity, run), &"BodyLabel"))
	var lore := _lore(entity)
	if not lore.is_empty():
		_section("Lore")
		_lines.add_child(_wrapped(lore, &"MutedLabel"))


func _reward_text(entity: Entity, run: RunSession) -> String:
	# BE phase C4 (GDD §15.4 REWARD): the XP as granted and the drops line; a structure's +Lair Intel.
	if EntityTooltips.is_island(entity, run) or entity.is_structure():
		if entity.is_summon:
			return "%d XP (half: summoned) · drops nothing" % EntityTooltips.reward_xp(entity, run)
		var out := "%d XP" % EntityTooltips.reward_xp(entity, run)
		if entity.director_spawn:
			out += " (half: risen by %s)" % HuntInfo.boss_name(run)
		if entity.is_structure():
			out += " · +%d Lair Intel" % (entity.structure_def.intel if entity.structure_def != null else 1)
		var drops := EntityTooltips.drops_line(entity)
		return out + (UiFormat.SEPARATOR + drops if not drops.is_empty() else "")
	if entity.is_summon:
		return "none: summoned"
	var template := entity.template
	if template == null:
		return "none"
	var parts := PackedStringArray()
	# DECISIONS CH8: a champion gives its kind's XP ×3.
	var xp := Champions.xp_of(run, entity)
	if xp > 0:
		var gained := run.experience.gain_for(xp) if run.experience != null else xp
		var text := "%d XP" % xp
		if gained != xp:
			text += " (%s: %d)" % [UiFormat.times(run.experience.multiplier), gained]
		parts.append(text)
	# DECISIONS LV5: a leveled enemy drops its level's gold.
	var drop := MonsterLevels.gold_of(run, entity)
	if template.drop_item != null and drop > 0:
		parts.append(ItemText.name_with_count(template.drop_item, drop))
	# DECISIONS CH13: and its hoard.
	if entity.is_champion():
		var hoard := entity.champion.hoard
		var rarity := Enums.rarity_name(int(hoard.def.rarity)) if hoard != null and hoard.def != null else ""
		parts.append("its hoard: %s gear and %d gold" % [rarity, entity.champion.gold])
	# Milestone 22 step 3 (DECISIONS LV15): a boss's hoard, its items' count and its gold (never the items).
	if entity.is_boss():
		parts.append("its hoard: %s and %d gold" % [UiFormat.count_noun(entity.boss.hoard.size(), "item"),
				entity.boss.gold])
	return UiFormat.join(parts) if not parts.is_empty() else "none"


func _lore(entity: Entity) -> String:
	var parts := PackedStringArray()
	# DECISIONS CU10: a named champion's lore line first.
	if entity.is_champion() and entity.champion.named != null and not entity.champion.named.description.is_empty():
		parts.append(entity.champion.named.description)
	# Milestone 22 step 3: a named boss's too.
	if entity.is_boss() and entity.boss.named != null and not entity.boss.named.description.is_empty():
		parts.append(entity.boss.named.description)
	if entity.kind != null:
		if not entity.kind.description.is_empty():
			parts.append(entity.kind.description)
		if not entity.kind.lore.is_empty():
			parts.append(entity.kind.lore)
	return "\n".join(parts)


func _title_of(entity: Entity, run: RunSession) -> String:
	if entity == run.player:
		return run.profile.name if run.profile != null else entity.display_name()
	if entity.is_pile():
		return "Item pile"
	if entity.is_corpse():
		return "Corpse of %s" % SkillText.with_article(entity.display_name())
	return entity.display_name()


func _sprite(entity: Entity) -> Texture2D:
	if entity.is_pile() and not entity.pile.is_empty() and entity.pile[0] != null and entity.pile[0].def != null:
		return entity.pile[0].def.world_texture_or_icon()
	# DECISIONS CU10: a named champion wears its form's drawing.
	if entity.is_champion() and entity.champion.named != null and entity.champion.named.texture != null:
		return entity.champion.named.texture
	if entity.is_boss() and entity.boss.look() != null:
		return entity.boss.look()
	if entity.kind != null and entity.kind.portrait != null:
		return entity.kind.portrait
	if entity.template != null:
		return entity.template.texture
	return null


func _section(header: String) -> void:
	var label := _label(header, &"SectionHeader")
	label.uppercase = true
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 13)
	_lines.add_child(label)


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _wrapped(text: String, variation: StringName) -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	return label


func _rich(bbcode: String) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.text = bbcode
	return label


# The HP bar shows the replayed HP (ReplayPlayer.displayed_hp), so it never shows a hit before the picture does.
func _update_hp_bar() -> void:
	if _hp_bar == null or not is_instance_valid(_hp_bar):
		return
	var entity := subject()
	var shown := Vector2.ZERO
	if ctx != null and ctx.replay != null:
		shown = ctx.replay.displayed_hp(_subject)
	elif entity != null and entity.stats != null:
		shown = Vector2(entity.stats.hp.current, entity.stats.hp.maximum())
	_hp_bar.set_values(shown.x, shown.y, false)


# Shows [param text] for 1.0 s above the last view (4.13), then closes (unless another entity was inspected
# meanwhile). The view is not rebuilt: the simulation may already hold the corpse.
func _end(text: String) -> void:
	_ending = text
	_ending_token += 1
	var token := _ending_token
	if _lines.get_child_count() == 0:
		_rebuild()
	else:
		if _ending_label != null and is_instance_valid(_ending_label):
			_lines.remove_child(_ending_label)
			_ending_label.queue_free()
		_ending_label = _label(_ending, &"HeadingLabel")
		_lines.add_child(_ending_label)
		_lines.move_child(_ending_label, 0)
		_update_hp_bar()
		_scroll.scroll_vertical = 0
	if not is_inside_tree():
		return
	await get_tree().create_timer(ENDING_SECONDS).timeout
	if not is_inside_tree():
		return
	if token == _ending_token and not _ending.is_empty():
		_ending = ""
		_subject = 0
		close()
