extends TestCase
## Item facets: the tooltip lines of describe() (UI_DESIGN 5.5, 5.6.1) and the data accessors the tooltip builders
## and Equipment read (items spec §2.9-2.15), for the shipped items.


func _lines(id: StringName) -> PackedStringArray:
	return ItemUse.describe_item(ItemsFixture.item(id))


func test_the_fire_staff_lists_its_grants() -> void:
	var ward := DB.get_def(&"passive.goldward") as PassiveDef
	# Milestone 22 step 5 (DECISIONS LV22): a staff's Spell Power is its quality's Attack (a Rare's 3 at Basic).
	assert_eq(_lines(&"item.firestaff"), PackedStringArray([
		"+3 Intellect",
		"Spell Power +3",
		"Grants: Fireball",
		"  8 Fire in a 3×3 blast · range 6 · 5 MP",
		"Passive: Gold Fire Ward",
		"  " + ward.description,
	]))


func test_a_weapon_lists_its_basic_attack() -> void:
	# Milestone 22 step 4 (DECISIONS LV16): every striking weapon grants its Basic Attack (medium: 3).
	assert_eq(_lines(&"item.sword"), PackedStringArray(["+3 Attack", "Basic attack: Sword Strike",
		"  6 Slashing · crit 5%"]))
	assert_eq(_lines(&"it.longsword"), PackedStringArray([
		"+3 Attack", "Basic attack: Sword Strike", "  6 Slashing · crit 5%"]))


func test_stat_grants_read_as_modifiers() -> void:
	var stat_def := DB.get_def(&"stat.str") as StatDef
	assert_eq(EquippableFacet.stat_grant_text(ItemsFixture.make_grant(stat_def, 4.0)), "+4 Strength")
	assert_eq(EquippableFacet.stat_grant_text(ItemsFixture.make_grant(stat_def, -1.0)), "-1 Strength")
	assert_eq(EquippableFacet.stat_grant_text(ItemsFixture.make_grant(stat_def, 0.2, Enums.StatModType.PERCENT_ADD)),
			"+20% Strength")
	assert_eq(EquippableFacet.stat_grant_text(ItemsFixture.make_grant(stat_def, 0.5, Enums.StatModType.PERCENT_MULT)),
			"×1.5 Strength")
	assert_eq(_lines(&"item.armor"), PackedStringArray(["+20% Strength", "+10% Dexterity", "Armour +1"]))
	# Milestone 17 step 2 (AT16): Armour by weight, an Evasion penalty instead of -1 Dexterity (UI_DESIGN 29.3).
	assert_eq(_lines(&"it.plate"), PackedStringArray(["+9 Max Health", "Armour +4", "Evasion -3%"]))


func test_use_lines_name_the_verb_and_the_item_cost() -> void:
	assert_eq(_lines(&"item.healthpotion"), PackedStringArray(["Drink: heals 30% HP"]))
	assert_eq(_lines(&"it.bread"), PackedStringArray(["Eat: heals 5 HP"]))
	assert_eq(_lines(&"item.scrollfireball"), PackedStringArray([
		"Read: casts Fireball · uses up the scroll · no mana · no cooldown"]))
	assert_eq(_lines(&"it.scrollfrost"), PackedStringArray([
		"Read: casts Frost Bolt · uses up the scroll · no mana · no cooldown"]))
	assert_eq(_lines(&"item.wandfireball"), PackedStringArray(["Apply: casts Fireball · 5 MP · no cooldown"]),
			"the mana facet adds no second line")
	assert_eq(_lines(&"it.tomefrost"), PackedStringArray(["Read: teaches Frost Bolt"]))
	assert_eq(_lines(&"item.respec"), PackedStringArray(["Drink: refunds every allocated attribute point"]))


func test_a_heal_that_costs_mana_shows_its_cost() -> void:
	var usable := UsableFacet.new()
	usable.use_skill = ItemsFixture.skill(&"skill.potionheal")
	usable.consume_on_use = false
	var cost := ManaCostFacet.new()
	cost.cost = 4
	var facets: Array[ItemFacet] = [usable, cost]
	var rod := ItemsFixture.make_item("healingrod", facets)
	assert_eq(ItemUse.verb(rod), "Apply")
	assert_eq(ItemUse.describe_item(rod), PackedStringArray(["Apply: heals 30% HP · 4 MP"]),
			"the item's own cost is on the line (G11)")


func test_items_without_facet_lines_get_their_kind_line() -> void:
	assert_eq(_lines(&"item.gold"), PackedStringArray(["Currency: the Gold Fire Ward spends 1 per fire hit it stops."]))
	assert_eq(_lines(&"it.gem"), PackedStringArray(["Valuable."]))
	assert_eq(ItemUse.describe_item(null), PackedStringArray())


func test_a_mana_cost_has_a_line_only_when_described_alone() -> void:
	var cost := ManaCostFacet.new()
	cost.cost = 5
	assert_eq(cost.describe(null), PackedStringArray(["Costs 5 MP per use"]))
	assert_eq(cost.describe(ItemsFixture.item(&"item.wandfireball")), PackedStringArray(), "the use line shows it")
	var free := ManaCostFacet.new()
	assert_eq(free.describe(null), PackedStringArray())


func test_a_facet_that_never_acts_prints_no_line() -> void:
	var usable := UsableFacet.new()
	usable.use_skill = ItemsFixture.skill(&"skill.potionheal")
	var teaches := TeachesSkillFacet.new()
	teaches.skill = ItemsFixture.skill(&"skill.heal")
	var gear := ItemsFixture.make_gear("charm", Enums.SlotCategory.NECKLACE)
	gear.facets.append(usable)
	gear.facets.append(teaches)
	gear.facets.append(RespecFacet.new())
	assert_eq(ItemUse.kind_of(gear), Enums.ItemUseKind.EQUIP)
	assert_eq(ItemUse.describe_item(gear), PackedStringArray(), "only the equip acts (README G8)")
	assert_eq(usable.describe(null), PackedStringArray(["Use: heals 30% HP"]), "described alone")
	assert_eq(teaches.describe(null), PackedStringArray(["Read: teaches Heal"]))


func test_slot_rules_are_human() -> void:
	assert_eq(ItemsFixture.item(&"item.sword").equippable().slot_rule(), "Right hand")
	assert_eq(ItemsFixture.item(&"it.shield").equippable().slot_rule(), "Left hand")
	assert_eq(ItemsFixture.item(&"item.firestaff").equippable().slot_rule(), "Either hand")
	assert_eq(ItemsFixture.item(&"it.ringint").equippable().slot_rule(), "Either ring slot")
	assert_eq(ItemsFixture.item(&"item.armor").equippable().slot_rule(), "Chest")
	assert_eq(EquippableFacet.category_rule(Enums.SlotCategory.TWO_HANDED), "Both hands")
	assert_eq(EquippableFacet.category_rule(99), "")


func test_equippable_accessors_skip_null_entries() -> void:
	var strike := ItemsFixture.skill(&"skill.swordbasic")
	var fireball := ItemsFixture.skill(&"skill.fireball")
	var facet := EquippableFacet.new()
	facet.granted_skills = [null, strike, fireball]
	facet.granted_stats = [null, ItemsFixture.make_grant(null, 3.0), ItemsFixture.make_grant(
			DB.get_def(&"stat.int") as StatDef, 3.0)]
	facet.granted_passives = [null]
	assert_true(facet.basic_skill() == strike)
	assert_eq(facet.active_skills(), [fireball])
	assert_eq(facet.stat_grants().size(), 1)
	assert_eq(facet.passives().size(), 0)


func test_use_helpers_read_the_facets() -> void:
	assert_eq(ItemUse.mana_cost_of(ItemsFixture.item(&"item.wandfireball")), 5)
	assert_eq(ItemUse.mana_cost_of(ItemsFixture.item(&"item.scrollfireball")), 0)
	assert_true(ItemUse.consumes(ItemsFixture.item(&"item.scrollfireball")))
	assert_false(ItemUse.consumes(ItemsFixture.item(&"item.wandfireball")))
	assert_true(ItemUse.consumes(ItemsFixture.item(&"item.bookheal")))
	assert_true(ItemUse.consumes(ItemsFixture.item(&"item.respec")))
	assert_false(ItemUse.consumes(ItemsFixture.item(&"item.sword")))
	assert_true(ItemUse.is_pure_self_heal(ItemsFixture.skill(&"skill.potionheal")))
	assert_false(ItemUse.is_pure_self_heal(ItemsFixture.skill(&"skill.fireball")))
	assert_false(ItemUse.is_pure_self_heal(ItemsFixture.skill(&"skill.guard")))
	assert_near(ItemUse.heal_amount(ItemsFixture.skill(&"skill.eat")), 5.0)
	assert_true(ItemUse.is_food(ItemsFixture.item(&"it.bread")))
	assert_false(ItemUse.is_food(ItemsFixture.item(&"item.healthpotion")))
	var usable := UsableFacet.new()
	usable.use_skill = ItemsFixture.skill(&"skill.potionheal")
	var facets: Array[ItemFacet] = [usable]
	var apple := ItemsFixture.make_item("apple", facets)
	apple.type_name = "Food"
	assert_true(ItemUse.is_food(apple), "ItemDef.type_name marks food too")
	assert_eq(ItemUse.kind_of(apple), Enums.ItemUseKind.EAT)
	assert_eq(ItemUse.verb(apple), "Eat")
	assert_true(ItemUse.use_skill_of(ItemsFixture.item(&"it.heal")) == ItemsFixture.skill(&"skill.potionheal"))
	assert_null(ItemUse.use_skill_of(ItemsFixture.item(&"item.gold")))
