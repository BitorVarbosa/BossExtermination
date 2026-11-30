extends MenusTestCase
## Milestone 21 step 6, party select's motion (DECISIONS MJ9; ARCHITECTURE §40.7; UI_DESIGN 33.7; juice2.md §14 step 6):
## a member picked flies from its tile to the slot's well in whole scale steps and the flights always end on the true
## party; a press during a flight acts at once and the flight lands; a rebuild during any motion leaves nothing hidden or
## displaced; a swap flies both members at once; the opening hops the dolls and counts the total; Calm fades in place and
## Off changes at once; the start nods the party, counts the treasury down (no coins since step 7's tuning) and holds the
## wipe, which a second press ends; a locked card shakes; the payroll turning short knocks its box; a hovered doll lifts. The real
## menu scene with a memory save and the fake clock; the flights are stepped by hand (manual_motion), the springs too
## where frames are counted.

const STEP := 1.0 / 60.0

var _old_motion: Variant = null
var _old_particles: Variant = null
var _cues: Array[StringName] = []
var _listener: Callable = Callable()


func before_each() -> void:
	await super()
	_old_motion = Settings.get_value(Settings.MOTION)
	_old_particles = Settings.get_value(Settings.PARTICLES)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	_cues.clear()
	_listener = func(cue: StringName) -> void: _cues.append(cue)
	Audio.cue_played.connect(_listener)


func after_each() -> void:
	if Audio.cue_played.is_connected(_listener):
		Audio.cue_played.disconnect(_listener)
	App.hurry_change()
	UiSpring.driven = true
	UiSpring.settle_all()
	UiOpening.driven = true
	Settings.set_value(Settings.MOTION, _old_motion)
	Settings.set_value(Settings.PARTICLES, _old_particles)
	await super()


func _add_member(uid: String, member_name: String, level: int, archetype_id: String = "archetype.guardian") -> void:
	var profile := SaveManager.get_profile("Aria")
	var archetype := DB.config.guild.archetype(archetype_id)
	profile.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", member_name, level, uid))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Aria at level 6 (two open slots, the third locked) with Brannoc and Sylla, [param gold] in the treasury, nobody
# preselected; the screen open, its opening and motion finished, its flights stepped by hand.
func _open(gold: int = 300, wounded: bool = false) -> PartySelectScreen:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("m1", "Brannoc", 5)
	_add_member("m2", "Sylla", 4, "archetype.ranger")
	var profile := SaveManager.get_profile("Aria")
	profile.gold = gold
	if wounded:
		profile.companions[1].state = CompanionRecord.STATE_WOUNDED
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	await wait_frames(2)
	UiOpening.finish_of(screen)
	screen.settle_motion()
	screen.manual_motion = true
	await wait_frames(1)
	return screen


# The card dolls that are drawn hidden, and the slot labels, by uid (nothing may stay hidden once motion ends).
func _hidden_count(screen: PartySelectScreen) -> int:
	var count := 0
	for i: int in 4:
		var doll := screen.card_doll(i)
		if doll != null and screen.is_drawing_hidden(doll):
			count += 1
	for uid: String in ["m1", "m2"]:
		var tag := screen.tile_slot_label(uid)
		if tag != null and screen.is_drawing_hidden(tag):
			count += 1
	return count


func _step(screen: PartySelectScreen, frames: int) -> void:
	for i in frames:
		screen.step_motion(STEP)


# --- Flights ---------------------------------------------------------------------------------------------------------


func test_a_member_picked_flies_in_whole_scale_steps_and_lands_on_the_true_party() -> void:
	var screen := await _open()
	assert_eq(screen.party(), PackedStringArray(), "nobody preselected")
	screen.toggle_member("m1")
	assert_eq(screen.party(), PackedStringArray(["m1"]), "the party is true from the first frame")
	assert_true(screen.payroll_texts().has(str(Payroll.wage(5))), "the payroll reads its end: %s" % screen.payroll_texts())
	assert_true(_cues.has(PartySelectScreen.JOIN_CUE), "party_join")
	var flights := screen.flight_states()
	assert_eq(flights.size(), 1, "one flight")
	assert_eq(flights[0]["uid"], "m1")
	assert_eq(flights[0]["card"], 1, "into the first slot's card")
	assert_eq([flights[0]["from_scale"], flights[0]["to_scale"]], [1, 3], "from the tile's ×1 to the well's ×3")
	var doll := screen.card_doll(1)
	assert_true(screen.is_drawing_hidden(doll), "the card's doll waits for the flight")
	assert_true(screen.is_drawing_hidden(screen.tile_slot_label("m1")), "the tile's SLOT 1 too")
	var tile := screen.tile_doll("m1").get_global_rect().get_center() - screen.get_global_rect().position
	var well := doll.get_global_rect().get_center() - screen.get_global_rect().position
	var scales: Array[int] = []
	var lifted := 0.0
	while not screen.flight_states().is_empty():
		var state: Dictionary = screen.flight_states()[0]
		var rect: Rect2 = state["rect"]
		var scale: int = state["scale"]
		assert_true(scale in [1, 2, 3], "whole steps only (%d)" % scale)
		assert_eq(rect.size, Vector2(32, 32) * scale, "the picture is the doll at ×%d" % scale)
		assert_eq(rect.position, rect.position.round(), "on whole pixels")
		if scales.is_empty() or scales[-1] != scale:
			scales.append(scale)
		var t := clampf(float(state["elapsed"]) / PartySelectScreen.FLIGHT_SECONDS, 0.0, 1.0)
		var straight := tile.lerp(well - Vector2(0, PartySelectScreen.LAND_DROP), 0.5)
		if absf(t - 0.5) < 0.05:
			lifted = straight.y - rect.get_center().y
		_step(screen, 1)
	assert_eq(scales, [1, 2, 3] as Array[int], "×1, then ×2, then ×3, never between or back")
	assert_true(lifted >= PartySelectScreen.FLIGHT_LIFT - 2.0, "the arc lifts about 12 px at its middle (%s)" % lifted)
	assert_false(screen.is_drawing_hidden(doll), "landed: the card's doll shows")
	assert_eq(_hidden_count(screen), 0, "nothing hidden once landed")
	assert_true(UiMotion.visual_offset(doll).y < 0.0, "the doll drops the last 8 px (BOUNCE)")
	assert_true(screen.bursts().live_count() > 0, "a dust puff at the well's floor")
	assert_eq(screen.party(), PackedStringArray(["m1"]), "the flight ended on the true party")
	assert_eq(screen.slots()[0], "m1")


func test_a_member_taken_out_flies_back_and_a_swap_flies_both_at_once() -> void:
	var screen := await _open()
	screen.toggle_member("m1")
	screen.settle_motion()
	_cues.clear()
	screen.toggle_member("m1")
	assert_eq(screen.party(), PackedStringArray(), "Space again takes it out at once")
	assert_true(_cues.has(PartySelectScreen.LEAVE_CUE), "party_leave")
	var back := screen.flight_states()
	assert_eq(back.size(), 1)
	assert_eq([back[0]["card"], back[0]["from_scale"], back[0]["to_scale"]], [-1, 3, 1], "×3 back to ×1 on its tile")
	_step(screen, 20)
	assert_true(screen.flight_states().is_empty())
	assert_true(UiMotion.visual_offset(screen.tile_doll("m1")).y < 0.0 or UiSpring.find(screen.tile_doll("m1"),
			UiMotion.SPRING_CHANNEL) != null, "the tile's doll hops as it lands")
	screen.toggle_member("m1")
	screen.settle_motion()
	_cues.clear()
	screen.toggle_member("m2")
	assert_eq(screen.party(), PackedStringArray(["m2"]), "Sylla takes Brannoc's slot")
	var swap := screen.flight_states()
	assert_eq(swap.size(), 2, "both flights at once")
	var uids := [swap[0]["uid"], swap[1]["uid"]]
	assert_true(uids.has("m1") and uids.has("m2"), str(uids))
	assert_true(_cues.has(PartySelectScreen.JOIN_CUE) and not _cues.has(PartySelectScreen.LEAVE_CUE), "a swap joins")
	_step(screen, 20)
	assert_true(screen.flight_states().is_empty())
	assert_eq(_hidden_count(screen), 0)
	assert_eq(screen.card_doll(1).drawn_textures().is_empty(), false, "Sylla's doll in the well")


func test_a_press_during_a_flight_acts_at_once_and_the_flight_lands() -> void:
	var screen := await _open()
	screen.toggle_member("m1")
	_step(screen, 4)
	assert_eq(screen.flight_states().size(), 1, "in flight")
	await press_key(KEY_2)
	assert_true(screen.flight_states().is_empty(), "the key lands the flight at once")
	assert_eq(_hidden_count(screen), 0, "nothing left hidden")
	assert_false(screen.is_drawing_hidden(screen.card_doll(1)), "Brannoc shows in his slot")
	assert_eq(screen.party(), PackedStringArray(["m1"]))
	assert_true(_cues.has(PartySelectScreen.SELECT_CUE), "2 chose the second slot with ui_select")
	screen.toggle_member("m2")
	_step(screen, 3)
	await click_control(screen.tile_of("m2"))
	assert_eq(screen.party(), PackedStringArray(["m1"]), "a click takes Sylla out at once, mid-flight")
	assert_eq(screen.flight_states().size(), 1, "and starts her flight back")
	_step(screen, 20)
	assert_eq(_hidden_count(screen), 0)
	screen.toggle_member("m2")
	_step(screen, 3)
	assert_eq(screen.start(), "", "Enter mid-flight starts at once")
	assert_eq(started.size(), 1)
	assert_eq(started[0].party, PackedStringArray(["m1", "m2"]), "the true party goes")
	assert_true(screen.flight_states().is_empty(), "the flight landed")
	assert_eq(_hidden_count(screen), 0)


func test_a_rebuild_during_motion_leaves_nothing_stuck() -> void:
	var screen := await _open()
	# The opening, then a rebuild while it runs and the cards' dolls are hopping.
	UiOpening.driven = false
	menu.show_screen(MainMenu.SCREEN_HOME)
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(1)
	var opening := screen.opening()
	assert_not_null(opening, "the staged opening")
	for i in 12:
		opening.advance(STEP)
		screen.step_motion(STEP)
	screen.refresh()
	# A swap in flight, rebuilt twice, then a pick and a removal.
	screen.toggle_member("m1")
	_step(screen, 2)
	screen.refresh()
	assert_true(screen.flight_states().is_empty(), "a rebuild lands the flights")
	assert_eq(_hidden_count(screen), 0, "and hides nothing")
	screen.toggle_member("m2")
	_step(screen, 2)
	screen.choose_slot(1)
	screen.toggle_member("m1")
	_step(screen, 1)
	screen.refresh()
	_step(screen, 30)
	if is_instance_valid(opening):
		opening.finish()
	UiOpening.driven = true
	await wait_frames(2)
	UiSpring.settle_all()
	await wait_frames(1)
	assert_true(screen.flight_states().is_empty())
	assert_eq(_hidden_count(screen), 0, "nothing hidden")
	assert_false(screen.motion_busy(), "nothing left running")
	for i: int in 4:
		var card := screen.card_at(i)
		if card == null:
			continue
		assert_eq(UiOpening.amount_of(card), 1.0, "card %d drawn whole" % i)
		assert_eq(UiMotion.visual_offset(card), Vector2.ZERO, "card %d in place" % i)
		var doll := screen.card_doll(i)
		if doll != null:
			assert_eq(UiMotion.visual_offset(doll), Vector2.ZERO, "doll %d in place" % i)
	var fx := screen.get_node("Flights")
	await wait_frames(1)
	assert_eq(fx.get_child_count(), 0, "no picture left over the cards")
	assert_eq(screen.slots(), PackedStringArray(["m2", "m1"]), "the true party")
	assert_eq(screen.tile_slot_label("m1").text, " · SLOT 2", "the tiles say where each one is")


# --- The opening, Calm and Off --------------------------------------------------------------------------------------


func test_the_opening_hops_the_dolls_as_the_cards_land_and_counts_the_total() -> void:
	var screen := await _open()
	menu.show_screen(MainMenu.SCREEN_HOME)
	var profile := SaveManager.get_profile("Aria")
	profile.party_last.assign(["m1"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	UiSpring.driven = false
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	var total := screen.payroll_texts()
	var label: Label = null
	for node: Node in screen.payroll_box().find_children("*", "Label", true, false):
		if (node as Label).text.begins_with("Total "):
			label = node as Label
	assert_not_null(label)
	if label == null:
		return
	assert_true(label.text.begins_with("Total 0 · "), "the total starts at 0: %s" % label.text)
	assert_true(total.has(screen.final_text(label)), "the texts read its end")
	var hero_hop := 0.0
	var member_hop := 0.0
	var elapsed := 0.0
	while elapsed < 0.7:
		screen.step_motion(STEP)
		UiSpring.advance_all(STEP)
		elapsed += STEP
		hero_hop = minf(hero_hop, UiMotion.visual_offset(screen.card_doll(0)).y)
		member_hop = minf(member_hop, UiMotion.visual_offset(screen.card_doll(1)).y)
		if elapsed < UiOpening.FIRST_SECTION + PartySelectScreen.CARD_LAND - STEP:
			assert_eq(UiMotion.visual_offset(screen.card_doll(0)).y, 0.0, "the hero's doll waits for its card")
	assert_eq(hero_hop, -3.0, "the hero's doll hops 3 px as its card lands")
	assert_eq(member_hop, -3.0, "Brannoc's too")
	assert_eq(screen.card_doll(2), null, "an empty card has no doll to hop")
	assert_true(await wait_until(func() -> bool: return label.text == screen.final_text(label), 2.0),
			"the total counted to its end: %s" % label.text)
	assert_false(label.text.begins_with("Total 0 "))


func test_calm_fades_the_dolls_in_place_and_off_changes_at_once() -> void:
	var screen := await _open()
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	screen.toggle_member("m1")
	assert_true(screen.flight_states().is_empty(), "Calm: no flight")
	assert_not_null(UiOpening.of(screen.card_at(1)), "the doll and its lines fade in place")
	assert_eq(_hidden_count(screen), 0)
	UiOpening.finish_of(screen.card_at(1))
	screen.settle_motion()
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	screen.toggle_member("m2")
	assert_true(screen.flight_states().is_empty(), "Off: no flight")
	assert_null(UiOpening.of(screen.card_at(1)), "nothing fades")
	assert_false(screen.motion_busy(), "the numbers changed at once")
	assert_eq(screen.party(), PackedStringArray(["m2"]))


# --- The start --------------------------------------------------------------------------------------------------------


func test_the_start_nods_the_party_and_counts_the_treasury_down() -> void:
	var screen := await _open(300)
	screen.toggle_member("m1")
	screen.settle_motion()
	var cost := screen.quote().total
	UiSpring.driven = false
	_cues.clear()
	assert_eq(screen.start(), "")
	assert_eq(started.size(), 1, "the run starts at the press")
	assert_true(_cues.has(PartySelectScreen.GO_CUE), "party_go")
	assert_eq(screen.final_text(screen.treasury_label()), "Treasury %d" % (300 - cost), "it counts down to the payday")
	# Milestone 21 step 7 (docs/status/juice2_tune.md): no coin flies at the start (GO_COINS (0, 0)); the wipe hid them.
	assert_eq(screen.bursts().flights_in_flight(), 0, "no coin flies under the wipe")
	var hero_nod := 0.0
	var member_nod := 0.0
	for i in 20:
		screen.step_motion(STEP)
		UiSpring.advance_all(STEP)
		hero_nod = maxf(hero_nod, UiMotion.visual_offset(screen.card_at(0)).y)
		member_nod = maxf(member_nod, UiMotion.visual_offset(screen.card_at(1)).y)
	assert_eq(hero_nod, 2.0, "the hero's card nods 2 px")
	assert_eq(member_nod, 2.0, "Brannoc's too")
	assert_eq(UiMotion.visual_offset(screen.card_at(2)), Vector2.ZERO, "an empty card stays")
	assert_true(_cues.has(UiSounds.BUY), "the payment's cue as the wipe starts")
	await wait_seconds(0.4)
	assert_eq(screen.treasury_label().text, "Treasury %d" % (300 - cost))


func test_a_held_wipe_waits_and_a_second_press_ends_it() -> void:
	assert_not_null(await _open())
	var done := [false]
	var waiter := func() -> void:
		await App.await_hold()
		done[0] = true
	App.hold_change(PartySelectScreen.GO_WAIT)
	waiter.call()
	assert_true(App.is_holding_change(), "the change waits")
	assert_false(done[0])
	await press_key(KEY_ESCAPE)
	assert_true(done[0], "a second press ends the wait at once")
	assert_false(App.is_holding_change())
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY, "and does nothing else (Esc did not go back)")
	done[0] = false
	App.hold_change(0.1)
	waiter.call()
	await wait_seconds(0.3)
	assert_true(done[0], "the wait ends by itself")
	done[0] = false
	App.hold_change(0.25)
	await wait_frames(1)
	waiter.call()
	assert_true(done[0], "a hold no change took in its frame is dropped")
	assert_false(App.is_holding_change())


# --- Cards, payroll, hovers ------------------------------------------------------------------------------------------


func test_a_locked_card_shakes_and_the_chosen_card_knocks() -> void:
	var screen := await _open()
	UiSpring.driven = false
	_cues.clear()
	screen.choose_slot(2)
	assert_true(_cues.has(PartySelectScreen.ERROR_CUE), "the third slot is locked at level 6: ui_error")
	await wait_frames(1)
	assert_ne(UiMotion.visual_offset(screen.card_at(3)).x, 0.0, "its card shakes (its drawing only)")
	assert_eq(screen.card_at(3).position, screen.card_at(3).position.round(), "the card itself stays")
	screen.choose_slot(1)
	var knock := 0.0
	for i in 8:
		UiSpring.advance_all(STEP)
		knock = maxf(knock, UiMotion.visual_offset(screen.card_at(2)).y)
	assert_eq(knock, 2.0, "the chosen card knocks 2 px down")
	assert_true(_cues.has(PartySelectScreen.SELECT_CUE))


func test_the_payroll_turning_short_knocks_its_box_and_slides_its_fixes() -> void:
	var screen := await _open(Payroll.wage(5) + Payroll.bench(4) + 2)
	screen.toggle_member("m1")
	screen.settle_motion()
	assert_true(screen.quote().is_payable())
	UiSpring.driven = false
	screen.choose_slot(1)
	screen.toggle_member("m2")
	assert_false(screen.quote().is_payable(), "two wages are too much")
	var knock := 0.0
	for i in 8:
		UiSpring.advance_all(STEP)
		knock = maxf(knock, UiMotion.visual_offset(screen.payroll_box()).x)
	assert_eq(knock, float(PartySelectScreen.SHORT_KNOCK), "the box knocks 2 px sideways")
	assert_not_null(UiOpening.of(screen.payroll_box()), "its fixes slide in")


func test_a_hovered_doll_lifts_unless_the_member_cannot_come() -> void:
	var screen := await _open(300, true)
	screen.tile_of("m1").mouse_entered.emit()
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(screen.tile_doll("m1")).y, -1.0, "Brannoc's doll lifts 1 px")
	screen.tile_of("m1").mouse_exited.emit()
	screen.tile_of("m2").mouse_entered.emit()
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(screen.tile_doll("m1")).y, 0.0, "and drops back")
	assert_eq(UiMotion.visual_offset(screen.tile_doll("m2")).y, 0.0, "the wounded Sylla's does not lift")
	screen.card_at(0).mouse_entered.emit()
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(screen.card_doll(0)).y, -1.0, "the hero's doll lifts on its card")
