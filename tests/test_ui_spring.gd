extends UiTestCase
## Milestone 21 step 1, springs (DECISIONS MJ6, MJ11; ARCHITECTURE §40.2; UI_DESIGN 33.2, 33.9): UiSpring's presets
## draw the design's pixel frames at 60 Hz and the same curve at 30 and 144 Hz, always on whole pixels; a kick adds to a
## running spring up to the largest; a spring at rest leaves the driver, which keeps at most 128; Calm never overshoots
## and halves the kicks, Off draws no offset (a window then fades in place); the world clock (held by the hit-stop, ×1.5
## at Fast, off at Instant, deaf to Interface motion); and the sites of 33.2 in the framework and the HUD: an item icon's
## hover lift over its shadow with one glint (a click during the hop lands on the slot), a hotbar slot's knock and its
## cooldown hop, a key cap's lift (level while held), a command button's lines, the HP bars knocked by the share lost,
## the level line's hop, a goods well's icon, the Interface motion row. The driver is off: every frame is stepped by
## hand (UiSpring.advance_all), so the curves are exact whatever the machine's load.

const FRAME := 1.0 / 60.0
const ITEM := &"it.longsword"

var _old: Dictionary = {}


func before_each() -> void:
	await super.before_each()
	for setting: StringName in [Settings.MOTION, Settings.REDUCE_FLASHING]:
		_old[setting] = Settings.get_value(setting)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	UiSpring.settle_all()
	UiSpring.driven = false
	UiSpring.world_held = false
	UiSpring.world_rate = 1.0


func after_each() -> void:
	UiSpring.settle_all()
	UiSpring.driven = true
	UiSpring.world_held = false
	UiSpring.world_rate = 1.0
	for setting: StringName in _old:
		Settings.set_value(setting, _old[setting])
	_old.clear()
	await super.after_each()


# The drawn offsets (the [param axis] component) of [param spring] now and after each of [param count] steps of
# [param step] seconds (by the driver when [param driver], else the spring alone).
static func _frames(spring: UiSpring, count: int, step: float = FRAME, axis: int = 1, driver: bool = false) -> Array:
	var out: Array = [int(spring.offset()[axis])]
	for _i in count:
		if driver:
			UiSpring.advance_all(step)
		else:
			spring.advance(step)
		out.append(int(spring.offset()[axis]))
	return out


# A spring of [param preset] started as [param start] says: [&"displace", px] or [&"kick", px/s] (+ a lift target).
static func _started(preset: UiSpring.Preset, start: Array, clock: int = UiSpring.CLOCK_UI) -> UiSpring:
	var spring := UiSpring.new(preset, Callable(), null, clock)
	if start.size() > 2:
		spring.set_target(Vector2(0.0, float(start[2])))
	if start[0] == &"displace":
		spring.displace(Vector2(0.0, float(start[1])))
	else:
		spring.kick(Vector2(0.0, float(start[1])))
	return spring


# The design's frames at 60 fps (UI_DESIGN 33.2): [preset, start, frames].
static func _cases() -> Array:
	return [
		[UiSpring.Preset.SNAP, [&"displace", 4.0], [4, 2, 0, -1, 0, 0, 0]],
		[UiSpring.Preset.SNAP, [&"displace", 6.0], [6, 3, 0, -1, -1, 0, 0]],
		[UiSpring.Preset.HOP, [&"kick", -UiSpring.HOP_LIFT_KICK, -UiSpring.HOP_LIFT], [0, -1, -2, -2, -1, -1, -1, -1]],
		[UiSpring.Preset.HOP, [&"kick", -UiSpring.HOP_KICK], [0, -2, -2, -1, 0, 0, 0]],
		[UiSpring.Preset.HOP, [&"kick", -UiSpring.HOP_KICK_STRONG], [0, -3, -3, -2, -1, 0, 1, 1, 0, 0]],
		[UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(1)], [0, 1, 1, 0, 0]],
		[UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(2)], [0, 2, 1, 0, 0]],
		[UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(3)], [0, 3, 2, 1, -1, -1, 0, 0]],
		[UiSpring.Preset.KNOCK, [&"kick", -UiSpring.knock_kick(3)], [0, -3, -2, -1, 1, 1, 0, 0]],
		[UiSpring.Preset.BOUNCE, [&"displace", 8.0], [8, 6, 2, -1, -2, -2, -1, 0, 1, 1, 0, 0]],
	]


# --- The spring ---------------------------------------------------------------------------------------------------


func test_the_presets_draw_the_design_frames_at_60_hz() -> void:
	for case: Array in _cases():
		var spring := _started(case[0], case[1])
		var expected: Array = case[2]
		assert_eq(_frames(spring, expected.size() - 1), expected, "%s %s" % [UiSpring.Preset.keys()[case[0]], case[1]])


func test_every_display_rate_draws_the_same_curve() -> void:
	for case: Array in _cases():
		# The 240-Hz reference: one fixed step a frame.
		var curve := _frames(_started(case[0], case[1]), 120, UiSpring.STEP)
		var case_name := "%s %s" % [UiSpring.Preset.keys()[case[0]], case[1]]
		var at_30 := _frames(_started(case[0], case[1]), 12, 1.0 / 30.0)
		var at_60 := _frames(_started(case[0], case[1]), 24, 1.0 / 60.0)
		var at_144 := _frames(_started(case[0], case[1]), 57, 1.0 / 144.0)
		for k in at_30.size():
			assert_eq(at_30[k], curve[8 * k], "%s: 30 Hz frame %d" % [case_name, k])
		for k in at_60.size():
			assert_eq(at_60[k], curve[4 * k], "%s: 60 Hz frame %d" % [case_name, k])
		for k in at_144.size():
			var steps := floori(k * 240.0 / 144.0 + 1e-6)
			assert_eq(at_144[k], curve[steps], "%s: 144 Hz frame %d" % [case_name, k])


func test_offsets_are_whole_pixels_and_a_spring_at_rest_leaves_the_driver() -> void:
	var drawn: Array[Vector2] = []
	var spring := UiSpring.new(UiSpring.Preset.KNOCK, func(offset: Vector2) -> void: drawn.append(offset))
	var before := UiSpring.live_count()
	spring.kick(Vector2(130.0, 77.0))
	assert_true(spring.is_live(), "a kicked spring is stepped by the driver")
	assert_eq(UiSpring.live_count(), before + 1)
	for _i in 40:
		UiSpring.advance_all(FRAME)
		assert_eq(spring.offset(), spring.offset().round(), "whole pixels")
	assert_false(drawn.is_empty(), "the owner was handed its offsets")
	for offset: Vector2 in drawn:
		assert_eq(offset, offset.round(), "only whole pixels reach the owner")
	assert_false(spring.is_live(), "at rest it leaves the driver")
	assert_eq(UiSpring.live_count(), before)
	assert_eq(spring.offset(), Vector2.ZERO, "drawn at its rest")
	assert_eq(spring.value, spring.target)


func test_a_kick_adds_to_a_running_spring_up_to_the_largest() -> void:
	var spring := UiSpring.new(UiSpring.Preset.KNOCK)
	spring.kick(Vector2(0.0, UiSpring.knock_kick(2)))
	spring.kick(Vector2(0.0, UiSpring.knock_kick(2)))
	assert_near(spring.velocity.y, UiSpring.MAX_KICK, 0.001, "two quick knocks knock harder, up to the largest kick")
	var twice := _frames(spring, 3)
	assert_eq(twice[1], 3, "two 2-px knocks draw a 3-px one")


func test_the_driver_keeps_at_most_128_live_springs() -> void:
	var springs: Array[UiSpring] = []
	for _i in UiSpring.MAX_LIVE + 6:
		var spring := UiSpring.new(UiSpring.Preset.SNAP)
		spring.displace(Vector2(0.0, 4.0))
		springs.append(spring)
	assert_true(UiSpring.live_count() <= UiSpring.MAX_LIVE, "the budget (%d)" % UiSpring.live_count())
	assert_false(springs[0].is_live(), "the oldest settled to make room")
	assert_eq(springs[0].offset(), Vector2.ZERO)
	assert_true(springs[-1].is_live(), "the newest moves")


func test_128_live_springs_step_within_their_budget() -> void:
	# GDD §16.3: ≤ 128 live, about 3 µs each (0.4 ms together). A loaded machine can slow any timing, so the assertion
	# keeps a wide margin (2.5 times the budget) and the measure is printed for the status note.
	var springs: Array[UiSpring] = []
	var sink: Array[Vector2] = [Vector2.ZERO]
	for _i in UiSpring.MAX_LIVE:
		springs.append(UiSpring.new(UiSpring.Preset.BOUNCE, func(drawn: Vector2) -> void: sink[0] = drawn))
	var total := 0
	var frames := 0
	for _round in 20:
		for spring: UiSpring in springs:
			spring.displace(Vector2(8.0, 8.0))
		for _f in 6:
			var started := Time.get_ticks_usec()
			UiSpring.advance_all(FRAME)
			total += Time.get_ticks_usec() - started
			frames += 1
	var mean := total / 1000.0 / frames
	print("SPRINGS %d live: %.4f ms a frame (mean of %d frames)" % [UiSpring.live_count(), mean, frames])
	assert_eq(UiSpring.live_count(), UiSpring.MAX_LIVE)
	assert_true(mean < 1.0, "128 springs step in %.3f ms a frame" % mean)


func test_calm_never_overshoots_and_halves_the_kicks() -> void:
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	var snap := _frames(_started(UiSpring.Preset.SNAP, [&"displace", 4.0]), 20)
	assert_eq(snap[0], 4, "Calm keeps the offset")
	for k in snap.size():
		assert_true(snap[k] >= 0, "no overshoot (frame %d: %d)" % [k, snap[k]])
		if k > 0:
			assert_true(snap[k] <= snap[k - 1], "it only settles")
	assert_eq(snap[-1], 0)
	var knock := _started(UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(3)])
	assert_near(knock.velocity.y, UiSpring.knock_kick(3) * UiSpring.CALM_KICK, 0.001, "half the kick")
	assert_near(knock.damping, UiSpring.CALM_DAMPING, 0.0001, "ζ = 1")
	var frames := _frames(knock, 20)
	assert_true(frames.max() <= 2 and frames.min() >= 0, "a smaller knock, no swing back: %s" % [frames])
	var world := _started(UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(3)], UiSpring.CLOCK_WORLD)
	assert_eq(_frames(world, 6, FRAME, 1, true), [0, 3, 2, 1, -1, -1, 0], "the world's motion stays its own")


func test_off_draws_no_offset_and_a_window_fades_in_place() -> void:
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	var snap := _started(UiSpring.Preset.SNAP, [&"displace", 4.0])
	assert_eq(snap.offset(), Vector2.ZERO, "no offset")
	assert_false(snap.is_live(), "nothing moves")
	var knock := _started(UiSpring.Preset.KNOCK, [&"kick", 300.0])
	assert_eq(_frames(knock, 3), [0, 0, 0, 0])
	var window := GameWindow.new()
	window.window_id = &"test_spring"
	window.title = "Character"
	stage.add_child(window)
	window.open()
	assert_eq(UiMotion.visual_offset(window), Vector2.ZERO, "Off: the window opens in place")
	assert_true(window.modulate.a < 1.0, "and fades in (a fade is not motion)")
	var slot := _slot(Vector2(100, 100))
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	UiSpring.advance_all(FRAME)
	assert_eq(slot.icon_offset(), Vector2.ZERO, "no hover lift")
	var world := _started(UiSpring.Preset.KNOCK, [&"kick", UiSpring.knock_kick(2)], UiSpring.CLOCK_WORLD)
	assert_eq(_frames(world, 3, FRAME, 1, true), [0, 2, 1, 0], "the world's recoil stays under Animation speed")
	window.free()


func test_the_world_clock_holds_runs_faster_and_turns_off() -> void:
	var kick := UiSpring.knock_kick(3)
	var curve := _frames(_started(UiSpring.Preset.KNOCK, [&"kick", kick]), 60, UiSpring.STEP)
	UiSpring.world_held = true
	var held := _started(UiSpring.Preset.KNOCK, [&"kick", kick], UiSpring.CLOCK_WORLD)
	var ui := _started(UiSpring.Preset.KNOCK, [&"kick", kick])
	for _i in 5:
		UiSpring.advance_all(FRAME)
	assert_eq(held.offset(), Vector2.ZERO, "the hit-stop holds a world spring")
	assert_true(held.is_live(), "still waiting")
	assert_eq(ui.offset(), Vector2(0, curve[20]), "a UI spring runs on")
	UiSpring.world_held = false
	UiSpring.advance_all(FRAME)
	assert_eq(held.offset(), Vector2(0, curve[4]), "and goes on where it stopped")
	held.settle()
	UiSpring.world_rate = Settings.ANIMATION_FAST
	var fast := _started(UiSpring.Preset.KNOCK, [&"kick", kick], UiSpring.CLOCK_WORLD)
	var at_fast := _frames(fast, 8, FRAME, 1, true)
	for k in at_fast.size():
		assert_eq(at_fast[k], curve[6 * k], "Fast: the same pixels ×1.5 sooner (frame %d)" % k)
	UiSpring.world_rate = Settings.ANIMATION_INSTANT
	var off := _started(UiSpring.Preset.KNOCK, [&"kick", kick], UiSpring.CLOCK_WORLD)
	assert_false(off.is_live(), "Instant turns the world springs off")
	assert_eq(_frames(off, 3, FRAME, 1, true), [0, 0, 0, 0])


# --- The sites (UI_DESIGN 33.2) -------------------------------------------------------------------------------------


func _slot(at: Vector2, style: StringName = &"ItemSlot") -> SlotView:
	var slot := SlotView.new(style)
	slot.position = at
	var def := DB.item(ITEM)
	slot.item_icon = def.icon
	slot.item_def = def
	stage.add_child(slot)
	return slot


func test_a_hovered_icon_lifts_over_its_shadow_with_one_glint() -> void:
	var slot := _slot(Vector2(100, 100))
	await wait_frames(1)
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var now := UiMotion.now()
	assert_true(slot.hover_sweep(now) >= 0.0 and slot.hover_sweep(now) < 0.2, "the glint starts with the hover")
	assert_eq(slot.hover_sweep(now + UiMotion.HOVER_GLINT + 0.01), -1.0, "once")
	var drawn: Array = [int(slot.icon_offset().y)]
	for _i in 7:
		UiSpring.advance_all(FRAME)
		drawn.append(int(slot.icon_offset().y))
	assert_eq(drawn, [0, -1, -2, -2, -1, -1, -1, -1], "HOP, held at 1 px")
	assert_true(slot.is_lifted(), "over its shadow")
	assert_eq(slot.position, Vector2(100, 100), "the slot never moves")
	slot.notification(Control.NOTIFICATION_MOUSE_EXIT)
	for _i in 20:
		UiSpring.advance_all(FRAME)
	assert_eq(slot.icon_offset(), Vector2.ZERO, "it drops back on leaving")
	assert_false(slot.is_lifted())
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	assert_eq(slot.hover_sweep(UiMotion.now()), -1.0, "Reduce flashing: no glint")
	slot.unavailable = true
	assert_eq(slot.hover_sweep(UiMotion.now()), -1.0, "never on a dimmed icon")


func test_a_click_during_a_hop_lands_on_the_slot() -> void:
	var slot := _slot(Vector2(200, 200))
	var clicks: Array[int] = [0]
	slot.clicked.connect(func(_shift: bool) -> void: clicks[0] += 1)
	await wait_frames(1)
	var rect := slot.get_global_rect()
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	UiSpring.advance_all(FRAME)
	UiSpring.advance_all(FRAME)
	assert_eq(slot.icon_offset(), Vector2(0, -2), "mid-hop")
	click(rect.get_center())
	await wait_frames(1)
	assert_eq(clicks[0], 1, "the click landed at once")
	assert_eq(slot.get_global_rect(), rect, "on the slot where it always was")
	assert_true(UiSpring.find(slot, SlotView.LIFT_CHANNEL).is_live(), "while the hop still moves")


func test_a_hotbar_slot_knocks_when_used_and_hops_when_ready() -> void:
	var slot := _slot(Vector2(100, 100), &"HotbarSlot")
	await wait_frames(1)
	slot.knock_icon()
	var knocked: Array = [int(slot.icon_offset().y)]
	for _i in 4:
		UiSpring.advance_all(FRAME)
		knocked.append(int(slot.icon_offset().y))
	assert_eq(knocked, [0, 2, 1, 0, 0], "KNOCK 2 down")
	slot.ready_ping()
	var hopped: Array = [int(slot.icon_offset().y)]
	for _i in 5:
		UiSpring.advance_all(FRAME)
		hopped.append(int(slot.icon_offset().y))
	assert_eq(hopped, [0, -2, -2, -1, 0, 0], "a cooldown's end hops it with the ping")


func test_a_key_cap_lifts_on_hover_and_sits_level_while_held() -> void:
	var button := PixelButton.new("Continue", &"ActionButton", "Enter")
	button.position = Vector2(300, 300)
	stage.add_child(button)
	await wait_frames(1)
	button.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var lifted: Array = [button.cap_lift()]
	for _i in 6:
		UiSpring.advance_all(FRAME)
		lifted.append(button.cap_lift())
	assert_eq(lifted, [0, -1, -2, -2, -1, -1, -1], "HOP, held at 1 px")
	mouse_button(Vector2(310, 305), MOUSE_BUTTON_LEFT, true)
	await wait_frames(1)
	assert_eq(UiMotion.press_offset(button) + button.cap_lift(), 0, "a held, hovered cap sits level")
	mouse_button(Vector2(310, 305), MOUSE_BUTTON_LEFT, false)
	button.notification(Control.NOTIFICATION_MOUSE_EXIT)
	for _i in 20:
		UiSpring.advance_all(FRAME)
	assert_eq(button.cap_lift(), 0, "back on leaving")


func test_a_command_button_lifts_its_lines_on_hover() -> void:
	var command := HudCommandButton.new("Bag", &"toggle_bag", "I")
	command.position = Vector2(500, 300)
	stage.add_child(command)
	await wait_frames(1)
	command.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var lifted: Array = [command.content_lift()]
	for _i in 4:
		UiSpring.advance_all(FRAME)
		lifted.append(command.content_lift())
	assert_eq(lifted, [0, -1, -2, -2, -1], "the name and the key lift")
	assert_eq(command.position, Vector2(500, 300))


func test_the_hp_bars_are_knocked_by_the_share_lost() -> void:
	assert_eq(UiMotion.loss_knock(100.0, 95.0, 100.0), 0, "under 10 %: no knock")
	assert_eq(UiMotion.loss_knock(100.0, 90.0, 100.0), 1, "10 %")
	assert_eq(UiMotion.loss_knock(100.0, 75.0, 100.0), 2, "25 %")
	assert_eq(UiMotion.loss_knock(100.0, 50.0, 100.0), 3, "half")
	assert_eq(UiMotion.loss_knock(50.0, 80.0, 100.0), 0, "a heal")
	var vitals := PlayerVitals.new()
	stage.add_child(vitals)
	await wait_frames(1)
	vitals.set_health(100.0, 100.0, false)
	vitals.set_health(70.0, 100.0, true)
	var bar := vitals.health_bar()
	var knocked: Array = [int(UiMotion.visual_offset(bar).y)]
	for _i in 4:
		UiSpring.advance_all(FRAME)
		knocked.append(int(UiMotion.visual_offset(bar).y))
	assert_eq(knocked, [0, 2, 1, 0, 0], "30 %: the sidebar's bar KNOCK 2")
	# BE phase A3 removed the party frame's bar (its KNOCK 3) with the party.


func test_the_level_line_hops_3_px() -> void:
	var header := SidebarHeader.new()
	stage.add_child(header)
	await wait_frames(1)
	var line := header.level_label()
	var at := line.position
	header.flash_level()
	var hopped: Array = [int(UiMotion.visual_offset(line).y)]
	for _i in 6:
		UiSpring.advance_all(FRAME)
		hopped.append(int(UiMotion.visual_offset(line).y))
	assert_eq(hopped, [0, -3, -2, -1, 1, 1, 0], "KNOCK up 3 px")
	assert_eq(line.position, at, "the label never moves")


# --- Phase C1: DyingHero's springs (GDD §16.2-16.3, review changes 2-4) ----------------------------------------------


# The x of [param spring]'s value after each of [param count] frames of [param step], the first entry before any.
static func _values(spring: UiSpring, count: int, step: float = FRAME) -> Array[float]:
	var out: Array[float] = [spring.value.x]
	for _i in count:
		spring.advance(step)
		out.append(spring.value.x)
	return out


func test_the_press_dips_about_5_percent_with_no_loose_rebound() -> void:
	# GDD §16.2 S9 (review change 2): −3 /s on k 300 / c 24 at DH's 1/60 s: about 5 % at 0.05 s, a rebound under
	# 0.2 %, settled by about 0.22 s.
	var press := UiSpring.dh(UiSpring.DH_PRESS.x, UiSpring.DH_PRESS.y)
	assert_eq(press.value, Vector2.ONE, "a scale rests at (1, 1)")
	press.kick(Vector2.ONE * UiSpring.PRESS_KICK)
	var curve := _values(press, 30)
	var lowest := 1.0
	var at := 0
	for i in curve.size():
		if curve[i] < lowest:
			lowest = curve[i]
			at = i
	assert_true(lowest > 0.94 and lowest < 0.96, "the dip: %.4f" % lowest)
	assert_true(at >= 3 and at <= 4, "deepest at 0.05-0.07 s (frame %d)" % at)
	var highest := 0.0
	for i in range(at, curve.size()):
		highest = maxf(highest, curve[i])
	assert_true(highest <= 1.002, "no loose rebound: %.4f" % highest)
	var settled := -1
	for i in curve.size():
		if absf(curve[i] - 1.0) < 0.002 and settled < 0 and i > at:
			settled = i
	assert_true(settled > 0 and settled * FRAME <= 0.3, "settled by %.2f s" % (settled * FRAME))
	for _i in 30:
		press.advance(FRAME)
	assert_false(press.is_live(), "at rest it leaves the driver")
	assert_eq(press.value, Vector2.ONE)


func test_dh_hover_and_pop_curves() -> void:
	# S9's card hover toward 1.2 on 150 / 10 overshoots to about 1.246 near 0.27 s; S11's tooltip pop (+3 /s) peaks
	# near 1.126 at 0.10 s; S3's hover squash (−3 /s) dips near 0.874.
	var card := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	card.set_target(Vector2.ONE * UiSpring.CARD_HOVER)
	var grow := _values(card, 40)
	assert_true(grow.max() > 1.23 and grow.max() < 1.26, "the card's overshoot: %.3f" % grow.max())
	var pop := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	pop.kick(Vector2.ONE * 3.0)
	var popped := _values(pop, 20)
	assert_true(popped.max() > 1.11 and popped.max() < 1.14, "the tooltip pop: %.3f" % popped.max())
	assert_true(popped[3] != roundf(popped[3]), "a scale is drawn unrounded")
	var squash := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	squash.kick(Vector2.ONE * -3.0)
	assert_true(_values(squash, 20).min() < 0.9, "the hover squash dips")


func test_dh_kinds_cap_their_kicks_and_rest_at_their_bounds() -> void:
	var turn := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.ROTATION)
	assert_eq(turn.value, Vector2.ZERO, "a rotation rests at 0")
	turn.kick(Vector2(500.0, 0.0))
	assert_near(turn.velocity.x, 360.0, 0.001, "rotation kicks cap at 360 °/s")
	var grow := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	grow.kick(Vector2(20.0, 0.0))
	assert_near(grow.velocity.length(), 12.0, 0.001, "scale kicks cap at 12 /s")
	assert_eq(UiSpring.REST_BOUNDS[UiSpring.Kind.SCALE], 0.002)
	assert_eq(UiSpring.REST_BOUNDS[UiSpring.Kind.ROTATION], 0.05)
	assert_eq(UiSpring.MAX_LIVE, 128, "GDD §16.1's budget")
	var drawn: Array[Vector2] = []
	var traced := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.SCALE,
			func(shown: Vector2) -> void: drawn.append(shown))
	traced.set_target(Vector2.ONE * 1.1)
	for _i in 6:
		traced.advance(FRAME * 0.5)
	assert_true(drawn.size() >= 4, "a 120-Hz screen draws between the 1/60-s steps (%d drawings)" % drawn.size())
	for i in range(1, drawn.size()):
		assert_true(drawn[i].x > drawn[i - 1].x, "interpolated, rising")


func test_calm_damps_dh_springs_critically_and_off_draws_them_at_rest() -> void:
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	var card := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y)
	card.set_target(Vector2.ONE * UiSpring.CARD_HOVER)
	assert_near(card.target.x, 1.1, 0.0001, "Calm halves a target's distance from rest (cards 1.1)")
	var grow := _values(card, 60)
	assert_true(grow.max() <= 1.1 + 0.0001, "critically damped: no overshoot (%.4f)" % grow.max())
	var press := UiSpring.dh(UiSpring.DH_PRESS.x, UiSpring.DH_PRESS.y)
	press.kick(Vector2.ONE * UiSpring.PRESS_KICK)
	assert_near(press.velocity.x, UiSpring.PRESS_KICK * UiSpring.CALM_KICK, 0.0001, "half the kick")
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	UiSpring.settle_all()
	var shown: Array[Vector2] = [Vector2.ZERO]
	var off := UiSpring.dh(UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y, UiSpring.Kind.SCALE,
			func(drawn: Vector2) -> void: shown[0] = drawn)
	off.kick(Vector2.ONE * 3.0)
	assert_false(off.is_live(), "Off: nothing moves")
	assert_eq(off.drawing(), Vector2.ONE, "drawn at rest")


func test_a_drawable_is_not_rekicked_within_0_15_s() -> void:
	var item := Node.new()
	assert_true(UiSpring.try_kick(item), "the first kick")
	assert_false(UiSpring.try_kick(item), "a sweep across it within 0.15 s does not kick again")
	await wait_seconds(UiSpring.REKICK_COOLDOWN + 0.05)
	assert_true(UiSpring.try_kick(item), "after the cooldown")
	item.free()


func test_visual_scale_channels_multiply_and_never_move_the_rect() -> void:
	var box := Control.new()
	box.position = Vector2(40, 30)
	box.size = Vector2(60, 20)
	stage.add_child(box)
	await wait_frames(1)
	UiMotion.set_visual_scale(box, Vector2.ONE * 1.1, &"hover")
	UiMotion.set_visual_scale(box, Vector2.ONE * 0.95, &"press")
	assert_near(UiMotion.visual_scale(box).x, 1.045, 0.0001, "a hover times a press")
	UiMotion.set_visual_rotation(box, 3.0)
	assert_near(UiMotion.visual_rotation(box), 3.0, 0.0001)
	assert_eq(box.position, Vector2(40, 30), "the rect stays")
	assert_eq(box.scale, Vector2.ONE, "the control's own scale stays")
	UiMotion.set_visual_scale(box, Vector2.ONE, &"hover")
	UiMotion.set_visual_scale(box, Vector2.ONE, &"press")
	UiMotion.set_visual_rotation(box, 0.0)
	assert_eq(UiMotion.visual_scale(box), Vector2.ONE, "given back")


func test_information_panels_never_scale() -> void:
	# GDD review change 3: details, popups, windows and summary blocks move by offset and fade only.
	var panel := PanelContainer.new()
	panel.size = Vector2(120, 80)
	stage.add_child(panel)
	await wait_frames(1)
	UiMotion.lock_scale(panel)
	UiMotion.set_visual_scale(panel, Vector2.ONE * 1.2)
	assert_eq(UiMotion.visual_scale(panel), Vector2.ONE, "a locked panel never scales")
	assert_null(UiMotion.press_kick(panel), "nor presses")
	assert_null(UiMotion.hover_grow(panel, true), "nor grows")
	UiMotion.panel_rise(panel)
	assert_eq(UiMotion.visual_offset(panel), Vector2(0, UiMotion.POPUP_RISE), "a popup rises from 159 px below")
	assert_eq(UiMotion.visual_scale(panel), Vector2.ONE)
	UiMotion.finish(panel)
	assert_eq(UiMotion.visual_offset(panel), Vector2.ZERO)
	var block := PanelContainer.new()
	stage.add_child(block)
	await wait_frames(1)
	var spring := UiMotion.block_in(block, 0.0)
	assert_true(UiMotion.is_scale_locked(block))
	await wait_frames(2)
	assert_true(spring.offset().y > 0.0 or not spring.is_live(), "a summary block rises into place")


func test_buttons_press_firmly_and_static_screens_never_spring() -> void:
	var button := PixelButton.new("Begin Hunt", &"PrimaryButton", "Enter")
	stage.add_child(button)
	await wait_frames(1)
	button.button_down.emit()
	var press := UiSpring.find(button, UiMotion.PRESS_CHANNEL)
	assert_not_null(press, "a press kicks the press channel")
	if press != null:
		for _i in 3:
			UiSpring.advance_all(FRAME)
		assert_true(UiMotion.visual_scale(button).x < 0.97, "the button dips (%.3f)" % UiMotion.visual_scale(button).x)
	button.button_up.emit()
	assert_eq(button.key_cap_variation(), &"KeyCapOnAccent", "a coral button's key cap is dark on coral")
	var screen := Control.new()
	stage.add_child(screen)
	UiMotion.make_static(screen)
	var still := PixelButton.new("Apply")
	screen.add_child(still)
	await wait_frames(1)
	still.button_down.emit()
	assert_null(UiSpring.find(still, UiMotion.PRESS_CHANNEL), "Settings and Help are static (review change 4)")
	assert_eq(still.key_cap_variation(), &"KeyCap")
	still.button_up.emit()
