class_name ObjectiveTracker
extends Control
## The objective tracker (GDD §15.3, §13.5, §16.11; BE phase C3): at the free rect's top-left + (8, 8), 184 wide, at
## most 4 rows of 16 px. Row 1 is always the Hunt objective in the hunt's colour after a diamond ("Find Morvath's lair
## (Intel 0/3)", "Slay Morvath"; HuntStatus.objective_line); then up to 3 quests, READY first ("? Return to Huntmaster
## Kessa" in gold), then the latest progressed ("Owlbears slain 2/3"). Each row is a TrackerRow (the Hunt row a
## TrackerRowHunt tinted with the hunt's colour) under its text.
##
## Gestures: hover shows the row's tooltip (the hunt tooltip on the Hunt row, the quest's on a quest row); a click opens
## the Quest Log ([signal quests_requested]); a right click the World Map ([signal map_requested]). Hidden while
## aiming, under 400 px of free width, when the setting is off, or where the boss bar would overlap it (the HUD
## decides: [method set_shown]).
##
## Motion (GDD §16.11): a new row slides 8 px in from the left (SNAP); a row whose numbers change hops and flashes for
## 0.2 s; a row turning READY hops its gold "?"; a row leaving (a quest turned in) fades over 1.0 s; at the hunt's start
## the rows fly in from the left 0.05 s apart ([method play_intro]). Only drawings move.

## A click on a row: the Quest Log.
signal quests_requested
## A right click on a row: the World Map (on [param cell], (-1, -1) for none).
signal map_requested(cell: Vector2i)
## Gate C (GDD §15.3): a quest row's click: the Quest Log opens on [param quest_id].
signal quest_requested(quest_id: StringName)

## The tracker's offset in the free rect and its width (GDD §15.3).
const INSET := Vector2(8, 8)
const WIDTH := 184
## The row height and the most rows.
const ROW_HEIGHT := 16
const MAX_ROWS := 4
## Below this free width the tracker hides.
const MIN_FREE_WIDTH := 400.0
## The glyph column and the text's x.
const GLYPH_X := 6
const TEXT_X := 16
## The diamond's size (the IntelPip's).
const DIAMOND := 7
## A progress flash, a turned-in row's fade, the intro's spacing and slide.
const FLASH_SECONDS := 0.2
const FADE_SECONDS := 1.0
const INTRO_GAP := 0.05
const INTRO_SECONDS := 0.35
const NEW_ROW_SLIDE := 8.0
## The row key of the Hunt objective.
const HUNT_KEY := "hunt"

var _ctx: WorldContext = null
# The rows shown, by key ("hunt" or the quest's id): {row: Control, text: String, ready: bool}.
var _rows: Dictionary[String, Dictionary] = {}
var _order: Array[String] = []
var _shown: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size = Vector2(WIDTH, ROW_HEIGHT)


## Binds the tracker to [param ctx]'s hunt (it stays empty in a bare arena run).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	refresh(false)


## Places the tracker in [param free_rect] (canvas coordinates of the HUD's map area).
func place(free_rect: Rect2) -> void:
	position = (free_rect.position + INSET).floor()


## Whether the free rect is wide enough for it (GDD §15.3: 400 px).
static func fits(free_rect: Rect2) -> bool:
	return free_rect.size.x >= MIN_FREE_WIDTH


## Shows or hides the tracker (aiming, a narrow free rect, the setting, the boss bar's overlap).
func set_shown(shown: bool) -> void:
	_shown = shown
	visible = shown and not _order.is_empty()


## The rows' rect in canvas coordinates (the boss bar's overlap test).
func rows_rect() -> Rect2:
	return Rect2(global_position, Vector2(WIDTH, ROW_HEIGHT * maxi(_order.size(), 1)))


## Rebuilds the rows from the hunt: the Hunt objective, then QuestBook.tracked(3). With [param animate], new rows slide
## in, changed ones hop and flash, rows gone fade out.
func refresh(animate: bool = true) -> void:
	var specs := _specs()
	var keys: Array[String] = []
	for spec: Dictionary in specs:
		keys.append(str(spec["key"]))
	for key: String in _order.duplicate():
		if not keys.has(key):
			_drop(key, animate)
	_order = keys
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var key := str(spec["key"])
		var row_spec: Dictionary = _rows.get(key, {})
		var row: Control = row_spec.get("row") as Control if not row_spec.is_empty() else null
		if row == null:
			row = _make_row(spec)
			_rows[key] = {"row": row, "text": str(spec["text"]), "ready": bool(spec.get("ready", false))}
			_apply(row, spec)
			if animate and row.is_inside_tree():
				UiMotion.spring_in(row, Vector2(-NEW_ROW_SLIDE, 0.0), UiSpring.Preset.SNAP)
		else:
			var changed := str(row_spec["text"]) != str(spec["text"])
			var turned_ready := bool(spec.get("ready", false)) and not bool(row_spec["ready"])
			row_spec["text"] = str(spec["text"])
			row_spec["ready"] = bool(spec.get("ready", false))
			_apply(row, spec)
			if animate and changed:
				_flash(row)
				# Gate D (GDD §16.13, D2's request): a quest row whose count moved sounds quest_progress (READY is the
				# replay's quest_ready).
				if StringName(spec.get("kind", &"")) == &"quest" and not turned_ready:
					HuntMoments.play_cue(&"quest_progress")
			if animate and turned_ready:
				UiMotion.hop(row.get_node("Glyph") as CanvasItem, UiSpring.HOP_KICK_STRONG)
		row.position = Vector2(0, i * ROW_HEIGHT)
	size = Vector2(WIDTH, ROW_HEIGHT * maxi(_order.size(), 1))
	visible = _shown and not _order.is_empty()


## GDD §16.12 "Run start": the rows fly in from the left, 0.05 s apart (Calm: a short slide; Off: at once).
func play_intro() -> void:
	if UiMotion.motion_off():
		return
	for i in _order.size():
		var row: Control = _rows[_order[i]]["row"]
		var distance := position.x + INSET.x + WIDTH + 6.0
		UiMotion.slide_in(row, Vector2(-distance, 0.0), INTRO_SECONDS, INTRO_GAP * i, true, Tween.TRANS_BACK,
				Tween.EASE_OUT)


## The rows' texts in order (tests, captures).
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in _order:
		out.append(str(_rows[key]["text"]))
	return out


## The row controls in order (tests).
func row_controls() -> Array[Control]:
	var out: Array[Control] = []
	for key: String in _order:
		out.append(_rows[key]["row"])
	return out


# The rows to show: [{key, text, kind: &"hunt"/&"ready"/&"quest", quest, ready}].
func _specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null else null
	if session == null:
		return out
	out.append({"key": HUNT_KEY, "text": HuntStatus.objective_line(session), "kind": &"hunt"})
	if session.hunt == null or session.hunt.quests == null:
		return out
	var book := session.hunt.quests
	for quest: QuestState in book.tracked(MAX_ROWS - 1):
		var is_ready := quest.state == Enums.QuestState.READY
		var text: String = book.task_line(quest)
		if is_ready:
			text = "Return to %s" % quest.giver_name
		out.append({"key": "quest:%s" % (String(quest.def.id) if quest.def != null else str(quest.slot)), "text": text,
				"kind": &"ready" if is_ready else &"quest", "quest": quest, "ready": is_ready})
	return out


func _make_row(spec: Dictionary) -> Control:
	var row := Control.new()
	row.name = "Row_%s" % str(spec["key"]).replace(":", "_").replace(".", "_")
	row.size = Vector2(WIDTH, ROW_HEIGHT)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var back := Panel.new()
	back.name = "Back"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = Vector2.ZERO
	back.size = Vector2(WIDTH, ROW_HEIGHT)
	row.add_child(back)
	var glyph := Label.new()
	glyph.name = "Glyph"
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.position = Vector2(GLYPH_X - 2, 0)
	glyph.size = Vector2(TEXT_X - GLYPH_X + 2, ROW_HEIGHT)
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.draw.connect(_draw_glyph.bind(glyph))
	row.add_child(glyph)
	var text := Label.new()
	text.name = "Text"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.position = Vector2(TEXT_X, 0)
	text.size = Vector2(WIDTH - TEXT_X - 2, ROW_HEIGHT)
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	row.gui_input.connect(_on_row_input.bind(str(spec["key"])))
	HudHover.attach(row, _row_tip.bind(str(spec["key"])))
	add_child(row)
	return row


# Styles [param row] for its spec: the Hunt row's panel and text in the hunt's colour after a diamond, a READY row's
# gold "?" and text, a quest row's body text.
func _apply(row: Control, spec: Dictionary) -> void:
	var back := row.get_node("Back") as Panel
	var glyph := row.get_node("Glyph") as Label
	var text := row.get_node("Text") as Label
	var kind := StringName(spec["kind"])
	text.text = str(spec["text"])
	glyph.set_meta(&"kind", kind)
	match kind:
		&"hunt":
			back.theme_type_variation = &"TrackerRowHunt"
			back.self_modulate = UiPalette.hunt()
			text.theme_type_variation = &"HuntLabel"
			text.self_modulate = UiPalette.hunt()
			glyph.text = ""
		&"ready":
			back.theme_type_variation = &"TrackerRow"
			back.self_modulate = Color.WHITE
			text.theme_type_variation = &"GoldLabel"
			text.self_modulate = Color.WHITE
			glyph.theme_type_variation = &"QuestGlyph"
			glyph.text = "?"
		_:
			back.theme_type_variation = &"TrackerRow"
			back.self_modulate = Color.WHITE
			text.theme_type_variation = &"BodyLabel"
			text.self_modulate = Color.WHITE
			glyph.theme_type_variation = &"QuestGlyphDim"
			glyph.text = ""
	glyph.queue_redraw()
	HudHover.refresh(row)


# The Hunt row's diamond (the fonts draw no ◆: GDD §17.6's IntelPip shape), in the hunt's colour.
func _draw_glyph(glyph: Label) -> void:
	if StringName(glyph.get_meta(&"kind", &"")) != &"hunt":
		return
	var centre := Vector2(GLYPH_X + 1, floorf(ROW_HEIGHT / 2.0)) - glyph.position
	var half := floori(DIAMOND / 2.0)
	var ink := UiPalette.hunt()
	for dy in range(-half, half + 1):
		var width := (half - absi(dy)) * 2 + 1
		glyph.draw_rect(Rect2(centre.x - floorf(width / 2.0), centre.y + dy, width, 1), ink)


func _flash(row: Control) -> void:
	var text := row.get_node("Text") as Label
	UiMotion.hop(text)
	text.add_theme_color_override(&"font_color", UiPalette.TITLE)
	var tween := text.create_tween()
	tween.tween_interval(FLASH_SECONDS)
	tween.tween_callback(text.remove_theme_color_override.bind(&"font_color"))


func _drop(key: String, animate: bool) -> void:
	var row_spec: Dictionary = _rows.get(key, {})
	_rows.erase(key)
	var row: Control = row_spec.get("row") as Control if not row_spec.is_empty() else null
	if row == null or not is_instance_valid(row):
		return
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not animate or not row.is_inside_tree():
		row.queue_free()
		return
	var tween := UiMotion.fade_out(row, FADE_SECONDS)
	if tween != null:
		tween.finished.connect(row.queue_free)
	else:
		row.queue_free()


func _on_row_input(event: InputEvent, key: String) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Overlay.hide_all_tooltips()
		if key.begins_with("quest:"):
			quest_requested.emit(StringName(key.trim_prefix("quest:")))
		else:
			quests_requested.emit()
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		Overlay.hide_all_tooltips()
		map_requested.emit(_row_cell(key))


# The map cell a right click on row [param key] shows: a quest's giver (READY) or site, else none.
func _row_cell(key: String) -> Vector2i:
	var quest := _quest_of(key)
	if quest == null or _ctx == null or _ctx.run == null or _ctx.run.registry == null:
		return Vector2i(-1, -1)
	if quest.state != Enums.QuestState.READY and quest.site_cell.x >= 0:
		return quest.site_cell
	var giver := _ctx.run.registry.get_entity(quest.giver_id)
	return giver.cell if giver != null else Vector2i(-1, -1)


func _quest_of(key: String) -> QuestState:
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null else null
	if session == null or session.hunt == null or session.hunt.quests == null or not key.begins_with("quest:"):
		return null
	var id := StringName(key.trim_prefix("quest:"))
	return session.hunt.quests.of_id(id)


func _row_tip(key: String) -> TooltipContent:
	if _ctx == null or _ctx.run == null:
		return null
	var content: TooltipContent = null
	if key == HUNT_KEY:
		content = HuntStatus.tracker_tooltip(HuntStatus.session_of(_ctx.run))
	else:
		content = quest_tooltip(HuntStatus.session_of(_ctx.run), _quest_of(key))
	if content == null or content.is_empty():
		return null
	content.placement = TooltipContent.Placement.MENU
	if _ctx.hud != null and is_instance_valid(_ctx.hud):
		content.bounds_rect = _ctx.hud.map_area_rect()
	return content


## The quest tooltip of a tracker row (GDD §15.6 "Quest"): its title, "QUEST · GIVER · REGION", the task with its
## progress, the hint, the rewards (+1 Lair Intel in the hunt's colour for a clue quest), a READY line; the footer
## names the clicks.
static func quest_tooltip(session: WorldSession, quest: QuestState) -> TooltipContent:
	if session == null or quest == null or session.hunt == null:
		return null
	var book := session.hunt.quests
	var subtitle := "QUEST · %s" % quest.giver_name.to_upper()
	if not quest.giver_region.is_empty():
		subtitle += " · %s" % quest.giver_region.to_upper()
	var content := TooltipContent.new().titled(quest.title(), UiPalette.TITLE, subtitle).section()
	content.row(book.task_line(quest))
	if quest.def != null and not quest.def.hint.is_empty():
		content.row(book.text_of(quest, quest.def.hint), UiPalette.TEXT_DIM)
	content.row("Reward: %d XP · %d gold" % [book.shown_xp(session, quest), book.shown_gold(quest)], UiPalette.GOLD)
	if quest.is_clue():
		content.row("+1 Lair Intel", UiPalette.hunt())
	if quest.state == Enums.QuestState.READY:
		content.row("Ready: return to %s." % quest.giver_name, UiPalette.GOLD)
	content.with_footer("CLICK: QUEST LOG · RIGHT-CLICK: SHOW ON MAP")
	return content
