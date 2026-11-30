extends TestCase
## Stealth on screen (roadmap milestone 10, slice 3; DECISIONS ST9, ST12; UI_DESIGN 22; ARCHITECTURE §29.5): Shift+S
## and the Wait slot's menu row, the SNEAK chip and its tooltip, the faded party, the suspicious state in the In-view
## list, the tooltips and the Inspect window's sight line, the target card's "SNEAK ×2", the popups' colours, the
## tokens and variations, the Controls catalog. Every test drives the real dungeon scene (PlayStage).

var _stage: PlayStage


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# The log lines the HUD keeps, in order.
func _log_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in _stage.ctx.messages.entries():
		out.append(str(entry.get("text", "")))
	return out


func _row_of(id: int) -> InViewRow:
	for row: InViewRow in _stage.ctx.hud.sidebar().in_view().rows():
		if row.visible and row.entity_id == id:
			return row
	return null


# --- the toggle ----------------------------------------------------------------------------------------------------


func test_shift_s_starts_and_stops_sneaking_with_the_chip_and_the_faded_hero() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	var round_before := _stage.round_index()
	_stage.tap(KEY_S, true)
	await wait_frames(2)
	assert_true(_stage.run.is_sneaking(), "Shift+S starts sneaking (22.7)")
	assert_eq(_stage.round_index(), round_before, "free: no round passes")
	var chip := _stage.ctx.hud.sneak_chip()
	assert_not_null(chip, "the SNEAK chip shows")
	if chip != null:
		assert_eq(chip.theme_type_variation, &"SneakChip")
		assert_eq(_stage.ctx.hud.sidebar().conditions().chip_texts()[0], ConditionsRow.SNEAK_TEXT, "first in the row")
	var view := _stage.ctx.world.view_of(_stage.hero().id)
	assert_near(view.sneak_share(), EntityView.SNEAK_SHARE, 0.001, "the hero drawn through the sneak pattern (22.2, JU13)")
	assert_true(" ".join(_log_texts()).contains(Stealth.LINE_ON))
	_stage.tap(KEY_S, true)
	await wait_frames(2)
	assert_false(_stage.run.is_sneaking())
	assert_null(_stage.ctx.hud.sneak_chip(), "the chip goes")
	assert_near(view.sneak_share(), 1.0, 0.001)
	assert_true(" ".join(_log_texts()).contains(Stealth.LINE_OFF))


func test_the_sneak_chip_tooltip_says_the_rules_and_the_key() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	_stage.run.set_sneaking(true)
	await wait_frames(1)
	var tip := _stage.ctx.hud.sidebar().conditions().sneak_tip()
	assert_not_null(tip)
	if tip == null:
		return
	assert_eq(tip.title, "Sneaking")
	assert_eq(tip.title_color, UiPalette.SNEAK)
	assert_eq(tip.subtitle, "SHIFT+S")
	var rows := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section["rows"]:
			rows.append(str(row.get("text", "")))
	assert_eq(rows, PackedStringArray(ConditionsRow.SNEAK_LINES), "the four rules (22.2)")
	assert_eq(tip.footer, "SHIFT+S OR THE WAIT MENU: STOP")


func test_the_wait_menu_row_toggles() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	var hotbar := _stage.ctx.hud.sidebar().hotbar()
	var entry := hotbar.sneak_entry()
	assert_eq(entry["text"], "Sneak")
	assert_false(bool(entry["disabled"]))
	(entry["callback"] as Callable).call()
	await wait_frames(1)
	assert_true(_stage.run.is_sneaking(), "the menu row starts sneaking (22.3)")
	entry = hotbar.sneak_entry()
	assert_eq(entry["text"], "Stop sneaking")
	(entry["callback"] as Callable).call()
	await wait_frames(1)
	assert_false(_stage.run.is_sneaking())


func test_in_a_bout_the_toggle_is_refused_and_the_row_disabled() -> void:
	var rules := DB.config.colosseum
	var card := ColosseumBoard.roll(rules, 20261119, DB.config).bout(Enums.BoutTier.NOVICE)
	_stage = PlayStage.make_bout(tree, card)
	await wait_frames(2)
	var entry := _stage.ctx.hud.sidebar().hotbar().sneak_entry()
	assert_true(bool(entry["disabled"]))
	assert_eq(entry["hint"], Stealth.BOUT_REASON)
	_stage.tap(KEY_S, true)
	await wait_frames(2)
	assert_false(_stage.run.is_sneaking())
	assert_true(PlayStage.toast_texts().has(Stealth.BOUT_REASON), "the refusal is toasted: %s" % [
			PlayStage.toast_texts()])


func test_members_fade_with_the_hero() -> void:
	var profile := RunFixture.kit_profile()
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, "m1"))
	_stage = PlayStage.make(tree, RunFixture.SEED, false, false, false, profile, PackedStringArray(["m1"]))
	await wait_frames(2)
	var member := _stage.run.party.members[0]
	_stage.run.set_sneaking(true)
	await wait_frames(1)
	assert_near(_stage.ctx.world.view_of(member.id).sneak_share(), EntityView.SNEAK_SHARE, 0.001)


# --- awareness ------------------------------------------------------------------------------------------------------


func test_a_suspicious_goblin_shows_in_the_list_the_tooltips_and_inspect() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	_stage.open_arena(14, 7, Vector2i(2, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	var run := _stage.run
	assert_eq(EntityTooltips.sight_text(goblin, run), "Sees you from 12 cells · 6 while you sneak.")
	run.set_sneaking(true)
	_stage.tap(KEY_PERIOD)
	_stage.finish_replay()
	await wait_frames(3)
	assert_true(goblin.brain.is_suspicious(), "it glimpsed the sneaking hero")
	var chip := HudTooltips.threat_chip(run.queries.threat_of(goblin.id))
	assert_eq(chip["text"], "z?")
	assert_eq(chip["variation"], &"ThreatChipSuspicious")
	var row := _row_of(goblin.id)
	assert_not_null(row, "the goblin's In-view row")
	if row != null:
		assert_eq(row.texts()["stripe"], &"SuspiciousLabel")
		assert_eq(row.texts()["chip"], "z?")
	assert_eq(EntityTooltips.awareness_text(goblin, run), EntityTooltips.AWARE_SUSPICIOUS)
	assert_eq(EntityTooltips.awareness_variation(EntityTooltips.AWARE_SUSPICIOUS), &"SuspiciousLabel")
	assert_eq(EntityTooltips.threat_line(goblin, run)["text"], "Glimpsed you: one more look and it notices you.")
	assert_true(run.queries.sneak_attack_on(goblin.id))
	assert_true(" ".join(_log_texts()).contains("The Goblin grows suspicious."))
	goblin.brain.notice_silently(run.player.cell)
	assert_eq(EntityTooltips.sight_text(goblin, run), "Sees you from 12 cells.", "aware: its full range only")


func test_the_theme_has_the_stealth_tokens_and_variations() -> void:
	var theme := ThemeDB.get_project_theme()
	assert_not_null(theme)
	assert_eq(UiPalette.TOKENS[&"sneak"], UiPalette.SNEAK)
	assert_eq(UiPalette.TOKENS[&"suspicious"], UiPalette.SUSPICIOUS)
	assert_eq(UiPalette.SNEAK, Stealth.SNEAK_COLOR, "the core's popup colour is the token")
	assert_eq(UiPalette.SUSPICIOUS, EnemyBrain.SUSPICIOUS_COLOR)
	assert_eq(theme.get_color(&"font_color", &"SuspiciousLabel"), UiPalette.SUSPICIOUS)
	assert_eq(theme.get_color(&"font_color", &"SneakChip"), UiPalette.SNEAK)
	assert_eq(theme.get_color(&"font_color", &"ThreatChipSuspicious"), UiPalette.SUSPICIOUS)


func test_the_controls_catalog_names_the_key() -> void:
	assert_eq(InputCatalog.name_of(&"toggle_sneak"), "Sneak")
	assert_eq(InputCatalog.CONTEXTS[&"toggle_sneak"], InputCatalog.CONTEXT_WORLD)
	assert_true(InputMap.has_action(&"toggle_sneak"))
	var events := InputMap.action_get_events(&"toggle_sneak")
	assert_eq(events.size(), 1)
	var key := events[0] as InputEventKey
	assert_eq(key.physical_keycode, KEY_S)
	assert_true(key.shift_pressed, "Shift+S (22.7)")
	assert_true(InputRouter.WORLD_ACTIONS.has(&"toggle_sneak"))


# --- sneak attacks --------------------------------------------------------------------------------------------------


func test_the_target_card_shows_sneak_x2_on_an_unaware_enemy() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	_stage.open_arena(14, 7, Vector2i(2, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	var fireball := DB.skill(&"skill.fireball")
	_stage.ctx.targeting.begin_skill(fireball, null, goblin.id)
	await wait_frames(2)
	var card := _stage.ctx.hud.target_card()
	assert_true(card.shows_sneak(), "SNEAK ×2 beside the damage (22.6)")
	_stage.ctx.targeting.cancel()
	await wait_frames(1)
	goblin.brain.notice_silently(_stage.run.player.cell)
	_stage.ctx.targeting.begin_skill(fireball, null, goblin.id)
	await wait_frames(2)
	assert_false(card.shows_sneak(), "no chip on an aware enemy")
	_stage.ctx.targeting.cancel()


func test_the_popups_draw_in_their_tokens() -> void:
	var sneak := VisualEvent.popup(1, Vector2i.ZERO, Stealth.SNEAK_TEXT, Stealth.SNEAK_COLOR)
	sneak.tag = Stealth.SNEAK_TAG
	var glimpse := VisualEvent.popup(1, Vector2i.ZERO, EnemyBrain.SUSPICIOUS_TEXT, EnemyBrain.SUSPICIOUS_COLOR)
	glimpse.tag = EnemyBrain.SUSPICION_TAG
	assert_true(BeatCompiler.is_alert(glimpse), "the suspicion popup is an alert (dropped when unseen)")
	assert_false(BeatCompiler.is_alert(sneak))
