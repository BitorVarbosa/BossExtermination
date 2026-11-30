extends TestCase
## Gate C (the phase C merge): the seams between C3's HUD and play, C4's windows and C5's menus and endings, on the dev
## hunt's real world scene (PlayStage.make_hunt): the exclusive windows the HUD waits under, the Scroll of Recall from
## the hotbar's path (PlayerInput.request_item), a quest row's click on the Quest Log, the victory's corruption wash,
## the Creature plates setting, the pool's name in BE tooltips and lines, the Intel pips and a boss's own name in the
## brain's alert lines.

var _stage: PlayStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
		_stage = null
	Settings.set_value(Settings.CREATURE_PLATES, Settings.PLATES_ON)
	UiPalette.set_hunt(UiPalette.BOSS_MORVATH)
	await wait_frames(1)


func _make() -> PlayStage:
	_stage = PlayStage.make_hunt(tree, RunFixture.SEED, true)
	return _stage


func test_the_world_map_and_a_poi_dialog_are_exclusive() -> void:
	var stage := _make()
	await wait_frames(2)
	var windows := stage.ctx.windows
	assert_false(windows.is_exclusive_open(), "nothing open")
	windows.toggle_map()
	await wait_frames(2)
	assert_true(windows.is_exclusive_open(), "the World Map holds the map area")
	windows.map_overlay().close_map()
	await wait_until(func() -> bool: return not windows.is_map_open(), 3.0)
	var session := stage.run as WorldSession
	var fire := session.hunt.pois.of_kind(Enums.PoiKind.CAMPFIRE)
	assert_false(fire.is_empty(), "the camp has its campfire")
	windows.open_poi(fire[0].entity_id, &"camp")
	await wait_frames(2)
	assert_true(windows.is_exclusive_open(), "a POI dialog holds it too")
	windows.poi_dialog().close_dialog()
	await wait_frames(2)


func test_the_scroll_of_recall_opens_recall_mode_from_the_hotbars_path() -> void:
	var stage := _make()
	await wait_frames(2)
	var scroll := DB.get_def(&"consumable.scroll_of_recall") as ItemDef
	assert_not_null(scroll)
	var bag := stage.hero().inventory
	bag.add(scroll, 1)
	var uid := 0
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack != null and stack.def == scroll:
			uid = stack.uid
	assert_ne(uid, 0, "the scroll is in the bag")
	var before := stage.round_index()
	stage.ctx.input.request_item(uid)
	await wait_frames(2)
	assert_true(stage.ctx.windows.is_map_open(), "the World Map opens")
	assert_true(stage.ctx.windows.map_overlay().is_recall(), "in Recall mode")
	assert_eq(stage.round_index(), before, "choosing costs nothing")
	stage.ctx.windows.map_overlay().close_map()
	await wait_frames(2)


func test_a_quest_rows_click_opens_the_quest_log() -> void:
	var stage := _make()
	await wait_frames(2)
	var tracker := stage.ctx.hud.objective_tracker()
	tracker.quest_requested.emit(&"quest.none")
	await wait_frames(2)
	assert_true(stage.ctx.windows.is_quests_open(), "the Quest Log opens on the row's quest")


func test_the_victory_washes_the_corruption_tint_away() -> void:
	var stage := _make()
	await wait_frames(2)
	var world := stage.ctx.world
	world.wash_corruption(0.0)
	assert_true(world.is_corruption_washed())
	world.apply_biome_tint(true)
	assert_true(world.is_corruption_washed(), "the stage no longer tints the world")


func test_the_creature_plates_setting_hides_plates_but_never_the_heros_rim() -> void:
	var stage := _make()
	await wait_frames(2)
	var session := stage.run as WorldSession
	var cell := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		var c := stage.hero().cell + d * 2
		if session.current_floor.is_walkable(c) and session.current_floor.is_free(c):
			cell = c
			break
	assert_ne(cell, Vector2i(-1, -1), "room beside the hero")
	var owl := stage.spawn(&"enemy.owlbear", cell)
	var view := stage.ctx.world.view_of(owl.id)
	assert_not_null(view)
	assert_ne(view.plate_style, EntityLook.PLATE_NONE, "On: the Owlbear stands on its plate")
	Settings.set_value(Settings.CREATURE_PLATES, Settings.PLATES_THREATS)
	await wait_frames(1)
	assert_eq(view.plate_style, EntityLook.PLATE_NONE, "Threats only: a passive Owlbear has none")
	Settings.set_value(Settings.CREATURE_PLATES, Settings.PLATES_OFF)
	await wait_frames(1)
	assert_eq(view.plate_style, EntityLook.PLATE_NONE)
	assert_eq(stage.ctx.world.hero_view().plate_style, EntityLook.PLATE_STANDARD, "the hero keeps its rim")


func test_be_tooltips_and_lines_name_the_pool() -> void:
	var stage := _make()
	await wait_frames(2)
	var bash := DB.get_def(&"skill.warden.shield_bash") as SkillDef
	assert_not_null(bash)
	var tip := SkillTooltips.build(bash, stage.run)
	assert_false(tip.subtitle.contains("CIRCLE"), "no DD circle in a hunt: %s" % tip.subtitle)
	var kit := SkillTooltips.build(bash, null, SkillTooltips.CONTEXT_KIT, null, "", null, "Energy")
	var rows := PackedStringArray()
	for part: Dictionary in kit.sections:
		for row: Dictionary in part["rows"]:
			rows.append(str(row.get("text", "")))
	assert_true(" ".join(rows).contains("Energy"), "the kit's cost names Energy: %s" % str(rows))
	assert_false(kit.subtitle.contains("CIRCLE"), kit.subtitle)
	var line := StatTooltips.attribute_effect(stage.run, &"intellect")
	assert_false(line.contains("MP"), "Intellect's row names the pool: %s" % line)


func test_intel_pips_are_the_themes_diamonds() -> void:
	var row := HuntInfo.pip_row(1, UiPalette.BOSS_MORVATH)
	assert_eq(row.get_child_count(), LairIntel.MAX_LEVEL)
	var lit := row.get_child(0) as HuntInfo.IntelPipView
	assert_not_null(lit)
	assert_true(lit.lit)
	assert_false((row.get_child(1) as HuntInfo.IntelPipView).lit)
	row.free()


func test_a_bosss_alert_line_has_no_article() -> void:
	var stage := _make()
	await wait_frames(2)
	var boss := (stage.run as WorldSession).boss_spawn.boss()
	assert_not_null(boss)
	assert_eq(EnemyBrain.subject_of(boss), boss.display_name())
	var rat := DB.get_def(&"enemy.giant_rat") as EntityTemplate
	assert_not_null(rat)
	var e := Entity.new()
	e.template = rat
	assert_eq(EnemyBrain.subject_of(e), "The " + e.display_name())
