class_name LedgerTab
extends Control
## The Guild screen's Ledger tab (UI_DESIGN 13.17; DECISIONS GU18; ARCHITECTURE §20.11): what the guild earned and what
## it paid, run by run, from the profile's ledger. Three panels: the chart (LedgerChart: the last ten runs and the next
## run's payroll, with a caption), the chosen run's breakdown with the roster's cost per run, and four figures (the last
## party's next payroll, the average income, how long the treasury lasts, what the members were paid) with the levers.
## GuildScreen builds it, refreshes it with the selected profile and places it in its content area; it reads the save
## and changes nothing.

## The runs the chart shows.
const CHART_RUNS := 10
## The runs the average income counts.
const AVERAGE_RUNS := 5
## The Run panel's width and the gap between panels.
const RUN_WIDTH := 288
const GAP := 8

var _chart_panel: Panel
var _chart_title: Label
var _chart: LedgerChart
var _empty: Label
var _caption: Label
var _caption_note: Label
var _run_panel: Panel
var _run_lines: VBoxContainer
var _figures_panel: Panel
var _figures: HBoxContainer
var _levers: Label
var _profile: PlayerProfile
var _guild: GuildConfig
var _shown: Array[Dictionary] = []
var _area: Vector2 = Vector2.ZERO
var _compact: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart_panel = _panel()
	_chart_title = MenuScreen.make_label("INCOME AND PAYROLL · LAST 10 RUNS", &"SectionHeader")
	_chart_panel.add_child(_chart_title)
	_chart = LedgerChart.new()
	_chart.run_chosen.connect(_on_run_chosen)
	_chart_panel.add_child(_chart)
	_empty = MenuScreen.make_label("No runs yet. Each run adds two bars: what it brought in and what it paid.",
			&"MutedLabel")
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chart_panel.add_child(_empty)
	_caption = MenuScreen.make_label("", &"MutedLabel")
	_caption.clip_text = true
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chart_panel.add_child(_caption)
	_caption_note = MenuScreen.make_label("Contracts and Market sales count as income · fees count in the net",
			&"MicroLabel")
	_chart_panel.add_child(_caption_note)
	_run_panel = _panel()
	_run_lines = VBoxContainer.new()
	_run_lines.add_theme_constant_override(&"separation", 1)
	_run_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_panel.add_child(_run_lines)
	_figures_panel = _panel()
	_figures = HBoxContainer.new()
	_figures.add_theme_constant_override(&"separation", GAP)
	_figures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_figures_panel.add_child(_figures)
	_levers = MenuScreen.make_label("Levers: bring fewer · hold a level · release someone · take contracts · sell at "
			+ "the Market", &"MicroLabel")
	_figures_panel.add_child(_levers)


## Shows [param profile]'s ledger (the last ten runs, the newest chosen) and the roster's costs under [param guild].
func refresh(profile: PlayerProfile, guild: GuildConfig) -> void:
	_profile = profile
	_guild = guild
	_shown = Ledger.recent(profile, CHART_RUNS)
	_chart.show_entries(_shown, _next_payroll() if profile != null and not profile.party_last.is_empty() else -1)
	_empty.visible = _shown.is_empty()
	_caption.text = caption_text()
	_fill_run()
	_fill_figures()


## Places the three panels in an area of [param area] (the Guild's content block), the compact rects on a small canvas.
func place_panels(area: Vector2, compact: bool) -> void:
	_area = area
	_compact = compact
	var chart_height := 250.0 if compact else 300.0
	var chart_width := area.x - RUN_WIDTH - 16
	MenuScreen.place(_chart_panel, Vector2.ZERO, Vector2(chart_width, chart_height))
	MenuScreen.place(_chart_title, Vector2(10, 6), Vector2(chart_width - 20, 13))
	MenuScreen.place(_chart, Vector2(10, 8), Vector2(chart_width - 20, chart_height - 8 - 40))
	MenuScreen.place(_empty, Vector2(20, 40), Vector2(chart_width - 40, chart_height - 90))
	MenuScreen.place(_caption, Vector2(10, chart_height - 34), Vector2(chart_width - 20, 15))
	MenuScreen.place(_caption_note, Vector2(10, chart_height - 18), Vector2(chart_width - 20, 11))
	MenuScreen.place(_run_panel, Vector2(area.x - RUN_WIDTH, 0), Vector2(RUN_WIDTH, chart_height))
	MenuScreen.place(_run_lines, Vector2(10, 6), Vector2(RUN_WIDTH - 20, chart_height - 12))
	for line: Node in _run_lines.get_children():
		(line as Control).custom_minimum_size.x = RUN_WIDTH - 20
	var figures_top := chart_height + GAP
	var figures_height := maxf(48.0, area.y - figures_top)
	MenuScreen.place(_figures_panel, Vector2(0, figures_top), Vector2(area.x, figures_height))
	MenuScreen.place(_figures, Vector2(10, 6), Vector2(area.x - 20, 43))
	for tile: Node in _figures.get_children():
		(tile as Control).custom_minimum_size = Vector2(floorf((area.x - 20 - 3 * GAP) / 4.0), 43)
	_levers.visible = not compact
	MenuScreen.place(_levers, Vector2(10, 6 + 43 + 4), Vector2(area.x - 20, 11))


## The chart (the tab's default focus: Left/Right choose a run).
func chart() -> LedgerChart:
	return _chart


## The chosen run's index among the shown entries (-1 without one).
func selected_index() -> int:
	return _chart.selected


## Chooses the shown entry [param index] (the Run panel follows).
func choose(index: int) -> void:
	_chart.choose(index)


## The chart's caption: "Payroll went from 72 to 113 over the last 10 runs. Income averaged 100." ("" without runs).
func caption_text() -> String:
	if _shown.is_empty():
		return ""
	var total := 0
	for e: Dictionary in _shown:
		total += Ledger.income(e)
	@warning_ignore("integer_division")
	var average := (2 * total + _shown.size()) / (2 * _shown.size())
	if _shown.size() == 1:
		return "One run so far: it paid %d and brought in %d." % [Ledger.payroll(_shown[0]), Ledger.income(_shown[0])]
	return "Payroll went from %d to %d over the last %d runs. Income averaged %d." % [Ledger.payroll(_shown[0]),
			Ledger.payroll(_shown[-1]), _shown.size(), average]


## The Run panel's lines as "label: value" (tests).
func run_texts() -> PackedStringArray:
	return _texts(_run_lines)


## The figure tiles' texts, each "CAPTION: value line" (tests).
func figure_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for tile: Node in _figures.get_children():
		var box := tile.get_child(0)
		var caption := (box.get_child(0) as Label).text
		var parts := PackedStringArray()
		for part: Node in box.get_child(1).get_children():
			parts.append((part as Label).text)
		out.append("%s: %s" % [caption, "".join(parts)])
	return out


# --- Filling -------------------------------------------------------------------------------------------------------


func _fill_run() -> void:
	_clear(_run_lines)
	var index := _chart.selected
	if index >= 0 and index < _shown.size():
		var e := _shown[index]
		var newest := index == _shown.size() - 1
		var kind := "DAILY" if str(e.get("kind", "")) == "daily" else "RANDOM"
		if str(e.get("kind", "")) == "abyss":
			# DECISIONS AB22: a descent's entry names its deepest floor.
			kind = "ABYSS · FLOOR %d" % int(e.get("deepest", 0))
		var head := "LAST RUN" if newest else "RUN %d" % int(e.get("run", 0))
		_line(UiFormat.join(PackedStringArray([head, _date_text(e), kind])), "", &"SectionHeader", &"MicroLabel")
		var lost := str(e.get("end", "")) != "left_saved"
		if lost:
			_line("Gold found · lost with the run", "0", &"MutedLabel", &"GoldLabel")
		else:
			_line("Gold found", str(int(e.get("found", 0))), &"BodyLabel", &"GoldLabel")
		if int(e.get("contracts", 0)) > 0 or str(e.get("kind", "")) == "daily":
			_line("Contracts", str(int(e.get("contracts", 0))), &"BodyLabel", &"GoldLabel")
		if int(e.get("sales", 0)) > 0:
			_line("Market sales", str(int(e.get("sales", 0))), &"BodyLabel", &"GoldLabel")
		if int(e.get("bounties", 0)) > 0:
			_line("Abyss bounties", str(int(e.get("bounties", 0))), &"BodyLabel", &"GoldLabel")
		if int(e.get("rewards", 0)) > 0:
			# DECISIONS BC19: the Library's claimed gold since the last entry.
			_line("Library rewards", str(int(e.get("rewards", 0))), &"BodyLabel", &"GoldLabel")
		var arena := colosseum_line(e)
		if not arena.is_empty():
			_line(str(arena["label"]), str(arena["value"]), &"BodyLabel",
					&"SuccessLabel" if not str(arena["value"]).begins_with("-") else &"DangerLabel")
		_line("Income", str(Ledger.income(e)), &"SuccessLabel", &"SuccessLabel")
		_line("Wages · %d in the party" % int(e.get("party", 0)), str(int(e.get("wages", 0))), &"BodyLabel",
				&"GoldLabel")
		_line("Bench pay · %d at home" % int(e.get("home", 0)), str(int(e.get("bench", 0))), &"BodyLabel", &"GoldLabel")
		_line("Payroll", str(Ledger.payroll(e)), &"DangerLabel", &"DangerLabel")
		if Ledger.fees(e) > 0:
			var fee_label := "Fees and debts"
			if int(e.get("arena", 0)) > 0:
				fee_label = "Fees, purchases and the arena" if int(e.get("purchases", 0)) > 0 else "Fees and the arena"
			elif int(e.get("purchases", 0)) > 0:
				fee_label = "Fees, debts and purchases"
			_line(fee_label,
					str(Ledger.fees(e)), &"BodyLabel", &"WarningLabel")
		var net := Ledger.net(e)
		_line("Net", UiFormat.signed(net), &"BodyLabel", &"SuccessLabel" if net >= 0 else &"DangerLabel")
	else:
		_line("LAST RUN", "", &"SectionHeader", &"MicroLabel")
		_line("No run recorded yet.", "", &"MutedLabel", &"MutedLabel")
	_line("COST PER RUN NOW", "WAGE · BENCH", &"SectionHeader", &"MicroLabel")
	if _profile == null:
		return
	for member: CompanionRecord in _profile.companions:
		var label := "%s · %s" % [member.name, GuildText.archetype_name(member, _guild) + " %d" % member.level]
		if not member.is_learning():
			label += " · holding"
		_line(label, "%d · %d" % [Payroll.wage_of(member, _guild), Payroll.bench_of(member, _guild)], &"BodyLabel",
				&"GoldLabel")


func _fill_figures() -> void:
	_clear(_figures)
	var newest: Dictionary = _shown[-1] if not _shown.is_empty() else {}
	var next := _next_payroll()
	var change := ""
	if not newest.is_empty():
		var delta := next - Ledger.payroll(newest)
		change = " (%s)" % UiFormat.signed(delta) if delta != 0 else ""
	_tile("Last party, next run", [[str(next), &"HeadingLabel"], [" a run", &"BodyLabel"], [change, &"WarningLabel"]])
	_tile("Income, last %d runs" % AVERAGE_RUNS, [[str(Ledger.average_income(_profile, AVERAGE_RUNS)),
			&"HeadingLabel"], [" a run on average", &"BodyLabel"]])
	if newest.is_empty():
		_tile("No runs yet", [["the ledger starts with your next run", &"MutedLabel"]])
	else:
		var net := Ledger.net(newest)
		var treasury := _profile.gold if _profile != null else 0
		if net >= 0:
			_tile("At %s a run" % UiFormat.signed(net), [["the treasury grows", &"BodyLabel"]])
		else:
			_tile("At %s a run" % UiFormat.signed(net), [["the treasury lasts ", &"BodyLabel"],
					[str(Ledger.runs_left(treasury, net)), &"DangerLabel"], [" runs", &"BodyLabel"]])
	var paid := Ledger.paid_to_members(_profile)
	var best := str(paid["name"])
	_tile("Paid to members, all time", [[str(int(paid["total"])), &"HeadingLabel"],
			[(" · %s %d" % [best, int(paid["best"])]) if int(paid["best"]) > 0 else "", &"BodyLabel"]])


# The last party's payroll next run (the members that can still come), as the Roster tab's payroll panel counts it.
func _next_payroll() -> int:
	if _profile == null or _guild == null:
		return 0
	var party := PackedStringArray()
	for uid: String in _profile.party_last:
		var member := _profile.companion(uid)
		if member != null and not member.is_wounded() and not Payroll.leaves_at_payday(member, _guild):
			party.append(uid)
	return Payroll.quote(_profile, party, _guild).total


# --- Building blocks -----------------------------------------------------------------------------------------------


func _panel() -> Panel:
	var panel := Panel.new()
	panel.theme_type_variation = &"CardPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel


# A label ↔ value row of the Run panel.
## Addition (DECISIONS CO12, UI_DESIGN 15.5): the run breakdown's Colosseum line of ledger entry [param e]:
## [code]{"label": "Colosseum · 2 bouts won", "value": "+41"}[/code] (the purses less the fees and the bout pay); {}
## when the entry has no Colosseum line.
static func colosseum_line(e: Dictionary) -> Dictionary:
	var purses := int(e.get("purses", 0))
	var arena := int(e.get("arena", 0))
	var bouts := int(e.get("bouts", 0))
	if purses <= 0 and arena <= 0 and bouts <= 0:
		return {}
	return {"label": "Colosseum · %s won" % UiFormat.count_noun(bouts, "bout"), "value": UiFormat.signed(purses - arena)}


func _line(label: String, value: String, label_variation: StringName, value_variation: StringName) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := MenuScreen.make_label(label, label_variation)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.clip_text = true
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(left)
	if not value.is_empty():
		row.add_child(MenuScreen.make_label(value, value_variation))
	_run_lines.add_child(row)


# A figure tile: [param caption] in MicroLabel over a value line of [text, variation] parts.
func _tile(caption: String, parts: Array) -> void:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"InsetPanel"
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.clip_contents = true
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(MenuScreen.make_label(caption, &"MicroLabel"))
	var value := HBoxContainer.new()
	value.add_theme_constant_override(&"separation", 0)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: Array in parts:
		var label := MenuScreen.make_label(str(part[0]), part[1])
		label.size_flags_vertical = Control.SIZE_SHRINK_END
		value.add_child(label)
	box.add_child(value)
	tile.add_child(box)
	_figures.add_child(tile)


# "THU 29 OCT 2026" for an entry's date ("" without one).
static func _date_text(e: Dictionary) -> String:
	var date := str(e.get("date", ""))
	if date.get_slice_count("-") != 3:
		return ""
	var parts := {"year": int(date.get_slice("-", 0)), "month": int(date.get_slice("-", 1)),
		"day": int(date.get_slice("-", 2))}
	return MenuText.date_long(parts).to_upper()


static func _texts(box: Container) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in box.get_children():
		var parts := PackedStringArray()
		for part: Node in child.get_children():
			if part is Label:
				parts.append((part as Label).text)
		out.append(": ".join(parts))
	return out


static func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _on_run_chosen(_index: int) -> void:
	_fill_run()
	if _area != Vector2.ZERO:
		place_panels(_area, _compact)
