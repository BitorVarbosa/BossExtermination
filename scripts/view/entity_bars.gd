class_name EntityBars
extends Node2D
## Enemy HP bars and status badges on the World-overlays layer (UI_DESIGN 2.4, 3.7, 7.5, 8.2): drawn from each
## EntityView's displayed HP and condition ids, so they change at the replayed beat, with a white loss ghost (0.15 s
## hold, 0.30 s drain); shown when damaged (setting: always), for the hovered enemy and for every visible hostile while
## aiming, where the predicted loss blinks. One drawer for every view keeps them out of the biome tint.
##
## The bar (BE, GDD §16.4): a 1-px border_lo frame of 60 × 6 canvas px at (2, 54) of the 64-px overlay cell, kept low so it
## never hides the art, around a 58 × 4 well (bar back) filled in hp. Badges: up to two DCSS brand overlays drawn at 2×
## over the cell's top-right, the second below the first. Positions are overlay pixels (Grid: world × 0.5). Everything follows the
## view's node (a walk), never its model (a lunge or a shake), and takes the view's alpha. It redraws while a view
## animates, a ghost drains or a loss preview blinks; otherwise only when a view's display changes.
## Addition (milestone 21 step 1; UI_DESIGN 33.2): a bar is drawn at its view's knock (EntityView.bar_offset: a hit
## 1 px down, a crit 2, a KNOCK world spring).

## Addition: the bar's frame offset from the cell's top-left, and its size (UI_DESIGN 3.7).
const BAR_OFFSET := Vector2(2.0, 54.0)
const BAR_SIZE := Vector2(60.0, 6.0)
## Addition: the fill's width and height inside the frame (BE: 58 × 4).
const FILL_WIDTH := 58.0
const FILL_HEIGHT := 4.0
## BE: the view's DD-pixel knock is drawn this many canvas pixels a DD pixel (GDD §16.4: knock 2 / 4 canvas px).
const KNOCK_SCALE := 2.0
## Addition: the predicted-loss blink of UI_DESIGN 8.4 (100 / 40 %, period 0.5 s; static with Reduce flashing).
const LOSS_BLINK_PERIOD := 0.5
const LOSS_BLINK_LOW := 0.4
## Addition: how far the second badge sits below the first (the DCSS brand icons fill the top-right corner).
const BADGE_STACK_DY := 20.0

var _world: WorldView = null
var _always: bool = false
var _forced := PackedInt32Array()
var _hovered: int = 0
var _loss: Dictionary = {}


func _process(_delta: float) -> void:
	if _world == null:
		return
	if not _loss.is_empty() or _any_live_change():
		queue_redraw()


## Proposed: The world whose views it draws.
func bind(world: WorldView) -> void:
	_world = world
	queue_redraw()


## Proposed: The Enemy health bars setting: Always (true) or When damaged.
func set_always(on: bool) -> void:
	if on == _always:
		return
	_always = on
	queue_redraw()


## Proposed: Views whose bars show whatever their HP (every visible hostile while aiming).
func set_forced(ids: PackedInt32Array) -> void:
	if ids == _forced:
		return
	_forced = ids.duplicate()
	queue_redraw()


## Proposed: The hovered enemy (its bar shows); 0 clears.
func set_hovered(id: int) -> void:
	if id == _hovered:
		return
	_hovered = id
	queue_redraw()


## Proposed: {entity id: predicted loss} blinking on the bars while aiming (7.5); empty clears.
func set_loss_preview(previews: Dictionary) -> void:
	if previews == _loss:
		return
	_loss = previews.duplicate()
	queue_redraw()


## Proposed: Redraws from the views' displayed values.
func refresh() -> void:
	queue_redraw()


## Addition: whether [param view]'s bar shows now (UI_DESIGN 3.7): a living, visible combatant other than the hero,
## not at 0 HP, damaged (or the Always setting), forced while aiming, or hovered.
func shows_bar(view: EntityView) -> bool:
	if view == null or view.is_hero or not view.has_stats or not view.alive or view.fog_hidden:
		return false
	if not view.visible or view.modulate.a <= 0.0:
		return false
	var hp := view.displayed_hp()
	if hp.y <= 0.0 or hp.x <= 0.0:
		return false
	if _always or hp.x < hp.y or view.entity_id == _hovered or _forced.has(view.entity_id):
		return true
	return _loss.has(view.entity_id)


## Addition: the bar's frame rect of [param view] in world space (whole pixels).
static func bar_rect(view: EntityView) -> Rect2:
	var top_left := (view.position * Grid.ZOOM - Vector2(Grid.OVERLAY_CELL, Grid.OVERLAY_CELL) / 2.0).round()
	return Rect2(top_left + BAR_OFFSET, BAR_SIZE)


## Addition: the fill width in whole pixels of [param value] out of [param maximum] (at least 1 px while above 0), in a
## well [param width] wide (the enemy bar's by default).
static func fill_width(value: float, maximum: float, width: float = FILL_WIDTH) -> float:
	if maximum <= 0.0 or value <= 0.0:
		return 0.0
	return clampf(maxf(1.0, roundf(width * value / maximum)), 0.0, width)


func _any_live_change() -> bool:
	var now := UiMotion.now()
	for view: EntityView in _world.view_array():
		if not is_instance_valid(view):
			continue
		if view.is_animating() or view.has_ghost(now):
			return true
	return false


func _draw() -> void:
	if _world == null:
		return
	var now := UiMotion.now()
	var blink_alpha := 1.0
	if not _loss.is_empty() and not EntityView.reduce_flashing:
		blink_alpha = 1.0 if UiMotion.blink(now, LOSS_BLINK_PERIOD) else LOSS_BLINK_LOW
	for view: EntityView in _world.view_array():
		if not is_instance_valid(view) or not view.visible or view.fog_hidden:
			continue
		var alpha := view.modulate.a
		if alpha <= 0.0:
			continue
		_draw_badges(view, alpha)
		if shows_bar(view):
			_draw_bar(view, alpha, now, blink_alpha)


func _draw_badges(view: EntityView, alpha: float) -> void:
	if not view.alive:
		return
	var badges := view.badges()
	if badges.is_empty():
		return
	var top_left := (view.position * Grid.ZOOM - Vector2(Grid.OVERLAY_CELL, Grid.OVERLAY_CELL) / 2.0).round()
	var tint := Color(1.0, 1.0, 1.0, alpha)
	for i in badges.size():
		var badge := badges[i]
		if badge != null:
			draw_texture_rect(badge, Rect2(top_left + Vector2(0.0, BADGE_STACK_DY * i), badge.get_size() * 2.0), false,
					tint)


func _draw_bar(view: EntityView, alpha: float, now: float, blink_alpha: float) -> void:
	var frame := bar_rect(view)
	# Milestone 21 step 1 (UI_DESIGN 33.2): a hit knocks the bar down 1 px, a crit 2 (the view's world spring).
	frame.position += view.bar_offset() * KNOCK_SCALE
	var hp := view.displayed_hp()
	var width := frame.size.x - 2.0
	var well := Rect2(frame.position + Vector2.ONE, Vector2(width, FILL_HEIGHT))
	draw_rect(frame, _alpha(UiPalette.BORDER_LO, alpha))
	draw_rect(well, _alpha(UiPalette.BAR_BACK, alpha))
	var fill := fill_width(hp.x, hp.y, width)
	if fill > 0.0:
		draw_rect(Rect2(well.position, Vector2(fill, FILL_HEIGHT)), _alpha(UiPalette.HP, alpha))
	var ghost := fill_width(view.ghost_value(now), hp.y, width)
	if ghost > fill:
		draw_rect(Rect2(well.position + Vector2(fill, 0.0), Vector2(ghost - fill, FILL_HEIGHT)),
				_alpha(Color.WHITE, alpha))
	if _loss.has(view.entity_id) and fill > 0.0:
		var loss := float(_loss[view.entity_id])
		var after := fill_width(maxf(0.0, hp.x - loss), hp.y, width)
		if fill > after:
			draw_rect(Rect2(well.position + Vector2(after, 0.0), Vector2(fill - after, FILL_HEIGHT)),
					_alpha(UiPalette.HP_THREAT, alpha * blink_alpha))


static func _alpha(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)
