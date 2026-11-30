class_name RunSummaryScreen
extends MenuScreen
## The run summary (UI_DESIGN 4.20; DECISIONS S4, S7): ESCAPED, YOU DIED or RUN ABANDONED with the mode line, THE
## RUN, KEPT (or NOTHING KEPT), FOUND with up to 12 icons and the DEATH RECAP from the RunResult; Continue, Play this
## seed again and Copy seed. BE phase A2 removed DD's daily, bout, Abyss, feats, Library, contracts, Market and
## graveyard lines and buttons with those features (and "saved": nothing is saved any more). The MainMenu shows it
## first whenever App.last_result holds a result. Scene: scenes/menu/run_summary_screen.tscn.
##
## Everything comes from the RunResult (M10's additions: start and end level, the leave reward, the floor count, the
## date, the multiplier, the found items with their definitions, the last hits): the death subtitle is "Killed by " +
## cause_of_death, and the recap joins the last hits with " · ". Keys: Enter activates the focused button (Continue
## first), Esc continues, R plays the seed again. It fades in over 0.3 s.
##
## Addition (milestone 20 step 6; DECISIONS JU15; ARCHITECTURE §39.7; UI_DESIGN 4.20 as amended by 32.6): the summary
## plays as a sequence. The headline comes with the screen's fade; then the lines appear one by one, [constant
## LINE_GAP] s apart (the subtitle, each row of THE RUN, the KEPT lines, FOUND, the recap), each fading in over
## [constant LINE_FADE] s; THE RUN's numbers (turns, kills, XP) count up from 0 with rising ticks. The buttons are there and working from the
## first frame, and any key or click ends the sequence at once (every line shown, every number at its value)
## without being taken from its usual meaning (Enter still continues). The getters read what the lines say once
## shown, never a number half counted.

## Proposed: Continue was chosen (the MainMenu clears App.last_result and shows home).
signal continued

## The summary's fade-in (UI_DESIGN 4.20).
const FADE_SECONDS := 0.3
## Icons FOUND shows (UI_DESIGN 4.20: 12, 8 when compact).
const MAX_ICONS := 12
## Icons FOUND shows on a compact canvas.
const MAX_ICONS_COMPACT := 8
## Addition (UI_DESIGN 25.6): the encounter lines the SAVED card shows before "+N more".
const MAX_ENCOUNTER_LINES := 4
## The content block's width (regular).
const BLOCK_WIDTH := 832
## Addition (DECISIONS UL14): a money line's plain text and tone (metadata keys).
const MONEY_META := &"money_text"
const MONEY_VARIATION_META := &"money_variation"
## The content block's width (compact).
const BLOCK_WIDTH_COMPACT := 752
## The pitch of THE RUN's rows.
const ROW_STEP := 15
## Addition (UI_DESIGN 17.6): the most lines the descent card holds (the recap card's height).
const RECAP_LINES := 4
## Addition: THE RUN's row labels.
const RUN_ROWS: Array[String] = ["Floor reached", "Turns", "Enemies killed", "XP gained", "Level-ups"]
## Addition (milestone 20 step 6; UI_DESIGN 32.6 "Run summary"): the time between two lines, a line's fade-in, the
## wait before the first line (into the screen's own fade).
const LINE_GAP := 0.12
const LINE_FADE := 0.1
const FIRST_LINE := 0.12
## Addition: a stamp's drop (pixels) and its time (QUAD in), then its dust and cue.
const STAMP_DROP := 2
const STAMP_SECONDS := 0.08
const STAMP_CUE := &"ui_stamp"
const STAMP_BURST := &"dust"

## Addition: copies text to the clipboard ([method DisplayServer.clipboard_set]; tests swap it).
var clipboard: Callable = Callable(DisplayServer, &"clipboard_set")

var _result: RunResult = null
var _headline: MenuHeadline
var _subtitle: Label
var _run_card: Panel
var _run_title: Label
var _run_rows: Array[Label] = []
var _run_values: Array[Label] = []
var _saved_card: Panel
var _saved_title: Label
var _saved_lines: VBoxContainer
var _found_card: Panel
var _found_title: Label
var _found_icons: HBoxContainer
var _found_names: RichTextLabel
var _recap_card: Panel
var _recap_title: Label
var _recap_lines: VBoxContainer
var _party_lines: VBoxContainer
var _continue: PixelButton
var _replay_seed: PixelButton
var _copy_seed: PixelButton
# Milestone 20 step 6: the sequence's beats ({nodes: Array, count: Dictionary, stamp: Label}), its tween, the final
# texts of the counting labels, the stamps' particles, and whether it plays.
var _beats: Array[Dictionary] = []
var _sequence: Tween = null
var _final_texts: Dictionary = {}
var _bursts: PixelBurst = null
var _playing: bool = false
var _beats_played: int = 0


func _init() -> void:
	super()
	_build()


func on_shown(data: Dictionary) -> void:
	var given: Variant = data.get("result")
	if given is RunResult:
		show_result(given as RunResult)
	UiMotion.fade_in(self, FADE_SECONDS)
	super(data)
	if given is RunResult:
		play_sequence()


func on_hidden() -> void:
	finish_sequence()
	if _bursts != null:
		_bursts.clear()
	super()


# --- The sequence (milestone 20 step 6) ------------------------------------------------------------------------------


## Addition (milestone 20 step 6; UI_DESIGN 32.6): plays the summary's sequence from its start (the lines hidden, then
## shown one by one, the counts, the stamps). Returns how many beats it has.
func play_sequence() -> int:
	finish_sequence()
	if _result == null:
		return 0
	_beats = _build_beats()
	for beat: Dictionary in _beats:
		for node: CanvasItem in beat["nodes"]:
			UiMotion.stop_fade(node)
			node.modulate.a = 0.0
	_beats_played = 0
	_playing = true
	_sequence = create_tween()
	for i in _beats.size():
		_sequence.tween_interval(FIRST_LINE if i == 0 else LINE_GAP)
		_sequence.tween_callback(_play_beat.bind(i))
	_sequence.tween_callback(func() -> void: _playing = false)
	return _beats.size()


## Addition: ends the sequence at once: every line shown, every number at its value, every stamp landed (silently). Safe to
## call when nothing plays.
func finish_sequence() -> void:
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	_sequence = null
	for beat: Dictionary in _beats:
		for node: CanvasItem in beat["nodes"]:
			if is_instance_valid(node):
				UiMotion.stop_fade(node)
				node.modulate.a = 1.0
		var count: Dictionary = beat.get("count", {})
		if not count.is_empty() and is_instance_valid(count["label"]):
			var label: Label = count["label"]
			UiMotion.stop_count(label)
			label.text = _final_texts.get(label, label.text)
		var stamp: Control = beat.get("stamp")
		if stamp != null and is_instance_valid(stamp):
			UiMotion.stop_slide(stamp)
	_beats_played = _beats.size()
	_playing = false


## Addition: whether the sequence is playing.
func is_playing() -> bool:
	return _playing


## Addition: the sequence's beats played so far, and how many it has: [code][played, total][/code] (tests).
func sequence_progress() -> Array[int]:
	return [_beats_played, _beats.size()]


## Addition: the particles of the stamps (tests, captures).
func bursts() -> PixelBurst:
	return _bursts


## Addition (milestone 21 step 5; tests): the controls of the sequence that land as stamps, in order.
func stamp_targets() -> Array[Control]:
	var out: Array[Control] = []
	for beat: Dictionary in _beats:
		var stamp: Control = beat.get("stamp")
		if stamp != null:
			out.append(stamp)
	return out


# Any key or click ends the sequence at once; the event goes on to its usual meaning (Enter continues, R replays).
func _input(event: InputEvent) -> void:
	if not _playing or not is_visible_in_tree() or Overlay.has_modal():
		return
	var key := event as InputEventKey
	var press := event as InputEventMouseButton
	if (key != null and key.pressed and not key.echo) or (press != null and press.pressed):
		finish_sequence()


# The beats in the order the summary reads: the subtitle, THE RUN's rows (with its card on the first), the KEPT
# lines, FOUND, the recap. A row whose value is a whole number ("214", "+1980") counts. (DD stamped an Abyss record,
# new feats and a won bout's lines, removed in BE phase A2: no beat stamps now, the stamp itself stays.)
func _build_beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_final_texts.clear()
	out.append({"nodes": [_subtitle]})
	for i: int in _run_rows.size():
		var nodes: Array = [_run_rows[i], _run_values[i]]
		if i == 0:
			nodes = [_run_card, _run_title, _run_rows[i], _run_values[i]]
		var beat := {"nodes": nodes}
		var value := _run_values[i]
		var count := _count_of(value)
		if not count.is_empty():
			_final_texts[value] = value.text
			beat["count"] = count
		out.append(beat)
	out.append({"nodes": [_saved_card, _saved_title]})
	for child: Node in _saved_lines.get_children():
		if child is Label or child.has_meta(MONEY_META):
			out.append({"nodes": [child]})
	out.append({"nodes": [_found_card, _found_title]})
	if _found_icons.visible:
		out.append({"nodes": [_found_icons, _found_names]})
	if _party_lines.visible:
		for child: Node in _party_lines.get_children():
			if child is Label:
				out.append({"nodes": [child]})
	if _recap_card.visible:
		out.append({"nodes": [_recap_card, _recap_title]})
		for child: Node in _recap_lines.get_children():
			if child is Label:
				out.append({"nodes": [child]})
	return out


# {label, to, format} when [param value]'s text is a whole number, optionally signed with "+"; {} otherwise.
func _count_of(value: Label) -> Dictionary:
	var text := value.text
	var plus := text.begins_with("+")
	var digits := text.trim_prefix("+")
	if digits.is_empty() or not digits.is_valid_int() or int(digits) <= 0:
		return {}
	return {"label": value, "to": int(digits), "format": "+%d" if plus else "%d"}


func _play_beat(index: int) -> void:
	if not is_inside_tree() or index >= _beats.size():
		return
	_beats_played = index + 1
	var beat := _beats[index]
	for node: CanvasItem in beat["nodes"]:
		if is_instance_valid(node):
			UiMotion.fade_in(node, LINE_FADE)
	var count: Dictionary = beat.get("count", {})
	if not count.is_empty():
		var to: int = count["to"]
		UiMotion.count_up(count["label"], 0, to, UiMotion.count_seconds(to), count["format"])
	var stamp: Control = beat.get("stamp")
	if stamp != null:
		UiMotion.slide_in(stamp, Vector2(0, -STAMP_DROP), STAMP_SECONDS, 0.0, false, Tween.TRANS_QUAD, Tween.EASE_IN)
		var landing := create_tween()
		landing.tween_interval(STAMP_SECONDS)
		landing.tween_callback(_land_stamp.bind(stamp))


# A stamp landed: its dust along the text's foot and the stamp's cue.
func _land_stamp(stamp: Control) -> void:
	if not is_inside_tree() or not is_instance_valid(stamp):
		return
	Audio.play(STAMP_CUE)
	var bursts_node := _ensure_bursts()
	var span := _stamp_span(stamp)
	var foot := stamp.get_global_rect().position - get_global_rect().position + Vector2(span.x, stamp.size.y)
	var def := PixelBurst.burst(STAMP_BURST)
	var lift := def.offset if def != null else Vector2.ZERO
	for x: float in [0.0, span.y * 0.5, span.y]:
		bursts_node.emit(STAMP_BURST, (foot + Vector2(x, -2) - lift).round())


# The text of a stamp across its control: [left, width] in its own pixels (a Label's from its left edge, the centred
# headline's from where its text starts).
func _stamp_span(stamp: Control) -> Vector2:
	if stamp is MenuHeadline:
		var head := stamp as MenuHeadline
		var width := minf(head.size.x, head.text_width())
		var left := floorf((head.size.x - width) / 2.0) if head.alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0
		return Vector2(left, width)
	var label := stamp as Label
	if label == null:
		return Vector2(0.0, stamp.size.x)
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var text_width := minf(label.size.x, font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x) if font != null else label.size.x
	return Vector2(0.0, text_width)


# The particle node on top of the cards (made on first use, Particles setting applied).
func _ensure_bursts() -> PixelBurst:
	if _bursts == null:
		_bursts = PixelBurst.new()
		_bursts.name = "Bursts"
		add_child(_bursts)
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	return _bursts


# The text [param label] says once the sequence is done (a counting label's final value).
func _text_of(label: Label) -> String:
	return _final_texts.get(label, label.text)


func default_focus() -> Control:
	return _continue


func handle_cancel() -> bool:
	continue_to_menu()
	return true


func handle_key(event: InputEventKey) -> bool:
	if MenuScreen.is_letter(event, KEY_R) and _replay_seed.visible:
		replay_seed()
		return true
	return false


## Proposed: Fills the screen from [param result].
func show_result(result: RunResult) -> void:
	# Milestone 20 step 6: a sequence still playing ends first (its final texts are the last result's).
	finish_sequence()
	_beats.clear()
	_final_texts.clear()
	_result = result
	if result == null:
		return
	_fill_headline()
	_fill_run()
	_fill_saved()
	# UI_DESIGN 25.6: the run's encounters close the KEPT card.
	for entry: Dictionary in encounter_lines(result):
		_line(_saved_lines, str(entry["text"]), entry["variation"])
	_fill_found()
	_fill_recap()
	_fill_guild()
	_fill_buttons()
	layout()


## Addition: the result shown.
func shown_result() -> RunResult:
	return _result


## Addition: the headline's text and colour variation: {text, color} (tests).
func headline() -> Dictionary:
	return {"text": _headline.shown_text(), "color": _headline.segment_color(0)}


## Addition: the subtitle.
func subtitle() -> String:
	return _subtitle.text


## Addition: THE RUN as "label: value" lines (tests).
func run_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for i in _run_rows.size():
		out.append("%s: %s" % [_run_rows[i].text, _text_of(_run_values[i])])
	return out


## Addition: the SAVED card's title and lines, title first (tests).
func saved_lines() -> PackedStringArray:
	var out := PackedStringArray([_saved_title.text])
	for child: Node in _saved_lines.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child.has_meta(MONEY_META):
			out.append(str(child.get_meta(MONEY_META)))
	return out


## Addition: the variation of the SAVED card's line [param index] (tests: success, warning, danger).
func saved_line_variation(index: int) -> StringName:
	var labels := _saved_lines.get_children()
	if index < 0 or index >= labels.size():
		return &""
	if labels[index].has_meta(MONEY_VARIATION_META):
		return labels[index].get_meta(MONEY_VARIATION_META)
	return (labels[index] as Label).theme_type_variation if labels[index] is Label else &""


## Addition (2026-11-14, DECISIONS UL14; tests): the coins the SAVED card's money lines show.
func saved_coins() -> int:
	var count := 0
	for child: Node in _saved_lines.get_children():
		if child.has_meta(MONEY_META):
			for part: Node in child.get_children():
				if part is TextureRect:
					count += 1
	return count


## Addition: FOUND's names line and how many icons it shows: {names, icons}.
func found() -> Dictionary:
	return {"names": _found_names.get_parsed_text(), "icons": _found_icons.get_child_count()}


## Addition: the DEATH RECAP's lines (empty when the card is hidden).
func recap_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if not _recap_card.visible:
		return out
	for child: Node in _recap_lines.get_children():
		if child is Label:
			out.append((child as Label).text)
	return out


## Addition: the button [param id] (&"continue", &"replay_seed", &"copy_seed").
func button(id: StringName) -> PixelButton:
	match id:
		&"continue":
			return _continue
		&"replay_seed":
			return _replay_seed
		&"copy_seed":
			return _copy_seed
	return null


## Addition: Continue: back to the main menu (the MainMenu clears the result).
func continue_to_menu() -> void:
	continued.emit()


## Addition: Play this seed again: a new run of the run's seed with the default hero, at once (DD opened its random
## dungeon dialog, removed in BE phase A2).
func replay_seed() -> void:
	if _result == null or main_menu == null:
		return
	main_menu.start_run(App.dev_selection(_result.run_seed))


## Addition: Copy seed: the run's seed to the clipboard, with a system toast.
func copy_seed() -> void:
	if _result == null:
		return
	if clipboard.is_valid():
		clipboard.call(str(_result.run_seed))
	Overlay.toast("Seed copied.", &"system")


## Addition: the mode line of [param run_result]: "Seed 1834502291 · Basic Ruins · XP ×1" (DD's daily, weekend and
## Abyss lines were removed in BE phase A2).
static func mode_line(run_result: RunResult) -> String:
	var parts := PackedStringArray()
	parts.append("Seed %d" % run_result.run_seed)
	parts.append(run_result.dungeon_name)
	parts.append("XP " + UiFormat.times(run_result.xp_multiplier))
	return UiFormat.join(parts)


func layout() -> void:
	if _headline == null or size.x <= 0.0:
		return
	var compact := is_compact()
	var block := BLOCK_WIDTH_COMPACT if compact else BLOCK_WIDTH
	var bx := floori((size.x - block) / 2.0)
	_headline.font_variation = &"TitleLabel" if compact else &"DisplayLabel"
	var head := _headline.get_combined_minimum_size()
	MenuScreen.place(_headline, Vector2(0, row_y(24, 12)), Vector2(size.x, head.y))
	MenuScreen.place(_subtitle, Vector2(bx, row_y(92, 56)), Vector2(block, 15))
	var cards_y := row_y(124, 80)
	var run_width := 368 if compact else 400
	var saved_x := 384 if compact else 416
	var saved_width := 368 if compact else 416
	MenuScreen.place(_run_card, Vector2(bx, cards_y), Vector2(run_width, 116))
	MenuScreen.place(_saved_card, Vector2(bx + saved_x, cards_y), Vector2(saved_width, 116))
	var found_height := _found_height()
	MenuScreen.place(_found_card, Vector2(bx, row_y(252, 204)), Vector2(block, found_height))
	MenuScreen.place(_recap_card, Vector2(bx, row_y(320, 268) + found_height - 56), Vector2(block, 86))
	_layout_cards(run_width, saved_width, block)
	var buttons: Array[PixelButton] = []
	var total := 0.0
	for node: PixelButton in [_continue, _replay_seed, _copy_seed]:
		if node.visible:
			buttons.append(node)
			total += node.get_combined_minimum_size().x
	total += 8 * maxi(0, buttons.size() - 1)
	var x := floorf((size.x - total) / 2.0)
	var y := size.y - (40 if compact else 52)
	for node: PixelButton in buttons:
		var width := node.get_combined_minimum_size().x
		MenuScreen.place(node, Vector2(x, y), Vector2(width, 21))
		x += width + 8


## The button row (H − 52, H − 40 compact): toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_continue, _replay_seed, _copy_seed]
	return row_top(row)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_headline = MenuHeadline.new()
	_headline.alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_headline)
	_subtitle = MenuScreen.make_label("", &"BodyLabel")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_run_card = _card()
	_run_title = _card_title(_run_card, "The run")
	for label_text: String in RUN_ROWS:
		var label := MenuScreen.make_label(label_text, &"MutedLabel")
		_run_card.add_child(label)
		_run_rows.append(label)
		var value := MenuScreen.make_label("", &"BodyLabel")
		_run_card.add_child(value)
		_run_values.append(value)
	_saved_card = _card()
	_saved_title = _card_title(_saved_card, "Kept")
	_saved_lines = _lines_box(_saved_card)
	_found_card = _card()
	_found_title = _card_title(_found_card, "Found")
	_found_icons = HBoxContainer.new()
	_found_icons.theme_type_variation = &"StackRow"
	_found_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_found_card.add_child(_found_icons)
	# DECISIONS UL21 (the user's third list): the names in their rarity colours, so a rich line.
	_found_names = StatIcons.rich_label("")
	_found_names.fit_content = false
	_found_names.clip_contents = true
	_found_card.add_child(_found_names)
	_party_lines = _lines_box(_found_card)
	_party_lines.visible = false
	_recap_card = _card()
	_recap_title = _card_title(_recap_card, "Death recap")
	_recap_lines = _lines_box(_recap_card)
	_continue = MenuScreen.make_button("Continue", &"PrimaryButton", "Enter")
	_continue.confirmed.connect(continue_to_menu)
	_replay_seed = MenuScreen.make_button("Play this seed again", &"ActionButton", "R")
	_replay_seed.confirmed.connect(replay_seed)
	_copy_seed = MenuScreen.make_button("Copy seed", &"ActionButton")
	_copy_seed.confirmed.connect(copy_seed)
	for node: PixelButton in [_continue, _replay_seed, _copy_seed]:
		add_child(node)


func _card() -> Panel:
	var card := Panel.new()
	card.theme_type_variation = &"CardPanel"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	return card


func _card_title(card: Panel, text: String) -> Label:
	var title := MenuScreen.make_label(text, &"CardTitle")
	card.add_child(title)
	return title


func _lines_box(card: Panel) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.theme_type_variation = &"StackColumn"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	return box


## Addition (2026-11-14, DECISIONS UL14, the user's word: "gold numbers should be yellow and have the proper coin icon
## next to them, while the profit [...] should be green if positive and red if negative"): a money line of the SAVED
## card, a row of [param parts] each [code]{"text", "variation"}[/code], a part with [code]"coin": true[/code] drawn
## behind the gold coin (StatIcons.GOLD). Its plain text and [param variation] (its tone, as the Label it replaces had)
## are kept as metadata for the tests and the staged opening.
func _money_line(box: VBoxContainer, parts: Array, variation: StringName = &"BodyLabel") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := ""
	for part: Dictionary in parts:
		if bool(part.get("coin", false)):
			var coin := StatIcons.rect(StatIcons.GOLD)
			if coin != null:
				coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(coin)
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(2, 0)
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(gap)
		var piece := MenuScreen.make_label(str(part["text"]), part.get("variation", &"BodyLabel"))
		row.add_child(piece)
		text += str(part["text"])
	row.set_meta(MONEY_META, text)
	row.set_meta(MONEY_VARIATION_META, variation)
	box.add_child(row)


func _line(box: VBoxContainer, text: String, variation: StringName = &"BodyLabel") -> void:
	if text.is_empty():
		return
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)


# Milestone 21 step 5: the last line [param box] holds (the one [method _line] just added), or null.
func _last_line(box: VBoxContainer) -> Label:
	var count := box.get_child_count()
	return box.get_child(count - 1) as Label if count > 0 else null


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


# --- Filling -------------------------------------------------------------------------------------------------------


func _fill_headline() -> void:
	match _result.end:
		Enums.RunEnd.LEFT_SAVED:
			_headline.set_text("ESCAPED", &"SuccessLabel")
		Enums.RunEnd.DIED:
			_headline.set_text("YOU DIED", &"DangerLabel")
		Enums.RunEnd.ABANDONED:
			_headline.set_text("RUN ABANDONED", &"MutedLabel")
		_:
			_headline.set_text("RUN OVER", &"BodyLabel")
	if _result.end == Enums.RunEnd.DIED:
		var where := "on floor %d, turn %d." % [maxi(1, _result.floors_reached), _result.rounds]
		var cause := _result.cause_of_death
		_subtitle.text = ("Killed by %s %s" % [cause, where]) if not cause.is_empty() else "You died %s" % where
	else:
		_subtitle.text = mode_line(_result)


func _fill_run() -> void:
	_run_title.text = "The run"
	for i: int in _run_rows.size():
		_run_rows[i].text = RUN_ROWS[i]
	_run_values[0].text = "%d of %d" % [maxi(1, _result.floors_reached), maxi(1, _result.floor_count)]
	_run_values[0].theme_type_variation = &"BodyLabel"
	_run_values[1].text = str(_result.rounds)
	_run_values[2].text = str(_result.kills)
	_run_values[3].text = "+%d" % _result.xp_gained
	_run_values[3].theme_type_variation = &"XpLabel"
	if _result.levels_gained > 0:
		_run_values[4].text = "%d (%d to %d)" % [_result.levels_gained, _result.start_level,
				_result.start_level + _result.levels_gained]
	else:
		_run_values[4].text = "none"
	_run_values[4].theme_type_variation = &"BodyLabel"


# The KEPT card (BE phase A2: nothing is saved; a leave keeps the run's gains for the rest of the session only).
func _fill_saved() -> void:
	_clear(_saved_lines)
	var who := _result.profile_name
	if _result.saved:
		_saved_title.text = "Kept"
		_line(_saved_lines, "You escaped with your finds.", &"SuccessLabel")
		if _result.end_level > _result.start_level:
			_line(_saved_lines, "%s is now level %d (was %d)." % [who, _result.end_level, _result.start_level])
		else:
			_line(_saved_lines, "%s stays at level %d." % [who, _result.end_level])
		var found_count := _result.found_items.size()
		if found_count > 0:
			_line(_saved_lines, "Kept: %s." % UiFormat.count_noun(found_count, "new item"))
		if _result.leave_xp > 0:
			var detail := ""
			if not is_equal_approx(_result.xp_multiplier, 1.0):
				detail = " (run %s)" % UiFormat.times(_result.xp_multiplier)
			_line(_saved_lines, "Leave reward +%d XP%s." % [_result.leave_xp, detail], &"XpLabel")
		return
	_saved_title.text = "Nothing kept"
	match _result.end:
		Enums.RunEnd.DIED:
			_line(_saved_lines, "Death ends the run.")
		Enums.RunEnd.ABANDONED:
			_line(_saved_lines, "The run was abandoned.")
		_:
			_line(_saved_lines, "Nothing from this run was kept.")


func _fill_found() -> void:
	_clear(_found_icons)
	var limit := MAX_ICONS_COMPACT if is_compact() else MAX_ICONS
	for entry: Dictionary in found_order(_result):
		if _found_icons.get_child_count() >= limit:
			break
		var def := entry.get("def") as ItemDef
		if def == null or def.icon == null:
			continue
		var icon := TextureRect.new()
		icon.texture = def.icon
		icon.custom_minimum_size = Vector2(32, 32)
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		icon.mouse_entered.connect(_show_item_tip.bind(icon, def, int(entry.get("count", 1))))
		icon.mouse_exited.connect(Overlay.hide_tooltip.bind(icon))
		_found_icons.add_child(icon)
	_found_names.text = ""


## The names line: as many "Name ×N" as fit, rarest first ([method found_order]), each in its rarity's colour (gold
## in gold), then "+N more" (fitted once the card's width is known; DECISIONS UL21).
func _fit_names(width: float) -> void:
	if _result == null:
		return
	var order := found_order(_result)
	if order.is_empty():
		_found_names.text = "[color=#%s]Nothing found.[/color]" % UiPalette.TEXT_MUTED.to_html(false)
		return
	var font := _found_names.get_theme_font(&"normal_font")
	var font_size := _found_names.get_theme_font_size(&"normal_font_size")
	var shown := order.size()
	while shown > 0:
		var plain := found_names_text(order, shown, false)
		if font == null or font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			_found_names.text = found_names_text(order, shown, true)
			return
		shown -= 1
	_found_names.text = found_names_text(order, 0, true)


## Addition (DECISIONS UL21, the user's third list of 2026-11-14: "the 'found' item list should have the items with
## their rarity color [...] the most rare items will be displayed first, and gold should be yellow"): the run's found
## items, rarest first; currency leads its rarity, else the first found first. Each entry is {"def", "count", "text"}
## ("text" is the summary's "Name ×N"; "def" is null for an entry without one).
static func found_order(result: RunResult) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if result == null:
		return out
	for i: int in result.items_found.size():
		var entry: Dictionary = result.found_items[i] if i < result.found_items.size() else {}
		out.append({"def": entry.get("def") as ItemDef, "count": int(entry.get("count", 1)),
				"text": result.items_found[i], "index": i})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var rank_a := _found_rank(a["def"] as ItemDef)
		var rank_b := _found_rank(b["def"] as ItemDef)
		if rank_a != rank_b:
			return rank_a > rank_b
		return int(a["index"]) < int(b["index"]))
	return out


# The sort rank of a found item: its rarity, currency half a step above its own (null: below everything).
static func _found_rank(def: ItemDef) -> float:
	if def == null:
		return -1.0
	return float(def.rarity) + (0.5 if def.is_currency else 0.0)


## Addition (DECISIONS UL21): the first [param shown] entries of [param order] joined with ", ", then "+N more" for
## the rest; with [param rich], BBCode with each name in its rarity colour ([method ItemText.rarity_color]) and the
## rest muted.
static func found_names_text(order: Array[Dictionary], shown: int, rich: bool) -> String:
	var parts := PackedStringArray()
	for i: int in mini(shown, order.size()):
		var text := str(order[i]["text"])
		if rich:
			var def := order[i]["def"] as ItemDef
			var color := ItemText.rarity_color(def, DB.config) if def != null else UiPalette.TEXT
			text = "[color=#%s]%s[/color]" % [color.to_html(false), UiFormat.escape_bbcode(text)]
		parts.append(text)
	var line := ", ".join(parts)
	var rest := order.size() - mini(shown, order.size())
	if rest > 0:
		var more := "+%d more" % rest
		if rich:
			more = "[color=#%s]%s[/color]" % [UiPalette.TEXT_MUTED.to_html(false), more]
		line = more if line.is_empty() else line + " " + more
	return line


func _fill_recap() -> void:
	_clear(_recap_lines)
	_recap_card.visible = _result.end == Enums.RunEnd.DIED
	if not _recap_card.visible:
		return
	_recap_title.text = "Death recap"
	if not _result.cause_of_death.is_empty():
		_line(_recap_lines, "Killing blow: %s." % _result.cause_of_death, &"DangerLabel")
	if not _result.recent_hits.is_empty():
		_line(_recap_lines, "Last hits, oldest first: " + UiFormat.join(PackedStringArray(_result.recent_hits)))
	if _recap_lines.get_child_count() == 0:
		_line(_recap_lines, "You died on floor %d." % maxi(1, _result.floors_reached), &"MutedLabel")


func _fill_buttons() -> void:
	_replay_seed.visible = true
	_copy_seed.visible = true
	var chain: Array[Control] = []
	for node: PixelButton in [_continue, _replay_seed, _copy_seed]:
		if node.visible:
			chain.append(node)
	MenuScreen.chain_focus(chain, true)


func _layout_cards(run_width: int, saved_width: int, block: int) -> void:
	MenuScreen.place(_run_title, Vector2(8, 6), _run_title.get_combined_minimum_size())
	for i in _run_rows.size():
		var y := 21 + ROW_STEP * i
		MenuScreen.place(_run_rows[i], Vector2(8, y), Vector2(150, 15))
		MenuScreen.place(_run_values[i], Vector2(160, y), Vector2(run_width - 168, 15))
	MenuScreen.place(_saved_title, Vector2(8, 6), _saved_title.get_combined_minimum_size())
	for child: Node in _saved_lines.get_children():
		(child as Control).custom_minimum_size = Vector2(saved_width - 16, 0)
	MenuScreen.place(_saved_lines, Vector2(8, 21), Vector2(saved_width - 16, 90))
	MenuScreen.place(_found_title, Vector2(8, 6), _found_title.get_combined_minimum_size())
	var icons := _found_icons.get_combined_minimum_size()
	MenuScreen.place(_found_icons, Vector2(8, 19), icons)
	var names_x := 8.0 + icons.x + (8.0 if icons.x > 0.0 else 0.0)
	_fit_names(block - names_x - 8)
	MenuScreen.place(_found_names, Vector2(names_x, 27), Vector2(block - names_x - 8, 15))
	for child: Node in _party_lines.get_children():
		(child as Control).custom_minimum_size = Vector2(block - 16, 0)
	MenuScreen.place(_party_lines, Vector2(8, 21), Vector2(block - 16, _found_height() - 25))
	MenuScreen.place(_recap_title, Vector2(8, 6), _recap_title.get_combined_minimum_size())
	for child: Node in _recap_lines.get_children():
		(child as Control).custom_minimum_size = Vector2(block - 16, 0)
	MenuScreen.place(_recap_lines, Vector2(8, 21), Vector2(block - 16, 60))


## Addition (UI_DESIGN 13.14): true when the run had a payroll or a party (a profile with a roster): the Saved card
## then reads "Payroll and treasury" and the Found card "Party".
func is_guild_layout() -> bool:
	return _result != null and (not _result.payroll.is_empty() or not _result.members.is_empty() \
			or not _result.pet.is_empty())


## Addition: the Party card's lines (tests).
func party_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in _party_lines.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is RichTextLabel:
			out.append((child as RichTextLabel).get_parsed_text())
	return out


# The Found card's height: 56, or one 15-px line per party line in the guild layout.
func _found_height() -> int:
	if not is_guild_layout():
		return 56
	return maxi(56, 25 + ROW_STEP * _party_lines.get_child_count())


# The guild layout of 13.14: the payroll and treasury lines (the saved sentence first), and the party's rows.
func _fill_guild() -> void:
	var guild_layout := is_guild_layout()
	_party_lines.visible = guild_layout
	_found_icons.visible = not guild_layout
	_found_names.visible = not guild_layout
	_clear(_party_lines)
	if not guild_layout:
		return
	var saved := _result.saved
	_clear(_saved_lines)
	_saved_title.text = "Payroll and treasury"
	_line(_saved_lines, "You escaped with your finds." if saved else "Nothing kept: the run keeps nothing.",
			&"SuccessLabel" if saved else &"WarningLabel")
	var wages := int(_result.payroll.get("wages", 0))
	var bench := int(_result.payroll.get("bench", 0))
	# treasury_before is read once the payday was paid: the treasury before the run had the payroll in it too.
	# DECISIONS UL14: the gold amounts in gold behind the coin, what was paid in danger, the net in its sign's colour.
	_money_line(_saved_lines, [{"text": "Treasury before the run: "},
			{"text": str(_result.treasury_before + wages + bench), "variation": &"GoldLabel", "coin": true}])
	_money_line(_saved_lines, [{"text": "Paid at the start (wages %d, bench pay %d): " % [wages, bench]},
			{"text": UiFormat.signed(-(wages + bench)), "variation": &"DangerLabel" if wages + bench > 0 else &"BodyLabel",
			"coin": true}], &"DangerLabel" if wages + bench > 0 else &"BodyLabel")
	if saved:
		_money_line(_saved_lines, [{"text": "Gold found: "},
				{"text": UiFormat.signed(_result.purse), "variation": &"GoldLabel", "coin": true}], &"SuccessLabel")
	else:
		_line(_saved_lines, "Gold found: lost with the run", &"MutedLabel")
	var net := _result.treasury_after - _result.treasury_before - wages - bench
	var tone := &"SuccessLabel" if net >= 0 else &"DangerLabel"
	_money_line(_saved_lines, [{"text": "Treasury now: "},
			{"text": str(_result.treasury_after), "variation": &"GoldLabel", "coin": true},
			{"text": " · net "}, {"text": UiFormat.signed(net), "variation": tone}], tone)
	_found_title.text = "Party"
	if not _result.items_found.is_empty():
		# DECISIONS UL21: the four rarest in their rarity colours, gold in gold, the rest counted.
		var found_line := StatIcons.rich_label("[color=#%s]Found:[/color] %s" % [UiPalette.TEXT_MUTED.to_html(false),
				found_names_text(found_order(_result), 4, true)])
		found_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_party_lines.add_child(found_line)
	var limit := DB.config.guild.owed_limit if DB.config != null and DB.config.guild != null else 3
	for left_name: Variant in _result.payroll.get("left", []):
		_line(_party_lines, "%s left the guild before the run: owed %d runs." % [str(left_name), limit],
				&"WarningLabel")
	if _result.members.is_empty() and _result.pet.is_empty():
		_line(_party_lines, "Nobody came. Bench pay: %d." % bench, &"MutedLabel")
	for member: Dictionary in _result.members:
		_line(_party_lines, _member_line(member), &"DangerLabel" if bool(member.get("died", false)) else
				(&"WarningLabel" if bool(member.get("fell", false)) else &"BodyLabel"))
	# UI_DESIGN 24.7: the pet's line, and a tamed pet kept or left behind.
	for pet_line: Dictionary in pet_lines(_result):
		_line(_party_lines, str(pet_line["text"]), pet_line["variation"])


# One member's row: "Brannoc · Level 3 » 4 (Strength) · 2 kills · wage 8 » 11", or its fall or death.
static func _member_line(member: Dictionary) -> String:
	var parts := PackedStringArray([str(member.get("name", ""))])
	var start := int(member.get("start_level", 1))
	var end := int(member.get("end_level", start))
	if end > start:
		var points := PackedStringArray()
		for attribute: Variant in member.get("points", []):
			points.append(String(attribute).capitalize())
		parts.append("Level %d » %d (%s)" % [start, end, ", ".join(points)])
	else:
		parts.append("Level %d" % end)
	parts.append(UiFormat.count_noun(int(member.get("kills", 0)), "kill"))
	var before := int(member.get("wage_before", 0))
	var after := int(member.get("wage_after", before))
	parts.append("wage %d » %d" % [before, after] if after != before else "wage %d" % after)
	if bool(member.get("died", false)):
		parts.append("DIED: LEFT THE GUILD")
	elif bool(member.get("fell", false)):
		parts.append("FELL: WOUNDED, SITS OUT THE NEXT RUN")
	return UiFormat.join(parts)


func _show_item_tip(icon: Control, def: ItemDef, count: int) -> void:
	var content: TooltipContent = ItemTooltips.build(def, null, count, ItemTooltips.CONTEXT_PILE)
	if content != null:
		Overlay.show_tooltip(icon, content)


## Addition: where a part of the screen sits (&"headline", &"subtitle", &"run", &"saved", &"found", &"recap"), in the
## screen's coordinates (tests: the regular and compact layouts of 4.20).
func part_rect(part: StringName) -> Rect2:
	var node: Control = null
	match part:
		&"headline":
			node = _headline
		&"subtitle":
			node = _subtitle
		&"run":
			node = _run_card
		&"saved":
			node = _saved_card
		&"found":
			node = _found_card
		&"recap":
			node = _recap_card
	return Rect2(node.position, node.size) if node != null else Rect2()


## Addition (UI_DESIGN 25.6; DECISIONS EN20): the SAVED card's encounter lines of [param result], in the order done,
## each [code]{text, variation}[/code] by its tone (success, muted, text); at most 4, then "+2 more". Empty without
## encounters (BE phase A2 removed the champion doors' lines that followed them).
static func encounter_lines(result: RunResult) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if result == null:
		return out
	var variations := {&"success": &"SuccessLabel", &"muted": &"MutedLabel"}
	var entries: Array[Dictionary] = []
	entries.append_array(result.encounters)
	for entry: Dictionary in entries:
		if out.size() >= MAX_ENCOUNTER_LINES:
			out.append({"text": "+%d more" % (entries.size() - MAX_ENCOUNTER_LINES), "variation": &"MutedLabel"})
			break
		out.append({"text": str(entry.get("text", "")),
			"variation": variations.get(entry.get("tone", &"text"), &"BodyLabel")})
	return out


## Addition (UI_DESIGN 24.7; DECISIONS PE25): the Party card's pet lines of [param result]: "Nibbles · Giant Rat 2 » 3 ·
## 5 kills" (+ "ran home hurt" or "died"), then for a pet tamed in the run "Tamed: Nibbles the Giant Rat joins your
## pets." or "Nibbles stays behind: the run was not saved."; each [code]{text, variation}[/code]. Empty without a pet.
static func pet_lines(result: RunResult) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if result == null or result.pet.is_empty():
		return out
	var pet := result.pet
	var rules := DB.config.pets if DB.config != null else null
	var pet_name := str(pet.get("name", ""))
	var kind := PetOps.species_name(rules, str(pet.get("species", "")))
	var start := int(pet.get("start_level", 1))
	var end := int(pet.get("end_level", start))
	var parts := PackedStringArray([pet_name, "%s %s" % [kind, ("%d » %d" % [start, end]) if end > start else str(end)],
		UiFormat.count_noun(int(pet.get("kills", 0)), "kill")])
	var died := bool(pet.get("died", false))
	var fell := bool(pet.get("fell", false))
	if died:
		parts.append("died")
	elif fell:
		parts.append("ran home hurt")
	out.append({"text": UiFormat.join(parts),
		"variation": &"DangerLabel" if died else (&"WarningLabel" if fell else &"AllyLabel")})
	if bool(pet.get("tamed", false)):
		if bool(pet.get("kept", false)):
			out.append({"text": "Tamed: %s the %s joins your pets." % [pet_name, kind], "variation": &"SuccessLabel"})
		elif not died:
			out.append({"text": "%s stays behind: the run was not saved." % pet_name, "variation": &"MutedLabel"})
	return out
