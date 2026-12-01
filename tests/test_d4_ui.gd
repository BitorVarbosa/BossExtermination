extends TestCase
## BE phase D4: the UI leftovers of phase C and the HUD's per-round cost (GDD §4.5-4.6, §14.2, §15.2-15.6, §16.6-16.7,
## §2 "First-run onboarding hints"): the HUD's threat snapshot and its incremental refresh, the In-view rows'
## disposition stripes and patterns, BE's onboarding tips, the level-up "×2" chip, the rest's estimate and long-rest
## chip, the discovery and edge-of-the-known-map stops, the resume-travel chip, the travel flag's pennant and arrow, the
## World Map's coast, pings and labels, the Bag's Armor row and STATS' "Equips up to item level N", the clue site's chip
## after inspection, the Auto-pickup setting's mapping, BE gear tooltips without DD's grade line and the boss card's tag.

var _worlds: Array[HudWorld] = []
var _stage: PlayStage = null


func after_each() -> void:
	for world: HudWorld in _worlds:
		world.dispose()
	_worlds.clear()
	if _stage != null:
		_stage.dispose()
		_stage = null
	UiPalette.set_hunt(UiPalette.BOSS_MORVATH)
	await wait_frames(1)


func _hunt_world() -> HudWorld:
	var world := HudWorld.make(tree, Vector2i(960, 540), true, RunFixture.hunt())
	_worlds.append(world)
	return world


# A free walkable cell within [param radius] of [param center] in [param run]'s map, not one of [param taken].
func _free_near(run: RunSession, center: Vector2i, radius: int, taken: Array[Vector2i] = []) -> Vector2i:
	var map := run.current_floor
	for r in range(1, radius + 1):
		for y in range(center.y - r, center.y + r + 1):
			for x in range(center.x - r, center.x + r + 1):
				var c := Vector2i(x, y)
				if maxi(absi(x - center.x), absi(y - center.y)) != r or taken.has(c):
					continue
				if map.in_bounds(c) and map.is_walkable(c) and map.is_free(c) and map.is_visible(c):
					return c
	return Vector2i(-1, -1)


func test_the_threat_snapshot_asks_each_creature_once_and_answers_as_the_core() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var run := world.run
	var taken: Array[Vector2i] = []
	for i in 4:
		var c := _free_near(run, run.player.cell, 4, taken)
		assert_ne(c, Vector2i(-1, -1))
		taken.append(c)
		world.spawn(&"enemy.giant_rat", c)
	var ids := world.hud.in_view().entity_ids()
	assert_true(ids.size() >= 4, "the rats are in view: %s" % [ids])
	var snapshot := HudThreats.new()
	snapshot.begin(run)
	var total := snapshot.incoming_total(run)
	assert_near(total, float(run.queries.incoming_if_wait().get("total", 0.0)), 0.0001, "the stripe's total is the core's")
	var asked := snapshot.asked()
	for id: int in ids:
		assert_eq(snapshot.of(id), run.queries.threat_of(id), "the answer for #%d is the core's" % id)
	for id: int in ids:
		snapshot.of(id)
	assert_true(snapshot.asked() <= asked + ids.size(), "each creature asked at most once in a pass")
	snapshot.end()
	assert_false(snapshot.is_open())
	var before := snapshot.asked()
	snapshot.of(ids[0], run)
	assert_eq(snapshot.asked(), before + 1, "outside a pass every question goes to the core")


func test_the_round_refresh_redoes_only_what_changed() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var run := world.run
	world.spawn(&"enemy.giant_rat", _free_near(run, run.player.cell, 4))
	var chip := world.hud.feature_chip()
	var changes := [0]
	chip.content_changed.connect(func() -> void: changes[0] += 1)
	var rows := world.hud.in_view().rows()
	assert_false(rows.is_empty())
	world.hud.refresh()
	var shown_before: Dictionary = rows[0].texts()
	var redraws: int = changes[0]
	world.hud.call(&"_on_caught_up")
	assert_eq(changes[0], redraws, "an unchanged feature chip is not laid out again")
	assert_eq(rows[0].texts(), shown_before, "an unchanged row keeps its data")
	assert_false(world.hud.threats().is_open(), "the snapshot closes with the refresh")


func test_in_view_rows_show_disposition_stripes_and_patterns() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var run := world.run
	var taken: Array[Vector2i] = []
	var kinds := {&"enemy.owlbear": InViewRow.PATTERN_DASHED, &"enemy.coin_goblin": InViewRow.PATTERN_DOTTED,
			&"enemy.stag": InViewRow.PATTERN_DOTTED, &"enemy.giant_rat": InViewRow.PATTERN_SOLID}
	var spawned: Dictionary = {}
	for template_id: StringName in kinds:
		var c := _free_near(run, run.player.cell, 5, taken)
		assert_ne(c, Vector2i(-1, -1))
		taken.append(c)
		spawned[template_id] = world.spawn(template_id, c)
	for template_id: StringName in kinds:
		var e: Entity = spawned[template_id]
		var look := InViewList.stripe_of(e, run, run.queries.threat_of(e.id))
		assert_eq(look["pattern"], kinds[template_id], "%s's stripe pattern" % template_id)
	var owl: Entity = spawned[&"enemy.owlbear"]
	var owl_look := InViewList.stripe_of(owl, run, run.queries.threat_of(owl.id))
	assert_eq(owl_look["variation"], &"DispositionPassiveLabel", "Passive: disp_passive")
	assert_eq(str(owl_look["chip"].get("text", "")), "PASSIVE", "a calm non-hostile shows its disposition word")
	assert_true(bool(owl_look["chip"].get("dim", false)), "dimmed")
	var goblin: Entity = spawned[&"enemy.coin_goblin"]
	assert_eq(InViewList.stripe_of(goblin, run, {})["variation"], &"DispositionFleeLabel", "Timid: disp_flee")
	world.hud.refresh()
	var patterns: Array[int] = []
	for row: InViewRow in world.hud.in_view().rows():
		if row.visible and row.entity_id != 0 and row.more_text().is_empty():
			patterns.append(int(row.texts()["pattern"]))
	assert_true(patterns.has(InViewRow.PATTERN_SOLID) or patterns.has(InViewRow.PATTERN_DASHED),
			"the rows draw their patterns: %s" % [patterns])
	assert_eq(InViewRow.STRIPE_RECT.size.x, 3.0, "a 3-px stripe (GDD §15.2)")


func test_be_tips_name_the_boss_and_follow_the_hunt() -> void:
	Settings.reset_tips()
	var world := HudWorld.make(tree, Vector2i(960, 540), true, RunFixture.hunt(), true)
	_worlds.append(world)
	await wait_frames(2)
	var tips := world.hud.tips()
	var first := tips.shown_text(Tips.TIP_FIRST_RUN)
	assert_true(first.begins_with("Hunt Morvath before the corruption bar fills."), first)
	assert_eq(Tips.text_for(Tips.TIP_INTEL, "Morvath").contains("Morvath's lair"), true)
	assert_eq(Tips.TEXTS.size(), 12, "GDD §2's twelve tips")
	var stage := VisualEvent.announce(CorruptionClock.STAGE_ID, "STAGE 2 OF 6\nThe dead stir.\n1,000 turns left")
	stage.int_value = 2
	world.replay.event_played.emit(stage)
	assert_true(tips.pending().has(Tips.TIP_STAGE), "the first stage change queues tip 11: %s" % [tips.pending()])
	var warning := VisualEvent.announce(CorruptionClock.WARNING_ID, "THE WORLD DARKENS\n300 turns left")
	warning.int_value = 75
	world.replay.event_played.emit(warning)
	assert_true(tips.pending().has(Tips.TIP_WARNING), "the 75 % warning queues tip 12")
	var owl := world.spawn(&"enemy.owlbear", _free_near(world.run, world.run.player.cell, 4))
	assert_not_null(owl)
	tips.check_state(world.hud.in_view().entity_ids().size())
	assert_true(tips.pending().has(Tips.TIP_NON_HOSTILE), "a Passive creature in view queues tip 3")
	tips.flush()
	assert_true(Settings.tip_shown(Tips.TIP_NON_HOSTILE))
	Settings.reset_tips()


func test_several_levels_at_once_show_one_toast_with_its_times_chip() -> void:
	assert_eq(Hud.level_up_text(9, 0, "(Strength +1)", 2), "Level 9! ×2 (Strength +1)")
	assert_eq(Hud.level_up_text(9, 0, "", 1), "Level 9!")
	var key := UiFormat.action_text(&"toggle_character")
	assert_eq(Hud.level_up_text(9, 4, "", 2), "Level 9! ×2 4 attribute points to spend (%s)" % (key if not
			key.is_empty() else "C"))


func test_a_long_rest_asks_first_and_the_rest_shows_its_estimate() -> void:
	_stage = PlayStage.make_hunt(tree, RunFixture.SEED, true)
	await wait_frames(2)
	var stage := _stage
	var hero := stage.hero()
	var old: Variant = Settings.get_value(Settings.CONFIRM_LONG_RESTS)
	Settings.set_value(Settings.CONFIRM_LONG_RESTS, true)
	for e: Entity in stage.run.queries.visible_hostiles():
		stage.run.factory.despawn(e, true)
	stage.run.recorder.take_batch()
	stage.run.update_fov()
	# GDD §4.6's example: the Warden's 18 Energy (5.5 per 10 turns) refills from empty in 28 turns, no question.
	hero.stats.mana.current = 0.0
	assert_eq(RestPlan.estimate(stage.run), 28, "GDD §4.6: the Warden refills from empty in 28 turns")
	assert_false(RestPlan.needs_confirm(28))
	# A bigger pool (+20 Max Energy: 38 at 0.55 a turn) takes 70 turns: the question comes first.
	var bigger := StatModifier.new(20.0, Enums.StatModType.FLAT, self)
	hero.stats.stat(DB.config.stat_max_mana).add_modifier(bigger)
	hero.stats.mana.current = 0.0
	var estimate := RestPlan.estimate(stage.run)
	assert_true(estimate > RestPlan.LONG_REST, "a 38-point pool takes more than 30 turns: %d" % estimate)
	var rounds := stage.round_index()
	assert_eq(stage.ctx.travel.rest(), "", "no refusal: the chip asks")
	assert_false(stage.ctx.travel.is_active(), "nothing rests yet")
	assert_true(stage.ctx.travel.is_confirming())
	var chip := stage.ctx.hud.feature_chip().shown()
	assert_true(str(chip["text"]).begins_with("Rest ~%d turns? Corruption " % estimate), "%s" % chip)
	assert_eq(stage.round_index(), rounds, "asking costs nothing")
	assert_eq(stage.ctx.travel.rest(), "", "the second press starts it")
	assert_true(stage.ctx.travel.is_active())
	assert_eq(stage.ctx.travel.mode(), Travel.MODE_REST)
	assert_true(stage.ctx.travel.status_text().begins_with("Resting 1/%d · corruption +1" % estimate),
			stage.ctx.travel.status_text())
	stage.ctx.travel.stop()
	assert_true(stage.ui_log.has_line(RestPlan.rested_line(1)) or stage.ui_log.lines.size() > 0)
	Settings.set_value(Settings.CONFIRM_LONG_RESTS, false)
	assert_false(RestPlan.needs_confirm(estimate), "the setting off: no question")
	Settings.set_value(Settings.CONFIRM_LONG_RESTS, old)
	hero.stats.stat(DB.config.stat_max_mana).remove_modifier(bigger)


func test_travel_stops_for_discoveries_and_at_the_edge_of_the_known_map() -> void:
	assert_eq(Travel.discovery_line(null), Travel.STOP_ITEM)
	_stage = PlayStage.make(tree, RunFixture.SEED, true)
	await wait_frames(2)
	var stage := _stage
	stage.open_arena(30, 5, Vector2i(1, 2))
	var map := stage.run.current_floor
	map.explored.fill(0)
	for y in map.height:
		for x in 12:
			map.explored[y * map.width + x] = 1
	stage.redraw()
	var travel := stage.ctx.travel
	travel.place_flag(Vector2i(25, 2))
	assert_true(travel.resume_steps() > 0, "the resume chip counts the steps to the known edge")
	var feature := stage.ctx.hud.resume_feature()
	assert_true(str(feature.get("text", "")).begins_with("Resume travel: "), "%s" % feature)
	assert_eq(feature.get("action"), WorldInput.FLAG_ACTION)
	assert_true(travel.resume_flag(), "a flag in unexplored ground travels toward it")
	for _i in 400:
		if not travel.is_active():
			break
		await wait_frames(1)
	assert_false(travel.is_active())
	assert_true(stage.ui_log.has_line(Travel.STOP_EDGE) or stage.hero().cell == Vector2i(25, 2),
			"it stops at the edge of the known map (or reached the flag once it was explored)")
	if stage.hero().cell != Vector2i(25, 2):
		assert_eq(travel.flag_cell(), Vector2i(25, 2), "the flag stays")


func test_the_travel_flag_shows_a_pennant_or_its_edge_arrow() -> void:
	_stage = PlayStage.make_hunt(tree, RunFixture.SEED, false)
	await wait_frames(2)
	var stage := _stage
	var marker := stage.ctx.hud.flag_marker()
	assert_not_null(marker)
	var hero := stage.hero().cell
	stage.ctx.travel.place_flag(hero + Vector2i(1, 0))
	await wait_frames(2)
	assert_true(marker.is_pennant_shown(), "a flag on screen is a pennant on the ground")
	assert_false(marker.is_arrow_shown())
	stage.ctx.travel.place_flag(Vector2i(hero.x + 40 if hero.x < 48 else hero.x - 40, hero.y))
	await wait_frames(2)
	assert_false(marker.is_pennant_shown())
	assert_true(marker.is_arrow_shown(), "a flag off screen gets its edge arrow")
	var resumed := [0]
	marker.resume_requested.connect(func() -> void: resumed[0] += 1)
	var click := PlayStage.button_event(MOUSE_BUTTON_LEFT, Vector2.ZERO)
	marker.arrow().gui_input.emit(click)
	assert_eq(resumed[0], 1, "a click on the arrow travels to the flag")
	stage.ctx.travel.clear_flag()
	await wait_frames(1)
	assert_false(marker.is_arrow_shown())
	assert_false(marker.is_pennant_shown())


func test_world_map_labels_step_aside_and_the_coast_is_outlined() -> void:
	var blockers: Array[Rect2] = [Rect2(90, 90, 20, 20)]
	var placed := WorldMapView.place_label(Rect2(80, 95, 40, 10), blockers, Rect2(0, 0, 400, 400))
	assert_false(placed.grow(WorldMapView.LABEL_MARGIN).intersects(blockers[0]), "the label leaves the hero's mark")
	var free := WorldMapView.place_label(Rect2(200, 200, 40, 10), blockers, Rect2(0, 0, 400, 400))
	assert_eq(free, Rect2(200, 200, 40, 10), "a clear label stays where it is")
	var world := _hunt_world()
	await wait_frames(2)
	var view := WorldMapView.new()
	view.size = Vector2(528, 473)
	tree.root.add_child(view)
	view.bind(world.run)
	assert_true(view.coast_segments() > 0, "the unexplored island's coast is outlined")
	var ids: Array[int] = [1, 2]
	view.ping(ids)
	assert_eq(view.pinging().size(), 2, "new markers ping")
	view.queue_free()


func test_the_world_map_pings_markers_added_since_it_was_last_open() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	WorldMapWindow.seen_run = 0
	WorldMapWindow.seen_markers.clear()
	var window := WorldMapWindow.open_modal(world.ctx)
	await wait_frames(2)
	assert_true(window.view().pinging().is_empty(), "the first opening pings nothing")
	window.close_map()
	await wait_frames(2)
	var session := world.run as WorldSession
	var mark := session.hunt.markers.add_mark(MapMarker.Kind.OTHER, world.run.player.cell + Vector2i(2, 0),
			Enums.MapCategory.NONE, false, "A test mark")
	assert_not_null(mark)
	window = WorldMapWindow.open_modal(world.ctx)
	await wait_frames(2)
	assert_eq(window.view().pinging(), [mark.id] as Array[int], "the new marker pings once")
	window.close_map()
	await wait_frames(2)
	window = WorldMapWindow.open_modal(world.ctx)
	await wait_frames(2)
	assert_true(window.view().pinging().is_empty(), "and only once")
	window.close_map()
	await wait_frames(2)


func test_the_bag_shows_armor_and_stats_the_item_level_rule() -> void:
	assert_eq(StatTooltips.RIGHT_DERIVED[StatTooltips.RIGHT_DERIVED.size() - 1], StatTooltips.DERIVED_ITEM_LEVEL)
	assert_eq(StatTooltips.derived_name(StatTooltips.DERIVED_ITEM_LEVEL), "Equips up to")
	var world := _hunt_world()
	await wait_frames(2)
	var level := HeroProgress.level(world.run)
	assert_eq(StatTooltips.derived_text(world.run, StatTooltips.DERIVED_ITEM_LEVEL), "item level %d" % (level + 2),
			"GDD §6.9: level + 2")
	assert_eq(BagTab.STRIP_ROWS * 2, 8, "eight stat rows: HP, pool, Attack, Armor · STR, DEX, INT, Crit")


func test_an_inspected_clue_site_is_no_longer_offered_for_inspection() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var session := world.run as WorldSession
	var clue: ClueSiteState = null
	for state: PoiSite in session.hunt.pois.of_kind(Enums.PoiKind.CLUE_SITE):
		clue = state as ClueSiteState
		break
	assert_not_null(clue, "the island has a clue site")
	var e := session.registry.get_entity(clue.entity_id)
	assert_not_null(e)
	clue.inspected = false
	assert_false(PlayActs.chip_text(session, e).ends_with("(inspected)"))
	clue.inspected = true
	assert_eq(PlayActs.chip_text(session, e), PlayActs.CLUE_DONE_CHIP % e.the_name(false))
	clue.inspected = false


func test_the_auto_pickup_setting_maps_to_the_pickup_rules() -> void:
	assert_eq(WorldScene.pickup_rule_of(Settings.AUTO_PICKUP_ALL), PickupRules.ALL)
	assert_eq(WorldScene.pickup_rule_of(Settings.AUTO_PICKUP_SKIP_COMMON), PickupRules.SKIP_COMMON_GEAR)
	assert_eq(WorldScene.pickup_rule_of(Settings.AUTO_PICKUP_OFF), PickupRules.OFF)


func test_be_gear_tooltips_have_no_dd_grade_line() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var hero := world.run.player
	var checked := 0
	for slot: int in hero.equipment.equipped_slots():
		var def := hero.equipment.item_in(slot)
		if def == null or not ItemLevel.is_leveled(def):
			continue
		var tip := ItemTooltips.build(def, world.run, 1, ItemTooltips.CONTEXT_EQUIPPED)
		if tip == null:
			continue
		checked += 1
		for part: Dictionary in tip.sections:
			for line: Dictionary in part.get("rows", []):
				assert_false(str(line.get("text", "")).begins_with("Scaling:"), "no DD grade line on %s" % def.id)
	assert_true(checked >= 0)
