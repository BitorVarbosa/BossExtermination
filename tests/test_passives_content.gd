extends TestCase
## The content update's passives and property mechanics (roadmap milestone 16, step 2, slice 1; DECISIONS CU24, CU36;
## ARCHITECTURE §35.3 to §35.5; UI_DESIGN 28.2, 28.4): ResistPassive (one element or every element, revoked exactly,
## the hit and the preview agree), BrandPassive (a reaction hit on basic hits only, with the weapon's line; a
## condition's stacks; two brands both fire and never chain), GuardPassive (each hit taken, never below 0, the
## preview), RegenPassive (every N rounds through the turn system); PropertyDef's least rarity in the smith's allowed
## set, the two-stat grants, the PASSIVE copies with the tier's numbers (the template untouched), the lines and the
## properties book's tier texts; the tooltip lines; the nine properties' icons.


func _rules() -> SmithRules:
	return DB.config.smith


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


func _forge(base_id: StringName, props: Array) -> ItemDef:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(pair[0] as PropertyDef, int(pair[1]))
	return ItemForge.forge(_item(base_id), mods, _rules())


static func _resist(element: ElementDef, amount: float) -> ResistPassive:
	var passive := ResistPassive.new()
	passive.element = element
	passive.amount = amount
	return passive


# A PASSIVE property made for the test around [param template], with the tier values [param values].
static func _passive_prop(label: String, affix: PropertyDef.Affix, template: PassiveDef, values: Array,
		categories: Array = [Enums.ItemCategory.WEAPON]) -> PropertyDef:
	var prop := PropertyDef.new()
	prop.id = StringName("prop.test." + label.to_snake_case())
	prop.display_name = label
	prop.affix = affix
	prop.effect = PropertyDef.Effect.PASSIVE
	prop.passive = template
	prop.values = PackedFloat64Array(values)
	prop.categories = PackedInt32Array(categories)
	return prop


func test_a_resist_passive_adds_to_one_element_or_to_every_element() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var imp := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Imp")
	var fire := _element(&"element.fire")
	var cold := _element(&"element.cold")
	var fireproof := _resist(fire, 0.2)
	hero.passives.grant(fireproof, 9001)
	assert_near(hero.stats.resistance(fire), 0.2, 0.0001)
	assert_near(hero.stats.resistance(cold), 0.0, 0.0001, "one element only")
	var every := _resist(null, 0.1)
	hero.passives.grant(every, 9002)
	assert_near(hero.stats.resistance(fire), 0.3, 0.0001, "an every-element resistance adds to each element's own")
	assert_near(hero.stats.resistance(cold), 0.1, 0.0001)
	assert_near(hero.stats.resistance(null), 0.0, 0.0001, "an element-less hit resists nothing")
	var hp := hero.stats.hp.current
	fx.run.damage.apply(CombatFixture.hit(imp, hero, 10.0, fire))
	assert_near(hp - hero.stats.hp.current, 7.0, 0.001, "30 % of the hit resisted")
	hero.passives.revoke(9001)
	assert_near(hero.stats.resistance(fire), 0.1, 0.0001, "the revoke removes exactly its own")
	hero.passives.grant(_resist(fire, 2.0), 9003)
	assert_near(hero.stats.resistance(fire), 1.0, 0.0001, "the sum is clamped at 100 %")
	hero.passives.revoke(9003)
	hero.passives.revoke(9002)
	assert_near(hero.stats.resistance(fire), 0.0, 0.0001)
	assert_near(hero.stats.resistance(cold), 0.0, 0.0001)
	assert_eq(fireproof.line(), "Resist Fire 20%")
	assert_eq(every.line(), "Resist every element 10%")
	assert_eq(_resist(fire, -0.25).line(), "Weak to Fire 25%")
	assert_eq(fireproof.short_text(), "20%")
	hero = null
	imp = null
	fx.dispose()


func test_a_brand_passive_adds_a_reaction_to_basic_hits_with_the_weapons_line() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var goblin := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Goblin")
	var flame := BrandPassive.new()
	flame.element = _element(&"element.fire")
	var flaming := _passive_prop("Flaming", PropertyDef.Affix.PREFIX, flame, [1, 2, 3, 4, 5])
	var venom := BrandPassive.new()
	venom.condition = DB.get_def(&"cond.poisoned") as ConditionDef
	var of_venom := _passive_prop("of Venom", PropertyDef.Affix.SUFFIX, venom, [1, 1, 2, 2, 3])
	var sword := _forge(&"it.longsword", [[flaming, 3], [of_venom, 3]])
	assert_eq(sword.display_name, "Flaming Long Sword of Venom")
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(sword)
	fx.events()
	var hit := CombatFixture.hit(hero, goblin, 5.0)
	hit.is_basic = true
	fx.run.damage.apply(hit)
	assert_near(goblin.stats.hp.current, 92.0, 0.001, "the hit, then tier 3's +3 Fire")
	assert_eq(goblin.conditions.stacks_of(venom.condition), 2,
		"the suffix adds its tier's stacks once: the brand's own hit never fires another brand")
	var lines := CombatFixture.log_texts(fx.events())
	assert_true(lines.has("Your Flaming Long Sword of Venom burns the Goblin for 3."), str(lines))
	var spell := CombatFixture.hit(hero, goblin, 5.0)
	fx.run.damage.apply(spell)
	assert_near(goblin.stats.hp.current, 87.0, 0.001, "a spell is not a basic hit: no brand")
	hero.equipment.unequip(Enums.EquipSlot.RIGHT_HAND)
	var after := CombatFixture.hit(hero, goblin, 5.0)
	after.is_basic = true
	fx.run.damage.apply(after)
	assert_near(goblin.stats.hp.current, 82.0, 0.001, "unequipped: no brand")
	assert_eq(flaming.line(3), "Hits burn +3 Fire")
	assert_eq(of_venom.line(1), "Hits poison")
	assert_eq(of_venom.line(5), "Hits poison x3")
	assert_eq(flaming.amount_text(4), "+4")
	assert_eq(of_venom.amount_text(5), "x3")
	assert_eq(flame.amount, 0, "the template is untouched")
	hero = null
	goblin = null
	fx.dispose()


func test_a_guard_passive_cuts_every_hit_taken_and_the_preview_knows() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var ogre := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Ogre")
	var guarding := _passive_prop("Guarding", PropertyDef.Affix.PREFIX, GuardPassive.new(), [1, 2, 3, 4, 5],
		[Enums.ItemCategory.ARMOUR])
	var mail := _forge(&"it.ringmail", [[guarding, 2]])
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(mail)
	assert_near(DamageService.guard_reduction(hero), 2.0, 0.0001, "the preview's reduction includes it")
	var hp := hero.stats.hp.current
	fx.run.damage.apply(CombatFixture.hit(ogre, hero, 5.0))
	assert_near(hp - hero.stats.hp.current, 3.0, 0.001, "5 less 2")
	hp = hero.stats.hp.current
	fx.run.damage.apply(CombatFixture.hit(ogre, hero, 1.0))
	assert_near(hp - hero.stats.hp.current, 0.0, 0.001, "never below 0")
	hero.equipment.unequip(Enums.EquipSlot.CHEST)
	assert_near(DamageService.guard_reduction(hero), 0.0, 0.0001, "revoked with the item")
	assert_eq(guarding.line(2), "Hits taken -2")
	assert_eq(guarding.amount_text(3), "-3")
	hero = null
	ogre = null
	fx.dispose()


func test_a_regen_passive_heals_every_n_rounds_at_the_start_of_turn_tick() -> void:
	var fx := RunFixture.make()
	fx.open_arena(7, 7, Vector2i(3, 3))
	var hero := fx.run.player
	hero.stats.hp.damage(10.0)
	var regen := RegenPassive.new()
	regen.amount = 2
	regen.every = 3
	hero.passives.grant(regen, 9001)
	var start := hero.stats.hp.current
	assert_eq(fx.run.turns.round_index, 0)
	fx.wait_rounds(2)
	assert_near(hero.stats.hp.current, start, 0.001, "rounds 0 and 1: nothing yet")
	fx.wait_rounds(1)
	assert_near(hero.stats.hp.current, start + 2.0, 0.001, "round 2's tick heals (every 3: rounds 2, 5, ...)")
	var numbers := RunFixture.events_of(fx.last_batch(), Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 1, "one heal number")
	fx.wait_rounds(3)
	assert_near(hero.stats.hp.current, start + 4.0, 0.001, "and again at round 5")
	hero.passives.revoke(9001)
	fx.wait_rounds(3)
	assert_near(hero.stats.hp.current, start + 4.0, 0.001, "revoked: no more heals")
	assert_eq(regen.line(), "Regenerates 2 every 3 turns")
	assert_true(regen.due(2) and regen.due(5) and not regen.due(3))
	hero = null
	fx.dispose()


func test_the_least_rarity_filters_the_allowed_set() -> void:
	var common := PropertyDef.new()
	common.id = &"prop.test.common"
	common.categories = PackedInt32Array([Enums.ItemCategory.WEAPON])
	common.values = PackedFloat64Array([1, 2, 3, 4, 5])
	var rare := common.duplicate() as PropertyDef
	rare.id = &"prop.test.rare"
	rare.min_rarity = Enums.Rarity.RARE
	var rules := SmithRules.new()
	var props: Array[PropertyDef] = [common, rare]
	rules.properties = props
	var sword := _item(&"it.longsword").duplicate() as ItemDef
	for rarity: int in [Enums.Rarity.COMMON, Enums.Rarity.UNCOMMON, Enums.Rarity.RARE, Enums.Rarity.EPIC,
			Enums.Rarity.LEGENDARY]:
		sword.rarity = rarity as Enums.Rarity
		var ids := PackedStringArray()
		for prop: PropertyDef in rules.allowed(sword):
			ids.append(String(prop.id))
		var expected := ["prop.test.common"] if rarity < Enums.Rarity.RARE else ["prop.test.common", "prop.test.rare"]
		assert_eq(ids, PackedStringArray(expected), "rarity %d" % rarity)
	assert_true(rare.allows_rarity(Enums.Rarity.RARE) and not rare.allows_rarity(Enums.Rarity.UNCOMMON))
	assert_eq(LibraryText.prop_locked_line(rare), "A prefix that rolls on Rare weapons and better.")
	assert_eq(LibraryText.prop_rarity_line(rare), "Only on Rare items and better.")
	assert_eq(LibraryText.prop_rarity_line(common), "", "a Common property says nothing")


func test_a_two_stat_property_grants_both_stats() -> void:
	var game := DB.config
	var mighty := PropertyDef.new()
	mighty.id = &"prop.test.mighty"
	mighty.display_name = "Mighty"
	mighty.categories = PackedInt32Array([Enums.ItemCategory.WEAPON])
	mighty.stat = game.stat_attack
	mighty.values = PackedFloat64Array([1, 1, 2, 2, 3])
	mighty.stat_2 = game.stat_strength
	mighty.values_2 = PackedFloat64Array([1, 2, 2, 3, 4])
	var axe := _forge(&"it.axe", [[mighty, 5]])
	var grants := {}
	for grant: StatGrant in axe.equippable().granted_stats:
		grants[grant.stat.id] = float(grants.get(grant.stat.id, 0.0)) + grant.value
	var base := {}
	for grant: StatGrant in _item(&"it.axe").equippable().granted_stats:
		base[grant.stat.id] = float(base.get(grant.stat.id, 0.0)) + grant.value
	assert_near(float(grants.get(game.stat_attack.id, 0.0)) - float(base.get(game.stat_attack.id, 0.0)), 3.0, 0.001)
	assert_near(float(grants.get(game.stat_strength.id, 0.0)) - float(base.get(game.stat_strength.id, 0.0)), 4.0,
		0.001, "the second stat at its own tier value")
	assert_eq(mighty.line(5), "+3 Attack, +4 Strength")
	assert_eq(mighty.amount_text(2), "1/2")
	var lines := ItemForge.property_lines(axe, _rules())
	assert_eq(lines.size(), 1)
	assert_eq(str(lines[0]["text"]), "+3 Attack, +4 Strength")
	assert_false(bool(lines[0]["special"]), "a stat line")


func test_a_passive_property_copies_its_template_with_the_tiers_numbers() -> void:
	var fire := _element(&"element.fire")
	var template := _resist(fire, 0.0)
	var fireproof := _passive_prop("Fireproof", PropertyDef.Affix.PREFIX, template, [0.1, 0.15, 0.2, 0.3, 0.4],
		[Enums.ItemCategory.ARMOUR, Enums.ItemCategory.JEWELLERY])
	var mail := _forge(&"it.ringmail", [[fireproof, 4]])
	var copies: Array[ResistPassive] = []
	for passive: PassiveDef in mail.equippable().granted_passives:
		if passive is ResistPassive:
			copies.append(passive as ResistPassive)
	assert_eq(copies.size(), 1)
	assert_near(copies[0].amount, 0.3, 0.0001, "a fraction stays a fraction")
	assert_eq(copies[0].element, fire)
	assert_near(template.amount, 0.0, 0.0001, "the template is untouched")
	assert_eq(fireproof.line(4), "Resist Fire 30%")
	assert_eq(fireproof.amount_text(1), "10%")
	var lines := ItemForge.property_lines(mail, _rules())
	assert_eq(str(lines[0]["text"]), "Resist Fire 30%")
	assert_true(bool(lines[0]["special"]), "a passive line")
	# A second number: the regeneration's rounds between heals.
	var regen_template := RegenPassive.new()
	var regenerating := _passive_prop("Regenerating", PropertyDef.Affix.PREFIX, regen_template, [1, 1, 1, 1, 2])
	regenerating.values_2 = PackedFloat64Array([5, 5, 4, 4, 3])
	var regen := regenerating.passive_at(5) as RegenPassive
	assert_eq(regen.amount, 2)
	assert_eq(regen.every, 3)
	assert_eq(regen_template.every, 4, "the template keeps its own interval")
	assert_eq(regenerating.line(3), "Regenerates 1 every 4 turns")
	assert_eq(regenerating.amount_text(5), "2/3")
	# A percent: the damage factor of of Slaying.
	var slaying := _passive_prop("of Slaying", PropertyDef.Affix.SUFFIX, DamageFactorPassive.new(),
		[105, 110, 115, 120, 125])
	var factor := slaying.passive_at(3) as DamageFactorPassive
	assert_eq(factor.percent, 115)
	assert_eq(slaying.line(3), "Deals 15% more damage")
	assert_eq(slaying.amount_text(5), "+25%")
	assert_null(PropertyDef.new().passive_at(1), "a stat property has no passive")


func test_a_base_items_passive_line_shows_in_its_tooltip() -> void:
	var ring := _item(&"it.ringhp").duplicate() as ItemDef
	var facet := EquippableFacet.new()
	facet.category = Enums.SlotCategory.RING
	var passives: Array[PassiveDef] = [_resist(_element(&"element.cold"), 0.25)]
	facet.granted_passives = passives
	var facets: Array[ItemFacet] = [facet]
	ring.facets = facets
	var tip := ItemTooltips.build(ring, null, 1, ItemTooltips.CONTEXT_KIT)
	var rows := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section["rows"]:
			rows.append(str(row.get("text", "")))
	assert_true(rows.has("Resist Cold 25%"), str(rows))


func test_the_nine_properties_wear_their_own_glyphs() -> void:
	var seen := {}
	for prop: PropertyDef in _rules().properties:
		assert_not_null(prop.icon, "%s has its icon" % prop.id)
		if prop.icon == null:
			continue
		assert_true(prop.icon.resource_path.begins_with("res://assets/dcss/misc/brands/"), prop.icon.resource_path)
		assert_eq(prop.icon.get_width(), 32)
		assert_eq(prop.icon.get_height(), 32)
		assert_false(seen.has(prop.icon.resource_path), "%s's icon is its own" % prop.id)
		seen[prop.icon.resource_path] = prop.id
