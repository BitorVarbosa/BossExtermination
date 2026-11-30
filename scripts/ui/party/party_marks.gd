class_name PartyMarks
extends Node2D
## The guild members' marks on the World-overlays layer (UI_DESIGN 13.10; ARCHITECTURE §20.8, M20): a teal ring at each
## living member's feet (no longer drawn: [constant DRAW_RING], DECISIONS UL21), its order chip over its head when the
## order is not Follow, and a dashed `danger` line from a member to its Attack target with a box round the target while
## the target is in view. Drawn under the bars (EntityBars draws the members' always-shown HP bars) from the
## DungeonView's views, so the marks follow the replayed walk, and from the run's orders. It redraws every frame while
## the run has living members (a handful of shapes).

## Proposed: the ring's rect from the cell's top-left (UI_DESIGN 13.10: an ellipse 26×9 at (3, 24)).
const RING := Rect2(3.0, 24.0, 26.0, 9.0)
## Addition (2026-11-14, DECISIONS UL21, the user's third list: "party members have this ugly blue circle on their feet
## that shows up on top of the party member's sprite [...] remove this blue circle and don't bother with a special graph
## for allies, is up to the player to look at the screen and know his party members"): the ring is not drawn; the
## order chips and the Attack line stay.
const DRAW_RING := false
## Proposed: the ring's fill opacity.
const RING_FILL_ALPHA := 0.18
## Proposed: the points of the ring's outline.
const RING_POINTS := 20
## Proposed: the chip's top from the cell's top-left (centred over the sprite).
const CHIP_Y := -18.0
## Proposed: the chip's height.
const CHIP_HEIGHT := 13.0
## Proposed: the Attack line's dash length (3 on, 3 off).
const DASH := 3.0
## Proposed: the box round an Attack target.
const TARGET_BOX := 30.0
## Proposed: the chip word and theme variation of each order (Follow has none; Go to shares Hold's look).
const CHIPS := {
	Enums.CompanionOrder.HOLD: ["HOLD", &"OrderChipHold"],
	Enums.CompanionOrder.ATTACK: ["ATK", &"OrderChipAttack"],
	Enums.CompanionOrder.REGROUP: ["REGROUP", &"OrderChipRegroup"],
	Enums.CompanionOrder.GO_TO: ["GO TO", &"OrderChipHold"],
	Enums.CompanionOrder.SCOUT: ["SCOUT", &"OrderChipScout"],
}

var _world: DungeonView = null


## Proposed: draws the marks of [param world]'s run (DungeonView calls it once).
func bind(world: DungeonView) -> void:
	_world = world
	queue_redraw()


func _process(_delta: float) -> void:
	var party := _party()
	if party != null and not party.living().is_empty():
		queue_redraw()


## Proposed addition: the chip word of [param order] ("" for Follow), for the frames and tests.
static func chip_word(order: int) -> String:
	return str((CHIPS.get(order, ["", &""]) as Array)[0])


## Proposed addition: the chip's theme variation of [param order] (OrderChipFollow for Follow).
static func chip_variation(order: int) -> StringName:
	if not CHIPS.has(order):
		return &"OrderChipFollow"
	return (CHIPS[order] as Array)[1]


func _party() -> Party:
	if _world == null or _world.bound_run() == null:
		return null
	return _world.bound_run().party


func _draw() -> void:
	var party := _party()
	if party == null:
		return
	for member: Entity in party.living():
		var view := _world.view_of(member.id)
		if view == null or not view.visible or view.fog_hidden or not view.alive:
			continue
		var alpha := view.modulate.a
		var top_left := (view.position - Vector2(16.0, 16.0)).round()
		if DRAW_RING:
			_draw_ring(top_left, alpha)
		var order := party.orders.order_of(member.id)
		if order == Enums.CompanionOrder.ATTACK:
			_draw_attack_line(view, party.orders.target_of(member.id), alpha)
		if CHIPS.has(order):
			_draw_chip(top_left, chip_word(order), chip_variation(order), alpha)


func _draw_ring(top_left: Vector2, alpha: float) -> void:
	var center := top_left + RING.position + RING.size / 2.0
	var radii := RING.size / 2.0
	var points := PackedVector2Array()
	for i: int in RING_POINTS + 1:
		var angle := TAU * float(i) / float(RING_POINTS)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	var fill := UiPalette.ALLY
	fill.a = RING_FILL_ALPHA * alpha
	draw_colored_polygon(points.slice(0, RING_POINTS), fill)
	var line := UiPalette.ALLY
	line.a = alpha
	draw_polyline(points, line, 1.0)


func _draw_attack_line(view: EntityView, target_id: int, alpha: float) -> void:
	var target := _world.view_of(target_id)
	if target == null or not target.visible or target.fog_hidden or not target.alive:
		return
	var color := UiPalette.DANGER
	color.a = alpha
	draw_dashed_line(view.position, target.position, color, 1.0, DASH)
	var box := Rect2(target.position - Vector2.ONE * TARGET_BOX / 2.0, Vector2.ONE * TARGET_BOX)
	draw_rect(box, color, false, 1.0)


func _draw_chip(top_left: Vector2, word: String, variation: StringName, alpha: float) -> void:
	var font := WorldFonts.font(WorldFonts.MICRO_BOLD)
	var font_size := WorldFonts.font_size(WorldFonts.MICRO_BOLD)
	var text_width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var width := roundf(text_width + 8.0)
	var rect := Rect2(top_left + Vector2(roundf((32.0 - width) / 2.0), CHIP_Y), Vector2(width, CHIP_HEIGHT))
	var border := UiPalette.VOID
	border.a = alpha
	draw_rect(rect.grow(1.0), border)
	var box := WorldFonts.chip_box(variation)
	if box != null:
		draw_style_box(box, rect)
	var color := WorldFonts.chip_font_color(variation)
	color.a *= alpha
	var baseline := rect.position + Vector2(4.0, roundf((CHIP_HEIGHT - font.get_height(font_size)) / 2.0)
			+ font.get_ascent(font_size))
	draw_string(font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
