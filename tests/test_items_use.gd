extends TestCase
## ItemUse.classify and the item actions (ARCHITECTURE §7.2, §7.7; items spec §3.11-3.12, §8.2 items 23-25; turns_run
## spec §2.13; DECISIONS G4, G11, G12, G18, G21, G25; UI_DESIGN 4.23, 6.6, 6.12, 8.5): every use kind and refusal, item
## cast costs, consumption from the stack that was used, books, respec, equip, unequip and moves with the bag rules,
## and the log lines. Everything runs on a headless run with the real neighbours (ItemsFixture.world): M7's
## CastValidator and CastExecutor, M6's damage pipeline, conditions, SkillPoints and Gold Ward, M5's factory and
## recorder, on an open floor with the player at (2, 2).

var _run: RunSession
var _player: Entity
var _bag: Inventory


func before_each() -> void:
	_run = ItemsFixture.world()
	_player = _run.player
	_bag = _player.inventory
	# Milestone 22 step 5 (DECISIONS LV21): the shipped wand (Fireball, circle 2) and the Tome of Frost (Frost Bolt, circle
	# 1) need Intellect 15 and 8; the player gets them as points, so these tests keep testing the uses themselves
	# (tests/test_spells_circles.gd tests the refusals). Its Max Mana is held where it was (Intellect gives 1 a point).
	var intellect := _player.stats.stat(DB.config.stat_intellect)
	var raise := 15.0 - intellect.base_value
	intellect.base_value = 15.0
	_player.stats.stat(DB.config.stat_max_mana).add_modifier(StatModifier.new(-raise))


func after_each() -> void:
	ItemsFixture.release_world(_run)
	_run = null
	_player = null
	_bag = null


func _classify(def: ItemDef, count: int = 1) -> Dictionary:
	return ItemUse.classify(_run, _player, ItemStack.new(def, count))


func _item(id: StringName) -> ItemDef:
	return ItemsFixture.item(id)


func _wounded(by: float = 10.0) -> void:
	_player.stats.hp.damage(by)


func _goblin(cell: Vector2i = Vector2i(5, 2)) -> Entity:
	return ItemsFixture.spawn_enemy(_run, &"enemy.goblin", cell)


func _events() -> Array[VisualEvent]:
	return ItemsFixture.events(_run)


func test_classify_names_the_kind_skill_and_verb_of_every_shipped_use() -> void:
	_wounded()
	var cases := [
		[&"item.sword", Enums.ItemUseKind.EQUIP, null, "Equip"],
		[&"item.bookheal", Enums.ItemUseKind.LEARN, &"skill.heal", "Read"],
		[&"item.respec", Enums.ItemUseKind.RESPEC, null, "Drink"],
		[&"item.healthpotion", Enums.ItemUseKind.CAST_SELF, &"skill.potionheal", "Drink"],
		[&"it.bread", Enums.ItemUseKind.EAT, &"skill.eat", "Eat"],
		[&"item.scrollfireball", Enums.ItemUseKind.CAST_AIMED, &"skill.fireball", "Read"],
		[&"it.scrollfrost", Enums.ItemUseKind.CAST_AIMED, &"skill.frostbolt", "Read"],
		[&"item.wandfireball", Enums.ItemUseKind.CAST_AIMED, &"skill.fireball", "Apply"],
		[&"item.gold", Enums.ItemUseKind.NONE, null, ""],
		[&"it.gem", Enums.ItemUseKind.NONE, null, ""],
	]
	for row: Array in cases:
		var info := _classify(_item(row[0]))
		assert_eq(info["kind"], row[1], "kind of %s" % row[0])
		var skill: SkillDef = info["skill"]
		if row[2] == null:
			assert_null(skill, "no skill for %s" % row[0])
		else:
			assert_true(skill != null and skill.id == row[2], "skill of %s" % row[0])
		assert_eq(info["verb"], row[3], "verb of %s" % row[0])
	assert_eq(_classify(_item(&"item.sword"))["slot"], Enums.EquipSlot.RIGHT_HAND)


func test_classify_allows_every_shipped_use_in_a_fresh_state() -> void:
	_wounded()
	assert_eq(ItemsFixture.allocate(_run, &"strength", 2), "")
	for id: StringName in [&"item.sword", &"item.bookheal", &"item.respec", &"item.healthpotion", &"it.bread",
			&"item.scrollfireball", &"item.wandfireball", &"it.tomefrost"]:
		assert_eq(_classify(_item(id))["reason"], "", "%s can be used" % id)


func test_classify_refuses_a_known_skill_and_a_respec_with_nothing_to_refund() -> void:
	_player.skills.learn(ItemsFixture.skill(&"skill.heal"))
	assert_eq(_classify(_item(&"item.bookheal"))["reason"], "You already know Heal.")
	assert_eq(_classify(_item(&"it.tomeheal"))["reason"], "You already know Heal.")
	assert_eq(_classify(_item(&"item.respec"))["reason"], "Nothing to refund.")
	_run.profile.skill_points = 4
	assert_eq(_classify(_item(&"item.respec"))["reason"], "Nothing to refund.", "unspent points are no refund")
	var no_points := ItemsFixture.run(_player)
	no_points.points = null
	assert_eq(ItemUse.classify(no_points, _player, ItemStack.new(_item(&"item.respec"), 1))["reason"],
			"Nothing to refund.")


func test_classify_refuses_healing_at_full_health() -> void:
	assert_eq(_classify(_item(&"item.healthpotion"))["reason"], "Already at full health.")
	assert_eq(_classify(_item(&"it.heal"))["reason"], "Already at full health.")
	assert_eq(_classify(_item(&"it.bread"))["reason"], "Already at full health.")
	_wounded(1.0)
	assert_eq(_classify(_item(&"item.healthpotion"))["reason"], "")


func test_a_self_heal_counts_as_one_whatever_its_heal_caster_flag() -> void:
	var targeting := TargetingProfile.new()
	targeting.mode = Enums.TargetMode.SELF
	var heal := HealEffect.new()
	heal.amount = 7.0
	heal.heal_caster = false
	var balm := SkillDef.new()
	balm.id = &"skill.test_balm"
	balm.display_name = "Balm"
	balm.targeting = targeting
	balm.effects = [heal]
	var usable := UsableFacet.new()
	usable.use_skill = balm
	var facets: Array[ItemFacet] = [usable]
	var salve := ItemsFixture.make_item("salve", facets)
	assert_true(ItemUse.is_pure_self_heal(balm), "M7's HealEffect heals the caster of a SELF skill anyway")
	assert_near(ItemUse.heal_amount(balm), 7.0, 0.0)
	assert_eq(ItemUse.verb(salve), "Drink")
	var stack := ItemsFixture.put(_bag, salve, 1, 0)
	assert_eq(UseItemAction.new(stack.uid).validate(_run, _player), "Already at full health.")
	_wounded()
	UseItemAction.new(stack.uid).execute(_run, _player)
	assert_near(_player.stats.hp.current, 47.0, 0.0, "the cast healed the caster by the amount the tooltip names")


func test_classify_refuses_a_wand_without_its_mana_but_not_a_scroll() -> void:
	_player.stats.mana.try_spend(12.0)
	assert_near(_player.stats.mana.current, 3.0)
	assert_eq(_classify(_item(&"item.wandfireball"))["reason"],
			"Not enough mana: Wand of Fireball needs 5, you have 3.")
	_player.stats.mana.try_spend(3.0)
	assert_eq(_classify(_item(&"item.scrollfireball"))["reason"], "", "a scroll costs no mana (G11)")


func test_the_mana_refusal_is_worded_like_the_skill_refusal() -> void:
	var wand := _item(&"item.wandfireball")
	_player.stats.mana.set_current(4.5)
	assert_eq(_classify(wand)["reason"], "Not enough mana: Wand of Fireball needs 5, you have 4.5.",
			"one decimal, as CastValidator prints a skill's")
	_player.stats.mana.set_current(4.96)
	assert_eq(_classify(wand)["reason"], "Not enough mana: Wand of Fireball needs 5, you have 4.9.",
			"cut, never rounded up to the cost")
	_player.stats.mana.set_current(5.0)
	assert_eq(_classify(wand)["reason"], "")


func test_classify_refuses_gold_gems_and_a_gone_stack() -> void:
	assert_eq(_classify(_item(&"item.gold"))["reason"], "Gold can't be used: it feeds the Gold Fire Ward.")
	assert_eq(_classify(_item(&"it.gem"))["reason"], "The Gemstone can't be used.")
	assert_eq(ItemUse.classify(_run, _player, null)["reason"], "That item is gone.")
	assert_eq(_classify(_item(&"item.healthpotion"), 0)["reason"], "That item is gone.")


func test_classify_follows_the_facet_precedence() -> void:
	var heal := ItemsFixture.skill(&"skill.heal")
	var usable := UsableFacet.new()
	usable.use_skill = ItemsFixture.skill(&"skill.potionheal")
	var teaches := TeachesSkillFacet.new()
	teaches.skill = heal
	var empty_book := TeachesSkillFacet.new()
	var equippable := EquippableFacet.new()
	var respec := RespecFacet.new()
	var gear_with_use: Array[ItemFacet] = [usable, equippable]
	var book_with_use: Array[ItemFacet] = [usable, teaches]
	var respec_with_use: Array[ItemFacet] = [usable, respec]
	var not_a_book: Array[ItemFacet] = [empty_book, usable]
	var nothing: Array[ItemFacet] = [UsableFacet.new()]
	assert_eq(ItemUse.kind_of(ItemsFixture.make_item("a", gear_with_use)), Enums.ItemUseKind.EQUIP)
	assert_eq(ItemUse.kind_of(ItemsFixture.make_item("b", book_with_use)), Enums.ItemUseKind.LEARN)
	assert_eq(ItemUse.kind_of(ItemsFixture.make_item("c", respec_with_use)), Enums.ItemUseKind.RESPEC)
	assert_eq(ItemUse.kind_of(ItemsFixture.make_item("d", not_a_book)), Enums.ItemUseKind.CAST_SELF,
			"a book without a skill is no book")
	assert_eq(ItemUse.kind_of(ItemsFixture.make_item("e", nothing)), Enums.ItemUseKind.NONE, "no use skill")
	assert_eq(ItemUse.kind_of(null), Enums.ItemUseKind.NONE)


func test_drinking_a_potion_heals_and_consumes_from_the_stack_that_was_used() -> void:
	_wounded()
	var potion := _item(&"item.healthpotion")
	var first := ItemsFixture.put(_bag, potion, 2, 0)
	var used := ItemsFixture.put(_bag, potion, 3, 3)
	var action := UseItemAction.new(used.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_near(_player.stats.hp.current, 50.0, 0.0, "healed to full by M7's HealEffect")
	assert_eq(used.count, 2, "one copy left the used stack (G25)")
	assert_eq(first.count, 2, "the other stack is untouched")
	assert_eq(_run.recorder.cast_depth(), 0, "every cast scope closed")
	var list := _events()
	assert_eq(ItemsFixture.logs_in(list), PackedStringArray(["You drink the Health Potion.", "You heal 10."]))
	assert_eq(ItemsFixture.count_kind(list, Enums.VisualKind.NUMBER), 1, "the +10 heal number")
	assert_eq(UseItemAction.new(used.uid).validate(_run, _player), "Already at full health.", "G12")


func test_using_the_last_copy_empties_its_slot() -> void:
	_wounded()
	var stack := ItemsFixture.put(_bag, _item(&"item.healthpotion"), 1, 4)
	var action := UseItemAction.new(stack.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_null(_bag.slots[4])
	assert_eq(action.validate(_run, _player), "That item is gone.", "the uid no longer resolves")


func test_a_scroll_is_free_needs_an_aim_and_starts_no_cooldown() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var goblin := _goblin()
	var goblin_hp := goblin.stats.hp.current
	var scroll := ItemsFixture.put(_bag, _item(&"item.scrollfireball"), 2, 0)
	var unaimed := UseItemAction.new(scroll.uid)
	assert_eq(unaimed.validate(_run, _player), "Needs a target.", "an aimed item without an aim (G18)")
	var action := UseItemAction.new(scroll.uid, CastPlan.at_entity(fireball, goblin))
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_near(_player.stats.mana.current, 15.0, 0.0, "the scroll costs no mana (G11)")
	assert_eq(_player.skills.ready_round(fireball), 0, "and starts no cooldown")
	assert_eq(scroll.count, 1, "the scroll is used up")
	assert_true(goblin.stats.hp.current < goblin_hp, "the Fireball hit")
	assert_eq(ItemsFixture.log_lines(_run)[0], "You read the Scroll of Fireball.")


func test_an_item_cast_needs_neither_the_skill_mana_nor_its_cooldown() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var goblin := _goblin()
	var scroll := ItemsFixture.put(_bag, _item(&"item.scrollfireball"), 1, 0)
	_player.stats.mana.set_current(0.0)
	_player.skills.add_available(fireball)
	_player.skills.start_cooldown(fireball, 0)
	assert_ne(CastValidator.check_ready(_run, _player, fireball), "", "a direct cast is refused")
	var action := UseItemAction.new(scroll.uid, CastPlan.at_entity(fireball, goblin))
	assert_eq(action.validate(_run, _player), "", "the scroll is not (G11)")
	action.execute(_run, _player)
	assert_near(_player.stats.mana.current, 0.0, 0.0)
	assert_null(_bag.slots[0])


func test_a_plan_for_another_skill_is_refused() -> void:
	var scroll := ItemsFixture.put(_bag, _item(&"item.scrollfireball"), 1, 0)
	var plan := CastPlan.at_entity(ItemsFixture.skill(&"skill.frostbolt"), _goblin())
	assert_eq(UseItemAction.new(scroll.uid, plan).validate(_run, _player), "The Scroll of Fireball can't cast that.")


func test_a_plan_without_a_skill_casts_the_use_skill() -> void:
	var goblin := _goblin()
	var goblin_hp := goblin.stats.hp.current
	var scroll := ItemsFixture.put(_bag, _item(&"item.scrollfireball"), 1, 0)
	var plan := CastPlan.single(null, goblin.cell)
	var action := UseItemAction.new(scroll.uid, plan)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_true(goblin.stats.hp.current < goblin_hp, "cast as a Fireball")
	assert_null(plan.skill, "the given plan is not changed")


func test_the_cast_rules_refusal_is_the_use_refusal() -> void:
	var far := _goblin(Vector2i(10, 2))
	var scroll := ItemsFixture.put(_bag, _item(&"item.scrollfireball"), 1, 0)
	var action := UseItemAction.new(scroll.uid, CastPlan.at_entity(ItemsFixture.skill(&"skill.fireball"), far))
	assert_eq(action.validate(_run, _player), "Out of range (8, max 6).", "CastValidator's own reason")
	assert_eq(scroll.count, 1)


func test_a_wand_costs_only_its_own_mana_and_is_kept() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var goblin := _goblin()
	var wand := ItemsFixture.put(_bag, _item(&"item.wandfireball"), 1, 2)
	var action := UseItemAction.new(wand.uid, CastPlan.at_entity(fireball, goblin))
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_near(_player.stats.mana.current, 10.0, 0.0, "5 mana from the wand's facet, nothing for the skill")
	assert_true(_bag.slots[2] == wand and wand.count == 1, "a wand is not consumed")
	assert_eq(_player.skills.ready_round(fireball), 0, "no cooldown (G11)")
	assert_eq(ItemsFixture.log_lines(_run)[0], "You use the Wand of Fireball.")
	_player.stats.mana.try_spend(7.0)
	assert_eq(action.validate(_run, _player), "Not enough mana: Wand of Fireball needs 5, you have 3.")


func test_eating_bread_heals_through_the_eat_skill() -> void:
	_wounded()
	var bread := ItemsFixture.put(_bag, _item(&"it.bread"), 3, 1)
	var action := UseItemAction.new(bread.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_eq(bread.count, 2)
	assert_near(_player.stats.hp.current, 45.0, 0.0, "Stale Bread heals 5 (C3)")
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You eat the Stale Bread.", "You heal 5."]))


func test_reading_a_book_learns_its_skill_once_and_consumes_it() -> void:
	var frost := ItemsFixture.skill(&"skill.frostbolt")
	var tomes := ItemsFixture.put(_bag, _item(&"it.tomefrost"), 1, 0)
	var other := ItemsFixture.put(_bag, _item(&"it.tomefrost"), 1, 1)
	var learned := [0]
	_player.skills.learned_changed.connect(func() -> void: learned[0] += 1)
	var action := UseItemAction.new(tomes.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_true(_player.skills.knows(frost))
	assert_true(_player.skills.is_available(frost))
	assert_eq(learned[0], 1, "the skill book and the profile sync hear of it")
	assert_null(_bag.slots[0], "the tome is consumed")
	var list := _events()
	assert_eq(ItemsFixture.logs_in(list), PackedStringArray(["You read the Tome of Frost.", "You learn Frost Bolt."]))
	assert_eq(list[list.size() - 1].tag, VisualEvent.TONE_PROGRESS, "learning is progress (UI_DESIGN 8.5 rule 7)")
	assert_eq(UseItemAction.new(other.uid).validate(_run, _player), "You already know Frost Bolt.")
	assert_true(_bag.slots[1] == other, "a refused book is kept (G4)")


func test_a_respec_potion_refunds_and_is_consumed_only_with_points_to_refund() -> void:
	var strength := _run.game.stat_strength
	var potion := ItemsFixture.put(_bag, _item(&"item.respec"), 2, 0)
	assert_eq(UseItemAction.new(potion.uid).validate(_run, _player), "Nothing to refund.")
	assert_eq(ItemsFixture.allocate(_run, &"strength", 3), "")
	assert_near(_player.stats.value(strength), 8.0, 0.0, "5 + 3 allocated")
	var action := UseItemAction.new(potion.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_near(_player.stats.value(strength), 5.0, 0.0, "M6's SkillPoints refunded the live stat")
	assert_eq(_run.profile.strength, 0)
	assert_eq(_run.profile.skill_points, 3)
	assert_eq(potion.count, 1)
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You drink the Respec Potion. (+3 attribute points)"]))


func test_using_gear_equips_it_into_the_default_slot() -> void:
	var sword := _item(&"item.sword")
	var dagger := _item(&"it.dagger")
	_player.equipment.equip(sword)
	var stack := ItemsFixture.put(_bag, dagger, 1, 5)
	var action := UseItemAction.new(stack.uid)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == dagger)
	assert_true(_player.skills.basic_attack() == ItemsFixture.skill(&"skill.daggerbasic"))
	assert_true(_bag.slots[5] != null and _bag.slots[5].def == sword, "the old sword took the freed slot")
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You take off the Sword and equip the Iron Dagger."]))


func test_equip_action_puts_the_item_in_the_chosen_slot() -> void:
	var staff := _item(&"item.firestaff")
	# Milestone 22 step 4 (DECISIONS LV17): the Rare staff needs Intellect 9 (5 + the Rare's 4).
	_player.stats.stat(DB.config.stat_intellect).base_value = 9.0
	var stack := ItemsFixture.put(_bag, staff, 1, 0)
	var action := EquipAction.new(stack.uid, Enums.EquipSlot.LEFT_HAND)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.LEFT_HAND) == staff)
	assert_null(_bag.slots[0])
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You equip the Fire Staff."]))


func test_equip_action_refuses_illegal_slots_and_gone_stacks() -> void:
	var stack := ItemsFixture.put(_bag, _item(&"it.ringstr"), 1, 0)
	assert_eq(EquipAction.new(stack.uid, Enums.EquipSlot.HEAD).validate(_run, _player), "A ring goes in a ring slot.")
	assert_eq(EquipAction.new(stack.uid + 1000).validate(_run, _player), "That item is gone.")
	var gold := ItemsFixture.put(_bag, _item(&"item.gold"), 3, 1)
	assert_eq(EquipAction.new(gold.uid).validate(_run, _player), "That can't be equipped.")


func test_equip_action_refuses_when_a_displaced_item_does_not_fit() -> void:
	var ring := _item(&"it.ringstr")
	var stackable_ring := ItemsFixture.make_gear("twinring", Enums.SlotCategory.RING)
	var stackable := StackableFacet.new()
	stackable.max_stack = 5
	stackable_ring.facets.append(stackable)
	_player.equipment.equip(ring)
	_player.equipment.equip(ring)
	var stack := ItemsFixture.put(_bag, stackable_ring, 2, 0)
	for i in range(1, _bag.capacity):
		ItemsFixture.put(_bag, _item(&"it.gem"), 1, i)
	var action := EquipAction.new(stack.uid, Enums.EquipSlot.LEFT_RING)
	assert_eq(action.validate(_run, _player), "Your bag is full: make room for the Ring of Strength first.",
			"one copy leaves a stack of 2, so no slot frees up for the displaced ring (G21)")
	stack.count = 1
	assert_eq(action.validate(_run, _player), "", "the last copy frees its slot for the displaced ring")
	action.execute(_run, _player)
	assert_true(_bag.slots[0] != null and _bag.slots[0].def == ring)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.LEFT_RING) == stackable_ring)


func test_unequip_action_moves_the_item_to_the_bag() -> void:
	var vest := _item(&"item.armor")
	_player.equipment.equip(vest)
	var action := UnequipAction.new(Enums.EquipSlot.CHEST)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_null(_player.equipment.item_in(Enums.EquipSlot.CHEST))
	assert_eq(_bag.count_of(vest), 1)
	assert_true(_bag.slots[0] != null and _bag.slots[0].def == vest, "the first empty slot by default")
	assert_near(_player.stats.value(_run.game.stat_strength), 5.0, 0.0, "its grants were revoked")
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You take off the Ironweave Vest."]))
	assert_eq(UnequipAction.new(Enums.EquipSlot.CHEST).validate(_run, _player), "Nothing is equipped there.")


func test_unequip_action_can_target_an_empty_bag_slot() -> void:
	var vest := _item(&"item.armor")
	var helm := _item(&"it.helm")
	_player.equipment.equip(vest)
	_player.equipment.equip(helm)
	var gem := ItemsFixture.put(_bag, _item(&"it.gem"), 1, 3)
	var into_slot := UnequipAction.new(Enums.EquipSlot.CHEST, 7)
	assert_eq(into_slot.validate(_run, _player), "")
	into_slot.execute(_run, _player)
	assert_true(_bag.slots[7] != null and _bag.slots[7].def == vest, "dragged onto bag slot 7 (UI_DESIGN 6.6)")
	var onto_item := UnequipAction.new(Enums.EquipSlot.HEAD, 3)
	assert_eq(onto_item.validate(_run, _player), "")
	onto_item.execute(_run, _player)
	assert_true(_bag.slots[3] == gem, "an occupied slot keeps its item")
	assert_true(_bag.slots[0] != null and _bag.slots[0].def == helm, "the helmet took the first empty slot")


func test_unequip_action_is_refused_with_a_full_bag() -> void:
	_player.equipment.equip(_item(&"item.armor"))
	for i in _bag.capacity:
		ItemsFixture.put(_bag, _item(&"it.gem"), 1, i)
	assert_eq(UnequipAction.new(Enums.EquipSlot.CHEST).validate(_run, _player),
			"Your bag is full: make room before taking it off.")
	assert_true(_player.equipment.item_in(Enums.EquipSlot.CHEST) != null, "nothing is dropped or destroyed (G21)")


func test_unequipping_a_blocked_hand_takes_off_the_two_hander() -> void:
	var axe := ItemsFixture.make_gear("greataxe", Enums.SlotCategory.TWO_HANDED)
	_player.equipment.equip(axe)
	var action := UnequipAction.new(Enums.EquipSlot.LEFT_HAND)
	assert_eq(action.validate(_run, _player), "")
	action.execute(_run, _player)
	assert_null(_player.equipment.item_in(Enums.EquipSlot.RIGHT_HAND))
	assert_eq(_bag.count_of(axe), 1)


func test_moving_a_worn_item_is_one_action_with_its_log_line() -> void:
	var str_ring := _item(&"it.ringstr")
	var hp_ring := _item(&"it.ringhp")
	_player.equipment.equip(str_ring, Enums.EquipSlot.LEFT_RING)
	var move := EquipAction.move_equipped(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING)
	assert_eq(move.validate(_run, _player), "")
	move.execute(_run, _player)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.RIGHT_RING) == str_ring)
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["You move the Ring of Strength to your right ring."]))
	_player.equipment.equip(hp_ring, Enums.EquipSlot.LEFT_RING)
	var swap := EquipAction.move_equipped(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING)
	assert_eq(swap.validate(_run, _player), "")
	swap.execute(_run, _player)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.LEFT_RING) == str_ring)
	assert_true(_player.equipment.item_in(Enums.EquipSlot.RIGHT_RING) == hp_ring)
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray([
		"You swap the Ring of Protection and the Ring of Strength."]))
	assert_eq(_bag.used_slots(), 0, "a move never touches the bag")


func test_a_move_is_refused_with_the_equipment_reason() -> void:
	_player.equipment.equip(_item(&"item.sword"))
	assert_eq(EquipAction.move_equipped(Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND).validate(_run, _player),
			"A weapon goes in the right hand.")
	assert_eq(EquipAction.move_equipped(Enums.EquipSlot.CHEST, Enums.EquipSlot.HEAD).validate(_run, _player),
			"Nothing is equipped there.")
	assert_eq(EquipAction.move_equipped(Enums.EquipSlot.HEAD, Enums.EquipSlot.CHEST).validate(_run, Entity.new()),
			"You can't wear equipment.")


func test_actions_refuse_an_actor_without_a_bag() -> void:
	var bare := Entity.new()
	assert_eq(UseItemAction.new(1).validate(_run, bare), "That item is gone.")
	assert_eq(EquipAction.new(1).validate(_run, bare), "That item is gone.")
	assert_eq(UnequipAction.new(0).validate(_run, bare), "You can't wear equipment.")
	assert_eq(UseItemAction.new(1).validate(_run, null), "That item is gone.")


func test_a_dead_actor_can_use_equip_or_unequip_nothing() -> void:
	_wounded()
	var potion := ItemsFixture.put(_bag, _item(&"item.healthpotion"), 1, 0)
	var sword := ItemsFixture.put(_bag, _item(&"item.sword"), 1, 1)
	_player.equipment.equip(_item(&"it.ringstr"))
	_player.equipment.equip(_item(&"item.armor"))
	_player.life = Enums.LifeState.CORPSE
	assert_eq(UseItemAction.new(potion.uid).validate(_run, _player), "You can't act now.")
	assert_eq(UseItemAction.new(sword.uid).validate(_run, _player), "You can't act now.")
	assert_eq(EquipAction.new(sword.uid).validate(_run, _player), "You can't act now.")
	assert_eq(UnequipAction.new(Enums.EquipSlot.CHEST).validate(_run, _player), "You can't act now.")
	assert_eq(EquipAction.move_equipped(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING).validate(_run, _player),
			"You can't act now.")


func test_item_actions_never_record_hp_mana_or_condition_events() -> void:
	var goblin := _goblin()
	_wounded()
	var potion := ItemsFixture.put(_bag, _item(&"item.healthpotion"), 1, 0)
	var wand := ItemsFixture.put(_bag, _item(&"item.wandfireball"), 1, 1)
	var mail := ItemsFixture.put(_bag, _item(&"it.ringmail"), 1, 2)
	UseItemAction.new(potion.uid).execute(_run, _player)
	UseItemAction.new(wand.uid, CastPlan.at_entity(ItemsFixture.skill(&"skill.fireball"), goblin)).execute(_run,
			_player)
	EquipAction.new(mail.uid).execute(_run, _player)
	UnequipAction.new(Enums.EquipSlot.CHEST).execute(_run, _player)
	var list := _events()
	assert_true(goblin.conditions.instances().size() > 0, "the Fireball burned the Goblin")
	assert_near(_player.stats.mana.current, 10.0, 0.0)
	for kind: Enums.VisualKind in [Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS]:
		assert_eq(ItemsFixture.count_kind(list, kind), 0, "M10 records %s centrally" % Enums.VisualKind.keys()[kind])


func test_the_worn_fire_staff_wards_fire_with_gold_from_the_purse() -> void:
	var fire := DB.get_def(&"element.fire") as ElementDef
	_player.purse = 2
	var staff := ItemsFixture.put(_bag, _item(&"item.firestaff"), 1, 0)
	EquipAction.new(staff.uid).execute(_run, _player)
	_events()
	var hp := _player.stats.hp.current
	_run.damage.apply(DamageRequest.make(0, _player.id, 6.0, fire))
	assert_near(_player.stats.hp.current, hp, 0.0, "the hit was warded")
	assert_eq(_player.purse, 1, "one gold left the purse (GU3)")
	assert_eq(ItemsFixture.log_lines(_run), PackedStringArray(["Your Gold Fire Ward stops the fire. (-1 Gold)"]))
	UnequipAction.new(Enums.EquipSlot.RIGHT_HAND).execute(_run, _player)
	_run.damage.apply(DamageRequest.make(0, _player.id, 6.0, fire))
	assert_near(_player.stats.hp.current, hp - 6.0, 0.0, "without the staff the fire burns")
	assert_eq(_player.purse, 1)
