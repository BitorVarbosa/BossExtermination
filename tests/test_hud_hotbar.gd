extends TestCase
## M13 hud: the hotbar (UI_DESIGN 3.5, 6.6, 7.1, 7.11; DECISIONS U4, G3, G11, G12, S8) on a real run: key labels,
## icons, costs and counts; the cooldown that follows the replayed round; No mana; Blocked (a potion at full health);
## Unavailable after taking the Fire Staff off (the binding stays); presses through the action gate with the slot as
## source; drags that bind, swap and remove (never on a cancel or a refusing slot, M4 R1) and the world drop zone; the
## Wait button; hover captions and ghosts; Queued and Active; and the auto-placement of a new skill. Wave 5: the slot
## menus' use entry follows the pre-check (NONE LEFT, UNAVAILABLE, FULL HEALTH), the hotbar menu lists every slot, and
## the slot's pre-check is the Skills tab's (SkillTooltips.precheck).

var _world: HudWorld = null


func after_each() -> void:
	if _world != null:
		_world.dispose()
	_world = null
	await wait_frames(1)


func _make() -> HudWorld:
	_world = HudWorld.make(tree, Vector2i(960, 540))
	_world.catch_up()
	return _world


func _slot(index: int) -> SlotView:
	return _world.hud.hotbar().slot_control(index)


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func test_slots_show_their_key_icon_cost_and_count() -> void:
	var world := _make()
	await wait_frames(1)
	var fireball := _slot(0)
	assert_eq(fireball.key_text, "1")
	assert_eq(fireball.item_icon, DB.skill(&"skill.fireball").icon)
	assert_eq(fireball.cost_text, "5", "the MP cost chip")
	assert_eq(fireball.drag_kind, SlotPayload.KIND_HOTBAR)
	var potion := _slot(8)
	assert_eq(potion.key_text, "9")
	assert_eq(potion.count, world.ctx.hotbar.item_count_at(8, world.run))
	assert_eq(potion.cost_text, "", "items show their count, not a cost")
	var empty := _slot(4)
	assert_false(empty.has_item())
	assert_eq(empty.drag_kind, &"", "an empty slot is not draggable")
	assert_eq(world.hud.hotbar().wait_control().text, "WAIT")
	assert_eq(world.hud.hotbar().index_of_skill(DB.skill(&"skill.guard")), 1)
	assert_eq(world.hud.hotbar().index_of_skill(DB.skill(&"skill.heal")), -1)


func test_a_cooldown_follows_the_replayed_round() -> void:
	var world := _make()
	world.open_arena(16, 9, Vector2i(3, 4))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(7, 4))
	var fireball := DB.skill(&"skill.fireball")
	var result := world.run.submit(UseSkillAction.new(fireball, CastPlan.single(fireball, goblin.cell)))
	assert_true(result.accepted, result.reason)
	assert_eq(_slot(0).cooldown_turns, 0, "the screen has not shown the cast yet")
	world.catch_up()
	assert_eq(_slot(0).cooldown_turns, 2, "C full turns of waiting (G3)")
	assert_near(_slot(0).cooldown_fraction, 1.0)
	world.fixture.wait_rounds(1)
	world.catch_up()
	assert_eq(_slot(0).cooldown_turns, 1)
	assert_near(_slot(0).cooldown_fraction, 0.5)
	world.fixture.wait_rounds(1)
	world.catch_up()
	assert_eq(_slot(0).cooldown_turns, 0, "ready again")
	assert_eq(world.hud.shown_state()["turn"], world.run.turns.round_index, "the turn counter caught up")


func test_low_mana_veils_skills_and_wands() -> void:
	var world := _make()
	world.ctx.hotbar.assign(3, HotbarModel.KIND_ITEM, "item.wandfireball")
	world.run.player.stats.mana.set_current(4.0)
	world.hud.refresh()
	assert_true(_slot(0).no_mana, "Fireball needs 5")
	assert_false(_slot(1).no_mana, "Guard needs 3")
	assert_true(_slot(3).no_mana, "the wand's own cost (G11)")
	world.run.player.stats.mana.set_current(20.0)
	world.hud.refresh()
	assert_false(_slot(0).no_mana)
	assert_false(_slot(3).no_mana)


func test_a_potion_at_full_health_is_blocked() -> void:
	var world := _make()
	assert_true(_slot(8).blocked, "Already at full health (G12)")
	world.run.player.stats.hp.damage(5.0)
	world.hud.refresh()
	assert_false(_slot(8).blocked, "a hurt hero may drink")


func test_taking_the_staff_off_leaves_fireball_unavailable_on_the_bar() -> void:
	var world := _make()
	var hero := world.run.player
	var staff_slot := -1
	for slot: int in hero.equipment.equipped_slots():
		if hero.equipment.item_in(slot) == DB.item(&"item.firestaff"):
			staff_slot = slot
	assert_true(staff_slot >= 0, "the kit wears the Fire Staff")
	var result := world.run.submit(UnequipAction.new(staff_slot))
	assert_true(result.accepted, result.reason)
	world.catch_up()
	assert_true(_slot(0).unavailable, "the skill is gone with the staff")
	assert_true(_slot(0).has_item(), "its icon stays")
	assert_eq(world.ctx.hotbar.entry(0)["id"], "skill.fireball", "the binding stays (O2)")
	var tip := _slot(0).tooltip_provider.call() as TooltipContent
	var text := TooltipContent.parts_text(tip.sections[0]["rows"]) if not tip.sections.is_empty() else ""
	assert_true(text.contains("Fire Staff is not equipped"), "the tooltip says why: " + text)
	assert_true(text.contains("Drag it off the bar, or press %s, to remove it." % UiFormat.action_text(&"item_menu")),
			"and both ways to remove it, the hotbar menu's key included: " + text)
	assert_eq(tip.placement, TooltipContent.Placement.HOTBAR)


func test_a_press_reaches_the_gate_with_the_slot_as_its_source() -> void:
	var world := _make()
	var bar := world.hud.hotbar()
	bar.activate(0)
	_slot(8).clicked.emit(false)
	bar.activate(4)
	assert_eq(world.input.requests.size(), 2, "the empty slot asks nothing of the gate")
	var cast: Dictionary = world.input.requests[0]
	assert_eq(cast["kind"], &"skill")
	assert_eq(cast["skill"], DB.skill(&"skill.fireball"))
	assert_eq(cast["source"], _slot(0), "the slot shakes on a refusal and shows Queued")
	var drink: Dictionary = world.input.requests[1]
	assert_eq(drink["kind"], &"item")
	assert_eq(drink["stack_uid"], world.ctx.hotbar.stack_uid_at(8, world.run))
	assert_eq(drink["source"], _slot(8))


func test_drags_bind_swap_and_remove_only_when_released_over_nothing() -> void:
	var world := _make()
	var model := world.ctx.hotbar
	var heal := DB.skill(&"skill.heal")
	var from_book := SlotPayload.new(SlotPayload.KIND_SKILL, 0, 0, heal)
	assert_eq(_slot(4).drop_reason(from_book), "")
	_slot(4).dropped.emit(from_book)
	assert_eq(model.entry(4)["id"], "skill.heal", "a Skills-tab row binds")
	var move := SlotPayload.new(SlotPayload.KIND_HOTBAR, 0, 0, DB.skill(&"skill.fireball"))
	_slot(4).dropped.emit(move)
	assert_eq(model.entry(4)["id"], "skill.fireball", "hotbar to hotbar swaps (O3)")
	assert_eq(model.entry(0)["id"], "skill.heal")
	var sword := SlotPayload.new(SlotPayload.KIND_BAG, 0, 0, DB.item(&"item.sword"))
	assert_eq(_slot(5).drop_reason(sword), HotbarModel.NOT_BINDABLE_REASON)
	assert_eq(_slot(5).drop_reason(SlotPayload.new(SlotPayload.KIND_EQUIP, 0, 0, DB.item(&"item.sword"))),
			"Take it off first.")
	var scroll := SlotPayload.new(SlotPayload.KIND_BAG, 3, 0, DB.item(&"item.scrollfireball"))
	_slot(5).dropped.emit(scroll)
	assert_eq(model.entry(5), {"kind": HotbarModel.KIND_ITEM, "id": "item.scrollfireball"})
	var cancelled := SlotPayload.new(SlotPayload.KIND_HOTBAR, 5, 0, DB.item(&"item.scrollfireball"))
	cancelled.cancelled = true
	_slot(5).drag_ended.emit(cancelled, false)
	assert_false(model.is_empty(5), "a cancelled drag keeps its binding (R1)")
	var refused := SlotPayload.new(SlotPayload.KIND_HOTBAR, 5, 0, DB.item(&"item.scrollfireball"))
	refused.refused_by = world.hud
	_slot(5).drag_ended.emit(refused, false)
	assert_false(model.is_empty(5), "a refusing target keeps it too")
	var accepted := SlotPayload.new(SlotPayload.KIND_HOTBAR, 5, 0, DB.item(&"item.scrollfireball"))
	_slot(5).drag_ended.emit(accepted, true)
	assert_false(model.is_empty(5), "a successful drop moved it elsewhere")
	var released := SlotPayload.new(SlotPayload.KIND_HOTBAR, 5, 0, DB.item(&"item.scrollfireball"))
	_slot(5).drag_ended.emit(released, false)
	assert_true(model.is_empty(5), "released over nothing: removed")
	var zone := world.hud.drop_zone()
	assert_eq(zone.drop_reason(SlotPayload.new(SlotPayload.KIND_HOTBAR, 4)), "", "the world zone takes bindings")
	assert_eq(zone.drop_reason(SlotPayload.new(SlotPayload.KIND_STASH, 0)), "Take it into your bag first.")
	zone.dropped.emit(SlotPayload.new(SlotPayload.KIND_HOTBAR, 4, 0, DB.skill(&"skill.fireball")), Vector2.ZERO)
	assert_true(model.is_empty(4), "dropped on the map: removed")


func test_the_wait_button_waits_and_its_menu_rests() -> void:
	var world := _make()
	var wait := world.hud.hotbar().wait_control() as Button
	wait.pressed.emit()
	assert_eq(world.world_input.performed, [&"wait"] as Array[StringName])
	assert_eq(wait.focus_mode, Control.FOCUS_NONE, "never takes the keyboard (6.1)")


func test_hovering_a_slot_names_it_and_ghosts_its_cost_or_heal() -> void:
	var world := _make()
	var sidebar := world.hud.sidebar()
	_slot(0).hovered.emit(true)
	var caption: Dictionary = sidebar.caption()
	assert_true(str(caption["text"]).contains("Fireball"), "S15 names the hovered slot: %s" % caption["text"])
	assert_true(str(caption["text"]).begins_with("1"), "with its key")
	assert_eq(sidebar.vitals().mana_bar().cost(), 5.0, "the MP cost ghost (S9)")
	_slot(0).hovered.emit(false)
	assert_eq(sidebar.vitals().mana_bar().cost(), 0.0)
	assert_eq(sidebar.caption()["variation"], &"DimLabel", "the empty hint is dim")
	world.run.player.stats.hp.damage(10.0)
	world.hud.refresh()
	_slot(8).hovered.emit(true)
	assert_true(sidebar.vitals().health_bar().gain() > 0.0, "a hovered potion previews its heal (S8)")
	assert_true(str(sidebar.caption()["text"]).contains("heals"), str(sidebar.caption()["text"]))
	_slot(8).hovered.emit(false)
	assert_eq(sidebar.vitals().health_bar().gain(), 0.0)
	_slot(4).hovered.emit(true)
	assert_true(str(sidebar.caption()["text"]).contains("empty"))


func test_queued_and_active_states_follow_the_gate_and_targeting() -> void:
	var world := _make()
	world.input.buffer_changed.emit(WaitAction.new(), _slot(1))
	assert_true(_slot(1).queued, "the buffered command's slot (6.8)")
	world.input.buffer_changed.emit(null, null)
	assert_false(_slot(1).queued)
	var scroll_uid := 0
	for stack: ItemStack in world.run.player.inventory.stacks():
		if stack.def.id == &"item.scrollfireball":
			scroll_uid = stack.uid
	world.ctx.hotbar.assign(6, HotbarModel.KIND_ITEM, "item.scrollfireball")
	world.targeting.targeting_started.emit(DB.skill(&"skill.fireball"), scroll_uid)
	assert_true(_slot(6).active, "an item cast marks the item's slot")
	assert_false(_slot(0).active)
	world.targeting.targeting_ended.emit(true)
	assert_false(_slot(6).active)


func _texts(entries: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in entries:
		out.append(str(entry.get("text", "")))
	return out


func test_slot_menus_disable_what_the_pre_check_refuses_and_the_bar_menu_lists_every_slot() -> void:
	# Wave 5 (U1, G25): an item binding with no copy left stays on the bar; its slot menu (and the hotbar menu a key
	# opens) is the keyboard's way off the bar. The use entry follows the Skills and Bag menus' rule.
	var world := _make()
	var bar := world.hud.hotbar()
	var model := world.ctx.hotbar
	var potion := model.item_at(HotbarModel.POTION_SLOT, world.run)
	assert_not_null(potion, "the kit bar holds a healing potion in slot 9")
	var fireball_menu := bar.slot_menu_entries(0)
	assert_eq(_texts(fireball_menu), PackedStringArray(["Cast", "Remove from hotbar", "Open skills"]))
	assert_false(bool(fireball_menu[0]["disabled"]), "Fireball is ready")
	assert_eq(fireball_menu[0]["hint"], Hotbar.HINT_TURN)
	var drink: Dictionary = bar.slot_menu_entries(8)[0]
	assert_eq(drink["text"], "Drink")
	assert_true(bool(drink["disabled"]), "a potion at full health (G12): disabled")
	assert_eq(drink["hint"], "FULL HEALTH")
	world.run.player.stats.hp.damage(5.0)
	drink = bar.slot_menu_entries(8)[0]
	assert_false(bool(drink["disabled"]), "a hurt hero may drink")
	assert_eq(drink["hint"], Hotbar.HINT_TURN)
	# The last potion is gone: the binding stays (G25), Unavailable, and its menu says so.
	var bag := world.run.player.inventory
	assert_true(bag.remove_def(potion, bag.count_of(potion)))
	world.hud.refresh()
	assert_true(_slot(8).unavailable)
	assert_eq(model.entry(8)["id"], String(potion.id), "the binding stays (G25)")
	drink = bar.slot_menu_entries(8)[0]
	assert_true(bool(drink["disabled"]), "nothing left to drink")
	assert_eq(drink["hint"], Hotbar.HINT_NONE_LEFT)
	assert_eq(bar.slot_state_hint(8), Hotbar.HINT_NONE_LEFT)
	# Fireball lost with the staff: Cast is disabled UNAVAILABLE.
	var hero := world.run.player
	for slot: int in hero.equipment.equipped_slots():
		if hero.equipment.item_in(slot) == DB.item(&"item.firestaff"):
			assert_true(world.run.submit(UnequipAction.new(slot)).accepted)
	world.catch_up()
	var cast: Dictionary = bar.slot_menu_entries(0)[0]
	assert_true(bool(cast["disabled"]))
	assert_eq(cast["hint"], Hotbar.HINT_UNAVAILABLE)
	assert_eq(bar.slot_state_hint(0), Hotbar.HINT_UNAVAILABLE)
	assert_eq(bar.slot_state_hint(1), "", "Guard is ready")
	# The hotbar menu: every slot with its key, name and state, each opening the slot's own menu.
	var rows := bar.bar_menu_entries()
	assert_eq(rows.size(), HotbarModel.SLOT_COUNT)
	assert_eq(rows[0]["text"], "1 · Fireball")
	assert_eq(rows[0]["hint"], Hotbar.HINT_UNAVAILABLE)
	assert_eq(rows[4]["text"], "5 · empty")
	assert_eq(rows[8]["text"], "9 · %s" % CombatText.def_name(potion))
	assert_eq(rows[8]["hint"], Hotbar.HINT_NONE_LEFT)
	for i in rows.size():
		var submenu: Array[Dictionary] = []
		submenu.assign(rows[i]["submenu"])
		assert_eq(_texts(submenu), _texts(bar.slot_menu_entries(i)), "slot %d's own menu" % (i + 1))
	assert_eq(_texts(bar.slot_menu_entries(4)), PackedStringArray(["Open skills", "Open bag"]), "an empty slot")
	var remove: Dictionary = bar.slot_menu_entries(8)[1]
	assert_eq(remove["text"], "Remove from hotbar")
	(remove["callback"] as Callable).call()
	assert_true(model.is_empty(8), "removed")
	assert_eq(world.input.requests.size(), 0, "free: nothing went to the gate")


func test_the_slot_pre_check_is_the_skills_tab_s() -> void:
	# Wave 5: the hotbar's Blocked state and the Skills tab's chip share one rule (SkillTooltips.precheck).
	var world := _make()
	var run := world.run
	assert_true(run.player.skills.learn(DB.skill(&"skill.heal")))
	var skills: Array[SkillDef] = [DB.skill(&"skill.fireball"), DB.skill(&"skill.guard"), DB.skill(&"skill.heal")]
	for skill: SkillDef in skills:
		assert_eq(Hotbar.skill_check(run, skill), SkillTooltips.precheck(skill, run), "full health: %s" % skill.id)
	assert_false(Hotbar.skill_check(run, DB.skill(&"skill.heal")).is_empty(), "a heal at full health is blocked")
	run.player.stats.mana.set_current(0.0)
	for skill: SkillDef in skills:
		assert_eq(Hotbar.skill_check(run, skill), SkillTooltips.precheck(skill, run), "no mana: %s" % skill.id)
		assert_false(Hotbar.skill_check(run, skill).is_empty(), "no mana: %s refused" % skill.id)


func test_a_new_skill_is_placed_in_the_first_empty_slot_with_a_toast() -> void:
	var world := _make()
	Overlay.clear_toasts()
	assert_true(world.run.player.skills.learn(DB.skill(&"skill.heal")))
	world.hud.refresh()
	assert_eq(world.ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.heal"), 2, "slot 3")
	assert_true(_toasts().has("Heal added to slot 3."), "%s" % [_toasts()])
	world.ctx.hotbar.clear_slot(2)
	world.hud.refresh()
	assert_true(world.ctx.hotbar.is_empty(2), "a removed skill is not placed again")
