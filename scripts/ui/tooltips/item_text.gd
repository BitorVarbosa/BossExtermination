class_name ItemText
extends RefCounted
## The words of items outside their tooltips (UI_DESIGN 4.9 summary lines, 4.19, 5.5, 5.6.1, 3.3 S15; DECISIONS C4, G11,
## G12, G23): the type word (ItemDef.type_name, else derived from the facets), the one-line summary ("Potion · heals 15
## HP", "Wand · Fireball · 5 MP"), human slot names and rules, the empty-slot hints and "Name ×N", shared by the bag
## caption, the verb prompts, the hotbar caption, the kit card and the tooltips. Every number comes from the content or
## the core (ItemUse, the facets' accessors, SkillPoints), never from a rule of its own. Works without a run
## (character creation's kit, M16). Never instantiated.

## The paperdoll's reading order (UI_DESIGN 4.9: the left column top to bottom, then the right column): the order of
## the `t` prompt's letters a-j and of the Bag tab's keyboard grid.
const PAPERDOLL_ORDER: Array[int] = [
	Enums.EquipSlot.HEAD, Enums.EquipSlot.CAPE, Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.GLOVES,
	Enums.EquipSlot.RIGHT_RING, Enums.EquipSlot.NECKLACE, Enums.EquipSlot.CHEST, Enums.EquipSlot.LEFT_HAND,
	Enums.EquipSlot.BOOTS, Enums.EquipSlot.LEFT_RING,
]

## The caption drawn inside an empty paperdoll slot (UI_DESIGN 4.9; two-word captions on two lines), by EquipSlot.
const SLOT_CAPTIONS := {
	Enums.EquipSlot.RIGHT_HAND: "RIGHT\nHAND", Enums.EquipSlot.LEFT_HAND: "LEFT\nHAND", Enums.EquipSlot.HEAD: "HEAD",
	Enums.EquipSlot.CHEST: "CHEST", Enums.EquipSlot.CAPE: "CAPE", Enums.EquipSlot.NECKLACE: "NECK",
	Enums.EquipSlot.LEFT_RING: "LEFT\nRING", Enums.EquipSlot.RIGHT_RING: "RIGHT\nRING", Enums.EquipSlot.GLOVES: "GLOVE",
	Enums.EquipSlot.BOOTS: "BOOTS",
}

## What an empty paperdoll slot accepts (UI_DESIGN 4.9, 5.6.7; G23), by EquipSlot.
const SLOT_HINTS := {
	Enums.EquipSlot.RIGHT_HAND: "Accepts one-handed weapons and staves.",
	Enums.EquipSlot.LEFT_HAND: "Accepts shields and staves.",
	Enums.EquipSlot.HEAD: "Accepts helmets and hats.",
	Enums.EquipSlot.CHEST: "Accepts body armour and robes.",
	Enums.EquipSlot.CAPE: "Accepts cloaks.",
	Enums.EquipSlot.NECKLACE: "Accepts amulets.",
	Enums.EquipSlot.LEFT_RING: "Accepts rings.",
	Enums.EquipSlot.RIGHT_RING: "Accepts rings.",
	Enums.EquipSlot.GLOVES: "Accepts gloves and gauntlets.",
	Enums.EquipSlot.BOOTS: "Accepts boots.",
}

## The widest summary line (the Bag tab's caption width, UI_DESIGN 4.9); longer lines end with "…" where they show.
const SUMMARY_WIDTH := 376


## "Sword", "Potion", "Ring"...: ItemDef.type_name, else a word derived from the facets (the equip category, a book, a
## respec potion, a wand, a potion, food or a scroll, currency, a valuable), else "Item".
static func type_word(def: ItemDef) -> String:
	if def == null:
		return ""
	if not def.type_name.is_empty():
		return def.type_name
	var equip := def.equippable()
	if equip != null:
		match equip.category:
			Enums.SlotCategory.MAIN_HAND, Enums.SlotCategory.TWO_HANDED:
				return "Weapon"
			Enums.SlotCategory.EITHER_HAND:
				return "Staff"
			Enums.SlotCategory.OFF_HAND:
				return "Shield"
			Enums.SlotCategory.HEAD:
				return "Helmet"
			Enums.SlotCategory.CHEST:
				return "Armour"
			Enums.SlotCategory.CAPE:
				return "Cloak"
			Enums.SlotCategory.NECKLACE:
				return "Amulet"
			Enums.SlotCategory.RING:
				return "Ring"
			Enums.SlotCategory.GLOVES:
				return "Gloves"
			Enums.SlotCategory.BOOTS:
				return "Boots"
	match ItemUse.kind_of(def):
		Enums.ItemUseKind.LEARN:
			return "Book"
		Enums.ItemUseKind.RESPEC:
			return "Potion"
		Enums.ItemUseKind.EAT:
			return "Food"
		Enums.ItemUseKind.OPEN:
			return "Box"
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.CAST_AIMED:
			match ItemUse.verb(def):
				"Apply":
					return "Wand"
				"Drink":
					return "Potion"
			return "Scroll"
	if def.is_currency:
		return "Currency"
	if def.category == Enums.ItemCategory.VALUABLE or (def.category == Enums.ItemCategory.NONE and def.value > 0):
		return "Valuable"
	return "Item"


## The summary line of UI_DESIGN 4.9, from the facets: "Sword · right hand · +4 Attack", "Staff · either hand · grants
## Fireball", "Ring · either ring slot · +15% Strength", "Amulet · +25% Intellect", "Potion · heals 15 HP", "Potion ·
## refunds 3 points", "Scroll · casts Fireball · no mana", "Wand · Fireball · 5 MP", "Book · teaches Heal", "Food ·
## heals 5 HP", "Currency · feeds the Gold Fire Ward", "Valuable". With a run the live parts follow the hero ("Potion ·
## nothing to refund", "Book · Heal (already known)", "Currency" while no ward is worn); [param stack_uid] names the
## bag stack (reserved: the summary depends on the item and the hero, not on the stack).
static func summary(def: ItemDef, run: RunSession = null, _stack_uid: int = 0) -> String:
	if def == null:
		return ""
	var parts := PackedStringArray([type_word(def)])
	var equip := def.equippable()
	if equip != null:
		_equip_parts(def, equip, parts)
		return UiFormat.join(parts)
	var hero: Entity = run.player if run != null else null
	match ItemUse.kind_of(def):
		Enums.ItemUseKind.LEARN:
			var taught := (def.facet(TeachesSkillFacet) as TeachesSkillFacet).skill
			if hero != null and hero.skills != null and hero.skills.knows(taught):
				parts.append("%s (already known)" % _name_of(taught))
			else:
				parts.append("teaches " + _name_of(taught))
		Enums.ItemUseKind.RESPEC:
			if run == null or run.points == null:
				parts.append("refunds allocated points")
			else:
				var refund := run.points.refundable()
				parts.append("refunds " + UiFormat.count_noun(refund, "point") if refund > 0 else "nothing to refund")
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.EAT, Enums.ItemUseKind.CAST_AIMED:
			parts.append_array(_use_parts(def))
		Enums.ItemUseKind.OPEN:
			var box := def.facet(BoxFacet) as BoxFacet
			parts.append("opens into %s" % ("an item" if box == null or box.items <= 1 else "%d items" % box.items))
		_:
			if def.is_currency:
				if run == null or _wears_ward_for(hero, def):
					parts.append("feeds the Gold Fire Ward")
	return UiFormat.join(parts)


## The human name of an equipment slot: "Right hand", "Left ring"... (DECISIONS C4); "" for an unknown slot.
static func slot_name(slot: int) -> String:
	return Enums.slot_name(slot)


## Where [param def] goes, in lower case for running text: "right hand", "either hand", "both hands", "either ring
## slot", "head"... ("" when it is not equippable). Tooltip subtitles upper-case it.
static func slot_rule(def: ItemDef) -> String:
	var equip := def.equippable() if def != null else null
	if equip == null:
		return ""
	return equip.slot_rule().to_lower()


## The empty paperdoll slot's hint: "Accepts helmets and hats." (G23); "" for an unknown slot.
static func slot_hint(slot: int) -> String:
	return str(SLOT_HINTS.get(slot, ""))


## The caption inside an empty paperdoll slot ("HEAD", "RIGHT\nHAND").
static func slot_caption(slot: int) -> String:
	return str(SLOT_CAPTIONS.get(slot, ""))


## "Health Potion ×2" ("Name" alone for 1).
static func name_with_count(def: ItemDef, count: int) -> String:
	if def == null:
		return ""
	return UiFormat.with_count(_name_of(def), count)


## The rarity colour of [param def] from the GameConfig's RarityPalette (gold for currency, UI_DESIGN 9.1); the
## palette's defaults without a config.
static func rarity_color(def: ItemDef, game: GameConfig) -> Color:
	if def == null:
		return UiPalette.TEXT
	if def.is_currency:
		return UiPalette.GOLD
	if game != null and game.rarity != null:
		return game.rarity.color_for(int(def.rarity))
	return UiPalette.rarity(int(def.rarity))


## The item's display name (its id when it has none).
static func item_name(def: ItemDef) -> String:
	return _name_of(def)


## The stack of the hero's bag whose uid is [param stack_uid] (0: the first stack of [param def]), or null.
static func bag_stack(run: RunSession, def: ItemDef, stack_uid: int = 0) -> ItemStack:
	if run == null or run.player == null or run.player.inventory == null:
		return null
	var bag := run.player.inventory
	if stack_uid != 0:
		return bag.stack_at(bag.find_uid(stack_uid))
	for stack: ItemStack in bag.stacks():
		if stack.def != null and Inventory.same_item(stack.def, def):
			return stack
	return null


## Whether the hero wears an item whose passive feeds on [param gold] (the Gold Fire Ward).
static func _wears_ward_for(hero: Entity, gold: ItemDef) -> bool:
	if hero == null or hero.equipment == null:
		return false
	for worn: ItemDef in hero.equipment.items():
		var equip := worn.equippable()
		if equip == null:
			continue
		for passive: PassiveDef in equip.passives():
			var ward := passive as GoldWardPassive
			if ward != null and (ward.gold_item == null or Inventory.same_item(ward.gold_item, gold)):
				return true
	return false


# The equipment parts: the slot rule where it tells something (hands and rings: the type word already names the slot
# of the other categories), then the stat grants, the granted skills and the basic attack.
static func _equip_parts(def: ItemDef, equip: EquippableFacet, parts: PackedStringArray) -> void:
	match equip.category:
		Enums.SlotCategory.MAIN_HAND, Enums.SlotCategory.OFF_HAND, Enums.SlotCategory.EITHER_HAND, \
				Enums.SlotCategory.TWO_HANDED, Enums.SlotCategory.RING:
			parts.append(slot_rule(def))
	for grant: StatGrant in equip.stat_grants():
		parts.append(EquippableFacet.stat_grant_text(grant))
	for skill: SkillDef in equip.active_skills():
		parts.append("grants " + _name_of(skill))
	var basic := equip.basic_skill()
	if basic != null and equip.stat_grants().is_empty() and equip.active_skills().is_empty():
		parts.append(_name_of(basic))
	for passive: PassiveDef in equip.passives():
		# UI_DESIGN 28.4: a passive with a line of its own ("Resist Fire 20%") shows it; the port's show their name.
		var own := passive.line()
		parts.append(own if not own.is_empty() else _name_of(passive))


# The use parts of a cast item: "heals 15 HP" (potions, food), "casts Fireball · no mana" (scrolls), "Fireball · 5 MP"
# (wands), with the item's own cost (G11).
static func _use_parts(def: ItemDef) -> PackedStringArray:
	var out := PackedStringArray()
	var skill := ItemUse.use_skill_of(def)
	var cost := ItemUse.mana_cost_of(def)
	if ItemUse.is_pure_self_heal(skill):
		out.append("heals %s" % ItemUse.heal_text(skill))
		if cost > 0:
			out.append("%d MP" % cost)
		return out
	if ItemUse.verb(def) == "Apply":
		out.append(_name_of(skill))
		out.append("%d MP" % cost if cost > 0 else "no mana")
		return out
	out.append("casts " + _name_of(skill))
	out.append("%d MP" % cost if cost > 0 else "no mana")
	return out


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
