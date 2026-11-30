extends TestCase
## The party in the dungeon's HUD (roadmap milestone 1, slice 5; UI_DESIGN 13.9-13.13; ARCHITECTURE §20.8): the
## sidebar's party frames and the rows they move down, the members' views (paperdolls that never take the camera), the
## orders menu's keys and its attack page, the map's context entries, the swap hint, F3 and the Character window's
## member pages with a member equip. The real dungeon scene on a party run.

const GUARDIAN := "m1"
const RANGER := "m2"

var _stage: PlayStage


func after_each() -> void:
	for menu: Node in _orders_menus():
		(menu as OrdersMenu).close_menu()
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _profile() -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	var guild := DB.config.guild
	profile.level = 4
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null,
			"body.elf_f", "Maelis", 3, RANGER))
	return profile


func _party_stage() -> PlayStage:
	return PlayStage.make(tree, RunFixture.SEED, false, false, false, _profile(),
			PackedStringArray([GUARDIAN, RANGER]))


func _member(uid: String) -> Entity:
	for e: Entity in _stage.run.party.members:
		if e.member_uid == uid:
			return e
	return null


func _orders_menus() -> Array[Node]:
	var out: Array[Node] = []
	var top := Overlay.top_modal()
	if top is OrdersMenu:
		out.append(top)
	return out


func test_the_frames_show_the_party_and_move_the_rows_down() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var sidebar := _stage.ctx.hud.sidebar()
	var frames := sidebar.party().frames()
	assert_eq(frames.size(), 2)
	assert_eq(sidebar.party().block_height(), 18 + 28 * 2, "Δ = 18 + 28n (UI_DESIGN 13.9)")
	assert_eq(sidebar.hotbar().position.y, Sidebar.HOTBAR_Y + 74.0)
	assert_eq(frames[0].status()["name"], "Brannoc")
	assert_eq(frames[0].chip_text(), "FOLLOW")
	assert_false(frames[0].is_low())


func test_a_solo_run_has_no_party_block() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	var sidebar := _stage.ctx.hud.sidebar()
	assert_eq(sidebar.party().block_height(), 0)
	assert_eq(sidebar.hotbar().position.y, float(Sidebar.HOTBAR_Y))


func test_members_are_paperdolls_that_never_take_the_camera() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var world := _stage.ctx.world
	for uid: String in [GUARDIAN, RANGER]:
		var view := world.view_of(_member(uid).id)
		assert_not_null(view)
		assert_true(view.is_member)
		assert_false(view.is_hero, "a member is never the hero")
		assert_true(view.uses_doll, "members are drawn as paperdolls (P4)")
		assert_true(world.bars().shows_bar(view), "a member's HP bar always shows")
	assert_eq(world.hero_view().entity_id, _stage.hero().id, "the camera follows the hero")


func test_o_then_a_slot_and_a_letter_gives_an_order() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	_stage.tap(KEY_O)
	await wait_frames(1)
	var menu := Overlay.top_modal() as OrdersMenu
	assert_not_null(menu, "O opens the orders menu")
	_stage.tap(KEY_1)
	var brannoc := _member(GUARDIAN)
	assert_eq(menu.who(), brannoc.id)
	_stage.tap(KEY_H)
	await wait_frames(1)
	assert_eq(_stage.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.HOLD)
	assert_true(_stage.ui_log.has_line("Brannoc holds."), "an order logs one line")
	assert_false(Overlay.top_modal() is OrdersMenu, "a letter closes the menu")
	assert_eq(_stage.run.turns.round_index, 0, "orders are free")
	_stage.ctx.hud.sidebar().party().refresh()
	assert_eq(_stage.ctx.hud.sidebar().party().frames()[0].chip_text(), "HOLD")
	_stage.tap(KEY_O)
	await wait_frames(1)
	_stage.tap(KEY_F)
	await wait_frames(1)
	assert_eq(_stage.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.FOLLOW, "O F: everyone follows")
	assert_true(_stage.ui_log.has_line("Everyone follows you."))


func test_attack_opens_the_target_page() -> void:
	_stage = _party_stage()
	_stage.explore_all()
	var hero := _stage.hero()
	var cell := Vector2i(-1, -1)
	for ring: int in range(2, 5):
		for d: Vector2i in Dir8.ALL8:
			var c := hero.cell + d * ring
			if _stage.run.current_floor.is_free(c) and LineOfSight.visible(_stage.run.current_floor, hero.cell, c):
				cell = c
				break
		if cell != Vector2i(-1, -1):
			break
	assert_ne(cell, Vector2i(-1, -1), "a free cell in sight")
	var goblin := _stage.spawn(&"enemy.goblin", cell)
	var menu := OrdersMenu.open_for(_stage.ctx, 0)
	menu.give(Enums.CompanionOrder.ATTACK)
	assert_true(menu.is_choosing_target())
	assert_true(menu.targets().has(goblin))
	menu.attack(menu.targets().find(goblin))
	for member: Entity in _stage.run.party.living():
		assert_eq(_stage.run.party.orders.order_of(member.id), Enums.CompanionOrder.ATTACK)
		assert_eq(_stage.run.party.orders.target_of(member.id), goblin.id)
	var entries := _stage.ctx.world_input.context_entries(goblin.cell)
	var texts: Array[String] = []
	for entry: Dictionary in entries:
		texts.append(str(entry.get("text", "")))
	assert_true(texts.has("Order: attack"), "a hostile's context menu offers the attack order")


func test_a_member_s_context_menu_and_the_swap_hint() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	var texts: Array[String] = []
	for entry: Dictionary in _stage.ctx.world_input.context_entries(brannoc.cell):
		texts.append(str(entry.get("text", "")))
	assert_true(texts.has("Swap places"))
	assert_true(texts.has("Orders…"))
	assert_eq(_stage.ctx.queries.bump_hint(brannoc.cell), RunQueries.HINT_SWAP)
	var command := _stage.ctx.world_input.command_toward(brannoc.cell)
	assert_true(command is SwapAction, "a step into a member swaps")


func test_f3_shows_the_member_s_gear_and_equips_from_the_bag() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	var dagger := DB.get_def(&"it.dagger") as ItemDef
	_stage.hero().inventory.add(dagger, 1)
	_stage.tap(KEY_F3)
	await wait_frames(2)
	var window := _stage.ctx.windows.character()
	assert_true(window.is_open())
	assert_eq(window.shown_member(), brannoc.id)
	var page := window.member_page()
	assert_true(page.visible)
	assert_eq(window.window_size, CharacterWindow.NORMAL_SIZE + Vector2(0, PartyStrip.HEIGHT + PartyStrip.GAP))
	# DECISIONS BG6 (UI_DESIGN 37.3): the Bag tab's layout: the member's slots with their icons, the hero's bag.
	var gear := page.gear_page()
	assert_true(gear.is_visible_in_tree(), "the Gear page shows")
	var worn := 0
	for slot: int in Enums.EquipSlot.values():
		if gear.equip_slot(slot) != null and gear.equip_slot(slot).has_item():
			worn += 1
	assert_eq(worn, 3, "mace, shield and leather, drawn with their icons")
	assert_eq(gear.equip_slot(Enums.EquipSlot.RIGHT_HAND).item_def, DB.get_def(&"it.mace"))
	var bag_index := _stage.hero().inventory.find_uid(_bag_uid(dagger))
	assert_true(bag_index >= 0, "the dagger in the hero's bag")
	assert_eq(gear.grid().slot(bag_index).item_def, dagger, "the bag grid shows it")
	assert_eq(gear.doll().shown_layers().size() > 0, true, "the member's doll")
	_stage.finish_replay()
	var round_before := _stage.run.turns.round_index
	gear.set_cursor(Vector2i(2 + bag_index % 5, floori(bag_index / 5.0)))
	gear.activate_cursor()
	_stage.finish_replay()
	assert_eq(_stage.run.turns.round_index, round_before + 1, "an equip costs the hero's turn")
	assert_eq(brannoc.equipment.item_in(Enums.EquipSlot.RIGHT_HAND), dagger)
	assert_true(_stage.hero().inventory.count_of(DB.get_def(&"it.mace") as ItemDef) >= 1, "the mace went to the bag")
	_stage.ctx.windows.refresh_all()
	assert_eq(gear.equip_slot(Enums.EquipSlot.RIGHT_HAND).item_def, dagger, "the slot shows the new item")
	_stage.ctx.windows.open_member(window.shown_member())
	await wait_frames(1)
	_stage.tap(KEY_BRACKETLEFT)
	await wait_frames(1)
	assert_eq(window.shown_member(), 0, "[ goes back to the hero")


func test_a_member_s_gear_comes_off_into_the_bag_for_a_turn() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var gear := _stage.ctx.windows.character().member_page().gear_page()
	var chest := brannoc.equipment.item_in(Enums.EquipSlot.CHEST)
	assert_not_null(chest)
	var entries := gear.worn_entries(Enums.EquipSlot.CHEST)
	assert_eq(entries.size(), 1)
	assert_eq(str(entries[0]["text"]), "Take off")
	assert_eq(str(entries[0]["hint"]), ItemCommands.HINT_TURN)
	_stage.finish_replay()
	var round_before := _stage.run.turns.round_index
	var count_before := _stage.hero().inventory.count_of(chest)
	assert_eq(gear.take_off(Enums.EquipSlot.CHEST, 24), "")
	_stage.finish_replay()
	assert_eq(_stage.run.turns.round_index, round_before + 1, "a take-off costs the hero's turn")
	assert_null(brannoc.equipment.item_in(Enums.EquipSlot.CHEST))
	assert_eq(_stage.hero().inventory.count_of(chest), count_before + 1)
	assert_eq(_stage.hero().inventory.stack_at(24).def, chest, "a drag onto a bag slot lands there")


func test_the_gear_page_refuses_while_the_member_stands_away() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	var dagger := DB.get_def(&"it.dagger") as ItemDef
	_stage.hero().inventory.add(dagger, 1)
	var dfloor := _stage.run.current_floor
	var far := Vector2i(-1, -1)
	for y: int in dfloor.height:
		for x: int in dfloor.width:
			var cell := Vector2i(x, y)
			if Dir8.chebyshev(cell, _stage.hero().cell) >= 3 and dfloor.is_walkable(cell) \
					and dfloor.occupancy.blocker_at(cell) == null:
				far = cell
				break
		if far.x >= 0:
			break
	assert_true(far.x >= 0, "a free cell away from the hero")
	dfloor.occupancy.move(brannoc, far)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var gear := _stage.ctx.windows.character().member_page().gear_page()
	assert_true(gear.away_shown(), "the warning box")
	var round_before := _stage.run.turns.round_index
	var reason := gear.equip(_bag_uid(dagger))
	assert_eq(reason, "Brannoc must stand next to you.")
	assert_eq(_stage.run.turns.round_index, round_before, "a refusal takes no turn")
	var payload := SlotPayload.new(SlotPayload.KIND_BAG, 0, _bag_uid(dagger), dagger)
	assert_eq(gear.equip_slot(Enums.EquipSlot.RIGHT_HAND).drop_reason(payload), "Brannoc must stand next to you.",
			"a drag shows the reason on the slot")
	assert_eq(gear.bag_entries(_stage.hero().inventory.find_uid(_bag_uid(dagger)))[0]["disabled"], true)


func test_the_gear_page_shows_the_belt_and_the_preview() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	var dagger := DB.get_def(&"it.dagger") as ItemDef
	_stage.hero().inventory.add(dagger, 1)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var gear := _stage.ctx.windows.character().member_page().gear_page()
	var belt_items := 0
	for view: SlotView in gear.belt_slots():
		if view.has_item():
			belt_items += 1
	assert_eq(belt_items, brannoc.inventory.used_slots(), "the belt's slots show what it carries")
	assert_true(Array(gear.texts()).any(func(line: String) -> bool: return line.begins_with("BELT ")),
			str(gear.texts()))
	assert_true(gear.strip_text()[0].begins_with("HP "), str(gear.strip_text()))
	gear.set_hover(SlotPayload.KIND_BAG, _stage.hero().inventory.find_uid(_bag_uid(dagger)))
	assert_eq(gear.caption_text()[0], ItemText.item_name(dagger))
	gear.set_hover(&"", -1)
	if gear.has_keyboard():
		var under := _stage.hero().inventory.stack_at(gear.cursor_bag_slot())
		assert_true(under != null and gear.caption_text()[0].begins_with(ItemText.item_name(under.def)),
				"with the keyboard the caption follows the cursor: %s" % gear.caption_text())
	else:
		assert_true(gear.caption_text()[0].begins_with("Brannoc"), str(gear.caption_text()))


func _bag_uid(def: ItemDef) -> int:
	for stack: ItemStack in _stage.hero().inventory.stacks():
		if stack.def == def:
			return stack.uid
	return 0


func test_the_member_sheet_reads_the_five_attributes() -> void:
	# UI_DESIGN 29.1: the member sheet's Stats uses the Stats tab's rows read-only: the five attributes with their
	# effects, the derived values, the resistances, and the focus line.
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var page := _stage.ctx.windows.character().member_page()
	page.show_member(brannoc.id, &"stats")
	var texts := page.texts()
	for heading: String in ["ATTRIBUTES", "DERIVED", "RESISTS"]:
		assert_true(texts.has(heading), "%s in %s" % [heading, texts])
	var vitality := StatTooltips.value_of(brannoc, DB.config.stat_vitality)
	assert_true(texts.has("Vitality %s" % UiFormat.number(vitality)), str(texts))
	assert_true(texts.has("+%s HP" % UiFormat.number(vitality * 3.0)), "Vitality's derived Max Health: %s" % texts)
	# DECISIONS UL3 as amended: the resistances one a label, each behind its element's icon.
	for part: String in ["Phys 0", "Fire 0", "Cold 0", "Ltng 0", "Pois 0", "Shad 0", "Holy 0"]:
		assert_true(texts.has(part), "%s in %s" % [part, texts])
	assert_true(Array(texts).any(func(line: String) -> bool: return line.begins_with("FOCUS ")), str(texts))


# Milestone 26 (DECISIONS MS1 to MS8; UI_DESIGN 38): the member's skill book and asking members to cast.

# Every row text of [param tip], section by section.
func _tip_lines(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section["rows"]:
			if row["kind"] == TooltipContent.ROW_PARTS:
				out.append(TooltipContent.parts_text(row["parts"]))
			else:
				out.append(str(row.get("text", "")))
	return out


# A free cell 2 to 4 cells from the hero, in its line of sight.
func _cell_in_sight() -> Vector2i:
	var hero := _stage.hero()
	for ring: int in range(2, 5):
		for d: Vector2i in Dir8.ALL8:
			var c := hero.cell + d * ring
			if _stage.run.current_floor.is_free(c) and LineOfSight.visible(_stage.run.current_floor, hero.cell, c):
				return c
	return Vector2i(-1, -1)


func test_the_skills_page_is_a_skill_book_with_icons_and_levels() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var page := _stage.ctx.windows.character().member_page()
	page.show_member(brannoc.id, &"skills")
	await wait_frames(1)
	var book := page.skill_book()
	assert_true(book.is_visible_in_tree(), "the Skills page shows the book (MS1)")
	# DECISIONS UL15 (the user's second list, 2026-11-14): the book ends above the window's footer line, so a long list
	# never runs under the hint.
	var window := _stage.ctx.windows.character()
	var footer_top := window.content.global_position.y + window.content_size().y - GameWindow.FOOTER_HEIGHT
	assert_true(book.get_global_rect().end.y <= footer_top - MemberPage.FOOTER_GAP + 0.5,
			"the book ends at %s, the footer starts at %s" % [book.get_global_rect().end.y, footer_top])
	var archetype := _stage.run.party.archetype_of(brannoc)
	assert_eq(book.entries().size(), archetype.unlocks.size(), "every skill of its archetype")
	assert_true(page.texts().has("SKILLS · BRANNOC · GUARDIAN · LEVEL 3"), str(page.texts()))
	var guard := book.row_view(0)
	assert_eq(book.entries()[0]["skill"], DB.skill(&"skill.guard"))
	assert_not_null(guard.row_icon, "with its icon")
	assert_eq(guard.trailing, "READY", "a known skill's state chip")
	assert_true(guard.summary.contains("level 1"), guard.summary)
	assert_false(guard.refused)
	var bash_index := -1
	for i: int in book.entries().size():
		if book.entries()[i]["skill"] == DB.skill(&"skill.shieldbash"):
			bash_index = i
	var bash := book.row_view(bash_index)
	assert_true(bash.refused, "not learned yet: dimmed")
	assert_eq(bash.trailing, "LEVEL 6", "the level it is learned at")
	assert_true(bash.summary.ends_with("in 3 levels"), bash.summary)
	var tip := SkillTooltips.build_member(DB.skill(&"skill.guard"), _stage.run, brannoc, archetype, 3)
	var lines := _tip_lines(tip)
	assert_true(lines.has("On its own: when 2 or more enemies stand beside it."), str(lines))
	assert_true(tip.subtitle.contains("LEVEL 1"), tip.subtitle)
	var locked := _tip_lines(SkillTooltips.build_member(DB.skill(&"skill.shieldbash"), _stage.run, brannoc, archetype,
			3))
	assert_true(locked.has("Learned at level 6 (3 levels to go)."), str(locked))


func test_enter_asks_a_member_to_cast_a_self_skill_for_free() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	var page := _stage.ctx.windows.character().member_page()
	page.show_member(brannoc.id, &"skills")
	await wait_frames(1)
	var book := page.skill_book()
	var round_before := _stage.run.turns.round_index
	book.select(0)
	book.ask_selected()
	await wait_frames(1)
	assert_eq(_stage.run.party.orders.request_of(brannoc.id).get("skill"), DB.skill(&"skill.guard"),
			"Guard asked for (MS5)")
	assert_true(_stage.ui_log.has_line("Brannoc will cast Guard."), "the request logs its line (MS8)")
	assert_eq(_stage.run.turns.round_index, round_before, "asking is free")
	assert_eq(book.row_view(0).trailing, MemberSkillBook.ASKED)
	_stage.ctx.hud.sidebar().party().refresh()
	assert_eq(_stage.ctx.hud.sidebar().party().frames()[0].chip_text(), PartyFrame.REQUEST_CHIP)
	book.request_cancelled.emit()
	await wait_frames(1)
	assert_false(_stage.run.party.orders.has_request(brannoc.id), "cancelled")
	assert_true(_stage.ui_log.has_line("Brannoc's request is cancelled."))


func test_cast_in_the_orders_menu_asks_for_a_skill_on_a_target() -> void:
	_stage = _party_stage()
	_stage.explore_all()
	var cell := _cell_in_sight()
	assert_ne(cell, Vector2i(-1, -1), "a free cell in sight")
	var goblin := _stage.spawn(&"enemy.goblin", cell)
	_stage.run.update_fov()
	await wait_frames(2)
	var maelis := _member(RANGER)
	_stage.tap(KEY_O)
	await wait_frames(1)
	var menu := Overlay.top_modal() as OrdersMenu
	assert_not_null(menu)
	_stage.tap(KEY_2)
	assert_eq(menu.who(), maelis.id)
	_stage.tap(KEY_C)
	await wait_frames(1)
	assert_eq(menu.page(), OrdersMenu.PAGE_SKILLS, "C opens the skill page (MS6)")
	assert_eq(menu.skills()[0], DB.skill(&"skill.aimedshot"), "its known skills, the archetype's first")
	assert_true(menu.skills().has(DB.skill(&"skill.shoot")), "then the bow's Shoot (MS1)")
	_stage.tap(KEY_1)
	await wait_frames(1)
	assert_eq(menu.page(), OrdersMenu.PAGE_CAST, "an aimed skill: the target page")
	assert_true(menu.targets().has(goblin))
	_stage.tap((KEY_1 + menu.targets().find(goblin)) as Key)
	await wait_frames(1)
	assert_false(Overlay.top_modal() is OrdersMenu, "asked: the menu closes")
	var request := _stage.run.party.orders.request_of(maelis.id)
	assert_eq(request.get("skill"), DB.skill(&"skill.aimedshot"))
	assert_eq(int(request.get("target", 0)), goblin.id)
	assert_true(_stage.ui_log.has_line("Maelis will cast Aimed Shot on the %s." % goblin.display_name()),
			"the request's line")


func test_cast_needs_one_member_and_esc_steps_back() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var menu := OrdersMenu.open_for(_stage.ctx, 0)
	menu.give(OrdersMenu.CAST)
	assert_eq(menu.page(), OrdersMenu.PAGE_ORDERS, "everyone chosen: Cast… waits for one member")
	menu.choose_who(1)
	menu.give(OrdersMenu.CAST)
	assert_eq(menu.page(), OrdersMenu.PAGE_SKILLS)
	_stage.tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(menu.page(), OrdersMenu.PAGE_ORDERS, "Esc steps back a page")


func test_an_open_skills_page_counts_down_with_the_replay() -> void:
	# The user's report of 2026-11-13: with the replay on, an open member Skills page kept "READY IN 2" round after
	# round until its tab changed: nothing of the hero's changed, so the windows were never refreshed.
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _member(GUARDIAN)
	_stage.ctx.windows.open_member(brannoc.id)
	await wait_frames(1)
	_stage.tap(KEY_S)
	await wait_frames(1)
	var page := _stage.ctx.windows.character().member_page()
	assert_eq(page.page, &"skills", "S shows the member's Skills page")
	var guard := DB.skill(&"skill.guard")
	brannoc.skills.start_cooldown(guard, _stage.run.turns.round_index)
	_stage.ctx.windows.refresh_all()
	var row := page.skill_book().row_view(0)
	assert_eq(page.skill_book().entries()[0]["skill"], guard)
	var left := brannoc.skills.cooldown_left(guard, _stage.run.turns.round_index)
	assert_eq(row.trailing, "READY IN %d" % left)
	_stage.ctx.input.request_action(WaitAction.new())
	_stage.finish_replay()
	await wait_frames(2)
	assert_eq(row.trailing, "READY IN %d" % (left - 1), "a round later the chip counts down, the window still open")
