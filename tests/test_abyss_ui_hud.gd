extends TestCase
## The Abyss in the dungeon (roadmap milestone 5, slice 2; UI_DESIGN 17.5; DECISIONS AB4, AB6, AB19, AB23, AB24): the
## sidebar's Abyss rows (no floor count, the ABYSS chip and the record), the floor banner (a floor, a landing, a new
## record), the descend prompt's payday at a stretch's last floor, the leave dialog's floor, purse and bounty, and the
## escape menu's line. The real dungeon scene on a descent (PlayStage.make_abyss).

var _stage: PlayStage


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A descent of a kit profile with the record [param record] and, with [param roster], a Guardian in the party.
func _descent(record: int = 0, roster: bool = false) -> PlayStage:
	var profile := RunFixture.kit_profile()
	profile.level = 9
	profile.gold = 180
	if record > 0:
		profile.abyss = {"deepest": record, "deepest_on": "2026-10-20", "paid_to": 0}
	var party := PackedStringArray()
	if roster:
		profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", 10, "m1"))
		party = PackedStringArray(["m1"])
	_stage = PlayStage.make_abyss(tree, 81723, profile, party)
	return _stage


# Goes down until the hero stands on floor [param floor_number], the views following.
func _down_to(floor_number: int) -> void:
	while _stage.run.floor_number() < floor_number:
		_stage.run.recorder.begin_round()
		_stage.run.descend()
		_stage.run.recorder.take_batch()
	_stage.redraw()
	_stage.ctx.hud.refresh()


func _lines(dialog: GameDialog) -> PackedStringArray:
	var out := PackedStringArray()
	for line: Dictionary in dialog.spec.lines:
		out.append(str(line["text"]))
	return out


func test_the_sidebar_reads_the_abyss() -> void:
	_descent(9)
	await wait_frames(2)
	var rows := _stage.ctx.hud.sidebar().header().texts()
	assert_eq(rows["dungeon"], "The Abyss")
	assert_true(str(rows["floor"]).begins_with("Floor 1 · "), "no count: " + str(rows["floor"]))
	assert_eq(rows["badge"], "ABYSS")
	assert_eq(rows["mode"], "record 9")
	_down_to(10)
	rows = _stage.ctx.hud.sidebar().header().texts()
	assert_true(str(rows["floor"]).begins_with("Floor 10 · "), str(rows["floor"]))
	assert_eq(rows["mode"], "record 10 · new")


func test_a_first_descent_reads_first_descent() -> void:
	_descent()
	await wait_frames(2)
	assert_eq(_stage.ctx.hud.sidebar().header().texts()["mode"], "first descent")
	assert_eq(_stage.ctx.dialogs.mode_line(), "Abyss · Floor 1 · first descent")


func test_the_banner_names_floors_landings_and_a_new_record() -> void:
	_descent(4)
	await wait_frames(2)
	var banner := _stage.ctx.hud.floor_banner()
	banner.show_floor(_stage.run)
	var lines := banner.lines()
	# Milestone 22 step 6 (UI_DESIGN 34.10): the banner reads the Abyss's band, as 34.4's.
	assert_eq(lines[0].to_upper(), "FLOOR 1 · LEVELS 1–5")
	assert_eq(lines[2], "Find the stairs down (>). The door beside you is the exit (<).")
	assert_eq(lines[3], "", "no practice line")
	_down_to(3)
	banner.show_floor(_stage.run)
	assert_eq(banner.lines()[2], "Monsters of levels 17 to 21. Next landing: floor 5.")
	_down_to(5)
	banner.show_floor(_stage.run)
	lines = banner.lines()
	assert_eq(lines[0].to_upper(), "LANDING · FLOOR 5 · LEVELS 29–33")
	assert_eq(lines[2], "+%d in your purse. Health and mana restored." % AbyssText.landing_purse(DB.config.abyss, 5))
	assert_eq(lines[3], "A new record: floor 5.", "the first floor past the record of 4")
	_down_to(6)
	banner.show_floor(_stage.run)
	assert_eq(banner.lines()[3], "", "the record line shows once")


func test_the_stairs_ask_with_the_payday_at_a_stretchs_last_floor() -> void:
	_descent(0, true)
	await wait_frames(2)
	_down_to(5)
	var stairs := _stage.run.current_floor.stairs
	_stage.teleport(stairs)
	_stage.ctx.dialogs.try_descend()
	await wait_frames(1)
	var prompt := _stage.ctx.dialogs.dialog_of(&"descend")
	assert_not_null(prompt, "the prompt shows without loot at a stretch's last floor (AB23)")
	var payday := _stage.run.next_payday()
	var lines := _lines(prompt)
	assert_eq(prompt.spec.title, "Go down to floor 6?")
	assert_eq(lines[0], "A new stretch begins: another payday, %d, paid from the treasury when the descent ends."
			% int(payday["total"]))
	assert_true(lines.has("Wages: Brannoc %d." % int(payday["wages"])), str(lines))
	assert_true(lines.has("Owed so far: 0 » %d." % int(payday["total"])), str(lines))


func test_the_leave_dialog_names_the_floor_the_purse_and_the_bounty() -> void:
	_descent()
	await wait_frames(2)
	_down_to(5)
	_stage.teleport(_stage.run.current_floor.exit)
	assert_eq(_stage.run.request_leave(), "")
	await wait_frames(1)
	var dialog := _stage.ctx.dialogs.dialog_of(&"leave")
	assert_not_null(dialog)
	assert_eq(dialog.spec.title, "Leave the Abyss?")
	var lines := _lines(dialog)
	assert_eq(lines[0], "You leave from floor 5. Your progress will be saved: the purse (%d) and the bounty of "
			% _stage.run.purse() + "floor 5 (100).")
