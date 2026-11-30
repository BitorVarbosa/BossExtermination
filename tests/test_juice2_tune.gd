extends MenusTestCase
## Milestone 21 step 7, tuning (DECISIONS MJ13, MJ15; ARCHITECTURE §40.8; UI_DESIGN §33; docs/status/juice2_tune.md):
## the bug the real-speed review fixed. A roster tile of party select drew its micro line and its "· SLOT n" over the
## wage at the tile's right when the line was long (an Arcanist 10 with the Quick learner trait in a slot): step 6 saw
## it and left it, as the single line had done before. The line now keeps to the room left of the wage, cut with an
## ellipsis when it must be, and the tag follows its end; a short line keeps its width.


# Aria (level 6) with Orrin, [param archetype_id] of [param level] with [param trait_id] ("" none), in her last party
# (so in slot 1), party select open on [param canvas] with its opening and motion finished.
func _open(canvas: Vector2i, archetype_id: String, trait_id: String, level: int) -> PartySelectScreen:
	make_profile("Aria", &"body.human_f", false, 6)
	var profile := SaveManager.get_profile("Aria")
	var guild := DB.config.guild
	var member_trait := guild.trait_def(trait_id) if not trait_id.is_empty() else null
	profile.companions.append(CompanionKit.new_record(guild.archetype(archetype_id), null, member_trait,
			"body.human_m", "Orrin", level, "m1"))
	profile.party_last.assign(["m1"])
	profile.gold = 300
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu(canvas)
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	await wait_frames(2)
	UiOpening.finish_of(screen)
	screen.settle_motion()
	await wait_frames(1)
	return screen


# The member's tile: its line, its "· SLOT n" tag, where they end and where the wage's text starts (canvas pixels).
func _ends(screen: PartySelectScreen, uid: String) -> Dictionary:
	var tile := screen.tile_of(uid)
	assert_not_null(tile, "the member's tile")
	if tile == null:
		return {}
	var line := PartySelectScreen.tile_part(tile, PartySelectScreen.TILE_LINE_META)
	var right := PartySelectScreen.tile_part(tile, PartySelectScreen.TILE_RIGHT_META)
	var tag := screen.tile_slot_label(uid)
	assert_not_null(line, "the tile names its line")
	assert_not_null(right, "the tile names its wage")
	assert_not_null(tag, "the member is in a slot: the tile shows its SLOT tag")
	if line == null or right == null or tag == null:
		return {}
	var natural := float(line.get_meta(PartySelectScreen.TILE_NATURAL_META, line.size.x))
	return {
		"line": line,
		"tag": tag,
		"line_end": line.get_global_rect().position.x + minf(line.size.x, natural),
		"tag_end": tag.get_global_rect().position.x + tag.get_minimum_size().x,
		"wage_start": right.get_global_rect().end.x - right.get_minimum_size().x,
	}


func _check_long_line(canvas: Vector2i) -> void:
	var screen := await _open(canvas, "archetype.arcanist", "trait.quicklearner", 10)
	var ends := _ends(screen, "m1")
	if ends.is_empty():
		return
	var line := ends["line"] as Label
	assert_true(line.text.contains("QUICK LEARNER"), "the long line (%s)" % line.text)
	assert_true(float(ends["tag_end"]) <= float(ends["wage_start"]) - PartySelectScreen.TILE_LINE_GAP + 0.5,
			"at %s the SLOT tag ends at %.1f, clear of the wage from %.1f" % [canvas, ends["tag_end"],
			ends["wage_start"]])
	assert_true(float(ends["line_end"]) <= (ends["tag"] as Label).get_global_rect().position.x + 0.5,
			"the line ends where its tag starts")
	assert_eq(line.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS, "cut with an ellipsis at %s" % canvas)


func test_a_long_line_and_its_slot_tag_never_run_into_the_wage_at_800x450() -> void:
	await _check_long_line(Vector2i(800, 450))


func test_a_long_line_and_its_slot_tag_never_run_into_the_wage_at_960x540() -> void:
	await _check_long_line(Vector2i(960, 540))


func test_a_short_line_keeps_its_width_and_its_tag_follows_it() -> void:
	var screen := await _open(Vector2i(960, 540), "archetype.guardian", "", 5)
	var ends := _ends(screen, "m1")
	if ends.is_empty():
		return
	var line := ends["line"] as Label
	assert_eq(line.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING, "a short line is not cut")
	assert_near(line.size.x, line.get_minimum_size().x, 0.5, "it keeps its own width")
	assert_near((ends["tag"] as Label).get_global_rect().position.x, line.get_global_rect().position.x
			+ line.size.x, 0.5, "the tag follows the line's end")
	assert_true(float(ends["tag_end"]) <= float(ends["wage_start"]) - PartySelectScreen.TILE_LINE_GAP + 0.5,
			"clear of the wage")
