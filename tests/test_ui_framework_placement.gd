extends TestCase
## Tooltip placement (UI_DESIGN 5.3, Appendix B 5) as pure functions: the sides of every owner kind in order, the
## anchor at all four canvas edges, the flip-then-clamp rule, never covering the anchor when a side fits, the frame
## (sidebar, docked window) used for the horizontal sides, rects to avoid, and the comparison panel's side.

const CANVAS := Rect2(0, 0, 960, 540)
const PANEL := Vector2(200, 120)
const MENU := TooltipContent.Placement.MENU


func test_a_menu_owner_gets_the_right_side_top_aligned() -> void:
	var anchor := Rect2(400, 200, 36, 36)
	var spot := TooltipPlacement.place(PANEL, anchor, MENU, CANVAS)
	assert_eq(spot, Vector2(440, 200), "right of the anchor, 4-px gap, top-aligned")
	assert_eq(TooltipPlacement.chosen_side(PANEL, anchor, MENU, CANVAS), TooltipPlacement.RIGHT)


func test_at_the_right_edge_it_flips_left() -> void:
	var anchor := Rect2(900, 200, 36, 36)
	var spot := TooltipPlacement.place(PANEL, anchor, MENU, CANVAS)
	assert_eq(spot, Vector2(900 - 4 - 200, 200))
	assert_eq(TooltipPlacement.chosen_side(PANEL, anchor, MENU, CANVAS), TooltipPlacement.LEFT)


func test_at_the_left_edge_it_stays_right() -> void:
	var anchor := Rect2(0, 200, 36, 36)
	assert_eq(TooltipPlacement.place(PANEL, anchor, MENU, CANVAS), Vector2(40, 200))


func test_at_the_bottom_edge_a_side_panel_slides_up_inside_the_canvas() -> void:
	var anchor := Rect2(400, 500, 36, 36)
	var spot := TooltipPlacement.place(PANEL, anchor, MENU, CANVAS)
	assert_eq(spot, Vector2(440, 540 - 4 - 120), "the cross axis is clamped 4 px inside")
	assert_false(Rect2(spot, PANEL).intersects(anchor), "never over the anchor")


func test_at_the_top_edge_vertical_kinds_go_below() -> void:
	# A wide panel cannot go left or right of a centred anchor on a narrow canvas: below wins at the top edge.
	var narrow := Rect2(0, 0, 300, 540)
	var anchor := Rect2(130, 0, 40, 30)
	var wide := Vector2(220, 100)
	assert_eq(TooltipPlacement.chosen_side(wide, anchor, MENU, narrow), TooltipPlacement.BELOW)
	assert_eq(TooltipPlacement.place(wide, anchor, MENU, narrow), Vector2(76, 34),
			"below the anchor, slid 4 px inside the right edge")


func test_at_the_bottom_edge_vertical_kinds_go_above() -> void:
	var narrow := Rect2(0, 0, 300, 540)
	var anchor := Rect2(130, 510, 40, 30)
	var wide := Vector2(220, 100)
	assert_eq(TooltipPlacement.chosen_side(wide, anchor, MENU, narrow), TooltipPlacement.ABOVE)
	assert_eq(TooltipPlacement.place(wide, anchor, MENU, narrow), Vector2(76, 510 - 4 - 100))


func test_when_no_side_fits_the_last_side_is_clamped_inside() -> void:
	var anchor := Rect2(440, 250, 80, 40)
	var huge := Vector2(900, 400)
	assert_eq(TooltipPlacement.chosen_side(huge, anchor, MENU, CANVAS), &"", "nothing fits")
	var spot := TooltipPlacement.place(huge, anchor, MENU, CANVAS)
	assert_true(spot.x >= 4.0 and spot.y >= 4.0, "4 px inside the top-left")
	assert_true(spot.x + huge.x <= 956.0 and spot.y + huge.y <= 536.0, "4 px inside the bottom-right")


func test_a_panel_larger_than_the_canvas_keeps_its_top_left_inside() -> void:
	var spot := TooltipPlacement.place(Vector2(2000, 1000), Rect2(10, 10, 10, 10), MENU, CANVAS)
	assert_eq(spot, Vector2(4, 4))


func test_a_fitting_side_never_covers_the_anchor() -> void:
	var sizes: Array[Vector2] = [Vector2(96, 40), Vector2(248, 300), Vector2(180, 520), Vector2(248, 60)]
	for kind: int in TooltipPlacement.SIDES:
		for panel_size: Vector2 in sizes:
			for y in range(0, 541, 45):
				for x in range(0, 961, 60):
					var anchor := Rect2(x, y, 36, 36).intersection(CANVAS)
					if not anchor.has_area():
						continue
					var side := TooltipPlacement.chosen_side(panel_size, anchor, kind, CANVAS)
					var spot := TooltipPlacement.place(panel_size, anchor, kind, CANVAS)
					var rect := Rect2(spot, panel_size)
					if side != &"":
						assert_false(rect.intersects(anchor), "kind %d at %s covers its anchor" % [kind, anchor])
						assert_true(CANVAS.grow(-4).encloses(rect), "kind %d at %s leaves the canvas" % [kind, anchor])


func test_the_sidebar_kind_uses_the_sidebar_edge() -> void:
	var sidebar := Rect2(720, 0, 240, 540)
	var hp_bar := Rect2(728, 104, 224, 15)
	var spot := TooltipPlacement.place(PANEL, hp_bar, TooltipContent.Placement.SIDEBAR, CANVAS, sidebar)
	assert_eq(spot, Vector2(720 - 4 - 200, 104), "left of the sidebar, top-aligned with the anchor")


func test_the_hotbar_kind_tries_above_before_below() -> void:
	# No room left of the frame: the hotbar kind goes above (SIDEBAR would go below).
	var frame := Rect2(150, 0, 240, 540)
	var slot := Rect2(158, 250, 40, 40)
	var tall := Vector2(248, 200)
	assert_eq(TooltipPlacement.chosen_side(tall, slot, TooltipContent.Placement.HOTBAR, CANVAS, frame),
			TooltipPlacement.ABOVE)
	assert_eq(TooltipPlacement.chosen_side(tall, slot, TooltipContent.Placement.SIDEBAR, CANVAS, frame),
			TooltipPlacement.BELOW)


func test_dock_kinds_go_beside_their_window() -> void:
	var window := Rect2(316, 8, 396, 412)
	var slot := Rect2(504, 41, 36, 36)
	var right_dock := TooltipPlacement.place(PANEL, slot, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
	assert_eq(right_dock, Vector2(316 - 4 - 200, 41), "left of the window, its right edge at window.x - 4")
	var left_window := Rect2(8, 8, 200, 412)
	var left_dock := TooltipPlacement.place(PANEL, Rect2(20, 60, 160, 16), TooltipContent.Placement.LEFT_DOCK,
			CANVAS, left_window)
	assert_eq(left_dock, Vector2(212, 60), "right of the window")


func test_world_tooltips_stay_off_the_sidebar_and_the_hero() -> void:
	var map_area := Rect2(0, 0, 720, 540)
	var enemy := Rect2(600, 200, 32, 32)
	var spot := TooltipPlacement.place(PANEL, enemy, TooltipContent.Placement.WORLD, map_area)
	assert_true(spot.x + PANEL.x <= 716.0, "never over the sidebar")
	assert_eq(spot, Vector2(600 - 4 - 200, 200), "the right side does not fit in the map area: left")
	var hero := Rect2(250, 200, 32, 32)
	var near := Rect2(200, 200, 32, 32)
	var avoid: Array[Rect2] = [hero]
	var placed := TooltipPlacement.place(PANEL, near, TooltipContent.Placement.WORLD, map_area, Rect2(), avoid)
	assert_false(Rect2(placed, PANEL).intersects(hero), "never over the hero's cell")


func test_the_comparison_panel_goes_to_the_far_side() -> void:
	var anchor := Rect2(900, 200, 36, 36)
	var main := Rect2(Vector2(696, 200), PANEL)
	var compare := TooltipPlacement.place_compare(Vector2(180, 100), main, anchor, CANVAS)
	assert_eq(compare, Vector2(696 - 4 - 180, 200), "beside the main panel, away from the anchor, top-aligned")
	var right_anchor := Rect2(10, 200, 36, 36)
	var right_main := Rect2(Vector2(50, 200), PANEL)
	assert_eq(TooltipPlacement.place_compare(Vector2(180, 100), right_main, right_anchor, CANVAS), Vector2(254, 200))


func test_the_comparison_panel_drops_below_when_the_side_is_full() -> void:
	var anchor := Rect2(240, 100, 36, 36)
	var main := Rect2(Vector2(36, 100), PANEL)
	var compare := TooltipPlacement.place_compare(Vector2(180, 100), main, anchor, CANVAS)
	assert_eq(compare, Vector2(36, 100 + 120 + 4), "below the main panel")


func test_every_kind_with_its_frame_at_all_four_edges() -> void:
	# Appendix B 5: each owner kind, with the frame UI_DESIGN 5.3 gives it, anchored against each canvas edge.
	var sidebar := Rect2(720, 0, 240, 540)
	var frames := {
		TooltipContent.Placement.SIDEBAR: sidebar,
		TooltipContent.Placement.HOTBAR: sidebar,
		TooltipContent.Placement.RIGHT_DOCK: Rect2(316, 8, 396, 412),
		TooltipContent.Placement.LEFT_DOCK: Rect2(8, 8, 200, 412),
		TooltipContent.Placement.WORLD: Rect2(),
		TooltipContent.Placement.MENU: Rect2(),
	}
	var edges := {
		"left": Rect2(0, 250, 36, 36), "right": Rect2(924, 250, 36, 36), "top": Rect2(462, 0, 36, 36),
		"bottom": Rect2(462, 504, 36, 36), "top-left": Rect2(0, 0, 36, 36), "bottom-right": Rect2(924, 504, 36, 36),
	}
	var sizes: Array[Vector2] = [Vector2(96, 40), Vector2(248, 180), Vector2(248, 520)]
	for kind: int in frames:
		var frame: Rect2 = frames[kind]
		for edge: String in edges:
			var anchor: Rect2 = edges[edge]
			for panel_size: Vector2 in sizes:
				var spot := TooltipPlacement.place(panel_size, anchor, kind, CANVAS, frame)
				var rect := Rect2(spot, panel_size)
				var label := "kind %d, %s edge, %s" % [kind, edge, panel_size]
				assert_eq(spot, spot.floor(), "%s: whole pixels" % label)
				assert_true(CANVAS.grow(-4).encloses(rect), "%s: 4 px inside the canvas, got %s" % [label, rect])
				var side := TooltipPlacement.chosen_side(panel_size, anchor, kind, CANVAS, frame)
				if side != &"":
					assert_false(rect.intersects(anchor), "%s: a fitting side (%s) never covers the anchor" % [label,
							side])


func test_the_flip_order_at_the_right_and_bottom_edges() -> void:
	# Right edge: the right side does not fit, so MENU and WORLD flip to the left.
	var right := Rect2(924, 250, 36, 36)
	assert_eq(TooltipPlacement.chosen_side(PANEL, right, MENU, CANVAS), TooltipPlacement.LEFT)
	assert_eq(TooltipPlacement.chosen_side(PANEL, right, TooltipContent.Placement.WORLD, CANVAS), TooltipPlacement.LEFT)
	# Left edge: LEFT_DOCK's first side (right of the window) fits; RIGHT_DOCK's first side (left of it) does not.
	var left_window := Rect2(0, 8, 200, 412)
	var left_slot := Rect2(4, 60, 36, 36)
	assert_eq(TooltipPlacement.chosen_side(PANEL, left_slot, TooltipContent.Placement.LEFT_DOCK, CANVAS, left_window),
			TooltipPlacement.RIGHT)
	assert_eq(TooltipPlacement.chosen_side(PANEL, left_slot, TooltipContent.Placement.RIGHT_DOCK, CANVAS, left_window),
			TooltipPlacement.RIGHT, "left of the window does not fit: the next side")
	# A tall panel next to a slot at the bottom of a full-height sidebar column: left of the sidebar, slid up.
	var sidebar := Rect2(720, 0, 240, 540)
	var low := Rect2(728, 500, 224, 15)
	var tall := Vector2(248, 300)
	var spot := TooltipPlacement.place(tall, low, TooltipContent.Placement.SIDEBAR, CANVAS, sidebar)
	assert_eq(spot, Vector2(720 - 4 - 248, 540 - 4 - 300), "left of the sidebar, clamped 4 px above the bottom")


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_when_both_vertical_sides_fit_the_kind_decides_which_comes_first() -> void:
	# Neither horizontal side fits a 220-px panel beside a centred anchor on a 300-px canvas; above and below both do.
	var narrow := Rect2(0, 0, 300, 540)
	var anchor := Rect2(130, 250, 40, 30)
	var panel := Vector2(220, 100)
	var above := TooltipPlacement.ABOVE
	var below := TooltipPlacement.BELOW
	var expected := {
		TooltipContent.Placement.WORLD: above, TooltipContent.Placement.HOTBAR: above,
		TooltipContent.Placement.MENU: below, TooltipContent.Placement.SIDEBAR: below,
		TooltipContent.Placement.RIGHT_DOCK: below, TooltipContent.Placement.LEFT_DOCK: below,
	}
	for kind: int in expected:
		var side: StringName = expected[kind]
		assert_eq(TooltipPlacement.chosen_side(panel, anchor, kind, narrow), side, "kind %d (UI_DESIGN 5.3)" % kind)
		var spot := Vector2(76, 146) if side == above else Vector2(76, 284)
		assert_eq(TooltipPlacement.place(panel, anchor, kind, narrow), spot, "kind %d spot" % kind)


func test_when_no_side_fits_the_last_side_is_the_one_clamped() -> void:
	# MENU tries right, left, below, above: the clamped candidate is the above one (the right one would give 56, 136).
	var spot := TooltipPlacement.place(Vector2(900, 400), Rect2(440, 250, 80, 40), MENU, CANVAS)
	assert_eq(spot, Vector2(56, 4))


func test_the_comparison_pair_never_overlaps_in_the_right_dock() -> void:
	# The Character window docked at 960×540 (UI_DESIGN 3.8) and bag slots down its grid.
	var window := Rect2(316, 8, 396, 412)
	var main_size := Vector2(248, 198)
	var compare_size := Vector2(248, 215)
	for y: float in [63.0, 119.0, 200.0, 330.0]:
		var anchor := Rect2(330, y, 36, 36)
		var main := TooltipPlacement.place(main_size, anchor, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
		var spots := TooltipPlacement.place_pair(compare_size, Rect2(main, main_size), anchor, CANVAS)
		var main_rect := Rect2(spots[0], main_size)
		var compare_rect := Rect2(spots[1], compare_size)
		var label := "slot at y %d" % y
		assert_false(compare_rect.intersects(main_rect), "%s: the comparison covers the main panel" % label)
		assert_false(main_rect.intersects(anchor) or compare_rect.intersects(anchor), "%s: over the slot" % label)
		assert_true(CANVAS.grow(-4).encloses(main_rect) and CANVAS.grow(-4).encloses(compare_rect), label)
		assert_eq(spots[0], spots[0].floor())
	var low := Rect2(330, 200, 36, 36)
	var low_main := TooltipPlacement.place(main_size, low, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
	var moved := TooltipPlacement.place_pair(compare_size, Rect2(low_main, main_size), low, CANVAS)
	assert_eq(moved[0], Vector2(64, 223), "no room beside, below or above: the main panel slides the least")
	assert_eq(moved[1], Vector2(64, 4), "and the comparison goes above it")
	var lower := Rect2(330, 330, 36, 36)
	var lower_main := TooltipPlacement.place(main_size, lower, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
	var above := TooltipPlacement.place_pair(compare_size, Rect2(lower_main, main_size), lower, CANVAS)
	assert_eq(above[0], Vector2(64, 330), "the main panel stays")
	assert_eq(above[1], Vector2(64, 111), "the comparison fits above it")
	assert_eq(TooltipPlacement.place_compare(compare_size, Rect2(lower_main, main_size), lower, CANVAS),
			Vector2(64, 111), "place_compare tries above too")


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func test_a_wider_comparison_under_a_narrow_main_panel_stays_off_the_window() -> void:
	# run_item_compare at 960×540: the Character window docked beside the sidebar, a 204-px Long Sword tooltip left of
	# it, and the 246-px "EQUIPPED · RIGHT HAND" panel below, left-aligned: it reached 37 px into the window, over the
	# Bag tab's stat strip.
	var window := Rect2(316, 8, 396, 412)
	var anchor := Rect2(554, 101, 36, 36)
	var main_size := Vector2(204, 196)
	var compare_size := Vector2(246, 136)
	var main := TooltipPlacement.place(main_size, anchor, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
	assert_eq(main, Vector2(108, 101), "left of the window")
	var spots := TooltipPlacement.place_pair(compare_size, Rect2(main, main_size), anchor, CANVAS)
	assert_eq(spots[0], main, "the main panel stays")
	assert_eq(spots[1], Vector2(312 - 246, 101 + 196 + 4), "below it, aligned with its right edge")
	assert_false(Rect2(spots[1], compare_size).intersects(window), "never over the window's content")
	assert_eq(TooltipPlacement.place_compare(compare_size, Rect2(main, main_size), anchor, CANVAS), spots[1])
	# Above it too, when below has no room.
	var low := Rect2(554, 330, 36, 36)
	var low_main := TooltipPlacement.place(main_size, low, TooltipContent.Placement.RIGHT_DOCK, CANVAS, window)
	var above := TooltipPlacement.place_pair(compare_size, Rect2(low_main, main_size), low, CANVAS)
	assert_eq(above[1], Vector2(312 - 246, low_main.y - 4 - 136))
	assert_false(Rect2(above[1], compare_size).intersects(window))
	# Left of the sidebar (a hotbar item) the same rule holds.
	var sidebar := Rect2(720, 0, 240, 540)
	var hotbar_slot := Rect2(728, 200, 40, 40)
	var bar_main := TooltipPlacement.place(main_size, hotbar_slot, TooltipContent.Placement.HOTBAR, CANVAS, sidebar)
	var bar_pair := TooltipPlacement.place_pair(Vector2(560, 136), Rect2(bar_main, main_size), hotbar_slot, CANVAS)
	assert_true(bar_pair[1].x + 560 <= sidebar.position.x,
			"a comparison wider than the main panel stays off the sidebar")


func test_a_narrower_or_right_side_comparison_keeps_the_main_panel_s_left_edge() -> void:
	# The fix only moves a wider comparison under a main panel that stands left of its anchor.
	var anchor := Rect2(660, 60, 36, 36)
	var main := Rect2(Vector2(706, 60), Vector2(204, 196))
	var spots := TooltipPlacement.place_pair(Vector2(246, 136), main, anchor, CANVAS)
	assert_eq(spots[1], Vector2(706, 260), "right of its anchor, below it, sharing its left edge")
	var narrow := TooltipPlacement.place_compare(Vector2(150, 100), Rect2(Vector2(36, 100), PANEL),
			Rect2(240, 100, 36, 36), CANVAS)
	assert_eq(narrow, Vector2(36, 224), "a narrower comparison keeps the left edge")


# --- Integration fixes (wave 4, 2026-10-26, round 2) -----------------------------------------------------------------


func test_a_world_tooltip_with_no_free_side_stays_off_the_hero() -> void:
	# run_look (daily 20261023, Aria, look mode on the Goblin at the room's top-left, the hero two cells below-right):
	# right and below covered the hero, left and above did not fit, and the last side (below) was clamped over him.
	var goblin := Rect2(160, 96, 32, 32)
	var hero := Rect2(224, 160, 32, 32)
	var panel := Vector2(166, 141)
	var avoid: Array[Rect2] = [hero]
	for area: Rect2 in [Rect2(0, 0, 720, 540), Rect2(0, 0, 560, 450)]:
		var spot := TooltipPlacement.place(panel, goblin, TooltipContent.Placement.WORLD, area, Rect2(), avoid)
		var rect := Rect2(spot, panel)
		assert_false(rect.intersects(hero), "map area %s: never over the hero's cell, got %s" % [area, rect])
		assert_false(rect.intersects(goblin), "map area %s: nor over the Goblin" % area)
		assert_true(area.grow(-4).encloses(rect), "map area %s: 4 px inside it" % area)
		assert_eq(spot, Vector2(196, 4), "right of the Goblin, bottom-aligned with it, slid inside the map area")
	# At 1280×720 the left side fits: unchanged.
	var wide_avoid: Array[Rect2] = [Rect2(296, 160, 32, 32)]
	assert_eq(TooltipPlacement.place(panel, Rect2(232, 96, 32, 32), TooltipContent.Placement.WORLD,
			Rect2(0, 0, 1040, 720), Rect2(), wide_avoid), Vector2(62, 96))


func test_a_world_tooltip_slides_past_the_hero_along_its_side() -> void:
	# The anchor in the map's top-left corner and the hero diagonally next to it: both alignments of every side cover
	# one of them, so the right side slides down past the hero.
	var anchor := Rect2(0, 0, 32, 32)
	var hero := Rect2(32, 32, 32, 32)
	var avoid: Array[Rect2] = [hero]
	var spot := TooltipPlacement.place(Vector2(166, 141), anchor, TooltipContent.Placement.WORLD,
			Rect2(0, 0, 720, 540), Rect2(), avoid)
	assert_eq(spot, Vector2(36, 68), "right of the anchor, 4 px below the hero")


func test_a_world_tooltip_covers_its_anchor_before_the_hero() -> void:
	# A map area too small for any spot that misses both: the hero's cell wins (5.3 "never over the hero's cell"; the
	# anchor is only kept clear when a side fits).
	var area := Rect2(0, 0, 200, 200)
	var anchor := Rect2(84, 84, 32, 32)
	var hero := Rect2(168, 168, 32, 32)
	var panel := Vector2(166, 141)
	var avoid: Array[Rect2] = [hero]
	var spot := TooltipPlacement.place(panel, anchor, TooltipContent.Placement.WORLD, area, Rect2(), avoid)
	assert_false(Rect2(spot, panel).intersects(hero), "never over the hero's cell")
	assert_true(area.grow(-4).encloses(Rect2(spot, panel)))
	assert_eq(spot, Vector2(30, 4), "the right side, bottom-aligned, clamped inside")


func test_when_every_spot_covers_an_avoided_rect_the_last_side_is_clamped() -> void:
	# Nothing inside a 200×160 map area misses the hero beside the anchor: 5.3's rule, the last side (below) clamped.
	var avoid: Array[Rect2] = [Rect2(32, 32, 32, 32)]
	var spot := TooltipPlacement.place(Vector2(166, 141), Rect2(0, 0, 32, 32), TooltipContent.Placement.WORLD,
			Rect2(0, 0, 200, 160), Rect2(), avoid)
	assert_eq(spot, Vector2(4, 15))


func test_a_world_tooltip_never_covers_the_hero_near_him() -> void:
	# Every anchor cell of a 960×540 map area (sampled, edges and corners included) with the hero on every cell up to
	# two away: the panel never covers the hero and stays 4 px inside the map area, in whole pixels.
	var area := Rect2(0, 0, 720, 540)
	var sizes: Array[Vector2] = [Vector2(166, 141), Vector2(248, 220), Vector2(170, 67)]
	var xs: Array[int] = [0, 32, 64, 160, 352, 608, 656, 688]
	var ys: Array[int] = [0, 32, 64, 224, 416, 448, 476, 508]
	for panel: Vector2 in sizes:
		for ax: int in xs:
			for ay: int in ys:
				var anchor := Rect2(ax, ay, 32, 32)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var hero := Rect2(ax + 32 * dx, ay + 32 * dy, 32, 32)
						if (dx == 0 and dy == 0) or not area.encloses(hero):
							continue
						var avoid: Array[Rect2] = [hero]
						var spot := TooltipPlacement.place(panel, anchor, TooltipContent.Placement.WORLD, area, Rect2(),
								avoid)
						var rect := Rect2(spot, panel)
						var label := "panel %s, anchor %s, hero %s -> %s" % [panel, anchor, hero, rect]
						assert_false(rect.intersects(hero), "%s: over the hero" % label)
						assert_true(area.grow(-4).encloses(rect), "%s: outside the map area" % label)
						assert_eq(spot, spot.floor(), "%s: whole pixels" % label)


# --- Wave 5 (2026-10-27) ---------------------------------------------------------------------------------------------


## The world tooltip's rects as CursorHints._anchor_beside_chip builds them for [param cell] (32-px cells) and a
## 102×13 hint chip at the pointer + 12: [anchor (the cell reaching over the chip), the chip's reach].
func _beside_chip(cell: Rect2) -> Array[Rect2]:
	var reach := Rect2(cell.position + Vector2(12, 12), cell.size + Vector2(102, 13))
	var top := minf(cell.position.y, reach.position.y)
	var bottom := maxf(cell.end.y, reach.end.y)
	return [Rect2(cell.position.x, top, cell.size.x, bottom - top), reach]


func test_a_corner_enemy_s_tooltip_stays_near_it_past_the_hero_and_the_chip() -> void:
	# Random run, seed -2147483648: a Deep Elf Conjurer on the start room's top-left cell (2, 3), the hero at (4, 7). The
	# right side covered the chip, below covered the hero, and the first spot clear of both was right of the cell 132 px
	# below it, beneath the hero (gap (4, 132)); on the left-edge cell (2, 5) it was 68 px below.
	var panel := Vector2(166, 156)
	var hero := Rect2(128, 224, 32, 32)
	for area: Rect2 in [Rect2(0, 0, 720, 504), Rect2(0, 0, 560, 450), Rect2(0, 0, 1040, 720)]:
		var corner := Rect2(64, 96, 32, 32)
		var rects := _beside_chip(corner)
		var avoid: Array[Rect2] = [hero, rects[1]]
		var spot := TooltipPlacement.place(panel, rects[0], TooltipContent.Placement.WORLD, area, Rect2(), avoid)
		var rect := Rect2(spot, panel)
		var label := "area %s, corner cell -> %s" % [area, rect]
		assert_false(rect.intersects(hero) or rect.intersects(rects[1]) or rect.intersects(rects[0]), label)
		assert_true(area.grow(-4).encloses(rect), label)
		assert_eq(spot, Vector2(164, 157), "%s: below the chip, just right of the hero's column" % label)
		assert_true(spot.x - corner.end.x <= 68.0 and spot.y - corner.end.y <= 29.0, "%s: near the enemy" % label)
		var edge := Rect2(64, 160, 32, 32)
		var edge_rects := _beside_chip(edge)
		var edge_avoid: Array[Rect2] = [hero, edge_rects[1]]
		var edge_spot := TooltipPlacement.place(panel, edge_rects[0], TooltipContent.Placement.WORLD, area, Rect2(),
				edge_avoid)
		var edge_rect := Rect2(edge_spot, panel)
		assert_false(edge_rect.intersects(hero) or edge_rect.intersects(edge_rects[1]), "area %s, edge cell" % area)
		assert_eq(edge_spot, Vector2(100, 12), "area %s: right of the edge cell, just above the chip" % area)


func test_the_nearest_clear_spot_wins_over_the_first() -> void:
	# The hero listed first: sliding past him came before sliding past the chip, so the right side's first clear spot was
	# 4 px under the hero, though a spot just above the chip touched the anchor.
	var anchor := Rect2(64, 160, 32, 57)
	var chip := Rect2(76, 172, 134, 45)
	var hero := Rect2(128, 224, 32, 32)
	var panel := Vector2(166, 156)
	var hero_first: Array[Rect2] = [hero, chip]
	var chip_first: Array[Rect2] = [chip, hero]
	var area := Rect2(0, 0, 720, 504)
	var spot := TooltipPlacement.place(panel, anchor, TooltipContent.Placement.WORLD, area, Rect2(), hero_first)
	assert_eq(spot, TooltipPlacement.place(panel, anchor, TooltipContent.Placement.WORLD, area, Rect2(), chip_first),
			"the order of the rects to avoid does not matter")
	assert_eq(spot, Vector2(100, 12))


func test_a_world_tooltip_never_covers_the_hero_or_the_chip() -> void:
	# The sweep of the wave-4 test with the hint chip's reach avoided too (the anchor reaching over it, as the play
	# module builds it): inside the map area, in whole pixels, never over the hero, and over the chip only when nothing
	# else is left.
	var area := Rect2(0, 0, 720, 504)
	var sizes: Array[Vector2] = [Vector2(166, 156), Vector2(248, 220), Vector2(170, 67)]
	var xs: Array[int] = [0, 32, 64, 160, 352, 608, 656, 688]
	var ys: Array[int] = [0, 32, 96, 224, 416, 440, 472]
	var over_chip := 0
	var total := 0
	for panel: Vector2 in sizes:
		for ax: int in xs:
			for ay: int in ys:
				var cell := Rect2(ax, ay, 32, 32)
				var rects := _beside_chip(cell)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var hero := Rect2(ax + 32 * dx, ay + 32 * dy, 32, 32)
						if (dx == 0 and dy == 0) or not area.encloses(hero):
							continue
						var avoid: Array[Rect2] = [hero, rects[1]]
						var spot := TooltipPlacement.place(panel, rects[0], TooltipContent.Placement.WORLD, area,
								Rect2(), avoid)
						var rect := Rect2(spot, panel)
						var label := "panel %s, cell %s, hero %s -> %s" % [panel, cell, hero, rect]
						assert_true(area.grow(-4).encloses(rect), "%s: outside the map area" % label)
						assert_eq(spot, spot.floor(), "%s: whole pixels" % label)
						if not hero.intersects(rects[1]):
							assert_false(rect.intersects(hero), "%s: over the hero" % label)
						total += 1
						if rect.intersects(rects[1]):
							over_chip += 1
	assert_true(over_chip * 20 < total, "over the chip in %d of %d placements" % [over_chip, total])
