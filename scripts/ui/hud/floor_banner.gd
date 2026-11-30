class_name FloorBanner
extends PanelContainer
## The hunt's banners (GDD §15.3 "Banners by priority", §16.8, §16.9, §16.11; BE phase C3: DD's floor banner with BE's
## kinds and queue): top-centre of the free rect at y 72, min(480, free width − 16) wide and 90 tall, mouse-
## transparent. Each fades in over 0.20 s while its letters appear left to right over 0.3 s, holds for its kind's time
## and fades out over 0.40 s.
##
## Kinds by priority (1 is the highest): 1 endings (C5's sequences; never shown here) · 2 boss (first sight, a gate
## opened, a manifestation, a raid warning; 2.0 s) · 3 corruption (a stage, 1.6 s; the 75 % and 90 % warnings, 2.0 s) ·
## 4 a structure destroyed (1.2 s) · 5 a region discovered (1.2 s) · 6 THE HUNT BEGINS (2.0 s). Rules: one at a time; a
## higher priority cuts a lower one (out in 0.10 s), which goes back to the queue if it showed less than half its hold;
## a banner replaces a queued one of its kind; queued banners expire after 6 s; banners never take input and wait while
## an exclusive window or a modal is open ([method set_blocked]).
##
## Lines: a kicker (micro bold 2× in the hunt's colour: "BOSS"), a title (Doto title size, falling back to the smaller
## Doto faces when it would not fit the banner), a line (body) and a sub-line (muted); [method show_banner] fills what a
## kind uses. Parts in the hunt's colour are the theme's white Hunt* labels tinted with UiPalette.hunt().
##
## DD's API stays for the tools and the arena runs: [method show_floor] shows the arena's biome, [method lines],
## [method is_showing], [method rect_for], [constant FADE_IN], [constant BOSS_TEXT].

## Emitted when a banner starts showing, with its kind (tests, the HUD).
signal banner_shown(kind: StringName)

## Seconds of the fade in.
const FADE_IN := 0.20
## Seconds a plain banner holds (a region's, a structure's).
const HOLD := 1.20
## Seconds of the fade out.
const FADE_OUT := 0.40
## Seconds of the fade out of a banner cut by a higher one.
const CUT_OUT := 0.10
## Seconds a queued banner waits at most.
const EXPIRE := 6.0
## The widest banner.
const MAX_WIDTH := 480
## The banner's height.
const HEIGHT := 90
## DD's height with its practice line (kept for rect_for's signature).
const HEIGHT_PRACTICE := 90
## The banner's top.
const TOP := 72
## Below this free-rect width the banner centres in the map area.
const MIN_FREE := 200
## The letters reveal left to right over this many seconds.
const REVEAL := 0.3
## The boss banner's kicker.
const BOSS_TEXT := "BOSS"

## The kinds (GDD §15.3).
const KIND_ENDING := &"ending"
const KIND_BOSS := &"boss"
const KIND_STAGE := &"stage"
const KIND_WARNING := &"warning"
const KIND_STRUCTURE := &"structure"
const KIND_REGION := &"region"
const KIND_HUNT := &"hunt"
## The arena run's banner (DD's floor banner).
const KIND_FLOOR := &"floor"
## Priority by kind (lower is higher; the stage and the warnings share the corruption rank).
const PRIORITY := {
	KIND_ENDING: 1, KIND_BOSS: 2, KIND_STAGE: 3, KIND_WARNING: 3, KIND_STRUCTURE: 4, KIND_REGION: 5, KIND_HUNT: 6,
	KIND_FLOOR: 6,
}
## Hold by kind, in seconds.
const HOLDS := {
	KIND_ENDING: 2.0, KIND_BOSS: 2.0, KIND_STAGE: 1.6, KIND_WARNING: 2.0, KIND_STRUCTURE: 1.2, KIND_REGION: 1.2,
	KIND_HUNT: 2.0, KIND_FLOOR: 1.2,
}

var _kicker: Label
var _title: Label
var _line: Label
var _sub: Label
var _tween: Tween = null
var _reveal: Tween = null
var _free: Rect2 = Rect2()
var _map: Rect2 = Rect2()
# The banner showing: {kind, spec, started} (empty when none), and the queue of specs waiting ({kind, spec, queued}).
var _current: Dictionary = {}
var _queue: Array[Dictionary] = []
var _blocked: bool = false


func _init() -> void:
	theme_type_variation = &"FloorBannerPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(column)
	_kicker = _make_line(column, &"MicroBold2xLabel")
	_kicker.uppercase = true
	_title = _make_line(column, &"TitleLabel")
	_line = _make_line(column, &"BodyLabel")
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub = _make_line(column, &"MutedLabel")
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _process(_delta: float) -> void:
	# Queued banners expire after EXPIRE seconds; the next one shows as soon as nothing blocks it.
	var now := UiMotion.now()
	for i: int in range(_queue.size() - 1, -1, -1):
		if now - float(_queue[i]["queued"]) > EXPIRE:
			_queue.remove_at(i)
	if _current.is_empty() and not _blocked and not _queue.is_empty():
		_play_next()
	if _current.is_empty() and _queue.is_empty():
		set_process(false)


## Shows a banner of [param kind] (KIND_*) with [param spec]: [code]{kicker, title, line, sub, hunt, line_hunt,
## tone, hold}[/code] (every key optional; hunt true draws the kicker and the title in the hunt's colour,
## line_hunt the line; tone &"warn" or &"danger" draws the title in that colour: the 75 % and 90 % warnings). It
## shows at once, cuts a lower banner, or waits in the queue.
func show_banner(kind: StringName, spec: Dictionary) -> void:
	var entry := {"kind": kind, "spec": spec, "queued": UiMotion.now()}
	if _current.is_empty() and not _blocked:
		_start(entry)
		return
	if not _current.is_empty() and not _blocked and _priority(kind) < _priority(StringName(_current["kind"])):
		_cut_current()
		_start(entry)
		return
	for i: int in _queue.size():
		if StringName(_queue[i]["kind"]) == kind:
			_queue[i] = entry
			set_process(true)
			return
	_queue.append(entry)
	_sort_queue()
	set_process(true)


## Holds every banner back (an exclusive window or a modal is open) or lets them show again.
func set_blocked(blocked: bool) -> void:
	if blocked == _blocked:
		return
	_blocked = blocked
	if blocked and not _current.is_empty():
		# The banner showing goes back to the queue (it comes back when nothing blocks it) and hides at once.
		var entry: Dictionary = {"kind": _current["kind"], "spec": _current["spec"], "queued": UiMotion.now()}
		_current = {}
		_kill_tween()
		visible = false
		_queue.push_front(entry)
	set_process(true)


## Whether banners are held back now (tests).
func is_blocked() -> bool:
	return _blocked


## The kind showing, or &"" (tests).
func current_kind() -> StringName:
	return StringName(_current.get("kind", &""))


## The kinds waiting, in order (tests).
func queued_kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: Dictionary in _queue:
		out.append(StringName(entry["kind"]))
	return out


## Drops every banner, shown and queued.
func clear() -> void:
	_queue.clear()
	_current = {}
	hide_banner()


## The arena run's banner (DD's floor banner, kept for the engine's tests and tools): the biome of the run's floor.
func show_floor(run: RunSession) -> void:
	if run == null or run.current_floor == null:
		return
	var biome := ""
	if not run.current_floor.biomes.is_empty() and run.current_floor.biomes[0] != null:
		biome = run.current_floor.biomes[0].display_name
	show_banner(KIND_FLOOR, {"kicker": "Floor %d of %d" % [run.floor_index + 1, run.floor_count()], "title": biome})


## DD's boss banner (kept for the tools): "BOSS", [param boss_name], "Lv 50 · its powers".
func show_boss(boss_name: String, boss_level: int, powers: PackedStringArray) -> void:
	var parts := PackedStringArray(["Lv %d" % boss_level])
	parts.append_array(powers)
	show_banner(KIND_BOSS, {"kicker": BOSS_TEXT, "title": boss_name, "sub": " · ".join(parts), "hunt": true})


## DD's VICTORY banner (kept for its callers; a hunt's victory is C5's ending sequence): "The crowd roars", VICTORY and
## [param text], shown as a boss-rank banner.
func show_victory(text: String) -> void:
	show_banner(KIND_BOSS, {"kicker": "The crowd roars", "title": "VICTORY", "sub": text})


## Whether a boss's banner waits in the queue (tests).
func boss_pending() -> bool:
	return queued_kinds().has(KIND_BOSS)


## Hides it at once (the queue stays).
func hide_banner() -> void:
	_kill_tween()
	visible = false
	modulate.a = 1.0


## Places the banner from the free rect and the map area (map-area coordinates of the HUD).
func place(free_rect: Rect2, map_rect: Rect2) -> void:
	_free = free_rect
	_map = map_rect
	if visible:
		_layout()


## The lines shown (tests, the tools): kicker, title, line, sub ("" when hidden).
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for label: Label in [_kicker, _title, _line, _sub]:
		out.append(label.text if label.visible else "")
	return out


## Whether a banner shows.
func is_showing() -> bool:
	return visible


## The title line's Theme variation (tests).
func title_variation() -> StringName:
	return _title.theme_type_variation


## DD's name of [method title_variation] (the tools).
func floor_line_variation() -> StringName:
	return _kicker.theme_type_variation


## The rect the banner takes for a free rect and a map area (pure, tests); [param _practice] is DD's and unused.
static func rect_for(free_rect: Rect2, map_rect: Rect2, _practice: bool = false) -> Rect2:
	var area := free_rect if free_rect.size.x >= MIN_FREE else map_rect
	var width := floorf(minf(MAX_WIDTH, area.size.x - 16.0))
	return Rect2(floorf(area.position.x + (area.size.x - width) / 2.0), TOP, width, HEIGHT)


## The share of the banner's letters shown now (tests; 1 when whole).
func revealed() -> float:
	return _title.visible_ratio if _title != null else 1.0


# --- Showing --------------------------------------------------------------------------------------------------------


func _priority(kind: StringName) -> int:
	return int(PRIORITY.get(kind, 6))


func _play_next() -> void:
	if _queue.is_empty():
		return
	var entry: Dictionary = _queue.pop_front()
	entry["queued"] = UiMotion.now()
	_start(entry)


func _start(entry: Dictionary) -> void:
	var kind := StringName(entry["kind"])
	var spec: Dictionary = entry["spec"]
	_current = {"kind": kind, "spec": spec, "started": UiMotion.now()}
	_fill(spec)
	_play(float(spec.get("hold", HOLDS.get(kind, HOLD))))
	set_process(true)
	banner_shown.emit(kind)


# The banner showing is cut by a higher one: it goes back to the queue when it showed less than half its hold.
func _cut_current() -> void:
	var kind := StringName(_current["kind"])
	var spec: Dictionary = _current["spec"]
	var shown := UiMotion.now() - float(_current["started"]) - FADE_IN
	var hold := float(spec.get("hold", HOLDS.get(kind, HOLD)))
	_current = {}
	if shown < hold / 2.0:
		_queue.append({"kind": kind, "spec": spec, "queued": UiMotion.now()})
		_sort_queue()
	_kill_tween()


# The queue in priority order (a stable sort: equal priorities keep their arrival order).
func _sort_queue() -> void:
	var ordered: Array[Dictionary] = []
	for rank in range(1, 7):
		for entry: Dictionary in _queue:
			if _priority(StringName(entry["kind"])) == rank:
				ordered.append(entry)
	_queue = ordered


func _fill(spec: Dictionary) -> void:
	var tinted := bool(spec.get("hunt", false))
	_kicker.text = str(spec.get("kicker", ""))
	_kicker.visible = not _kicker.text.is_empty()
	_kicker.theme_type_variation = &"MicroBold2xLabel"
	_tint(_kicker, tinted)
	_title.text = str(spec.get("title", ""))
	_title.visible = not _title.text.is_empty()
	_title.theme_type_variation = &"TitleLabel"
	match StringName(spec.get("tone", &"")):
		&"warn":
			_title.add_theme_color_override(&"font_color", UiPalette.WARN)
		&"danger":
			_title.add_theme_color_override(&"font_color", UiPalette.DANGER)
		_:
			_tint(_title, tinted)
	_line.text = str(spec.get("line", ""))
	_line.visible = not _line.text.is_empty()
	_tint(_line, bool(spec.get("line_hunt", false)))
	_sub.text = str(spec.get("sub", ""))
	_sub.visible = not _sub.text.is_empty()


# Fades the banner in, holds it and fades it out; meanwhile each line's letters appear left to right over REVEAL
# seconds (its visible ratio; the text itself is whole from the start).
func _play(hold: float) -> void:
	_kill_tween()
	visible = true
	modulate.a = 0.0
	_layout()
	_reveal = create_tween().set_parallel(true)
	for label: Label in [_kicker, _title, _line, _sub]:
		label.visible_ratio = 0.0
		_reveal.tween_property(label, ^"visible_ratio", 1.0, REVEAL).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(maxf(hold, 0.0))
	_tween.tween_property(self, ^"modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_on_played)


func _on_played() -> void:
	_current = {}
	hide_banner()
	set_process(true)


func _layout() -> void:
	var area := _free if _free.has_area() else _map
	var rect := rect_for(area, _map if _map.has_area() else area)
	var box := get_theme_stylebox(&"panel")
	var margins := box.get_minimum_size() if box != null else Vector2(24, 12)
	var inner := maxf(rect.size.x - margins.x, 0.0)
	_fit_title(inner)
	# An autowrapping label measures its height at its current width: give every line the inner width first, so the
	# banner's height is known now.
	var content_height := 0.0
	for label: Label in [_kicker, _title, _line, _sub]:
		label.custom_minimum_size = Vector2(inner, 0)
		label.size = Vector2(inner, label.size.y)
		if label.visible:
			content_height += ceilf(label.get_minimum_size().y)
	var height := maxf(rect.size.y, content_height + margins.y)
	custom_minimum_size = Vector2(rect.size.x, height)
	position = rect.position
	size = Vector2(rect.size.x, height)


# A title wider than the banner falls back to the smaller Doto faces (micro bold 2×, then heading); a tinted title
# keeps its hunt colour (a font colour override) through the fallback.
func _fit_title(inner: float) -> void:
	if not _title.visible:
		return
	for variation: StringName in [_title.theme_type_variation, &"MicroBold2xLabel", &"HeadingLabel"]:
		var font := _title.get_theme_font(&"font", variation)
		var font_size := _title.get_theme_font_size(&"font_size", variation)
		if font == null or font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= inner:
			_title.theme_type_variation = variation
			return
	_title.theme_type_variation = &"HeadingLabel"


# A hunt part of the banner draws its text in the hunt's colour (the palette's live boss colour, GDD §15.1).
func _tint(label: Label, on: bool) -> void:
	if on:
		label.add_theme_color_override(&"font_color", UiPalette.hunt())
	else:
		label.remove_theme_color_override(&"font_color")


func _make_line(parent: Control, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The reveal hides letters after the text is shaped, so the lines keep their size and place.
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	parent.add_child(label)
	return label


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _reveal != null and _reveal.is_valid():
		_reveal.kill()
	_reveal = null
	for label: Label in [_kicker, _title, _line, _sub]:
		if label != null:
			label.visible_ratio = 1.0
