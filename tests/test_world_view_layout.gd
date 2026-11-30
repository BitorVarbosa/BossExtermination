extends TestCase
## The pure rules of the world view (M11): tile variants from a cell hash (DECISIONS P5), the cell <-> world mapping,
## the camera framing of UI_DESIGN 3.8 at 960×540 and 800×450, projectile octants, travel-path sprite directions,
## overlay edges and the grid, the paperdoll's layer order (DECISIONS P4) and the Guard aura's pixels.


func test_variant_index_is_a_stable_hash() -> void:
	# Pinned values: the picture of every floor depends on them (P5); a change of the hash is a visible change.
	assert_eq(TerrainView.cell_hash(Vector2i(0, 0)), 220368429)
	assert_eq(TerrainView.cell_hash(Vector2i(1, 0)), 1587932950)
	assert_eq(TerrainView.cell_hash(Vector2i(-3, 4)), 1312929850)
	assert_eq(TerrainView.variant_index(Vector2i(0, 0), 8), 0)
	assert_eq(TerrainView.variant_index(Vector2i(1, 0), 8), 5)
	assert_eq(TerrainView.variant_index(Vector2i(0, 1), 8), 2)
	assert_eq(TerrainView.variant_index(Vector2i(5, 7), 8), 7)
	assert_eq(TerrainView.variant_index(Vector2i(-3, 4), 12), 7)
	assert_eq(TerrainView.variant_index(Vector2i(13, 21), 4), 0)
	for c: Vector2i in [Vector2i(3, 9), Vector2i(-40, 17), Vector2i(1000, -1000)]:
		assert_eq(TerrainView.variant_index(c, 8), TerrainView.variant_index(c, 8), "same cell, same variant")


func test_variant_index_range_and_main_share() -> void:
	assert_eq(TerrainView.variant_index(Vector2i(4, 4), 1), 0, "one variant")
	assert_eq(TerrainView.variant_index(Vector2i(4, 4), 0), 0, "no variant list")
	var counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
	for y in 28:
		for x in 28:
			var v := TerrainView.variant_index(Vector2i(x, y), 8)
			assert_true(v >= 0 and v < 8, "in range")
			counts[v] += 1
	# The first, main variant takes about half of a 28×28 floor; every other variant shows up.
	assert_true(counts[0] > 784 * 0.4 and counts[0] < 784 * 0.6, "main share %d" % counts[0])
	for i in range(1, 8):
		assert_true(counts[i] > 20, "variant %d used %d times" % [i, counts[i]])


func test_cell_world_round_trip() -> void:
	assert_eq(DungeonView.cell_center(Vector2i(0, 0)), Vector2(16, 16))
	assert_eq(DungeonView.cell_center(Vector2i(3, 2)), Vector2(112, 80))
	assert_eq(DungeonView.cell_of(Vector2(0, 0)), Vector2i(0, 0))
	assert_eq(DungeonView.cell_of(Vector2(31.9, 31.9)), Vector2i(0, 0))
	assert_eq(DungeonView.cell_of(Vector2(32, 0)), Vector2i(1, 0))
	assert_eq(DungeonView.cell_of(Vector2(-0.5, -0.5)), Vector2i(-1, -1))
	for y in range(-2, 30):
		for x in range(-2, 30):
			var c := Vector2i(x, y)
			assert_eq(DungeonView.cell_of(DungeonView.cell_center(c)), c)


func test_camera_framing_960x540() -> void:
	var canvas := Vector2(960, 540)
	var map_px := Vector2(896, 896)
	var free := Rect2(0, 0, 720, 540)
	var anchor := CameraRig.anchor_of(free)
	assert_eq(anchor, Vector2(360, 270))
	# The hero in the middle of the map: centred in the free rect.
	assert_eq(CameraRig.framed_position(Vector2(448, 448), anchor, canvas, map_px, free), Vector2(568, 448))
	# Near the top-left corner: clamped, no empty band.
	assert_eq(CameraRig.framed_position(Vector2(16, 16), anchor, canvas, map_px, free), Vector2(480, 270))
	# Near the bottom-right corner: clamped to the far edges.
	assert_eq(CameraRig.framed_position(Vector2(880, 880), anchor, canvas, map_px, free), Vector2(656, 626))
	# A right dock (the Character window, 396 px): fx1 = 720 - 396 - 16 = 308.
	var docked := Rect2(0, 0, 308, 540)
	assert_eq(CameraRig.anchor_of(docked), Vector2(154, 270))
	assert_eq(CameraRig.framed_position(Vector2(448, 448), CameraRig.anchor_of(docked), canvas, map_px, docked),
			Vector2(774, 448))
	# A left dock (Inspect, 200 px): the map's left edge stays at the free rect's start.
	var left := Rect2(216, 0, 504, 540)
	assert_eq(CameraRig.anchor_of(left), Vector2(468, 270))
	var cam := CameraRig.framed_position(Vector2(16, 16), CameraRig.anchor_of(left), canvas, map_px, left)
	assert_eq(cam, Vector2(264, 270))
	assert_eq(0.0 - cam.x + canvas.x / 2.0, 216.0, "the map's left edge sits at fx0")


func test_camera_framing_small_map_is_centred() -> void:
	var canvas := Vector2(960, 540)
	var free := Rect2(0, 0, 720, 540)
	var anchor := CameraRig.anchor_of(free)
	var map_px := Vector2(320, 320)
	for target: Vector2 in [Vector2(16, 16), Vector2(160, 160), Vector2(304, 304)]:
		var cam := CameraRig.framed_position(target, anchor, canvas, map_px, free)
		assert_eq(cam, Vector2(280, 160), "a map smaller than the free rect never moves")
		# The map's centre is drawn at the free rect's centre.
		assert_eq(Vector2(160, 160) - cam + canvas / 2.0, Vector2(360, 270))


func test_camera_framing_800x450() -> void:
	var canvas := Vector2(800, 450)
	var map_px := Vector2(896, 896)
	var free := CameraRig.map_area_of(canvas)
	assert_eq(free, Rect2(0, 0, 560, 450))
	var anchor := CameraRig.anchor_of(free)
	assert_eq(anchor, Vector2(280, 225))
	assert_eq(CameraRig.framed_position(Vector2(448, 448), anchor, canvas, map_px, free), Vector2(568, 448))
	assert_eq(CameraRig.framed_position(Vector2(16, 16), anchor, canvas, map_px, free), Vector2(400, 225))
	assert_eq(CameraRig.framed_position(Vector2(880, 880), anchor, canvas, map_px, free), Vector2(736, 671))


func test_camera_top_left_matches_the_formula_and_whole_pixels() -> void:
	var map_px := Vector2(896, 896)
	for canvas: Vector2 in [Vector2(960, 540), Vector2(800, 450), Vector2(1280, 720)]:
		var free := CameraRig.map_area_of(canvas)
		var anchor := CameraRig.anchor_of(free)
		for target: Vector2 in [Vector2(16, 16), Vector2(300.4, 211.7), Vector2(448, 448), Vector2(880, 600)]:
			var top_left := CameraRig.framed_top_left(target, anchor, map_px, free)
			assert_eq(top_left, top_left.round(), "whole pixels")
			assert_eq(top_left + canvas / 2.0, CameraRig.framed_position(target, anchor, canvas, map_px, free))


func test_projectile_octants_follow_dir8() -> void:
	for i in Dir8.ALL8.size():
		var d: Vector2i = Dir8.ALL8[i]
		assert_eq(ProjectileFx.octant_of(Vector2(d)), i, "octant of %s" % d)
	assert_eq(ProjectileFx.octant_of(Vector2(5, -1)), 0, "shallow east")
	assert_eq(ProjectileFx.octant_of(Vector2(3, 2)), 7, "south-east")
	assert_eq(ProjectileFx.octant_of(Vector2.ZERO), 0)


func test_projectile_directional_sets() -> void:
	var spear := load("res://assets/dcss/effect/crystal_spear_2.png") as Texture2D
	var frames := ProjectileFx.directional_frames(spear)
	assert_eq(frames.size(), 8, "a DCSS set of eight frames")
	assert_eq(frames[2], spear, "frame 2 faces east")
	var flame := load("res://assets/dcss/effect/flame_0.png") as Texture2D
	assert_eq(ProjectileFx.directional_frames(flame).size(), 0, "an animation is a single sprite")
	var dart := load("res://assets/dcss/effect/magic_dart_0.png") as Texture2D
	assert_eq(ProjectileFx.directional_frames(dart).size(), 0, "six frames are not a direction set")
	assert_eq(ProjectileFx.directional_frames(null).size(), 0)


func test_path_directions_use_the_dcss_numbering() -> void:
	var origin := Vector2i(5, 5)
	assert_eq(CellOverlays.path_direction(origin, Vector2i(5, 4)), 1, "N")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(6, 4)), 2, "NE")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(6, 5)), 3, "E")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(6, 6)), 4, "SE")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(5, 6)), 5, "S")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(4, 6)), 6, "SW")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(4, 5)), 7, "W")
	assert_eq(CellOverlays.path_direction(origin, Vector2i(4, 4)), 8, "NW")
	assert_eq(CellOverlays.path_direction(origin, origin), 0, "no step")


func test_edge_rects_trace_the_outer_boundary() -> void:
	var one: Array[Vector2i] = [Vector2i(2, 2)]
	assert_eq(CellOverlays.edge_rects(one).size(), 4)
	var two: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2)]
	assert_eq(CellOverlays.edge_rects(two).size(), 6)
	var square: Array[Vector2i] = []
	for y in 3:
		for x in 3:
			square.append(Vector2i(x, y))
	var edges := CellOverlays.edge_rects(square)
	assert_eq(edges.size(), 12, "3×3: three cells per side")
	for rect: Rect2 in edges:
		assert_true(rect.size.x == 1.0 or rect.size.y == 1.0, "1-px lines")
		assert_true(Rect2(0, 0, 96, 96).encloses(rect), "inside the region's cells")


func test_grid_covers_explored_cells_only() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	var dfloor := DungeonFloor.from_text(rows)
	assert_eq(CellOverlays.grid_rects(dfloor).size(), 0, "nothing explored")
	dfloor.explored[dfloor.cell_index(Vector2i(1, 1))] = 1
	dfloor.explored[dfloor.cell_index(Vector2i(2, 1))] = 1
	var grid := CellOverlays.grid_rects(dfloor)
	# Two horizontal runs (above and below the pair) and three vertical lines (left, middle, right).
	assert_eq(grid.size(), 5)


func test_doll_layer_order_follows_dcss() -> void:
	var items: Array[ItemDef] = []
	for id: StringName in [&"it.helm", &"item.sword", &"it.cloak", &"it.boots", &"it.plate", &"it.gloves",
			&"it.shield"]:
		items.append(DB.item(id))
	var layers := PaperDoll.layers_for_items(items)
	var expected: Array[Texture2D] = [DB.item(&"it.cloak").doll_texture, DB.item(&"it.boots").doll_texture,
		DB.item(&"it.plate").doll_texture, DB.item(&"it.gloves").doll_texture, DB.item(&"item.sword").doll_texture,
		DB.item(&"it.shield").doll_texture, DB.item(&"it.helm").doll_texture]
	assert_eq(layers, expected, "cloak, boots, armour, gloves, weapon, shield, helmet")
	var body := DB.body(&"body.human_m").texture
	var drawn := PaperDoll.draw_order(body, layers)
	assert_eq(drawn[0], DB.item(&"it.cloak").doll_texture, "the cloak is drawn behind the body")
	assert_eq(drawn[1], body)
	assert_eq(drawn[drawn.size() - 1], DB.item(&"it.helm").doll_texture, "the helmet last")


func test_either_hand_item_in_the_left_hand_is_mirrored() -> void:
	var sword := DB.item(&"item.sword")
	var staff := DB.item(&"item.firestaff")
	var items: Array[ItemDef] = [sword, staff]
	var layers := PaperDoll.layers_for_items(items)
	assert_eq(layers.size(), 2, "the starting kit's sword and staff")
	assert_eq(layers[0], sword.doll_texture, "the sword in the right hand")
	assert_true(layers[1] is MirroredTexture, "the staff in the left hand is mirrored")
	assert_eq(MirroredTexture.unwrap(layers[1]), staff.doll_texture)
	assert_eq(layers[1].get_width(), staff.doll_texture.get_width())
	assert_eq(MirroredTexture.of(staff.doll_texture), layers[1], "one mirrored instance per texture")
	assert_eq(PaperDoll.layer_for(staff, Enums.EquipSlot.RIGHT_HAND), staff.doll_texture, "unmirrored on the right")


func test_doll_layers_agree_between_records_and_live_equipment() -> void:
	var fx := RunFixture.make()
	var hero := fx.run.player
	var live := PaperDoll.layers_for_equipment(hero.equipment)
	assert_true(live.size() >= 2, "the kit's weapons show")
	var records: Array[Dictionary] = hero.equipment.to_records()
	assert_eq(PaperDoll.layers_for_records(records, DB.get_def), live)
	assert_eq(PaperDoll.body_texture_of(hero.body), hero.body.texture)
	assert_null(PaperDoll.body_texture_of(null))
	fx.dispose()


func test_guard_aura_is_pixel_art() -> void:
	# UI_DESIGN 2.1, 9.3, 11.3: the bubble is a 32×32 texture at 1:1 (a 1-px rim over a faint fill), not vector
	# primitives rasterised at the window's resolution (wave 5: a half-canvas-pixel rim at x2, finer than the sprites).
	var image := EntityView.aura_image()
	assert_eq(image.get_size(), Vector2i(EntityView.AURA_SIZE, EntityView.AURA_SIZE), "the 11.3 size")
	var c := UiPalette.GUARD_AURA
	var fill_alpha := c.a * 0.45
	var rim_alpha := minf(1.0, c.a * 1.6)
	var rim_over_fill := rim_alpha + fill_alpha * (1.0 - rim_alpha)
	var inside := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height() and image.get_pixel(x, y).a > 0.0
	var rim := 0
	var fill := 0
	var box := Rect2i()
	for y in image.get_height():
		for x in image.get_width():
			var px := image.get_pixel(x, y)
			if px.a == 0.0:
				continue
			box = Rect2i(x, y, 1, 1) if rim + fill == 0 else box.merge(Rect2i(x, y, 1, 1))
			var hue_off := maxf(absf(px.r - c.r), maxf(absf(px.g - c.g), absf(px.b - c.b)))
			assert_true(hue_off < 0.01, "the aura's hue at (%d, %d)" % [x, y])
			var inner: bool = inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) \
					and inside.call(x, y + 1)
			if inner:
				fill += 1
				assert_near(px.a, fill_alpha, 0.01, "the faint fill at (%d, %d)" % [x, y])
			else:
				rim += 1
				assert_near(px.a, rim_over_fill, 0.01, "the rim at (%d, %d): one alpha, never anti-aliased" % [x, y])
			# Mirror-symmetric about the tile's vertical axis.
			assert_eq(image.get_pixel(EntityView.AURA_SIZE - 1 - x, y), px, "symmetric at (%d, %d)" % [x, y])
	# A disc of radius 15 one pixel below the tile's centre: 30 px across, rows 2..31.
	assert_eq(box, Rect2i(1, 2, 30, 30), "the bubble's extent")
	assert_true(rim >= 80 and rim <= 120, "a 1-px rim (%d px)" % rim)
	assert_true(fill > rim * 4, "a filled disc (%d px)" % fill)
	# The rim is one pixel thick: no rim pixel lies inside the ring of rim pixels.
	for y in range(1, image.get_height() - 1):
		for x in range(1, image.get_width() - 1):
			if image.get_pixel(x, y).a > fill_alpha + 0.05:
				var neighbours := 0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if image.get_pixel(x + d.x, y + d.y).a > fill_alpha + 0.05:
						neighbours += 1
				assert_true(neighbours <= 2, "a thin rim at (%d, %d)" % [x, y])
	# One shared texture, drawn at 1:1.
	var tex := EntityView.aura_texture()
	assert_not_null(tex)
	assert_eq(tex, EntityView.aura_texture(), "made once")
	assert_eq(tex.get_size(), Vector2(EntityView.AURA_SIZE, EntityView.AURA_SIZE))
