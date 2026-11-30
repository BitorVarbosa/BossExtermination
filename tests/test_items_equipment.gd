extends TestCase
## Equipment (ARCHITECTURE §5.3; items spec §2.20, §3.7-3.10, §8.2 items 14-21; DECISIONS G10, G23; README C6, F17,
## G5, G7; UI_DESIGN 4.23, 6.6): slot categories and legal slots, the two-hander, grants applied and revoked exactly,
## the basic attack, max-health gear healing through the stats, moving a worn item to its other slot, the preview and
## the save records. Every grant goes to the real M6 StatsComponent (and its BoundedValue pools), PassivesComponent
## and HookRegistry and the real M7 SkillsComponent.

var _player: Entity
var _equipment: Equipment
var _changes := 0
var _sword: ItemDef
var _staff: ItemDef
var _vest: ItemDef


func before_each() -> void:
	_player = ItemsFixture.player()
	_equipment = _player.equipment
	_equipment.changed.connect(_count_change)
	_changes = 0
	_sword = ItemsFixture.item(&"item.sword")
	_staff = ItemsFixture.item(&"item.firestaff")
	_vest = ItemsFixture.item(&"item.armor")


func after_each() -> void:
	ItemsFixture.release(_player)
	_player = null
	_equipment = null


func _count_change() -> void:
	_changes += 1


func _stat(id: StringName) -> float:
	return _player.stats.value(ItemsFixture.stat_def(id))


# The WILL_TAKE handlers on [param e]'s hooks (the player when null): the Gold Ward's INTERCEPT handler.
func _ward_handlers(e: Entity = null) -> int:
	var host := e if e != null else _player
	return host.hooks.handler_count(HookRegistry.WILL_TAKE_DAMAGE)


func _two_hander(basic: SkillDef = null) -> ItemDef:
	var skills: Array[SkillDef] = []
	if basic != null:
		skills.append(basic)
	return ItemsFixture.make_gear("greataxe", Enums.SlotCategory.TWO_HANDED, skills)


func test_legal_slots_follow_the_category() -> void:
	var right: int = Enums.EquipSlot.RIGHT_HAND
	var left: int = Enums.EquipSlot.LEFT_HAND
	assert_eq(_equipment.legal_slots(_sword), [right])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.shield")), [left])
	assert_eq(_equipment.legal_slots(_staff), [right, left])
	assert_eq(_equipment.legal_slots(_two_hander()), [right, left], "a two-hander may be dropped on either hand")
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.ringstr")),
			[Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING])
	assert_eq(_equipment.legal_slots(_vest), [Enums.EquipSlot.CHEST])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.helm")), [Enums.EquipSlot.HEAD])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.cloak")), [Enums.EquipSlot.CAPE])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.amuletvig")), [Enums.EquipSlot.NECKLACE])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.gloves")), [Enums.EquipSlot.GLOVES])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"it.boots")), [Enums.EquipSlot.BOOTS])
	assert_eq(_equipment.legal_slots(ItemsFixture.item(&"item.gold")), [], "not equippable")
	assert_eq(_equipment.legal_slots(null), [])


func test_can_equip_explains_an_illegal_slot() -> void:
	assert_eq(_equipment.can_equip(ItemsFixture.item(&"it.ringstr"), Enums.EquipSlot.HEAD),
			"A ring goes in a ring slot.")
	assert_eq(_equipment.can_equip(ItemsFixture.item(&"it.shield"), Enums.EquipSlot.RIGHT_HAND),
			"A shield goes in the left hand.")
	assert_eq(_equipment.can_equip(_sword, Enums.EquipSlot.LEFT_HAND), "A weapon goes in the right hand.")
	assert_eq(_equipment.can_equip(_staff, Enums.EquipSlot.CHEST), "That goes in a hand.")
	assert_eq(_equipment.can_equip(_two_hander(), Enums.EquipSlot.HEAD), "That needs both hands.")
	assert_eq(_equipment.can_equip(ItemsFixture.item(&"it.helm"), Enums.EquipSlot.BOOTS), "That doesn't go there.")
	assert_eq(_equipment.can_equip(_vest, 12), "That doesn't go there.")
	assert_eq(_equipment.can_equip(ItemsFixture.item(&"item.gold")), "That can't be equipped.")
	assert_eq(_equipment.can_equip(null), "That can't be equipped.")
	assert_eq(_equipment.can_equip(_sword), "", "-1 = the preferred slot")
	assert_eq(_equipment.can_equip(_staff, Enums.EquipSlot.LEFT_HAND), "")
	assert_eq(_equipment.can_equip(_two_hander(), Enums.EquipSlot.LEFT_HAND), "")


func test_the_default_slot_is_the_first_free_legal_one() -> void:
	assert_eq(_equipment.target_slot(_staff), Enums.EquipSlot.RIGHT_HAND)
	_equipment.equip(_sword)
	assert_eq(_equipment.target_slot(_staff), Enums.EquipSlot.LEFT_HAND, "the right hand is taken")
	_equipment.equip(_staff)
	assert_eq(_equipment.target_slot(_staff), Enums.EquipSlot.RIGHT_HAND, "both taken: the first legal slot")
	var ring := ItemsFixture.item(&"it.ringstr")
	assert_eq(_equipment.target_slot(ring), Enums.EquipSlot.LEFT_RING)
	_equipment.equip(ring)
	assert_eq(_equipment.target_slot(ring), Enums.EquipSlot.RIGHT_RING)
	_equipment.equip(ring)
	assert_eq(_equipment.target_slot(ring), Enums.EquipSlot.LEFT_RING)
	assert_eq(_equipment.target_slot(ring, Enums.EquipSlot.RIGHT_RING), Enums.EquipSlot.RIGHT_RING)
	assert_eq(_equipment.target_slot(ring, Enums.EquipSlot.HEAD), -1, "an illegal slot has no target")


func test_equip_fills_the_slot_and_returns_the_displaced_item() -> void:
	assert_eq(_equipment.equip(_sword).size(), 0, "nothing displaced")
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == _sword)
	var dagger := ItemsFixture.item(&"it.dagger")
	var displaced := _equipment.equip(dagger, Enums.EquipSlot.RIGHT_HAND)
	assert_eq(displaced.size(), 1)
	assert_true(displaced[0] == _sword)
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == dagger)
	assert_eq(_changes, 2, "one changed per equip")


func test_an_illegal_equip_is_a_programmer_error_and_changes_nothing() -> void:
	expect_errors(1)
	assert_eq(_equipment.equip(_sword, Enums.EquipSlot.LEFT_HAND).size(), 0)
	assert_null(_equipment.item_in(Enums.EquipSlot.LEFT_HAND))
	assert_eq(_changes, 0)


func test_unequip_returns_the_item_and_an_empty_slot_gives_nothing() -> void:
	_equipment.equip(_vest)
	_changes = 0
	assert_null(_equipment.unequip(Enums.EquipSlot.HEAD))
	assert_eq(_changes, 0, "nothing to take off: no changed")
	assert_true(_equipment.unequip(Enums.EquipSlot.CHEST) == _vest)
	assert_null(_equipment.item_in(Enums.EquipSlot.CHEST))
	assert_eq(_changes, 1)
	assert_null(_equipment.unequip(42))


func test_a_two_hander_takes_both_hands_and_blocks_the_left() -> void:
	var cleave := ItemsFixture.make_skill("cleave", true)
	var axe := _two_hander(cleave)
	var shield := ItemsFixture.item(&"it.shield")
	_equipment.equip(_sword)
	_equipment.equip(shield)
	assert_eq(_equipment.displaced_by(axe), [Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND])
	var displaced := _equipment.equip(axe)
	assert_eq(displaced.size(), 2)
	assert_true(displaced[0] == _sword and displaced[1] == shield, "right hand first, then left hand")
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == axe, "held in the right hand")
	assert_null(_equipment.item_in(Enums.EquipSlot.LEFT_HAND), "reported in the slot it occupies only")
	assert_true(_equipment.blocked_by_two_hander(Enums.EquipSlot.LEFT_HAND))
	assert_false(_equipment.blocked_by_two_hander(Enums.EquipSlot.RIGHT_HAND))
	assert_eq(_equipment.holder_slot(Enums.EquipSlot.LEFT_HAND), Enums.EquipSlot.RIGHT_HAND,
			"the blocked hand stands for the two-hander")
	assert_eq(_equipment.holder_slot(Enums.EquipSlot.HEAD), Enums.EquipSlot.HEAD)
	assert_true(_player.skills.basic_attack() == cleave, "a two-hander's basic attack is granted")
	assert_eq(_equipment.to_records().size(), 1, "saved once")


func test_a_two_hander_dropped_on_the_left_hand_is_held_in_the_right() -> void:
	var axe := _two_hander()
	assert_eq(_equipment.target_slot(axe, Enums.EquipSlot.LEFT_HAND), Enums.EquipSlot.RIGHT_HAND)
	_equipment.equip(axe, Enums.EquipSlot.LEFT_HAND)
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == axe)
	assert_true(_equipment.blocked_by_two_hander(Enums.EquipSlot.LEFT_HAND))


func test_a_hand_item_displaces_a_held_two_hander() -> void:
	var cleave := ItemsFixture.make_skill("cleave", true)
	var axe := _two_hander(cleave)
	_equipment.equip(axe)
	var shield := ItemsFixture.item(&"it.shield")
	assert_eq(_equipment.target_slot(_staff), Enums.EquipSlot.RIGHT_HAND, "a blocked hand is not free")
	assert_eq(_equipment.displaced_by(shield), [Enums.EquipSlot.RIGHT_HAND])
	var displaced := _equipment.equip(shield)
	assert_eq(displaced.size(), 1)
	assert_true(displaced[0] == axe)
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_HAND) == shield)
	assert_null(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND))
	assert_false(_equipment.blocked_by_two_hander(Enums.EquipSlot.LEFT_HAND))
	assert_true(_player.skills.basic_attack() == ItemsFixture.game().loadout.default_basic, "back to Fists")
	assert_false(_player.skills.is_available(cleave), "the axe's basic was revoked")


func test_the_fire_staff_grants_fireball_intellect_and_the_gold_ward_and_revokes_them_exactly() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var ward := DB.get_def(&"passive.goldward") as PassiveDef
	_equipment.equip(_sword)
	assert_near(_stat(&"stat.int"), 5.0)
	assert_eq(_ward_handlers(), 0)
	_equipment.equip(_staff)
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_HAND) == _staff)
	assert_eq(_player.skills.available().count(fireball), 1, "Fireball is available once")
	assert_near(_stat(&"stat.int"), 8.0, 0.0001, "+3 Intellect")
	var granted := _equipment.granted_by(Enums.EquipSlot.LEFT_HAND)
	var token: int = granted["token"]
	assert_true(granted["item"] == _staff)
	assert_eq((granted["skills"] as Array).size(), 1)
	assert_eq((granted["stats"] as Array).size(), 2, "Intellect and Spell Power (milestone 17 step 2)")
	assert_eq((granted["passives"] as Array).size(), 1)
	assert_eq(_player.passives.granted(), [ward])
	assert_not_null(_player.passives.source_for(token), "granted under the item's token")
	assert_eq(_ward_handlers(), 1, "the ward's INTERCEPT handler is on the hooks")
	assert_true(_player.skills.basic_attack() == ItemsFixture.skill(&"skill.swordbasic"),
			"the staff's hand has no basic")
	assert_true(_equipment.unequip(Enums.EquipSlot.LEFT_HAND) == _staff)
	assert_false(_player.skills.is_available(fireball), "Fireball is gone")
	assert_near(_stat(&"stat.int"), 5.0, 0.0001, "Intellect back to its base")
	assert_eq(_player.passives.granted().size(), 0)
	assert_null(_player.passives.source_for(token), "the token was revoked")
	assert_eq(_ward_handlers(), 0, "and its handler removed")
	assert_eq(_player.stats.stat(ItemsFixture.stat_def(&"stat.int")).modifiers().size(), 0, "no modifier left")
	assert_eq(_equipment.granted_by(Enums.EquipSlot.LEFT_HAND), {})


func test_unequip_restores_every_stat_exactly() -> void:
	_equipment.equip(_vest)
	assert_near(_stat(&"stat.str"), 6.0, 0.0001, "5 x 1.2")
	assert_near(_stat(&"stat.dex"), 5.5, 0.0001, "5 x 1.1")
	_equipment.unequip(Enums.EquipSlot.CHEST)
	assert_near(_stat(&"stat.str"), 5.0, 0.0)
	assert_near(_stat(&"stat.dex"), 5.0, 0.0)


func test_two_copies_of_a_ring_have_separate_sources_and_tokens() -> void:
	var ring := ItemsFixture.item(&"it.ringstr")
	_equipment.equip(ring)
	_equipment.equip(ring)
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_RING) == ring)
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_RING) == ring)
	assert_near(_stat(&"stat.str"), 6.5, 0.0001, "5 x (1 + 0.15 + 0.15)")
	var left_token: int = _equipment.granted_by(Enums.EquipSlot.LEFT_RING)["token"]
	var right_token: int = _equipment.granted_by(Enums.EquipSlot.RIGHT_RING)["token"]
	assert_ne(left_token, right_token)
	_equipment.unequip(Enums.EquipSlot.LEFT_RING)
	assert_near(_stat(&"stat.str"), 5.75, 0.0001, "only that ring's modifier left")


func test_the_basic_attack_comes_from_the_right_hand_only() -> void:
	var fists := ItemsFixture.game().loadout.default_basic
	var strike := ItemsFixture.skill(&"skill.swordbasic")
	assert_true(_player.skills.basic_attack() == fists)
	_equipment.equip(_sword)
	assert_true(_player.skills.basic_attack() == strike)
	assert_true(_equipment.basic_skill() == strike)
	var off_hand_blade := ItemsFixture.make_gear("offblade", Enums.SlotCategory.EITHER_HAND, [strike])
	_equipment.equip(off_hand_blade, Enums.EquipSlot.LEFT_HAND)
	assert_eq((_equipment.granted_by(Enums.EquipSlot.LEFT_HAND)["skills"] as Array).size(), 0,
			"a left-hand basic is not granted (F17)")
	_equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	assert_true(_player.skills.is_available(strike), "unequipping it revokes nothing it did not grant")
	assert_true(_player.skills.basic_attack() == strike)
	_equipment.equip(off_hand_blade, Enums.EquipSlot.LEFT_HAND)
	_equipment.unequip(Enums.EquipSlot.RIGHT_HAND)
	assert_true(_player.skills.basic_attack() == fists, "an empty right hand falls back to Fists")
	assert_false(_player.skills.is_available(strike), "the left-hand blade never granted it")


func test_a_swap_keeps_a_skill_both_items_grant_without_churn() -> void:
	var strike := ItemsFixture.skill(&"skill.swordbasic")
	var blade := ItemsFixture.make_gear("blade", Enums.SlotCategory.MAIN_HAND, [strike])
	_equipment.equip(_sword)
	var order := _player.skills.available()
	var events := [0]
	_player.skills.available_changed.connect(func() -> void: events[0] += 1)
	_equipment.equip(blade)
	assert_eq(events[0], 0, "the skill never left the available list (no reordering, Q54)")
	assert_eq(_player.skills.available(), order)
	assert_true(_player.skills.basic_attack() == strike)
	_equipment.unequip(Enums.EquipSlot.RIGHT_HAND)
	assert_false(_player.skills.is_available(strike), "one source left, one revoke")


func test_max_health_gear_heals_through_the_stats() -> void:
	var hp := _player.stats.hp
	hp.damage(2.0)
	assert_near(hp.current, 48.0)
	_equipment.equip(ItemsFixture.item(&"it.ringmail"))
	assert_near(hp.maximum(), 58.0, 0.0001, "milestone 17 step 2: the Ring Mail's Max Health 8 beside its Armour 2")
	assert_near(hp.current, 56.0, 0.0001, "+8 max HP heals 8 (G10)")
	_equipment.unequip(Enums.EquipSlot.CHEST)
	assert_near(hp.maximum(), 50.0)
	assert_near(hp.current, 50.0, 0.0001, "a falling maximum clamps")


func test_swapping_armour_changes_health_by_the_net_difference() -> void:
	var hp := _player.stats.hp
	# Milestone 22 step 4 (DECISIONS LV16, LV19): the Leather Armour's Basic Max Health is 8, the Rare Plate's 9.
	_equipment.equip(ItemsFixture.item(&"it.leather"))
	hp.damage(hp.current - 20.0)
	assert_near(hp.current, 20.0)
	assert_near(hp.maximum(), 58.0)
	var notices := [0]
	hp.changed.connect(func() -> void: notices[0] += 1)
	_equipment.equip(ItemsFixture.item(&"it.plate"))
	assert_near(hp.maximum(), 59.0)
	assert_near(hp.current, 21.0, 0.0001, "+1 net: the old armour's -8 and the new +9 are one change")
	assert_eq(notices[0], 1, "one batched change of the pool (the run records one HP event)")


func test_moving_a_ring_to_the_free_ring_slot() -> void:
	var ring := ItemsFixture.item(&"it.ringstr")
	_equipment.equip(ring, Enums.EquipSlot.LEFT_RING)
	var strength := _stat(&"stat.str")
	_changes = 0
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING), "")
	assert_eq(_equipment.move(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING), Enums.EquipSlot.RIGHT_RING)
	assert_null(_equipment.item_in(Enums.EquipSlot.LEFT_RING))
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_RING) == ring)
	assert_near(_stat(&"stat.str"), strength, 0.0, "the grants moved with the ring")
	assert_eq(_player.stats.stat(ItemsFixture.stat_def(&"stat.str")).modifiers().size(), 1, "one modifier, not two")
	assert_eq(_changes, 1)


func test_moving_into_an_occupied_slot_swaps_the_two_items() -> void:
	var str_ring := ItemsFixture.item(&"it.ringstr")
	var hp_ring := ItemsFixture.item(&"it.ringhp")
	_equipment.equip(str_ring, Enums.EquipSlot.LEFT_RING)
	_equipment.equip(hp_ring, Enums.EquipSlot.RIGHT_RING)
	var hp := _player.stats.hp
	hp.damage(5.0)
	var current := hp.current
	var notices := [0]
	hp.changed.connect(func() -> void: notices[0] += 1)
	assert_eq(_equipment.move(Enums.EquipSlot.RIGHT_RING, Enums.EquipSlot.LEFT_RING), Enums.EquipSlot.LEFT_RING)
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_RING) == hp_ring)
	assert_true(_equipment.item_in(Enums.EquipSlot.RIGHT_RING) == str_ring)
	# 5 + Strength 5 x 1.15 (the ring's +15 %, derived: DECISIONS AT4) + Vitality 5 x 3 + the ring's 8 (AT16).
	assert_near(hp.maximum(), 58.75)
	assert_near(hp.current, current, 0.0, "a swap never heals (G10: no net change)")
	assert_eq(notices[0], 0, "the pool saw no change at all")


func test_a_move_follows_the_right_hand_basic_rule() -> void:
	var strike := ItemsFixture.skill(&"skill.swordbasic")
	var blade := ItemsFixture.make_gear("offblade", Enums.SlotCategory.EITHER_HAND, [strike])
	_equipment.equip(blade, Enums.EquipSlot.LEFT_HAND)
	assert_true(_player.skills.basic_attack() == ItemsFixture.game().loadout.default_basic)
	_equipment.move(Enums.EquipSlot.LEFT_HAND, Enums.EquipSlot.RIGHT_HAND)
	assert_true(_player.skills.basic_attack() == strike, "in the right hand its basic attack is granted")
	_equipment.move(Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND)
	assert_false(_player.skills.is_available(strike), "and revoked again in the left hand")


func test_can_move_explains_every_refusal() -> void:
	_equipment.equip(_sword)
	_equipment.equip(_staff, Enums.EquipSlot.LEFT_HAND)
	_equipment.equip(ItemsFixture.item(&"it.ringstr"))
	assert_eq(_equipment.can_move(Enums.EquipSlot.HEAD, Enums.EquipSlot.CHEST), "Nothing is equipped there.")
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.LEFT_RING), "It is already there.")
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.HEAD), "A ring goes in a ring slot.")
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_RING, -1), "That doesn't go there.")
	assert_eq(_equipment.can_move(Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND),
			"A weapon goes in the right hand.")
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_HAND, Enums.EquipSlot.RIGHT_HAND),
			"The Sword can't go in the left hand.", "a move only moves or swaps")
	_equipment.equip(ItemsFixture.item(&"it.ringstr"))
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING), "Nothing would change.",
			"two copies of one ring: a swap would waste the turn (G4)")
	_equipment.clear()
	_equipment.equip(_two_hander())
	assert_eq(_equipment.can_move(Enums.EquipSlot.LEFT_HAND, Enums.EquipSlot.RIGHT_HAND), "It is already there.",
			"a two-hander already takes both hands")
	expect_errors(1)
	assert_eq(_equipment.move(Enums.EquipSlot.HEAD, Enums.EquipSlot.CHEST), -1, "a refused move is a programmer error")


func test_preview_lists_what_an_equip_would_change() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var ward := DB.get_def(&"passive.goldward") as PassiveDef
	_equipment.equip(_sword)
	_equipment.equip(_staff)
	var shield := ItemsFixture.item(&"it.shield")
	var preview := _equipment.preview(shield)
	assert_eq(preview["slot"], Enums.EquipSlot.LEFT_HAND)
	assert_true((preview["displaced"] as Array)[0] == _staff)
	var by_id := {}
	for entry: Dictionary in preview["stats"]:
		by_id[(entry["stat"] as StatDef).id] = Vector2(entry["before"], entry["after"])
	assert_eq(by_id.get(&"stat.int"), Vector2(8, 5), "the staff's Intellect goes")
	assert_eq(by_id.get(&"stat.maxhp"), Vector2(50, 54), "the shield's Max Health comes")
	# Milestone 22 step 4 (DECISIONS LV16): the Sword now grants its Basic Attack of 3.
	assert_eq(by_id.get(&"stat.attack"), Vector2(7, 8))
	assert_eq(preview["skills_lost"], [fireball])
	assert_eq(preview["passives_lost"], [ward])
	assert_eq((preview["skills_gained"] as Array).size(), 0)
	assert_true(preview["basic_before"] == preview["basic_after"], "the right hand keeps its Sword Strike")
	assert_near(_stat(&"stat.int"), 8.0, 0.0, "a preview changes nothing")
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_HAND) == _staff)
	assert_eq(_ward_handlers(), 1)
	assert_eq(_equipment.preview(_sword, Enums.EquipSlot.HEAD), {}, "an illegal equip has no preview")


func test_preview_never_creates_a_stat() -> void:
	var odd := StatDef.new()
	odd.id = &"stat.test_odd"
	odd.display_name = "Oddness"
	odd.default_base = 2.0
	var hat := ItemsFixture.make_gear("oddhat", Enums.SlotCategory.HEAD, [], [ItemsFixture.make_grant(odd, 3.0)])
	var stat_events := [0]
	_player.stats.changed.connect(func() -> void: stat_events[0] += 1)
	var preview := _equipment.preview(hat)
	assert_false(_player.stats.has_stat(odd), "the preview did not add the stat to the host")
	assert_eq(stat_events[0], 0)
	var entry: Dictionary = (preview["stats"] as Array)[0]
	assert_near(entry["before"], 0.0, 0.0, "an absent stat reads 0 (StatsComponent.value)")
	assert_near(entry["after"], 3.0, 0.0, "the equip creates it at 0 (not its default base), plus the grant")
	_equipment.equip(hat)
	assert_near(_player.stats.value(odd), entry["after"], 0.0, "the preview told the truth")


func test_preview_of_a_weapon_names_its_basic_attack() -> void:
	var dagger := ItemsFixture.item(&"it.dagger")
	var preview := _equipment.preview(dagger)
	assert_true(preview["basic_before"] == null, "no weapon yet")
	assert_true(preview["basic_after"] == ItemsFixture.skill(&"skill.daggerbasic"))
	assert_eq(preview["skills_gained"], [ItemsFixture.skill(&"skill.daggerbasic")])


func test_preview_does_not_count_a_learned_skill_as_lost() -> void:
	var fireball := ItemsFixture.skill(&"skill.fireball")
	_equipment.equip(_staff)
	_player.skills.learn(fireball)
	var preview := _equipment.preview(_sword, Enums.EquipSlot.RIGHT_HAND)
	assert_eq((preview["skills_lost"] as Array).size(), 0, "learned for good: the staff leaving keeps it")
	assert_eq(preview["passives_lost"], [DB.get_def(&"passive.goldward")])


func test_equipment_records_round_trip_without_the_bag() -> void:
	var ring := ItemsFixture.item(&"it.ringstr")
	_equipment.equip(_sword)
	_equipment.equip(_staff)
	_equipment.equip(_vest)
	_equipment.equip(ring, Enums.EquipSlot.RIGHT_RING)
	var records := _equipment.to_records()
	var expected: Array[Dictionary] = [
		{"slot": "right_hand", "item": "item.sword"},
		{"slot": "left_hand", "item": "item.firestaff"},
		{"slot": "chest", "item": "item.armor"},
		{"slot": "right_ring", "item": "it.ringstr"}]
	assert_eq(records, expected)
	var other := ItemsFixture.player()
	var saved: Variant = JSON.parse_string(JSON.stringify(records))
	var unplaced := other.equipment.from_records(saved as Array, DB.get_def)
	assert_eq(unplaced.size(), 0)
	assert_true(other.equipment.item_in(Enums.EquipSlot.RIGHT_RING) == ring, "the ring stays in the right ring")
	assert_null(other.equipment.item_in(Enums.EquipSlot.LEFT_RING))
	assert_eq(other.inventory.used_slots(), 0, "the bag is never touched (C6)")
	assert_near(other.stats.value(ItemsFixture.stat_def(&"stat.int")), 8.0)
	assert_true(other.skills.is_available(ItemsFixture.skill(&"skill.fireball")))
	assert_true(other.skills.basic_attack() == ItemsFixture.skill(&"skill.swordbasic"))
	assert_eq(other.passives.granted().size(), 1)
	assert_eq(_ward_handlers(other), 1)
	assert_eq(other.equipment.to_records(), expected)
	ItemsFixture.release(other)


func test_from_records_returns_what_it_cannot_restore() -> void:
	var unknown := {"slot": "head", "item": "it.no_such_item"}
	var gold := {"slot": "chest", "item": "item.gold"}
	var bad_key := {"slot": "third_hand", "item": "item.sword"}
	var illegal := {"slot": "head", "item": "it.ringstr"}
	var second_chest := {"slot": "chest", "item": "it.plate"}
	var records: Array = [unknown, gold, bad_key, illegal, {"slot": "chest", "item": "item.armor"}, second_chest,
		{"slot": "left_ring", "item": "it.ringhp"}]
	var unplaced := _equipment.from_records(records, DB.get_def)
	assert_eq(unplaced.size(), 5)
	assert_true(unplaced[0] == unknown and unplaced[1] == gold and unplaced[2] == bad_key)
	assert_true(unplaced[3] == illegal and unplaced[4] == second_chest)
	assert_true(_equipment.item_in(Enums.EquipSlot.CHEST) == _vest)
	assert_true(_equipment.item_in(Enums.EquipSlot.LEFT_RING) == ItemsFixture.item(&"it.ringhp"))
	assert_eq(_changes, 1, "one changed for the whole restore")


func test_from_records_replaces_the_previous_equipment() -> void:
	_equipment.equip(_staff)
	var records: Array = [{"slot": "chest", "item": "item.armor"}]
	_equipment.from_records(records, DB.get_def)
	assert_null(_equipment.item_in(Enums.EquipSlot.RIGHT_HAND))
	assert_near(_stat(&"stat.int"), 5.0, 0.0, "the staff's grant was revoked")
	assert_eq(_player.passives.granted().size(), 0)
	assert_eq(_ward_handlers(), 0)


func test_clear_unequips_everything() -> void:
	_equipment.equip(_sword)
	_equipment.equip(_staff)
	_changes = 0
	var removed := _equipment.clear()
	assert_eq(removed.size(), 2)
	assert_eq(_equipment.equipped_slots().size(), 0)
	assert_eq(_changes, 1)
	assert_near(_stat(&"stat.int"), 5.0)
	assert_eq(_ward_handlers(), 0)
	assert_eq(_equipment.clear().size(), 0)
	assert_eq(_changes, 1)


func test_items_and_equipped_slots_list_in_slot_order() -> void:
	_equipment.equip(_vest)
	_equipment.equip(_staff, Enums.EquipSlot.LEFT_HAND)
	_equipment.equip(_sword)
	assert_eq(_equipment.equipped_slots(), [Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND,
		Enums.EquipSlot.CHEST])
	var listed := _equipment.items()
	assert_true(listed[0] == _sword and listed[1] == _staff and listed[2] == _vest)


func test_an_entity_without_components_equips_without_grants() -> void:
	var bare := Entity.new()
	var equipment := Equipment.new(bare)
	equipment.equip(_staff)
	assert_true(equipment.item_in(Enums.EquipSlot.RIGHT_HAND) == _staff)
	assert_eq((equipment.granted_by(Enums.EquipSlot.RIGHT_HAND)["stats"] as Array).size(), 0)
	assert_true(equipment.unequip(Enums.EquipSlot.RIGHT_HAND) == _staff)
	equipment.dispose()
