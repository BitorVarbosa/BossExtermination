class_name EdgeArrows
extends Control
## The edge arrows (UI_DESIGN 3.4, 6.11): one 8-direction UiGlyphs arrow per visible hostile whose cell lies outside the
## free rect (under a window, beyond the map edge), danger when it threatens the hero, with its threat number; at most
## six, nearest first. Hover shows the enemy's tooltip, a click looks at it.
##
## Each arrow is 10×10 on the free rect's border, 6 px inside, on the line from the free rect's centre to the enemy's
## view (the replayed picture: the arrows follow the views and the camera every frame), nudged along its border off the
## feature chip ([method set_avoid]), the toasts (read from the Overlay's toast stack every frame: toasts come and go on
## their own timers, on the layer above) and each other; the arrow and its threat number move together. Its threat
## number is a 13-px ThreatChip on the inner side. The threats are recomputed when the HUD refreshes ([method refresh]),
## the positions every frame.
##
## While aiming ([method set_aiming], from the HUD's targeting signals) the arrows stay drawn but let the mouse through:
## an arrow sits over a map cell near the free rect's border, look mode does not start while aiming, and every click on
## the map aims (and casts) there, so an arrow taking the click would swallow the aim at the cell under it.

## Proposed addition: The most arrows shown.
const MAX_ARROWS := 6
## Proposed addition: An arrow's side.
const ARROW_SIZE := 10
## Proposed addition: The distance from the free rect's border.
const INSET := 6
## Proposed addition: The gap between an arrow and its threat chip.
const CHIP_GAP := 2
## Proposed addition: The margin kept around a toast.
const TOAST_MARGIN := 2.0
## Proposed addition: The footer of an arrow's enemy tooltip: what a click on it does (3.4: look mode), not the world
## click.
const ARROW_FOOTER := "CLICK: LOOK"

var _ctx: WorldContext = null
var _free: Rect2 = Rect2()
var _items: Array[EdgeArrowItem] = []
var _threats: Dictionary[int, Dictionary] = {}
var _avoid: Array[Rect2] = []
# This frame's blockers: the set_avoid rects, the visible toasts and the arrows already placed (reused every frame).
var _blockers: Array[Rect2] = []
var _aiming: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for i in MAX_ARROWS:
		var item := EdgeArrowItem.new()
		item.visible = false
		item.clicked_arrow.connect(_on_arrow_clicked)
		item.tooltip_provider = _arrow_tip
		add_child(item)
		_items.append(item)


## Proposed: Binds the arrows.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx


## Proposed: Places the arrows on [param free_rect]'s border (canvas coordinates) and recomputes the enemies'
## threats. BE phase D4: only the threats of the creatures that get an arrow are asked (through the HUD's threat
## snapshot of this refresh, HudThreats), at most once each until the next refresh; a creature that leaves the free rect
## later asks for its own then. Before D4 every creature in view was asked on every refresh, three times a round.
func refresh(free_rect: Rect2) -> void:
	_free = free_rect
	_threats.clear()
	_update()
	for item: EdgeArrowItem in _items:
		if item.visible and Overlay.is_tooltip_owner(item):
			var content := _arrow_tip(item)
			if content != null:
				Overlay.refresh_tooltip(item, content)


## BE phase D4: places the arrows on [param free_rect]'s border without asking the threats again (the HUD's placement
## of the map-area elements: the free rect or the feature chip moved).
func set_free(free_rect: Rect2) -> void:
	_free = free_rect
	_update()


## Proposed addition: Rects (canvas coordinates) the arrows keep off besides the toasts, which they read themselves:
## the feature chip.
func set_avoid(rects: Array[Rect2]) -> void:
	_avoid = rects


## Addition: whether the player is aiming: the arrows then let the mouse through to the cells under them (no hover
## tooltip, no click), and take it again once the targeting ends.
func set_aiming(aiming: bool) -> void:
	_aiming = aiming
	for item: EdgeArrowItem in _items:
		item.set_passive(aiming)


## Addition: whether the arrows let the mouse through (aiming).
func is_aiming() -> bool:
	return _aiming


## Proposed addition: The tooltip of [param item] (5.6.4 with the arrow's footer and the replayed HP), or null.
func arrow_tip(item: EdgeArrowItem) -> TooltipContent:
	return _arrow_tip(item)


## Proposed addition: The arrows shown, nearest first (tests): {id, glyph, danger, number, rect (the arrow), bounds
## (the arrow and its threat chip), item}.
func shown_arrows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: EdgeArrowItem in _items:
		if item.visible:
			out.append({"id": item.entity_id, "glyph": item.glyph, "danger": item.danger, "number": item.number_text(),
					"rect": Rect2(item.position + item.arrow_offset(), Vector2(ARROW_SIZE, ARROW_SIZE)),
					"bounds": Rect2(item.position, item.size), "item": item})
	return out


## Proposed addition: Where an arrow pointing at canvas point [param target] sits on [param free_rect]'s border (its
## top-left), 6 px inside, on the line from the rect's centre; pure, for tests.
static func arrow_spot(free_rect: Rect2, target: Vector2) -> Vector2:
	var inner := free_rect.grow(-(INSET + ARROW_SIZE / 2.0))
	var center := inner.get_center()
	var d := target - center
	if d.is_zero_approx():
		return (center - Vector2(ARROW_SIZE, ARROW_SIZE) / 2.0).floor()
	var scale_x := INF if is_zero_approx(d.x) else (inner.size.x / 2.0) / absf(d.x)
	var scale_y := INF if is_zero_approx(d.y) else (inner.size.y / 2.0) / absf(d.y)
	var spot := center + d * minf(scale_x, scale_y)
	return (spot - Vector2(ARROW_SIZE, ARROW_SIZE) / 2.0).floor()


func _process(_delta: float) -> void:
	if _ctx != null:
		_update()


func _update() -> void:
	var used := 0
	var collected := false
	if _ctx != null and _ctx.world != null and is_instance_valid(_ctx.world) and _ctx.hud != null and _free.has_area() \
			and _ctx.run != null:
		var center := _free.get_center()
		# BE phase C3 (GDD §4.11): a visible boss gets its arrow first, in the hunt's colour.
		var session := HuntStatus.session_of(_ctx.run)
		var boss_id := session.boss_spawn.boss_id if session != null and session.boss_spawn != null else 0
		var ids := _ctx.hud.in_view().entity_ids()
		if boss_id != 0 and ids.has(boss_id):
			ids.remove_at(ids.find(boss_id))
			ids.insert(0, boss_id)
		for id: int in ids:
			if used >= MAX_ARROWS:
				break
			var view := _ctx.world.view_of(id)
			if view == null or not view.visible or view.fog_hidden:
				continue
			var spot := view.get_global_transform_with_canvas().origin
			var cell_rect := Rect2(spot - Vector2(16, 16), Vector2(32, 32))
			if _free.encloses(cell_rect):
				continue
			if not collected:
				_collect_blockers()
				collected = true
			var threat := _threat_of(id)
			var danger := HudTooltips.is_damaging(threat)
			var number := ""
			if danger and bool(Settings.get_value(Settings.THREAT_PREVIEW)):
				number = UiFormat.amount(float(threat.get("damage", 0.0)))
			var item := _items[used]
			item.show_arrow(id, UiGlyphs.arrow_for(spot - center), danger, number, id == boss_id)
			var arrow := arrow_spot(_free, spot)
			var side := _chip_side(arrow)
			# Whole pixels: a toast's y can be fractional during its entry motion.
			arrow = _nudge(arrow, item.chip_width(), side).floor()
			item.place(arrow, side, _free)
			_blockers.append(footprint(arrow, item.chip_width(), side).grow(1.0))
			used += 1
	for i in range(used, _items.size()):
		if _items[i].visible:
			_items[i].hide_arrow()


# BE phase D4: the threat of [param id] shown on its arrow, asked once per refresh (HudThreats inside the HUD's
# refresh pass, the core otherwise).
func _threat_of(id: int) -> Dictionary:
	if _threats.has(id):
		return _threats[id]
	var answer: Dictionary = {}
	if _ctx != null and _ctx.run != null:
		if _ctx.hud != null and is_instance_valid(_ctx.hud):
			answer = _ctx.hud.threats().of(id, _ctx.run)
		elif _ctx.run.queries != null:
			answer = _ctx.run.queries.threat_of(id)
	_threats[id] = answer
	return answer


## Proposed addition: The rect an arrow at [param arrow] (its top-left) covers with its threat chip [param chip_width]
## wide (0: none) on [param chip_side] (SIDE_LEFT or SIDE_RIGHT), canvas coordinates.
static func footprint(arrow: Vector2, chip_width: float, chip_side: int) -> Rect2:
	var rect := Rect2(arrow, Vector2(ARROW_SIZE, ARROW_SIZE))
	if chip_width <= 0.0:
		return rect
	var chip_y := arrow.y + floorf((ARROW_SIZE - EdgeArrowItem.CHIP_HEIGHT) / 2.0)
	var chip_x := arrow.x - CHIP_GAP - chip_width if chip_side == SIDE_LEFT else arrow.x + ARROW_SIZE + CHIP_GAP
	return rect.merge(Rect2(chip_x, chip_y, chip_width, EdgeArrowItem.CHIP_HEIGHT))


# This frame's blockers before any arrow is placed: the set_avoid rects and the visible toasts, grown 2 px.
func _collect_blockers() -> void:
	_blockers.clear()
	_blockers.append_array(_avoid)
	var stack := Overlay.toast_stack() if Overlay != null else null
	if stack == null or not stack.is_visible_in_tree():
		return
	for toast: ToastView in stack.toasts():
		if toast.visible:
			_blockers.append(toast.get_global_rect().grow(TOAST_MARGIN))


# Moves an arrow (with its threat chip) along the border it sits on until it clears the blockers: up (left on the top
# and bottom borders) past the blocker, or down (right) when that would leave the border.
func _nudge(arrow: Vector2, chip_width: float, chip_side: int) -> Vector2:
	var spot := arrow
	var low := _free.position + Vector2(INSET, INSET)
	var high := _free.end - Vector2(INSET + ARROW_SIZE, INSET + ARROW_SIZE)
	var vertical_edge := absf(spot.x - low.x) < 1.0 or absf(spot.x - high.x) < 1.0
	for _attempt in 12:
		var rect := footprint(spot, chip_width, chip_side)
		var blocker := Rect2()
		for other: Rect2 in _blockers:
			if other.intersects(rect):
				blocker = other
				break
		if not blocker.has_area():
			return spot
		if vertical_edge:
			var up := blocker.position.y - (rect.end.y - spot.y) - 1.0
			spot.y = up if up >= low.y else blocker.end.y + (spot.y - rect.position.y) + 1.0
		else:
			var back := blocker.position.x - (rect.end.x - spot.x) - 1.0
			spot.x = back if back >= low.x else blocker.end.x + (spot.x - rect.position.x) + 1.0
		spot = spot.clamp(low, high)
	return spot


# The side of the arrow its threat chip goes on: toward the inside of the free rect.
func _chip_side(arrow: Vector2) -> int:
	return SIDE_LEFT if arrow.x > _free.get_center().x else SIDE_RIGHT


func _arrow_tip(item: EdgeArrowItem) -> TooltipContent:
	if _ctx == null or _ctx.run == null or item.entity_id == 0:
		return null
	var e := _ctx.run.registry.get_entity(item.entity_id) if _ctx.run.registry != null else null
	if e == null:
		return null
	var content := HudTooltips.enemy_tip(e, _ctx, ARROW_FOOTER)
	if content == null:
		return null
	content.placement = TooltipContent.Placement.WORLD
	content.bounds_rect = _ctx.hud.map_area_rect()
	return content


func _on_arrow_clicked(id: int) -> void:
	if _ctx == null or _ctx.look == null or _ctx.run == null:
		return
	var e := _ctx.run.registry.get_entity(id) if _ctx.run.registry != null else null
	if e != null:
		_ctx.look.begin(e.cell, id)
