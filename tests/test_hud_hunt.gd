extends TestCase
## BE phase C3: the hunt's HUD (GDD §15.2-15.3, §16.7-16.8, review change 1) on the dev hunt (the Warden against
## Morvath, seed 12345): the Hunt band (the corruption bar H1 and the boss tracker H2 with only the name and the gate
## chip, every count in its tooltip), the rows from HP down 16 px lower, the six command buttons, the Energy bar, the
## hunt's colour, the objective tracker, the banners' priority queue, the hunt's moments (a stage, the 90 % warning),
## the feature chip and E's reach over POIs, the island's AStarGrid2D travel paths, the travel flag, the hunt's hotbar
## mirroring its HeroState, the level-up texts, the sidebar's slide-in and the corruption bar's cost ghost.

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


func _make(canvas: Vector2i = Vector2i(960, 540)) -> HudWorld:
	var world := HudWorld.make(tree, canvas, true, RunFixture.hunt())
	_worlds.append(world)
	return world


func _session(world: HudWorld) -> WorldSession:
	return world.run as WorldSession


func _assert_rect(control: Control, expected: Rect2, what: String) -> void:
	var actual := control.get_global_rect()
	assert_true(actual.position.is_equal_approx(expected.position) and actual.size.is_equal_approx(expected.size),
			"%s: expected %s, got %s" % [what, expected, actual])


func test_the_hunt_band_and_the_rows_keep_their_places() -> void:
	for canvas: Vector2i in [Vector2i(800, 450), Vector2i(960, 540), Vector2i(1280, 720)]:
		var world := _make(canvas)
		await wait_frames(2)
		var x0 := world.x0()
		var sidebar := world.hud.sidebar()
		var label := "%dx%d " % [canvas.x, canvas.y]
		_assert_rect(sidebar.corruption(), Rect2(x0 + 8, 8, 224, 15), label + "H1 corruption bar")
		_assert_rect(sidebar.boss_tracker(), Rect2(x0 + 8, 28, 132, 34), label + "H2 boss tracker")
		var rows := sidebar.header().rows()
		for i in rows.size():
			_assert_rect(rows[i], Rect2(x0 + 8, 66 + 15 * i, 132, 15), label + "H%d" % (i + 3))
		_assert_rect(sidebar.minimap(), Rect2(x0 + 146, 28, 86, 86), label + "H6 minimap")
		_assert_rect(sidebar.vitals().health_bar(), Rect2(x0 + 8, 120, 224, 15), label + "H7 HP")
		_assert_rect(sidebar.vitals().mana_bar(), Rect2(x0 + 8, 138, 224, 15), label + "H8 pool")
		_assert_rect(sidebar.vitals().xp_bar(), Rect2(x0 + 8, 159, 224, 13), label + "H10 XP")
		_assert_rect(sidebar.conditions(), Rect2(x0 + 8, 177, 224, 13), label + "H11 conditions")
		_assert_rect(sidebar.hotbar().slot_control(0), Rect2(x0 + 8, 196, 40, 40), label + "H12 slot 1")
		_assert_rect(sidebar.hotbar().wait_control(), Rect2(x0 + 192, 242, 40, 40), label + "H13 Wait")
		var commands := sidebar.commands()
		for k in CommandButtons.COMMANDS.size():
			var command: StringName = CommandButtons.COMMANDS[k][0]
			_assert_rect(commands.button(command), Rect2(x0 + 8 + 38 * k, canvas.y - 36, 34, 28),
					label + "H17 %s" % command)
		world.dispose()
		_worlds.clear()


func test_the_boss_tracker_shows_only_its_name_and_gate_chip() -> void:
	var world := _make()
	await wait_frames(2)
	var session := _session(world)
	assert_eq(UiPalette.hunt(), session.boss_def.color, "the hunt's colour is the boss's (GDD §15.1)")
	var tracker := world.hud.sidebar().boss_tracker()
	assert_true(tracker.visible)
	assert_eq(tracker.name_text(), "Morvath")
	assert_eq(tracker.chip_text(), HuntStatus.CHIP_UNSEEN, "Morvath's gate chip before his first sight")
	assert_eq(tracker.parts().size(), 3, "a chip, the name and the gate chip: no counts (review change 1)")
	var tip := HudTooltips.build(HudTooltips.ELEMENT_BOSS_TRACKER, world.ctx)
	assert_not_null(tip)
	var text := _tip_text(tip)
	assert_true(text.contains("Lair Intel 0/3"), "the tooltip holds Lair Intel: %s" % text)
	assert_true(text.contains("Cursed Graveyards destroyed 0/3"), "the tooltip holds every counter: %s" % text)
	assert_true(text.contains(HuntStatus.ABILITIES_HINT))
	assert_eq(HuntStatus.counters(session).size(), 1, "Morvath has one counter")
	session.boss_spawn.state.announced = true
	tracker.refresh(true)
	assert_eq(tracker.chip_text(), HuntStatus.CHIP_AWAKE)
	assert_true(HuntStatus.details_open(session), "the first sight opens the boss's details (GDD §12.4)")


func test_the_corruption_bar_reads_the_clock_and_its_ghost() -> void:
	var world := _make()
	await wait_frames(2)
	var bar := world.hud.sidebar().corruption()
	assert_true(bar.visible)
	assert_eq(bar.left_text(), "CORRUPTION 0/1200")
	assert_eq(bar.right_text(), "STAGE 1/6")
	world.hud.set_turn_ghost(23)
	assert_eq(bar.left_text(), "CORRUPTION 0 » 23", "a previewed travel's turns (GDD §15.2 H1)")
	world.hud.set_turn_ghost(0)
	bar.set_clock(950, 1200, 5, 6, 1)
	assert_eq(bar.text_color(), bar.get_theme_color(&"warn"), "from 75 % the text is warn")
	bar.set_clock(1100, 1200, 6, 6, 2)
	assert_eq(bar.text_color(), bar.get_theme_color(&"notch"), "from 90 % the text is danger")
	bar.flash_stage(3)
	assert_true(bar.is_flashing(), "a stage change flashes the fill")


func test_the_pool_bar_and_the_command_row_are_the_hunts() -> void:
	var world := _make()
	await wait_frames(2)
	assert_eq(world.hud.sidebar().vitals().pool_caption(), "ENERGY", "the Warden's pool (GDD §15.2 H8)")
	assert_eq(world.hud.sidebar().vitals().mana_bar().bar_style, &"EnergyBar")
	var labels := PackedStringArray()
	for spec: Array in CommandButtons.COMMANDS:
		labels.append(str(spec[1]))
	assert_eq(labels, PackedStringArray(["BAG", "STATS", "SKILL", "QUEST", "MAP", "MENU"]))
	var texts := world.hud.sidebar().header().texts()
	assert_eq(texts["name"], "Warden")
	assert_eq(texts["level"], "Level 1")
	assert_false(str(texts["region"]).is_empty(), "the region row names the hero's region")
	assert_eq(texts["dungeon"], "", "DD's dungeon line is gone")


func test_the_objective_tracker_leads_with_the_hunt() -> void:
	var world := _make()
	await wait_frames(2)
	var tracker := world.hud.objective_tracker()
	assert_true(tracker.visible)
	var rows := tracker.texts()
	assert_true(rows.size() >= 1)
	assert_eq(rows[0], "Find Morvath's lair (Intel 0/3)", "row 1 is the Hunt objective (GDD §3, §15.3)")
	var free := world.hud.free_rect()
	assert_eq(tracker.position, (free.position + ObjectiveTracker.INSET).floor())
	world.hud.set_free_rect(Rect2(free.position, Vector2(300, free.size.y)))
	assert_false(tracker.visible, "under 400 px of free width it hides")


func test_banners_follow_their_priorities() -> void:
	var banner := FloorBanner.new()
	tree.root.add_child(banner)
	banner.place(Rect2(0, 0, 720, 540), Rect2(0, 0, 720, 540))
	banner.show_banner(FloorBanner.KIND_REGION, {"title": "Discovered: Greywater Woods"})
	assert_eq(banner.current_kind(), FloorBanner.KIND_REGION)
	banner.show_banner(FloorBanner.KIND_HUNT, {"title": "THE HUNT BEGINS"})
	assert_eq(banner.queued_kinds(), [FloorBanner.KIND_HUNT] as Array[StringName], "a lower one waits")
	banner.show_banner(FloorBanner.KIND_STAGE, {"title": "STAGE 2 OF 6"})
	assert_eq(banner.current_kind(), FloorBanner.KIND_STAGE, "a higher priority cuts the region's banner")
	assert_eq(banner.queued_kinds(), [FloorBanner.KIND_REGION, FloorBanner.KIND_HUNT] as Array[StringName],
			"the cut banner showed under half its hold: it waits again, before the lower one")
	banner.show_banner(FloorBanner.KIND_REGION, {"title": "Discovered: Ashen Hollow"})
	assert_eq(banner.queued_kinds().size(), 2, "a banner replaces a queued one of its kind")
	banner.set_blocked(true)
	assert_false(banner.is_showing(), "banners wait under exclusive windows and modals")
	assert_eq(banner.queued_kinds()[0], FloorBanner.KIND_STAGE)
	banner.set_blocked(false)
	await wait_frames(2)
	assert_eq(banner.current_kind(), FloorBanner.KIND_STAGE, "it shows again once nothing blocks it")
	banner.queue_free()


func test_the_hunts_moments_show_their_banner_toast_and_vignette() -> void:
	var world := _make()
	await wait_frames(2)
	var stage := VisualEvent.announce(CorruptionClock.STAGE_ID, "STAGE 2 OF 6\nThe dead stir.\n1,000 turns left")
	stage.int_value = 2
	world.replay.event_played.emit(stage)
	assert_eq(world.hud.floor_banner().current_kind(), FloorBanner.KIND_STAGE)
	assert_eq(world.hud.floor_banner().lines()[1], "STAGE 2 OF 6")
	assert_true(world.hud.sidebar().corruption().is_flashing(), "the bar flashes at the stage change")
	assert_true(world.hud.corruption_fx().is_rippling(), "the dark ripple runs from the edges")
	var toasts := Overlay.toast_stack().toasts()
	assert_true(toasts.size() >= 1 and toasts[toasts.size() - 1].message.begins_with("Stage 2/6"))
	var warning := VisualEvent.announce(CorruptionClock.WARNING_ID, "THE END IS NEAR\n120 turns left")
	warning.int_value = 90
	world.replay.event_played.emit(warning)
	assert_true(world.hud.corruption_fx().is_vignette_on(), "from 90 % the corruption vignette stays")
	var intel := VisualEvent.announce(LairIntel.ANNOUNCE_ID, "Lair Intel 1/3: the Necropolis is marked on your map.")
	world.replay.event_played.emit(intel)
	var last := Overlay.toast_stack().toasts()
	var hunt_toast := last[last.size() - 1]
	assert_eq(hunt_toast.theme_type_variation, &"ToastHunt", "a hunt toast (GDD §15.3)")
	assert_eq(hunt_toast.get_theme_color(&"stripe"), UiPalette.hunt(), "striped in the hunt's colour")


func test_the_feature_chip_and_e_reach_a_poi() -> void:
	var world := _make()
	await wait_frames(2)
	var session := _session(world)
	var trader: Entity = null
	for state: TraderState in session.hunt.pois.traders():
		trader = session.registry.get_entity(state.entity_id)
		if trader != null:
			break
	assert_not_null(trader, "the island has a trader")
	var spot := _free_neighbour(session, trader.cell)
	assert_ne(spot, Vector2i(-1, -1))
	world.fixture.teleport_player(spot)
	var found := PlayActs.reach(session)
	assert_true(found.has(trader), "E reaches the trader beside the hero")
	assert_eq(PlayActs.hint_word(session, trader), "TRADE")
	var feature := Hud.feature_for(session)
	if found.size() == 1:
		assert_true(str(feature["text"]).begins_with("Trade with"), "the chip names the act: %s" % feature)
	assert_eq(feature["action"], &"interact")


func test_travel_paths_are_the_fewest_and_straightest_steps() -> void:
	var fx := RunFixture.make()
	fx.open_arena(20, 12, Vector2i(2, 5))
	fx.run.current_floor.explored.fill(1)
	var graph := TravelGraph.new()
	var path := graph.path(fx.run, Vector2i(10, 5))
	assert_eq(path.size(), 8, "8 steps east")
	for cell: Vector2i in path:
		assert_eq(cell.y, 5, "in the open the path runs straight (no wobble)")
	var diagonal := graph.path(fx.run, Vector2i(6, 9))
	assert_eq(diagonal.size(), 4, "the fewest steps: Chebyshev 4")
	fx.run.current_floor.set_terrain(Vector2i(6, 5), WorldMap.TERRAIN_WALL)
	var around := graph.path(fx.run, Vector2i(10, 5))
	assert_false(around.has(Vector2i(6, 5)), "a wall is walked around")
	assert_eq(around.size(), 8, "around a single wall in the open: still 8 steps (one diagonal each way)")
	fx.run.current_floor.explored.fill(0)
	assert_true(graph.path(fx.run, Vector2i(10, 5)).is_empty(), "unexplored ground has no path")
	fx.dispose()


func test_the_travel_flag_is_set_by_travel_and_refused_without_one() -> void:
	_stage = PlayStage.make_hunt(tree, RunFixture.SEED, true)
	var stage := _stage
	await wait_frames(2)
	var travel := stage.ctx.travel
	assert_eq(travel.flag_cell(), WorldView.NO_CELL)
	var refusals := stage.ctx.reject_count
	assert_false(travel.resume_flag(), "`>` without a flag")
	assert_eq(stage.ctx.reject_count, refusals + 1)
	assert_true(stage.ui_log.has_line(Travel.NO_FLAG_REASON))
	travel.place_flag(stage.run.player.cell + Vector2i(1, 0))
	assert_eq(travel.flag_cell(), stage.run.player.cell + Vector2i(1, 0))
	travel.clear_flag()



func test_the_hunts_hotbar_mirrors_its_hero_state() -> void:
	var world := _make()
	await wait_frames(2)
	var session := _session(world)
	var model := world.ctx.hotbar
	assert_true(model.is_hunt_bar())
	for i in HotbarModel.SLOT_COUNT:
		var bound := session.hero_state.hotbar_entry(i)
		var shown := model.entry(i)
		assert_eq(shown.is_empty(), bound.is_empty(), "slot %d" % (i + 1))
		if not bound.is_empty():
			assert_eq(String(shown["id"]), String(bound["id"]), "slot %d" % (i + 1))
	var first := -1
	for i in HotbarModel.SLOT_COUNT:
		if not model.is_empty(i):
			first = i
			break
	if first >= 0:
		model.swap(first, 7)
		assert_eq(String(session.hero_state.hotbar_entry(7).get("id", &"")), String(model.entry(7)["id"]),
				"a swap writes through the session's free commands")


func test_the_level_up_toasts_say_where_the_points_went() -> void:
	assert_eq(Hud.level_up_text(8, 0, "(Dexterity +1, Strength +1)"), "Level 8! (Dexterity +1, Strength +1)")
	var key := UiFormat.action_text(&"toggle_character")
	assert_eq(Hud.level_up_text(8, 2, ""), "Level 8! 2 attribute points to spend (%s)" % (key if not key.is_empty()
			else "C"))
	assert_eq(Hud.level_up_text(3, 0, ""), "Level 3!")


func test_the_sidebar_slides_in_at_the_hunts_start() -> void:
	var world := _make()
	await wait_frames(2)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	var sidebar := world.hud.sidebar()
	assert_true(sidebar.play_intro())
	assert_near(sidebar.intro_offset(), Sidebar.INTRO_DISTANCE, 0.5, "it starts 240 px to the right")
	await wait_seconds(0.3)
	assert_true(sidebar.intro_offset() < Sidebar.INTRO_DISTANCE and sidebar.intro_offset() > 0.0, "sliding in")
	await wait_until(func() -> bool: return not sidebar.is_intro_running(), 3.0)
	assert_eq(sidebar.intro_offset(), 0.0, "it slams to a stop at rest")
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	assert_false(sidebar.play_intro(), "Interface motion Off shows it at once")
	assert_eq(sidebar.intro_offset(), 0.0)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)


# A free walkable neighbour of [param cell] the hero can stand on, reaching it without a corner cut.
func _free_neighbour(session: WorldSession, cell: Vector2i) -> Vector2i:
	var map := session.current_floor
	for d: Vector2i in Dir8.ALL8:
		var c := cell + d
		if map.in_bounds(c) and map.is_walkable(c) and map.is_free(c, session.player) and map.corner_ok(c, cell):
			return c
	return Vector2i(-1, -1)


func _tip_text(content: TooltipContent) -> String:
	var parts := PackedStringArray([content.title, content.subtitle, content.footer])
	for part: Dictionary in content.sections:
		for line: Dictionary in part.get("rows", []):
			parts.append(str(line.get("text", "")))
	return "\n".join(parts)
