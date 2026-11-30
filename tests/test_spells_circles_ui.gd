extends TestCase
## Spells and techniques on screen (roadmap milestone 22, step 5; UI_DESIGN 34.8, 34.12; ARCHITECTURE §41.6): the skill
## tooltip's circle in its subtitle, its requirement line (muted when met, in danger with what the hero has when not,
## none for the class's starting skills), a technique's "Weapon strike ×1.5" damage line and formula, an area spell's
## share in its formula, a book's and a manual's refused learn line and circle row, a wand's need, a scroll's line,
## the Skills tab's "C2" and the Library's book page.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


static func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


static func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


# Every row of [param tip] as {text, color}, in order.
static func _rows(tip: TooltipContent) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in tip.sections:
		for row: Dictionary in part.get("rows", []):
			var text := str(row.get("text", ""))
			if row.has("parts"):
				text = TooltipContent.parts_text(row["parts"])
			out.append({"text": text, "color": row.get("color", TooltipContent.DEFAULT_COLOR)})
	return out


static func _row_of(tip: TooltipContent, prefix: String) -> Dictionary:
	for row: Dictionary in _rows(tip):
		if str(row["text"]).strip_edges().begins_with(prefix):
			return row
	return {}


# A run of the kit profile (the Adventurer) whose hero has Intellect, Willpower, Strength and Dexterity
# [param amount] as base values.
func _run(amount: float) -> RunSession:
	_fx = RunFixture.make()
	var hero := _fx.run.player
	for def: StatDef in [DB.config.stat_intellect, DB.config.stat_willpower, DB.config.stat_strength,
			DB.config.stat_dexterity]:
		hero.stats.stat(def).base_value = amount
	return _fx.run


func test_the_subtitle_names_the_circle() -> void:
	var run := _run(10.0)
	var bolt := SkillTooltips.build(_skill(&"skill.bolt_of_fire"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_true(bolt.subtitle.begins_with("CIRCLE 3 SPELL · FIRE"), bolt.subtitle)
	var strike := SkillTooltips.build(_skill(&"skill.power_strike"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_true(strike.subtitle.begins_with("CIRCLE 1 TECHNIQUE"), strike.subtitle)
	var swing := SkillTooltips.build(_skill(&"skill.fists"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_false(swing.subtitle.contains("CIRCLE"), "a basic attack has no circle")


func test_the_requirement_line_met_unmet_and_starting() -> void:
	var run := _run(10.0)
	var tip := SkillTooltips.build(_skill(&"skill.bolt_of_fire"), run, SkillTooltips.CONTEXT_SKILLS)
	var row := _row_of(tip, "Requires Intellect 25")
	assert_eq(str(row.get("text", "")), "Requires Intellect 25  (you have 10)")
	assert_eq(row.get("color"), UiPalette.DANGER, "unmet: danger")
	tip = SkillTooltips.build(_skill(&"skill.throw_flame"), run, SkillTooltips.CONTEXT_SKILLS)
	row = _row_of(tip, "Requires Intellect 8")
	assert_eq(str(row.get("text", "")), "Requires Intellect 8")
	assert_eq(row.get("color"), UiPalette.TEXT_MUTED, "met: muted")
	tip = SkillTooltips.build(_skill(&"skill.smite"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_false(_row_of(tip, "Requires Willpower 15").is_empty(), "Holy: Willpower")
	tip = SkillTooltips.build(_skill(&"skill.cleave"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_false(_row_of(tip, "Requires Strength 15").is_empty(), "a technique: Strength")
	# The Adventurer's Guard is its starting skill: no requirement (LV21).
	tip = SkillTooltips.build(_skill(&"skill.guard"), run, SkillTooltips.CONTEXT_HOTBAR)
	assert_true(_row_of(tip, "Requires").is_empty(), "a starting skill shows none")
	tip = SkillTooltips.build(_skill(&"skill.fireball"), run, SkillTooltips.CONTEXT_HOTBAR,
		_item(&"item.scrollfireball"))
	assert_true(_row_of(tip, "Requires").is_empty(), "a scroll's cast asks nothing")
	tip = SkillTooltips.build(_skill(&"skill.bolt_of_magma"), run, SkillTooltips.CONTEXT_HOTBAR,
		_item(&"it.wand_of_magma"))
	assert_false(_row_of(tip, "Requires Intellect 25").is_empty(), "a wand's does")
	assert_eq(SkillTooltips.cost_line(_skill(&"skill.backstab")), "1 MP · cooldown 2 turns · melee", "Backstab: 1 MP")


func test_a_technique_reads_as_a_weapon_strike() -> void:
	var run := _run(10.0)
	var hero := run.player
	var power_strike := _skill(&"skill.power_strike")
	var tip := SkillTooltips.build(power_strike, run, SkillTooltips.CONTEXT_SKILLS)
	var expected := "Weapon strike ×1.5 · %s Slashing" % SkillText.amount(CombatFormulas.strike_damage(hero) * 1.5)
	assert_false(_row_of(tip, expected).is_empty(), "%s in %s" % [expected, ", ".join(_texts(tip))])
	var formula := SkillTooltips.formula_line(power_strike, hero)
	assert_true(formula.contains(" × 1.5 = "), formula)
	var scales := SkillTooltips.scales_line(power_strike, hero)
	assert_true(scales.begins_with("Scales with"), scales)
	# Without a hero (the creation kit) the element alone.
	var kit := SkillTooltips.build(_skill(&"skill.shieldbash"), null, SkillTooltips.CONTEXT_KIT)
	assert_false(_row_of(kit, "Weapon strike ×1").is_empty(), ", ".join(_texts(kit)))
	assert_true(_row_of(kit, "Requires").is_empty(), "the kit shows no requirement")


func test_an_area_spell_shows_its_share() -> void:
	var run := _run(10.0)
	var formula := SkillTooltips.formula_line(_skill(&"skill.fireball"), run.player)
	assert_true(formula.contains(" × 70% area = "), formula)
	assert_false(SkillTooltips.formula_line(_skill(&"skill.frostbolt"), run.player).contains("area"), "single target")


func test_the_skills_tab_shows_the_circle_before_the_cost() -> void:
	var run := _run(10.0)
	var line := SkillTooltips.summary_line(_skill(&"skill.bolt_of_fire"), run)
	assert_true(line.begins_with("Fire · C3 · 7 MP"), line)
	assert_true(SkillTooltips.summary_line(_skill(&"skill.power_strike")).begins_with("C1 · 2 MP"))
	assert_eq(SkillTooltips.circle_chip(_skill(&"skill.swordbasic")), "")


func test_a_book_and_a_manual_say_why_they_can_t_be_learned() -> void:
	var run := _run(5.0)
	var hero := run.player
	hero.inventory.add(_item(&"it.tome_of_bolt_of_fire"), 1)
	var stack := _fx.bag_stack(&"it.tome_of_bolt_of_fire")
	var tip := ItemTooltips.build(stack.def, run, 1, ItemTooltips.CONTEXT_BAG, stack.uid)
	var refused := _row_of(tip, "Requires Intellect 25.")
	assert_eq(str(refused.get("text", "")), "Requires Intellect 25. (you have 5)", ", ".join(_texts(tip)))
	assert_eq(refused.get("color"), UiPalette.DANGER)
	assert_true(_row_of(tip, "Read: teaches").is_empty(), "the learn line becomes the refusal")
	assert_false(_row_of(tip, "Circle 3 spell").is_empty(), "its circle follows")
	# A manual a hero meets: its learn line and its circle with the need, muted.
	hero.stats.stat(DB.config.stat_strength).base_value = 9.0
	hero.inventory.add(_item(&"it.manual_of_power_strike"), 1)
	var manual := _fx.bag_stack(&"it.manual_of_power_strike")
	tip = ItemTooltips.build(manual.def, run, 1, ItemTooltips.CONTEXT_BAG, manual.uid)
	assert_false(_row_of(tip, "Read: teaches Power Strike").is_empty(), ", ".join(_texts(tip)))
	var circle := _row_of(tip, "Circle 1 technique")
	assert_eq(str(circle.get("text", "")), "Circle 1 technique · Requires Strength 8")
	assert_eq(circle.get("color"), UiPalette.TEXT_MUTED)
	assert_eq(ItemText.type_word(manual.def), "Manual")


func test_a_wand_shows_its_need_and_a_scroll_that_anyone_may_read_it() -> void:
	var run := _run(5.0)
	var hero := run.player
	hero.stats.mana.current = hero.stats.mana.maximum()
	hero.inventory.add(_item(&"it.wand_of_magma"), 1)
	hero.inventory.add(_item(&"item.scrollfireball"), 1)
	var wand := _fx.bag_stack(&"it.wand_of_magma")
	var tip := ItemTooltips.build(wand.def, run, 1, ItemTooltips.CONTEXT_BAG, wand.uid)
	var refused := _row_of(tip, "Requires Intellect 25.")
	assert_eq(str(refused.get("text", "")), "Requires Intellect 25. (you have 5)", ", ".join(_texts(tip)))
	var count := 0
	for row: Dictionary in _rows(tip):
		if str(row["text"]).begins_with("Requires Intellect 25"):
			count += 1
	assert_eq(count, 1, "said once")
	var scroll := _fx.bag_stack(&"item.scrollfireball")
	tip = ItemTooltips.build(scroll.def, run, 1, ItemTooltips.CONTEXT_BAG, scroll.uid)
	assert_false(_row_of(tip, ItemTooltips.SCROLL_LINE).is_empty(), ", ".join(_texts(tip)))
	assert_true(_row_of(tip, "Requires").is_empty())


func test_the_library_s_book_page_shows_the_circle_and_need() -> void:
	var lines := LibraryText.item_lines(_item(&"it.tome_of_bolt_of_fire"))
	var texts := PackedStringArray()
	for line: Dictionary in lines:
		texts.append(str(line["text"]).strip_edges())
	assert_true(texts.has("Read: teaches Bolt of Fire"), ", ".join(texts))
	assert_true(texts.has("Circle 3 spell · Requires Intellect 25"), ", ".join(texts))
	lines = LibraryText.item_lines(_item(&"it.manual_of_cleave"))
	texts.clear()
	for line: Dictionary in lines:
		texts.append(str(line["text"]).strip_edges())
	assert_true(texts.has("Circle 2 technique · Requires Strength 15"), ", ".join(texts))


static func _texts(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in _rows(tip):
		out.append(str(row["text"]))
	return out
