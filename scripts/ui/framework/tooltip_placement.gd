class_name TooltipPlacement
extends RefCounted
## Where a tooltip panel goes (UI_DESIGN 5.3), as pure functions so the rule is unit-tested headless. A panel is
## anchored to its owner's rect, never to the pointer, with a 4-px gap. The sides of the owner kind are tried in
## order and the first that fits wins; a side fits when the panel fits between the anchor (or its frame: the
## sidebar, a docked window) and the edge of the bounds on that side, and the panel fits across the bounds. Along the
## side the panel is aligned with the anchor's top (left and right sides) or left edge (above and below), then slid
## to stay 4 px inside the bounds, so it never covers its anchor. When no side fits, the last side is used and the
## panel is clamped 4 px inside the bounds. Rects to avoid (the hero's cell), and the anchor itself, make a side not
## fit when it would cover them.
##
## With rects to avoid ("never over the hero's cell", 5.3 world owners) the clamped last side is the last resort only
## (wave-4 integration: the look tooltip of a Goblin at a room's top-left corner covered the hero two cells below-right
## of it). Each side that fits offers more spots: the panel aligned with the anchor's other edge (bottom-aligned beside
## it, right-aligned above or below it), slid just past each rect to avoid along the side, and each of these moved away
## from the anchor just past each rect to avoid (wave 5: further right of the hint chip); of the spots that stay
## inside the bounds and cover neither a rect to avoid nor the anchor, the one nearest the anchor wins (whole pixels;
## ties keep the side order). Else every one of these spots, each side's usual one first, is clamped inside the
## bounds: the first that misses the rects to avoid and the anchor, else the first that misses the rects to avoid (the
## rects to avoid outrank the anchor: the hero's cell is never covered while any of these spots leaves it clear).
## Without rects to avoid nothing changes: the last side is clamped. The target card follows the same idea (3.4).
##
## The comparison panel (5.3) sits beside the main panel on the side away from the anchor, top-aligned; if it does
## not fit there, below the main panel, then above it; if none of these fits, the main panel slides along its side
## (never over its anchor) until both fit one above the other ([method place_pair]), so the comparison never covers
## the item it is compared with. Stacked under or over a main panel that stands left of its anchor (left of a
## right-dock window or of the sidebar), a wider comparison is aligned with the main panel's right edge, so it never
## reaches past it toward the anchor and its frame (wave-4 integration: a wider comparison under a narrow Bag tooltip
## covered the Character window's stat strip). Only a canvas too small for both is clamped. Never instantiated.

## Space between the anchor (or frame) and the panel.
const GAP := 4.0
## Distance the panel keeps from the bounds' edges.
const MARGIN := 4.0

## Side: left of the anchor or frame.
const LEFT := &"left"
## Side: right of the anchor or frame.
const RIGHT := &"right"
## Side: above the anchor.
const ABOVE := &"above"
## Side: below the anchor.
const BELOW := &"below"

## The sides tried for every placement kind, in order (UI_DESIGN 5.3).
const SIDES := {
	TooltipContent.Placement.SIDEBAR: [LEFT, BELOW, ABOVE],
	TooltipContent.Placement.HOTBAR: [LEFT, ABOVE, BELOW],
	TooltipContent.Placement.RIGHT_DOCK: [LEFT, RIGHT, BELOW, ABOVE],
	TooltipContent.Placement.LEFT_DOCK: [RIGHT, LEFT, BELOW, ABOVE],
	TooltipContent.Placement.WORLD: [RIGHT, LEFT, ABOVE, BELOW],
	TooltipContent.Placement.MENU: [RIGHT, LEFT, BELOW, ABOVE],
}


## The panel's top-left corner. [param panel_size]: the laid-out panel; [param anchor]: the owner's rect;
## [param kind]: a [enum TooltipContent.Placement]; [param bounds]: the area to stay inside (the canvas, or the map
## area for world owners); [param frame]: the rect whose left and right edges are used for the horizontal sides
## (empty = the anchor); [param avoid]: rects the panel must not cover (when no side fits, see the script's
## description). Coordinates are canvas pixels; the result is whole pixels.
static func place(panel_size: Vector2, anchor: Rect2, kind: int, bounds: Rect2, frame: Rect2 = Rect2(),
		avoid: Array[Rect2] = []) -> Vector2:
	var sides: Array = SIDES.get(kind, SIDES[TooltipContent.Placement.MENU])
	var side_frame := frame if frame.has_area() else anchor
	var last := Vector2.ZERO
	for side: StringName in sides:
		var candidate := _candidate(side, panel_size, anchor, side_frame, bounds)
		last = candidate
		if _accepts(side, candidate, panel_size, anchor, side_frame, bounds, avoid):
			return candidate.floor()
	var spot: Variant = _avoiding_spot(sides, panel_size, anchor, side_frame, bounds, avoid)
	if spot != null:
		return (spot as Vector2).floor()
	return clamp_inside(last, panel_size, bounds).floor()


## The side [method place] chose for these arguments ([constant LEFT], [constant RIGHT], [constant ABOVE],
## [constant BELOW]), or [code]&""[/code] when no side fit with its usual alignment (the panel was then moved off the
## rects to avoid, or clamped).
static func chosen_side(panel_size: Vector2, anchor: Rect2, kind: int, bounds: Rect2, frame: Rect2 = Rect2(),
		avoid: Array[Rect2] = []) -> StringName:
	var sides: Array = SIDES.get(kind, SIDES[TooltipContent.Placement.MENU])
	var side_frame := frame if frame.has_area() else anchor
	for side: StringName in sides:
		var candidate := _candidate(side, panel_size, anchor, side_frame, bounds)
		if _accepts(side, candidate, panel_size, anchor, side_frame, bounds, avoid):
			return side
	return &""


## The comparison panel's top-left corner for a main panel that stays at [param main_rect], shown for
## [param anchor]: beside it away from the anchor, else below it, else above it, else clamped inside the bounds (it
## may then cover the main panel: the presenter uses [method place_pair], which moves the main panel instead).
static func place_compare(compare_size: Vector2, main_rect: Rect2, anchor: Rect2, bounds: Rect2) -> Vector2:
	var spot: Variant = _compare_spot(compare_size, main_rect, anchor, bounds)
	if spot != null:
		return spot as Vector2
	var x := _stack_x(compare_size.x, main_rect, anchor, bounds.grow(-MARGIN))
	return clamp_inside(Vector2(x, main_rect.end.y + GAP), compare_size, bounds).floor()


## Both panels' top-left corners, [code][main, compare][/code], for a comparison panel of [param compare_size] and a
## main panel placed at [param main_rect] for [param anchor] (UI_DESIGN 5.3): the comparison beside the main panel
## away from the anchor, else below it, else above it (the main panel stays); else the main panel slides vertically
## (the least distance, never over its anchor) so the two fit one above the other inside the bounds. Neither panel
## then covers the other or the anchor. A canvas too small for both keeps the main panel and clamps the comparison.
static func place_pair(compare_size: Vector2, main_rect: Rect2, anchor: Rect2, bounds: Rect2) -> Array[Vector2]:
	var main := main_rect.position
	var spot: Variant = _compare_spot(compare_size, main_rect, anchor, bounds)
	if spot != null:
		return [main, spot as Vector2]
	var inner := bounds.grow(-MARGIN)
	var stack_x := _stack_x(compare_size.x, main_rect, anchor, inner)
	var total := main_rect.size.y + GAP + compare_size.y
	if total <= inner.size.y:
		var best: Array[Vector2] = []
		var best_shift := INF
		# The comparison below the moved main panel, or above it.
		for below: bool in [true, false]:
			var top := 0.0
			if below:
				top = clampf(main.y, inner.position.y, inner.end.y - total)
			else:
				top = clampf(main.y, inner.position.y + compare_size.y + GAP, inner.end.y - main_rect.size.y)
			var moved := Rect2(Vector2(main.x, top), main_rect.size)
			var compare_y := top + main_rect.size.y + GAP if below else top - GAP - compare_size.y
			var compare := Vector2(stack_x, compare_y).floor()
			if anchor.has_area() and moved.intersects(anchor):
				continue
			if not _pair_ok(compare, compare_size, moved, anchor):
				continue
			if absf(top - main.y) < best_shift:
				best_shift = absf(top - main.y)
				best = [moved.position.floor(), compare]
		if not best.is_empty():
			return best
	return [main, clamp_inside(Vector2(stack_x, main_rect.end.y + GAP), compare_size, bounds).floor()]


## The comparison's spot beside, below or above a main panel that does not move, or null when none fits.
static func _compare_spot(compare_size: Vector2, main_rect: Rect2, anchor: Rect2, bounds: Rect2) -> Variant:
	var inner := bounds.grow(-MARGIN)
	var away_left := main_rect.get_center().x < anchor.get_center().x
	var x := main_rect.position.x - GAP - compare_size.x if away_left else main_rect.end.x + GAP
	if x >= inner.position.x and x + compare_size.x <= inner.end.x and compare_size.y <= inner.size.y:
		var beside := clamp_inside(Vector2(x, main_rect.position.y), compare_size, bounds).floor()
		if _pair_ok(beside, compare_size, main_rect, anchor):
			return beside
	var x_inside := _stack_x(compare_size.x, main_rect, anchor, inner)
	for y: float in [main_rect.end.y + GAP, main_rect.position.y - GAP - compare_size.y]:
		var stacked := Vector2(x_inside, y).floor()
		if stacked.y >= inner.position.y and stacked.y + compare_size.y <= inner.end.y \
				and _pair_ok(stacked, compare_size, main_rect, anchor):
			return stacked
	return null


## The x of a comparison stacked under or over the main panel, slid inside [param inner]: the main panel's left edge,
## except beside a main panel that stands left of its anchor (left of a right-dock window or of the sidebar), where a
## wider comparison is aligned with the main panel's right edge instead, so it never reaches past it toward the anchor
## and its frame.
static func _stack_x(compare_width: float, main_rect: Rect2, anchor: Rect2, inner: Rect2) -> float:
	var x := main_rect.position.x
	if anchor.has_area() and main_rect.end.x <= anchor.position.x:
		x = minf(x, main_rect.end.x - compare_width)
	return _clamp_x(x, compare_width, inner)


## Whether a comparison panel at [param spot] covers neither the main panel nor the anchor.
static func _pair_ok(spot: Vector2, compare_size: Vector2, main_rect: Rect2, anchor: Rect2) -> bool:
	var rect := Rect2(spot, compare_size)
	return not rect.intersects(main_rect) and not (anchor.has_area() and rect.intersects(anchor))


static func _clamp_x(x: float, width: float, inner: Rect2) -> float:
	return clampf(x, inner.position.x, maxf(inner.position.x, inner.end.x - width))


## [param top_left] moved so a panel of [param panel_size] stays [constant MARGIN] px inside [param bounds] (when the
## panel is larger than the bounds, its top-left edge wins).
static func clamp_inside(top_left: Vector2, panel_size: Vector2, bounds: Rect2) -> Vector2:
	var inner := bounds.grow(-MARGIN)
	var x := minf(top_left.x, inner.end.x - panel_size.x)
	var y := minf(top_left.y, inner.end.y - panel_size.y)
	return Vector2(maxf(x, inner.position.x), maxf(y, inner.position.y))


static func _candidate(side: StringName, panel_size: Vector2, anchor: Rect2, frame: Rect2, bounds: Rect2) -> Vector2:
	var spot := Vector2.ZERO
	match side:
		LEFT:
			spot = Vector2(frame.position.x - GAP - panel_size.x, anchor.position.y)
		RIGHT:
			spot = Vector2(frame.end.x + GAP, anchor.position.y)
		ABOVE:
			spot = Vector2(anchor.position.x, anchor.position.y - GAP - panel_size.y)
		_:
			spot = Vector2(anchor.position.x, anchor.end.y + GAP)
	return _slid_inside(side, spot, panel_size, bounds)


static func _fits(side: StringName, panel_size: Vector2, anchor: Rect2, frame: Rect2, bounds: Rect2) -> bool:
	var inner := bounds.grow(-MARGIN)
	match side:
		LEFT:
			return frame.position.x - GAP - panel_size.x >= inner.position.x and panel_size.y <= inner.size.y
		RIGHT:
			return frame.end.x + GAP + panel_size.x <= inner.end.x and panel_size.y <= inner.size.y
		ABOVE:
			return anchor.position.y - GAP - panel_size.y >= inner.position.y and panel_size.x <= inner.size.x
		_:
			return anchor.end.y + GAP + panel_size.y <= inner.end.y and panel_size.x <= inner.size.x


## Whether [param side] takes the panel at [param candidate]: it fits, and it covers neither a rect to avoid nor the
## anchor itself (an anchor outside its frame could otherwise end up under its own tooltip).
static func _accepts(side: StringName, candidate: Vector2, panel_size: Vector2, anchor: Rect2, frame: Rect2,
		bounds: Rect2, avoid: Array[Rect2]) -> bool:
	var rect := Rect2(candidate, panel_size)
	return _fits(side, panel_size, anchor, frame, bounds) and not _covers(rect, avoid) \
			and not (anchor.has_area() and rect.intersects(anchor))


## The spot [method place] takes when no side takes the panel with its usual alignment and there are rects to avoid,
## or null (no rect to avoid, or every spot covers one: the last side is then clamped). Every side that fits offers its
## other spots ([method _other_spots]); of those that stay inside the bounds and cover neither a rect to avoid nor the
## anchor, the one nearest the anchor wins ([method _gap], whole pixels; on a tie the earlier one: the kind's side
## order, then the order of [method _other_spots]). Else each side's spots (its usual one first) clamped inside the
## bounds: the first that misses the rects to avoid and the anchor, else the first that misses the rects to avoid.
##
## Wave 5: the first such spot used to win, and the spots only slid along the side. An enemy in a room's top-left
## corner, with the hero two cells below-right and the hint chip right of the cell, got its tooltip 132 px below it,
## under the hero; the panel now also moves away from the anchor past each rect to avoid, and the nearest spot wins.
static func _avoiding_spot(sides: Array, panel_size: Vector2, anchor: Rect2, frame: Rect2, bounds: Rect2,
		avoid: Array[Rect2]) -> Variant:
	if not _any_area(avoid):
		return null
	var inner := bounds.grow(-MARGIN)
	var all_spots: Array[Vector2] = []
	var nearest: Variant = null
	var nearest_gap := 0
	for side: StringName in sides:
		var usual := _candidate(side, panel_size, anchor, frame, bounds)
		var side_spots := _other_spots(side, usual, panel_size, anchor, bounds, avoid)
		if _fits(side, panel_size, anchor, frame, bounds):
			for spot: Vector2 in side_spots:
				var rect := Rect2(spot, panel_size)
				if _covers(rect, avoid) or (anchor.has_area() and rect.intersects(anchor)) or not inner.encloses(rect):
					continue
				var gap := _gap(rect, anchor)
				if nearest == null or gap < nearest_gap:
					nearest = spot
					nearest_gap = gap
		all_spots.append(usual)
		all_spots.append_array(side_spots)
	if nearest != null:
		return nearest
	var off_avoid: Variant = null
	for spot: Vector2 in all_spots:
		var clamped := clamp_inside(spot, panel_size, bounds)
		var rect := Rect2(clamped, panel_size)
		if _covers(rect, avoid):
			continue
		if not (anchor.has_area() and rect.intersects(anchor)):
			return clamped
		if off_avoid == null:
			off_avoid = clamped
	return off_avoid


## A side's spots besides its usual one ([param usual]), each slid inside the bounds along the side: aligned with the
## anchor's other edge (bottom-aligned beside it, right-aligned above or below it), then just past each rect to avoid
## (a [constant GAP] away, before or after it along the side), the nearer to the usual spot first. Then each of these
## spots, the usual one first, moved away from the anchor across the side just past each rect to avoid (further right
## of a right-side panel, further up of one above...: [method _away_values]), the nearer move first; such a spot may
## leave the bounds ([method _avoiding_spot] checks).
static func _other_spots(side: StringName, usual: Vector2, panel_size: Vector2, anchor: Rect2, bounds: Rect2,
		avoid: Array[Rect2]) -> Array[Vector2]:
	var beside := side == LEFT or side == RIGHT
	var along: Array[Vector2] = [usual]
	if beside:
		along.append(_slid_inside(side, Vector2(usual.x, anchor.end.y - panel_size.y), panel_size, bounds))
	else:
		along.append(_slid_inside(side, Vector2(anchor.end.x - panel_size.x, usual.y), panel_size, bounds))
	for spot_rect: Rect2 in avoid:
		if not spot_rect.has_area():
			continue
		var past: Array[Vector2] = []
		if beside:
			past.append(Vector2(usual.x, spot_rect.end.y + GAP))
			past.append(Vector2(usual.x, spot_rect.position.y - GAP - panel_size.y))
		else:
			past.append(Vector2(spot_rect.end.x + GAP, usual.y))
			past.append(Vector2(spot_rect.position.x - GAP - panel_size.x, usual.y))
		if past[1].distance_squared_to(usual) < past[0].distance_squared_to(usual):
			past.reverse()
		for spot: Vector2 in past:
			along.append(_slid_inside(side, spot, panel_size, bounds))
	var spots: Array[Vector2] = []
	for index in range(1, along.size()):
		spots.append(along[index])
	for across: float in _away_values(side, usual, panel_size, avoid):
		for spot: Vector2 in along:
			spots.append(Vector2(across, spot.y) if beside else Vector2(spot.x, across))
	return spots


## The coordinates across [param side] (x beside the anchor, y above or below it) that move a panel at [param usual]
## away from the anchor just past each rect to avoid, a [constant GAP] beyond it; the nearest move first. A rect
## nearer the anchor than the usual spot gives none (the panel would move toward the anchor).
static func _away_values(side: StringName, usual: Vector2, panel_size: Vector2, avoid: Array[Rect2]) -> Array[float]:
	var values: Array[float] = []
	for spot_rect: Rect2 in avoid:
		if not spot_rect.has_area():
			continue
		var value := 0.0
		var away := false
		match side:
			LEFT:
				value = spot_rect.position.x - GAP - panel_size.x
				away = value < usual.x
			RIGHT:
				value = spot_rect.end.x + GAP
				away = value > usual.x
			ABOVE:
				value = spot_rect.position.y - GAP - panel_size.y
				away = value < usual.y
			_:
				value = spot_rect.end.y + GAP
				away = value > usual.y
		if away and not values.has(value):
			values.append(value)
	var origin := usual.x if side == LEFT or side == RIGHT else usual.y
	values.sort_custom(func(a: float, b: float) -> bool: return absf(a - origin) < absf(b - origin))
	return values


## The distance between a panel at [param rect] and the anchor, rounded to whole pixels (0 when they touch or overlap):
## how far from its owner the panel reads.
static func _gap(rect: Rect2, anchor: Rect2) -> int:
	var dx := maxf(0.0, maxf(anchor.position.x - rect.end.x, rect.position.x - anchor.end.x))
	var dy := maxf(0.0, maxf(anchor.position.y - rect.end.y, rect.position.y - anchor.end.y))
	return roundi(Vector2(dx, dy).length())


## [param spot] moved along [param side] (vertically beside the anchor, horizontally above or below it) so the panel
## stays [constant MARGIN] px inside the bounds; the other coordinate is kept.
static func _slid_inside(side: StringName, spot: Vector2, panel_size: Vector2, bounds: Rect2) -> Vector2:
	var inner := bounds.grow(-MARGIN)
	var slid := spot
	if side == LEFT or side == RIGHT:
		slid.y = clampf(slid.y, inner.position.y, maxf(inner.position.y, inner.end.y - panel_size.y))
	else:
		slid.x = clampf(slid.x, inner.position.x, maxf(inner.position.x, inner.end.x - panel_size.x))
	return slid


static func _any_area(rects: Array[Rect2]) -> bool:
	for spot_rect: Rect2 in rects:
		if spot_rect.has_area():
			return true
	return false


static func _covers(rect: Rect2, avoid: Array[Rect2]) -> bool:
	for spot: Rect2 in avoid:
		if spot.has_area() and rect.intersects(spot):
			return true
	return false
