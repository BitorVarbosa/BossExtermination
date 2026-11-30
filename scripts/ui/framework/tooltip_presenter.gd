class_name TooltipPresenter
extends Control
## The single tooltip presenter on the Overlay's Tooltips layer (UI_DESIGN 5.1-5.4, DECISIONS U6), behind
## Overlay.show_tooltip / hide_tooltip / refresh_tooltip. It owns the timing (the show delay from Settings, the warm
## sweep, instant keyboard shows), the owner tokens (only the owner that asked for a tooltip can hide it: a stale
## owner leaving late never hides another owner's tooltip), the placement (TooltipPlacement, after the panel was
## laid out hidden for one frame), the comparison panel while Shift is held, and every hiding rule it can see itself:
## any mouse press, the owner freed or hidden, a Control owner moving (its window scrolled or closed), and blocks set
## by other systems (targeting, a drag, a replay for world owners). A world owner (a Node2D view) that moves is
## followed instead.
##
## An owner is a Control, another CanvasItem (an entity view), or a stable key such as an entity id (an int); a key
## owner needs [member TooltipContent.anchor_rect]. Mouse-transparent: it never takes input.

## A tooltip that hid less than this many seconds ago makes the next one show at once (the warm sweep).
const WARM_SECONDS := 0.30
## The side of the anchor of a CanvasItem owner that is not a Control (an entity view centred on its cell). BE phase
## C4 (GDD §15.1, C2's request): a 128-px cell drawn at zoom 0.5 is 64 canvas px.
const WORLD_CELL := 64.0
## BE phase C4 (GDD §15.5): DH's pop, a +3 /s scale kick on k 150 / c 10 (about ×1.126 at 0.10 s), pivoting on the
## edge that faces the anchor; refreshes never re-pop; Interface motion Off: none (UiSpring draws at rest).
const POP_KICK := 3.0
## BE phase C4: the spring channel of the pop.
const POP_CHANNEL := &"tooltip_pop"
## BE phase C4 (GDD §15.1's exclusive windows): the layer the tooltips move to while an exclusive window on the modal
## stack (the World Map, a POI dialog) is open, so its markers and reward wells keep their tooltips (under the toasts).
const LIFTED_LAYER := 55
## The tooltips' own layer (Overlay.LAYER_TOOLTIPS).
const OWN_LAYER := 30

## Emitted when a tooltip became visible (after its layout frame).
signal tooltip_shown(tip_owner: Variant)
## Emitted when the visible tooltip hid.
signal tooltip_hidden

var _pending_key: String = ""
var _pending_owner: Variant = null
var _pending_content: TooltipContent = null
var _pending_left: float = 0.0
var _key: String = ""
var _owner: Variant = null
var _owner_ref: WeakRef = null
var _content: TooltipContent = null
var _view: TooltipView = null
var _compare_view: TooltipView = null
var _layout_frames: int = 0
# Frames left before the panels are placed again after a refresh (DECISIONS UL21, the user's third list of 2026-11-14:
# the comparison Shift shows ran past the screen's edge): its rich rows report their height a frame late, so it is
# measured again then, and a comparison that just appeared stays hidden until it is.
var _settle_frames: int = 0
var _anchor: Rect2 = Rect2()
var _shift: bool = false
var _last_hide_ms: int = -1000000
var _blocks: Dictionary = {}
# BE phase C4: the exclusive windows that lift the tooltip layer over the modals (instance id → true).
var _lifts: Dictionary = {}
var _pop: UiSpring = null


## BE phase C4: lifts the tooltips' layer over the modal stack while [param window] (an exclusive window: the World
## Map, a POI dialog) is open ([param on] true), and lowers it back when no such window is left.
static func lift_over_modal(window: Object, on: bool) -> void:
	var presenter: TooltipPresenter = Overlay.tooltips()
	if presenter != null and window != null:
		presenter.set_lift(window.get_instance_id(), on)


## BE phase C4: the lift's bookkeeping ([method lift_over_modal]).
func set_lift(key: int, on: bool) -> void:
	if on:
		_lifts[key] = true
	else:
		_lifts.erase(key)
	var layer := _canvas_layer()
	if layer != null:
		layer.layer = LIFTED_LAYER if not _lifts.is_empty() else OWN_LAYER


## BE phase C4: whether the tooltips are lifted over the modals now.
func is_lifted() -> bool:
	return not _lifts.is_empty()


## BE phase C4: the pop's spring of the shown tooltip (tests; null before the first pop).
func pop_spring() -> UiSpring:
	return _pop


func _canvas_layer() -> CanvasLayer:
	var node: Node = get_parent()
	while node != null and not (node is CanvasLayer):
		node = node.get_parent()
	return node as CanvasLayer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_view = TooltipView.new()
	_view.visible = false
	add_child(_view)
	_compare_view = TooltipView.new()
	_compare_view.visible = false
	add_child(_compare_view)


## Asks for [param content] to show for [param tip_owner]: after the tooltip delay, at once for a warm sweep or when
## [param immediate] (a keyboard cursor). The same owner showing again refreshes the content in place. Ignored while
## a block applies.
func request(tip_owner: Variant, content: TooltipContent, immediate: bool = false) -> void:
	var key := owner_key(tip_owner)
	if key.is_empty() or content == null or _blocked_for(content):
		return
	if key == _key and (_view.visible or _layout_frames > 0):
		refresh(tip_owner, content)
		return
	_pending_key = key
	_pending_owner = tip_owner
	_pending_content = content
	var warm := Time.get_ticks_msec() - _last_hide_ms < int(WARM_SECONDS * 1000.0)
	_pending_left = 0.0 if immediate or warm or is_showing() else _delay()
	if _pending_left <= 0.0:
		_show_pending()


## Hides the tooltip of [param tip_owner] (shown or pending). An owner that is not the current one changes nothing.
func hide_for(tip_owner: Variant) -> void:
	var key := owner_key(tip_owner)
	if key.is_empty():
		return
	if key == _pending_key:
		_clear_pending()
	if key == _key:
		hide_now()


## Replaces the content of [param tip_owner]'s tooltip in place (only when that owner's tooltip is shown); the panel
## keeps its position unless its size changes.
func refresh(tip_owner: Variant, content: TooltipContent) -> void:
	var key := owner_key(tip_owner)
	if key.is_empty() or content == null:
		return
	if key == _pending_key:
		_pending_content = content
	if key != _key or not (_view.visible or _layout_frames > 0):
		return
	_content = content
	var old_size := _view.size
	var had_compare := _compare_view.visible
	_build_views()
	if _layout_frames == 0:
		_view.reset_size()
		# A new size, or the comparison panel appearing or going (Shift), places the pair again: the main panel may
		# have moved to make room for the comparison and goes back beside its anchor without it.
		if _view.get_combined_minimum_size() != old_size or _compare_view.visible != had_compare:
			_place()
		else:
			_place_compare()
		if _compare_view.visible and not had_compare:
			_compare_view.modulate = Color(1, 1, 1, 0)
		_settle_frames = 1


## Hides whatever shows or waits, whoever owns it (a press, a drag, a context menu, a modal, targeting).
func hide_now() -> void:
	_clear_pending()
	var was_visible := _view != null and (_view.visible or _layout_frames > 0)
	_key = ""
	_owner = null
	_owner_ref = null
	_content = null
	_layout_frames = 0
	_settle_frames = 0
	if _view != null:
		_view.visible = false
		_compare_view.visible = false
	if was_visible:
		_last_hide_ms = Time.get_ticks_msec()
		tooltip_hidden.emit()


## Blocks tooltips for [param reason] while [param blocked] (several reasons may block at once); a block hides the
## current tooltip. With [param world_only] only world owners (Placement.WORLD) are blocked: a replay in progress
## would make them describe the future (UI_DESIGN 5.2).
func block(reason: StringName, blocked: bool, world_only: bool = false) -> void:
	if blocked:
		_blocks[reason] = world_only
		if _content != null and _blocked_for(_content):
			hide_now()
		if _pending_content != null and _blocked_for(_pending_content):
			_clear_pending()
	else:
		_blocks.erase(reason)


## Lifts every block (Overlay.reset).
func clear_blocks() -> void:
	_blocks.clear()


## Back to the start state (Overlay.reset): nothing shown or pending, no block, and no warm sweep carried over.
func reset() -> void:
	hide_now()
	_blocks.clear()
	_last_hide_ms = -1000000


## Whether a tooltip is visible (or laying out its first frame).
func is_showing() -> bool:
	return _view != null and (_view.visible or _layout_frames > 0)


## Whether a tooltip waits for its delay.
func is_pending() -> bool:
	return not _pending_key.is_empty()


## Whether [param tip_owner]'s tooltip is shown (or laying out) or waits for its delay: [method refresh] only does
## something for such an owner, so callers can skip building a content nobody shows.
func owns(tip_owner: Variant) -> bool:
	var key := owner_key(tip_owner)
	if key.is_empty():
		return false
	return key == _pending_key or (key == _key and is_showing())


## The owner of the shown tooltip (null when none).
func current_owner() -> Variant:
	return _owner if not _key.is_empty() else null


## The content of the shown tooltip (null when none).
func current_content() -> TooltipContent:
	return _content


## The main panel (for tests and the gallery).
func view() -> TooltipView:
	return _view


## The comparison panel (for tests and the gallery).
func compare_view() -> TooltipView:
	return _compare_view


## The stable key of an owner: a live Object by instance id, an int or a string by value; "" for anything else (a
## freed object included: it is tested before any cast, since casting a freed instance is a script error).
static func owner_key(tip_owner: Variant) -> String:
	match typeof(tip_owner):
		TYPE_OBJECT:
			if not is_instance_valid(tip_owner):
				return ""
			return "o%d" % (tip_owner as Object).get_instance_id()
		TYPE_INT:
			return "i%d" % int(tip_owner)
		TYPE_STRING, TYPE_STRING_NAME:
			return "s" + str(tip_owner)
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		hide_now()


func _process(delta: float) -> void:
	if not _pending_key.is_empty():
		_pending_left -= delta
		if _pending_left <= 0.0:
			_show_pending()
			# Built in this call: laid out hidden until the next frame, as an immediate tooltip is (UI_DESIGN 5.2).
			return
	if _key.is_empty():
		return
	if not _owner_alive():
		hide_now()
		return
	if _layout_frames > 0:
		_layout_frames -= 1
		if _layout_frames == 0:
			_view.reset_size()
			_place()
			_view.modulate = Color.WHITE
			_compare_view.modulate = Color.WHITE
			_play_pop()
			tooltip_shown.emit(_owner)
		return
	if _settle_frames > 0:
		_settle_frames -= 1
		if _settle_frames == 0:
			_view.reset_size()
			_place()
			_compare_view.modulate = Color.WHITE
	var anchor := _anchor_of(_owner, _content)
	if anchor != _anchor:
		if _owner is Control or _owner_ref == null:
			hide_now()
			return
		_place()
	var shift := Input.is_key_pressed(KEY_SHIFT)
	if shift != _shift:
		_shift = shift
		if _content.compare != null or _content.has_shift_rows():
			refresh(_owner, _content)


func _show_pending() -> void:
	var tip_owner: Variant = _pending_owner
	var content := _pending_content
	var key := _pending_key
	_clear_pending()
	if owner_key(tip_owner) != key:
		return
	_key = key
	_owner = tip_owner
	_owner_ref = weakref(tip_owner) if tip_owner is Object else null
	_content = content
	_shift = Input.is_key_pressed(KEY_SHIFT)
	_build_views()
	# Laid out hidden for one frame: fit_content reports its height a frame late (UI_DESIGN 5.2).
	_view.modulate = Color(1, 1, 1, 0)
	_compare_view.modulate = Color(1, 1, 1, 0)
	_layout_frames = 1


func _build_views() -> void:
	_view.visible = true
	_view.show_content(_content, _shift)
	var compare := _content.compare if _shift else null
	_compare_view.visible = compare != null
	if compare != null:
		_compare_view.show_content(compare, _shift, _content.compare_header)


func _place() -> void:
	_anchor = _anchor_of(_owner, _content)
	var bounds := _bounds_of(_content)
	_view.reset_size()
	var panel_size := _view.get_combined_minimum_size()
	_view.size = panel_size
	_view.position = TooltipPlacement.place(panel_size, _anchor, _content.placement, bounds, _content.frame_rect,
			_content.avoid_rects)
	_place_compare()


## Places the comparison panel beside, below or above the main panel; when none fits, the main panel slides along its
## side to make room (TooltipPlacement.place_pair), so the comparison never covers the item it is compared with.
func _place_compare() -> void:
	if not _compare_view.visible:
		return
	_compare_view.reset_size()
	var compare_size := _compare_view.get_combined_minimum_size()
	_compare_view.size = compare_size
	var spots := TooltipPlacement.place_pair(compare_size, Rect2(_view.position, _view.size), _anchor,
			_bounds_of(_content))
	_view.position = spots[0]
	_compare_view.position = spots[1]


# BE phase C4 (GDD §15.5): DH's pop as the tooltip appears, pivoting on the edge that faces its anchor; the comparison
# panel pops with it about the same edge. Refreshes never re-pop (only a new show calls this).
func _play_pop() -> void:
	if _pop == null:
		_pop = UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.SCALE, _apply_pop, self)
	var rect := Rect2(_view.position, _view.size)
	var pivot := rect.size / 2.0
	if rect.position.x >= _anchor.end.x - 1.0:
		pivot = Vector2(0.0, rect.size.y / 2.0)
	elif rect.end.x <= _anchor.position.x + 1.0:
		pivot = Vector2(rect.size.x, rect.size.y / 2.0)
	elif rect.position.y >= _anchor.end.y - 1.0:
		pivot = Vector2(rect.size.x / 2.0, 0.0)
	elif rect.end.y <= _anchor.position.y + 1.0:
		pivot = Vector2(rect.size.x / 2.0, rect.size.y)
	_view.pivot_offset = pivot.round()
	if _compare_view.visible:
		_compare_view.pivot_offset = (rect.position + pivot - _compare_view.position).round()
	_pop.settle()
	_pop.kick(Vector2.ONE * POP_KICK)


func _apply_pop(drawn: Vector2) -> void:
	if _view == null:
		return
	_view.scale = drawn
	_compare_view.scale = drawn if _compare_view.visible else Vector2.ONE


func _clear_pending() -> void:
	_pending_key = ""
	_pending_owner = null
	_pending_content = null
	_pending_left = 0.0


func _delay() -> float:
	return maxf(0.0, float(Settings.get_value(Settings.TOOLTIP_DELAY)))


func _blocked_for(content: TooltipContent) -> bool:
	for reason: StringName in _blocks:
		if not bool(_blocks[reason]) or content.placement == TooltipContent.Placement.WORLD:
			return true
	return false


func _owner_alive() -> bool:
	if _owner_ref == null:
		return true
	var object: Object = _owner_ref.get_ref()
	if object == null:
		return false
	if object is CanvasItem and not (object as CanvasItem).is_visible_in_tree():
		return false
	return true


func _anchor_of(tip_owner: Variant, content: TooltipContent) -> Rect2:
	if content != null and content.anchor_rect.has_area():
		return content.anchor_rect
	if tip_owner is Control and is_instance_valid(tip_owner):
		var control := tip_owner as Control
		var xform := control.get_global_transform_with_canvas()
		return Rect2(xform.origin, control.size * xform.get_scale()).abs()
	if tip_owner is CanvasItem and is_instance_valid(tip_owner):
		var origin := (tip_owner as CanvasItem).get_global_transform_with_canvas().origin
		return Rect2(origin - Vector2(WORLD_CELL, WORLD_CELL) / 2.0, Vector2(WORLD_CELL, WORLD_CELL))
	return Rect2(get_viewport_rect().get_center(), Vector2.ZERO)


func _bounds_of(content: TooltipContent) -> Rect2:
	if content != null and content.bounds_rect.has_area():
		return content.bounds_rect
	return get_viewport_rect()
