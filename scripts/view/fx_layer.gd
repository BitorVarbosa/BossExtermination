class_name FxLayer
extends Node2D
## Pooled transient effects on the World-overlays layer (ARCHITECTURE §9; DECISIONS P6; UI_DESIGN 8.2, 8.3): floating
## texts in the 8.3 styles (at most four per entity: the oldest fades early), projectiles and blast bursts. Texts stay
## where they were spawned (they never follow the entity) at whole-pixel positions. The replay (M12) decides what to
## spawn and when.
##
## Stacking (8.3, generalised in the 2026-10-26 review): a new text never meets a text still on screen, of its own
## entity or of a neighbour whose text is wider than a cell. Each text claims a band of text_stack_lift (12 px) above
## its position, text_stack_lift_crit (20 px) for a Jersey 37 crit or level-up, and a tag the band under its number. A
## new text that would meet a band (now, or later: it rises faster than an older text, which is further along its
## CUBIC-out curve) starts at the top of that band, until it is clear, and always above its own entity's texts still
## on screen (the newest is the highest); so a second text on one entity in the same beat
## starts 12 px higher (20 px after a crit) as 8.3 says, a later one starts above where the older ones are now, and the
## wide texts of adjacent targets (Burn ×2, IMMUNE, item names) are staggered instead of drawn over each other. A
## neighbour's texts lift a text by at most CROSS_LIFT_STEPS steps above its own entity's stack, so a crowd never sends
## a text rows away from its entity.
##
## A FloatTag (RESIST, GUARD -3, -1 GOLD) is placed under the number or word spawned just before it on the same entity
## and moves with it. Texts and missiles are pooled nodes; blasts are drawn by one child canvas item that redraws only
## while a burst fades.

## Addition: emitted when [method set_timings] changes the durations (WorldView passes them on to the views and the
## camera).
signal timings_changed(visual_timings: VisualTimings)

const _TEXT_SCENE := preload("res://scenes/world/floating_text.tscn")
const _PROJECTILE_SCENE := preload("res://scenes/world/projectile_fx.tscn")
const CELL := Grid.OVERLAY_CELL
## Addition: at most this many passes of the stacking search per text (each pass lifts it above one more band).
const MAX_STACK_PASSES := 12
## Addition: a text is lifted clear of its neighbours' texts by at most this many text_stack_lift steps above its own
## entity's stack (two adjacent wide texts stagger; a crowd beyond that may overlap rather than float off its entity).
const CROSS_LIFT_STEPS := 2
## Addition (BE phase E2): the most an entity's own texts lift a new text, in overlay pixels (one cell). A burst of hits
## and heals on one entity (the hero in a pack, a round of four bites, a poison tick and a potion) used to ratchet each
## new text above the last one still rising, three cells and more above the entity, where the numbers read as another
## creature's. Past this cap the entity's older texts fade early (as the four-text limit's oldest does) and the new
## text starts at the entity, so its numbers always stay within about a cell and a rise above it.
const OWN_LIFT_CAP := float(CELL)
# Tolerance of the band comparisons: half a pixel (texts are drawn on whole pixels).
const _STACK_EPSILON := 0.5

## Proposed addition: the "Floating combat text" setting (Settings.DAMAGE_NUMBERS, applied by WorldView): when off,
## spawn_text drops the number styles (FloatingText.is_number_style) and returns null; words stay.
var numbers_enabled: bool = true

var _timings: VisualTimings = VisualTimings.defaults()
var _idle_texts: Array[FloatingText] = []
var _active_texts: Array[FloatingText] = []
var _idle_projectiles: Array[ProjectileFx] = []
var _active_projectiles: Array[ProjectileFx] = []
var _subjects: Dictionary = {}
var _blasts: Array[_Blast] = []
var _blast_layer: Node2D = null


# The texts of one entity (the four-text limit) and the number or word its next tag goes under.
class _Subject extends RefCounted:
	var texts: Array[FloatingText] = []
	var last_anchor: FloatingText = null


# One blast burst being drawn.
class _Blast extends RefCounted:
	var rects: Array[Rect2] = []
	var color: Color = Color.WHITE
	# Addition (DECISIONS CU19): an impact draws this sprite on each rect instead of the colour.
	var texture: Texture2D = null
	var start: float = 0.0
	var duration: float = 0.18


func _ready() -> void:
	_ensure_blast_layer()


func _process(_delta: float) -> void:
	if _blasts.is_empty():
		set_process(false)
		return
	var now := UiMotion.now()
	var i := _blasts.size() - 1
	while i >= 0:
		var burst := _blasts[i]
		if now >= burst.start + burst.duration:
			_blasts.remove_at(i)
		i -= 1
	_blast_layer.queue_redraw()


## Proposed: The durations and distances the effects use (ReplayPlayer passes its resource).
func set_timings(visual_timings: VisualTimings) -> void:
	if visual_timings == null or visual_timings == _timings:
		return
	_timings = visual_timings
	timings_changed.emit(visual_timings)


## Addition: the durations in use.
func timings() -> VisualTimings:
	return _timings


## Proposed: Spawns a floating text of [param text_style] (FloatingText.STYLE_*) at [param world_pos] (a cell centre),
## after [param delay] seconds, lifted clear of every text still on screen that it would meet (the class notes); entity
## [param subject_id] (0: none) keeps at most four. A STYLE_TAG goes under the entity's previous text when there is
## one. Returns null for a number while numbers are off.
func spawn_text(text_style: StringName, label_text: String, world_pos: Vector2, color: Color = Color.WHITE,
		subject_id: int = 0, delay: float = 0.0) -> FloatingText:
	if not numbers_enabled and FloatingText.is_number_style(text_style):
		return null
	var start := UiMotion.now() + maxf(0.0, delay)
	var subject: _Subject = null
	if subject_id != 0:
		subject = _subjects.get(subject_id)
		if subject == null:
			subject = _Subject.new()
			_subjects[subject_id] = subject
		if text_style == FloatingText.STYLE_TAG and subject.last_anchor != null and subject.last_anchor.is_playing() \
				and absf(start - subject.last_anchor.start_time) <= _timings.text_stack_window:
			var tag := _take_text()
			tag.subject_id = subject_id
			tag.play_under(subject.last_anchor, label_text, color, _timings)
			subject.texts.append(tag)
			return tag
		_limit_texts(subject)
	var text_node := _take_text()
	text_node.subject_id = subject_id
	text_node.play(text_style, label_text, world_pos, color, _timings, delay, 0.0)
	var lift := _clear_lift(text_node, start)
	if lift > 0.0:
		text_node.relift(lift)
	if subject != null:
		subject.texts.append(text_node)
		subject.last_anchor = text_node
	return text_node


## Proposed: Flies a ProjectileFx; the returned signal fires on arrival, where the impacts play (never during this
## call; also when the layer is cleared mid-flight).
func fire_projectile(from_pos: Vector2, to_pos: Vector2, sprite: Texture2D, duration: float) -> Signal:
	var missile: ProjectileFx = null
	if _idle_projectiles.is_empty():
		missile = _PROJECTILE_SCENE.instantiate() as ProjectileFx
		add_child(missile)
		missile.arrived.connect(_on_projectile_arrived.bind(missile))
	else:
		missile = _idle_projectiles.pop_back()
	_active_projectiles.append(missile)
	missile.launch(from_pos, to_pos, sprite, duration)
	return missile.arrived


## Proposed: The blast burst over [param cells] in [param color] (alpha 0.55 to 0, QUAD out, non-blocking).
func blast(cells: Array[Vector2i], color: Color, duration: float) -> void:
	if cells.is_empty():
		return
	_ensure_blast_layer()
	var burst := _Blast.new()
	for c: Vector2i in cells:
		burst.rects.append(Rect2(c.x * CELL, c.y * CELL, CELL, CELL))
	burst.color = color
	burst.start = UiMotion.now()
	burst.duration = maxf(duration, 0.001)
	_blasts.append(burst)
	set_process(true)
	_blast_layer.queue_redraw()


## Addition (DECISIONS CU19; UI_DESIGN 28.3): a skill's impact sprite [param texture] on each of [param cells]
## (alpha 1 to 0, QUAD out, non-blocking), drawn with the bursts under the floating texts.
func impact(cells: Array[Vector2i], texture: Texture2D, duration: float) -> void:
	if cells.is_empty() or texture == null:
		return
	_ensure_blast_layer()
	var burst := _Blast.new()
	for c: Vector2i in cells:
		burst.rects.append(Rect2(c.x * CELL, c.y * CELL, CELL, CELL))
	burst.texture = texture
	burst.start = UiMotion.now()
	burst.duration = maxf(duration, 0.001)
	_blasts.append(burst)
	set_process(true)
	_blast_layer.queue_redraw()


## Proposed: Drops every effect at once (a floor change, the end of the run): texts stop, missiles land (their
## arrival signal fires), bursts vanish.
func clear() -> void:
	for text_node: FloatingText in _active_texts.duplicate():
		text_node.stop()
	land_projectiles()
	_subjects.clear()
	_blasts.clear()
	if _blast_layer != null:
		_blast_layer.queue_redraw()


## Addition: lands every missile in flight at once (each hides and its arrival signal fires, so whoever awaits it
## resumes), leaving the floating texts and the blast bursts as they are: the replay's skip to the end
## (ReplayStage.finish_motions), where the remaining numbers still play out (UI_DESIGN 6.8).
func land_projectiles() -> void:
	for missile: ProjectileFx in _active_projectiles.duplicate():
		missile.abort()


## Addition: the missiles in flight (tests).
func projectiles_in_flight() -> int:
	return _active_projectiles.size()


## Addition (DECISIONS JU7; WorldView.set_held): the hit-stop holds the missiles in flight (their tweens stop
## while their node cannot process); the floating texts and the bursts go on (their stacking reads the clock).
func set_held(on: bool) -> void:
	for missile: ProjectileFx in _active_projectiles:
		missile.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Proposed: The number of effects in flight (tests).
func active_count() -> int:
	return _active_texts.size() + _active_projectiles.size() + _blasts.size()


## Addition: the texts playing, oldest first (tests).
func active_texts() -> Array[FloatingText]:
	return _active_texts.duplicate()


## Addition: the texts playing for entity [param subject_id], oldest first (tests).
func texts_of(subject_id: int) -> Array[FloatingText]:
	var out: Array[FloatingText] = []
	var subject: _Subject = _subjects.get(subject_id)
	if subject != null:
		out.assign(subject.texts)
	return out


func _take_text() -> FloatingText:
	var text_node: FloatingText = null
	if _idle_texts.is_empty():
		text_node = _TEXT_SCENE.instantiate() as FloatingText
		add_child(text_node)
		text_node.finished.connect(_on_text_finished.bind(text_node))
	else:
		text_node = _idle_texts.pop_back()
	_active_texts.append(text_node)
	return text_node


## Addition: the band a playing text claims at engine time [param time], as (bottom, top) heights in world pixels
## (upward = larger; -y): text_stack_lift above its position (text_stack_lift_crit for a Jersey 37 crit or level-up), or
## for a tag the band under its number (tests and the stacking).
func band_of(text_node: FloatingText, time: float) -> Vector2:
	var base := -(text_node.anchor_pos.y + FloatingText.START_DY)
	var at := base + text_node.offset_at(time)
	if text_node.anchor_text != null:
		return Vector2(at - _timings.text_stack_lift, at)
	return Vector2(at, at + _band_height(text_node.text_style))


# The lift of [param text_node] (just played at lift 0, starting at [param start]): clear of its own entity's texts
# (8.3; past OWN_LIFT_CAP the older ones fade early first), then clear of its neighbours' texts by at most
# CROSS_LIFT_STEPS more steps (a text far above its entity would lose it; beyond that a neighbour's text may be met).
func _clear_lift(text_node: FloatingText, start: float) -> float:
	var own := 0.0
	if text_node.subject_id != 0:
		own = _search_lift(text_node, start, 0.0, INF, true)
		if own > OWN_LIFT_CAP and _fade_own_texts(text_node):
			own = _search_lift(text_node, start, 0.0, INF, true)
	return _search_lift(text_node, start, own, own + CROSS_LIFT_STEPS * _timings.text_stack_lift, false)


# Fades early every text of [param text_node]'s entity that has started (a tag goes with its number; a delayed text not
# yet shown keeps its turn), as the four-text limit does; whether any did. A title-size text ("Level 9! ×2", SECOND
# WIND) is a moment, not a number: it stays, and a new text still goes above it.
func _fade_own_texts(text_node: FloatingText) -> bool:
	var subject: _Subject = _subjects.get(text_node.subject_id)
	if subject == null:
		return false
	var now := UiMotion.now()
	var faded := false
	for i in range(subject.texts.size() - 1, -1, -1):
		var other := subject.texts[i]
		var head := other.anchor_text if other.anchor_text != null else other
		if head.start_time <= now and head.text_style != FloatingText.STYLE_LEVEL_UP:
			subject.texts.remove_at(i)
			other.finish_early()
			faded = true
	return faded


# From [param from_lift], lifts [param text_node] clear of every text still on screen at [param start] whose width it
# meets ([param own_only]: of its own entity), never above [param max_lift] (an obstacle needing more is skipped). A
# text is clear of a band when it is above it for good (it rises faster than the older text, further along its curve,
# or as fast when they started together) or, for a neighbour's text, below it for good (its whole rise ends under
# where that band ends); otherwise it starts at the band's top, and the search runs again.
func _search_lift(text_node: FloatingText, start: float, from_lift: float, max_lift: float, own_only: bool) -> float:
	var base := -(text_node.anchor_pos.y + FloatingText.START_DY)
	var own_height := _band_height(text_node.text_style)
	var own_rise := FloatingText.rise_of(text_node.text_style, _timings)
	var half_width := text_node.size.x / 2.0
	var lift := from_lift
	for _pass in MAX_STACK_PASSES:
		var pushed := false
		for other: FloatingText in _active_texts:
			if other == text_node or not other.is_playing() or other.is_ending():
				continue
			if own_only and other.subject_id != text_node.subject_id:
				continue
			if other.start_time + FloatingText.duration_of(other.text_style, _timings) <= start:
				continue
			if absf(other.anchor_pos.x - text_node.anchor_pos.x) >= half_width + other.size.x / 2.0:
				continue
			var band := band_of(other, start)
			var still_to_rise := other.final_offset() - other.offset_at(start)
			var bottom := base + lift
			if bottom >= band.y - _STACK_EPSILON:
				continue
			# The entity's own newer texts always go higher (8.3); a neighbour's may stay under one for good.
			if not own_only and bottom + own_height + own_rise <= band.x + still_to_rise + _STACK_EPSILON:
				continue
			# Whole pixels: texts spawned in the same frame (a few ms apart on the clock) stack exactly 12 px apart.
			var above := roundf(band.y - base)
			if above > lift and above <= max_lift:
				lift = above
				pushed = true
		if not pushed:
			break
	return maxf(lift, 0.0)


# The height a text claims above its position (8.3: the next text starts 12 px higher, 20 px above a crit).
func _band_height(text_style: StringName) -> float:
	if text_style == FloatingText.STYLE_CRIT or text_style == FloatingText.STYLE_LEVEL_UP:
		return _timings.text_stack_lift_crit
	return _timings.text_stack_lift


# At most max_texts_per_entity numbers and words per entity: the oldest fades early (its tags with it).
func _limit_texts(subject: _Subject) -> void:
	var limit := maxi(1, _timings.max_texts_per_entity)
	var heads := 0
	for text_node: FloatingText in subject.texts:
		if text_node.text_style != FloatingText.STYLE_TAG:
			heads += 1
	while heads >= limit:
		var oldest: FloatingText = null
		for text_node: FloatingText in subject.texts:
			if text_node.text_style != FloatingText.STYLE_TAG:
				oldest = text_node
				break
		if oldest == null:
			return
		# Early-finishing texts leave the count now, so a burst of hits never shows more than the limit.
		for i in range(subject.texts.size() - 1, -1, -1):
			var text_node := subject.texts[i]
			if text_node == oldest or text_node.anchor_text == oldest:
				subject.texts.remove_at(i)
				text_node.finish_early()
		heads -= 1


func _on_text_finished(text_node: FloatingText) -> void:
	_active_texts.erase(text_node)
	if not _idle_texts.has(text_node):
		_idle_texts.append(text_node)
	var subject: _Subject = _subjects.get(text_node.subject_id)
	if subject != null:
		subject.texts.erase(text_node)
		if subject.last_anchor == text_node:
			subject.last_anchor = null
		if subject.texts.is_empty() and subject.last_anchor == null:
			_subjects.erase(text_node.subject_id)


func _on_projectile_arrived(missile: ProjectileFx) -> void:
	missile.process_mode = Node.PROCESS_MODE_INHERIT
	_active_projectiles.erase(missile)
	if not _idle_projectiles.has(missile):
		_idle_projectiles.append(missile)


func _ensure_blast_layer() -> void:
	if _blast_layer != null:
		return
	_blast_layer = Node2D.new()
	_blast_layer.name = "Blasts"
	add_child(_blast_layer)
	move_child(_blast_layer, 0)
	_blast_layer.draw.connect(_draw_blasts)


func _draw_blasts() -> void:
	var now := UiMotion.now()
	for burst: _Blast in _blasts:
		var progress := clampf((now - burst.start) / burst.duration, 0.0, 1.0)
		var eased := float(Tween.interpolate_value(0.0, 1.0, progress, 1.0, Tween.TRANS_QUAD, Tween.EASE_OUT))
		if burst.texture != null:
			var tint := Color(1.0, 1.0, 1.0, 1.0 - eased)
			for rect: Rect2 in burst.rects:
				_blast_layer.draw_texture_rect(burst.texture, rect, false, tint)
			continue
		var c := burst.color
		c.a = _timings.blast_alpha * (1.0 - eased)
		if c.a <= 0.0:
			continue
		for rect: Rect2 in burst.rects:
			_blast_layer.draw_rect(rect, c)
