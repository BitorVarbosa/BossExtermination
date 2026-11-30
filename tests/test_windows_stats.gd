extends WindowsTestCase
## The Stats tab (M14; UI_DESIGN 29.1 amending 4.10, 4.22, 5.6.5; DECISIONS G7-G10, G20, AT2-AT14): the header and the
## five attribute rows with their effects, the pending allocation planned by the keys and the steppers, its previews
## ("» new" in success), Apply through RunSession.allocate_points (free), Reset, the cap at the unspent points, the
## DERIVED columns, the RESISTS line, the ACTIVE lines and the respec hint, and the 29.1 rects at both canvases.


func _stats_tab() -> StatsTab:
	manager.open_character(WindowManager.TAB_STATS, true)
	return manager.character().stats_tab()


func test_the_rows_show_the_heros_attributes_and_derived_values() -> void:
	await make_stage()
	var tab := _stats_tab()
	# The kit hero: every attribute 5, the Ironweave Vest's +20% Strength and +10% Dexterity, the Fire Staff's +3
	# Intellect (DECISIONS AT18); since step 2 (AT16) the vest's Armor 1 and the staff's Spell Power (1 since step 4).
	assert_eq(tab.header_text(), "Tester · Level 1 · Human Adventurer",
			"the body's race and the class (29.1; AT17, AT19)")
	assert_eq(tab.row_text(0), "Strength 7.2  +28.8% · +7.2 HP")
	assert_eq(tab.row_text(1), "Dexterity 6.6  +26.4% · crit +6.6%")
	# Milestone 22 step 5 (DECISIONS LV22): spells and heals 5 % a point; the Fire Staff's Spell Power is 3.
	assert_eq(tab.row_text(2), "Intellect 9  +45% spells · +9 MP")
	assert_eq(tab.row_text(3), "Willpower 6  +30% heals · +1.5 regen")
	assert_eq(tab.row_text(4), "Vitality 6  +18 HP")
	assert_eq(tab.points_text(), "No points to spend")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_MAX_HEALTH), "55")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_MAX_MANA), "19")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_MANA_REGEN), "2.8/10 turns")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_HP_REGEN), "-")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_ARMOR), "1")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_EVASION), "-")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_GUARD), "-")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_ATTACK), "7")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_SPELL_POWER), "3")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_BASIC_HIT), "16.7")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_CRIT), "11.6%")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_CRIT_DAMAGE), "×2")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_GOLD_FIND), "-")
	assert_eq(tab.resists_text(), "Phys 0 · Fire 0 · Cold 0 · Ltng 0 · Pois 0 · Shad 0 · Holy 0")
	assert_eq(tab.active_text(), PackedStringArray(["none"]))
	var game := fixture.run.game
	hero().conditions.apply(DB.get_def(&"cond.shield") as ConditionDef, 3, hero().id)
	hero().stats.stat(game.stat_armor).add_modifier(StatModifier.new(3.0))
	hero().stats.stat(game.stat_evasion).add_modifier(StatModifier.new(0.9))
	hero().stats.stat(game.stat_crit_damage).add_modifier(StatModifier.new(0.5))
	hero().stats.stat(game.stat_gold_find).add_modifier(StatModifier.new(0.1))
	hero().stats.resistance_stat(DB.get_def(&"element.poison") as ElementDef).add_modifier(StatModifier.new(0.2))
	hero().stats.resistance_stat(DB.get_def(&"element.holy") as ElementDef).add_modifier(StatModifier.new(-0.25))
	tab.refresh()
	assert_eq(tab.active_text(), PackedStringArray(["Guarded 3: each hit you take -3; 3 turns left."]))
	assert_eq(tab.derived_text(StatTooltips.DERIVED_GUARD), "-3 per hit")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_ARMOR), "4", "the vest's 1 and the test's 3")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_EVASION), "50%", "the stat's max_value caps it (AT9)")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_CRIT_DAMAGE), "×2.5")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_GOLD_FIND), "10%")
	assert_eq(tab.resists_text(), "Phys 0 · Fire 0 · Cold 0 · Ltng 0 · Pois 20% · Shad 0 · Holy -25%")
	var variations: Array[StringName] = []
	for label: Label in tab.resist_labels():
		variations.append(label.theme_type_variation)
	assert_eq(variations[4], &"MicroBoldLabel", "a resistance in text")
	assert_eq(variations[0], &"MicroLabel", "a zero muted")
	assert_eq(variations[6], &"MicroDangerLabel", "a weakness in danger")


func test_the_active_lines_say_how_many_more() -> void:
	await make_stage()
	var tab := _stats_tab()
	for id: StringName in [&"cond.shield", &"cond.weakened", &"cond.burn"]:
		hero().conditions.apply(DB.get_def(id) as ConditionDef, 2, hero().id)
	tab.refresh()
	var lines := tab.active_text()
	assert_eq(lines.size(), 2, "two lines at most (UI_DESIGN 29.1)")
	assert_eq(lines[1], "and 2 more")


func test_a_pending_allocation_previews_and_applies_for_free() -> void:
	await make_stage()
	fixture.run.profile.skill_points = 2
	var tab := _stats_tab()
	var window := manager.character()
	assert_eq(tab.points_text(), "2 points to spend")
	assert_true(window.handle_input(action_key(&"move_e")), "Right plans a point on the selected row")
	assert_eq(tab.pending(), {&"strength": 1, &"dexterity": 0, &"intellect": 0, &"willpower": 0, &"vitality": 0})
	assert_eq(tab.points_text(), "1 point to spend", "points to spend = unspent - pending")
	assert_eq(tab.row_text(0), "Strength 7.2 (+1) +28.8% » +33.6% · +7.2 HP » +8.4 HP")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_BASIC_HIT), "16.7 » 17.4")
	assert_eq(tab.derived_text(StatTooltips.DERIVED_MAX_HEALTH), "55 » 56", "Strength derives Max Health (AT4)")
	for i in 4:
		assert_true(window.handle_input(action_key(&"move_s")))
	assert_eq(tab.selected_row(), 4, "Down walks the five rows")
	assert_true(window.handle_input(raw_key(KEY_EQUAL)), "= plans a point too")
	assert_eq(tab.row_text(4), "Vitality 6 (+1) +18 HP » +21 HP")
	assert_true(window.handle_input(raw_key(KEY_EQUAL)))
	assert_eq(tab.pending()[&"vitality"], 1, "never above the unspent points")
	assert_eq(ctx.last_rejection(), "No points to spend: you gain 2 at each level.")
	assert_true(window.handle_input(raw_key(KEY_MINUS)))
	assert_eq(tab.pending()[&"vitality"], 0)
	assert_true(window.handle_input(raw_key(KEY_MINUS)))
	assert_eq(tab.pending()[&"vitality"], 0, "never below 0 pending")
	window.show_tab(WindowManager.TAB_BAG)
	window.show_tab(WindowManager.TAB_STATS)
	assert_eq(tab.pending()[&"strength"], 1, "pending points survive tab switches")
	assert_true(window.handle_input(action_key(&"confirm")), "Enter applies")
	assert_eq(fixture.run.profile.strength, 1, "RunSession.allocate_points")
	assert_eq(fixture.run.profile.skill_points, 1)
	assert_eq(tab.pending()[&"strength"], 0)
	assert_true(input.actions.is_empty(), "allocation is free (G20)")
	assert_eq(tab.row_text(0), "Strength 8.4  +33.6% · +8.4 HP")
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_true(window.handle_input(action_key(&"step_back")), "Backspace resets")
	assert_false(tab.has_pending())


func test_the_rules_come_from_game_rules() -> void:
	await make_stage()
	var run := fixture.run
	assert_eq(StatTooltips.rule_text(run, StatTooltips.STAT_STRENGTH), "Each point: +4% damage with swords, axes, "
			+ "maces, spears and other Strength weapons, and +1 Max Health.")
	assert_eq(StatTooltips.rule_text(run, StatTooltips.STAT_DEXTERITY), "Each point: +4% damage with daggers, bows "
			+ "and other Dexterity weapons, and +1% crit chance.")
	# Milestone 22 step 5 (DECISIONS LV22): spells and heals 5 % a point.
	assert_eq(StatTooltips.rule_text(run, StatTooltips.STAT_INTELLECT), "Each point: +5% spell damage and +1 Max Mana.")
	assert_eq(StatTooltips.rule_text(run, StatTooltips.STAT_WILLPOWER),
			"Each point: +5% healing and +0.25 Mana Regen.")
	assert_eq(StatTooltips.rule_text(run, StatTooltips.STAT_VITALITY), "Each point: +3 Max Health.")
	var game := DB.config.duplicate() as GameConfig
	game.rules = DB.config.rules.duplicate() as GameRules
	game.rules.str_pct = 0.05
	run.game = game
	assert_true(StatTooltips.rule_text(run, StatTooltips.STAT_STRENGTH).begins_with("Each point: +5% damage"),
			"a balance edit in data moves the text")
	run.game = DB.config


func test_the_respec_hint_counts_the_potions() -> void:
	await make_stage()
	var tab := _stats_tab()
	var label := ""
	for node: Node in tab.find_children("*", "Label", true, false):
		if (node as Label).text.begins_with("Respec:"):
			label = (node as Label).text
	assert_eq(label, "Respec: drink a Respec Potion (you have 1) to refund allocated points.")
	tab.pulse_points()
	await wait_seconds(0.45)
	assert_true(tab.is_inside_tree())


func test_the_keyboard_cursor_shows_the_attribute_breakdown() -> void:
	# Review fix (5.2, U1): Up/Down and the plan keys show the selected attribute's breakdown at once, beside the
	# window; it follows the plan and goes when the window loses the keyboard.
	await make_stage()
	fixture.run.profile.skill_points = 1
	var tab := _stats_tab()
	var window := manager.character()
	assert_true(window.keyboard_focused)
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_eq(tab.tooltip_row(), 1, "Down shows Dexterity's tooltip")
	assert_true(Overlay.tooltips().is_showing(), "at once, no delay")
	assert_true(Overlay.tooltips().current_content().title.begins_with("Dexterity"))
	assert_true(Array(shown_tip_lines()).has(StatTooltips.rule_text(fixture.run, StatTooltips.STAT_DEXTERITY)),
			"the row's rule: %s" % str(shown_tip_lines()))
	assert_eq(Overlay.tooltips().current_content().frame_rect, window.tooltip_frame(), "placed beside the window")
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_true(Array(shown_tip_lines()).any(func(line: String) -> bool: return line.begins_with("Planned:")),
			"the plan shows in the open tooltip: %s" % str(shown_tip_lines()))
	assert_true(window.handle_input(action_key(&"move_n")))
	assert_eq(tab.tooltip_row(), 0, "Up moves it to Strength")
	router.set_keyboard_owner(null)
	assert_eq(tab.tooltip_row(), -1, "losing the keyboard hides it")


func test_a_round_refreshes_a_shown_value_tooltip() -> void:
	await make_stage()
	var tab := _stats_tab()
	assert_true(manager.character().handle_input(action_key(&"move_n")))
	assert_eq(tab.tooltip_row(), 0)
	var before := Overlay.tooltips().current_content().title
	var strength := hero().stats.stat(fixture.run.game.stat_strength)
	strength.base_value += 2.0
	tab.refresh()
	assert_ne(Overlay.tooltips().current_content().title, before, "5.4: rebuilt in place, never stale")


func test_the_derived_tooltips_explain_their_numbers() -> void:
	await make_stage()
	var run := fixture.run
	var zeros := {&"strength": 0, &"dexterity": 0, &"intellect": 0, &"willpower": 0, &"vitality": 0}
	var lines := tip_lines(StatTooltips.build(StatTooltips.DERIVED_BASIC_HIT, run, zeros))
	assert_eq(lines[0], "(6 Sword Strike + 7 Attack) × (1 + 28.8% Strength) = 16.7")
	for line: String in lines:
		assert_false(line.begins_with("Planned:"), "nothing planned: no Planned line (%s)" % line)
	lines = tip_lines(StatTooltips.build(StatTooltips.DERIVED_BASIC_HIT, run, {&"dexterity": 2, &"intellect": 1}))
	for line: String in lines:
		assert_false(line.begins_with("Planned:"), "Dexterity and Intellect do not change a Strength weapon's hit")
	run.profile.skill_points = 1
	lines = tip_lines(StatTooltips.build(StatTooltips.DERIVED_BASIC_HIT, run, {&"strength": 1}))
	assert_eq(lines[1], "Planned: (6 Sword Strike + 7 Attack) × (1 + 33.6% Strength) = 17.4",
			"a planned Strength point (the Human's 6 + 1 base × 1.2 from the vest = 8.4)")
	var health := tip_lines(StatTooltips.build(StatTooltips.DERIVED_MAX_HEALTH, run))
	assert_eq(health[0], "30 base +18 from Vitality +7.2 from Strength = 55.2", "the derivations name their attribute")
	var regen := tip_lines(StatTooltips.build(StatTooltips.DERIVED_MANA_REGEN, run))
	assert_eq(regen[0], "1.25 base +1.5 from Willpower = 2.75 per 10 turns")
	var planned := tip_lines(StatTooltips.build(StatTooltips.DERIVED_MAX_HEALTH, run, {&"vitality": 1}))
	assert_true(planned.has("Planned: 58"), "+3 a planned Vitality point: %s" % str(planned))
	for derived_key: StringName in StatTooltips.LEFT_DERIVED + StatTooltips.RIGHT_DERIVED + [StatTooltips.DERIVED_RESISTS]:
		var tip := StatTooltips.build(derived_key, run)
		assert_false(tip.title.is_empty(), "%s has a title" % derived_key)
		assert_false(tip_lines(tip).is_empty(), "%s explains itself" % derived_key)


func test_the_rows_keep_the_29_1_rects_once_themed() -> void:
	# Wave-5 fix (Appendix B 2): the tab is built outside the tree, where a stepper's unthemed minimum is 24 px wide;
	# the [-] and [+] stayed 24×16, joined, and the [+] touched the effect text. Every part keeps its 29.1 rect.
	await make_stage()
	_check_rects(_stats_tab(), "960x540")


func test_the_rows_keep_the_29_1_rects_at_800() -> void:
	await make_stage(Vector2i(800, 450))
	_check_rects(_stats_tab(), "800x450")


func _check_rects(tab: StatsTab, canvas: String) -> void:
	for k in 5:
		var y := float(StatsTab.ATTRIBUTE_Y + StatsTab.ATTRIBUTE_PITCH * k)
		var row := tab.row_controls(k)
		var minus: Control = row["minus"]
		var plus: Control = row["plus"]
		var effect: Control = row["effect"]
		assert_eq(minus.get_rect(), Rect2(116, y + 3, 16, 16), "[-] of row %d at %s" % [k, canvas])
		assert_eq(plus.get_rect(), Rect2(134, y + 3, 16, 16), "[+] of row %d at %s" % [k, canvas])
		assert_true(minus.get_rect().end.x + 2.0 <= plus.position.x, "a 2-px gap between the steppers")
		assert_true(plus.get_rect().end.x < effect.position.x, "the [+] clear of the effect text")
		assert_eq(effect.position.x, 156.0, "the effect text starts at x 156")
		assert_eq((row["value"] as Control).get_rect().end.x, 88.0, "the value ends at x 88")
		assert_true((row["effect"] as RichTextLabel).get_content_width() <= effect.size.x,
				"row %d's effect fits at %s" % [k, canvas])
	for k in StatTooltips.LEFT_DERIVED.size():
		var parts := tab.derived_controls(StatTooltips.LEFT_DERIVED[k])
		# DECISIONS UL3 as amended (2026-11-14): the stat's 14-px icon first, the name 17 px in.
		assert_eq((parts["name"] as Control).position, Vector2(17, StatsTab.DERIVED_ROW_Y + StatsTab.DERIVED_PITCH * k))
		assert_eq((parts["value"] as Control).get_rect().end.x, 184.0)
	for k in StatTooltips.RIGHT_DERIVED.size():
		var parts := tab.derived_controls(StatTooltips.RIGHT_DERIVED[k])
		assert_eq((parts["name"] as Control).position.x, 209.0)
		assert_eq((parts["value"] as Control).get_rect().end.x, 376.0)
	var headers := 0
	var buttons: Dictionary = {}
	for node: Node in tab.get_children():
		var label := node as Label
		if label != null and label.theme_type_variation == &"SectionHeader":
			headers += 1
			assert_eq(label.size.y, 13.0, "a section header is 13 px tall: %s" % label.text)
		var button := node as PixelButton
		if button != null:
			buttons[button.text] = button.get_rect()
	assert_eq(headers, 4, "ATTRIBUTES, DERIVED, RESISTS, ACTIVE")
	# [Reset] and [Apply] end at the content's right edge (376), 4 px apart, clear of "N points to spend" (ends at 274);
	# Apply's 44 px of the table are below the 48-px button minimum, so before the fix it ran to x 380.
	var reset: Rect2 = buttons.get("Reset", Rect2())
	var apply: Rect2 = buttons.get("Apply", Rect2())
	assert_eq(apply.end.x, 376.0, "Apply ends at the content's edge: %s" % apply)
	assert_eq(reset.end.x + 4.0, apply.position.x, "a 4-px gap: %s %s" % [reset, apply])
	assert_true(reset.position.x >= 274.0, "Reset clear of the points line: %s" % reset)
	assert_eq(apply.position.y, 37.0, "BE phase C4 (GDD §15.4): the points row at y 40, under the auto row")
	assert_eq(reset.size, Vector2(49, 21))
