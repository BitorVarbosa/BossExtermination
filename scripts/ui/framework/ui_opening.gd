class_name UiOpening
extends Node
## The staged opening of a complex menu (milestone 21 step 2; DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3): the
## frame first, then the sections 0.03 s apart from 0.04 s and the rows of a list or grid 0.02 s apart from their
## section's start, the bottom row with the last section; nothing starts after the cap (0.20 s for a menu, 0.10 s for a
## dungeon window), so everything has settled by 0.35 s (0.25 s). Each staged part fades in over 0.08 s while its
## drawing springs in from 4 px below (SNAP; a tab page's from 6 px to the tab's side; an arrival BOUNCE from 6 px).
##
## Usable from the first frame (DECISIONS MJ3): only drawings move and fade. The offset is a visual offset
## (UiMotion.set_visual_offset) and the fade is the canvas item's modulate set through RenderingServer as the control's
## own modulate times the stage's amount, so neither a control's position, rect, hit area and focus nor its
## [code]modulate[/code] property ever changes: every control takes clicks, keys and the wheel at once, and a control
## that dims itself (a sold good, a locked card) keeps its own alpha. The first key, click or wheel tick during an
## opening finishes it (every part in place and opaque at once) and then goes on to be handled as usual: the opening
## reads it from the root window's [signal Window.window_input] (before any node) and from its own [method _input] (an
## event pushed straight into the viewport), and never consumes it.
##
## An opening is a Node: [method stage] adds it to its owner (the screen, the window or the dialog that opens) as an
## internal child, where it is the clock (its [method _process], at most [constant MAX_TICK] a frame, so a slow first
## frame never swallows the stages) and the input hook; it frees itself when everything has settled or finished. One
## opening per owner: a new one (a tab switch) finishes the last.
##
## The parts are resolved on the opening's first frame after the one it was made in, once every container has sorted
## its children (a list's rows sit at 0, 0 until then), which is also where "only the rows in view" is decided; until
## then the sections' roots are drawn transparent, so nothing shows whole first. Sections (the entries of
## [param sections]) are a Control (a section: a scroll's rows in view, a grid's rows, a plain holder's children, a
## panel with a list inside, else the control alone), an Array of controls (one section moving together) or an entry
## made by [method whole], [method rows], [method each] or [method bounce]. At most [constant MAX_ITEMS] parts: past it a
## part joins the last one.
##
## Interface motion (DECISIONS MJ11): Calm opens every part at once with the default offset and no overshoot (one block);
## Off fades every part in place at once. An opening whose owner pops by itself (a window, a dialog, a modal:
## [param with_owner]) stages nothing at Calm and Off: the content already moves and fades with its owner in one block.

## A part's fade, in seconds.
const STAGE_FADE := 0.08
## How far below its place a part's drawing starts (px).
const STAGE_RISE := 4
## When the first section starts after the frame.
const FIRST_SECTION := 0.04
## The sections' gap.
const SECTION_GAP := 0.03
## The rows' gap inside a list or grid.
const ROW_GAP := 0.02
## Nothing of a menu's opening starts after this (settled by 0.35 s).
const CAP_MENU := 0.20
## Nothing of a dungeon window's opening starts after this (settled by 0.25 s).
const CAP_WINDOW := 0.10
## When a menu's opening has settled (UI_DESIGN 33.3), for tests and the captures.
const SETTLED_MENU := 0.35
## When a dungeon window's opening has settled.
const SETTLED_WINDOW := 0.25
## An arrival's distance (BOUNCE from 6 px: the Colosseum's cards, the epitaph stone, a dialog's picture).
const BOUNCE_PIXELS := 6
## The most parts an opening stages (UI_DESIGN 33.10).
const MAX_ITEMS := 40
## The longest frame the opening's clock takes (s): a long first frame starts the next stages, not all of them.
const MAX_TICK := 0.05
## The meta key of an owner's running opening.
const OWNER_META := &"_ui_opening"

## Whether openings advance with the frames (tests may step them by hand with [method advance]).
static var driven: bool = true
# The openings running now (finish_all).
static var _running: Array[UiOpening] = []

## The latest start a part may have (CAP_MENU or CAP_WINDOW).
var cap: float = CAP_MENU
## Seconds since the parts were resolved (the opening's clock).
var elapsed: float = 0.0

var _owner_ref: WeakRef = null
var _frame: Array = []
var _sections: Array = []
var _bottom: Array = []
var _first: float = FIRST_SECTION
var _offset: Vector2 = Vector2(0, STAGE_RISE)
var _with_owner: bool = false
var _made_frame: int = 0
var _resolved: bool = false
var _finished: bool = false
var _parts: Array[_Part] = []
var _roots: Array[WeakRef] = []
# Every control drawn transparent or away: {instance id: WeakRef}.
var _touched: Dictionary = {}
# The amount every control an opening draws below its own alpha is drawn at now, by instance id (all openings).
static var _amounts: Dictionary = {}
var _last_section: float = 0.0
var _adding_bottom: bool = false
var _window: Window = null


## A staged part: controls that fade and move together from [member start].
class _Part:
	extends RefCounted
	var refs: Array[WeakRef] = []
	var start: float = 0.0
	var offset: Vector2 = Vector2.ZERO
	var preset: UiSpring.Preset = UiSpring.Preset.SNAP
	var spring: UiSpring = null
	var started: bool = false
	var faded: bool = false

	func controls() -> Array[Control]:
		var out: Array[Control] = []
		for ref: WeakRef in refs:
			var control := ref.get_ref() as Control
			if control != null:
				out.append(control)
		return out


## Stages the opening of [param host]: [param frame] (controls moving as one block from the start: a screen's title,
## treasury and tab bar; empty when the host pops by itself), then [param sections] in order from [param first]
## seconds (FIRST_SECTION after a frame; 0 for a tab's page), then [param bottom] with the last section. Parts start
## [param offset] away (4 px below; a tab page's 6 px to its side). [param with_owner]: the host itself pops (a window,
## a dialog, a modal), so Calm and Off stage nothing. Finishes the host's running opening first. Returns the opening,
## or null when nothing is staged (nothing visible to stage, or Calm and Off with the host).
static func stage(host: Control, frame: Array, sections: Array, bottom: Array = [], latest: float = CAP_MENU,
		first: float = FIRST_SECTION, offset: Vector2 = Vector2(0, STAGE_RISE), with_owner: bool = false) -> UiOpening:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	finish_of(host)
	if with_owner and UiMotion.motion_level() != Settings.MOTION_FULL:
		return null
	if frame.is_empty() and sections.is_empty() and bottom.is_empty():
		return null
	var opening := UiOpening.new()
	opening.name = "Opening"
	opening.cap = latest
	opening._owner_ref = weakref(host)
	opening._frame = frame.duplicate()
	opening._sections = sections.duplicate()
	opening._bottom = bottom.duplicate()
	opening._first = first
	opening._offset = offset
	opening._with_owner = with_owner
	opening._made_frame = Engine.get_process_frames()
	opening.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(opening, false, Node.INTERNAL_MODE_BACK)
	host.set_meta(OWNER_META, opening)
	_running.append(opening)
	opening._prepare()
	return opening


## Finishes every opening running now (the screenshot tool, before it captures a settled screen). Returns how many.
static func finish_all() -> int:
	var count := 0
	for opening: UiOpening in _running.duplicate():
		if is_instance_valid(opening) and not opening._finished:
			opening.finish()
			count += 1
	_running.clear()
	return count


## The opening [param host] runs now, or null.
static func of(host: Object) -> UiOpening:
	if host == null or not is_instance_valid(host) or not host.has_meta(OWNER_META):
		return null
	var kept: Variant = host.get_meta(OWNER_META)
	if kept is UiOpening and is_instance_valid(kept) and not (kept as UiOpening)._finished:
		return kept as UiOpening
	return null


## Finishes [param host]'s running opening at once (a close, a new opening, a skip). Returns whether one ran.
static func finish_of(host: Object) -> bool:
	var opening := of(host)
	if opening == null:
		return false
	opening.finish()
	return true


## A section moving as one, never broken into parts: [param controls] (a Control or an Array), [param offset] away
## (ZERO: the opening's own) with [param preset].
static func whole(controls: Variant, offset: Vector2 = Vector2.ZERO,
		preset: UiSpring.Preset = UiSpring.Preset.SNAP) -> Dictionary:
	return {"whole": controls if controls is Array else [controls], "offset": offset, "preset": preset}


## A section of rows: the visible children of [param containers] (a Control or an Array of them, whose children are
## grouped by their row: the same top) that lie in view of [param view] (a scroll; null: all), [constant ROW_GAP]
## apart from the section's start.
static func rows(containers: Variant, view: Control = null, offset: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"rows": containers if containers is Array else [containers], "view": view, "offset": offset}


## A section of rows made of [param controls] themselves (a screen's tiles placed in a grid, a tab's lines of labels),
## grouped by their row, in view of [param view] (null: all), [constant ROW_GAP] apart.
static func lines(controls: Array, view: Control = null, offset: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"rows": controls, "view": view, "offset": offset, "direct": true}


## Sections of one control each, [param gap] apart (the Colosseum's cards 0.05 s apart, a dialog's buttons 0.02 s
## apart), [param offset] away with [param preset]; the next section follows the last of them.
static func each(controls: Array, gap: float, offset: Vector2 = Vector2.ZERO,
		preset: UiSpring.Preset = UiSpring.Preset.SNAP) -> Dictionary:
	return {"each": controls, "gap": gap, "offset": offset, "preset": preset}


## An arrival: [param control] drops in from [param from] px away with BOUNCE (the epitaph stone from 6 px above).
static func bounce(control: Control, from: Vector2 = Vector2(0, -BOUNCE_PIXELS)) -> Dictionary:
	return whole([control], from, UiSpring.Preset.BOUNCE)


## Whether the opening still runs (not finished, not settled).
func is_running() -> bool:
	return not _finished


## Whether the parts are known yet (they are on the first frame after the opening was made).
func is_resolved() -> bool:
	return _resolved


## The staged parts' count (after [method resolve]).
func part_count() -> int:
	return _parts.size()


## The parts' start times in order (after [method resolve]).
func starts() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: _Part in _parts:
		out.append(part.start)
	return out


## The controls of the part [param index] (tests).
func part_controls(index: int) -> Array[Control]:
	return _parts[index].controls() if index >= 0 and index < _parts.size() else ([] as Array[Control])


## The offset the part [param index] started from (tests).
func part_offset(index: int) -> Vector2:
	return _parts[index].offset if index >= 0 and index < _parts.size() else Vector2.ZERO


## The index of the part holding [param control], or -1.
func part_of(control: Control) -> int:
	for i in _parts.size():
		for ref: WeakRef in _parts[i].refs:
			if ref.get_ref() == control:
				return i
	return -1


## How opaque an opening draws [param control] now, 0 to 1 (1 when none touches it): the share of its own modulate.
static func amount_of(control: Control) -> float:
	if control == null:
		return 1.0
	return float(_amounts.get(control.get_instance_id(), 1.0))


## Decides the parts now (the first frame after the opening was made does it by itself; tests may call it).
func resolve() -> void:
	if _resolved or _finished:
		return
	_resolved = true
	var host := _owner_ref.get_ref() as Control if _owner_ref != null else null
	if host == null:
		finish()
		return
	var full := UiMotion.motion_level() == Settings.MOTION_FULL
	if not _frame.is_empty():
		_add_part(_visible(_frame), 0.0, Vector2.ZERO, UiSpring.Preset.SNAP)
	var first := _first if full else 0.0
	var at := first
	_last_section = first
	for entry: Variant in _sections:
		at = _add_entry(entry, at, 0)
	if not _bottom.is_empty():
		_adding_bottom = true
		_add_part(_visible(_bottom), _last_section, Vector2.ZERO, UiSpring.Preset.SNAP)
		_adding_bottom = false
	# The roots drawn transparent until now: what is not a part shows (each part is drawn by its own amount).
	for ref: WeakRef in _roots:
		var root := ref.get_ref() as Control
		if root != null and part_of(root) < 0:
			_draw_amount(root, 1.0)
	for part: _Part in _parts:
		for control: Control in part.controls():
			_draw_amount(control, 0.0)
			UiMotion.stop_slide(control)
			UiMotion.set_visual_offset(control, _drawn_offset(part))
	if _parts.is_empty():
		finish()


## Advances the opening [param delta] seconds (the frames do it; tests with [member driven] off): resolves the parts
## when due, starts those whose time came, fades them and ends the opening once every part has settled.
func advance(delta: float) -> void:
	if _finished:
		return
	if not _resolved:
		resolve()
		if _finished:
			return
	# The frame that resolves the parts counts too: what starts at 0 shows on it (a tab's page one frame after the
	# click, not two).
	elapsed += clampf(delta, 0.0, MAX_TICK)
	var settled := true
	for part: _Part in _parts:
		if not part.started:
			if elapsed + 1e-6 >= part.start:
				_start(part)
			else:
				settled = false
				for control: Control in part.controls():
					_draw_amount(control, 0.0)
				continue
		if not part.faded:
			var amount := clampf((elapsed - part.start) / STAGE_FADE, 0.0, 1.0)
			for control: Control in part.controls():
				_draw_amount(control, amount)
			if amount >= 1.0:
				part.faded = true
			else:
				settled = false
		if part.spring != null and part.spring.is_live():
			settled = false
	if settled:
		_end(false)


## Finishes the opening at once: every part in place and opaque, the springs settled (the first key, click or wheel
## tick; a close; a new opening).
func finish() -> void:
	if _finished:
		return
	_end(true)


func _ready() -> void:
	var tree := get_tree()
	if tree != null and tree.root != null:
		_window = tree.root
		_window.window_input.connect(_on_window_input)


func _exit_tree() -> void:
	if _window != null and is_instance_valid(_window) and _window.window_input.is_connected(_on_window_input):
		_window.window_input.disconnect(_on_window_input)
	_window = null
	if not _finished:
		_end(true)


func _process(delta: float) -> void:
	if not driven or _finished:
		return
	# The parts are decided on a later frame than the one the opening was made in (its containers sort at its end).
	if not _resolved and Engine.get_process_frames() <= _made_frame:
		return
	advance(delta)


func _input(event: InputEvent) -> void:
	if is_finishing_event(event):
		finish()


func _on_window_input(event: InputEvent) -> void:
	if is_finishing_event(event):
		finish()


## Whether [param event] finishes an opening: a key pressed (not an echo), a mouse button pressed (the wheel's ticks
## too), a joypad button pressed.
static func is_finishing_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


# --- Building the parts -----------------------------------------------------------------------------------------


# Draws the sections' and the bottom row's roots and the frame transparent until the parts are known.
func _prepare() -> void:
	var roots: Array = []
	roots.append_array(_frame)
	for entry: Variant in _sections:
		roots.append_array(_entry_roots(entry))
	roots.append_array(_bottom)
	for item: Variant in roots:
		var control := item as Control
		if control == null or not is_instance_valid(control):
			continue
		_roots.append(weakref(control))
		_draw_amount(control, 0.0)


func _entry_roots(entry: Variant) -> Array:
	if entry is Dictionary:
		var spec := entry as Dictionary
		for key: String in ["whole", "rows", "each"]:
			if spec.has(key):
				return spec[key]
		return []
	if entry is Array:
		return entry
	return [entry]


# Adds the parts of one section entry starting at [param at]; returns when the next section starts.
func _add_entry(entry: Variant, at: float, depth: int) -> float:
	var gap := UiMotion.stagger(SECTION_GAP)
	if entry is Dictionary:
		var spec := entry as Dictionary
		var offset: Vector2 = spec.get("offset", Vector2.ZERO)
		var preset: UiSpring.Preset = spec.get("preset", UiSpring.Preset.SNAP)
		if spec.has("each"):
			var members := _visible(spec["each"])
			if members.is_empty():
				return at
			var step := _spread(float(spec.get("gap", ROW_GAP)), at, members.size())
			var t := at
			for member: Variant in members:
				_add_part([member], t, offset, preset)
				_last_section = t
				t += step
			return at + step * (members.size() - 1) + gap
		if spec.has("rows"):
			if _add_rows(spec["rows"], spec.get("view") as Control, at, offset, bool(spec.get("direct", false))) > 0:
				_last_section = at
				return at + gap
			return at
		if spec.has("whole"):
			var shown := _visible(spec["whole"])
			if shown.is_empty():
				return at
			_add_part(shown, at, offset, preset)
			_last_section = at
			return at + gap
		return at
	if entry is Array:
		var together := _visible(entry)
		if together.is_empty():
			return at
		_add_part(together, at, Vector2.ZERO, UiSpring.Preset.SNAP)
		_last_section = at
		return at + gap
	var control := entry as Control
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return at
	if control is ScrollContainer:
		var content := _content_of(control as ScrollContainer)
		if content != null and _add_rows([content], control, at, Vector2.ZERO) > 0:
			_last_section = at
			return at + gap
		return at
	if control is ItemGrid or control is GridContainer:
		if _add_rows([control], null, at, Vector2.ZERO) > 0:
			_last_section = at
			return at + gap
		return at
	if depth == 0 and _is_holder(control):
		var t := at
		for child: Control in sorted_children(control):
			t = _add_entry(child, t, depth + 1)
		return t
	_add_part([control], at, Vector2.ZERO, UiSpring.Preset.SNAP)
	_last_section = at
	if control is Panel or control is PanelContainer:
		var scroll := _scroll_inside(control, 3)
		if scroll != null:
			var content := _content_of(scroll)
			if content != null:
				_add_rows([content], scroll, at + UiMotion.stagger(ROW_GAP), Vector2.ZERO)
	return at + gap


# Adds a part per row of [param containers]' visible children ([param direct]: of the controls themselves), grouped
# by their top, in view of [param view], from [param at]; returns how many. A flow or grid among them gives its own
# children (the Library's tile flows, a grid in a list).
func _add_rows(containers: Array, view: Control, at: float, offset: Vector2, direct: bool = false) -> int:
	var by_row: Dictionary = {}
	var clip := view.get_global_rect() if view != null and is_instance_valid(view) else Rect2()
	var candidates: Array[Control] = []
	for item: Variant in containers:
		var container := item as Control
		if container == null or not is_instance_valid(container) or not container.is_visible_in_tree():
			continue
		if direct:
			_push_candidate(candidates, container)
			continue
		for child: Node in container.get_children():
			_push_candidate(candidates, child)
	for control: Control in candidates:
		var rect := control.get_global_rect()
		if view != null and not clip.intersects(rect):
			continue
		var top := roundi(rect.position.y)
		if not by_row.has(top):
			by_row[top] = []
		(by_row[top] as Array).append(control)
	var tops: Array = by_row.keys()
	tops.sort()
	var step := _spread(ROW_GAP, at, tops.size())
	for j in tops.size():
		var row: Array = by_row[tops[j]]
		row.sort_custom(func(a: Control, b: Control) -> bool:
			return a.get_global_rect().position.x < b.get_global_rect().position.x)
		_add_part(row, at + step * j, offset, UiSpring.Preset.SNAP)
	return tops.size()


# The gap of [param count] items cascading [param gap] apart from [param at]: closer when the last would start past
# the cap, so a long list sweeps down to its end by the cap instead of trickling, then landing the rest at once; 0 at
# Interface motion Calm and Off.
func _spread(gap: float, at: float, count: int) -> float:
	var step := UiMotion.stagger(gap)
	if count < 2 or step <= 0.0:
		return step
	return minf(step, maxf(0.0, cap - minf(at, cap)) / float(count - 1))


# A row candidate: [param node] when it is a visible Control, its children when it is a flow or a grid.
static func _push_candidate(out: Array[Control], node: Node) -> void:
	var control := node as Control
	if control == null or not control.visible:
		return
	if control is FlowContainer or control is GridContainer or control is ItemGrid:
		for child: Node in control.get_children():
			var cell := child as Control
			if cell != null and cell.visible:
				out.append(cell)
		return
	out.append(control)


# A part of [param controls] from [param at] (capped), or the controls join the last part past the budget.
func _add_part(controls: Array, at: float, offset: Vector2, preset: UiSpring.Preset) -> void:
	if controls.is_empty():
		return
	# The bottom row keeps the budget's last slot.
	var budget := MAX_ITEMS - (1 if not _bottom.is_empty() and not _adding_bottom else 0)
	if _parts.size() >= budget and not _parts.is_empty():
		var last := _parts[-1]
		for item: Variant in controls:
			last.refs.append(weakref(item))
			_touch(item as Control)
		return
	var part := _Part.new()
	for item: Variant in controls:
		part.refs.append(weakref(item))
		_touch(item as Control)
	var full := UiMotion.motion_level() == Settings.MOTION_FULL
	part.start = minf(at, cap) if full else 0.0
	part.offset = offset if offset != Vector2.ZERO and full else _offset
	part.preset = preset if full else UiSpring.Preset.SNAP
	_parts.append(part)


func _touch(control: Control) -> void:
	if control != null:
		_touched[control.get_instance_id()] = weakref(control)


# The visible controls of [param items].
static func _visible(items: Array) -> Array:
	var out: Array = []
	for item: Variant in items:
		var control := item as Control
		if control != null and is_instance_valid(control) and control.is_visible_in_tree():
			out.append(control)
	return out


## The visible Control children of [param control] (not its internal ones), top to bottom, then left to right.
static func sorted_children(control: Control) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in control.get_children():
		var item := child as Control
		if item != null and item.visible:
			out.append(item)
	out.sort_custom(func(a: Control, b: Control) -> bool:
		var ra := a.get_global_rect().position.round()
		var rb := b.get_global_rect().position.round()
		return ra.y < rb.y or (ra.y == rb.y and ra.x < rb.x))
	return out


# A plain Control holding a page (the Guild's roster, a Character window tab): its children are the sections when they
# sit on more than one row.
static func _is_holder(control: Control) -> bool:
	if control.get_class() != "Control" or control is ItemGrid:
		return false
	var top := NAN
	for child: Control in sorted_children(control):
		var y := roundf(child.get_global_rect().position.y)
		if is_nan(top):
			top = y
		elif y != top:
			return true
	return false


# The first ScrollContainer under [param control], at most [param depth] levels down.
static func _scroll_inside(control: Node, depth: int) -> ScrollContainer:
	if depth <= 0:
		return null
	for child: Node in control.get_children():
		if child is ScrollContainer and (child as Control).visible:
			return child as ScrollContainer
		var found := _scroll_inside(child, depth - 1)
		if found != null:
			return found
	return null


# A scroll's content: its first visible Control child (not the scrollbars).
static func _content_of(scroll: ScrollContainer) -> Control:
	for child: Node in scroll.get_children():
		if child is Control and (child as Control).visible:
			return child as Control
	return null


# --- Running ---------------------------------------------------------------------------------------------------


func _drawn_offset(part: _Part) -> Vector2:
	return Vector2.ZERO if UiMotion.motion_off() else part.offset


func _start(part: _Part) -> void:
	part.started = true
	var controls := part.controls()
	if controls.is_empty():
		part.faded = true
		return
	var offset := _drawn_offset(part)
	if controls.size() == 1:
		part.spring = UiMotion.spring_in(controls[0], offset, part.preset)
		return
	var refs := part.refs.duplicate()
	var apply := func(drawn: Vector2) -> void:
		for ref: WeakRef in refs:
			var control := ref.get_ref() as Control
			if control != null:
				UiMotion.set_visual_offset(control, drawn)
	var spring := UiSpring.new(part.preset, apply, controls[0], UiSpring.CLOCK_UI)
	spring.target = Vector2.ZERO
	spring.displace(offset)
	part.spring = spring


# Draws [param control] at [param amount] of its own modulate (RenderingServer: the property stays the control's).
func _draw_amount(control: Control, amount: float) -> void:
	if control == null or not is_instance_valid(control):
		return
	var own := control.modulate
	if amount >= 1.0:
		_amounts.erase(control.get_instance_id())
		RenderingServer.canvas_item_set_modulate(control.get_canvas_item(), own)
		return
	_amounts[control.get_instance_id()] = amount
	RenderingServer.canvas_item_set_modulate(control.get_canvas_item(), Color(own.r, own.g, own.b, own.a * amount))


func _end(cut: bool) -> void:
	if _finished:
		return
	_finished = true
	_running.erase(self)
	for part: _Part in _parts:
		if cut and part.spring != null:
			part.spring.settle()
	for ref: WeakRef in _roots:
		var root := ref.get_ref() as Control
		if root != null:
			_draw_amount(root, 1.0)
	for key: int in _touched:
		_amounts.erase(key)
		var control := (_touched[key] as WeakRef).get_ref() as Control
		if control == null:
			continue
		_draw_amount(control, 1.0)
		if cut:
			UiMotion.stop_slide(control)
	var host := _owner_ref.get_ref() as Object if _owner_ref != null else null
	if host != null and host.has_meta(OWNER_META) and host.get_meta(OWNER_META) == self:
		host.remove_meta(OWNER_META)
	if is_inside_tree():
		queue_free()
