extends TestCase
## Levels and ranks on screen, milestone 22 step 1 (UI_DESIGN 34.1, 34.2; DECISIONS LV6; ARCHITECTURE §41.6): the
## LevelBadge (its variations by tone, "Lv ??" and its skull), the enemy tooltip (the badge on the title row, the rank
## first in the subtitle, "Far beyond you."), the In-view rows (the badge after the name, the name clipped first, the
## BOSS chip), the target card (its badge and "Level gap -20%"), Inspect (the level row and the gap's line), the
## champion door's numbers and the bestiary's range, rank and numbers. The real dungeon scene (PlayStage).

const HERO := Vector2i(3, 3)

var _stage: PlayStage


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A solo stage on an open 12×8 arena, its hero at level [param hero_level].
func _make(hero_level: int) -> void:
	_stage = PlayStage.make(tree)
	_stage.open_arena(12, 8, HERO)
	_stage.hero().level = hero_level


func _row_of(id: int) -> InViewRow:
	for row: InViewRow in _stage.ctx.hud.sidebar().in_view().rows():
		if row.visible and row.entity_id == id:
			return row
	return null


static func _row_texts(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section.get("rows", []):
			out.append(str(row.get("text", "")))
	return out


# --- the badge -----------------------------------------------------------------------------------------------------


func test_the_badge_takes_its_tone_s_variation_and_the_skull_for_lv_unknown() -> void:
	var holder := Control.new()
	tree.root.add_child(holder)
	var even := LevelBadge.make(4, Enums.GapTone.EVEN)
	var hard := LevelBadge.make(25, Enums.GapTone.HARD)
	var unknown := LevelBadge.make(40, Enums.GapTone.UNKNOWN)
	var none := LevelBadge.make(0, Enums.GapTone.EVEN)
	for badge: LevelBadge in [even, hard, unknown, none]:
		holder.add_child(badge)
	await wait_frames(1)
	assert_eq(even.text(), "Lv 4")
	assert_eq(even.label().theme_type_variation, &"LevelBadge")
	assert_false(even.has_skull())
	assert_eq(hard.label().theme_type_variation, &"LevelBadgeHard")
	assert_eq(unknown.text(), "Lv ??", "more than 10 above")
	assert_eq(unknown.label().theme_type_variation, &"LevelBadgeUnknown")
	assert_true(unknown.has_skull(), "the skull glyph")
	assert_false(none.visible, "no level: no badge")
	for tone: int in LevelBadge.VARIATIONS:
		var variation := LevelBadge.variation_of(tone)
		assert_true(holder.has_theme_stylebox(&"normal", variation), "%s is in the Theme" % variation)
		assert_true(holder.has_theme_color(&"font_color", LevelBadge.label_variation_of(tone)),
				"%s is in the Theme" % LevelBadge.label_variation_of(tone))
	assert_eq(holder.get_theme_color(&"font_color", &"LevelBadgeEasy"), UiPalette.GAP_EASY, "the token's colour")
	assert_eq(holder.get_theme_color(&"font_color", &"LevelBadgeTrivial"), UiPalette.GAP_TRIVIAL)
	assert_eq(UiPalette.color(&"gap_even"), UiPalette.GAP_EVEN, "a named token")
	holder.queue_free()


# --- the tooltip ---------------------------------------------------------------------------------------------------


func test_the_enemy_tooltip_carries_the_badge_and_the_rank() -> void:
	_make(10)
	var gnoll := _stage.spawn(&"enemy.gnoll", Vector2i(5, 3), {"level": 8})
	var tip := EntityTooltips.build(gnoll, _stage.run)
	assert_eq(tip.title, "Gnoll")
	assert_eq(tip.title_level, 8)
	assert_eq(tip.title_level_tone, Enums.GapTone.EVEN, "within 3")
	assert_false(tip.subtitle.contains("TIER"), "the badge replaces the tier: %s" % tip.subtitle)
	var troll := _stage.spawn(&"enemy.troll", Vector2i(6, 3), {"level": 15})
	tip = EntityTooltips.build(troll, _stage.run)
	assert_eq(tip.title_level_tone, Enums.GapTone.HARD, "5 above")
	assert_true(tip.subtitle.begins_with("STRONG · "), "the rank first: %s" % tip.subtitle)
	assert_false(_row_texts(tip).has(EntityTooltips.FAR_BEYOND_LINE))
	var hydra := _stage.spawn(&"enemy.five_headed_hydra", Vector2i(7, 3), {"level": 40})
	tip = EntityTooltips.build(hydra, _stage.run)
	assert_eq(tip.title_level_tone, Enums.GapTone.UNKNOWN)
	assert_true(tip.subtitle.begins_with("ELITE · "), tip.subtitle)
	assert_true(_row_texts(tip).has(EntityTooltips.FAR_BEYOND_LINE), "Far beyond you. under the HP row")
	var easy := _stage.spawn(&"enemy.goblin", Vector2i(8, 3), {"level": 4})
	assert_eq(EntityTooltips.build(easy, _stage.run).title_level_tone, Enums.GapTone.EASY, "6 below")
	var trivial := _stage.spawn(&"enemy.goblin", Vector2i(9, 3), {"level": 1})
	assert_eq(EntityTooltips.build(trivial, _stage.run).title_level_tone, Enums.GapTone.EASY, "9 below: easy")
	_stage.hero().level = 11
	assert_eq(EntityTooltips.build(trivial, _stage.run).title_level_tone, Enums.GapTone.TRIVIAL, "10 below: grey")
	assert_eq(EntityTooltips.rank_text(gnoll), "", "a standard kind shows no rank")


func test_the_tooltip_view_draws_the_badge_on_the_title_row() -> void:
	var view := TooltipView.new()
	tree.root.add_child(view)
	var tip := TooltipContent.new().titled("Five-Headed Hydra", TooltipContent.DEFAULT_COLOR, "ELITE · HUNTING YOU")
	tip.with_level_badge(40, Enums.GapTone.UNKNOWN)
	tip.section().row("A very long row of text to make the panel wide enough for the header to settle.")
	view.show_content(tip)
	await wait_frames(2)
	var badges := view.find_children("*", "LevelBadge", true, false)
	assert_eq(badges.size(), 1, "one badge")
	var badge := badges[0] as LevelBadge
	assert_eq(badge.text(), "Lv ??")
	assert_true(badge.has_skull())
	var title: Label = null
	for node: Node in view.find_children("*", "Label", true, false):
		if (node as Label).text == "Five-Headed Hydra":
			title = node as Label
	assert_not_null(title)
	var badge_rect := badge.get_global_rect()
	var title_rect := title.get_global_rect()
	assert_true(badge_rect.position.x >= title_rect.end.x - 0.5, "the badge right of the title")
	assert_true(badge_rect.position.y <= title_rect.end.y, "on the title row")
	assert_true(badge_rect.end.x <= view.get_global_rect().end.x, "inside the panel")
	view.queue_free()


# --- the In-view rows ----------------------------------------------------------------------------------------------


func test_in_view_rows_show_the_badge_and_a_boss_s_chip() -> void:
	_make(10)
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 3), {"level": 12})
	var boss := _stage.spawn(&"enemy.ogre2", Vector2i(6, 4), {"level": 18, "rank": Enums.Rank.BOSS})
	_stage.ctx.hud.sidebar().in_view().refresh()
	await wait_frames(2)
	var row := _row_of(goblin.id)
	assert_not_null(row, "the Goblin is in view")
	assert_eq(row.texts()["level"], "Lv 12")
	assert_eq(row.level_badge().label().theme_type_variation, &"LevelBadge")
	assert_false(row.texts()["boss"])
	var boss_row := _row_of(boss.id)
	assert_eq(boss_row.texts()["level"], "Lv 18")
	assert_eq(boss_row.level_badge().label().theme_type_variation, &"LevelBadgeDeadly", "8 above")
	assert_true(boss_row.texts()["boss"], "the BOSS chip")
	# The badge sits after the name and inside the name's column, left of the threat chip.
	var badge := row.level_badge()
	assert_true(badge.position.x > InViewRow.NAME_X, "after the name")
	assert_true(badge.position.x + badge.size.x <= InViewRow.CHIP_X, "before the chip's column")


func test_a_long_name_is_clipped_before_the_badge() -> void:
	var row := InViewRow.new()
	tree.root.add_child(row)
	row.size = Vector2(224, 16)
	row.set_entity(7)
	row.set_data("Deep Dwarf Death Knight Of The Long Name", &"DangerLabel", {}, 3, Vector2(10, 10))
	row.set_level(44, Enums.GapTone.UNKNOWN, true)
	await wait_frames(1)
	var badge := row.level_badge()
	assert_eq(badge.text(), "Lv ??")
	assert_true(badge.position.x + badge.size.x <= InViewRow.NAME_X + InViewRow.NAME_WIDTH + 0.5,
			"the badge stays in the name's column")
	assert_true(row.has_boss_chip())
	row.set_more(3, 9)
	assert_eq(row.texts()["level"], "", "the +N more line has no badge")
	row.queue_free()


# --- the target card and Inspect -----------------------------------------------------------------------------------


func test_the_target_card_shows_the_badge_and_the_gap_line() -> void:
	_make(5)
	var troll := _stage.spawn(&"enemy.troll", Vector2i(6, 3), {"level": 10})
	await wait_frames(1)
	_stage.ctx.targeting.begin_skill(DB.skill(&"skill.fireball"), null, troll.id)
	await wait_frames(2)
	var card := _stage.ctx.hud.target_card()
	assert_eq(card.texts()["level"], "Lv 10")
	assert_eq(card.texts()["gap"], "Level gap -20%", "5 above: 2 levels beyond 3 (step 7: 10 % a level)")
	_stage.ctx.targeting.cancel()
	await wait_frames(1)
	var near := _stage.spawn(&"enemy.goblin", Vector2i(5, 4), {"level": 7})
	_stage.ctx.targeting.begin_skill(DB.skill(&"skill.fireball"), null, near.id)
	await wait_frames(2)
	assert_eq(card.texts()["gap"], "", "within 3: no line")
	_stage.ctx.targeting.cancel()
	await wait_frames(1)


func test_inspect_shows_the_level_row_and_the_gap_s_effect() -> void:
	_make(5)
	var troll := _stage.spawn(&"enemy.troll", Vector2i(6, 3), {"level": 10})
	_stage.ctx.windows.open_inspect(troll.id, false)
	await wait_frames(2)
	var lines := _stage.ctx.windows.inspect().shown_lines()
	assert_true(lines.has("Lv 10"), str(lines))
	assert_true(lines.has("Strong"), "the rank beside it")
	assert_false(lines.has(EntityTooltips.TIER_TEXT % troll.kind.tier), "no tier with a level")
	assert_true(lines.has("Its level: -20% to your hits, +20% to its own."), str(lines))
	assert_eq(InspectWindow.level_effect_text(troll, _stage.run), "Its level: -20% to your hits, +20% to its own.")
	_stage.hero().level = 13
	assert_eq(InspectWindow.level_effect_text(troll, _stage.run), "", "within 3: nothing")
	var reward := lines[lines.find("Reward") + 1]
	assert_true(reward.contains("%d XP" % Levels.kill_xp(10, Enums.Rank.STRONG, 5, DB.config.levels)), reward)


# --- the champion door and the bestiary ----------------------------------------------------------------------------


func test_the_door_s_numbers_give_the_threat_way_to_the_level() -> void:
	var leveled := {"level": 17, "rank": Enums.Rank.STRONG, "powers": [{}, {}], "hp": 296, "hit": 22, "threat": 7}
	assert_eq(ChampionDoorWindow.numbers_text(leveled), "STRONG · 2 POWERS · HP 296 · HITS FOR 22")
	leveled["rank"] = Enums.Rank.STANDARD
	leveled["powers"] = [{}]
	assert_eq(ChampionDoorWindow.numbers_text(leveled), "1 POWER · HP 296 · HITS FOR 22")
	assert_eq(ChampionDoorWindow.numbers_text({"hp": 72, "hit": 11, "threat": 7}), "HP 72 · HITS FOR 11 · THREAT 7",
			"without levels: as before")


func test_the_bestiary_reads_the_range_rank_and_numbers_at_its_ends() -> void:
	var hydra := DB.get_def(&"enemy.five_headed_hydra") as EntityTemplate
	var rules := DB.config.levels
	assert_eq(LibraryText.beast_levels(hydra), "Lv 40–44")
	assert_eq(LibraryText.beast_rank(hydra), "Elite")
	assert_eq(LibraryText.beast_rank(DB.get_def(&"enemy.goblin") as EntityTemplate), "", "standard: no rank")
	assert_eq(LibraryText.beast_tone(hydra, 42, rules), Enums.GapTone.EVEN, "42 is its middle")
	assert_eq(LibraryText.beast_tone(hydra, 30, rules), Enums.GapTone.UNKNOWN)
	assert_eq(LibraryText.beast_tone(hydra, 0, rules), Enums.GapTone.EVEN, "no hero")
	var low := MonsterLevels.health_at(hydra, 40, DB.config)
	var high := MonsterLevels.health_at(hydra, 44, DB.config)
	assert_eq(LibraryText.beast_health_text(hydra), "Max Health %d–%d" % [low, high])
	assert_eq(low, Levels.health_for(40, Enums.Rank.ELITE, MonsterLevels.health_shape(hydra, rules), rules, DB.config))
	var reward := LibraryText.beast_reward(hydra)
	assert_true(reward.begins_with("%d–%d XP" % [Levels.kill_xp(40, Enums.Rank.ELITE, 0, rules),
			Levels.kill_xp(44, Enums.Rank.ELITE, 0, rules)]), reward)
	var attacks := LibraryText.beast_attacks(hydra)
	assert_false(attacks.is_empty())
	assert_true(attacks[0].contains("–"), "a damage range: %s" % attacks[0])
