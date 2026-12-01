extends MenusTestCase
## BE phase E2 (the fixes before the M3a review): the exported build's exit (no orphaned node holds its theme's textures
## when the tree is freed: the Run Summary's empty FOUND row and Character Selection's Auto-assign toggle, which leaked
## 3 CanvasItems and 15 GL textures and crashed the export at exit), and GDD §16.7's world side of several levels at
## once (one pillar and "Level 9! ×2"). The floating numbers' cap is tested with the stacking (test_world_view_fx).

## One frame of the replay's clock.
const FRAME := 1.0 / 60.0

var _hunt: HuntFixture = null
var _stage: ReplayRecordingStage = null
var _player: ReplayPlayer = null


func after_each() -> void:
	if _player != null and is_instance_valid(_player):
		_player.free()
	_player = null
	_stage = null
	if _hunt != null:
		_hunt.dispose()
		_hunt = null
	await super()


# --- Orphans at exit --------------------------------------------------------------------------------------------------


func test_a_summary_with_nothing_found_and_its_menu_leave_no_orphan() -> void:
	var before := _orphans()
	var result := hunt_result(Enums.RunEnd.ABANDONED)
	result.found_items.clear()
	App.last_result = result
	await open_menu()
	await wait_frames(1)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	screen.finish_sequence()
	assert_true(screen.block_lines("FOUND").has("Nothing worth keeping."), "%s" % screen.block_lines("FOUND"))
	assert_false(character_screen().auto_toggle().is_inside_tree(), "the toggle waits outside the tree")
	menu.free()
	menu = null
	await wait_frames(2)
	assert_true(_orphans() <= before, "freeing the menu frees every node it made (%d orphans, %d before)" % [
			_orphans(), before])


func test_character_selection_frees_its_toggle_out_of_the_tree() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": &"boss.morvath"})
	await wait_frames(2)
	var toggle := character_screen().auto_toggle()
	assert_true(toggle.is_inside_tree(), "shown in the detail panel")
	var before := _orphans()
	menu.free()
	menu = null
	await wait_frames(2)
	assert_false(is_instance_valid(toggle), "freed with the screen")
	assert_true(_orphans() <= before, "%d orphans, %d before" % [_orphans(), before])


# --- Several levels at once (GDD §16.7) -------------------------------------------------------------------------------


func test_the_world_level_up_line() -> void:
	assert_eq(ReplayPlayer.level_up_line(8), "Level 8!")
	assert_eq(ReplayPlayer.level_up_line(9, 2), "Level 9! ×2")
	assert_eq(ReplayPlayer.level_up_line(9, 1), "Level 9!")


func test_several_levels_in_one_batch_show_one_pillar_and_a_times_chip() -> void:
	_setup_hunt()
	var hero := _hunt.hero()
	_show(hero)
	var batch := VisualBatch.new()
	batch.events.append(VisualEvent.level_up(4, hero.id))
	batch.events.append(VisualEvent.level_up(5, hero.id))
	_player.play(batch)
	_settle()
	var texts := _stage.texts_of(FloatingText.STYLE_LEVEL_UP)
	assert_eq(texts.size(), 1, "one level-up text")
	if not texts.is_empty():
		assert_eq(texts[0]["label"], "Level 5! ×2")
	assert_eq(_bursts_of(ReplayBursts.LEVEL_UP).size(), 1, "one pillar")
	assert_eq(_bursts_of(ReplayBursts.LEVEL_UP_RING).size(), 1, "one ring")
	assert_eq(_bursts_of(ReplayBursts.MOTES_TINT).size(), 1, "Charge's motes still play (level 5)")
	_stage.calls.clear()
	_stage.texts.clear()
	var single := VisualBatch.new()
	single.events.append(VisualEvent.level_up(6, hero.id))
	_player.play(single)
	_settle()
	texts = _stage.texts_of(FloatingText.STYLE_LEVEL_UP)
	assert_eq(texts.size(), 1)
	if not texts.is_empty():
		assert_eq(texts[0]["label"], "Level 6!", "the next batch counts afresh")
	assert_eq(_bursts_of(ReplayBursts.LEVEL_UP).size(), 1)


# --- Lines the playthrough read ---------------------------------------------------------------------------------------


func test_a_hunt_death_reads_as_a_sentence() -> void:
	_hunt = HuntFixture.make()
	var result: RunResult = _hunt.session._hunt_result(Enums.RunEnd.DIED, "poison from the Rat King")
	assert_eq(result.cause_of_death, "Slain by poison from the Rat King on turn %d." % _hunt.session.turns_spent())
	assert_eq(result.subline, result.cause_of_death, "the death screen and the summary show the same line")
	var unknown: RunResult = _hunt.session._hunt_result(Enums.RunEnd.DIED, "")
	assert_true(unknown.cause_of_death.begins_with("Slain by your wounds on turn "), unknown.cause_of_death)
	var abandoned: RunResult = _hunt.session._hunt_result(Enums.RunEnd.ABANDONED, "")
	assert_eq(abandoned.cause_of_death, "", "no cause for other endings")


func test_a_named_boss_takes_no_article_in_skill_lines() -> void:
	_hunt = HuntFixture.make()
	var boss := _hunt.session.boss_spawn.boss()
	assert_not_null(boss)
	if boss == null:
		return
	assert_true(boss.has_own_name())
	assert_eq(SkillText.subject(_hunt.session, boss), boss.display_name(), "\"Morvath heals 14.\"")
	assert_eq(SkillText.object_name(_hunt.session, boss), boss.display_name())
	assert_eq(SkillText.subject(_hunt.session, _hunt.hero()), "You")


# --- Helpers ----------------------------------------------------------------------------------------------------------


func _orphans() -> int:
	return Node.get_orphan_node_ids().size()


# A replay on a recording stage over a real hunt (test_d2_juice_audio's harness).
func _setup_hunt() -> void:
	_hunt = HuntFixture.make()
	_stage = ReplayRecordingStage.new()
	_player = ReplayPlayer.new()
	_player.manual_clock = true
	_player.bind_stage(_stage, _hunt.session)


func _show(e: Entity) -> void:
	_stage.spawn(e, e.cell)
	var ids := PackedInt32Array()
	ids.append(e.id)
	_player.adopt_views(ids)


func _bursts_of(burst_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _stage.calls_of(&"burst"):
		if entry["burst"] == burst_id:
			out.append(entry)
	return out


func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_player.advance(FRAME)
		waited += FRAME
	for _i in 180:
		_player.advance(FRAME)
