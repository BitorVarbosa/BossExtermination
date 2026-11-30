extends TestCase
## Encounters on the dungeon's screen (roadmap milestone 13, slice 2; UI_DESIGN 25.2, 25.3; DECISIONS EN7, EN21): a
## bump, a click, [e] and the context menu open the encounter window without a turn; its act takes one and closes it,
## a refusal shows inline and keeps it open; the merchant's 1 to 3 and SOLD; the feature chip's lines; the tooltip's
## and the Inspect window's lines; the map's mark; a used prop logs its line. The real dungeon scene.

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is GameDialog:
		(top as GameDialog).close(&"")
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A solo stage on an open arena with the hero at (5, 4) and an encounter of [param kind] at [param cell], its offer
# set by hand (Garrick the Ranger; the Long Sword, Ring Mail and Ring of Wizardry; the Amulet of Vigour at 30 %).
func _encounter_stage(kind: Enums.EncounterKind, cell: Vector2i = Vector2i(6, 4)) -> Entity:
	_stage = PlayStage.make(tree)
	_stage.open_arena(14, 9, Vector2i(5, 4))
	return _place(kind, cell)


func _place(kind: Enums.EncounterKind, cell: Vector2i) -> Entity:
	var rules := DB.config.encounters
	var encounter := Encounter.new()
	encounter.def = rules.kind_def(kind)
	encounter.cell = cell
	match kind:
		Enums.EncounterKind.PRISONER:
			encounter.archetype = DB.config.guild.archetype("archetype.ranger")
			encounter.body = DB.body(&"body.human_m")
			encounter.member_name = "Garrick"
			encounter.focus = encounter.archetype.focus_builds[0]
		Enums.EncounterKind.MERCHANT:
			for item_id: StringName in [&"it.longsword", &"it.ringmail", &"it.ringint"]:
				var def := DB.item(item_id)
				encounter.wares.append(ItemStack.new(def, 1))
				encounter.prices.append(EncounterRoll.price_of(def, rules))
				encounter.sold.append(false)
		Enums.EncounterKind.ALTAR:
			encounter.offer = ItemStack.new(DB.item(&"it.amuletvig"), 1)
			encounter.hp_percent = rules.altar_percent(Enums.Rarity.RARE)
	var prop := _stage.fx.spawn(encounter.def.template.id, cell)
	prop.encounter = encounter
	_stage.run.current_floor.encounter = encounter
	_stage.run.recorder.take_batch()
	_stage.run.update_fov()
	_stage.redraw()
	return prop


func _window() -> EncounterWindow:
	return _stage.ctx.dialogs.encounter_window()


func _texts(entries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append(str(entry.get("text", "")))
	return out


# --- opening -------------------------------------------------------------------------------------------------------


func test_a_bump_opens_the_window_without_a_turn() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.FOUNTAIN)
	var before := _stage.round_index()
	_stage.tap(KEY_RIGHT)
	await wait_frames(2)
	assert_not_null(_window(), "the bump opens the window (EN7)")
	assert_eq(_window().target_id, prop.id)
	assert_eq(_stage.round_index(), before, "free")
	var top := PlayStage.top_dialog()
	assert_not_null(top)
	assert_eq(top.spec.title, "A cursed fountain")
	assert_eq(top.spec.width, EncounterWindow.WIDTH)


func test_e_and_the_chip_open_the_window() -> void:
	_encounter_stage(Enums.EncounterKind.PRISONER)
	var chip := Hud.feature_for(_stage.run)
	assert_eq(chip.get("text", ""), "Free the prisoner", "the chip's line (25.3)")
	_stage.tap(KEY_E)
	await wait_frames(2)
	assert_not_null(_window(), "[e] opens it (EN21)")
	assert_eq(PlayStage.top_dialog().spec.title, "A prisoner in chains")


func test_the_context_menu_offers_the_act() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.ALTAR)
	var entries := _stage.ctx.world_input.context_entries(prop.cell)
	var texts := _texts(entries)
	assert_eq(texts[0], "Kneel at the altar", str(texts))
	assert_eq(entries[0]["hint"], RunDialogs.ENCOUNTER_HINT)
	assert_true(texts.has("Look"))
	assert_true(texts.has("Inspect"))
	_stage.teleport(Vector2i(2, 2))
	entries = _stage.ctx.world_input.context_entries(prop.cell)
	assert_true(bool(entries[0]["disabled"]), "not adjacent")
	assert_eq(entries[0]["hint"], "TOO FAR")


# --- acting --------------------------------------------------------------------------------------------------------


func test_the_act_takes_a_turn_and_closes_the_window() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.FOUNTAIN)
	_stage.hero().stats.hp.set_current(2)
	_stage.ctx.dialogs.open_encounter(prop.id)
	var before := _stage.round_index()
	assert_eq(_window().act(), "")
	await wait_frames(2)
	_stage.finish_replay()
	assert_null(_window(), "closed after the act (25.2)")
	assert_eq(_stage.round_index(), before + 1, "1 turn")
	assert_eq(_stage.hero().stats.hp.current, _stage.hero().stats.hp.maximum())
	assert_true(_stage.ui_log.has_line(Encounters.DRANK_LINE), str(_stage.ui_log.lines))


func test_a_refusal_stays_in_the_window() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.MERCHANT)
	_stage.hero().purse = 10
	_stage.ctx.dialogs.open_encounter(prop.id)
	var before := _stage.round_index()
	assert_eq(_window().act(0), "Not enough gold: you need 50 more.")
	await wait_frames(1)
	assert_not_null(_window(), "kept open")
	assert_eq(_stage.round_index(), before)


func test_the_merchant_s_keys_buy_and_mark_sold() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.MERCHANT)
	_stage.hero().purse = 200
	_stage.ctx.dialogs.open_encounter(prop.id)
	var top := PlayStage.top_dialog()
	assert_not_null(top.button_node(&"buy_0"))
	assert_not_null(top.button_node(&"buy_2"))
	await wait_seconds(0.35)
	_stage.tap(KEY_2)
	await wait_frames(2)
	_stage.finish_replay()
	assert_true(prop.encounter.sold[1], "2 bought the Ring Mail")
	assert_eq(_stage.hero().purse, 200 - 56)
	_stage.ctx.dialogs.open_encounter(prop.id)
	top = PlayStage.top_dialog()
	assert_null(top.button_node(&"buy_1"), "a sold ware has no Buy")
	assert_not_null(top.button_node(&"buy_0"))


func test_a_used_prop_logs_its_line_and_opens_nothing() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.FOUNTAIN)
	prop.encounter.used = true
	var before := _stage.round_index()
	_stage.tap(KEY_RIGHT)
	await wait_frames(2)
	assert_null(_window())
	assert_eq(_stage.round_index(), before)
	assert_true(_stage.ui_log.has_line("The fountain is dry."), str(_stage.ui_log.lines))
	assert_true(Hud.feature_for(_stage.run).is_empty(), "no chip for a used prop")


# --- the words -----------------------------------------------------------------------------------------------------


func test_the_tooltip_and_the_inspect_text_name_the_offer() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.MERCHANT)
	var tip := EntityTooltips.build(prop, _stage.run)
	assert_eq(tip.title, "A wandering merchant")
	assert_eq(tip.subtitle, "ENCOUNTER")
	var line := EntityTooltips.feature_text(prop, _stage.run)
	assert_true(line.contains("Wares: Long Sword, Ring Mail, Ring of Wizardry."), line)
	var altar := _place(Enums.EncounterKind.ALTAR, Vector2i(4, 4))
	assert_true(EntityTooltips.feature_text(altar, _stage.run).contains(
			"Offers Amulet of Vigour for 30 % of your health."), EntityTooltips.feature_text(altar, _stage.run))


func test_the_map_marks_a_seen_prop() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.ALTAR)
	assert_eq(MapPainter.marker_color(_stage.run, prop), UiPalette.MM_ENCOUNTER)
	prop.encounter.used = true
	assert_eq(MapPainter.marker_color(_stage.run, prop), UiPalette.TEXT_DIM, "a used one is dim")


func test_the_window_fits_the_compact_canvas() -> void:
	var prop := _encounter_stage(Enums.EncounterKind.MERCHANT)
	var old_size := tree.root.size
	# Headless, the root's size alone leaves the logical canvas at 960×540: DisplayScale applies it, as on a resize.
	tree.root.size = Vector2i(800, 450)
	DisplayScale.refresh()
	await wait_frames(3)
	_stage.ctx.dialogs.open_encounter(prop.id)
	await wait_frames(2)
	var top := PlayStage.top_dialog()
	assert_eq(top.spec.width, EncounterWindow.WIDTH_COMPACT)
	var rect := top.get_global_rect()
	assert_true(rect.size.y <= 450.0, "fits the height: %s" % rect)
	_window().close()
	tree.root.size = old_size
	DisplayScale.refresh()
	await wait_frames(3)
