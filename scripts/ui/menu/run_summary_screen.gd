class_name RunSummaryScreen
extends MenuScreen
## The Run Summary (GDD §2 S12, §3 "Run Summary", §15.9 screen 21, §16.2 S22, §16.12; phase C5, replacing DD's run
## summary): §3's blocks in order from the RunResult a hunt filled (WorldSession): the headline (the ending's lines; a
## win's turns to spare as the big number), THE HUNT (boss and character, the mode, RANDOM and HUNTER'S GAMBLE chips),
## THE CLOCK (turns spent of the maximum, the stage reached, the time played, the miniature corruption bar with its key
## moments), THE HERO (level, XP earned, abilities learned and the locked ones dimmed, gold earned and spent, the final
## attributes, Auto-assign), COMBAT (kills by rank, champions, damage dealt and taken, potions and food, Second Wind),
## THE WORLD (regions, the share explored, chests, fountains, quests, Lair Intel and the turn the lair was found, a
## thumbnail of the explored island with the lair and the final position), THE BOSS (structures, the boss's own line,
## the fight), FOUND (up to 12 item icons, rarest first, with tooltips), the DEATH RECAP (the killing blow and the last
## hits; DIED only) and the SEED (with Copy and the mode); then Hunt Again, New Hunt and Main Menu. A bare arena run's
## result (no hunt) shows its headline, seed and buttons only. The MainMenu shows it first whenever App.last_result
## holds a result. Scene: scenes/menu/run_summary_screen.tscn.
##
## The sequence (§16.12 S22): the blocks slide in 0.12 s apart, rising 16 px as they fade in (never scaling, review
## change 3), their numbers counting up; the result stamp (VICTORY, DIED, CORRUPTED, ABANDONED) slams down last (scale
## 2.0 → 1 on DH's 300 / 10) with a 4-px panel shake; a won hunt rains 60 confetti in the boss's colour and gold. The
## buttons work from the first frame and any key or click ends the sequence at once (every block shown, every number at
## its value) without being taken from its meaning. Keys: Enter = Hunt Again, Esc = Main Menu, N = New Hunt; hovering
## a found item shows its tooltip.

## Hunt Again was chosen (same boss, character, mode and Auto-assign; new seed).
signal hunt_again(result: RunResult)
## New Hunt was chosen (Boss Selection with the last choices).
signal new_hunt(result: RunResult)
## Main Menu was chosen.
signal main_menu_chosen

## Found icons shown (GDD §3: up to 12).
const MAX_ICONS := 12
## S22: the blocks' gap (s) and the first block's delay.
const BLOCK_GAP := 0.12
const FIRST_BLOCK := 0.12
## S22: the stamp starts at this scale and its panel shakes this far (px).
const STAMP_FROM := 2.0
const STAMP_SHAKE := 4.0
## A count-up's length (s).
const COUNT_SECONDS := 0.6
## The format of a plain whole count, shown with thousands separators ("9,486").
const PLAIN_COUNT := "%d"
## The side margin and the blocks' gap.
const SIDE := 16
const GAP := 8
## The world thumbnail's side (canvas px).
const THUMB := 72
## The stamp's words by ending.
const STAMP_WORDS := {
	Enums.RunEnd.BOSS_SLAIN: "VICTORY", Enums.RunEnd.DIED: "DIED", Enums.RunEnd.CORRUPTED: "CORRUPTED",
	Enums.RunEnd.ABANDONED: "ABANDONED",
}
## The kills' ranks in their order.
const RANK_WORDS: Array[String] = ["Minion", "Standard", "Strong"]

## Addition: copies text to the clipboard ([method DisplayServer.clipboard_set]; tests swap it).
var clipboard: Callable = Callable(DisplayServer, &"clipboard_set")

var _result: RunResult = null
var _stamp_panel: PanelContainer
var _stamp: MenuHeadline
var _headline: MenuHeadline
var _subline: Label
var _closing: Label
var _spare: MenuHeadline
var _spare_word: Label
var _scroll: PixelScroll
var _rows: VBoxContainer
var _blocks: Array[Control] = []
var _counts: Array[Dictionary] = []
var _found_slots: Array[Control] = []
var _seed_label: Label
var _copy: PixelButton
var _main: PixelButton
var _new: PixelButton
var _again: PixelButton
var _confetti: ConfettiBurst
var _sequence: Tween = null
var _playing: bool = false


func _init() -> void:
	super()
	_build()


func on_shown(data: Dictionary) -> void:
	var given: Variant = data.get("result")
	if given is RunResult:
		show_result(given as RunResult)
	super(data)


func on_hidden() -> void:
	finish_sequence()
	_confetti.clear()
	for slot: Control in _found_slots:
		Overlay.hide_tooltip(slot)
	super()


func default_focus() -> Control:
	return _again if _again.visible else _main


func handle_cancel() -> bool:
	finish_sequence()
	choose_main_menu()
	return true


func handle_key(event: InputEventKey) -> bool:
	if is_letter(event, KEY_N):
		choose_new_hunt()
		return true
	return false


## S22 runs as the screen arrives (MainMenu.show_screen).
func play_opening() -> UiOpening:
	play_sequence()
	return null


# Any key or click ends the sequence at once, without being taken from its meaning (Enter still hunts again).
func _input(event: InputEvent) -> void:
	if not _playing or not is_visible_in_tree():
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		finish_sequence()


# --- Public API ------------------------------------------------------------------------------------------------------


## Shows [param result]: rebuilds every block for it (the sequence plays as the screen arrives).
func show_result(result: RunResult) -> void:
	finish_sequence()
	_result = result
	for block: Control in _blocks:
		block.get_parent().remove_child(block)
		block.queue_free()
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_blocks.clear()
	_counts.clear()
	_found_slots.clear()
	_fill_header()
	if result != null and result.hunt:
		_build_blocks()
		_bind_counts()
	_seed_label.text = "SEED  %s" % _seed_text()
	_again.visible = result != null and result.hunt
	_new.visible = result != null and result.hunt
	layout()


## The result shown (null when none).
func shown_result() -> RunResult:
	return _result


## The headline as shown ("MORVATH FALLS", "YOU DIED", "THE WORLD IS CORRUPTED", "HUNT ABANDONED").
func headline_text() -> String:
	return _headline.shown_text()


## The subline as shown (the victory line, the cause of death, the loss line; "" for none).
func subline_text() -> String:
	return _subline.text


## The stamp's word ("VICTORY", "DIED", "CORRUPTED", "ABANDONED").
func stamp_text() -> String:
	return _stamp.shown_text()


## The blocks in order (tests: each a titled panel; they never scale).
func blocks() -> Array[Control]:
	return _blocks.duplicate()


## The blocks' titles in order ("THE HUNT", "THE CLOCK"...).
func block_titles() -> PackedStringArray:
	var out := PackedStringArray()
	for block: Control in _blocks:
		out.append(str(block.get_meta(&"title", "")))
	return out


## The block titled [param title], or null.
func block_named(title: String) -> Control:
	for item: Control in _blocks:
		if str(item.get_meta(&"title", "")) == title:
			return item
	return null


## Every text of the block titled [param title] once its numbers are at their values (tests).
func block_lines(title: String) -> PackedStringArray:
	var out := PackedStringArray()
	var found := block_named(title)
	if found != null:
		_collect_text(found, out)
	return out


## The found items' slots shown (tests: their tooltips).
func found_slots() -> Array[Control]:
	return _found_slots.duplicate()


## The buttons (tests).
func hunt_again_button() -> PixelButton:
	return _again


func new_hunt_button() -> PixelButton:
	return _new


func main_menu_button() -> PixelButton:
	return _main


func copy_button() -> PixelButton:
	return _copy


## The confetti (tests).
func confetti() -> ConfettiBurst:
	return _confetti


## Whether the sequence plays now.
func is_playing() -> bool:
	return _playing


## Hunt Again (Enter).
func choose_hunt_again() -> void:
	finish_sequence()
	if _result != null and _result.hunt:
		hunt_again.emit(_result)


## New Hunt.
func choose_new_hunt() -> void:
	finish_sequence()
	if _result != null and _result.hunt:
		new_hunt.emit(_result)


## Main Menu (Esc).
func choose_main_menu() -> void:
	finish_sequence()
	main_menu_chosen.emit()


## Copies the seed ("7F3A-92C1") and says so.
func copy_seed() -> void:
	if clipboard.is_valid():
		clipboard.call(_seed_text())
	Overlay.toast("Seed %s copied." % _seed_text(), &"system")


## S22: plays the sequence from its start (blocks 0.12 s apart with their counts, then the stamp's slam, confetti on a
## win). Returns how many blocks it stages.
func play_sequence() -> int:
	finish_sequence()
	if _result == null or not is_visible_in_tree():
		return 0
	_playing = true
	_stamp_panel.modulate.a = 0.0
	for i: int in _blocks.size():
		UiMotion.block_in(_blocks[i], FIRST_BLOCK + i * UiMotion.stagger(BLOCK_GAP))
	_sequence = create_tween()
	for i: int in _blocks.size():
		_sequence.tween_interval(FIRST_BLOCK if i == 0 else UiMotion.stagger(BLOCK_GAP))
		_sequence.tween_callback(_count_block.bind(_blocks[i]))
	_sequence.tween_interval(BLOCK_GAP)
	_sequence.tween_callback(_slam_stamp)
	_sequence.tween_callback(func() -> void: _playing = false)
	return _blocks.size()


## Ends the sequence at once: every block shown, every number at its value, the stamp landed (silently).
func finish_sequence() -> void:
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	_sequence = null
	for item: Control in _blocks:
		UiMotion.finish(item)
		var spring := UiSpring.find(item, UiMotion.BLOCK_CHANNEL)
		if spring != null:
			spring.settle()
		UiMotion.stop_fade(item)
		item.modulate.a = 1.0
	for entry: Dictionary in _counts:
		var label := entry["label"] as Label
		if is_instance_valid(label):
			UiMotion.stop_count(label)
			label.text = str(entry["text"])
	if _stamp_panel != null:
		_stamp_panel.modulate.a = 1.0
		var spring := UiSpring.find(_stamp, &"stamp_scale")
		if spring != null:
			spring.settle()
	_playing = false


# --- Layout ----------------------------------------------------------------------------------------------------------


func layout() -> void:
	if _headline == null:
		return
	var compact := is_compact()
	var width := size.x - SIDE * 2.0
	var top := 8.0 if compact else 12.0
	var stamp := _stamp_panel.get_combined_minimum_size()
	place(_stamp_panel, Vector2(SIDE + 8.0, top + 6.0), stamp)
	_stamp.pivot_offset = _stamp.size / 2.0
	var headline := _headline.get_combined_minimum_size()
	place(_headline, Vector2(floorf((size.x - headline.x) / 2.0), top), headline)
	var y := top + headline.y
	var subline := _subline.get_combined_minimum_size()
	place(_subline, Vector2(floorf((size.x - subline.x) / 2.0), y), subline)
	y += subline.y if _subline.visible else 0.0
	var closing := _closing.get_combined_minimum_size()
	place(_closing, Vector2(floorf((size.x - closing.x) / 2.0), y), closing)
	y += closing.y if _closing.visible else 0.0
	var word := _spare_word.get_combined_minimum_size()
	var spare := _spare.get_combined_minimum_size()
	place(_spare_word, Vector2(size.x - SIDE - 8.0 - word.x, top + 14.0), word)
	place(_spare, Vector2(_spare_word.position.x - 6.0 - spare.x, top + 4.0), spare)
	var footer := size.y - 21.0 - (8.0 if compact else 12.0)
	var blocks_top := maxf(y + 8.0, top + stamp.y + 14.0)
	place(_scroll, Vector2(SIDE, blocks_top), Vector2(width, maxf(40.0, footer - 8.0 - blocks_top)))
	place(_confetti, Vector2.ZERO, size)
	var seed_size := _seed_label.get_combined_minimum_size()
	place(_seed_label, Vector2(SIDE, footer + floorf((21.0 - seed_size.y) / 2.0)), seed_size)
	var copy := _copy.get_combined_minimum_size()
	place(_copy, Vector2(SIDE + seed_size.x + 8.0, footer), Vector2(copy.x, 21.0))
	var x := size.x - SIDE
	for button: PixelButton in [_again, _new, _main]:
		if not button.visible:
			continue
		var box := button.get_combined_minimum_size()
		x -= box.x
		place(button, Vector2(x, footer), Vector2(box.x, 21.0))
		x -= 8.0


func bottom_row_top() -> float:
	var row: Array[Control] = [_seed_label, _copy, _main, _new, _again]
	return row_top(row)


# --- Building --------------------------------------------------------------------------------------------------------


func _build() -> void:
	_stamp_panel = PanelContainer.new()
	_stamp_panel.theme_type_variation = &"CardPanel"
	_stamp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stamp_panel)
	_stamp = MenuHeadline.new()
	_stamp.font_variation = &"TitleLabel"
	_stamp_panel.add_child(_stamp)
	_headline = MenuHeadline.new()
	_headline.font_variation = &"DisplayLabel"
	add_child(_headline)
	_subline = MenuScreen.make_label("", &"BodyLabel")
	add_child(_subline)
	_closing = MenuScreen.make_label("", &"DangerLabel")
	_closing.uppercase = true
	add_child(_closing)
	_spare = MenuHeadline.new()
	_spare.font_variation = &"DisplayLabel"
	add_child(_spare)
	_spare_word = MenuScreen.make_label("TURNS\nTO SPARE", &"MicroBoldLabel")
	add_child(_spare_word)
	_scroll = PixelScroll.new()
	add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.theme_type_variation = &"GapColumn"
	_rows.add_theme_constant_override(&"separation", GAP)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_rows)
	_seed_label = MenuScreen.make_label("SEED", &"MicroBoldLabel")
	add_child(_seed_label)
	_copy = MenuScreen.make_button("Copy", &"ActionButton")
	_copy.confirmed.connect(copy_seed)
	add_child(_copy)
	_main = MenuScreen.make_button("Main Menu", &"ActionButton", "Esc")
	_main.hover_scale = UiSpring.BUTTON_HOVER
	_main.confirmed.connect(choose_main_menu)
	add_child(_main)
	_new = MenuScreen.make_button("New Hunt", &"ActionButton", "N")
	_new.hover_scale = UiSpring.BUTTON_HOVER
	_new.confirmed.connect(choose_new_hunt)
	add_child(_new)
	_again = MenuScreen.make_button("Hunt Again", &"PrimaryButton", "Enter")
	_again.hover_scale = UiSpring.BUTTON_HOVER
	_again.confirmed.connect(choose_hunt_again)
	add_child(_again)
	var order: Array[Control] = [_again, _new, _main, _copy]
	MenuScreen.chain_focus(order, true, true)
	_confetti = ConfettiBurst.new()
	add_child(_confetti)


func _fill_header() -> void:
	var end := _result.end if _result != null else Enums.RunEnd.NONE
	var boss := _boss()
	var tint := boss.color if boss != null else UiPalette.hunt()
	var colour := &"DisplayLabel"
	_headline.self_modulate = Color.WHITE
	_stamp.self_modulate = Color.WHITE
	match end:
		Enums.RunEnd.BOSS_SLAIN:
			colour = &"HuntLabel"
			_headline.self_modulate = tint
		Enums.RunEnd.CORRUPTED:
			colour = &"HuntLabel"
			_headline.self_modulate = tint
		Enums.RunEnd.DIED:
			colour = &"DangerLabel"
		Enums.RunEnd.ABANDONED:
			colour = &"MutedLabel"
	var headline := _result.headline if _result != null and not _result.headline.is_empty() \
			else str(App.RESULT_WORDS.get(end, "THE HUNT IS OVER"))
	_headline.set_text(headline, colour)
	var sub := _result.subline if _result != null else ""
	if end == Enums.RunEnd.DIED and not sub.is_empty() and not sub.ends_with("."):
		sub += "."
	_subline.text = sub
	_subline.visible = not sub.is_empty()
	_closing.text = _result.closing_line if _result != null else ""
	_closing.visible = not _closing.text.is_empty()
	var stamp_word := str(STAMP_WORDS.get(end, "OVER"))
	var stamp_colour := &"SuccessLabel"
	match end:
		Enums.RunEnd.DIED:
			stamp_colour = &"DangerLabel"
		Enums.RunEnd.CORRUPTED:
			stamp_colour = &"HuntLabel"
			_stamp.self_modulate = tint
		Enums.RunEnd.ABANDONED:
			stamp_colour = &"MutedLabel"
	_stamp.set_text(stamp_word, stamp_colour)
	var won := end == Enums.RunEnd.BOSS_SLAIN
	_spare.visible = won
	_spare_word.visible = won
	if won:
		_spare.set_text(MenuText.thousands(_result.turns_to_spare), &"SuccessLabel")


func _build_blocks() -> void:
	var died := _result.end == Enums.RunEnd.DIED
	var row1 := _row()
	_add_block(row1, "THE HUNT", _hunt_block(), 1.0)
	_add_block(row1, "THE CLOCK", _clock_block(), 1.0)
	var row2 := _row()
	_add_block(row2, "THE HERO", _hero_block(), 1.0)
	_add_block(row2, "COMBAT", _combat_block(), 1.0)
	_add_block(row2, "THE WORLD", _world_block(), 1.15)
	var row3 := _row()
	_add_block(row3, "THE BOSS", _boss_block(), 1.0)
	_add_block(row3, "FOUND", _found_block(), 1.2 if not died else 0.9)
	if died:
		_add_block(row3, "DEATH RECAP", _recap_block(), 1.0)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", GAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(row)
	return row


func _add_block(row: HBoxContainer, title: String, content: Control, ratio: float) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_meta(&"title", title)
	UiMotion.lock_scale(panel)
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	column.add_child(MenuScreen.make_label(title, &"SectionHeader"))
	column.add_child(content)
	row.add_child(panel)
	_blocks.append(panel)


func _hunt_block() -> Control:
	var box := _hbox()
	var boss := _boss()
	var face: Texture2D = null
	if boss != null:
		face = boss.portrait if boss.portrait != null else boss.sprite
	elif _result.random_boss:
		face = RandomReveal.CARD_BACK
	box.add_child(_portrait(face))
	var left := _vbox()
	left.add_child(MenuScreen.make_label(_result.boss_name if not _result.boss_name.is_empty()
			else (boss.full_name() if boss != null else "?"), &"HuntHeadingLabel"))
	(left.get_child(0) as Label).self_modulate = boss.color if boss != null else UiPalette.hunt()
	var chips := _hbox()
	chips.add_child(MenuScreen.make_label("%s HUNT" % MenuText.mode_word(_result.mode).to_upper(), &"Chip"))
	if _result.random_boss:
		chips.add_child(MenuScreen.make_label("RANDOM", &"ChipAccent"))
	if _result.gamble:
		chips.add_child(MenuScreen.make_label("HUNTER'S GAMBLE", &"ChipGold"))
	left.add_child(chips)
	box.add_child(left)
	box.add_child(MenuScreen.make_label("VS", &"MicroDimLabel"))
	var character := DB.character(_result.character_id)
	box.add_child(_portrait(character.sprite if character != null else null))
	var right := _vbox()
	right.add_child(MenuScreen.make_label(_result.character_name if not _result.character_name.is_empty()
			else (character.display_name if character != null else "?"), &"HeadingLabel"))
	if character != null:
		right.add_child(MenuScreen.make_label(MenuText.difficulty_text(character.difficulty,
				character.difficulty_line).to_upper(), &"MicroDimLabel"))
	box.add_child(right)
	return box


func _clock_block() -> Control:
	var box := _vbox()
	var numbers := _hbox()
	numbers.add_child(_stat("%s/%s" % [MenuText.thousands(_result.turns_spent), MenuText.thousands(_result.max_turns)],
			"TURNS SPENT"))
	numbers.add_child(_stat("%d/6" % _result.stage_reached, "STAGE REACHED"))
	numbers.add_child(_stat(UiFormat.clock(roundi(_result.seconds_played)), "TIME PLAYED"))
	box.add_child(numbers)
	var bar := SummaryClockBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boss := _boss()
	bar.show_clock(_result.turns_spent, _result.max_turns, boss.color if boss != null else UiPalette.hunt(),
			_result.clock_marks, boss.stages if boss != null else 6)
	box.add_child(bar)
	var legend := MenuScreen.make_label("MARKS: LEVELS · LAIR INTEL · STRUCTURES · FIRST SIGHT · THE END",
			&"MicroDimLabel")
	box.add_child(legend)
	return box


func _hero_block() -> Control:
	var box := _vbox()
	var head := _hbox()
	head.add_child(MenuScreen.make_label("Level %d" % _result.end_level, &"HeadingLabel"))
	var xp := MenuScreen.make_label("", &"XpLabel")
	_count(xp, _result.xp_gained, "%d XP earned")
	head.add_child(xp)
	box.add_child(head)
	var icons := _hbox()
	for id: StringName in _result.abilities_total:
		var def := DB.get_def(id)
		var icon := TextureRect.new()
		icon.texture = def.icon if def != null else null
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size = Vector2(26, 26)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not _result.abilities_learned.has(id):
			icon.self_modulate = Color(UiPalette.TEXT_DIM, 0.45)
		icons.add_child(icon)
	box.add_child(icons)
	var gold := MenuScreen.make_label("", &"GoldLabel")
	_count(gold, _result.gold_earned, "%d gold earned · " + "%d spent" % _result.gold_spent)
	box.add_child(gold)
	var attributes := PackedStringArray()
	for i: int in RosterCardDef.ATTRIBUTE_KEYS.size():
		var value: Variant = _result.attributes.get(RosterCardDef.ATTRIBUTE_KEYS[i], 0)
		attributes.append("%s %d" % [RosterCardDef.ATTRIBUTE_NAMES[i], roundi(float(value))])
	box.add_child(MenuScreen.make_label("  ".join(attributes), &"BodyLabel"))
	box.add_child(MenuScreen.make_label("AUTO-ASSIGN %s" % ("ON" if _result.auto_assign else "OFF"), &"MicroDimLabel"))
	return box


func _combat_block() -> Control:
	var box := _vbox()
	var total := 0
	var by_rank := PackedStringArray()
	for rank: int in [Enums.Rank.MINION, Enums.Rank.STANDARD, Enums.Rank.STRONG]:
		var kills := int(_result.kills_by_rank.get(rank, 0))
		total += kills
		by_rank.append(str(kills))
	for rank: Variant in _result.kills_by_rank:
		if int(rank) > Enums.Rank.STRONG:
			total += int(_result.kills_by_rank[rank])
	box.add_child(_pair("Kills", total, "%d"))
	box.add_child(_pair_text("Minion · Standard · Strong", " · ".join(by_rank)))
	box.add_child(_pair_text("Champions slain", ", ".join(_result.champions_slain) if not _result.champions_slain.is_empty()
			else "none", &"GoldLabel" if not _result.champions_slain.is_empty() else &"BodyLabel"))
	box.add_child(_pair("Damage dealt", roundi(_result.damage_dealt), "%d"))
	box.add_child(_pair("Damage taken", roundi(_result.damage_taken), "%d", &"DangerLabel"))
	box.add_child(_pair_text("Potions · food used", "%d · %d" % [_result.potions_used, _result.food_used]))
	var saves := _result.second_wind_saves
	box.add_child(_pair_text("Second Wind", "never needed" if saves == 0 else ("saved you once" if saves == 1
			else "saved you %d times" % saves), &"SuccessLabel" if saves > 0 else &"BodyLabel"))
	return box


func _world_block() -> Control:
	var box := _hbox()
	var lines := _vbox()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_child(_pair_text("Regions discovered", "%d/%d" % [_result.regions_discovered, _result.regions_total]))
	lines.add_child(_pair_text("Island explored", "%d%%" % roundi(_result.explored_share * 100.0)))
	lines.add_child(_pair("Chests opened", _result.chests_opened, "%d"))
	lines.add_child(_pair("Fountains used", _result.fountains_used, "%d"))
	lines.add_child(_pair("Quests completed", _result.quests_completed, "%d"))
	lines.add_child(_pair_text("Lair Intel", "%d/3" % _result.lair_intel, &"HuntLabel"))
	lines.add_child(_pair_text("Lair found", "turn %s" % MenuText.thousands(_result.lair_found_round)
			if _result.lair_found_round >= 0 else "never"))
	box.add_child(lines)
	var thumb := _thumbnail()
	if thumb != null:
		box.add_child(thumb)
	return box


func _boss_block() -> Control:
	var box := _vbox()
	var boss := _boss()
	if _result.structures_total > 0:
		var structure := boss.structure.display_name if boss != null and boss.structure != null else "Structures"
		box.add_child(_pair_text("%ss destroyed" % structure, "%d/%d" % [_result.structures_destroyed,
				_result.structures_total]))
	if _result.undead_risen > 0 or (boss != null and boss.id == &"boss.morvath"):
		box.add_child(_pair_text("Undead risen · slain", "%d · %d" % [_result.undead_risen, _result.undead_slain]))
	if _result.boss_rounds > 0:
		box.add_child(_pair("Rounds fought", _result.boss_rounds, "%d"))
		box.add_child(_pair("Damage dealt to %s" % (boss.display_name if boss != null else "the boss"),
				roundi(_result.boss_damage), "%d"))
	if _result.end == Enums.RunEnd.BOSS_SLAIN:
		box.add_child(MenuScreen.make_label("Slain on turn %s" % MenuText.thousands(_result.turns_spent),
				&"SuccessLabel"))
	elif not _result.boss_line.is_empty():
		box.add_child(MenuScreen.make_label(_result.boss_line, &"MutedLabel"))
	elif _result.boss_hp_max > 0.0:
		box.add_child(_pair_text("HP left", "%d/%d" % [roundi(_result.boss_hp_left), roundi(_result.boss_hp_max)],
				&"DangerLabel"))
	return box


func _found_block() -> Control:
	var box := _vbox()
	var items := _result.found_items.duplicate()
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _rarity(a) > _rarity(b))
	var icons := _hbox()
	var names := PackedStringArray()
	var shown := 0
	for entry: Dictionary in items:
		if shown >= MAX_ICONS:
			break
		var def := entry.get("def") as ItemDef
		if def == null:
			continue
		icons.add_child(_found_slot(def, int(entry.get("count", 1))))
		names.append(ItemText.item_name(def))
		shown += 1
	if shown == 0:
		# The empty row never enters the tree: free it now (an orphan leaks its theme's textures and crashed the
		# exported build at exit, phase E2).
		icons.free()
		box.add_child(MenuScreen.make_label("Nothing worth keeping.", &"MutedLabel"))
		return box
	box.add_child(icons)
	var line := MenuScreen.make_label(" · ".join(names), &"MutedLabel")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(120, 0)
	box.add_child(line)
	box.add_child(MenuScreen.make_label("%d ITEMS · RAREST FIRST · HOVER FOR THE TOOLTIP" % items.size(),
			&"MicroDimLabel"))
	return box


func _recap_block() -> Control:
	var box := _vbox()
	if not _result.cause_of_death.is_empty():
		var cause := MenuScreen.make_label(_result.cause_of_death, &"DangerLabel")
		cause.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cause.custom_minimum_size = Vector2(120, 0)
		box.add_child(cause)
	var hits := _result.recent_hits.slice(maxi(0, _result.recent_hits.size() - 3))
	for hit: String in hits:
		var line := MenuScreen.make_label(hit, &"MutedLabel")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(120, 0)
		box.add_child(line)
	return box


func _found_slot(def: ItemDef, count: int) -> Control:
	var well := PanelContainer.new()
	well.theme_type_variation = &"ItemSlot"
	well.custom_minimum_size = Vector2(30, 30)
	well.mouse_filter = Control.MOUSE_FILTER_STOP
	well.self_modulate = ItemText.rarity_color(def, DB.config)
	var icon := TextureRect.new()
	icon.texture = def.icon
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.custom_minimum_size = Vector2(26, 26)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(icon)
	var show_tip := func() -> void:
		Overlay.show_tooltip(well, ItemTooltips.build(def, null, count, ItemTooltips.CONTEXT_KIT))
	well.mouse_entered.connect(show_tip)
	well.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(well))
	_found_slots.append(well)
	return well


# The explored island (one canvas pixel a cell, scaled to fit), the lair in the boss's colour, the final cell in title.
func _thumbnail() -> Control:
	var map := _result.map
	if map == null or map.width <= 0 or map.height <= 0:
		return null
	var image := Image.create(map.width, map.height, false, Image.FORMAT_RGBA8)
	for y: int in map.height:
		for x: int in map.width:
			var cell := Vector2i(x, y)
			if not map.is_land(cell):
				continue
			var biome := map.biome_at(cell)
			var land := UiPalette.LINE.lerp(UiPalette.BORDER_HI, 0.35)
			if biome != null:
				land = land * biome.ambient_tint
			image.set_pixel(x, y, land if map.is_explored(cell) else Color(UiPalette.LINE_2, 0.8))
	var boss := _boss()
	for mark: Array in [[_result.lair_cell, boss.color if boss != null else UiPalette.hunt()],
			[_result.final_cell, UiPalette.TITLE]]:
		var at: Vector2i = mark[0]
		if at.x < 0 or at.y < 0:
			continue
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var p := at + Vector2i(dx, dy)
				if p.x >= 0 and p.y >= 0 and p.x < map.width and p.y < map.height:
					image.set_pixel(p.x, p.y, mark[1] as Color)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(image)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(THUMB, THUMB)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# --- The sequence's beats --------------------------------------------------------------------------------------------


func _count_block(item: Control) -> void:
	for entry: Dictionary in _counts:
		if entry["block"] != item:
			continue
		var label := entry["label"] as Label
		if not is_instance_valid(label) or not label.is_inside_tree():
			continue
		var format := str(entry["format"])
		if format == PLAIN_COUNT:
			# Whole counts read with thousands separators ("9,486") while they climb too.
			UiMotion.count_up(label, 0, int(entry["value"]), COUNT_SECONDS, format,
					func(value: int) -> void: label.text = MenuText.thousands(value))
		else:
			UiMotion.count_up(label, 0, int(entry["value"]), COUNT_SECONDS, format)


# S22: the stamp slams down (2.0 → 1 on DH's 300 / 10) with the cue and a 4-px shake of its panel; a win's confetti.
func _slam_stamp() -> void:
	_stamp_panel.modulate.a = 1.0
	var spring := UiSpring.of_dh(_stamp, &"stamp_scale", UiSpring.DH_SLOT.x, UiSpring.DH_SLOT.y)
	spring.displace(Vector2.ONE * (STAMP_FROM - 1.0))
	Audio.play(&"ui_stamp")
	if not UiMotion.motion_off():
		var shake := _stamp_panel.create_tween()
		for offset: float in [STAMP_SHAKE, -STAMP_SHAKE, STAMP_SHAKE / 2.0, 0.0]:
			shake.tween_callback(UiMotion.set_visual_offset.bind(_stamp_panel, Vector2(offset, 0.0)))
			shake.tween_interval(0.04)
	if _result != null and _result.end == Enums.RunEnd.BOSS_SLAIN:
		var boss := _boss()
		_confetti.rain(boss.color if boss != null else UiPalette.hunt())


# --- Helpers ---------------------------------------------------------------------------------------------------------


func _boss() -> BossDef:
	if _result == null or _result.boss_id == &"":
		return null
	return DB.hunt_boss(_result.boss_id)


func _seed_text() -> String:
	if _result == null:
		return ""
	return _result.seed_text if not _result.seed_text.is_empty() else RunSelection.seed_text(_result.run_seed)


static func _rarity(entry: Dictionary) -> int:
	var def := entry.get("def") as ItemDef
	return def.rarity if def != null else 0


func _count(label: Label, value: int, format: String) -> void:
	label.text = _shown(value, format)
	_counts.append({"label": label, "value": value, "format": format, "text": label.text, "block": null})


# A count's text: a plain whole count with thousands separators, any other format as given.
static func _shown(value: int, format: String) -> String:
	return MenuText.thousands(value) if format == PLAIN_COUNT else format % value


func _pair(name_text: String, value: int, format: String, variation: StringName = &"BodyLabel") -> Control:
	var row := _pair_text(name_text, _shown(value, format), variation)
	var label := row.get_child(1) as Label
	_counts.append({"label": label, "value": value, "format": format, "text": label.text, "block": null})
	return row


func _pair_text(name_text: String, value: String, variation: StringName = &"BodyLabel") -> HBoxContainer:
	var row := _hbox()
	var key := MenuScreen.make_label(name_text, &"MutedLabel")
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(key)
	var shown := MenuScreen.make_label(value, variation)
	if variation == &"HuntLabel":
		var boss := _boss()
		shown.self_modulate = boss.color if boss != null else UiPalette.hunt()
	row.add_child(shown)
	return row


func _stat(value: String, caption: String) -> Control:
	var box := _vbox()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(MenuScreen.make_label(value, &"HeadingLabel"))
	box.add_child(MenuScreen.make_label(caption, &"MicroDimLabel"))
	return box


func _portrait(texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(64, 64)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _hbox() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.theme_type_variation = &"GapRow"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func _vbox() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.theme_type_variation = &"StackColumn"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func _collect_text(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Label and not (child as Label).text.is_empty():
			out.append((child as Label).text)
		elif child is MenuHeadline:
			out.append((child as MenuHeadline).shown_text())
		_collect_text(child, out)



func _bind_counts() -> void:
	for entry: Dictionary in _counts:
		var label := entry["label"] as Label
		if not is_instance_valid(label):
			continue
		for item: Control in _blocks:
			if item.is_ancestor_of(label):
				entry["block"] = item
				break
