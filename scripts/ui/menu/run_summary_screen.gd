class_name RunSummaryScreen
extends MenuScreen
## The run summary (UI_DESIGN 4.20; DECISIONS S4, S5, S7): ESCAPED, YOU DIED or RUN ABANDONED with the mode line, THE
## RUN, SAVED (or NOTHING SAVED and the ironman deletion), FOUND with up to 12 icons and the DEATH RECAP from the
## RunResult; Continue, Try the daily again, Play this seed again and Copy seed. The MainMenu shows it first whenever
## App.last_result holds a result. Scene: scenes/menu/run_summary_screen.tscn.
##
## Everything comes from the RunResult (M10's additions: start and end level, the leave reward, the floor count, the
## date, the multiplier, the found items with their definitions, the last hits): the death subtitle is "Killed by " +
## cause_of_death, and the recap joins the last hits with " · ". Keys: Enter activates the focused button (Continue
## first), Esc continues, R plays a random seed again. It fades in over 0.3 s.
##
## Addition (milestone 20 step 6; DECISIONS JU15; ARCHITECTURE §39.7; UI_DESIGN 4.20 as amended by 32.6): the summary
## plays as a sequence. The headline comes with the screen's fade; then the lines appear one by one, [constant
## LINE_GAP] s apart (the subtitle, each row of THE RUN, the SAVED lines, FOUND, the recap), each fading in over
## [constant LINE_FADE] s; THE RUN's numbers (turns, kills, XP) count up from 0 with rising ticks; a record (the
## Abyss's new deepest floor) and the run's new feats land as a stamp: a 2-px drop, dust and ui_stamp; a won daily
## rains confetti, popped up across the screen under the headline ([constant CONFETTI_WAVES] waves). The buttons are
## there and working from
## the first frame, and any key or click ends the sequence at once (every line shown, every number at its value)
## without being taken from its usual meaning (Enter still continues). The getters read what the lines say once
## shown, never a number half counted.
##
## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6, amending 15.6): a won bout's
## summary stamps its VICTORY headline (the sequence's first beat), rains confetti as a won daily does, and stamps its
## Purse and Clean bonus lines.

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
## Addition: THE RUN's row labels (a bout's summary renames them, UI_DESIGN 15.6); the sixth, the run's new feats
## (UI_DESIGN 21.5).
const RUN_ROWS: Array[String] = ["Floor reached", "Turns", "Enemies killed", "XP gained", "Level-ups", "New feats"]
## Addition: a bout's row labels.
const BOUT_ROWS: Array[String] = ["Enemies beaten", "Turns", "Kills", "Clean fight", "XP gained", "New feats"]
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
## Addition: a won daily's confetti: the burst, how many points along the top throw it, how many waves and how far
## apart.
const CONFETTI := &"confetti"
const CONFETTI_POINTS := 4
const CONFETTI_WAVES := 2
const CONFETTI_GAP := 0.35
## Addition: the height the confetti pops up from (the burst throws it upward, then it rains down over the cards).
const CONFETTI_Y := 96.0

## Addition: copies text to the clipboard ([method DisplayServer.clipboard_set]; tests swap it).
var clipboard: Callable = Callable(DisplayServer, &"clipboard_set")

var _result: RunResult = null
var _headline: MenuHeadline
var _subtitle: Label
var _run_card: Panel
var _run_title: Label
var _run_rows: Array[Label] = []
var _run_values: Array[Label] = []
# Addition (UI_DESIGN 21.5): the run's new feats by name, fitted into the New feats row by the layout.
var _feat_names: PackedStringArray = PackedStringArray()
var _saved_card: Panel
var _saved_title: Label
var _saved_lines: VBoxContainer
var _found_card: Panel
var _found_title: Label
var _found_icons: HBoxContainer
var _found_names: RichTextLabel
var _library_line: Label
var _recap_card: Panel
var _recap_title: Label
var _recap_lines: VBoxContainer
var _party_lines: VBoxContainer
var _continue: PixelButton
var _market: PixelButton
# Addition (UI_DESIGN 15.6): opens the Colosseum (A).
var _colosseum: PixelButton
# Addition (UI_DESIGN 17.6): opens the Abyss (B).
var _abyss: PixelButton
var _retry_daily: PixelButton
var _replay_seed: PixelButton
var _copy_seed: PixelButton
# Milestone 20 step 6: the sequence's beats ({nodes: Array, count: Dictionary, stamp: Label}), its tween, the final
# texts of the counting labels, the confetti's and the stamps' particles, and whether it plays.
var _beats: Array[Dictionary] = []
var _sequence: Tween = null
var _final_texts: Dictionary = {}
var _bursts: PixelBurst = null
var _playing: bool = false
var _beats_played: int = 0
# Milestone 21 step 5: a won bout's Purse and Clean bonus lines (they land as stamps).
var _bout_stamps: Array[Label] = []


func _init() -> void:
	super()
	_build()


func on_shown(data: Dictionary) -> void:
	var given: Variant = data.get("result")
	if given is RunResult:
		show_result(given as RunResult)
		# DECISIONS JU6: a new record on the summary plays its jingle (the Abyss's deepest floor, UI_DESIGN 17.6).
		if (given as RunResult).abyss_new_record:
			Audio.play(&"jingle_record")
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
## shown one by one, the counts, the stamps, a won daily's confetti). Returns how many beats it has.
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
	# Milestone 21 step 5 (UI_DESIGN 33.6): a won bout rains confetti too.
	if is_won_daily(_result) or is_won_bout(_result):
		_rain_confetti()
	return _beats.size()


## Addition: ends the sequence at once: every line shown, every number at its value, every stamp landed (silently).
## The confetti falls on. Safe to call when nothing plays.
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


## Addition: the particles of the confetti and the stamps (tests, captures).
func bursts() -> PixelBurst:
	return _bursts


## Addition (UI_DESIGN 32.6): whether [param run_result] is a won daily (a daily left with its finds saved), which
## rains confetti.
static func is_won_daily(run_result: RunResult) -> bool:
	return run_result != null and run_result.kind == Enums.DungeonKind.DAILY and run_result.end == Enums.RunEnd.LEFT_SAVED


## Addition (milestone 21 step 5; UI_DESIGN 33.6): whether [param run_result] is a won bout, whose summary stamps its
## VICTORY, its Purse and its Clean bonus and rains confetti.
static func is_won_bout(run_result: RunResult) -> bool:
	return run_result != null and run_result.kind == Enums.DungeonKind.BOUT and run_result.end == Enums.RunEnd.WON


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


# The beats in the order the summary reads: the subtitle, THE RUN's rows (with its card on the first), the SAVED
# lines, FOUND, the recap. A row whose value is a whole number ("214", "+1980") counts; a record and new feats stamp.
func _build_beats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_final_texts.clear()
	# Milestone 21 step 5 (UI_DESIGN 33.6): a won bout's VICTORY lands as a stamp, first.
	if is_won_bout(_result):
		out.append({"nodes": [_headline], "stamp": _headline})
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
		elif _stamps(i):
			beat["stamp"] = value
		out.append(beat)
	out.append({"nodes": [_saved_card, _saved_title]})
	for child: Node in _saved_lines.get_children():
		if child is Label or child.has_meta(MONEY_META):
			var line := {"nodes": [child]}
			# Milestone 21 step 5: a won bout's Purse and Clean bonus land as stamps.
			if child is Label and _bout_stamps.has(child as Label):
				line["stamp"] = child
			out.append(line)
	out.append({"nodes": [_found_card, _found_title, _library_line]})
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


# Whether THE RUN's row [param index] lands as a stamp: a new Abyss record (row 0) or the run's new feats (row 5).
func _stamps(index: int) -> bool:
	if _result == null:
		return false
	if index == 0:
		return _result.abyss_new_record and _result.kind == Enums.DungeonKind.ABYSS
	return index == 5 and not _feat_names.is_empty()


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


# A won daily's confetti: CONFETTI_WAVES waves, each popped up from CONFETTI_POINTS points across the screen at
# CONFETTI_Y (the burst's own upward throw), falling back as rain.
func _rain_confetti() -> void:
	var bursts_node := _ensure_bursts()
	var rain := create_tween()
	for wave in CONFETTI_WAVES:
		if wave > 0:
			rain.tween_interval(CONFETTI_GAP)
		rain.tween_callback(func() -> void:
			if not is_inside_tree():
				return
			for i in CONFETTI_POINTS:
				var x := roundf(size.x * (i + 0.5 + 0.25 * (wave % 2)) / CONFETTI_POINTS)
				bursts_node.emit(CONFETTI, Vector2(x, CONFETTI_Y)))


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
	if MenuScreen.is_letter(event, KEY_M) and _market.visible:
		open_market()
		return true
	if MenuScreen.is_letter(event, KEY_A) and _colosseum.visible:
		open_colosseum()
		return true
	if MenuScreen.is_letter(event, KEY_B) and _abyss.visible:
		open_abyss()
		return true
	return false


## Addition (UI_DESIGN 14.8): the Market, for the run's character; its back returns to the main menu.
func open_market() -> void:
	if main_menu != null and _market.visible:
		main_menu.open_market_after_summary()


## Addition (UI_DESIGN 15.6): the Colosseum, for the run's character; its back returns to the main menu.
func open_colosseum() -> void:
	if main_menu != null and _colosseum.visible:
		main_menu.open_colosseum_after_summary()


## Addition (UI_DESIGN 17.6): the Abyss, for the run's character; its back returns to the main menu.
func open_abyss() -> void:
	if main_menu != null and _abyss.visible:
		main_menu.open_abyss_after_summary()


## Proposed: Fills the screen from [param result].
func show_result(result: RunResult) -> void:
	# Milestone 20 step 6: a sequence still playing ends first (its final texts are the last result's).
	finish_sequence()
	_beats.clear()
	_final_texts.clear()
	_bout_stamps.clear()
	_result = result
	if result == null:
		return
	_fill_headline()
	_fill_run()
	_fill_saved()
	# UI_DESIGN 25.6: the run's encounters close the SAVED card, saved or not (a freed prisoner kept or lost).
	for entry: Dictionary in encounter_lines(result):
		_line(_saved_lines, str(entry["text"]), entry["variation"])
	_fill_found()
	_fill_recap()
	_fill_guild()
	if result.kind == Enums.DungeonKind.BOUT:
		_fill_bout()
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


## Addition (UI_DESIGN 21.5): the hero's full name when it wears a title ("Aria the Lucky"), else "".
func hero_name() -> String:
	if _result == null or _result.title_text.is_empty():
		return ""
	return Feats.join_name(_result.profile_name, _result.title_text)


## Addition (UI_DESIGN 21.5): THE RUN's New feats value as shown ("By a Thread, Storm", "+2 more" when cut, "none").
func feats_line() -> String:
	return _run_values[5].text if _run_values.size() > 5 else ""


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


## Addition: the button [param id] (&"continue", &"retry_daily", &"replay_seed", &"copy_seed").
func button(id: StringName) -> PixelButton:
	match id:
		&"continue":
			return _continue
		&"retry_daily":
			return _retry_daily
		&"replay_seed":
			return _replay_seed
		&"copy_seed":
			return _copy_seed
		&"colosseum":
			return _colosseum
		&"abyss":
			return _abyss
	return null


## Addition: Continue: back to the main menu (the MainMenu clears the result).
func continue_to_menu() -> void:
	continued.emit()


## Addition: Play this seed again: the random dungeon dialog with the run's seed (its revisit warning applies when the
## run was saved).
func replay_seed() -> void:
	if _result == null or main_menu == null:
		return
	var profile := SaveManager.get_profile(_result.profile_name)
	if profile == null:
		return
	var dialog := main_menu.open_random_dialog(profile)
	if dialog != null:
		dialog.set_seed(_result.run_seed)


## Addition: Try the daily again: the same daily, at once (S5: a normal profile after a daily death or abandon).
func retry_daily() -> void:
	if _result == null or main_menu == null or SaveManager.get_profile(_result.profile_name) == null:
		return
	main_menu.start_run(RunSelection.make(_result.profile_name, _config_id(), _result.run_seed,
			Enums.DungeonKind.DAILY, _result.from_network, _result.date_text))


## Addition: Copy seed: the run's seed to the clipboard, with a system toast.
func copy_seed() -> void:
	if _result == null:
		return
	if clipboard.is_valid():
		clipboard.call(str(_result.run_seed))
	Overlay.toast("Seed copied.", &"system")


## Addition: the mode line of [param run_result]: "Daily · Fri 23 Oct 2026 · Basic Ruins · online, XP ×10", "Random ·
## seed 1834502291 · Basic Ruins · XP ×1", plus "practice run" for a revisit. Addition (UI_DESIGN 23.5): a weekend
## daily reads "Weekend daily".
static func mode_line(run_result: RunResult) -> String:
	var parts := PackedStringArray()
	var times := "XP " + UiFormat.times(run_result.xp_multiplier)
	if run_result.kind == Enums.DungeonKind.DAILY:
		parts.append("Weekend daily" if run_result.weekend else "Daily")
		var date := MenuText.date_text_long(run_result.date_text)
		parts.append(date if not date.is_empty() else run_result.date_text)
		parts.append(run_result.dungeon_name)
		parts.append(("online, " if run_result.from_network else "offline, ") + times)
	elif run_result.kind == Enums.DungeonKind.ABYSS:
		parts.append("Abyss")
		parts.append("seed %d" % run_result.run_seed)
		parts.append(run_result.dungeon_name)
		parts.append(times)
	else:
		parts.append("Random")
		parts.append("seed %d" % run_result.run_seed)
		parts.append(run_result.dungeon_name)
		parts.append(times)
	if run_result.end == Enums.RunEnd.LEFT_UNSAVED:
		parts.append("practice run")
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
	for node: PixelButton in [_continue, _market, _colosseum, _abyss, _retry_daily, _replay_seed, _copy_seed]:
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
	var row: Array[Control] = [_continue, _market, _colosseum, _abyss, _retry_daily, _replay_seed, _copy_seed]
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
	_saved_title = _card_title(_saved_card, "Saved")
	_saved_lines = _lines_box(_saved_card)
	_found_card = _card()
	_found_title = _card_title(_found_card, "Found")
	_library_line = MenuScreen.make_label("", &"MicroLabel")
	_library_line.uppercase = true
	_library_line.clip_text = true
	_library_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_found_card.add_child(_library_line)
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
	_market = MenuScreen.make_button("Market", &"ActionButton", "M")
	_market.confirmed.connect(open_market)
	_colosseum = MenuScreen.make_button("Colosseum", &"ActionButton", "A")
	_colosseum.confirmed.connect(open_colosseum)
	_abyss = MenuScreen.make_button("Abyss", &"ActionButton", "B")
	_abyss.confirmed.connect(open_abyss)
	_retry_daily = MenuScreen.make_button("Try the daily again", &"ActionButton")
	_retry_daily.confirmed.connect(retry_daily)
	_replay_seed = MenuScreen.make_button("Play this seed again", &"ActionButton", "R")
	_replay_seed.confirmed.connect(replay_seed)
	_copy_seed = MenuScreen.make_button("Copy seed", &"ActionButton")
	_copy_seed.confirmed.connect(copy_seed)
	for node: PixelButton in [_continue, _market, _colosseum, _abyss, _retry_daily, _replay_seed, _copy_seed]:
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
		Enums.RunEnd.LEFT_UNSAVED:
			_headline.set_text("ESCAPED", &"BodyLabel")
		Enums.RunEnd.DIED:
			_headline.set_text("YOU DIED", &"DangerLabel")
		Enums.RunEnd.ABANDONED:
			_headline.set_text("RUN ABANDONED", &"MutedLabel")
		_:
			_headline.set_text("RUN OVER", &"BodyLabel")
	# UI_DESIGN 21.5: a hero wearing a title leads the subtitle ("Aria the Lucky · Daily · …").
	var hero := hero_name()
	if _result.end == Enums.RunEnd.DIED:
		var where := "on floor %d, turn %d." % [maxi(1, _result.floors_reached), _result.rounds]
		var cause := _result.cause_of_death
		if hero.is_empty():
			_subtitle.text = ("Killed by %s %s" % [cause, where]) if not cause.is_empty() else "You died %s" % where
		else:
			_subtitle.text = ("%s was killed by %s %s" % [hero, cause, where]) if not cause.is_empty() \
					else "%s died %s" % [hero, where]
	else:
		_subtitle.text = mode_line(_result) if hero.is_empty() else "%s · %s" % [hero, mode_line(_result)]


func _fill_run() -> void:
	_run_title.text = "The run"
	for i: int in _run_rows.size():
		_run_rows[i].text = RUN_ROWS[i]
	_run_values[0].text = "%d of %d" % [maxi(1, _result.floors_reached), maxi(1, _result.floor_count)]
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
	if _result.kind == Enums.DungeonKind.ABYSS:
		# UI_DESIGN 17.6: a descent's first row is its deepest floor against the record.
		_run_rows[0].text = "Deepest floor"
		_run_values[0].text = AbyssText.deepest_value(_result)
		_run_values[0].theme_type_variation = &"SuccessLabel" if _result.abyss_new_record else &"BodyLabel"
	else:
		_run_values[0].theme_type_variation = &"BodyLabel"
	# UI_DESIGN 21.5: the run's new feats by name (the layout fits them), or "none".
	_feat_names = PackedStringArray()
	var feat_rules: FeatRules = DB.config.feats if DB.config != null else null
	for feat_id: String in _result.feats:
		var def := feat_rules.feat(StringName(feat_id)) if feat_rules != null else null
		if def != null:
			_feat_names.append(def.display_name)
	_run_values[5].text = ", ".join(_feat_names) if not _feat_names.is_empty() else "none"
	_run_values[5].theme_type_variation = &"SuccessLabel" if not _feat_names.is_empty() else &"MutedLabel"


func _fill_saved() -> void:
	_clear(_saved_lines)
	var who := _result.profile_name
	var daily := _result.kind == Enums.DungeonKind.DAILY
	if _result.saved:
		_saved_title.text = "Saved"
		_line(_saved_lines, "Progress saved.", &"SuccessLabel")
		if _result.end_level > _result.start_level:
			_line(_saved_lines, "%s is now level %d (was %d)." % [who, _result.end_level, _result.start_level])
		else:
			_line(_saved_lines, "%s stays at level %d." % [who, _result.end_level])
		var found_count := _result.found_items.size()
		if found_count > 0:
			_line(_saved_lines, "Kept: %s, equipment, skills and stash changes." % UiFormat.count_noun(found_count,
					"new item"))
		else:
			_line(_saved_lines, "Kept: your bag, equipment, skills and stash changes.")
		if _result.leave_xp > 0:
			var detail := ""
			if not is_equal_approx(_result.xp_multiplier, 1.0):
				detail = " (%s %s)" % ["online daily" if daily and _result.from_network else "run",
						UiFormat.times(_result.xp_multiplier)]
			_line(_saved_lines, "Leave reward +%d XP%s." % [_result.leave_xp, detail], &"XpLabel")
		# A profile without a roster keeps this card (13.14): its contracts line goes here (13.17, GU14).
		var contracts := contracts_line()
		if not contracts.is_empty():
			_line(_saved_lines, contracts + (" gold" if _result.contract_gold > 0 else ""),
					&"SuccessLabel" if _result.contract_gold > 0 else &"MutedLabel")
		return
	_saved_title.text = "Nothing saved"
	match _result.end:
		Enums.RunEnd.LEFT_UNSAVED:
			_line(_saved_lines, "This dungeon was already completed: nothing from this run was kept.", &"WarningLabel")
		Enums.RunEnd.DIED:
			_line(_saved_lines, "Death discards the run.")
			_fate_line(who, daily)
		Enums.RunEnd.ABANDONED:
			_line(_saved_lines, "Abandoning discards the run.")
			_fate_line(who, daily)
		_:
			_line(_saved_lines, "Nothing from this run was kept.")


## The character's fate after a death or an abandon (S5): deleted for ironman, else unchanged (and the daily retryable).
## Addition (DECISIONS GY10; UI_DESIGN 27.4): a deleted ironman hero now rests in the graveyard.
func _fate_line(who: String, daily: bool) -> void:
	if _result.profile_deleted:
		_line(_saved_lines, "%s was an ironman character and has been deleted." % who, &"DangerLabel")
		_line(_saved_lines, GraveyardText.rests_line(who), &"MutedLabel")
	elif daily:
		_line(_saved_lines, "Your saved character is unchanged, and today's daily can be tried again.")
	else:
		_line(_saved_lines, "Your saved character is unchanged.")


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
	# UI_DESIGN 20.5: what the run added to the Library, in the card's title row (none in the guild and bout layouts).
	_library_line.text = LibraryText.summary_line(_result.codex_news)


## Addition (UI_DESIGN 20.5): the Found card's Library line as shown ("" when hidden or empty; tests).
func library_line_text() -> String:
	return _library_line.text if _library_line.visible else ""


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
	var abyss := _result.kind == Enums.DungeonKind.ABYSS
	_recap_card.visible = _result.end == Enums.RunEnd.DIED or abyss
	if not _recap_card.visible:
		return
	_recap_title.text = "The descent" if abyss else "Death recap"
	if abyss:
		_fill_descent()
		return
	if not _result.cause_of_death.is_empty():
		_line(_recap_lines, "Killing blow: %s." % _result.cause_of_death, &"DangerLabel")
	if not _result.recent_hits.is_empty():
		_line(_recap_lines, "Last hits, oldest first: " + UiFormat.join(PackedStringArray(_result.recent_hits)))
	if _recap_lines.get_child_count() == 0:
		_line(_recap_lines, "You died on floor %d." % maxi(1, _result.floors_reached), &"MutedLabel")


func _fill_buttons() -> void:
	var alive := not _result.profile_deleted and SaveManager.get_profile(_result.profile_name) != null
	var random := _result.kind == Enums.DungeonKind.RANDOM
	var daily := _result.kind == Enums.DungeonKind.DAILY
	var failed := _result.end == Enums.RunEnd.DIED or _result.end == Enums.RunEnd.ABANDONED
	_retry_daily.visible = daily and failed and alive and _still_today()
	_colosseum.visible = alive and DB.config != null and DB.config.colosseum != null
	_abyss.visible = alive and DB.config != null and DB.config.abyss != null
	_replay_seed.visible = random and alive
	_copy_seed.visible = random
	_market.visible = alive and DB.config != null and DB.config.market != null
	var chain: Array[Control] = []
	for node: PixelButton in [_continue, _market, _colosseum, _abyss, _retry_daily, _replay_seed, _copy_seed]:
		if node.visible:
			chain.append(node)
	MenuScreen.chain_focus(chain, true)


func _still_today() -> bool:
	var today := main_menu.clock.current_date() if main_menu != null and main_menu.clock != null \
			else Time.get_datetime_dict_from_system(true)
	return DailySeed.format_dict(today) == _result.date_text


func _config_id() -> StringName:
	if App.selection != null and App.selection.profile_name == _result.profile_name:
		return App.selection.config_id
	var game := DB.config
	return game.default_run.id if game != null and game.default_run != null else &""


func _layout_cards(run_width: int, saved_width: int, block: int) -> void:
	MenuScreen.place(_run_title, Vector2(8, 6), _run_title.get_combined_minimum_size())
	for i in _run_rows.size():
		var y := 21 + ROW_STEP * i
		MenuScreen.place(_run_rows[i], Vector2(8, y), Vector2(150, 15))
		MenuScreen.place(_run_values[i], Vector2(160, y), Vector2(run_width - 168, 15))
	_fit_feats(run_width - 168)
	MenuScreen.place(_saved_title, Vector2(8, 6), _saved_title.get_combined_minimum_size())
	for child: Node in _saved_lines.get_children():
		(child as Control).custom_minimum_size = Vector2(saved_width - 16, 0)
	MenuScreen.place(_saved_lines, Vector2(8, 21), Vector2(saved_width - 16, 90))
	MenuScreen.place(_found_title, Vector2(8, 6), _found_title.get_combined_minimum_size())
	var title_w := _found_title.get_combined_minimum_size().x
	var library_w := minf(_library_line.get_combined_minimum_size().x, block - title_w - 32)
	MenuScreen.place(_library_line, Vector2(block - 8 - library_w, 6), Vector2(library_w, 11))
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


# UI_DESIGN 21.5: the New feats value cut to [param width]: names dropped from the end, "+N more" added, until it fits.
func _fit_feats(width: float) -> void:
	if _feat_names.is_empty() or _run_values.size() < 6:
		return
	var label := _run_values[5]
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var shown := _feat_names.size()
	var text := ", ".join(_feat_names)
	while shown > 1 and font != null \
			and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		shown -= 1
		text = "%s +%d more" % [", ".join(_feat_names.slice(0, shown)), _feat_names.size() - shown]
	label.text = text


## Addition (UI_DESIGN 13.14): true when the run had a payroll or a party (a profile with a roster): the Saved card
## then reads "Payroll and treasury" and the Found card "Party".
func is_guild_layout() -> bool:
	return _result != null and (_result.kind == Enums.DungeonKind.BOUT or not _result.payroll.is_empty()
			or not _result.members.is_empty() or not _result.pet.is_empty())


## Addition (UI_DESIGN 13.17; DECISIONS GU14): the Payroll card's contract line of a daily's saved leave: "Contracts
## (2 of 3 met): +55", "Contracts: none met" or "Contracts: paid earlier today"; "" for any other run (the met ones
## are listed in the Party card).
func contracts_line() -> String:
	if _result == null or not _result.saved or _result.kind != Enums.DungeonKind.DAILY:
		return ""
	if _result.contracts_paid_earlier:
		return "Contracts: paid earlier today"
	if _result.contracts.is_empty():
		return ""
	var met := 0
	for contract: Dictionary in _result.contracts:
		met += int(bool(contract.get("met", false)))
	if met == 0:
		return "Contracts: none met"
	return "Contracts (%d of %d met): %s" % [met, _result.contracts.size(), UiFormat.signed(_result.contract_gold)]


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
	if _result.kind == Enums.DungeonKind.BOUT:
		return
	var guild_layout := is_guild_layout()
	_party_lines.visible = guild_layout
	_found_icons.visible = not guild_layout
	_found_names.visible = not guild_layout
	_library_line.visible = not guild_layout
	_clear(_party_lines)
	if not guild_layout:
		return
	var saved := _result.saved
	_clear(_saved_lines)
	_saved_title.text = "Payroll and treasury"
	_line(_saved_lines, "Progress saved." if saved else "Nothing saved: the run keeps nothing.",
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
	var contracts := contracts_line()
	if not contracts.is_empty():
		_line(_saved_lines, contracts, &"SuccessLabel" if _result.contract_gold > 0 else &"MutedLabel")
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
	for contract: Dictionary in _result.contracts:
		if bool(contract.get("met", false)):
			var met_line := "Contract met: %s (+%d)" % [str(contract.get("name", "")), int(contract.get("reward", 0))]
			_line(_party_lines, met_line, &"SuccessLabel")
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
	# DECISIONS HL18, UI_DESIGN 18.4: who the training yard trained at this run's payday, at most three lines.
	var trained: Array = _result.payroll.get("trained", [])
	for i: int in mini(trained.size(), 3):
		var entry: Dictionary = trained[i]
		var levelled := int(entry.get("level_after", 0)) > int(entry.get("level_before", 0))
		_line(_party_lines, GuildText.trained_line(entry), &"SuccessLabel" if levelled else &"BodyLabel")
	if trained.size() > 3:
		_line(_party_lines, "and %d more trained in the yard." % (trained.size() - 3), &"MutedLabel")


# A bout's summary (UI_DESIGN 15.6; DECISIONS CO8, CO9): VICTORY, BEATEN, YIELDED or YOU DIED; THE BOUT (the enemies
# beaten, the turns, the kills, the clean check, no XP); Purse and treasury (before, paid at the start, the purse and
# the clean bonus, now, the bout's net, what the sand lost); Fighters (each fighter's line, the next payroll against
# the treasury, the bouts left today).
func _fill_bout() -> void:
	var won := _result.end == Enums.RunEnd.WON
	match _result.end:
		Enums.RunEnd.WON:
			_headline.set_text("VICTORY", &"SuccessLabel")
		Enums.RunEnd.YIELDED:
			_headline.set_text("YIELDED", &"WarningLabel")
		Enums.RunEnd.DIED:
			if _result.profile_deleted:
				_headline.set_text("YOU DIED", &"DangerLabel")
			else:
				_headline.set_text("BEATEN", &"DangerLabel")
	var parts := PackedStringArray(["%s bout" % Enums.tier_name(_result.bout_tier), _result.bout_arena,
		MarketText.long_date(_result.bout_date)])
	if not hero_name().is_empty():
		parts.insert(0, hero_name())
	_subtitle.text = UiFormat.join(parts)
	_run_title.text = "The bout"
	for i: int in _run_rows.size():
		_run_rows[i].text = BOUT_ROWS[i]
	var total := _result.bout_enemies.size()
	_run_values[0].text = "%d of %d" % [mini(_result.kills, total), total]
	_run_values[1].text = str(_result.rounds)
	_run_values[2].text = str(_result.kills)
	_run_values[3].text = "Yes" if _result.clean else ("No · %s" % _result.clean_note)
	_run_values[3].theme_type_variation = &"SuccessLabel" if _result.clean else &"WarningLabel"
	_run_values[4].text = "none: gold only"
	_run_values[4].theme_type_variation = &"MutedLabel"
	_clear(_saved_lines)
	_saved_title.text = "Purse and treasury"
	var paid := _result.bout_fee + _result.bout_pay
	if not won:
		_line(_saved_lines, "Nothing of the bout is kept." if not _result.profile_deleted else
				"%s was an ironman character and has been deleted." % _result.profile_name,
				&"WarningLabel" if not _result.profile_deleted else &"DangerLabel")
		if _result.profile_deleted:
			_line(_saved_lines, GraveyardText.rests_line(_result.profile_name), &"MutedLabel")
	_money_line(_saved_lines, [{"text": "Treasury before: "},
			{"text": str(_result.treasury_before + paid), "variation": &"GoldLabel", "coin": true}])
	_money_line(_saved_lines, [{"text": "Paid at the start (fee %d, pay %d): " % [_result.bout_fee, _result.bout_pay]},
			{"text": UiFormat.signed(-paid), "variation": &"DangerLabel", "coin": true}], &"DangerLabel")
	if won:
		_line(_saved_lines, "Purse: %s" % UiFormat.signed(_result.prize - _result.clean_bonus), &"SuccessLabel")
		_bout_stamps.append(_last_line(_saved_lines))
		if _result.clean_bonus > 0:
			_line(_saved_lines, "Clean bonus: %s" % UiFormat.signed(_result.clean_bonus), &"SuccessLabel")
			_bout_stamps.append(_last_line(_saved_lines))
	if not _result.profile_deleted:
		var net := _result.prize - paid
		var bout_tone := &"SuccessLabel" if net >= 0 else &"DangerLabel"
		_money_line(_saved_lines, [{"text": "Treasury now: "},
				{"text": str(_result.treasury_after), "variation": &"GoldLabel", "coin": true},
				{"text": " · this bout "}, {"text": UiFormat.signed(net), "variation": bout_tone}], bout_tone)
	if not _result.sand_lost.is_empty():
		_line(_saved_lines, "Left on the sand: %s" % UiFormat.join(PackedStringArray(_result.sand_lost)),
				&"WarningLabel")
	_found_title.text = "Fighters"
	_party_lines.visible = true
	_found_icons.visible = false
	_found_names.visible = false
	_library_line.visible = false
	_clear(_party_lines)
	_line(_party_lines, "%s · %s" % [_result.profile_name, UiFormat.count_noun(_result.kills, "kill")
			+ " by the party"])
	var pays := {}
	for line: Dictionary in _result_pay_lines():
		pays[str(line.get("uid", ""))] = int(line.get("amount", 0))
	for member: Dictionary in _result.members:
		_line(_party_lines, _fighter_line(member, int(pays.get(str(member.get("uid", "")), 0))),
				&"DangerLabel" if bool(member.get("died", false)) else
				(&"WarningLabel" if bool(member.get("fell", false)) else &"BodyLabel"))
	if _result.profile_deleted:
		return
	var profile := SaveManager.get_profile(_result.profile_name)
	var payroll := SaveManager.market_payroll(_result.profile_name) if profile != null else -1
	if payroll >= 0:
		if _result.treasury_after >= payroll:
			_line(_party_lines, "The arena paid for the next run: payroll %d, treasury %d." % [payroll,
					_result.treasury_after], &"SuccessLabel" if won else &"BodyLabel")
		else:
			_line(_party_lines, "Short by %d for the next run." % (payroll - _result.treasury_after), &"WarningLabel")
	if profile != null and DB.config != null and DB.config.colosseum != null:
		var left := DB.config.colosseum.tiers.size() - ColosseumState.won_count(profile, _result.bout_date)
		_line(_party_lines, "All three bouts won today." if left <= 0 else
				"%s left today." % UiFormat.count_noun(left, "bout"), &"MutedLabel")


# The fighters' bout pay of the shown bout (App.selection.bout_paid when it is this result's bout; empty otherwise).
func _result_pay_lines() -> Array:
	if App.selection != null and App.selection.bout != null and App.selection.profile_name == _result.profile_name:
		return App.selection.bout_paid.get("lines", []) as Array
	return []


# One fighter's row in a bout's summary: "Brannoc · 1 kill · pay 20 · wage 40, unchanged" or its fall or death.
static func _fighter_line(member: Dictionary, pay: int) -> String:
	var parts := PackedStringArray([str(member.get("name", "")),
		UiFormat.count_noun(int(member.get("kills", 0)), "kill")])
	if pay > 0:
		parts.append("pay %d" % pay)
	parts.append("wage %d, unchanged" % int(member.get("wage_after", member.get("wage_before", 0))))
	if bool(member.get("died", false)):
		parts.append("DIED: LEFT THE GUILD")
	elif bool(member.get("fell", false)):
		parts.append("FELL: WOUNDED")
	return UiFormat.join(parts)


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


# The descent card (UI_DESIGN 17.6) in the recap's place: the killing blow after a death, then the record, the
# landings, the bounties, the paydays and the short line, at most RECAP_LINES lines.
func _fill_descent() -> void:
	if _result.end == Enums.RunEnd.DIED and not _result.cause_of_death.is_empty():
		_line(_recap_lines, "Killing blow: %s." % _result.cause_of_death, &"DangerLabel")
	for entry: Dictionary in AbyssText.summary_lines(_result):
		if _recap_lines.get_child_count() >= RECAP_LINES:
			break
		_line(_recap_lines, str(entry["text"]), entry["variation"])
	if _recap_lines.get_child_count() == 0:
		_line(_recap_lines, "Deepest floor %d." % _result.abyss_deepest, &"MutedLabel")


## Addition (UI_DESIGN 25.6; DECISIONS EN20): the SAVED card's encounter lines of [param result], in the order done,
## each [code]{text, variation}[/code] by its tone (success, muted, text); at most 4, then "+2 more". Empty without
## encounters. Addition (UI_DESIGN 26.5; DECISIONS CH19): the champion doors opened follow, under the same cap.
static func encounter_lines(result: RunResult) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if result == null:
		return out
	var variations := {&"success": &"SuccessLabel", &"muted": &"MutedLabel"}
	# UI_DESIGN 26.5: the doors opened follow the encounters, under the same cap.
	var entries: Array[Dictionary] = []
	entries.append_array(result.encounters)
	entries.append_array(result.champions)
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
