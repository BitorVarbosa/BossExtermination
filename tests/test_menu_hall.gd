extends MenusTestCase
## The main menu's hall (milestone 18 step 4; DECISIONS SK12, SK13; ARCHITECTURE §38.5; UI_DESIGN 31.6): it builds for
## every biome at 800×450, 960×540 and 1280×540 with and without a character, the same day key draws the same cells,
## the reference composition and its light sit where 31.6 puts them and follow the menu's columns on other canvases,
## the party stands below the stairs, today's biome is the daily's first floor's, set_still (Reduce flashing) stops
## every animation, and the home screen feeds it without changing its own layout, focus or the save.

const HALL_SCENE := preload("res://scenes/menu/menu_hall.tscn")
## The menu's columns (HomeScreen.layout) on the canvases the hall is checked at: [canvas, left, right].
const CANVASES: Array = [
	[Vector2i(800, 450), Rect2i(32, 100, 260, 316), Rect2i(408, 124, 360, 287)],
	[Vector2i(960, 540), Rect2i(48, 140, 260, 330), Rect2i(552, 140, 360, 363)],
	[Vector2i(1280, 540), Rect2i(208, 140, 260, 330), Rect2i(712, 140, 360, 363)],
]

var _halls: Array[MenuHall] = []
var _saved_still: Variant = null


func before_each() -> void:
	await super()
	_saved_still = Settings.get_value(Settings.REDUCE_FLASHING)


func after_each() -> void:
	for hall: MenuHall in _halls:
		if is_instance_valid(hall):
			hall.queue_free()
	_halls.clear()
	Settings.set_value(Settings.REDUCE_FLASHING, _saved_still)
	await super()


func test_the_hall_builds_for_every_biome_at_every_canvas() -> void:
	var biomes := DB.all(&"BiomeDef")
	assert_true(biomes.size() >= 26, "every biome of the content (%d)" % biomes.size())
	var hero := _hero()
	var members := _members(2)
	for entry: Array in CANVASES:
		var canvas: Vector2i = entry[0]
		var left: Rect2i = entry[1]
		var right: Rect2i = entry[2]
		var hall := await _hall(canvas, left, right)
		for biome_def: Variant in biomes:
			var biome := biome_def as BiomeDef
			for with_hero: bool in [false, true]:
				var what := "%s at %s %s" % [biome.id, canvas, "with a hero" if with_hero else "alone"]
				hall.show_day(biome, "2026-11-05", hero if with_hero else null, members)
				_assert_covers(hall, canvas, what)
				var stairs := hall.stairs_rect()
				assert_eq(stairs.size, Vector2(32, 32), what + ": the stairs are drawn")
				assert_true(Rect2(Vector2.ZERO, Vector2(canvas)).encloses(stairs), what + ": inside the canvas")
				assert_true(stairs.position.x >= left.end.x and stairs.end.x <= right.position.x,
						what + ": the stairs in the gap between the columns")
				var dolls := hall.dolls()
				assert_eq(dolls.size(), 3 if with_hero else 0, what + ": the hero and two members, or nobody")
				for doll: DollView in dolls:
					var rect := Rect2(doll.position, doll.size)
					assert_true(rect.position.x >= left.end.x and rect.end.x <= right.position.x,
							what + ": %s stands in the gap" % doll.name)
					assert_true(Rect2(Vector2.ZERO, Vector2(canvas)).encloses(rect), what + ": and on the canvas")
					assert_true(doll.use_parent_material, what + ": lit by the hall's light")


func test_the_reference_composition_and_its_light() -> void:
	# UI_DESIGN 31.6: 30 × 17 cells from (0, −2), the stairs at cell (14, 8) = x 448 to 480, y 254 to 286.
	var ruins := DB.get_def(&"biome.ruins") as BiomeDef
	var hall := await _hall(Vector2i(960, 540), CANVASES[1][1], CANVASES[1][2])
	hall.show_day(ruins, "2026-10-23", _hero(), _members(2))
	assert_eq(hall.origin(), Vector2i(0, -2))
	assert_eq(hall.centre_x(), 464, "34 px right of the gap's middle (308 to 552)")
	assert_eq(hall.stairs_rect(), Rect2(448, 254, 32, 32))
	var dolls := hall.dolls()
	assert_eq(dolls[0].position, Vector2(448, 286), "the hero just below the stairs")
	assert_eq(dolls[1].position, Vector2(416, 318), "the first member down and to the left")
	assert_eq(dolls[2].position, Vector2(480, 318), "the second down and to the right")
	assert_eq(MenuHall.layout_char(Vector2i(10, 2)), "T", "a torch on the north wall")
	assert_eq(MenuHall.layout_char(Vector2i(-5, 8)), ".", "the corridors run on west")
	assert_eq(MenuHall.layout_char(Vector2i(40, 7)), ".", "and east")
	assert_eq(MenuHall.layout_char(Vector2i(14, 30)), ".", "the south exit runs on")
	assert_eq(MenuHall.layout_char(Vector2i(5, 30)), "#")
	assert_eq(MenuHall.layout_char(Vector2i(14, -3)), "#")
	var material := hall.light_material()
	var shapes: PackedVector4Array = material.get_shader_parameter(&"light_shape")
	var tints: PackedVector4Array = material.get_shader_parameter(&"light_tint")
	assert_eq(shapes.size(), 5)
	assert_eq(shapes[0], Vector4(336, 76, 200, 1.6), "the left torch")
	assert_eq(shapes[1], Vector4(464, 76, 190, 1.6), "the middle torch, smaller")
	assert_eq(shapes[2], Vector4(592, 76, 200, 1.6), "the right torch")
	assert_eq(shapes[3], Vector4(464, 290, 330, 1.15), "the fill")
	assert_eq(shapes[4], Vector4(464, 270, 130, 2.0), "the stairs' glow, squared")
	hall.set_still(true)
	tints = material.get_shader_parameter(&"light_tint")
	assert_true(tints[0].is_equal_approx(Vector4(1.7, 1.7 * 0.62, 1.7 * 0.32, 1.0)), "a torch at 1.7")
	assert_true(tints[1].is_equal_approx(Vector4(1.4, 1.4 * 0.62, 1.4 * 0.32, 1.0)), "the middle one at 1.4")
	var fill := MenuHall.FILL_COLOUR * ruins.ambient_tint * 0.95
	assert_true(tints[3].is_equal_approx(Vector4(fill.r, fill.g, fill.b, 1.25)), "the fill × the tint, flattened")
	assert_true(tints[4].is_equal_approx(Vector4(0.62 * 1.6, 0.5 * 1.6, 1.6, 1.0)), "the violet glow")
	var ambient := MenuHall.AMBIENT * ruins.ambient_tint
	assert_eq(material.get_shader_parameter(&"ambient"), Vector3(ambient.r, ambient.g, ambient.b))
	assert_eq(material.get_shader_parameter(&"band_top"), 1.5, "7 bands from 0 to 1.5")
	assert_eq(material.get_shader_parameter(&"veil_x"), 464.0)
	assert_eq(material.get_shader_parameter(&"veil_near"), 130.0)
	assert_eq(material.get_shader_parameter(&"veil_far"), 330.0)
	assert_eq(material.get_shader_parameter(&"veil_max"), 0.6)
	assert_eq(material.shader, MenuHall.LIGHT_SHADER)
	# A taller and wider canvas: the composition (and every light) follows the menu's block and the vertical centre.
	var wide := await _hall(Vector2i(1280, 720), Rect2i(208, 230, 260, 330), Rect2i(712, 230, 360, 363))
	wide.show_day(ruins, "2026-10-23", null, [])
	assert_eq(wide.origin(), Vector2i(160, 88))
	assert_eq(wide.stairs_rect(), Rect2(608, 344, 32, 32))
	var moved: PackedVector4Array = wide.light_material().get_shader_parameter(&"light_shape")
	assert_eq(moved[0], Vector4(496, 166, 200, 1.6))
	assert_eq(wide.light_material().get_shader_parameter(&"veil_x"), 624.0)
	# A compact canvas: the stairs move left only as far as the party's three cells need to stay in the gap.
	var compact := await _hall(Vector2i(800, 450), CANVASES[0][1], CANVASES[0][2])
	compact.show_day(ruins, "2026-10-23", _hero(), _members(2))
	assert_eq(compact.centre_x(), 360, "the gap 292 to 408: 408 − 48")
	assert_eq(compact.origin(), Vector2i(-104, -47))


func test_the_same_day_draws_the_same_hall() -> void:
	var ruins := DB.get_def(&"biome.ruins") as BiomeDef
	var one := await _hall(Vector2i(960, 540), CANVASES[1][1], CANVASES[1][2])
	var two := await _hall(Vector2i(960, 540), CANVASES[1][1], CANVASES[1][2])
	one.show_day(ruins, "2026-11-05", null, [])
	two.show_day(ruins, "2026-11-05", _hero(), _members(1))
	assert_true(not one.cell_drawings().is_empty())
	assert_eq(_paths(one.cell_drawings()), _paths(two.cell_drawings()), "the same day: the same drawing on every cell")
	two.show_day(ruins, "2026-11-06", null, [])
	assert_ne(_paths(one.cell_drawings()), _paths(two.cell_drawings()), "another day: other drawings")
	assert_eq(MenuHall.day_shift("2026-11-05"), MenuHall.day_shift("2026-11-05"))
	# UI_DESIGN 31.6: `,` is always the other floor, `.` the main one but on a few cells; the statue from the table.
	var floors := ruins.tiles.floor_textures
	var cells := one.cell_drawings()
	assert_ne((cells[Vector2i(10, 11)] as Array)[0], floors[0], "`,` takes the other floor")
	var main := 0
	var plain := 0
	for cell: Vector2i in cells:
		if MenuHall.layout_char(cell) == ".":
			plain += 1
			main += int((cells[cell] as Array)[0] == floors[0])
	assert_true(main > plain * 0.8 and main < plain, "most `.` cells the main floor, a few the other (%d of %d)"
			% [main, plain])
	assert_eq((cells[Vector2i(11, 6)] as Array).back(), load(MenuHall.STATUE_DEFAULT_PATH), "the angel by default")
	var crypt := DB.get_def(&"biome.crypt") as BiomeDef
	one.show_day(crypt, "2026-11-05", null, [])
	assert_eq((one.cell_drawings()[Vector2i(11, 6)] as Array).back(),
			load("res://assets/dcss/dungeon/statues/statue_wraith.png"), "the Crypt's wraith (31.6)")
	assert_eq((one.cell_drawings()[Vector2i(14, 8)] as Array).back(), crypt.stairs_texture, "the biome's stairs")
	one.show_day(ruins, "2026-11-05", null, [])
	assert_eq((one.cell_drawings()[Vector2i(14, 8)] as Array).back(), load(MenuHall.STAIRS_FALLBACK_PATH),
			"a biome without stairs of its own: the daily's")
	one.show_day(null, "2026-11-05", _hero(), _members(2))
	assert_true(one.cell_drawings().is_empty(), "no biome: an empty hall")
	assert_eq(one.dolls().size(), 0, "and nobody in it")
	one.set_still(true)
	one.set_still(false)
	assert_true(one.motes().is_empty(), "and no dust over it")


func test_a_mixed_biome_shows_its_main_family() -> void:
	var vaults := DB.get_def(&"biome.vaults") as BiomeDef
	assert_true(vaults.tiles.floor_main > 0 and vaults.tiles.wall_main > 0, "the Vaults mix two families")
	var hall := await _hall(Vector2i(1280, 540), CANVASES[2][1], CANVASES[2][2])
	hall.show_day(vaults, "2026-10-23", null, [])
	var floors := vaults.tiles.floor_textures.slice(0, vaults.tiles.floor_main)
	var walls := vaults.tiles.wall_textures.slice(0, vaults.tiles.wall_main)
	for cell: Vector2i in hall.cell_drawings():
		var base: Texture2D = (hall.cell_drawings()[cell] as Array)[0]
		var wall := MenuHall.layout_char(cell) in ["#", "T", "B"]
		assert_true((walls if wall else floors).has(base), "%s: the main family" % cell)


func test_the_party_is_the_last_party_still_in_the_roster() -> void:
	var profile := _hero()
	for spec: Array in [["m1", "Brannoc", "body.human_m"], ["m2", "Sylla", "body.elf_f"], ["m3", "Orrin", "body.dwarf_m"]]:
		profile.companions.append(_member(str(spec[0]), str(spec[1]), str(spec[2])))
	profile.party_last.assign(["gone", "m2", "m1", "m3"])
	var party := MenuHall.party_of(profile, DB.config, DB.get_def)
	assert_eq(party.size(), MenuHall.PARTY_SHOWN, "two at most")
	var doll := DollView.new()
	doll.set_from_member(profile.companion("m2"), DB.config, DB.get_def)
	assert_eq(party[0]["body"], doll.shown_body(), "in slot order, a member no longer in the roster skipped")
	assert_eq(party[0]["layers"], doll.shown_layers(), "with the member's gear")
	doll.set_from_member(profile.companion("m1"), DB.config, DB.get_def)
	assert_eq(party[1]["body"], doll.shown_body())
	doll.free()
	assert_true(MenuHall.party_of(null, DB.config, DB.get_def).is_empty())
	var hall := await _hall(Vector2i(960, 540), CANVASES[1][1], CANVASES[1][2])
	var doubled: Array[Dictionary] = []
	doubled.append_array(party)
	doubled.append_array(party)
	hall.show_day(DB.get_def(&"biome.ruins") as BiomeDef, "2026-11-05", profile, doubled)
	assert_eq(hall.dolls().size(), 3, "the hero and at most two members, however many are given")
	assert_eq(hall.dolls()[1].shown_body(), party[0]["body"])
	hall.show_day(DB.get_def(&"biome.ruins") as BiomeDef, "2026-11-05", null, party)
	assert_eq(hall.dolls().size(), 0, "nobody stands there without a character (SK12)")


func test_today_s_biome_is_the_daily_s_first_floor() -> void:
	var game := DB.config
	for day_seed: int in [20261023, 20261110, 20261201]:
		var run := DungeonAiWorld.make_build_run(day_seed)
		var dfloor := FloorBuilder.build(run, 0)
		assert_not_null(dfloor)
		assert_eq(MenuHall.daily_biome(game, day_seed), dfloor.biomes[0], "%d: the floor builder's default biome"
				% day_seed)
		DungeonAiWorld.teardown(run)
	assert_null(MenuHall.daily_biome(null, 20261023))


func test_set_still_stops_every_animation() -> void:
	var hall := await _hall(Vector2i(960, 540), CANVASES[1][1], CANVASES[1][2])
	hall.show_day(DB.get_def(&"biome.ruins") as BiomeDef, "2026-11-05", _hero(), [])
	assert_false(hall.is_still())
	assert_eq(hall.motes().size(), MenuHall.MOTE_COUNT, "12 dust motes")
	var motes := hall.motes()
	var levels_seen := {}
	var glows_seen := {}
	for i: int in 20:
		await wait_seconds(0.05)
		for level: float in hall.torch_levels():
			levels_seen[level] = true
		glows_seen[snappedf(hall.glow(), 0.0001)] = true
	assert_ne(hall.motes(), motes, "the motes drift")
	assert_true(levels_seen.size() > 1, "the torches flicker (%s)" % [levels_seen.keys()])
	for level: float in levels_seen:
		assert_true(MenuHall.TORCH_LEVELS.has(level), "among 90, 100 and 108 %% (%s)" % level)
	assert_true(glows_seen.size() > 1, "the stairs breathe")
	hall.set_still(true)
	assert_true(hall.is_still())
	assert_eq(hall.torch_levels(), [1.0, 1.0, 1.0])
	assert_eq(hall.glow(), 1.0)
	assert_true(hall.motes().is_empty(), "no dust")
	var tints: PackedVector4Array = hall.light_material().get_shader_parameter(&"light_tint")
	await wait_seconds(0.4)
	assert_eq(hall.light_material().get_shader_parameter(&"light_tint"), tints, "the light holds still")
	assert_eq(hall.torch_levels(), [1.0, 1.0, 1.0])
	assert_true(hall.motes().is_empty())
	hall.set_still(false)
	assert_eq(hall.motes().size(), MenuHall.MOTE_COUNT, "moving again")


func test_the_home_screen_feeds_the_hall() -> void:
	make_profile("Aria")
	var profile := SaveManager.get_profile("Aria")
	profile.companions.append(_member("m1", "Brannoc", "body.human_m"))
	profile.companions.append(_member("m2", "Sylla", "body.elf_f"))
	profile.party_last.assign(["m2", "m1"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu(Vector2i(960, 540))
	# After the menu opened (the Market card rolls the day's market into the save on its own: MK, not the hall).
	var before := SaveManager.get_profile("Aria").to_dict()
	var hall := home().hall()
	assert_not_null(hall)
	assert_eq(home().get_child(0), hall, "under every control of the screen")
	assert_eq(hall.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(Rect2(hall.position, hall.size), Rect2(0, 0, 960, 540), "the whole canvas")
	var date := clock.current_date()
	assert_eq(hall.shown_biome(), MenuHall.daily_biome(DB.config, DailySeed.from_dict(date)), "today's daily's biome")
	assert_eq(hall.shown_day_key(), DailySeed.format_dict(date))
	assert_eq(hall.centre_x(), 464, "the columns of the regular layout")
	assert_eq(hall.dolls().size(), 3, "Aria with Sylla and Brannoc")
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "the focus stays on Daily")
	for node: Node in hall.find_children("*", "Control", true, false):
		assert_eq((node as Control).focus_mode, Control.FOCUS_NONE, "%s takes no focus" % node.name)
		assert_eq((node as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s takes no click" % node.name)
	# Offline, the hall is the offline daily's: the same date's dungeon.
	clock.online = false
	home().refresh()
	assert_eq(hall.shown_biome(), MenuHall.daily_biome(DB.config, DailySeed.from_dict(date)))
	menu.select_profile("")
	home().refresh()
	assert_eq(hall.dolls().size(), 0, "no character selected: the stairs stand alone")
	assert_eq(SaveManager.get_profile("Aria").to_dict(), before, "the hall changed nothing")


func test_reduce_flashing_holds_the_hall_still_and_it_moves_only_on_the_menu() -> void:
	make_profile("Aria")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	await open_menu(Vector2i(960, 540))
	var hall := home().hall()
	assert_true(hall.is_still(), "Reduce flashing: still from the start")
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	assert_false(hall.is_still(), "moving once it is off")
	await wait_frames(3)
	var motes := hall.motes()
	await press_key(KEY_S)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SETTINGS)
	await wait_seconds(0.6)
	assert_eq(hall.motes(), motes, "nothing moves while another screen shows")
	await press_key(KEY_ESCAPE)
	await wait_seconds(0.6)
	assert_ne(hall.motes(), motes, "back on the home screen it moves again")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	assert_true(hall.is_still(), "and holds still again at once")


# --- Helpers -------------------------------------------------------------------------------------------------------


# A hall scene of [param canvas] size with the menu's columns, in the tree (freed after the test).
func _hall(canvas: Vector2i, left: Rect2i, right: Rect2i) -> MenuHall:
	var hall := HALL_SCENE.instantiate() as MenuHall
	tree.root.add_child(hall)
	hall.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hall.position = Vector2.ZERO
	hall.size = Vector2(canvas)
	hall.columns(left, right)
	_halls.append(hall)
	await wait_frames(1)
	return hall


func _hero() -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-01")
	StartingKit.grant(profile, DB.config)
	return profile


# A level-3 guardian of the guild, [param uid], named [param member_name], of the body [param body_id].
static func _member(uid: String, member_name: String, body_id: String) -> CompanionRecord:
	return CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null, body_id, member_name, 3,
			uid, "2026-10-20")


func _members(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var body := load("res://assets/dcss/player/base/human_male.png") as Texture2D
	for i: int in count:
		out.append({"body": body, "layers": []})
	return out


# Every canvas cell has its base tile.
func _assert_covers(hall: MenuHall, canvas: Vector2i, what: String) -> void:
	var cells := hall.cell_drawings()
	var corner := hall.origin()
	for spot: Vector2i in [Vector2i.ZERO, Vector2i(canvas.x - 1, 0), Vector2i(0, canvas.y - 1), canvas - Vector2i.ONE,
			Vector2i(canvas.x >> 1, canvas.y >> 1)]:
		var cell := Vector2i(floori(float(spot.x - corner.x) / MenuHall.CELL), floori(float(spot.y - corner.y)
				/ MenuHall.CELL))
		assert_true(cells.has(cell) and not (cells[cell] as Array).is_empty(), "%s: the cell under %s is drawn"
				% [what, spot])
	var across := floori(float(canvas.x - 1 - corner.x) / MenuHall.CELL) - floori(float(-corner.x) / MenuHall.CELL) + 1
	var down := floori(float(canvas.y - 1 - corner.y) / MenuHall.CELL) - floori(float(-corner.y) / MenuHall.CELL) + 1
	assert_eq(cells.size(), across * down, what + ": every cell of the canvas, no more")


# The drawings' paths by cell (comparable across halls).
static func _paths(cells: Dictionary) -> Dictionary:
	var out := {}
	for cell: Vector2i in cells:
		var paths := PackedStringArray()
		for texture: Texture2D in cells[cell]:
			paths.append(texture.resource_path)
		out[cell] = paths
	return out
