extends "res://tools/screenshot/feel_states.gd"
## The light's and the shaders' captures (milestone 20 step 5; DECISIONS JU12, JU13, JU17; ARCHITECTURE §39.1 M17,
## §39.6; UI_DESIGN 32.7) for the screenshot tool, built as step 3's FeelStates (whose strip helpers it inherits).
##
## Stills (the tool's own capture of the state's last frame, <state>_960x540.png): the torchlight at each setting
## value on the daily's floor, and in eight biomes from the darkest tint to the brightest, the Orcish Mines with their
## wall torches among them (setup outside the rules: every region of the floor redrawn as the biome, as dungeon_states's
## run_biome_* redraws its default one), the darkest biome at each setting; the status tints, the sneak pattern. The
## hero starts each state in the middle of the floor's largest room. Strips (<state>_strip.png, BIG crops,
## BIG_COLUMNS a row, each state's own frame step; run windowed with --fixed-fps 60 before the "--"): the torches'
## flicker, the casts' light, the fog's edge as the hero walks, the hit
## flashes in element colours, a blink and a despawn by the dissolve, the floor curtain's wipe, a pile's and the bag's
## glints, the logo's shine. perf_light times frames with the light on and off over a busy scene (run it without
## --fixed-fps, so the frames are real).
##
## The tool holds the flicker, the glints and the shine still (UiMotion.motion_held); the states whose subject is
## that motion let it move for their own frames and hold it again after.

## A Rare ring and a Legendary amulet for the piles and the bag.
const RARE_ITEM := &"it.amethyst_ring_of_vitality"
const LEGENDARY_ITEM := &"it.amulet_of_bloodlust"
## How long perf_light times each run, in seconds.
const PERF_SECONDS := 3.0
## The strips' crop, canvas pixels (the light reaches 5 cells), and frames per strip row.
const BIG := Vector2i(352, 224)
const BIG_COLUMNS := 4
## The biome stills, darkest tint to brightest, with the Orcish Mines' torches.
const BIOMES := {
	"light_catacombs": &"biome.catacombs",
	"light_mire": &"biome.mire",
	"light_crypt": &"biome.crypt",
	"light_ice": &"biome.ice",
	"light_lair": &"biome.lair",
	"light_volcano": &"biome.volcano",
	"light_orc": &"biome.orc",
	"light_temple": &"biome.temple",
}


## The states, in capture order.
func registry() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "light_full", "about": "Light: Full on the daily's floor (the hero's light, a Goblin and piles at its "
				+ "edge, the stairs' glow, the edge shade)", "method": "s_light_full"},
		{"id": "light_soft", "about": "Light: Soft on the same scene (nothing in view darkened)", "method": "s_light_soft"},
		{"id": "light_off", "about": "Light: Off on the same scene (the map as before)", "method": "s_light_off"},
	]
	for id: String in BIOMES:
		out.append({"id": id, "about": "Light: Full in %s" % BIOMES[id], "method": "s_" + id})
	out.append_array([
		{"id": "light_catacombs_soft", "about": "Light: Soft in the darkest biome", "method": "s_light_catacombs_soft"},
		{"id": "light_catacombs_off", "about": "Light: Off in the darkest biome", "method": "s_light_catacombs_off"},
		{"id": "light_torches", "about": "Light: the Orcish Mines' wall torches flickering (strip)",
				"method": "s_light_torches"},
		{"id": "light_casts", "about": "Light: a fire cast and its area, a lightning hit, a holy hit (strip)",
				"method": "s_light_casts"},
		{"id": "light_fog", "about": "Light: the hero walks; the light follows the fog's cross-fade (strip)",
				"method": "s_light_fog"},
		{"id": "shader_status", "about": "Shaders: Goblins poisoned, burning, frozen and stunned (status tints)",
				"method": "s_shader_status"},
		{"id": "shader_sneak", "about": "Shaders: the sneaking hero through the 50 % Bayer pattern",
				"method": "s_shader_sneak"},
		{"id": "shader_flashes", "about": "Shaders: hits of fire, cold, poison and holy flash in their colours (strip)",
				"method": "s_shader_flashes"},
		{"id": "shader_blink", "about": "Shaders: a blink out and in and a despawn by the dissolve (strip)",
				"method": "s_shader_blink"},
		{"id": "shader_wipe", "about": "Shaders: the floor curtain's dithered wipe out of the hero and back (strip)",
				"method": "s_shader_wipe"},
		{"id": "shader_pile_glint", "about": "Shaders: a Rare and a Legendary pile glinting (strip)",
				"method": "s_shader_pile_glint"},
		{"id": "shader_bag_glint", "about": "Shaders: the bag's Rare and Legendary icons glinting (strip)",
				"method": "s_shader_bag_glint"},
		{"id": "shader_logo", "about": "Shaders: the logo's shine on the main menu (strip)", "method": "s_shader_logo"},
		{"id": "perf_light", "about": "Light: frame times with the light on and off over a busy scene (run without "
				+ "--fixed-fps)", "method": "s_perf_light"},
	])
	return out


func s_light_full(s: ShotSession) -> String:
	return await _scene(s, Settings.LIGHT_FULL)


func s_light_soft(s: ShotSession) -> String:
	return await _scene(s, Settings.LIGHT_SOFT)


func s_light_off(s: ShotSession) -> String:
	return await _scene(s, Settings.LIGHT_OFF)


func s_light_catacombs(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_catacombs"])


func s_light_catacombs_soft(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_catacombs"], Settings.LIGHT_SOFT)


func s_light_catacombs_off(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_catacombs"], Settings.LIGHT_OFF)


func s_light_mire(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_mire"])


func s_light_crypt(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_crypt"])


func s_light_ice(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_ice"])


func s_light_lair(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_lair"])


func s_light_volcano(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_volcano"])


func s_light_orc(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_orc"])


func s_light_temple(s: ShotSession) -> String:
	return await _biome(s, BIOMES["light_temple"])


func s_light_torches(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	if not await _redraw_as(d, &"biome.orc"):
		return "the floor could not be drawn as the Orcish Mines"
	var torches := d.ctx.world.terrain().torch_cells()
	if torches.is_empty():
		return "no wall torch on the floor drawn as the Orcish Mines"
	# The torch nearest the hero that a free cell two or three cells in front of it sees (a torch lights its own room).
	var from := d.hero().cell
	torches.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Dir8.chebyshev(a, from) < Dir8.chebyshev(b, from))
	var torch := DungeonView.NO_CELL
	for c: Vector2i in torches.slice(0, 12):
		var near := DungeonView.NO_CELL
		for y in range(c.y - 3, c.y + 4):
			for x in range(c.x - 3, c.x + 4):
				var spot := Vector2i(x, y)
				if Dir8.chebyshev(spot, c) >= 2 and d.run.current_floor.in_bounds(spot) \
						and d.run.current_floor.is_free(spot) and LineOfSight.visible(d.run.current_floor, spot, c):
					near = spot
					break
			if near != DungeonView.NO_CELL:
				break
		if near != DungeonView.NO_CELL:
			await d.teleport(near)
			if d.run.current_floor.is_visible(c):
				torch = c
				break
	if torch == DungeonView.NO_CELL:
		return "no torch seen from a free cell in front of it"
	UiMotion.motion_held = false
	d.ctx.world.light().set_still(false)
	var frames := await _record_every(s, 24, 3, torch, [0, 23])
	UiMotion.motion_held = true
	s.note("%d torches on the floor; the torch at %s, the hero at %s; %s; the state's own capture is the same "
			% [torches.size(), torch, d.hero().cell, _light_note(d)] + "frame with the light Off (compare _f00)")
	s.set_setting(Settings.LIGHT, Settings.LIGHT_OFF)
	await ShotUtil.frames(s.tree, 3)
	return _save_big(s, frames)


func s_light_casts(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var hero := d.hero()
	var cells := d.free_cells(3, 4)
	if cells.size() < 3:
		return "not enough free cells 3-4 cells from the hero"
	var victims: Array[Entity] = []
	for c: Vector2i in [cells[0], cells[cells.size() >> 1], cells[cells.size() - 1]]:
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			victims.append(goblin)
	if victims.size() < 3:
		return "no Goblins"
	var cast := VisualEvent.cast(hero.id, hero.cell, victims[0].cell, &"skill.fireball")
	cast.element = &"fire"
	var area: Array[Vector2i] = []
	for dir: Vector2i in Dir8.ALL8:
		area.append(victims[0].cell + dir)
	area.append(victims[0].cell)
	var impact := VisualEvent.impact(hero.id, &"skill.fireball", area)
	impact.element = &"fire"
	var zap := VisualEvent.shake(victims[1].id, hero.cell, victims[1].cell, false)
	zap.target_id = hero.id
	zap.element = &"lightning"
	var smite := VisualEvent.shake(victims[2].id, hero.cell, victims[2].cell, false)
	smite.target_id = hero.id
	smite.element = &"holy"
	d.ctx.replay.play(_batch(hero.id, [cast, impact, zap, smite]))
	var frames := await _record_every(s, 16, 2, hero.cell, [2, 6])
	s.note(_light_note(d))
	return _save_big(s, frames)


func s_light_fog(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var start := d.hero().cell
	var frames: Array[Image] = []
	for _step in 3:
		var cells := d.free_cells(1, 1)
		var best := DungeonView.NO_CELL
		for c: Vector2i in cells:
			if best == DungeonView.NO_CELL or (c - start).length_squared() > (best - start).length_squared():
				best = c
		if best == DungeonView.NO_CELL:
			break
		await ShotUtil.press_action(s.tree, d.move_action_toward(best))
		frames.append_array(await _record_every(s, 6, 2, start))
		await d.wait_idle(2.0)
	return _save_big(s, frames)


func s_shader_status(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	var ids: Array[StringName] = [&"cond.poisoned", &"cond.burn", &"cond.frozen", &"cond.stunned"]
	if cells.size() < ids.size():
		return "not enough free cells beside the hero"
	var goblins: Array[Entity] = []
	for i in ids.size():
		var goblin := await d.spawn(GOBLIN, cells[i])
		if goblin != null:
			goblins.append(goblin)
	await ShotUtil.frames(s.tree, 2)
	for i in goblins.size():
		var view := d.ctx.world.view_of(goblins[i].id)
		if view != null:
			view.set_conditions([ids[i]] as Array[StringName])
	await ShotUtil.frames(s.tree, 3)
	return ""


func s_shader_sneak(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	d.run.set_sneaking(true)
	await ShotUtil.frames(s.tree, 3)
	return ""


func s_shader_flashes(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var hero := d.hero()
	var elements: Array[StringName] = [&"fire", &"cold", &"poison", &"holy"]
	var victims: Array[Entity] = []
	for c: Vector2i in d.free_cells(1, 1):
		if victims.size() >= elements.size():
			break
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			victims.append(goblin)
	if victims.size() < elements.size():
		return "not enough free cells beside the hero"
	var events: Array[VisualEvent] = []
	for i in elements.size():
		var hit := VisualEvent.shake(victims[i].id, hero.cell, victims[i].cell, false)
		hit.target_id = hero.id
		hit.element = elements[i]
		events.append(hit)
		events.append(VisualEvent.flash(victims[i].id, Color.WHITE))
	d.ctx.replay.play(_batch(hero.id, events))
	var frames := await _record_every(s, 12, 1, hero.cell, [1])
	return _save_big(s, frames)


func s_shader_blink(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var hero := d.hero()
	var cells := d.free_cells(1, 2)
	if cells.size() < 3:
		return "not enough free cells near the hero"
	var blinker := await d.spawn(GOBLIN, cells[0])
	var pile := await d.spawn(&"prop.pile", cells[1])
	if blinker == null or pile == null:
		return "no Goblin or pile"
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(RARE_ITEM), 1))
	await d.flush()
	var away := cells[2]
	var blink := VisualEvent.teleport(blinker.id, blinker.cell, away)
	var gone := VisualEvent.despawn(pile.id, pile.cell)
	d.ctx.replay.play(_batch(hero.id, [blink, gone]))
	var frames := await _record_every(s, 12, 2, hero.cell, [2])
	return _save_big(s, frames)


func s_shader_wipe(s: ShotSession) -> String:
	# The prompt shows whatever loot the hero has seen (the room in the middle of the floor may show none).
	s.set_setting(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		return "no stairs on floor 1"
	await d.teleport(stairs.cell)
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 1.0):
		return "> on the stairs did not open the descend prompt"
	await ShotUtil.seconds(s.tree, 0.35)
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, true))
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, false))
	var frames := await _record_every(s, 28, 2, stairs.cell, [9, 11, 13, 16, 18, 20])
	return _save_big(s, frames)


func s_shader_pile_glint(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.size() < 2:
		return "not enough free cells beside the hero"
	for i in 2:
		var pile := await d.spawn(&"prop.pile", cells[i])
		if pile == null:
			return "no pile"
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(RARE_ITEM if i == 0 else LEGENDARY_ITEM), 1))
	await d.flush()
	UiMotion.motion_held = false
	var frames := await _record_every(s, 32, 6, d.hero().cell)
	UiMotion.motion_held = true
	s.note("glinting piles: %s" % d.ctx.world.pile_glints())
	return _save_big(s, frames)


func s_shader_bag_glint(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	d.run.player.inventory.add(DB.item(LEGENDARY_ITEM), 1)
	d.run.player.inventory.add(DB.item(RARE_ITEM), 1)
	await ShotUtil.press_action(s.tree, &"toggle_bag")
	var window := d.ctx.windows.character()
	if not await ShotUtil.until(s.tree, func() -> bool: return window.visible, 1.0):
		return "i did not open the bag"
	await ShotUtil.seconds(s.tree, 0.3)
	UiMotion.motion_held = false
	var grid := window.bag_tab().grid()
	var centre := ShotUtil.centre_of(grid)
	var frames := await _record_every_at(s, 32, 6, centre)
	UiMotion.motion_held = true
	return _save_big(s, frames)


func s_shader_logo(s: ShotSession) -> String:
	s.hall_moving = true
	var menu := await s.open_menu()
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	if home == null:
		return "no home screen"
	UiMotion.motion_held = false
	home.hall().set_still(false)
	var logo := home.part_rect(&"logo")
	var frames: Array[Image] = []
	# Wait for the start of a shine (every 8 s), then record it.
	await ShotUtil.until(s.tree, func() -> bool: return home.logo_shine() >= 0.0 and home.logo_shine() < 0.2, 9.0)
	frames = await _record_every_at(s, 18, 3, home.get_global_rect().position + logo.get_center())
	UiMotion.motion_held = true
	home.hall().set_still(true)
	return _save_big(s, frames)


func s_perf_light(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	if not await _redraw_as(d, &"biome.orc"):
		return "the floor could not be drawn as the Orcish Mines"
	var world := d.ctx.world
	var hero := d.hero()
	# A busy scene: a dozen Goblins round the hero and fire flashes kept going, so the 16 lights are all in use.
	var spawned := 0
	for c: Vector2i in d.free_cells(1, 4):
		if spawned >= 12:
			break
		if await d.spawn(GOBLIN, c) != null:
			spawned += 1
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	var capped := await _perf_run(s, world, hero, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lit := await _perf_run(s, world, hero, true)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_OFF)
	await ShotUtil.frames(s.tree, 3)
	var dark := await _perf_run(s, world, hero, false)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_FULL)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	s.note("%d Goblins; at 60 fps with vsync, light on: %s" % [spawned, capped])
	s.note("unlimited, light on: %s" % lit)
	s.note("unlimited, light off: %s" % dark)
	return ""


# --- Helpers ---------------------------------------------------------------------------------------------------------


# The daily at [param speed] (Instant for stills), the banner gone, the Light at [param level].
func _light_start(s: ShotSession, level: int, speed: float = 0.0) -> ShotDungeon:
	s.set_setting(Settings.LIGHT, level)
	var d := await s.dungeon(speed)
	if d == null:
		return null
	await d.wait_banner_gone()
	s.blink_period = 0.0
	# The daily starts in a corner of its floor: the hero goes to the middle of the largest room, so the light shows
	# whole round it.
	var dfloor := d.run.current_floor
	var best := -1
	for i in range(1, dfloor.rooms.size()):
		if best < 0 or dfloor.rooms[i].get_area() > dfloor.rooms[best].get_area():
			best = i
	if best >= 0:
		var spot := _free_near(d, RawMap.room_center(dfloor.rooms[best]), 3)
		if spot != DungeonView.NO_CELL:
			await d.teleport(spot)
	return d


# The light at [param level] on the daily's floor: the hero in the floor's largest room, a Goblin 5 cells away (the
# light's edge), a Rare pile 3 cells away.
func _scene(s: ShotSession, level: int) -> String:
	var d := await _light_start(s, level)
	if d == null:
		return s.failure
	await _dress(s, d)
	s.note(_light_note(d))
	return ""


# The floor drawn as [param biome_id] at the Full light, dressed as _scene.
func _biome(s: ShotSession, biome_id: StringName, level: int = Settings.LIGHT_FULL) -> String:
	var d := await _light_start(s, level)
	if d == null:
		return s.failure
	if not await _redraw_as(d, biome_id):
		return "no biome %s" % biome_id
	await _dress(s, d)
	s.note("%s tint %s; %s" % [biome_id, d.run.current_floor.biomes[0].ambient_tint, _light_note(d)])
	return ""


# A Goblin at the hero's light's edge and a Rare pile inside it.
func _dress(s: ShotSession, d: ShotDungeon) -> void:
	var far := d.free_cells(5, 5)
	if not far.is_empty():
		await d.spawn(GOBLIN, far[far.size() >> 1])
	var mid := d.free_cells(3, 3)
	if not mid.is_empty():
		var pile := await d.spawn(&"prop.pile", mid[0])
		if pile != null:
			pile.pile.clear()
			pile.pile.append(ItemStack.new(DB.item(RARE_ITEM), 1))
			await d.flush()
	await ShotUtil.frames(s.tree, 4)


# Redraws the started floor as [param biome_id] (dungeon_states's _in_biome: only the default biome changes).
func _redraw_as(d: ShotDungeon, biome_id: StringName) -> bool:
	var biome := DB.get_def(biome_id) as BiomeDef
	var dfloor := d.run.current_floor
	if biome == null or dfloor.biomes.is_empty():
		return false
	# Every region of the floor, not only the default one: the whole floor wears the biome.
	for i in dfloor.biomes.size():
		dfloor.biomes[i] = biome
	d.ctx.world.redraw_terrain(dfloor)
	d.ctx.world.apply_biome_tint()
	for view: EntityView in d.ctx.world.views():
		var look := DungeonView.biome_look(d.run.registry.find_any(view.entity_id), dfloor)
		if look != null:
			view.set_base_look(look)
	await ShotUtil.frames(d.tree, 2)
	return true


# The free cell nearest [param cell] within [param reach] (Chebyshev), or NO_CELL.
func _free_near(d: ShotDungeon, cell: Vector2i, reach: int) -> Vector2i:
	var dfloor := d.run.current_floor
	var best := DungeonView.NO_CELL
	for y in range(cell.y - reach, cell.y + reach + 1):
		for x in range(cell.x - reach, cell.x + reach + 1):
			var c := Vector2i(x, y)
			if not dfloor.in_bounds(c) or not dfloor.is_free(c):
				continue
			if best == DungeonView.NO_CELL or Dir8.chebyshev(c, cell) < Dir8.chebyshev(best, cell):
				best = c
	return best


# What the light holds now: its level, ambient and lights by kind.
func _light_note(d: ShotDungeon) -> String:
	var light := d.ctx.world.light()
	var kinds := {}
	for entry: Dictionary in light.lights():
		kinds[entry["kind"]] = int(kinds.get(entry["kind"], 0)) + 1
	return "light level %d, ambient %.2f, %d lights %s" % [light.light_level(), light.ambient(),
			light.lights().size(), kinds]


# [param count] frames, one every [param every] frames, cropped round [param cell].
func _record_every(s: ShotSession, count: int, every: int, cell: Vector2i, whole: Array = []) -> Array[Image]:
	var centre := Vector2(s.canvas) / 2.0
	var nodes := s.tree.root.find_children("*", "DungeonView", true, false)
	if not nodes.is_empty():
		centre = (nodes[0] as DungeonView).cell_canvas_rect(cell).get_center()
	return await _record_every_at(s, count, every, centre, whole)


# [param count] frames, one every [param every] frames, cropped round [param centre] (canvas pixels).
func _record_every_at(s: ShotSession, count: int, every: int, centre: Vector2, whole: Array = []) -> Array[Image]:
	var frames: Array[Image] = []
	var factor := maxi(1, s.factor)
	for i in count:
		for _skip in maxi(every - 1, 0):
			await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := s.tree.root.get_texture().get_image()
		if whole.has(i) and not s.out_dir.is_empty():
			var full := image.duplicate() as Image
			if factor > 1:
				full.resize(floori(image.get_width() / float(factor)), floori(image.get_height() / float(factor)),
						Image.INTERPOLATE_NEAREST)
			full.save_png(s.out_dir.path_join("%s_f%02d.png" % [s.state_id, i]))
		frames.append(_crop_big(image, centre, factor))
	return frames


# The BIG canvas pixels of [param image] (window pixels, [param factor] per canvas pixel) round [param centre]: the
# light reaches 5 cells, wider than FeelStates' crop.
static func _crop_big(image: Image, centre: Vector2, factor: int) -> Image:
	var top_left := (centre - Vector2(BIG) / 2.0).round()
	var region := Rect2i(Vector2i(top_left) * factor, BIG * factor)
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x < factor or region.size.y < factor:
		region = Rect2i(Vector2i.ZERO, BIG * factor).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var piece := image.get_region(region)
	if factor > 1:
		piece.resize(maxi(1, floori(region.size.x / float(factor))), maxi(1, floori(region.size.y / float(factor))),
				Image.INTERPOLATE_NEAREST)
	return piece


# Tiles [param frames] (BIG crops) into <out>/<state>_strip.png, BIG_COLUMNS a row; "" or what went wrong.
func _save_big(s: ShotSession, frames: Array[Image]) -> String:
	if frames.is_empty():
		return "no frame recorded"
	if s.out_dir.is_empty():
		return ""
	var rows := ceili(frames.size() / float(BIG_COLUMNS))
	var extent := Vector2i(BIG_COLUMNS * (BIG.x + GAP) - GAP, rows * (BIG.y + GAP) - GAP)
	var strip := Image.create_empty(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	strip.fill(Color(1.0, 0.0, 1.0))
	for i in frames.size():
		var frame := frames[i]
		frame.convert(Image.FORMAT_RGBA8)
		var at := Vector2i((i % BIG_COLUMNS) * (BIG.x + GAP), floori(i / float(BIG_COLUMNS)) * (BIG.y + GAP))
		strip.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), at)
	var error := strip.save_png(s.out_dir.path_join("%s_strip.png" % s.state_id))
	return "" if error == OK else "could not write the strip (%s)" % error_string(error)


# One timed run of PERF_SECONDS: with [param flashes] a fire flash is kept going round the hero every few frames.
func _perf_run(_s: ShotSession, world: DungeonView, hero: Entity, flashes: bool) -> String:
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var frame_times: Array[float] = []
	var update_times: Array[float] = []
	var turn := 0
	var peak := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < PERF_SECONDS:
		# Fifteen flashes three cells apart, renewed before they run out: with the hero's light and the torches, the
		# field always holds its 16 lights (the worst case).
		if flashes and turn % 10 == 0:
			for dy: int in [-3, 0, 3]:
				for dx: int in [-6, -3, 0, 3, 6]:
					world.flash_light(hero.cell + Vector2i(dx, dy), &"fire", 2.0, 0.25)
		turn += 1
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		var before := Time.get_ticks_usec()
		var sources := world.light_sources()
		world.light().set_lights(WorldLight.nearest(sources, world.light_centre()))
		update_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		peak = maxi(peak, world.light().lights().size())
	frame_times.sort()
	update_times.sort()
	var n := frame_times.size()
	if n == 0:
		return "no frame measured"
	var mean := 0.0
	for t: float in frame_times:
		mean += t
	mean /= n
	var high := mini(n - 1, int(n * 0.95))
	return ("%d frames (%.0f fps), up to %d lights; frame ms mean %.2f, median %.2f, p95 %.2f, max %.2f; "
			% [n, n / PERF_SECONDS, peak, mean, frame_times[n >> 1], frame_times[high], frame_times[n - 1]]
			+ "light feed ms median %.3f, p95 %.3f" % [update_times[n >> 1], update_times[high]])
