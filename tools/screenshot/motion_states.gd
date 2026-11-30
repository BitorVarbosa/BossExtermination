extends "res://tools/screenshot/light_states.gd"
## The cursor's and the UI motion's captures (milestone 20 step 6; DECISIONS JU14, JU15, JU18; ARCHITECTURE §39.1 M17,
## §39.7; UI_DESIGN 32.6, 32.7) for the screenshot tool, built on step 5's LightStates (whose strip helpers it
## inherits). Run windowed with Godot's --fixed-fps 60 before the "--", so each frame is 1/60 s of game time.
##
## - motion_cursors: every cursor over the map. The hardware cursor is drawn by the OS, never into the game's picture,
##   so each frame gets the cursor image the Overlay would show (Overlay.cursor_image_name, UiCursors.image_for at the
##   window's factor) pasted at the pointer, its hotspot on the hovered cell's middle: move, travel, attack, the KILL
##   hover's two frames, open, pick up, go down, leave, blocked, look, the aim (valid and invalid), the arrow and its
##   pressed frame over the sidebar. One BIG crop per cursor in <state>_strip.png.
## - motion_ripple: a click on the hero's own cell (nothing to do: the brass ring), then on a wall beside the hero (a
##   refused bump: the danger ring), frame by frame.
## - motion_window: the Character window opening (the 4-px rise and the fade) and closing (the fade and the 2-px
##   sink), frame by frame round its top edge.
## - motion_summary: a won daily's summary with new feats: the lines one by one, the counts, the stamp, the confetti,
##   every 0.15 s of the whole canvas; then a key ends it.
## - motion_boot: the home screen's first-boot slide of the column's buttons, every 2 frames.
## - motion_crossfade: the main menu's cross-fade from home to Characters, every frame, at half size.
## - motion_banner: the floor banner's letters revealing, every 3 frames.

const ShotClock := preload("res://tools/screenshot/shot_clock.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
## The crop of the menu's states: the button column, and the whole canvas at half size.
const COLUMN := Rect2i(32, 96, 320, 380)
## The summary's particles' seed (the confetti and the stamp's dust repeat).
const SUMMARY_SEED := 20261107


func registry() -> Array[Dictionary]:
	return [
		{"id": "motion_cursors", "about": "Cursor: every cursor over the map, pasted at the pointer (strip)",
				"method": "s_motion_cursors"},
		{"id": "motion_ripple", "about": "Cursor: the click ripple, brass then a refused click's red (strip)",
				"method": "s_motion_ripple"},
		{"id": "motion_window", "about": "Motion: the Character window opening and closing (strip)",
				"method": "s_motion_window"},
		{"id": "motion_summary", "about": "Motion: a won daily's summary sequence with a stamp and confetti (strip)",
				"method": "s_motion_summary"},
		{"id": "motion_boot", "about": "Motion: the home screen's first-boot slide of its buttons (strip)",
				"method": "s_motion_boot"},
		{"id": "motion_crossfade", "about": "Motion: the main menu's cross-fade from home to Characters (strip)",
				"method": "s_motion_crossfade"},
		{"id": "motion_banner", "about": "Motion: the floor banner's letters revealing (strip)",
				"method": "s_motion_banner"},
	]


func s_motion_cursors(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var hero := d.hero().cell
	var floor_map := d.run.current_floor
	var near := d.free_cells(1, 1)
	if near.size() < 6:
		return "the hero has too few free neighbours"
	var goblin := await d.spawn(GOBLIN, near[0])
	var weak := await d.spawn(GOBLIN, near[1], 1.0)
	var chest := await d.spawn(&"prop.chest", near[2])
	var far := d.free_cells(3, 4)
	if far.size() < 4:
		return "too few free cells 3-4 cells away"
	var pile := await d.spawn(&"prop.pile", far[0])
	if pile != null:
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(RARE_ITEM), 1))
	var stairs := await d.spawn(&"prop.stairs", far[1])
	var door := await d.spawn(&"prop.exit", far[2])
	await d.flush()
	if goblin == null or weak == null or chest == null or stairs == null or door == null:
		return "the props did not spawn"
	var wall := DungeonView.NO_CELL
	for radius in range(1, 6):
		for y in range(hero.y - radius, hero.y + radius + 1):
			for x in range(hero.x - radius, hero.x + radius + 1):
				var c := Vector2i(x, y)
				if wall == DungeonView.NO_CELL and floor_map.in_bounds(c) and floor_map.is_visible(c) \
						and not floor_map.is_walkable(c):
					wall = c
	var frames: Array[Image] = []
	var shown: PackedStringArray = PackedStringArray()
	for cell: Vector2i in [near[3], far[3], goblin.cell, weak.cell, weak.cell, chest.cell, pile.cell, stairs.cell,
			door.cell, wall]:
		if cell == DungeonView.NO_CELL:
			continue
		await d.hover(cell)
		var image_name := Overlay.cursor_image_name(0)
		if cell == weak.cell and shown.has("attack_kill"):
			image_name = &"attack"  # The KILL hover's second frame (the tool holds the alternation on the bright one).
		shown.append(String(image_name))
		frames.append(await _cursor_frame(s, d, cell, image_name))
	# Look mode on the Goblin.
	d.ctx.hints.process_mode = Node.PROCESS_MODE_INHERIT
	d.ctx.look.begin(goblin.cell, goblin.id)
	await ShotUtil.frames(s.tree, 4)
	shown.append("look")
	frames.append(await _cursor_frame(s, d, goblin.cell, &"look"))
	d.ctx.look.end_look()
	await ShotUtil.frames(s.tree, 2)
	# Frost Bolt's aim on the Goblin, then out of range.
	await ShotUtil.press_action(s.tree, &"hotbar_2")
	if d.ctx.targeting.is_active():
		d.ctx.targeting.set_aim(goblin.cell, true)
		await ShotUtil.frames(s.tree, 4)
		shown.append(String(Overlay.cursor_image_name(0)))
		frames.append(await _cursor_frame(s, d, goblin.cell, Overlay.cursor_image_name(0)))
		var out := hero + Vector2i(9, 0)
		d.ctx.targeting.set_aim(out, true)
		await ShotUtil.frames(s.tree, 4)
		shown.append(String(Overlay.cursor_image_name(0)))
		frames.append(await _cursor_frame(s, d, out, Overlay.cursor_image_name(0)))
		d.ctx.targeting.cancel()
		await ShotUtil.frames(s.tree, 3)
	else:
		s.note("2 did not open Frost Bolt's targeting")
	# The arrow over the sidebar, and its pressed frame.
	var sidebar_spot := Vector2(s.canvas.x - 120, 200)
	shown.append("arrow")
	frames.append(await _cursor_frame_at(s, sidebar_spot, &"arrow"))
	shown.append("arrow_pressed")
	frames.append(await _cursor_frame_at(s, sidebar_spot, &"arrow_pressed"))
	s.note("cursors in order: " + ", ".join(shown))
	return _save_big(s, frames)


func s_motion_ripple(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var hero := d.hero().cell
	var floor_map := d.run.current_floor
	var wall := DungeonView.NO_CELL
	for dir: Vector2i in Dir8.ALL8:
		if wall == DungeonView.NO_CELL and not floor_map.is_walkable(hero + dir) and floor_map.is_explored(hero + dir):
			wall = hero + dir
	if wall == DungeonView.NO_CELL:
		# The hero beside a wall: the nearest free cell next to one.
		for c: Vector2i in d.free_cells(1, 4):
			for dir: Vector2i in Dir8.ALL8:
				if wall == DungeonView.NO_CELL and not floor_map.is_walkable(c + dir):
					await d.teleport(c)
					wall = c + dir
	if wall == DungeonView.NO_CELL:
		return "no wall near the hero"
	hero = d.hero().cell
	await d.wait_idle()
	await ShotUtil.seconds(s.tree, 0.3)
	var centre := d.cell_rect(hero).get_center()
	_click_cell(d, hero)
	var frames := await _record_every_at(s, 8, 2, centre)
	var ripples := d.ctx.hints.ripples()
	s.note("the hero's own cell: %d ripple(s), %d refusal(s)" % [ripples.ripples().size() if ripples != null else -1,
			d.ctx.reject_count])
	await ShotUtil.seconds(s.tree, 0.3)
	await d.wait_idle()
	_click_cell(d, wall)
	frames.append_array(await _record_every_at(s, 8, 2, centre))
	s.note("the wall at %s: %d refusal(s) in all" % [wall, d.ctx.reject_count])
	return _save_big(s, frames)


# A left click on [param cell] as WorldInput takes it (its act, then the ripple, red when it was refused). The tool's
# window lies off screen, where the root viewport reads the OS pointer instead of the events', so a real click would
# miss the cell; tests/test_click_ripple.gd proves the real click's path.
func _click_cell(d: ShotDungeon, cell: Vector2i) -> void:
	var refusals := d.ctx.reject_count
	d.ctx.world_input.act_on_cell(cell)
	d.ctx.hints.ripple(cell, d.ctx.reject_count != refusals)


func s_motion_window(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	var window := d.ctx.windows.character()
	d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
	var top := window.get_global_rect().position + Vector2(176, 104)
	var frames := await _record_every_at(s, 8, 1, top)
	await ShotUtil.seconds(s.tree, 0.2)
	window.close()
	frames.append_array(await _record_every_at(s, 8, 1, top))
	s.note("open: %d frames of the 0.08-s rise and fade; close: the 0.06-s fade and sink" % 8)
	# fix/window-close-hitch: the closing picture is a GPU copy made at the next frame's start; a second close checks
	# that it holds the window's last frame (not the frame after the window was hidden).
	d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
	await ShotUtil.seconds(s.tree, 0.2)
	var problem := await _check_ghost(s, window, func() -> void: window.close())
	if not problem.is_empty():
		return problem
	return _save_big(s, frames)


# fix/window-close-hitch: runs [param hide] (which hides [param control] through UiMotion.vanish) and checks that the
# vanish's picture, once its GPU copy is made, holds the pixels the last frame showed over the control's rect.
# "" or what is wrong. The checks read frames back from the GPU, which only the tool does.
func _check_ghost(s: ShotSession, control: Control, hide: Callable) -> String:
	await RenderingServer.frame_post_draw
	var before := s.tree.root.get_texture().get_image()
	before.convert(Image.FORMAT_RGBA8)
	hide.call()
	var ghost := UiMotion.vanish_ghost(control)
	if ghost == null:
		return "the close left no picture"
	var copy := ghost.get_node_or_null(^"Copy") as SubViewport
	if copy == null or copy.get_child_count() != 1 or not copy.get_child(0) is Sprite2D:
		return "the picture has no GPU copy"
	var region := Rect2i((copy.get_child(0) as Sprite2D).region_rect)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(ghost):
		return "the picture went before its first frame"
	var copied := ghost.texture.get_image()
	if copied == null or copied.get_size() != region.size:
		return "the picture's copy is %s, the region %s" % [copied.get_size() if copied != null else Vector2i.ZERO,
				region.size]
	copied.convert(Image.FORMAT_RGBA8)
	var expected := before.get_region(region)
	var differing := 0
	var total := 0
	for y in range(0, region.size.y, 2):
		for x in range(0, region.size.x, 2):
			total += 1
			var a := copied.get_pixel(x, y)
			var b := expected.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.02:
				differing += 1
	s.note("the closing picture: a %s GPU copy, %d of %d sampled pixels differ from the last frame" % [
			region.size, differing, total])
	if float(differing) > float(total) / 100.0:
		return "the closing picture differs from the last frame in %d of %d pixels" % [differing, total]
	return ""


func s_motion_summary(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var result := _won_daily()
	App.last_result = result
	var menu := await _open_menu_now(s)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	if screen == null or not screen.visible:
		return "the summary did not show"
	screen.play_sequence()
	if screen.bursts() != null:
		screen.bursts().clear()
		screen.bursts().set_seed(SUMMARY_SEED)
	screen.play_sequence()
	var frames := await _record_region(s, 16, 9, Rect2i(Vector2i.ZERO, s.canvas), [3, 8, 15])
	s.note("16 frames 0.15 s apart from the sequence's start; the stamp lands on the New feats row")
	var saved := _save_grid(s, frames, 4, "strip", 0.5)
	# A key ends a second play at once.
	screen.play_sequence()
	await ShotUtil.frames(s.tree, 6)
	await ShotUtil.tap_key(s.tree, KEY_SHIFT)
	await ShotUtil.frames(s.tree, 2)
	if screen.is_playing():
		return "a key did not end the sequence"
	return saved


func s_motion_boot(s: ShotSession) -> String:
	var menu := await s.open_menu()
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	if home == null:
		return "no home screen"
	home.slide_in_buttons()
	var frames := await _record_region(s, 12, 2, COLUMN)
	s.note("the column's buttons from 6 px left, 0.03 s apart (the session's first boot)")
	return _save_grid(s, frames, 6, "strip")


func s_motion_crossfade(s: ShotSession) -> String:
	var menu := await s.open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	var frames := await _record_region(s, 9, 1, Rect2i(Vector2i.ZERO, s.canvas))
	await ShotUtil.seconds(s.tree, 0.2)
	# fix/window-close-hitch: the old screen's picture holds its last frame.
	var characters := menu.screen_node(MainMenu.SCREEN_CHARACTERS)
	var problem := await _check_ghost(s, characters,
			func() -> void: menu.show_screen(MainMenu.SCREEN_HOME))
	if not problem.is_empty():
		return problem
	return _save_grid(s, frames, 3, "strip", 0.5)


func s_motion_banner(s: ShotSession) -> String:
	var d := await s.dungeon(1.0)
	if d == null:
		return s.failure
	var banner := d.ctx.hud.floor_banner()
	if banner == null:
		return "no floor banner"
	banner.show_floor(d.run)
	var rect := Rect2i(banner.get_global_rect()).grow(8)
	var frames := await _record_region(s, 8, 3, rect)
	return _save_grid(s, frames, 2, "strip")


# --- Helpers ---------------------------------------------------------------------------------------------------------


# The menu opened at once (ShotSession.open_menu waits out the fades, and the summary's sequence with them).
func _open_menu_now(s: ShotSession) -> MainMenu:
	var packed := load(ShotSession.MENU_PATH) as PackedScene
	var menu := packed.instantiate() as MainMenu
	s.clock = ShotClock.new()
	menu.clock = s.clock
	menu.run_starter = func(selection: RunSelection) -> void: s.started.append(selection)
	menu.quit_handler = func() -> void: pass
	menu.folder_opener = func(_folder: String) -> void: pass
	s.stage.add_child(menu)
	await ShotUtil.frames(s.tree, 2)
	return menu


# A first visit's leave of the fixture's daily with two new feats (a won daily: confetti, a stamp).
func _won_daily() -> RunResult:
	var result := RunResult.new()
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.profile_name = ShotFixture.HERO
	result.dungeon_name = "Basic Ruins"
	result.kind = Enums.DungeonKind.DAILY
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 214
	result.kills = 11
	result.xp_gained = 1980
	result.levels_gained = 2
	result.start_level = 3
	result.end_level = 5
	result.leave_xp = 500
	result.run_seed = 20261023
	result.date_text = "2026-10-23"
	result.from_network = true
	result.xp_multiplier = 10.0
	result.feats = PackedStringArray(["feat.survivor", "feat.swift"])
	var sword := DB.item(&"it.longsword")
	var gold := DB.item(&"item.gold")
	result.found_items.append({"def": sword, "count": 1})
	result.found_items.append({"def": gold, "count": 84})
	result.items_found.assign([sword.display_name, gold.display_name + " ×84"])
	return result


# One BIG crop round [param cell] with the cursor [param image_name] pasted at the cell's middle.
func _cursor_frame(s: ShotSession, d: ShotDungeon, cell: Vector2i, image_name: StringName) -> Image:
	return await _cursor_frame_at(s, d.cell_rect(cell).get_center(), image_name)


# One BIG crop round [param spot] (canvas pixels) with the cursor [param image_name] pasted there, its hotspot on it.
func _cursor_frame_at(s: ShotSession, spot: Vector2, image_name: StringName) -> Image:
	await RenderingServer.frame_post_draw
	var image := s.tree.root.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	var factor := maxi(1, s.factor)
	var cursor := UiCursors.image_for(image_name, factor)
	if cursor != null:
		var at := Vector2i(spot.floor()) * factor - Vector2i(UiCursors.hotspot_for(image_name, factor))
		image.blend_rect(cursor, Rect2i(Vector2i.ZERO, cursor.get_size()), at)
	return _crop_big(image, spot, factor)


# [param count] frames, one every [param every] frames, of the canvas rect [param rect] at canvas pixels; the frames
# listed in [param whole] are also saved whole as <state>_fNN.png.
func _record_region(s: ShotSession, count: int, every: int, rect: Rect2i, whole: Array = []) -> Array[Image]:
	var frames: Array[Image] = []
	var factor := maxi(1, s.factor)
	for i in count:
		for _skip in maxi(every - 1, 0):
			await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := s.tree.root.get_texture().get_image()
		var region := Rect2i(rect.position * factor, rect.size * factor).intersection(
				Rect2i(Vector2i.ZERO, image.get_size()))
		var piece := image.get_region(region)
		if factor > 1:
			piece.resize(maxi(1, floori(region.size.x / float(factor))), maxi(1, floori(region.size.y / float(factor))),
					Image.INTERPOLATE_NEAREST)
		piece.convert(Image.FORMAT_RGBA8)
		if whole.has(i) and not s.out_dir.is_empty():
			piece.save_png(s.out_dir.path_join("%s_f%02d.png" % [s.state_id, i]))
		frames.append(piece)
	return frames


# Tiles [param frames] into <out>/<state>_<suffix>.png, [param columns] a row, each scaled by [param scale] (nearest);
# "" or what went wrong.
func _save_grid(s: ShotSession, frames: Array[Image], columns: int, suffix: String, scale: float = 1.0) -> String:
	if frames.is_empty():
		return "no frame recorded"
	if s.out_dir.is_empty():
		return ""
	var cell := Vector2i((Vector2(frames[0].get_size()) * scale).round())
	var rows := ceili(frames.size() / float(columns))
	var strip := Image.create_empty(columns * (cell.x + GAP) - GAP, rows * (cell.y + GAP) - GAP, false,
			Image.FORMAT_RGBA8)
	strip.fill(Color(1.0, 0.0, 1.0))
	for i in frames.size():
		var frame := frames[i].duplicate() as Image
		if frame.get_size() != cell:
			frame.resize(cell.x, cell.y, Image.INTERPOLATE_NEAREST)
		var at := Vector2i((i % columns) * (cell.x + GAP), floori(i / float(columns)) * (cell.y + GAP))
		strip.blit_rect(frame, Rect2i(Vector2i.ZERO, cell), at)
	var error := strip.save_png(s.out_dir.path_join("%s_%s.png" % [s.state_id, suffix]))
	return "" if error == OK else "could not write the strip (%s)" % error_string(error)
