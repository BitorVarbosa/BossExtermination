extends WindowsTestCase
## Item words and item tooltips (M14; UI_DESIGN 4.9 summary lines, 5.6.1): the type word and summary of every shipped
## item, the 5.6.1 template (header, facet lines and colours, IF EQUIPPED from the core's equip preview, the Shift
## comparison panel, the footer of each surface), the live use lines (G12, G4) and the kit's run-less tooltips.


func _rows(tip: TooltipContent) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in tip.sections:
		for line: Dictionary in part["rows"]:
			out.append(line)
	return out


func _texts(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for line: Dictionary in _rows(tip):
		if line["kind"] == TooltipContent.ROW_PARTS:
			out.append(TooltipContent.parts_text(line["parts"]))
		else:
			out.append(str(line.get("text", "")))
	return out


func _color_of(tip: TooltipContent, text: String) -> Color:
	for line: Dictionary in _rows(tip):
		if str(line.get("text", "")) == text:
			return line["color"]
	return Color(0, 0, 0, 0)


func _headers(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for part: Dictionary in tip.sections:
		out.append(str(part.get("header", "")))
	return out


func test_every_shipped_item_has_a_type_word_and_a_summary() -> void:
	await make_stage()
	var count := 0
	for value: Variant in DB.all(&"ItemDef"):
		var def := value as ItemDef
		count += 1
		var word := ItemText.type_word(def)
		assert_false(word.is_empty(), "%s has a type word" % def.id)
		assert_eq(word, def.type_name, "%s: the type word is ItemDef.type_name" % def.id)
		for summary: String in [ItemText.summary(def), ItemText.summary(def, fixture.run)]:
			assert_true(summary.begins_with(word), "%s: '%s' starts with its type word" % [def.id, summary])
			assert_false(summary.contains(" ·  ·") or summary.ends_with(" · ") or summary.contains("  "),
					"%s: '%s' has no empty part" % [def.id, summary])
	assert_true(count >= 45, "every shipped item was checked: the port's 45 (the 3 bows included) and milestone 16's")


func test_summary_lines_of_4_9() -> void:
	await make_stage()
	var run := fixture.run
	var expected := {
		# Milestone 22 step 4 (DECISIONS LV16): every striking weapon grants its Basic Attack (medium: 3).
		&"item.sword": "Sword · right hand · +3 Attack",
		&"it.longsword": "Sword · right hand · +3 Attack",
		# Milestone 22 step 5 (DECISIONS LV22): a staff's Spell Power is its quality's Attack (3 at Basic).
		&"item.firestaff": "Staff · either hand · +3 Intellect · Spell Power +3 · grants Fireball · Gold Fire Ward",
		&"it.shield": "Shield · left hand · +4 Max Health · +1 Attack · Armour +2 · Evasion -3%",
		&"it.ringmail": "Armour · +8 Max Health · Armour +2",
		&"it.ringstr": "Ring · either ring slot · +15% Strength",
		&"it.amuletmag": "Amulet · +25% Intellect · +15 Max Mana",
		&"item.healthpotion": "Potion · heals 30% HP",
		&"item.scrollfireball": "Scroll · casts Fireball · no mana",
		&"item.wandfireball": "Wand · Fireball · 5 MP",
		&"item.bookheal": "Book · teaches Heal",
		&"it.bread": "Food · heals 5 HP",
		&"item.gold": "Currency · feeds the Gold Fire Ward",
		&"it.gem": "Valuable",
	}
	for id: StringName in expected:
		assert_eq(ItemText.summary(DB.item(id), run), expected[id], String(id))
	assert_eq(ItemText.summary(DB.item(&"item.respec"), run), "Potion · nothing to refund", "nothing allocated yet")
	assert_eq(ItemText.summary(DB.item(&"item.respec")), "Potion · refunds allocated points", "no run: the kit card")
	run.profile.skill_points = 3
	assert_eq(run.allocate_points({&"strength": 3}), "")
	assert_eq(ItemText.summary(DB.item(&"item.respec"), run), "Potion · refunds 3 points")
	hero().skills.learn(DB.skill(&"skill.heal"))
	assert_eq(ItemText.summary(DB.item(&"item.bookheal"), run), "Book · Heal (already known)")
	hero().equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	assert_eq(ItemText.summary(DB.config.gold_item, run), "Currency", "no ward worn: plain currency")


func test_type_words_are_derived_from_the_facets_when_the_content_has_none() -> void:
	var cases := {&"item.sword": "Weapon", &"item.firestaff": "Staff", &"it.shield": "Shield", &"it.helm": "Helmet",
		&"it.plate": "Armour", &"it.cloak": "Cloak", &"it.amuletvig": "Amulet", &"it.ringhp": "Ring",
		&"it.gloves": "Gloves", &"it.boots": "Boots", &"item.bookheal": "Book", &"item.respec": "Potion",
		&"item.healthpotion": "Potion", &"it.bread": "Food", &"item.scrollfireball": "Scroll",
		&"item.wandfireball": "Wand", &"item.gold": "Currency", &"it.gem": "Valuable"}
	for id: StringName in cases:
		var shipped := DB.item(id)
		var bare := ItemDef.new()
		bare.id = StringName(String(id) + ".bare")
		bare.display_name = shipped.display_name
		bare.facets = shipped.facets
		bare.is_currency = shipped.is_currency
		bare.value = shipped.value
		assert_eq(ItemText.type_word(bare), cases[id], String(id))
	assert_eq(ItemText.type_word(ItemDef.new()), "Item")


func test_slot_names_rules_hints_and_counts() -> void:
	assert_eq(ItemText.slot_name(Enums.EquipSlot.RIGHT_HAND), "Right hand")
	assert_eq(ItemText.slot_name(Enums.EquipSlot.LEFT_RING), "Left ring")
	assert_eq(ItemText.slot_rule(DB.item(&"item.firestaff")), "either hand")
	assert_eq(ItemText.slot_rule(DB.item(&"it.ringhp")), "either ring slot")
	assert_eq(ItemText.slot_rule(DB.item(&"item.healthpotion")), "")
	assert_eq(ItemText.slot_hint(Enums.EquipSlot.HEAD), "Accepts helmets and hats.")
	for slot in Equipment.SLOT_COUNT:
		assert_false(ItemText.slot_hint(slot).is_empty(), "slot %d has a hint" % slot)
		assert_false(ItemText.slot_caption(slot).is_empty(), "slot %d has a caption" % slot)
	assert_eq(ItemText.slot_caption(Enums.EquipSlot.RIGHT_HAND), "RIGHT\nHAND")
	assert_eq(ItemText.name_with_count(DB.item(&"item.healthpotion"), 2), "Health Potion ×2")
	assert_eq(ItemText.name_with_count(DB.item(&"item.healthpotion"), 1), "Health Potion")
	assert_eq(ItemText.rarity_color(DB.item(&"it.longsword"), DB.config), DB.config.rarity.color_for(Enums.Rarity.UNCOMMON))
	assert_eq(ItemText.rarity_color(DB.config.gold_item, DB.config), UiPalette.GOLD, "currency is gold")


func test_a_weapon_tooltip_follows_the_5_6_1_template() -> void:
	await make_stage()
	var run := fixture.run
	# Milestone 22 step 4 (DECISIONS LV16, LV17): a Fine Long Sword (Attack 13) for a level-10 hero with Strength 15.
	_meet_fine(run)
	bag().add(_fine_long_sword(), 1)
	var stack := fixture.bag_stack(&"it.longsword")
	var tip := ItemTooltips.build(stack.def, run, 1, ItemTooltips.CONTEXT_BAG, stack.uid)
	assert_eq(tip.title, "Fine Long Sword")
	assert_eq(tip.title_quality, 1, "the quality's numeral")
	assert_eq(tip.title_color, DB.config.rarity.color_for(Enums.Rarity.UNCOMMON), "the rarity colour from content")
	assert_eq(tip.subtitle, "UNCOMMON SWORD · RIGHT HAND")
	assert_eq(tip.icon, stack.def.icon)
	var texts := _texts(tip)
	# UI_DESIGN 34.7: the stat lines at the quality, then the grades and the requirements (met: muted), then the skills.
	assert_eq(texts[0], "+13 Attack")
	# DECISIONS UL3 (the user's item 3, 2026-11-14): a stat line in its stat's colour, behind its icon.
	assert_eq(_color_of(tip, "+13 Attack"), UiPalette.stat(&"stat.attack"))
	assert_eq(_rows(tip)[0].get("icon", ""), StatIcons.of_stat(&"stat.attack"))
	assert_eq(texts[1], "Scaling: STR B")
	assert_eq(texts[2], "Requires level 10")
	assert_eq(_color_of(tip, "Requires level 10"), UiPalette.TEXT_MUTED)
	assert_eq(texts[3], "Requires Strength 15")
	assert_eq(texts[4], "Basic attack: Sword Strike")
	assert_eq(_color_of(tip, "Basic attack: Sword Strike"), UiPalette.TIP_SKILL)
	# DECISIONS UL3: the basic attack's detail in its element's colour behind its icon (the icon replaces the indent).
	assert_eq(texts[5], "6 Slashing · crit 5%")
	assert_eq(_color_of(tip, "6 Slashing · crit 5%"), UiPalette.element_text(&"element.slashing"))
	assert_eq(_headers(tip)[1], "IF EQUIPPED", "the header alone (UL21)")
	assert_true(texts.has("Attack  7 » 17  +10"), "IF EQUIPPED reads the core's preview: %s" % str(texts))
	var parts: Array = []
	for line: Dictionary in _rows(tip):
		if line["kind"] == TooltipContent.ROW_PARTS:
			parts = line["parts"]
	assert_eq((parts[1] as Dictionary)["color"], UiPalette.SUCCESS, "an increase is success")
	assert_eq(tip.description, stack.def.description, "the flavour text last")
	assert_eq(tip.footer, "DOUBLE-CLICK/ENTER: EQUIP (1 TURN)\nRIGHT-CLICK: MORE · SHIFT: COMPARE")
	assert_eq(tip.placement, TooltipContent.Placement.RIGHT_DOCK)
	assert_not_null(tip.compare, "Shift compares with the worn Sword")
	assert_eq(tip.compare_header, "EQUIPPED · RIGHT HAND")
	assert_eq(tip.compare.title, "Sword")
	assert_eq(tip.compare.footer, "", "the comparison has no footer")
	assert_eq(_headers(tip.compare).size(), 1, "and no IF EQUIPPED")


# Milestone 22 step 4 (DECISIONS LV17): the fixture's hero meets a Fine item's need (level 10, Strength 15).
func _meet_fine(run: RunSession) -> void:
	run.player.level = 10
	run.player.stats.stat(DB.config.stat_strength).base_value = 15.0


# A Fine Long Sword (Uncommon, Attack 13).
func _fine_long_sword() -> ItemDef:
	return ItemForge.with_quality(DB.item(&"it.longsword"), 1, DB.config.smith)


func test_if_equipped_names_an_empty_slot_and_the_g10_heal() -> void:
	await make_stage()
	var run := fixture.run
	bag().add(DB.item(&"it.ringhp"), 1)
	var stack := fixture.bag_stack(&"it.ringhp")
	var tip := ItemTooltips.build(stack.def, run, 1, ItemTooltips.CONTEXT_BAG, stack.uid)
	assert_eq(_headers(tip)[1], "IF EQUIPPED")
	assert_true(_texts(tip).has("Max Health  55.2 » 63.2  +8  (heals 8)"), str(_texts(tip)))
	assert_true(_texts(tip).has("Armour  1 » 2  +1"), "milestone 17 step 2: the ring adds to the vest's Armour")
	assert_null(tip.compare, "nothing to compare with in an empty slot")
	assert_eq(tip.footer, "DOUBLE-CLICK/ENTER: EQUIP (1 TURN)\nRIGHT-CLICK: MORE")


func test_use_lines_are_live_g12_g4() -> void:
	await make_stage()
	var run := fixture.run
	var potion := fixture.bag_stack(&"item.healthpotion")
	var tip := ItemTooltips.build(potion.def, run, potion.count, ItemTooltips.CONTEXT_BAG, potion.uid)
	assert_eq(_texts(tip)[0], "Drink: heals 30% HP")
	assert_eq(_color_of(tip, "Drink: heals 30% HP"), UiPalette.TIP_USE)
	assert_eq(_texts(tip)[1], "Already at full health.")
	assert_eq(_color_of(tip, "Already at full health."), UiPalette.DANGER)
	hurt_hero(6.0)
	tip = ItemTooltips.build(potion.def, run, potion.count, ItemTooltips.CONTEXT_BAG, potion.uid)
	assert_eq(_texts(tip), PackedStringArray(["Drink: heals 30% HP (you would gain 6)"]))
	var book := fixture.bag_stack(&"item.bookheal")
	assert_eq(_texts(ItemTooltips.build(book.def, run, 1, ItemTooltips.CONTEXT_BAG, book.uid))[0],
			"Read: teaches Heal")
	hero().skills.learn(DB.skill(&"skill.heal"))
	tip = ItemTooltips.build(book.def, run, 1, ItemTooltips.CONTEXT_BAG, book.uid)
	assert_eq(_texts(tip)[0], "You already know Heal.")
	assert_eq(_color_of(tip, "You already know Heal."), UiPalette.DANGER)
	var respec := fixture.bag_stack(&"item.respec")
	assert_eq(_texts(ItemTooltips.build(respec.def, run, 1, ItemTooltips.CONTEXT_BAG, respec.uid))[0],
			"Nothing to refund.")
	run.profile.skill_points = 3
	run.allocate_points({&"strength": 2, &"intellect": 1})
	assert_eq(_texts(ItemTooltips.build(respec.def, run, 1, ItemTooltips.CONTEXT_BAG, respec.uid))[0],
			"Drink: refunds your 3 allocated points")
	var wand := fixture.bag_stack(&"item.wandfireball")
	tip = ItemTooltips.build(wand.def, run, 1, ItemTooltips.CONTEXT_BAG, wand.uid)
	assert_eq(_texts(tip)[0], "Apply: casts Fireball · 5 MP · no cooldown", "the wand's own cost (G11)")
	# Milestone 17 step 2 (AT16): the kit's Fire Staff adds its Spell Power to the base, x (1 + INT x its rate);
	# milestone 22 step 5 (DECISIONS LV22): its Spell Power is 3, Intellect 10 gives +50 % and Fireball deals 70 % to each
	# target: (8 + 3) x 1.5 x 0.7 = 11.6.
	assert_eq(_texts(tip)[1], "12 Fire to each enemy in a 3×3 area.", "the effect with the hero's numbers")
	# Milestone 22 step 5 (UI_DESIGN 34.8): the wand's spell is circle 2: the hero's Intellect 7 (its base) is short.
	assert_true(_texts(tip).has("Requires Intellect 15. (you have 7)"), str(_texts(tip)))
	hero().stats.stat(DB.config.stat_intellect).base_value = 15.0
	hero().stats.mana.set_current(3.0)
	tip = ItemTooltips.build(wand.def, run, 1, ItemTooltips.CONTEXT_BAG, wand.uid)
	assert_true(_texts(tip).has("Not enough mana: Wand of Fireball needs 5, you have 3."), str(_texts(tip)))
	var gold := ItemStack.new(DB.config.gold_item, 3)  # gold never sits in the bag now (GU2): a loose stack
	assert_eq(_texts(ItemTooltips.build(gold.def, run, gold.count, ItemTooltips.CONTEXT_BAG, gold.uid))[0],
			"Currency: the Gold Fire Ward spends 1 per fire hit it stops.")


func test_stacks_footers_and_the_kit_without_a_run() -> void:
	await make_stage()
	var run := fixture.run
	var potion := DB.item(&"item.healthpotion")
	var tip := ItemTooltips.build(potion, run, 3, ItemTooltips.CONTEXT_BAG)
	assert_eq(tip.title_suffix, " ×3")
	assert_eq(tip.subtitle, "COMMON POTION · STACK 3/3")
	assert_eq(ItemTooltips.build(potion, run, 1, ItemTooltips.CONTEXT_STASH).footer,
			"CLICK: TAKE (FREE)\nSHIFT+CLICK: SOME")
	assert_eq(ItemTooltips.build(potion, run, 1, ItemTooltips.CONTEXT_BAG_IN_STASH).footer,
			"CLICK: DEPOSIT (FREE)\nSHIFT+CLICK: SOME")
	var hotbar := ItemTooltips.build(potion, run, 1, ItemTooltips.CONTEXT_HOTBAR, 0, "9")
	assert_eq(hotbar.footer, "9: DRINK (1 TURN)\nDRAG OFF THE BAR: REMOVE")
	assert_eq(hotbar.placement, TooltipContent.Placement.HOTBAR)
	var sword := DB.item(&"item.sword")
	assert_eq(ItemTooltips.build(sword, run, 1, ItemTooltips.CONTEXT_EQUIPPED).footer,
			"DOUBLE-CLICK/ENTER: TAKE OFF (1 TURN)\nDRAG: MOVE")
	assert_null(ItemTooltips.build(sword, run, 1, ItemTooltips.CONTEXT_EQUIPPED).compare, "worn: nothing to compare")
	for id: StringName in [&"item.sword", &"item.firestaff", &"item.healthpotion", &"item.gold", &"item.scrollfireball",
			&"item.wandfireball", &"item.bookheal", &"item.armor", &"item.respec"]:
		var kit := ItemTooltips.build(DB.item(id), null, 1, ItemTooltips.CONTEXT_KIT)
		assert_eq(kit.footer, "", "%s: the kit card has no footer" % id)
		assert_null(kit.compare, "%s: and no comparison" % id)
		assert_eq(_headers(kit).size(), 1, "%s: and no IF EQUIPPED" % id)
		assert_false(_texts(kit).is_empty(), "%s: it still says what the item does" % id)
		assert_eq(kit.placement, TooltipContent.Placement.MENU)


func test_every_item_tooltip_lays_out_inside_the_tooltip_limits() -> void:
	await make_stage()
	var run := fixture.run
	var view := TooltipView.new()
	stage.add_child(view)
	for value: Variant in DB.all(&"ItemDef"):
		var def := value as ItemDef
		var tip := ItemTooltips.build(def, run, 2 if def.max_stack() > 1 else 1, ItemTooltips.CONTEXT_BAG)
		view.show_content(tip, true)
		await wait_frames(1)
		var width := view.get_combined_minimum_size().x
		assert_true(width >= TooltipView.MIN_WIDTH and width <= TooltipView.MAX_WIDTH,
				"%s: %d px wide" % [def.id, width])
		assert_false(tip.title.is_empty(), "%s has a title" % def.id)
		assert_false(tip.subtitle.is_empty(), "%s has a subtitle" % def.id)
	view.queue_free()


func test_a_granted_skill_shows_the_live_numbers() -> void:
	# Review fix (5.6.1, G7): "Grants: Fireball" is followed by the hero's damage, the number the skill's own tooltip,
	# the scroll and the target card show; without a run (the kit) the base numbers stay.
	await make_stage()
	var run := fixture.run
	var staff := DB.item(&"item.firestaff")
	var texts := _texts(ItemTooltips.build(staff, run, 1, ItemTooltips.CONTEXT_EQUIPPED))
	# Milestone 22 step 5 (DECISIONS LV22): the hit the cast deals, Fireball's 70 % a target ((8 + 3) x 1.45 x 0.7).
	# DECISIONS UL3: the detail behind the fire icon, in fire's red.
	assert_true(texts.has("11 Fire in a 3×3 blast · range 6 · 5 MP"), str(texts))
	var skill_tip := SkillTooltips.build(DB.skill(&"skill.fireball"), run, SkillTooltips.CONTEXT_SKILLS)
	assert_true(_texts(skill_tip)[0].begins_with("11 Fire"), "the same number as the skill tooltip")
	var kit := _texts(ItemTooltips.build(staff, null, 1, ItemTooltips.CONTEXT_KIT))
	assert_true(kit.has("8 Fire in a 3×3 blast · range 6 · 5 MP"), "no run: base numbers %s" % str(kit))
	var sword := _texts(ItemTooltips.build(DB.item(&"item.sword"), run, 1, ItemTooltips.CONTEXT_EQUIPPED))
	assert_true(sword.has("6 Slashing · crit 5%"), "the basic attack's detail stays at base numbers (5.6.1)")


func test_if_equipped_shows_the_resulting_basic_hit() -> void:
	# Review fix (5.6.1 mockup): "Basic hit 12 » 17 +5" under the stat rows, so a weapon comparison shows the damage.
	await make_stage()
	var run := fixture.run
	# Milestone 22 step 4 (DECISIONS LV16, LV17): a Fine Long Sword the hero meets (level 10, Strength 15).
	_meet_fine(run)
	bag().add(_fine_long_sword(), 1)
	var long_sword := fixture.bag_stack(&"it.longsword")
	var texts := _texts(ItemTooltips.build(long_sword.def, run, 1, ItemTooltips.CONTEXT_BAG, long_sword.uid))
	var attack := texts.find("Attack  7 » 17  +10")
	assert_true(attack >= 0, str(texts))
	var first := ItemTooltips.basic_hit_change(long_sword.def, run, run.queries.equip_preview(long_sword.uid, -1))
	assert_eq(texts[attack + 1], "Basic hit  %s » %s  %s" % [UiFormat.amount(first["before"]),
		UiFormat.amount(first["after"]), UiFormat.signed(first["delta"])], "right under the stat rows")
	bag().add(DB.item(&"it.runedsword"), 1)
	var runed := fixture.bag_stack(&"it.runedsword")
	var tip := ItemTooltips.build(runed.def, run, 1, ItemTooltips.CONTEXT_BAG, runed.uid)
	var change := ItemTooltips.basic_hit_change(runed.def, run, run.queries.equip_preview(runed.uid, -1))
	assert_false(change.is_empty())
	var hit_line := ""
	for line: String in _texts(tip):
		if line.begins_with("Basic hit"):
			hit_line = line
	assert_eq(hit_line, "Basic hit  %s » %s  %s" % [UiFormat.amount(change["before"]), UiFormat.amount(change["after"]),
		UiFormat.signed(change["delta"])])
	assert_true(float(change["after"]) > float(change["before"]), "more Attack and Strength: a harder hit")
	var ring := DB.item(&"it.ringhp")
	bag().add(ring, 1)
	var ring_stack := fixture.bag_stack(&"it.ringhp")
	for line: String in _texts(ItemTooltips.build(ring, run, 1, ItemTooltips.CONTEXT_BAG, ring_stack.uid)):
		assert_false(line.begins_with("Basic hit"), "a ring of Max Health changes no hit")


func test_the_new_stats_have_their_lines_and_order() -> void:
	# UI_DESIGN 29.3: milestone 17's stats name the stat first, percents as percents, regeneration per 10 turns, a
	# penalty in danger, in the 29.3 order after Attack.
	await make_stage()
	var game := DB.config
	var facet := EquippableFacet.new()
	facet.category = Enums.SlotCategory.CHEST
	for pair: Array in [[game.stat_gold_find, 0.1], [game.stat_evasion, -0.03], [game.stat_armour, 2.0],
			[game.stat_mana_regen, 1.0], [game.stat_willpower, 2.0], [game.stat_attack, 1.0], [game.stat_crit, 0.04],
			[game.stat_crit_damage, 0.2], [game.stat_spell_power, 2.0], [game.stat_hp_regen, 2.0],
			[game.stat_sneak, 0.25], [game.stat_vitality, 2.0]]:
		var grant := StatGrant.new()
		grant.stat = pair[0]
		grant.value = float(pair[1])
		facet.granted_stats.append(grant)
	var facets: Array[ItemFacet] = [facet]
	var robe := ItemsFixture.make_item("robe_of_tests", facets)
	var tip := ItemTooltips.build(robe, fixture.run, 1, ItemTooltips.CONTEXT_EQUIPPED)
	var texts := _texts(tip)
	assert_eq(texts.slice(0, 12), PackedStringArray(["+1 Attack", "Willpower +2", "Vitality +2", "Spell Power +2",
			"Armour +2", "Evasion -3%", "Crit Chance +4%", "Crit Damage +20%", "Mana Regen +1/10 turns",
			"Health Regen +2/10 turns", "Sneak Damage +25%", "Gold Find +10%"]), str(texts))
	var colors: Array[Color] = []
	for row: Dictionary in _rows(tip):
		colors.append(row.get("color", Color.WHITE))
	assert_eq(colors[5], UiPalette.DANGER, "a penalty in danger")
	# DECISIONS UL3: each stat in its own colour, behind its own icon.
	assert_eq(colors[4], UiPalette.stat(&"stat.armour"))
	assert_eq(colors[11], UiPalette.stat(&"stat.gold_find"))
	var icons := PackedStringArray()
	for row: Dictionary in _rows(tip).slice(0, 12):
		icons.append(str(row.get("icon", "")))
	assert_eq(icons, PackedStringArray(["attack", "willpower", "vitality", "spell_power", "armour", "evasion", "crit",
			"crit_damage", "mana_regen", "hp_regen", "sneak", "gold_find"]))
	for icon: String in icons:
		assert_not_null(StatIcons.texture(icon), "the %s icon exists" % icon)


func test_a_weapon_says_what_it_scales_with() -> void:
	await make_stage()
	var run := fixture.run
	# Milestone 22 step 4 (UI_DESIGN 34.7): a weapon whose strike follows its grades says "Scaling: STR B" instead.
	var sword := _texts(ItemTooltips.build(DB.item(&"item.sword"), run, 1, ItemTooltips.CONTEXT_EQUIPPED))
	assert_true(sword.has("Scaling: STR B"), str(sword))
	assert_false(sword.has("Strength weapon"))
	# Milestone 22 step 5 (DECISIONS LV22): launchers are weapons: a bow says "Scaling: DEX A" under its Attack.
	var bow := _texts(ItemTooltips.build(DB.item(&"item.shortbow"), run, 1, ItemTooltips.CONTEXT_EQUIPPED))
	assert_true(bow.has("Scaling: DEX A") and not bow.has("Dexterity weapon"), str(bow))
	assert_false(_texts(ItemTooltips.build(DB.item(&"item.firestaff"), run, 1, ItemTooltips.CONTEXT_EQUIPPED))
			.has("Strength weapon"), "a staff without a strike names none")
	assert_eq(ItemTooltips.weapon_line(DB.item(&"item.armor").equippable()), "", "armour is no weapon")


# DECISIONS UL3 (the user's item 3, 2026-11-14: "fire resistance needs to be written in red"): a resistance line takes
# its element's text colour and icon, a resistance to every element the ward's; the inline icon widens the tooltip.
func test_a_fire_resistance_is_written_in_red_with_its_flame() -> void:
	await make_stage()
	var fire := ResistPassive.new()
	fire.element = DB.get_def(&"element.fire") as ElementDef
	fire.amount = 0.2
	var all := ResistPassive.new()
	all.amount = 0.1
	var facet := EquippableFacet.new()
	facet.category = Enums.SlotCategory.CHEST
	facet.granted_passives.append(fire)
	facet.granted_passives.append(all)
	var facets: Array[ItemFacet] = [facet]
	var robe := ItemsFixture.make_item("robe_of_fire_tests", facets)
	var tip := ItemTooltips.build(robe, fixture.run, 1, ItemTooltips.CONTEXT_EQUIPPED)
	assert_eq(_color_of(tip, "Resist Fire 20%"), UiPalette.element_text(&"element.fire"))
	assert_true(UiPalette.element_text(&"element.fire").r > 0.9 and UiPalette.element_text(&"element.fire").g < 0.4,
			"a red")
	var icons := {}
	for row: Dictionary in _rows(tip):
		icons[str(row.get("text", ""))] = str(row.get("icon", ""))
	assert_eq(icons.get("Resist Fire 20%"), StatIcons.of_element(&"element.fire"))
	assert_eq(icons.get("Resist every element 10%"), StatIcons.RESIST_ALL)
	assert_eq(_color_of(tip, "Resist every element 10%"), UiPalette.RESIST_ALL)
