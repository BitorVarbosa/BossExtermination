extends UiTestCase
## The tooltip presenter behind Overlay.show_tooltip / hide_tooltip / refresh_tooltip (UI_DESIGN 5.1-5.5, Appendix
## B 5): the delay, the one hidden layout frame, owner tokens, auto-sizing (a 600-character description), the hiding
## rules (a press, the owner freed or hidden), blocks, refresh in place, the comparison panel and BBCode escaping.


func after_each() -> void:
	# A test that held the presenter's processing to step its delay by hand never leaves it held for the next test.
	if overlay != null:
		overlay.tooltips().set_process(true)
	await super.after_each()


func test_a_tooltip_waits_for_the_delay() -> void:
	# The delay counts the presenter's frame deltas, and on a loaded computer three frames carried more than the
	# 0.40 s (docs/status/test_gate.md, "The tooltip delay"). The test holds the presenter's processing and steps it
	# by hand, as the tween tests there do.
	var presenter := overlay.tooltips()
	var view := presenter.view()
	var delay := float(Settings.get_value(Settings.TOOLTIP_DELAY))
	assert_eq(delay, Settings.TOOLTIP_NORMAL, "the default delay, 0.40 s")
	presenter.set_process(false)
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Delayed"))
	await wait_frames(3)
	assert_true(presenter.is_pending(), "held: real frames do not count")
	for _i in 3:
		presenter._process((delay - 0.01) / 3.0)
	assert_false(view.visible and view.modulate.a > 0.0, "not shown 0.01 s before the delay")
	assert_true(presenter.is_pending(), "it waits")
	presenter._process(0.02)
	assert_false(presenter.is_pending(), "the delay is over")
	assert_true(presenter.is_showing(), "shown after the delay")
	presenter.set_process(true)
	assert_true(await wait_until(func() -> bool: return view.visible and view.modulate.a > 0.0, 2.0),
			"visible once laid out")
	assert_eq(presenter.current_owner(), owner_control)


func test_a_delayed_tooltip_is_laid_out_hidden_for_one_frame() -> void:
	# UI_DESIGN 5.2: every tooltip is laid out hidden for one frame, since a RichTextLabel with fit_content reports its
	# height a frame late. A delayed tooltip is built inside the presenter's _process (the step that ends the delay),
	# so that step must not also place and show it. A long wrapped description near the bottom edge shows the
	# difference: placed with its unsettled height, the panel went right of the owner and grew past the canvas.
	var presenter := overlay.tooltips()
	var view := presenter.view()
	var words := PackedStringArray()
	while " ".join(words).length() < 600:
		words.append("goblin" if words.size() % 3 == 0 else "dungeon")
	var tip := simple_tip("Lore").described(" ".join(words).substr(0, 600))
	presenter.set_process(false)
	var owner_control := anchor_control(Rect2(400, 480, 36, 36))
	overlay.show_tooltip(owner_control, tip)
	assert_true(presenter.is_pending(), "a pointer request waits for the delay")
	presenter._process(float(Settings.get_value(Settings.TOOLTIP_DELAY)) + 0.01)
	assert_false(presenter.is_pending(), "the delay is over")
	assert_true(presenter.is_showing(), "the panel is built")
	assert_eq(view.modulate.a, 0.0, "but transparent during its layout frame")
	await wait_frames(1)
	presenter._process(1.0 / 60.0)
	assert_eq(view.modulate.a, 1.0, "shown one frame later")
	var panel := Rect2(view.position, view.size)
	assert_eq(view.size, view.get_combined_minimum_size(), "placed with its settled height")
	assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-4).encloses(panel), "inside the canvas: %s" % panel)
	presenter.set_process(true)
	await wait_frames(2)
	assert_eq(Rect2(view.position, view.size), panel, "and it stays where it was placed")


func test_an_immediate_tooltip_is_laid_out_hidden_for_one_frame() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Keyboard"), true)
	var view := overlay.tooltips().view()
	assert_true(view.visible, "built at once")
	assert_eq(view.modulate.a, 0.0, "but transparent during its layout frame")
	await wait_frames(2)
	assert_eq(view.modulate.a, 1.0, "shown after the layout frame")
	assert_eq(view.position, Vector2(440, 200), "placed right of the anchor (MENU kind), top-aligned")


func test_a_stale_owner_cannot_hide_another_owners_tooltip() -> void:
	var first := anchor_control(Rect2(100, 100, 36, 36))
	var second := anchor_control(Rect2(140, 100, 36, 36))
	overlay.show_tooltip(first, simple_tip("First"), true)
	await wait_frames(2)
	overlay.show_tooltip(second, simple_tip("Second"), true)
	await wait_frames(2)
	overlay.hide_tooltip(first)
	await wait_frames(1)
	assert_true(overlay.tooltips().is_showing(), "the first owner leaving late hides nothing")
	assert_eq(overlay.tooltips().current_owner(), second)
	assert_eq(overlay.tooltips().current_content().title, "Second")
	overlay.hide_tooltip(second)
	assert_false(overlay.tooltips().is_showing(), "its own owner hides it")


func test_a_stale_owner_cannot_cancel_a_pending_tooltip() -> void:
	var first := anchor_control(Rect2(100, 100, 36, 36))
	var second := anchor_control(Rect2(140, 100, 36, 36))
	overlay.show_tooltip(second, simple_tip("Pending"))
	overlay.hide_tooltip(first)
	assert_true(overlay.tooltips().is_pending(), "another owner's hide keeps the pending tooltip")


func test_key_owners_such_as_entity_ids_work_with_an_anchor_rect() -> void:
	var tip := simple_tip("Goblin", TooltipContent.Placement.WORLD)
	tip.anchor_rect = Rect2(300, 300, 32, 32)
	overlay.show_tooltip(17, tip, true)
	await wait_frames(2)
	assert_true(overlay.tooltips().is_showing())
	assert_eq(overlay.tooltips().view().position, Vector2(336, 300), "right of the cell")
	overlay.hide_tooltip(18)
	assert_true(overlay.tooltips().is_showing(), "entity 18 cannot hide entity 17's tooltip")
	overlay.hide_tooltip(17)
	assert_false(overlay.tooltips().is_showing())


func test_a_600_character_description_auto_sizes() -> void:
	var words := PackedStringArray()
	while " ".join(words).length() < 600:
		words.append("goblin" if words.size() % 3 == 0 else "dungeon")
	var description := " ".join(words).substr(0, 600)
	assert_eq(description.length(), 600)
	var tip := TooltipContent.new().titled("Lore").described(description)
	var owner_control := anchor_control(Rect2(40, 40, 36, 36))
	overlay.show_tooltip(owner_control, tip, true)
	await wait_frames(3)
	var view := overlay.tooltips().view()
	var panel := Rect2(view.position, view.size)
	assert_eq(view.size.x, float(TooltipView.MAX_WIDTH), "a long text makes the widest panel (248)")
	assert_eq(view.inner_width, TooltipView.WRAP_WIDTH, "and wraps at 232")
	var body: RichTextLabel = null
	for child: Node in view.find_children("*", "RichTextLabel", true, false):
		body = child as RichTextLabel
	assert_not_null(body, "the description is a TipBody")
	var lines := body.get_line_count()
	assert_true(lines >= 10, "600 characters wrap into many lines (%d; Handjet is narrow)" % lines)
	assert_eq(body.size.y, float(lines * 15), "15-px lines, the height follows the text")
	assert_true(panel.size.y >= body.size.y + 12.0, "the panel grows with its text")
	assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-4).encloses(panel), "inside the canvas")


func test_a_short_tooltip_is_as_wide_as_its_text_but_at_least_96() -> void:
	var owner_control := anchor_control(Rect2(40, 40, 36, 36))
	overlay.show_tooltip(owner_control, TooltipContent.new().titled("Hi"), true)
	await wait_frames(2)
	assert_eq(overlay.tooltips().view().size.x, float(TooltipView.MIN_WIDTH))


func test_any_mouse_press_hides_the_tooltip() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Press"), true)
	await wait_frames(2)
	mouse_button(Vector2(10, 500), MOUSE_BUTTON_LEFT, true)
	mouse_button(Vector2(10, 500), MOUSE_BUTTON_LEFT, false)
	assert_false(overlay.tooltips().is_showing())


func test_the_tooltip_hides_when_its_owner_is_freed_or_hidden() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Freed"), true)
	await wait_frames(2)
	owner_control.queue_free()
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "freed owner")
	var hidden := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(hidden, simple_tip("Hidden"), true)
	await wait_frames(2)
	hidden.visible = false
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "hidden owner")


func test_a_moving_control_owner_hides_its_tooltip() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Scroll"), true)
	await wait_frames(2)
	owner_control.position.y += 20
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "its window scrolled")


func test_blocks_and_world_only_blocks() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.block_tooltips(&"targeting", true)
	overlay.show_tooltip(owner_control, simple_tip("Blocked"), true)
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "none while aiming")
	overlay.block_tooltips(&"targeting", false)
	overlay.block_tooltips(&"replay", true, true)
	overlay.show_tooltip(owner_control, simple_tip("Menu"), true)
	await wait_frames(2)
	assert_true(overlay.tooltips().is_showing(), "a replay blocks world owners only")
	var world := simple_tip("World", TooltipContent.Placement.WORLD)
	world.anchor_rect = Rect2(100, 100, 32, 32)
	overlay.show_tooltip(5, world, true)
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), owner_control, "the world tooltip was ignored")


func test_modals_suppress_tooltips() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Before"), true)
	await wait_frames(2)
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	assert_false(overlay.tooltips().is_showing(), "a modal hides the tooltip")
	overlay.show_tooltip(owner_control, simple_tip("During"), true)
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "modal content never shows tooltips")
	overlay.pop_modal(modal)
	modal.free()


func test_refresh_rebuilds_in_place() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("Potion ×2"), true)
	await wait_frames(2)
	var before := overlay.tooltips().view().position
	overlay.refresh_tooltip(owner_control, simple_tip("Potion ×1"))
	await wait_frames(1)
	assert_eq(overlay.tooltips().current_content().title, "Potion ×1")
	assert_eq(overlay.tooltips().view().position, before, "same size: same place")
	var stranger := anchor_control(Rect2(10, 10, 10, 10))
	overlay.refresh_tooltip(stranger, simple_tip("Other"))
	assert_eq(overlay.tooltips().current_content().title, "Potion ×1", "another owner cannot refresh it")


func test_showing_again_for_the_same_owner_refreshes_without_delay() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	overlay.show_tooltip(owner_control, simple_tip("One"), true)
	await wait_frames(2)
	overlay.show_tooltip(owner_control, simple_tip("Two"))
	assert_eq(overlay.tooltips().current_content().title, "Two")


func test_the_comparison_panel_shows_while_shift_is_held() -> void:
	# Near the right edge the main panel flips left of the anchor, so the comparison goes further left.
	var owner_control := anchor_control(Rect2(900, 200, 36, 36))
	var tip := simple_tip("Long Sword").compared_with(simple_tip("Sword"), "Equipped · right hand")
	tip.section().row("8 base × (1 + 27% Intellect)", TooltipContent.DEFAULT_COLOR, true)
	overlay.show_tooltip(owner_control, tip, true)
	await wait_frames(2)
	assert_false(overlay.tooltips().compare_view().visible, "hidden without Shift")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await wait_frames(3)
	var compare := overlay.tooltips().compare_view()
	assert_true(compare.visible, "Shift shows the equipped item beside it")
	var main := overlay.tooltips().view()
	assert_true(compare.position.x + compare.size.x <= main.position.x, "on the far side from the anchor")
	assert_true(overlay.tooltips().view().shift_rows, "shift rows are shown too")
	shift = shift.duplicate() as InputEventKey
	shift.pressed = false
	Input.parse_input_event(shift)
	await wait_frames(3)
	assert_false(overlay.tooltips().compare_view().visible, "released: hidden again")


func test_content_names_are_escaped_for_bbcode() -> void:
	var owner_control := anchor_control(Rect2(400, 200, 36, 36))
	var tip := TooltipContent.new().titled("Item").section().row("[b]not bold[/b] [color=red]x[/color]")
	overlay.show_tooltip(owner_control, tip, true)
	await wait_frames(2)
	var body: RichTextLabel = null
	for child: Node in overlay.tooltips().view().find_children("*", "RichTextLabel", true, false):
		body = child as RichTextLabel
	assert_eq(body.get_parsed_text(), "[b]not bold[/b] [color=red]x[/color]", "shown literally")


func test_the_view_never_starts_or_ends_with_a_separator() -> void:
	var view := TooltipView.new()
	stage.add_child(view)
	var tip := TooltipContent.new().section().row("Only rows").section("Header").row("More")
	view.show_content(tip)
	var column := view.get_child(0)
	assert_false(column.get_child(0) is HSeparator, "no rule first")
	assert_false(column.get_child(column.get_child_count() - 1) is HSeparator, "no rule last")


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func _world_view(at: Vector2) -> Node2D:
	var view := Node2D.new()
	view.position = at
	stage.add_child(view)
	return view


func test_a_world_owner_freed_while_its_tooltip_waits_raises_no_error() -> void:
	var view := _world_view(Vector2(300, 300))
	overlay.show_tooltip(view, simple_tip("Goblin", TooltipContent.Placement.WORLD))
	assert_true(overlay.tooltips().is_pending())
	view.queue_free()
	await wait_frames(1)
	overlay.hide_tooltip(view)
	overlay.refresh_tooltip(view, simple_tip("Goblin"))
	assert_false(overlay.is_tooltip_owner(view), "a freed owner owns nothing")
	await wait_seconds(0.5)
	assert_false(overlay.tooltips().is_showing(), "the enemy died within the delay: nothing shows, no script error")


func test_a_warm_sweep_shows_the_next_tooltip_at_once() -> void:
	var first := anchor_control(Rect2(100, 100, 36, 36))
	var second := anchor_control(Rect2(140, 100, 36, 36))
	overlay.show_tooltip(first, simple_tip("First"), true)
	await wait_frames(2)
	overlay.hide_tooltip(first)
	overlay.show_tooltip(second, simple_tip("Second"))
	assert_false(overlay.tooltips().is_pending(), "within 0.30 s of a hide: no delay (UI_DESIGN 5.2)")
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), second)
	overlay.hide_tooltip(second)
	await wait_seconds(TooltipPresenter.WARM_SECONDS + 0.05)
	overlay.show_tooltip(first, simple_tip("Cold"))
	assert_true(overlay.tooltips().is_pending(), "after 0.30 s the delay applies again")


func test_moving_to_another_owner_while_a_tooltip_shows_has_no_delay() -> void:
	var first := anchor_control(Rect2(100, 100, 36, 36))
	var second := anchor_control(Rect2(140, 100, 36, 36))
	overlay.show_tooltip(first, simple_tip("First"), true)
	await wait_frames(2)
	overlay.show_tooltip(second, simple_tip("Second"))
	assert_false(overlay.tooltips().is_pending(), "the pointer sweeps from slot to slot")
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), second)


func test_a_moving_world_owner_is_followed() -> void:
	var view := _world_view(Vector2(300, 300))
	overlay.show_tooltip(view, simple_tip("Goblin", TooltipContent.Placement.WORLD), true)
	await wait_frames(2)
	var before := overlay.tooltips().view().position
	view.position += Vector2(32, 0)
	await wait_frames(2)
	assert_true(overlay.tooltips().is_showing(), "a world view that moves keeps its tooltip (decision 4)")
	assert_eq(overlay.tooltips().view().position, before + Vector2(32, 0), "and the panel follows it")


func test_int_and_string_owners_never_share_a_key() -> void:
	var tip := simple_tip("Goblin", TooltipContent.Placement.WORLD)
	tip.anchor_rect = Rect2(300, 300, 32, 32)
	overlay.show_tooltip(17, tip, true)
	await wait_frames(2)
	overlay.hide_tooltip("17")
	assert_true(overlay.tooltips().is_showing(), "entity 17 is not the string \"17\"")


func test_the_presenter_uses_the_frame_the_bounds_and_the_rects_to_avoid() -> void:
	var hp_bar := anchor_control(Rect2(728, 104, 224, 15))
	var sidebar_tip := simple_tip("Health").placed(TooltipContent.Placement.SIDEBAR, Rect2(720, 0, 240, 540))
	overlay.show_tooltip(hp_bar, sidebar_tip, true)
	await wait_frames(2)
	var view := overlay.tooltips().view()
	assert_eq(view.position, Vector2(720 - 4 - view.size.x, 104), "left of the sidebar, never over it")
	overlay.hide_all_tooltips()
	var enemy := simple_tip("Goblin", TooltipContent.Placement.WORLD)
	enemy.anchor_rect = Rect2(600, 200, 32, 32)
	enemy.bounds_rect = Rect2(0, 0, 720, 540)
	overlay.show_tooltip(5, enemy, true)
	await wait_frames(2)
	assert_true(view.position.x + view.size.x <= 716.0, "a world tooltip stays in the map area")
	overlay.hide_all_tooltips()
	var near_hero := simple_tip("Goblin", TooltipContent.Placement.WORLD)
	near_hero.anchor_rect = Rect2(200, 200, 32, 32)
	var hero := Rect2(236, 200, 32, 32)
	near_hero.avoid_rects = [hero]
	overlay.show_tooltip(6, near_hero, true)
	await wait_frames(2)
	assert_false(Rect2(view.position, view.size).intersects(hero), "never over the hero's cell")


func test_the_comparison_never_hides_the_item_in_the_right_dock() -> void:
	# UI_DESIGN 5.3 with the Character window docked at 960×540: a bag slot low in the grid.
	var slot := anchor_control(Rect2(330, 330, 36, 36))
	var compare := TooltipContent.new().titled("Sword").section()
	var tip := TooltipContent.new().titled("Long Sword").section()
	for i in 8:
		tip.row("Line %d of the item" % i)
		compare.row("Line %d of the equipped item" % i)
	tip.placed(TooltipContent.Placement.RIGHT_DOCK, Rect2(316, 8, 396, 412)).compared_with(compare, "Equipped")
	overlay.show_tooltip(slot, tip, true)
	await wait_frames(2)
	hold_shift(true)
	await wait_frames(3)
	var main := overlay.tooltips().view()
	var other := overlay.tooltips().compare_view()
	assert_true(other.visible)
	var main_rect := Rect2(main.position, main.size)
	var other_rect := Rect2(other.position, other.size)
	assert_false(main_rect.intersects(other_rect), "the comparison never covers the main panel")
	assert_false(other_rect.intersects(slot.get_global_rect()), "nor the slot")
	assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).grow(-4).encloses(other_rect))
	hold_shift(false)
	await wait_frames(3)
	assert_false(other.visible)


func test_mixed_colour_lines_of_the_5_6_templates() -> void:
	var view := TooltipView.new()
	stage.add_child(view)
	var attack: Array[Dictionary] = [{"text": "Attack  4 » 8  "}, {"text": "+4", "color": UiPalette.SUCCESS}]
	var cold := UiPalette.element(&"element.cold")
	var shadow := UiPalette.element(&"element.shadow")
	var resists: Array[Dictionary] = [{"text": "Resists: "}, {"text": "Cold 40%", "color": cold},
			{"text": UiFormat.SEPARATOR}, {"text": "Shadow [50%]", "color": shadow}]
	var tip := TooltipContent.new().titled("Health Potion", UiPalette.rarity(1)) \
			.with_title_suffix(" " + UiFormat.TIMES + "5").section("If equipped").row_parts(attack) \
			.section().row_parts(resists)
	view.show_content(tip)
	await wait_frames(2)
	var suffix := view.title_suffix_label()
	assert_not_null(suffix, "the stack suffix (UI_DESIGN 5.6.1)")
	assert_eq(suffix.text, " ×5")
	assert_eq(suffix.self_modulate, UiPalette.TEXT_MUTED, "in text_muted")
	var title: Label = null
	for node: Node in view.find_children("*", "Label", true, false):
		if (node as Label).text == "Health Potion":
			title = node as Label
	assert_eq(title.self_modulate, UiPalette.rarity(1), "the name keeps its rarity colour")
	assert_eq(suffix.global_position.y, title.global_position.y, "on the title's line")
	assert_eq(suffix.global_position.x, title.global_position.x + title.size.x, "right after the name")
	var texts := PackedStringArray()
	var codes := PackedStringArray()
	for node: Node in view.find_children("*", "RichTextLabel", true, false):
		texts.append((node as RichTextLabel).get_parsed_text())
		codes.append((node as RichTextLabel).text)
	var shown := "\n".join(texts)
	assert_true(shown.contains("Attack  4 » 8  +4"), "one line: %s" % shown)
	assert_true(shown.contains("Resists: Cold 40% · Shadow [50%]"), "parts escaped one by one: %s" % shown)
	var bbcode := "\n".join(codes)
	assert_true(bbcode.contains("Attack  4 » 8  [color=%s]+4[/color]" % UiPalette.hex(UiPalette.SUCCESS)),
			"the label and values in text, the delta in success: %s" % bbcode)
	assert_true(bbcode.contains("[color=%s]Cold 40%%[/color]" % UiPalette.hex(cold)), "element colours")
	assert_true(view.inner_width >= 100, "measured from the joined parts")
