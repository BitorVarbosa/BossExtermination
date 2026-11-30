extends WindowsTestCase
## Skill tooltips and skill lines (M14; UI_DESIGN 5.6.2, 4.11, 3.3 S15; DECISIONS G3, G7, G11): the header, the live
## effect lines, the crit and Shift formula lines, the cost, the live readiness in its four states, item casts paying
## the item's cost, the footers, the kit without a run, and the skill book's and the hotbar's lines.


func _texts(tip: TooltipContent, with_shift: bool = true) -> PackedStringArray:
	var out := PackedStringArray()
	for part: Dictionary in tip.sections:
		for line: Dictionary in part["rows"]:
			if not with_shift and bool(line.get("shift", false)):
				continue
			out.append(str(line.get("text", "")))
	return out


func _color_of(tip: TooltipContent, text: String) -> Color:
	for part: Dictionary in tip.sections:
		for line: Dictionary in part["rows"]:
			if str(line.get("text", "")) == text:
				return line["color"]
	return Color(0, 0, 0, 0)


func test_fireball_follows_the_5_6_2_template() -> void:
	await make_stage()
	var run := fixture.run
	var fireball := DB.skill(&"skill.fireball")
	var tip := SkillTooltips.build(fireball, run, SkillTooltips.CONTEXT_HOTBAR, null, "1")
	assert_eq(tip.title, "Fireball")
	var fire := SkillTooltips.first_damage(fireball).element
	assert_eq(tip.title_color, fire.number_color, "the element colour")
	# Milestone 22 step 5 (UI_DESIGN 34.8): the subtitle starts with the circle.
	assert_eq(tip.subtitle, "CIRCLE 2 SPELL · FIRE · AIMED BLAST · FIRE STAFF")
	# Milestone 17 step 2 (AT7, AT16): the kit's Fire Staff adds Spell Power to the base; step 3: the Human's +1 every
	# attribute (Intellect 9, Dexterity 6.6 under the vest). Milestone 22 step 5 (DECISIONS LV21, LV22): the staff's Spell
	# Power is 3, Intellect gives 5 % a point, Fireball deals 70 % to each target, and its circle needs Intellect 15 (the
	# Adventurer's base 6: Fireball is no starting skill of its class).
	assert_eq(_texts(tip, false), PackedStringArray(["11 Fire to each enemy in a 3×3 area.", "Applies Burn ×2.",
			"Scales with Intellect (+45%)",
			"Crit 16.6%: 22.", "5 MP · cooldown 2 turns · range 6", "Requires Intellect 15  (you have 6)",
			"Needs line of sight.", "Ready."]))
	assert_true(_texts(tip).has(
			"(8 base + 3 Spell Power) × (1 + 45% Intellect) × 70% area = 11.2 · crit 10% + 6.6% Dexterity"),
			"the Shift formula line: %s" % str(_texts(tip)))
	assert_eq(_color_of(tip, "Ready."), UiPalette.SUCCESS)
	assert_eq(_color_of(tip, "5 MP · cooldown 2 turns · range 6"), UiPalette.TEXT_MUTED)
	assert_true(tip.has_shift_rows(), "the formula shows only with Shift")
	assert_eq(tip.footer, "1 OR CLICK: AIM · AGAIN: CAST\nDRAG: MOVE ON THE BAR")
	assert_eq(tip.placement, TooltipContent.Placement.HOTBAR)
	assert_eq(SkillTooltips.build(fireball, run, SkillTooltips.CONTEXT_SKILLS).footer,
			"DOUBLE-CLICK/ENTER: CAST\nCTRL+1-9: PUT ON BAR")
	var guard := DB.skill(&"skill.guard")
	var guard_tip := SkillTooltips.build(guard, run, SkillTooltips.CONTEXT_HOTBAR, null, "2")
	assert_eq(guard_tip.subtitle, "CIRCLE 1 TECHNIQUE · SELF · STARTING", "milestone 22 step 5: Guard is a technique")
	assert_eq(guard_tip.footer, "2 OR CLICK: CAST (1 TURN)\nDRAG: MOVE ON THE BAR")


func test_the_basic_attack_shows_its_formula_with_attack_and_strength() -> void:
	await make_stage()
	var run := fixture.run
	var strike := hero().skills.basic_attack()
	var tip := SkillTooltips.build(strike, run, SkillTooltips.CONTEXT_SKILLS)
	assert_eq(tip.subtitle, "SLASHING · MELEE · BASIC ATTACK")
	assert_eq(_texts(tip)[0], "17 Slashing damage.")
	assert_true(_texts(tip).has("(6 base + 7 Attack) × (1 + 28.8% Strength) = 16.7 · crit 5% + 6.6% Dexterity"),
			str(_texts(tip)))
	var shown := _texts(tip, false)
	assert_eq(shown[shown.size() - 1], "No mana · no cooldown · melee", "no readiness line for a basic attack")
	assert_eq(SkillTooltips.basic_line(strike, run), "17 Slashing · crit 11.6% · from Sword (right hand)",
			"4.11 and 5.5: damage rounds half up to an integer (only the Stats tab's Basic hit shows 16.7)")


func test_readiness_has_four_states() -> void:
	await make_stage()
	var run := fixture.run
	var fireball := DB.skill(&"skill.fireball")
	assert_eq(SkillTooltips.state_chip(fireball, run)["text"], "READY")
	assert_eq(SkillTooltips.state_chip(fireball, run)["variation"], &"SuccessLabel")
	hero().skills.start_cooldown(fireball, run.turns.round_index)
	var chip := SkillTooltips.state_chip(fireball, run)
	assert_eq(chip["text"], "READY IN 3")
	assert_eq(chip["variation"], &"WarningLabel")
	assert_eq(SkillTooltips.readiness(fireball, run)["text"], "Cooldown: 3 turns left.")
	fixture.wait_rounds(2)
	assert_eq(SkillTooltips.readiness(fireball, run)["text"], "Cooldown: 1 turn left.")
	fixture.wait_rounds(1)
	hero().stats.mana.set_current(3.0)
	chip = SkillTooltips.state_chip(fireball, run)
	assert_eq(chip["text"], "NO MANA")
	assert_eq(chip["variation"], &"DangerLabel")
	var next := SkillTooltips.regen_turns(run)
	assert_true(next >= 1 and next <= 4, "the next point comes within the interval: %d" % next)
	var line := SkillTooltips.readiness(fireball, run)
	assert_eq(line["text"], "Not enough mana: 3 of 5 (+1 in %s)." % UiFormat.turns(next))
	assert_eq(line["color"], UiPalette.DANGER)
	var staff := hero().equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	bag().add(staff, 1)
	chip = SkillTooltips.state_chip(fireball, run)
	assert_eq(chip["text"], "UNAVAILABLE")
	assert_eq(chip["variation"], &"DimLabel")
	line = SkillTooltips.readiness(fireball, run)
	assert_eq(line["text"], "Unavailable: equip the Fire Staff.")
	assert_eq(line["color"], UiPalette.TEXT_DIM)


func test_mana_regeneration_counts_the_turns_to_the_next_point() -> void:
	await make_stage()
	var run := fixture.run
	hero().stats.mana.set_current(1.0)
	var before := hero().stats.mana.current
	var next := SkillTooltips.regen_turns(run)
	fixture.wait_rounds(next - 1)
	assert_eq(hero().stats.mana.current, before, "no point before the predicted turn")
	fixture.wait_rounds(1)
	assert_eq(hero().stats.mana.current, before + 1.0, "the point comes on the predicted turn")


func test_item_casts_show_the_items_cost_g11() -> void:
	await make_stage()
	var run := fixture.run
	var fireball := DB.skill(&"skill.fireball")
	var scroll := SkillTooltips.build(fireball, run, SkillTooltips.CONTEXT_HOTBAR, DB.item(&"item.scrollfireball"))
	assert_true(_texts(scroll).has("Uses up 1 scroll · no mana · no cooldown · range 6"), str(_texts(scroll)))
	assert_eq(scroll.subtitle, "CIRCLE 2 SPELL · FIRE · AIMED BLAST · SCROLL OF FIREBALL", "milestone 22 step 5: its circle")
	assert_false(_texts(scroll).has("Ready."), "an item cast has no skill readiness")
	var wand := SkillTooltips.build(fireball, run, SkillTooltips.CONTEXT_HOTBAR, DB.item(&"item.wandfireball"))
	assert_true(_texts(wand).has("5 MP (the wand's cost) · no cooldown · range 6"), str(_texts(wand)))


func test_the_kit_builds_without_a_run() -> void:
	var tip := SkillTooltips.build(DB.skill(&"skill.fireball"), null, SkillTooltips.CONTEXT_KIT)
	assert_eq(_texts(tip, false), PackedStringArray(["8 Fire damage.", "Applies Burn ×2.", "Crit 10%: 16.",
			"5 MP · cooldown 2 turns · range 6", "Needs line of sight."]), "the base numbers, no readiness")
	assert_eq(tip.footer, "")
	assert_eq(tip.subtitle, "CIRCLE 2 SPELL · FIRE · AIMED BLAST · STARTING", "milestone 22 step 5: its circle")
	assert_eq(tip.placement, TooltipContent.Placement.MENU)
	# Milestone 22 step 5 (UI_DESIGN 34.8; DECISIONS LV23): the circle before the cost; Guard costs 2.
	assert_eq(SkillTooltips.summary_line(DB.skill(&"skill.guard")), "C1 · 2 MP · cooldown 4 · self")


func test_skill_book_and_hotbar_lines() -> void:
	await make_stage()
	var run := fixture.run
	var fireball := DB.skill(&"skill.fireball")
	var guard := DB.skill(&"skill.guard")
	# Milestone 22 step 5 (UI_DESIGN 34.8; DECISIONS LV23): the circle before the cost; Guard costs 2.
	assert_eq(SkillTooltips.summary_line(fireball, run), "C2 · 5 MP · cooldown 2 · range 6 · from Fire Staff")
	assert_eq(SkillTooltips.summary_line(guard, run), "C1 · 2 MP · cooldown 4 · self · starting skill")
	hero().skills.learn(DB.skill(&"skill.heal"))
	assert_eq(SkillTooltips.source_text(DB.skill(&"skill.heal"), run), "learned")
	assert_eq(SkillTooltips.caption(fireball, run, "1"), "1 · Fireball · 5 MP · CD 2 · R6")
	assert_eq(SkillTooltips.caption(guard, run, "2"), "2 · Guard · 2 MP · CD 4")
	hero().stats.mana.set_current(1.0)
	assert_eq(SkillTooltips.caption(fireball, run, "1"), "1 · Fireball · 5 MP · CD 2 · R6 · no mana")
	assert_eq(SkillTooltips.range_text(hero().skills.basic_attack()), "melee")
	assert_eq(SkillTooltips.targeting_word(guard), "Self")


func test_a_self_skill_the_core_refuses_is_blocked_not_ready() -> void:
	# Wave 5 (3.5, 4.11, 5.6.2; G12): a heal at full health is refused by the core and shows Blocked on the hotbar; the
	# chip and the readiness line used to say READY / "Ready.".
	await make_stage()
	var run := fixture.run
	var heal := DB.skill(&"skill.heal")
	hero().skills.learn(heal)
	assert_eq(hero().stats.hp.current, hero().stats.hp.maximum(), "full health")
	var chip := SkillTooltips.state_chip(heal, run)
	assert_eq(chip["state"], SkillTooltips.STATE_BLOCKED)
	assert_eq(chip["text"], "FULL HEALTH")
	assert_eq(chip["variation"], &"DangerLabel")
	var line := SkillTooltips.readiness(heal, run)
	assert_eq(line["text"], "Already at full health.", "the core's own reason")
	assert_eq(line["color"], UiPalette.DANGER)
	assert_true(_texts(SkillTooltips.build(heal, run, SkillTooltips.CONTEXT_SKILLS)).has("Already at full health."))
	assert_false(_texts(SkillTooltips.build(heal, run, SkillTooltips.CONTEXT_SKILLS)).has("Ready."))
	assert_eq(SkillTooltips.precheck(heal, run), "Already at full health.")
	assert_eq(SkillTooltips.precheck(heal, run), Hotbar.skill_check(run, heal), "the hotbar's own pre-check")
	assert_true(SkillTooltips.caption(heal, run, "3").ends_with(" · full health"), SkillTooltips.caption(heal, run, "3"))
	hurt_hero(5.0)
	assert_eq(SkillTooltips.state_chip(heal, run)["text"], "READY", "wounded: a heal would land")
	assert_eq(SkillTooltips.readiness(heal, run)["text"], "Ready.")
	assert_eq(SkillTooltips.precheck(heal, run), "")
	var guard := DB.skill(&"skill.guard")
	assert_eq(SkillTooltips.state_chip(guard, run)["text"], "READY", "a self skill the core accepts stays READY")
	assert_eq(SkillTooltips.blocked_reason(DB.skill(&"skill.fireball"), run), "", "aimed skills are checked when aimed")
	assert_eq(SkillTooltips.blocked_word("Something else."), "BLOCKED")


func test_a_skill_names_the_attribute_it_scales_with() -> void:
	# UI_DESIGN 29.3 (DECISIONS AT6): "Scales with Dexterity (+22%)"; heals with Willpower; item heals never scale.
	await make_stage()
	var player := fixture.run.player
	# Milestone 22 step 5 (DECISIONS LV22, LV23): heals 5 % a point of Willpower; a technique scales as its weapon strike
	# does (the hero's Sword: Strength), whatever its own attribute.
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.heal"), player), "Scales with Willpower (+30%)")
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.aimedshot"), player), "Scales with Strength (+28.8%)")
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.swordbasic"), player), "Scales with Strength (+28.8%)")
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.guard"), player), "", "no damage, no heal")
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.potionheal"), player, DB.item(&"item.healthpotion")), "",
			"an item's heal never scales (GU29)")
	assert_eq(SkillTooltips.scales_line(DB.skill(&"skill.heal"), null), "", "no hero (the kit card)")
