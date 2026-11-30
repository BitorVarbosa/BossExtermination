extends WindowsTestCase
## Tooltips of the map and of the sheet (M14; UI_DESIGN 5.6.3, 5.6.4, 5.6.5, 5.6.7, 4.13): enemies (awareness,
## distance, HP, threat, attacks predicted against the hero, resistances, condition chips, the click hint), features,
## piles, chests, corpses and pillars, every behaviour sentence, condition tooltips and lines, and the stat tooltips
## with their formulas and the planned allocation.


func _texts(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for part: Dictionary in tip.sections:
		for line: Dictionary in part["rows"]:
			match line["kind"]:
				TooltipContent.ROW_PARTS:
					out.append(TooltipContent.parts_text(line["parts"]))
				TooltipContent.ROW_BAR:
					out.append("[bar] " + str(line["text"]))
				TooltipContent.ROW_CHIPS:
					var chips := PackedStringArray()
					for chip: Dictionary in line["chips"]:
						chips.append(str(chip["text"]))
					out.append("[chips] " + ", ".join(chips))
				_:
					out.append(str(line.get("text", "")))
	return out


func test_an_enemy_tooltip_follows_5_6_4() -> void:
	await make_stage()
	var run := fixture.run
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	run.update_fov()
	var tip := EntityTooltips.build(goblin, run)
	assert_eq(tip.title, "Goblin")
	# UI_DESIGN 34.2 (milestone 22 step 1): the level badge on the title row takes the tier's place.
	assert_eq(tip.subtitle, "UNAWARE · 3 CELLS", "the badge replaces the tier (UI_DESIGN 34.2)")
	assert_eq(tip.title_level, goblin.level)
	assert_eq(tip.placement, TooltipContent.Placement.WORLD)
	var texts := _texts(tip)
	var health := MonsterLevels.health_at(goblin.template, goblin.level, DB.config)
	assert_eq(texts[0], "[bar] %d/%d" % [health, health], "its level's health (DECISIONS LV2)")
	assert_eq(texts[1], "Hasn't noticed you.")
	assert_true(texts[2].begins_with("Claw: melee · ") and texts[2].ends_with(" Slashing"), texts[2])
	assert_eq(texts[3], "Resists nothing.")
	assert_eq(tip.footer, "CLICK: TRAVEL AND ATTACK\nRIGHT-CLICK: MORE · V: DETAILS")
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 2, hero().id)
	fixture.teleport_player(Vector2i(7, 4))
	goblin.brain.noticed = true
	tip = EntityTooltips.build(goblin, run)
	assert_eq(tip.subtitle, "HUNTING YOU · 1 CELL")
	assert_true(_texts(tip)[1].begins_with("Can hit you for ") and _texts(tip)[1].ends_with(" next turn (Claw)."),
			_texts(tip)[1])
	assert_true(_texts(tip).has("[chips] BURN 2"), str(_texts(tip)))
	assert_eq(tip.footer, "CLICK: ATTACK (1 TURN)\nRIGHT-CLICK: MORE · V: DETAILS")
	assert_eq(EntityTooltips.awareness_text(goblin, run), "Hunting you")


func test_resistances_are_listed_in_element_colours() -> void:
	await make_stage()
	var run := fixture.run
	var found := 0
	var ids: Array[StringName] = [&"enemy.wraith", &"enemy.icedragon", &"enemy.firedrake", &"enemy.ooze",
		&"enemy.adder", &"enemy.lich", &"enemy.cacodemon"]
	for i in ids.size():
		var foe := fixture.spawn(ids[i], Vector2i(1 + i, 1))
		var parts := EntityTooltips.resist_parts(foe)
		if parts.is_empty():
			continue
		found += 1
		var tip := TooltipContent.new()
		EntityTooltips.resist_row(tip, foe)
		var line: Dictionary = tip.sections[0]["rows"][0]
		assert_eq(line["kind"], TooltipContent.ROW_PARTS, "%s: one line of coloured parts" % ids[i])
		assert_eq(str((line["parts"] as Array)[0]["text"]), "Resists: ")
		var element: ElementDef = StatTooltips.resist_entries(foe)[0]["element"]
		assert_eq((line["parts"] as Array)[1]["color"], element.number_color, "%s: in the element's colour" % ids[i])
	assert_true(found > 0, "a shipped enemy resists something")
	assert_true(run.player != null)


func test_features_piles_and_props_say_what_they_do() -> void:
	await make_stage()
	var run := fixture.run
	var stairs := fixture.spawn(&"prop.stairs", Vector2i(2, 2))
	var chest := fixture.spawn(&"prop.chest", Vector2i(3, 2))
	var stash := fixture.spawn(&"prop.stash", Vector2i(4, 2))
	var pillar := fixture.spawn(&"prop.pillar", Vector2i(2, 6))
	var exit := fixture.spawn(&"prop.exit", Vector2i(3, 6))
	var pile := fixture.spawn(&"prop.pile", Vector2i(6, 6),
			{"pile": [ItemStack.new(DB.config.gold_item, 4), ItemStack.new(DB.item(&"it.longsword"), 1)]})
	run.update_fov()
	assert_eq(EntityTooltips.build(stairs, run).title, "Stairs down")
	assert_eq(_texts(EntityTooltips.build(stairs, run)),
			PackedStringArray(["Down to floor 2. You can't come back up. Items left on this floor are lost."]))
	assert_eq(_texts(EntityTooltips.build(chest, run)),
			PackedStringArray(["Opening it takes 1 turn and grants %d XP." % run.experience.gain_for(
					chest.template.interact_xp)]))
	assert_eq(_texts(EntityTooltips.build(stash, run)),
			PackedStringArray(["Shared by all your characters (0/50). Bump it to open (1 turn)."]))
	assert_eq(_texts(EntityTooltips.build(pillar, run)), PackedStringArray(["Blocks movement and sight."]))
	assert_eq(EntityTooltips.build(exit, run).title, "Exit door")
	assert_eq(_texts(EntityTooltips.build(exit, run)),
			PackedStringArray(["Leave the dungeon here. First visit: your progress is saved.", EntityTooltips.EXIT_LINE]),
			"and, since milestone 22 step 2, that it ends the run on any floor (UI_DESIGN 34.5)")
	# DECISIONS UL17 (the user's second list, 2026-11-14): a pile with an item reads as its best item's full tooltip,
	# then ALSO HERE with the rest, and the pile's click footer.
	var pile_tip := EntityTooltips.build(pile, run)
	assert_eq(pile_tip.title, "Long Sword", "the item's own tooltip")
	assert_eq(pile_tip.title_color, DB.config.rarity.color_for(Enums.Rarity.UNCOMMON))
	assert_eq(pile_tip.placement, TooltipContent.Placement.WORLD)
	var also: Dictionary = pile_tip.sections[pile_tip.sections.size() - 1]
	assert_eq(str(also["header"]), "ALSO HERE")
	assert_eq(str((also["rows"] as Array)[0]["text"]), "Gold ×4")
	assert_true(pile_tip.footer.begins_with("CLICK: GO THERE AND PICK UP"), pile_tip.footer)
	assert_eq(EntityTooltips.feature_text(pile, run),
			"2 items: Gold ×4, Long Sword. Step on it to pick everything up (part of the move).")
	assert_eq(EntityTooltips.feature_text(stairs, run), "Down to floor 2. Going down ends your turn at once: "
			+ "enemies here do not act. Health and mana do not refill. Items left on this floor are lost.")
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 6))
	assert_eq(EntityTooltips.feature_text(pillar, run), "Blocks movement and sight.")
	goblin.life = Enums.LifeState.CORPSE
	assert_eq(EntityTooltips.build(goblin, run).title, "Corpse of a Goblin")
	assert_true(goblin.blocks_movement, "the raw flag stays set on a corpse")
	assert_eq(EntityTooltips.feature_text(goblin, run), "", "a corpse never blocks (Entity.blocks_cell)")
	assert_eq(EntityTooltips.for_cell(Vector2i(1, 1), run), null, "an empty cell has no tooltip")
	assert_eq(EntityTooltips.for_cell(Vector2i(6, 6), run).title, "Long Sword")


func test_the_stash_chest_says_its_use_is_free_during_its_session() -> void:
	# Wave 5 (round 3; play.md round-2 request): during a stash session (G24) using the stash chest shows its tab for
	# free (WorldInput.show_open_stash, the HUD chip's "Show the stash"), so its tooltip and its Inspect line no longer
	# say "Bump it to open (1 turn)." then (5.6 accuracy); outside a session they still do (5.6.7).
	await make_stage()
	var run := fixture.run
	var stash := fixture.spawn(&"prop.stash", Vector2i(6, 4))
	run.update_fov()
	assert_eq(_texts(EntityTooltips.build(stash, run)),
			PackedStringArray(["Shared by all your characters (0/50). Bump it to open (1 turn)."]))
	assert_eq(EntityTooltips.feature_text(stash, run), "Shared stash 0/50. Bump it to open (1 turn).")
	run.open_stash()
	assert_eq(_texts(EntityTooltips.build(stash, run)),
			PackedStringArray(["Shared by all your characters (0/50). Use it to show the stash (free)."]))
	assert_eq(EntityTooltips.feature_text(stash, run), "Shared stash 0/50. Use it to show the stash (free).")
	assert_eq(EntityTooltips.for_cell(stash.cell, run).sections[0]["rows"][0]["text"],
			"Shared by all your characters (0/50). Use it to show the stash (free).", "the hover and Look path")
	run.close_stash()
	assert_eq(EntityTooltips.feature_text(stash, run), "Shared stash 0/50. Bump it to open (1 turn).",
			"the session ended: a bump again")


func test_every_enemy_behaviour_has_its_sentence() -> void:
	var seen := {}
	for value: Variant in DB.all(&"EntityTemplate"):
		var template := value as EntityTemplate
		if template.behavior == null:
			continue
		var e := Entity.new()
		e.template = template
		var text := EntityTooltips.behaviour_text(e)
		assert_false(text.is_empty(), "%s has a behaviour sentence" % template.id)
		seen[text.get_slice(":", 0)] = true
	for behaviour_name: String in ["Chaser", "Skirmisher", "Wanderer", "Sentry", "Ranged caster", "Summoner", "Healer",
			"Teleporter", "Berserker"]:
		assert_true(seen.has(behaviour_name), "%s is described" % behaviour_name)


func test_condition_tooltips_lines_and_chips() -> void:
	await make_stage()
	var run := fixture.run
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 2, hero().id, Enums.Scaling.INTELLECT)
	var burn := goblin.conditions.instances()[0]
	var tip := ConditionTooltips.build(burn, goblin, run)
	assert_eq(tip.title, "Burn")
	assert_eq(tip.title_color, burn.def.color, "the condition's colour")
	assert_eq(tip.subtitle, "2 STACKS · LOSES 1 PER TURN")
	# DECISIONS AT6: the hero's spell Burn scales with its Intellect (the Human's 9: +45% at milestone 22 step 5's 5 % a
	# point, LV22): 2 × 2 × 1.45 = 5.8 next turn and 6 × 1.45 = 8.7 in all, and the rule names the bonus.
	assert_eq(_texts(tip), PackedStringArray(["Takes 2 Fire per stack at the start of each turn (+45% from your "
			+ "Intellect): 6 its next turn, 9 in all.", "From: you."]))
	assert_eq(ConditionTooltips.effect_line(burn, goblin, run), "Burn 2: 6 Fire at the start of its next turn.")
	assert_eq(ConditionTooltips.chip_text(burn), "BURN 2")
	hero().conditions.apply(DB.get_def(&"cond.shield") as ConditionDef, 5, hero().id)
	var guarded := hero().conditions.instances()[0]
	assert_eq(ConditionTooltips.effect_line(guarded, hero(), run), "Guarded 5: each hit you take -5; 5 turns left.")
	assert_eq(_texts(ConditionTooltips.build(guarded, hero(), run))[0],
			"Each hit taken is reduced by 1 per stack: -5 now.")
	assert_eq(_texts(ConditionTooltips.build(guarded, hero(), run))[1], "From: yourself.")
	hero().conditions.apply(DB.get_def(&"cond.weakened") as ConditionDef, 2, goblin.id)
	var weak := hero().conditions.find(DB.get_def(&"cond.weakened") as ConditionDef)
	assert_eq(_texts(ConditionTooltips.build(weak, hero(), run))[0], "-1 Attack per stack: basic attacks hit 2 weaker now.")
	assert_eq(_texts(ConditionTooltips.build(weak, hero(), run))[1], "From: the Goblin.")
	var enraged_def := DB.get_def(&"cond.enraged") as ConditionDef
	goblin.conditions.apply(enraged_def, 1, goblin.id)
	var enraged := goblin.conditions.find(enraged_def)
	var enraged_tip := ConditionTooltips.build(enraged, goblin, run)
	assert_eq(enraged_tip.subtitle, "PERMANENT")
	assert_eq(_texts(enraged_tip), PackedStringArray(["+4 Attack: basic attacks hit 4 harder.", "Permanent.",
			"From: itself."]))
	assert_eq(ConditionTooltips.chip_text(enraged), "ENRAGED")


func test_damage_over_time_numbers_are_the_ticks_the_core_deals() -> void:
	# Wave 5 (UI_DESIGN 5.6.3 "the exact effect now"; G7 as the core implements it: TickDamageConditionEffect scales a
	# tick by its applier's attribute bonus): the tooltip said "4 its next turn, 6 in all" for the hero's Burn while its
	# ticks dealt more. Its numbers are now the core's ticks; an enemy's Burn keeps the plain 4 and 6.
	await make_stage()
	var run := fixture.run
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	var burn_def := DB.get_def(&"cond.burn") as ConditionDef
	var tick := burn_def.effects[0] as TickDamageConditionEffect
	goblin.conditions.apply(burn_def, 2, hero().id, Enums.Scaling.INTELLECT)
	var burn := goblin.conditions.find(burn_def)
	var next := ConditionTooltips.next_tick(tick, burn, goblin, run)
	var total := ConditionTooltips.total_ticks(tick, burn, goblin, run)
	# Milestone 22 step 5 (DECISIONS LV22): 5 % a point of Intellect (9: +45 %).
	assert_near(next, 5.8, 0.001, "2 stacks × 2 Fire × (1 + 45% Intellect)")
	assert_near(total, 8.7, 0.001, "(2 + 1) stacks × 2 Fire × 1.45")
	var hp := goblin.stats.hp.current
	goblin.conditions.tick()
	var first := hp - goblin.stats.hp.current
	assert_near(first, next, 0.001, "the next-turn number is the tick the core deals (the Goblin resists nothing)")
	assert_eq(ConditionTooltips.effect_line(burn, goblin, run), "Burn 1: 3 Fire at the start of its next turn.")
	assert_eq(ConditionTooltips.effect_texts(burn, goblin, run), PackedStringArray([
			"Takes 2 Fire per stack at the start of each turn (+45% from your Intellect): 3 its next turn."]),
			"one stack left: no total")
	hp = goblin.stats.hp.current
	goblin.conditions.tick()
	assert_near(first + hp - goblin.stats.hp.current, total, 0.001, "the in-all number is every tick it had left")
	assert_null(goblin.conditions.find(burn_def), "the Burn burned out")
	# Without the run the applier is unknown: the plain per-stack numbers (the two-argument call still works).
	goblin.conditions.apply(burn_def, 2, hero().id)
	assert_eq(ConditionTooltips.effect_texts(goblin.conditions.find(burn_def), goblin), PackedStringArray([
			"Takes 2 Fire per stack at the start of each turn: 4 its next turn, 6 in all."]))
	# An enemy's Burn on the hero: enemies have no attributes, so no bonus.
	hero().conditions.apply(burn_def, 2, goblin.id)
	var on_hero := hero().conditions.find(burn_def)
	assert_eq(ConditionTooltips.effect_texts(on_hero, hero(), run), PackedStringArray([
			"Takes 2 Fire per stack at the start of each turn: 4 next turn, 6 in all."]))
	assert_eq(ConditionTooltips.effect_line(on_hero, hero(), run), "Burn 2: 4 Fire at the start of your next turn.")
	assert_eq(_texts(ConditionTooltips.build(on_hero, hero(), run))[1], "From: the Goblin.")


func test_stat_tooltips_explain_every_value() -> void:
	await make_stage()
	var run := fixture.run
	var strength := StatTooltips.build(StatTooltips.STAT_STRENGTH, run)
	assert_eq(strength.title, "Strength 7.2")
	assert_eq(strength.subtitle, "Attribute")
	assert_eq(_texts(strength), PackedStringArray(["5 base +1 Human + 0 allocated = 6", "+20% from Ironweave Vest",
			"Each point: +4% damage with swords, axes, maces, spears and other Strength weapons, and +1 Max Health.",
			"Now: +28.8% · +7.2 HP."]))
	var planned := StatTooltips.build(StatTooltips.STAT_STRENGTH, run, {&"strength": 1})
	assert_true(_texts(planned).has("Planned: 7.2 » 8.4"), str(_texts(planned)))
	assert_true(_texts(planned).has("Planned: +33.6% · +8.4 HP."), str(_texts(planned)))
	assert_eq(_texts(StatTooltips.build(StatTooltips.STAT_INTELLECT, run))[1], "+3 from Fire Staff")
	assert_eq(_texts(StatTooltips.build(StatTooltips.DERIVED_BASIC_HIT, run, {&"strength": 1})),
			PackedStringArray(["(6 Sword Strike + 7 Attack) × (1 + 28.8% Strength) = 16.7",
			"Planned: (6 Sword Strike + 7 Attack) × (1 + 33.6% Strength) = 17.4",
			"Sword Strike on a target that resists nothing, before a crit."]))
	assert_eq(_texts(StatTooltips.build(StatTooltips.DERIVED_CRIT, run))[0], "5% Sword Strike + 6.6% Dexterity = 11.6%")
	assert_eq(_texts(StatTooltips.build(StatTooltips.DERIVED_MAX_HEALTH, run))[0],
			"30 base +18 from Vitality +7.2 from Strength = 55.2", "DECISIONS AT4: the derivations name their attribute")
	assert_eq(_texts(StatTooltips.build(StatTooltips.DERIVED_ATTACK, run))[0], "4 base +3 from Sword = 7")
	assert_eq(_texts(StatTooltips.build(StatTooltips.DERIVED_ATTACK, run))[1], "Added to basic attacks only.")
	for stat_key: StringName in [StatTooltips.STAT_DEXTERITY, StatTooltips.STAT_WILLPOWER, StatTooltips.STAT_VITALITY,
			StatTooltips.DERIVED_MAX_MANA, StatTooltips.DERIVED_MANA_REGEN, StatTooltips.DERIVED_RESISTS,
			StatTooltips.DERIVED_GUARD, StatTooltips.DERIVED_ARMOUR, StatTooltips.DERIVED_EVASION,
			StatTooltips.DERIVED_SPELL_POWER, StatTooltips.DERIVED_CRIT_DAMAGE, StatTooltips.DERIVED_SNEAK,
			StatTooltips.DERIVED_GOLD_FIND, StatTooltips.DERIVED_HP_REGEN]:
		var tip := StatTooltips.build(stat_key, run)
		assert_false(tip.title.is_empty(), "%s has a title" % stat_key)
		assert_false(_texts(tip).is_empty(), "%s explains itself" % stat_key)
	assert_near(StatTooltips.basic_hit(run), 16.744, 0.0001, "the core's outgoing damage")
	assert_near(StatTooltips.basic_hit(run, {&"strength": 1}), 17.368, 0.001)
	assert_near(StatTooltips.crit_chance(run, {&"dexterity": 2}), 0.05 + 0.088, 0.0001)


func test_armour_and_evasion_show_in_inspect_and_the_dodge_on_the_target_card() -> void:
	# UI_DESIGN 29.3 (DECISIONS AT8, AT9): "Armour 3 · Evasion 10%" under an enemy's health in Inspect when it has
	# either; the targeting preview's card says "Goblin dodges 10%" for a one-cell hostile skill only.
	await make_stage()
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	assert_eq(EntityTooltips.defence_text(goblin), "", "nothing to say without either")
	goblin.stats.stat(DB.config.stat_armour).add_modifier(StatModifier.new(3.0))
	goblin.stats.stat(DB.config.stat_evasion).add_modifier(StatModifier.new(0.1))
	assert_eq(EntityTooltips.defence_text(goblin), "Armour 3 · Evasion 10%")
	manager.open_inspect(goblin.id, false)
	var lines := manager.inspect().shown_lines()
	assert_true(Array(lines).has("Armour 3 · Evasion 10%"), str(lines))
	assert_eq(TargetCard.dodge_text(goblin, hero().skills.basic_attack()), "Goblin dodges 10%")
	assert_eq(TargetCard.dodge_text(goblin, DB.skill(&"skill.fireball")), "", "an area is never dodged (AT9)")
	assert_eq(TargetCard.dodge_text(hero(), hero().skills.basic_attack()), "", "no Evasion, nothing to say")
