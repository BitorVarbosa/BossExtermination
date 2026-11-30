extends RefCounted
## Phase 3 of the content generator: Gold, the Gold Fire Ward passive, the nine starting-kit items and the 33-item
## catalog in Unity's catalog order, which is the chest loot pool (content spec §4.9-4.10; items spec §2.9-2.15).
##
## Decisions applied: explicit DCSS icons that exist and never repeat between two items (README K2), a paperdoll
## layer for every wearable with a fitting DCSS doll part (P4), slot categories (G23: one-handed weapons
## MAIN_HAND, shields OFF_HAND, the Fire Staff EITHER_HAND, rings either RING slot), per-type weapon basics (C3),
## no mana facet on scrolls and 5 on the wands (G11), the Scroll of Frost casting Frost Bolt and the Tome of
## Guarding replaced by the Tome of Frost (C3), edible Stale Bread, a valuable Gemstone and a description for every
## item. Unity's no-op StackableFacet(1) on the catalog wand and tomes is dropped: their max stack is 1 either way.
##
## Every item has a type word (ItemDef.type_name, UI_DESIGN Appendix A) for the tooltip subtitle and the bag caption
## ("UNCOMMON SWORD · RIGHT HAND", "Potion · heals 15 HP"), using the words of UI_DESIGN 4.9. Descriptions are
## flavour only: the item tooltip prints the stat grants, the granted skills and passives and the use line from the
## facets (UI_DESIGN 5.6.1), so a description never repeats them and holds no digit. The Gold Fire Ward's
## description is the exception that proves the rule: the tooltip shows it as the passive's effect line.

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## One-line constructors of effects, facets and entries.
const F := preload("res://tools/content/content_factory.gd")

## The Gemstone's nominal worth in gold (DECISIONS C3: a valuable with a value).
const GEMSTONE_VALUE := 50


## Builds and saves the phase's items and passive into [param ctx]; fills [member Ctx.catalog].
static func build(ctx: Ctx) -> void:
	var gold := _item(ctx, &"item.gold", "Gold", "Currency", "item/gold/gold_pile.png", Enums.Rarity.COMMON,
		"Glittering coins stamped with the faces of forgotten kings.", [F.stackable(999)])
	gold.is_currency = true
	_save(ctx, gold)

	var ward := GoldWardPassive.new()
	ward.id = &"passive.goldward"
	ward.display_name = "Gold Fire Ward"
	ward.description = "While you carry gold, every fire hit you would take, Burn included, costs a coin instead."
	ward.icon = ctx.tex("gui/invocations/gozag_bribe_branch.png")
	ward.gold_item = gold
	ward.warded_element = ctx.element(&"element.fire")
	ctx.save_def(ward, "passives")

	_starting_kit(ctx, ward)
	_catalog(ctx)


static func _starting_kit(ctx: Ctx, ward: PassiveDef) -> void:
	var int_stat := ctx.stat(&"stat.int")
	var str_stat := ctx.stat(&"stat.str")
	var dex_stat := ctx.stat(&"stat.dex")
	var fireball := ctx.skill(&"skill.fireball")
	_wearable(ctx, &"item.sword", "Sword", "Sword", "item/weapon/ancient_sword.png",
		"player/hand_right/long_sword.png", Enums.Rarity.COMMON,
		"An old but trusty blade, its bronze worn smooth by many hands.",
		F.equippable(Enums.SlotCategory.MAIN_HAND, [ctx.skill(&"skill.swordbasic")]))
	_wearable(ctx, &"item.firestaff", "Fire Staff", "Staff", "item/staff/staff_9.png",
		"player/hand_right/staff_fancy.png", Enums.Rarity.RARE,
		"A staff of smouldering wood that is always warm to the touch.",
		F.equippable(Enums.SlotCategory.EITHER_HAND, [fireball], [F.flat(int_stat, 3.0)], [ward]))
	_save(ctx, _item(ctx, &"item.healthpotion", "Health Potion", "Potion", "item/potion/bubbly.png",
		Enums.Rarity.COMMON, "A bubbling green draught that closes wounds.",
		[F.stackable(3), F.usable(ctx.skill(&"skill.potionheal"))]))
	_save(ctx, _item(ctx, &"item.scrollfireball", "Scroll of Fireball", "Scroll", "item/scroll/scroll-red.png",
		Enums.Rarity.UNCOMMON, "A red scroll that smells of smoke and crumbles to ash once read.",
		[F.stackable(5), F.usable(fireball)]))
	_save(ctx, _item(ctx, &"item.wandfireball", "Wand of Fireball", "Wand", "item/wand/wand_silver.png",
		Enums.Rarity.RARE, "A silver wand, its tip blackened by countless blasts.",
		[F.usable(fireball, false), F.mana_cost(5)]))
	_save(ctx, _item(ctx, &"item.bookheal", "Book of Heal", "Book", "item/book/manual_1.png", Enums.Rarity.UNCOMMON,
		"A healer's manual, its margins crowded with notes.", [F.teaches(ctx.skill(&"skill.heal"))]))
	_wearable(ctx, &"item.armor", "Ironweave Vest", "Armour", "item/armor/torso/chain_mail_1.png",
		"player/body/chainmail.png", Enums.Rarity.RARE,
		"Fine mail woven from iron thread. It moves with you instead of against you.",
		F.equippable(Enums.SlotCategory.CHEST, [], [F.percent(str_stat, 0.2), F.percent(dex_stat, 0.1)]))
	_save(ctx, _item(ctx, &"item.respec", "Respec Potion", "Potion", "item/potion/magenta_new.png",
		Enums.Rarity.UNCOMMON, "A swirling magenta draught that unmakes old habits.",
		[F.stackable(3), F.respec()]))


# The 33 catalog items, appended to ctx.catalog in Unity's order (content spec §4.10.2): the loot pool index.
static func _catalog(ctx: Ctx) -> void:
	var str_stat := ctx.stat(&"stat.str")
	var dex_stat := ctx.stat(&"stat.dex")
	var int_stat := ctx.stat(&"stat.int")
	var hp := ctx.stat(&"stat.maxhp")
	var mp := ctx.stat(&"stat.maxmana")
	var atk := ctx.stat(&"stat.attack")
	var main := Enums.SlotCategory.MAIN_HAND

	# Weapons: each grants the basic attack of its type (DECISIONS C3).
	_catalog_wearable(ctx, &"it.dagger", "Iron Dagger", "Dagger", "item/weapon/dagger_new.png",
		"player/hand_right/dagger_new.png", Enums.Rarity.COMMON, "A short, keen blade made for finding weak spots.",
		F.equippable(main, [ctx.skill(&"skill.daggerbasic")], [F.flat(dex_stat, 1.0)]))
	_catalog_wearable(ctx, &"it.shortsword", "Short Sword", "Sword", "item/weapon/short_sword_1_new.png",
		"player/hand_right/short_sword.png", Enums.Rarity.COMMON, "A light, quick blade.",
		F.equippable(main, [ctx.skill(&"skill.swordbasic")], [F.flat(atk, 2.0)]))
	_catalog_wearable(ctx, &"it.longsword", "Long Sword", "Sword", "item/weapon/long_sword_1_new.png",
		"player/hand_right/broadsword.png", Enums.Rarity.UNCOMMON, "A long, well-balanced blade.",
		F.equippable(main, [ctx.skill(&"skill.swordbasic")], [F.flat(atk, 4.0)]))
	_catalog_wearable(ctx, &"it.mace", "Great Mace", "Mace", "item/weapon/mace_large_1_new.png",
		"player/hand_right/great_mace.png", Enums.Rarity.UNCOMMON, "A massive flanged mace: heavy, slow and brutal.",
		F.equippable(main, [ctx.skill(&"skill.macebasic")], [F.flat(atk, 6.0), F.flat(dex_stat, -1.0)]))
	_catalog_wearable(ctx, &"it.axe", "Battle Axe", "Axe", "item/weapon/battle_axe_1.png",
		"player/hand_right/battleaxe.png", Enums.Rarity.RARE, "A broad-bladed axe that bites deep.",
		F.equippable(main, [ctx.skill(&"skill.axebasic")], [F.flat(atk, 5.0), F.percent(str_stat, 0.1)]))
	_catalog_wearable(ctx, &"it.spear", "War Spear", "Spear", "item/weapon/spear_1.png",
		"player/hand_right/spear_1.png", Enums.Rarity.UNCOMMON, "A long ash shaft tipped with a leaf-shaped head.",
		F.equippable(main, [ctx.skill(&"skill.spearbasic")], [F.flat(atk, 4.0), F.flat(dex_stat, 1.0)]))
	_catalog_wearable(ctx, &"it.whip", "Assassin's Whip", "Whip", "item/weapon/bullwhip_new.png",
		"player/hand_right/whip_new.png", Enums.Rarity.RARE,
		"A supple whip favoured by those who strike from the shadows.",
		F.equippable(main, [ctx.skill(&"skill.whipbasic")], [F.percent(dex_stat, 0.2)]))
	_catalog_wearable(ctx, &"it.runedsword", "Runed Sword", "Sword", "item/weapon/long_sword_7.png",
		"player/hand_right/sword_twist.png", Enums.Rarity.EPIC,
		"An ancient blade etched with runes that glow in the dark.", F.equippable(main,
			[ctx.skill(&"skill.swordbasic")], [F.flat(atk, 7.0), F.percent(str_stat, 0.15), F.percent(dex_stat, 0.1)]))

	# Armour.
	var chest := Enums.SlotCategory.CHEST
	_catalog_wearable(ctx, &"it.leather", "Leather Armour", "Armour", "item/armor/torso/leather_armor_1.png",
		"player/body/leather_armor.png", Enums.Rarity.COMMON, "Supple boiled leather, light and quiet.",
		F.equippable(chest, [], [F.flat(hp, 6.0)]))
	_catalog_wearable(ctx, &"it.ringmail", "Ring Mail", "Armour", "item/armor/torso/ring_mail_1_new.png",
		"player/body/ringmail.png", Enums.Rarity.UNCOMMON, "Leather backed with rows of iron rings.",
		F.equippable(chest, [], [F.flat(hp, 12.0)]))
	_catalog_wearable(ctx, &"it.plate", "Plate Armour", "Armour", "item/armor/torso/plate_mail_1.png",
		"player/body/plate.png", Enums.Rarity.RARE,
		"Heavy steel plates: superb protection, at the cost of some agility.",
		F.equippable(chest, [], [F.flat(hp, 22.0), F.flat(dex_stat, -1.0)]))
	_catalog_wearable(ctx, &"it.robe", "Robe of Power", "Robe", "item/armor/torso/robe_art_2.png",
		"player/body/robe_purple.png", Enums.Rarity.RARE, "A starry robe that hums with arcane power.",
		F.equippable(chest, [], [F.percent(int_stat, 0.2), F.flat(mp, 10.0)]))
	_catalog_wearable(ctx, &"it.helm", "Iron Helmet", "Helmet", "item/armor/headgear/helmet_1.png",
		"player/head/iron_1.png", Enums.Rarity.COMMON, "A plain, solid iron helm.",
		F.equippable(Enums.SlotCategory.HEAD, [], [F.flat(hp, 5.0)]))
	_catalog_wearable(ctx, &"it.hat", "Wizard Hat", "Hat", "item/armor/headgear/wizard_hat_1.png",
		"player/head/wizard_purple.png", Enums.Rarity.UNCOMMON, "A tall pointed hat that seems to sharpen the mind.",
		F.equippable(Enums.SlotCategory.HEAD, [], [F.flat(int_stat, 3.0)]))
	_catalog_wearable(ctx, &"it.cloak", "Cloak of Shadows", "Cloak", "item/armor/back/cloak_2.png",
		"player/cloak/gray.png", Enums.Rarity.RARE, "A smoke-grey cloak that blurs its wearer's outline.",
		F.equippable(Enums.SlotCategory.CAPE, [], [F.percent(dex_stat, 0.15)]))
	_catalog_wearable(ctx, &"it.shield", "Tower Shield", "Shield", "item/armor/shields/large_shield_1_new.png",
		"player/hand_left/lshield_long_red.png", Enums.Rarity.UNCOMMON, "A tall shield that covers most of the body.",
		F.equippable(Enums.SlotCategory.OFF_HAND, [], [F.flat(hp, 8.0), F.flat(atk, 1.0)]))
	_catalog_wearable(ctx, &"it.gloves", "Steel Gauntlets", "Gauntlets", "item/armor/hands/gauntlet_1.png",
		"player/gloves/glove_gray.png", Enums.Rarity.UNCOMMON, "Heavy steel gauntlets that add weight to every blow.",
		F.equippable(Enums.SlotCategory.GLOVES, [], [F.flat(atk, 2.0)]))
	_catalog_wearable(ctx, &"it.boots", "Leather Boots", "Boots", "item/armor/feet/boots_1_brown_new.png",
		"player/boots/short_brown.png", Enums.Rarity.COMMON, "Sturdy boots, broken in by many miles.",
		F.equippable(Enums.SlotCategory.BOOTS, [], [F.flat(dex_stat, 1.0)]))
	_catalog_wearable(ctx, &"it.boots2", "Boots of Striding", "Boots", "item/armor/feet/boots_3_stripe_new.png",
		"player/boots/middle_gold.png", Enums.Rarity.RARE, "Light, gilded boots that lend a sure and swift step.",
		F.equippable(Enums.SlotCategory.BOOTS, [], [F.percent(dex_stat, 0.15), F.flat(hp, 4.0)]))

	# Rings and amulets (no paperdoll layer exists for jewellery).
	var ring := Enums.SlotCategory.RING
	var neck := Enums.SlotCategory.NECKLACE
	_catalog_wearable(ctx, &"it.ringstr", "Ring of Strength", "Ring", "item/ring/ring_ruby.png", "",
		Enums.Rarity.UNCOMMON, "A ruby ring that swells its wearer's muscles.",
		F.equippable(ring, [], [F.percent(str_stat, 0.15)]))
	_catalog_wearable(ctx, &"it.ringhp", "Ring of Protection", "Ring", "item/ring/ring_sapphire.png", "",
		Enums.Rarity.UNCOMMON, "A sapphire ring that hardens its wearer against harm.",
		F.equippable(ring, [], [F.flat(hp, 10.0)]))
	_catalog_wearable(ctx, &"it.ringint", "Ring of Wizardry", "Ring", "item/ring/ring_plain_green.png", "",
		Enums.Rarity.RARE, "A green band that deepens its wearer's arcane reserves.",
		F.equippable(ring, [], [F.percent(int_stat, 0.2), F.flat(mp, 8.0)]))
	_catalog_wearable(ctx, &"it.amuletvig", "Amulet of Vigour", "Amulet", "item/amulet/celtic_red.png", "",
		Enums.Rarity.RARE, "A red knotwork talisman that quickens body and hand.",
		F.equippable(neck, [], [F.percent(str_stat, 0.1), F.percent(dex_stat, 0.1)]))
	_catalog_wearable(ctx, &"it.amuletmag", "Amulet of the Magi", "Amulet", "item/amulet/cameo_blue.png", "",
		Enums.Rarity.EPIC, "A blue cameo once worn by an archmage.",
		F.equippable(neck, [], [F.percent(int_stat, 0.25), F.flat(mp, 15.0)]))

	# Consumables and valuables.
	var fireball := ctx.skill(&"skill.fireball")
	var frostbolt := ctx.skill(&"skill.frostbolt")
	_catalog_item(ctx, _item(ctx, &"it.heal", "Potion of Healing", "Potion", "item/potion/ruby_new.png",
		Enums.Rarity.COMMON, "A ruby-red draught that knits torn flesh.",
		[F.stackable(5), F.usable(ctx.skill(&"skill.potionheal"))]))
	_catalog_item(ctx, _item(ctx, &"it.scrollfire", "Scroll of Fire", "Scroll", "item/scroll/scroll-yellow.png",
		Enums.Rarity.UNCOMMON, "A scroll scrawled with smouldering glyphs.", [F.stackable(5), F.usable(fireball)]))
	_catalog_item(ctx, _item(ctx, &"it.scrollfrost", "Scroll of Frost", "Scroll", "item/scroll/scroll-blue.png",
		Enums.Rarity.UNCOMMON, "A scroll rimed with frost that never melts.", [F.stackable(5), F.usable(frostbolt)]))
	_catalog_item(ctx, _item(ctx, &"it.wandfire", "Wand of Fire", "Wand", "item/wand/wand_brass.png",
		Enums.Rarity.RARE, "A brass wand that crackles with trapped flame.",
		[F.usable(fireball, false), F.mana_cost(5)]))
	_catalog_item(ctx, _item(ctx, &"it.tomeheal", "Tome of Healing", "Book", "item/book/leather_new.png",
		Enums.Rarity.UNCOMMON, "A worn tome of restorative prayers.", [F.teaches(ctx.skill(&"skill.heal"))]))
	# DECISIONS C3: replaces the Tome of Guarding (it.tomeguard), which taught the starting skill Guard.
	_catalog_item(ctx, _item(ctx, &"it.tomefrost", "Tome of Frost", "Book", "item/book/light_blue_new.png",
		Enums.Rarity.UNCOMMON, "A tome bound in rime-crusted leather, cold to the touch.", [F.teaches(frostbolt)]))
	_catalog_item(ctx, _item(ctx, &"it.respec2", "Potion of Respec", "Potion", "item/potion/purple_red.png",
		Enums.Rarity.UNCOMMON, "A murky draught of forgetting.", [F.stackable(3), F.respec()]))
	var gem := _item(ctx, &"it.gem", "Gemstone", "Valuable", "item/misc/runes/rune_demonic_1.png", Enums.Rarity.RARE,
		"A flawless violet gem, cut by a long-dead jeweller. Useless in a fight, but worth a small fortune.",
		[F.stackable(99)])
	gem.value = GEMSTONE_VALUE
	_catalog_item(ctx, gem)
	_catalog_item(ctx, _item(ctx, &"it.bread", "Stale Bread", "Food", "item/food/bread_ration_new.png",
		Enums.Rarity.COMMON, "A hard heel of bread. It won't win any feasts.",
		[F.stackable(9), F.usable(ctx.skill(&"skill.eat"))]))


static func _item(ctx: Ctx, id: StringName, name: String, type_word: String, icon_rel: String, rarity: Enums.Rarity,
		description: String, facets: Array) -> ItemDef:
	var def := ItemDef.new()
	def.id = id
	def.display_name = name
	def.type_name = type_word
	def.icon = ctx.tex(icon_rel)
	def.rarity = rarity
	def.description = description
	def.facets.assign(facets)
	return def


static func _wearable(ctx: Ctx, id: StringName, name: String, type_word: String, icon_rel: String, doll_rel: String,
		rarity: Enums.Rarity, description: String, facet: EquippableFacet) -> ItemDef:
	var def := _item(ctx, id, name, type_word, icon_rel, rarity, description, [facet])
	if not doll_rel.is_empty():
		def.doll_texture = ctx.tex(doll_rel)
	_save(ctx, def)
	return def


static func _catalog_wearable(ctx: Ctx, id: StringName, name: String, type_word: String, icon_rel: String,
		doll_rel: String, rarity: Enums.Rarity, description: String, facet: EquippableFacet) -> void:
	ctx.catalog.append(_wearable(ctx, id, name, type_word, icon_rel, doll_rel, rarity, description, facet))


static func _catalog_item(ctx: Ctx, def: ItemDef) -> void:
	_save(ctx, def)
	ctx.catalog.append(def)


static func _save(ctx: Ctx, def: ItemDef) -> void:
	ctx.save_def(def, "items")
