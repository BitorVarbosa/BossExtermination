extends RefCounted
## The balance pass's scenarios (roadmap milestone 22, step 7; DECISIONS LV31): heroes and parties of a level dressed
## in on-level gear, for the balance sweep (balance_sweep.gd, its --onlevel and --full options). BE phase A2 removed
## its fights against a fixed roster in a Colosseum arena and its floors of the daily ladder, and with them the
## scenario test (tests/test_levels_scenarios.gd). It reads the shipped content (DB.config) and
## changes no shared resource: every profile, record and run is new. No class_name: it lives with the sweep.
##
## **On-level gear** (LV2's reference hero: Uncommon gear of its level's quality): the class's weapon and a full armour
## set of its main attribute (Strength: plate, a helmet, a shield, gauntlets, greaves; Dexterity: leather or mail, a cap,
## gloves, boots, a cloak; Intellect: a robe, a wizard's hat), each of the wanted rarity at the level's quality, stepped
## down a quality at a time until the wearer's base attributes meet it (CompanionKit.set_kit_quality's rule), with its
## rarity's affixes rolled on the scenario's own stream and its smith level. Six worn pieces of a Strength set sum the
## reference armour's Max Health (28 × (5 + L) ÷ 6 against 22 + 4.4 L). Members get the same from their kits.

## The class bot (milestone 17 step 4): RunPlayBot with focus points, the hero's attack skills and mana potions.
const SweepBot := preload("res://tools/content/sweep_bot.gd")
## The profile's name.
const PROFILE_NAME := "Scenario"
## The body played (a Human: no race bonus but Human's own).
const BODY := "body.human_m"
## The date the profiles are made on.
const DAY := "2026-11-02"
## The full party's members after the hero (DECISIONS LV24: the hero and three members): a tank, a healer, a shooter.
const PARTY: Array[String] = ["archetype.guardian", "archetype.cleric", "archetype.ranger"]
## Each class's focus (balance_sweep.gd's CLASS_FOCUS: the shares of STR, DEX, INT, WIL and VIT its points follow).
const CLASS_FOCUS := {
	"adventurer": [1, 1, 1, 0, 0],
	"warrior": [1, 0, 0, 0, 1],
	"archer": [0, 3, 0, 0, 1],
	"rogue": [0, 3, 0, 0, 1],
	"mage": [0, 0, 3, 1, 0],
	"cleric": [1, 0, 0, 1, 1],
	"warlock": [0, 0, 3, 1, 0],
}
## The armour slots a full set fills, by the set's attribute (Enums.Scaling).
const SET_SLOTS := {
	Enums.Scaling.STRENGTH: [Enums.SlotCategory.CHEST, Enums.SlotCategory.HEAD, Enums.SlotCategory.OFF_HAND,
		Enums.SlotCategory.GLOVES, Enums.SlotCategory.BOOTS],
	Enums.Scaling.DEXTERITY: [Enums.SlotCategory.CHEST, Enums.SlotCategory.HEAD, Enums.SlotCategory.GLOVES,
		Enums.SlotCategory.BOOTS, Enums.SlotCategory.CAPE],
	Enums.Scaling.INTELLECT: [Enums.SlotCategory.CHEST, Enums.SlotCategory.HEAD],
}
## The stream the scenario's own draws (affixes) come from: never a run's.
const STREAM := "test.scenario"
## The Health Potion the floor trace counts in the hero's bag.
const POTION := "item.healthpotion"


## A gear spec (the scenarios' "Fine gear", "Mythic Epic +5"): [param quality] (-1: the wearer's level's), [param
## rarity] (-1: the kit's own), [param plus] (the smith level), [param full_set] (a full armour set of the wearer's
## attribute), [param affixes] (roll the rarity's properties). A [param plus] of -1 is the on-level smith level: half
## the levels the wearer is past its gear's quality, at most the smith's highest (a level-39 wearer of Masterwork is
## +4): the smith bridging two qualities as the reference hero's gear of its own level assumes (LV2, LV19).
static func gear(quality: int = -1, rarity: int = Enums.Rarity.UNCOMMON, plus: int = -1, full_set: bool = true,
		affixes: bool = true) -> Dictionary:
	return {"quality": quality, "rarity": rarity, "plus": plus, "full_set": full_set, "affixes": affixes}


## A hero of [param class_key]'s class (the part after "class.") at [param level]: its class's kit, (level − 1) × the
## progression's points spent by its focus ([constant CLASS_FOCUS], or [param focus] when given), dressed by
## [param spec] ([method gear]; an empty spec keeps the kit as it is). [param seed_value] feeds the affixes;
## [param body_id] is its body (a Human by default; a Dwarf adds no Intellect, LV31's fighter with Intellect 5).
static func hero(class_key: String, level: int, spec: Dictionary = {}, seed_value: int = 1,
		focus: FocusBuildDef = null, body_id: String = BODY) -> PlayerProfile:
	var game := DB.config
	var profile := PlayerProfile.create(PROFILE_NAME, body_id, false, DAY)
	var hero_class := HeroRules.class_of(game, "class." + class_key)
	profile.hero_class = String(hero_class.id)
	StartingKit.grant(profile, game, hero_class)
	profile.level = maxi(1, level)
	var build := focus if focus != null else focus_of(class_key)
	var points := (profile.level - 1) * maxi(0, game.progression.skill_points_per_level)
	for point in points:
		match PointAllocator.next_attribute(build, SweepBot.spent_points(profile)):
			&"strength":
				profile.strength += 1
			&"dexterity":
				profile.dexterity += 1
			&"intellect":
				profile.intellect += 1
			&"willpower":
				profile.willpower += 1
			_:
				profile.vitality += 1
	if not spec.is_empty():
		var attributes := Requirements.hero_attributes(profile, game)
		dress(profile.equipment, profile.level, attributes, spec, _rng(seed_value, "hero"))
	return profile


## Adds a member of each of [param archetype_ids] (default [constant PARTY]) to [param profile] at [param level]
## (uids m1, m2, ...), its points spent by its archetype's first focus, its kit dressed by [param spec] (an empty spec
## keeps its Basic kit). Returns the uids.
static func add_members(profile: PlayerProfile, level: int, spec: Dictionary = {}, seed_value: int = 1,
		archetype_ids: Array[String] = PARTY) -> PackedStringArray:
	var game := DB.config
	var guild := game.guild
	var uids := PackedStringArray()
	for i in archetype_ids.size():
		var archetype := guild.archetype(archetype_ids[i])
		var uid := "m%d" % (i + 1)
		var record := CompanionKit.new_record(archetype, null, null, "body.human_m", "Member %d" % (i + 1),
				level, uid, DAY, guild.points_per_level)
		if not spec.is_empty():
			var attributes := Requirements.member_attributes(record, game, guild)
			dress(record.equipment, record.level, attributes, spec, _rng(seed_value, uid))
		profile.companions.append(record)
		uids.append(uid)
	return uids


## Dresses [param equipment] (save records {slot, item, ...}) of a wearer of [param level] with base
## [param attributes] by [param spec] ([method gear]): each worn gear piece takes the spec's rarity (a base of the
## same type, slot, attribute and weight: [method base_like]), a full set adds the missing armour of the wearer's
## weapon's attribute, every piece takes the spec's quality (or its level's) stepped down until wearable, its
## rarity's affixes rolled on [param rng] and the smith level. Changes the records in place.
static func dress(equipment: Array, level: int, attributes: Dictionary, spec: Dictionary, rng: SeededRng) -> void:
	var game := DB.config
	var rarity := int(spec.get("rarity", -1))
	var taken := {}
	var main := Enums.Scaling.STRENGTH
	for entry: Dictionary in equipment:
		var def := DB.get_def(StringName(str(entry.get("item", "")))) as ItemDef
		taken[str(entry.get("slot", ""))] = true
		if def != null and def.equippable() != null and def.equippable().category in [Enums.SlotCategory.MAIN_HAND,
				Enums.SlotCategory.TWO_HANDED, Enums.SlotCategory.EITHER_HAND]:
			var need := def.equippable().requirement_attribute
			if need in SET_SLOTS:
				main = need as Enums.Scaling
	if bool(spec.get("full_set", false)):
		for category: int in SET_SLOTS[main]:
			var slot := StartingKit.slots_for(category)[0]
			if taken.has(slot):
				var worn := _entry_at(equipment, slot)
				var worn_def := DB.get_def(StringName(str(worn.get("item", "")))) as ItemDef
				if worn_def != null and worn_def.equippable() != null \
						and worn_def.equippable().requirement_attribute == main:
					continue
				equipment.erase(worn)
			var piece := armour_for(category, main, maxi(0, rarity))
			if piece != null:
				equipment.append({"slot": slot, "item": String(piece.id)})
				taken[slot] = true
	for entry: Dictionary in equipment:
		var def := DB.get_def(StringName(str(entry.get("item", "")))) as ItemDef
		if def == null or not SmithRules.is_gear(def):
			continue
		if rarity >= 0 and int(def.rarity) != rarity:
			var other := base_like(def, rarity)
			if other != null:
				def = other
				entry["item"] = String(def.id)
		var mods := ItemMods.new()
		if bool(spec.get("affixes", false)):
			var rolled := ItemForge.roll(def, rng, game.smith)
			if rolled != null:
				mods = rolled
		var plus := int(spec.get("plus", 0))
		mods.plus = maxi(0, plus)
		var top := int(spec.get("quality", -1))
		if top < 0:
			top = ItemQuality.for_level(level, game.gear)
		mods.quality = 0
		for q: int in range(top, -1, -1):
			mods.quality = q
			if Requirements.reason(attributes, level, ItemForge.forge(def, mods, game.smith), game.gear).is_empty():
				break
		if plus < 0:
			mods.plus = clampi(floori((level - ItemQuality.level_of(mods.quality, game.gear)) / 2.0), 0, game.smith.max_level)
		for key: String in [ItemMods.KEY_PROPS, ItemMods.KEY_PLUS, ItemMods.KEY_QUALITY]:
			entry.erase(key)
		entry.merge(mods.to_record_keys(), true)


## The gear base most like [param def] of [param rarity]: the same type word, slot, requirement attribute and weight,
## a plain one (no passives) first, then by id; null when the content has none.
static func base_like(def: ItemDef, rarity: int) -> ItemDef:
	var facet := def.equippable()
	if facet == null:
		return null
	var best: ItemDef = null
	for other: ItemDef in _items():
		var of := other.equippable()
		if of == null or int(other.rarity) != rarity or other.type_name != def.type_name \
				or of.category != facet.category or of.requirement_attribute != facet.requirement_attribute \
				or of.weight_class != facet.weight_class or not SmithRules.is_gear(other):
			continue
		if best == null or _better_base(other, best):
			best = other
	return best


## The armour base of [param category] needing [param attribute] at [param rarity] with the most Max Health (a plain
## one first, then by id): the full set's pieces. Null when none exists (a Dexterity set's off hand).
static func armour_for(category: int, attribute: int, rarity: int) -> ItemDef:
	var best: ItemDef = null
	for other: ItemDef in _items():
		var of := other.equippable()
		if of == null or int(other.rarity) != rarity or of.category != category \
				or of.requirement_attribute != attribute or not SmithRules.is_gear(other):
			continue
		if attribute != Enums.Scaling.INTELLECT and of.health_basis <= 0.0:
			continue
		if best == null or of.health_basis > best.equippable().health_basis \
				or (is_equal_approx(of.health_basis, best.equippable().health_basis) and _better_base(other, best)):
			best = other
	return best


## The sweep's focus of [param class_key] ([constant CLASS_FOCUS]; an unknown class spreads over STR, DEX and INT): a
## new FocusBuildDef, never a content resource.
static func focus_of(class_key: String) -> FocusBuildDef:
	var shares: Array = CLASS_FOCUS.get(class_key, [1, 1, 1, 0, 0])
	return focus_by(int(shares[0]), int(shares[1]), int(shares[2]), int(shares[3]), int(shares[4]))


## A new FocusBuildDef of the shares given.
static func focus_by(strength: int, dexterity: int, intellect: int, willpower: int, vitality: int) -> FocusBuildDef:
	var focus := FocusBuildDef.new()
	focus.strength = strength
	focus.dexterity = dexterity
	focus.intellect = intellect
	focus.willpower = willpower
	focus.vitality = vitality
	return focus


## Adds [param count] of the item [param item_id] to [param profile]'s bag (a fresh stack in the next free slot).
static func add_to_bag(profile: PlayerProfile, item_id: String, count: int) -> void:
	var slot := 0
	for entry: Dictionary in profile.bag:
		slot = maxi(slot, int(entry["slot"]) + 1)
	profile.bag.append({"slot": slot, "item": item_id, "count": count})


## Fills each member's belt of [param profile] with [param count] of [param item_id] (Health Potions: the scenario's
## "with potions").
static func fill_belts(profile: PlayerProfile, item_id: String, count: int) -> void:
	for record: CompanionRecord in profile.companions:
		record.belt.clear()
		for i in count:
			record.belt.append({"slot": i, "item": item_id, "count": 1})


## Debugging: when true, the sweep prints the floor every [member trace_every] rounds ([method _trace_floor]).
static var trace: bool = false
static var trace_every: int = 5


static func _trace_floor(run: RunSession, rounds: int, action: Action) -> void:
	var foes := PackedStringArray()
	for e: Entity in run.registry.live():
		if e != run.player and e.is_combatant() and run.player.is_hostile_to(e) and run.current_floor.is_visible(e.cell):
			foes.append("%s L%d %d/%d d%d" % [e.display_name(), e.level, roundi(e.stats.hp.current),
				roundi(e.stats.hp.maximum()), Dir8.chebyshev(e.cell, run.player.cell)])
	var party := PackedStringArray()
	for e: Entity in run.party.guild_members():
		party.append("%d/%d d%d" % [roundi(e.stats.hp.current), roundi(e.stats.hp.maximum()),
			Dir8.chebyshev(e.cell, run.player.cell)] if e.is_alive() else "down")
	var potions := 0
	for stack: ItemStack in run.player.inventory.stacks():
		if String(stack.def.id) == POTION:
			potions += stack.count
	print("  r%d hero %d/%d pots %d %s | party %s | foes %s" % [rounds, roundi(run.player.stats.hp.current),
		roundi(run.player.stats.hp.maximum()), potions, action.get_script().resource_path.get_file() if action != null
		else "-", ", ".join(party), "; ".join(foes)])


## The scenario's own stream for [param key] on [param seed_value] (never a run's).
static func _rng(seed_value: int, key: String) -> SeededRng:
	return SeedService.new(seed_value).stream("%s.%s" % [STREAM, key])


# Every item definition of the content, sorted by id (the bases' search order).
static func _items() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for def: Definition in DB.all(&"ItemDef"):
		if def is ItemDef:
			out.append(def)
	out.sort_custom(func(a: ItemDef, b: ItemDef) -> bool: return String(a.id) < String(b.id))
	return out


# True when [param a] is a better pick than [param b] as a plain base: fewer passives, then the lower id.
static func _better_base(a: ItemDef, b: ItemDef) -> bool:
	var pa := a.equippable().granted_passives.size() if a.equippable() != null else 0
	var pb := b.equippable().granted_passives.size() if b.equippable() != null else 0
	if pa != pb:
		return pa < pb
	return String(a.id) < String(b.id)


static func _entry_at(equipment: Array, slot: String) -> Dictionary:
	for entry: Dictionary in equipment:
		if str(entry.get("slot", "")) == slot:
			return entry
	return {}
