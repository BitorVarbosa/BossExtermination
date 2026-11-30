extends RefCounted
## The balance pass's scenarios (roadmap milestone 22, step 7; DECISIONS LV31): heroes and parties of a level dressed
## in on-level gear, a fight against a fixed roster in a Colosseum arena, a floor of the daily ladder, all played
## through RunSession alone (no scene, no view) by the sweep's class bot. The scenario test
## (tests/test_levels_scenarios.gd) and the balance sweep (balance_sweep.gd, its --scenarios and --ladder groups) both
## use it, so the numbers the test pins are the numbers the sweep fitted. It reads the shipped content (DB.config) and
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
## Rounds a fight may last before it counts as lost (a stuck bot).
const FIGHT_ROUNDS := 160
## Rounds a ladder floor is explored before the party heads for the exit door, and the most it may take in all.
const FLOOR_EXPLORE := 260
const FLOOR_ROUNDS := 520
## The stream the scenario's own draws (affixes) come from: never a run's.
const STREAM := "test.scenario"
## LV31's Hydra: the Five-Headed Hydra (40 to 44, elite) at level 42.
const HYDRA := "enemy.five_headed_hydra"
const HYDRA_LEVEL := 42
## The potion "with potions" means (30 % of Max Health, LV29).
const POTION := "item.healthpotion"
## The Health Potions an on-level party carries beyond its kits (in the hero's bag and each member's belt): what the
## Hydra case's "with potions" gives, so a floor's party is supplied as a fight's is.
const PARTY_POTIONS := 3
## The on-level party of each floor of the ladder (1 to 9): LV7's "Recommended" column ("new heroes", "7 to 10",
## "about 20", "about 30", "about 30, harder", "about 40", "40 and up" twice, "45 to 50"), read as a level: the weekend
## floors 7 and 8 at their bands' tops (the user's brief: "a bit harder" than floor 6 for a level-40 party).
const RECOMMENDED: Array[int] = [1, 9, 20, 30, 30, 40, 44, 46, 48]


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


## LV31's Hydra cases: one fight of a level-[param level] Warrior (alone, or with a full party of its level when
## [param party]) dressed by [param spec] against the Five-Headed Hydra at level 42, elite; [param potions] Health
## Potions in the hero's bag and in each member's belt (the "with potions" of the level-35 party).
static func hydra_fight(level: int, party: bool, spec: Dictionary, seed_value: int, potions: int = 0) -> Dictionary:
	var profile := hero("warrior", level, spec, seed_value)
	var uids := PackedStringArray()
	if party:
		uids = add_members(profile, level, spec, seed_value)
	if potions > 0:
		add_to_bag(profile, POTION, potions)
		fill_belts(profile, POTION, potions)
	return fight(profile, uids, card_of([[HYDRA, HYDRA_LEVEL]], seed_value), "warrior")


## LV31's Champion bout: [param card] (a day's Champion bout) fought by a full party of [param level] in on-level gear
## with two Health Potions each.
static func bout_fight(card: BoutCard, level: int, seed_value: int) -> Dictionary:
	var spec := gear()
	var profile := hero("warrior", level, spec, seed_value)
	var uids := add_members(profile, level, spec, seed_value)
	add_to_bag(profile, POTION, 2)
	fill_belts(profile, POTION, 2)
	var copy := card_of([], seed_value, card.date_key)
	copy.enemies = card.enemies.duplicate()
	copy.cells = card.cells.duplicate()
	copy.levels = card.levels.duplicate()
	copy.ranks = card.ranks.duplicate()
	copy.difficulty = card.difficulty
	copy.arena = card.arena
	copy.boss = card.boss
	copy.run_seed = card.run_seed + seed_value
	return fight(profile, uids, copy, "warrior")


## LV31's ladder cases: floor [param floor_index] of the daily of [param date] for a full party of [param level] in
## on-level gear (the Warrior and [constant PARTY]), with the kits' potions.
static func ladder_party(floor_index: int, level: int, date: String, seed_value: int = 1) -> Dictionary:
	var spec := gear()
	var profile := hero("warrior", level, spec, seed_value)
	var uids := add_members(profile, level, spec, seed_value)
	add_to_bag(profile, POTION, PARTY_POTIONS)
	fill_belts(profile, POTION, PARTY_POTIONS)
	return ladder_floor(profile, uids, floor_index, date, "warrior")


## LV31's Legendary case: the best hit [param profile] (a hero of [param level]) lands with a Strength weapon of
## [param rarity] at quality [param quality] and smith level [param plus] on a level-[param level] Goblin (no Armour,
## no Evasion): each base of that rarity a Strength striker (not a staff) takes its best of [param rolls] affix rolls
## (its rarity's, on the scenario's stream) and the plain item. Returns {hit, id, need (the requirement's refusal for
## [param profile], "" when wearable)}.
static func best_weapon(profile: PlayerProfile, level: int, rarity: int, quality: int, plus: int,
		rolls: int = 8) -> Dictionary:
	var game := DB.config
	var attributes := Requirements.hero_attributes(profile, game)
	var best := {"hit": 0.0, "id": "", "need": ""}
	var rng := _rng(level, "weapon")
	for def: ItemDef in _items():
		var facet := def.equippable()
		if facet == null or facet.weight_class <= 0 or facet.requirement_attribute != Enums.Scaling.STRENGTH \
				or int(def.rarity) != rarity or facet.category == Enums.SlotCategory.EITHER_HAND \
				or not SmithRules.is_gear(def):
			continue
		var options: Array[ItemMods] = [ItemMods.new()]
		for r in rolls:
			var rolled := ItemForge.roll(def, rng, game.smith)
			if rolled != null:
				options.append(rolled)
		for mods: ItemMods in options:
			mods.plus = plus
			mods.quality = quality
			var test := profile.duplicate_deep()
			wield(test, def, mods)
			var hit := hit_of(test, "enemy.goblin", level)
			if hit > float(best["hit"]):
				best = {"hit": hit, "id": String(def.id), "need": Requirements.reason(attributes, level,
					ItemForge.forge(def, mods, game.smith), game.gear)}
	return best


## Puts [param def] with [param mods] in [param profile]'s right hand (its left hand freed for a two-hander).
static func wield(profile: PlayerProfile, def: ItemDef, mods: ItemMods) -> void:
	var right := String(Enums.slot_key(Enums.EquipSlot.RIGHT_HAND))
	var left := String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))
	var keep: Array = []
	for entry: Dictionary in profile.equipment:
		var slot := str(entry.get("slot", ""))
		if slot == right or (slot == left and def.equippable().category == Enums.SlotCategory.TWO_HANDED):
			continue
		keep.append(entry)
	var record := {"slot": right, "item": String(def.id)}
	record.merge(mods.to_record_keys(), true)
	keep.append(record)
	profile.equipment.assign(keep)


## The day (days after 2 Nov 2026, a Monday) of the [param index]th ladder run of floor [param floor_number]: every
## third day for the weekday's floors, Saturdays and Sundays for the weekend's (7 to 9).
static func day_for(floor_number: int, index: int) -> int:
	if floor_number <= 6:
		return index * 3
	return 5 + 7 * (index >> 1) + (index & 1)


## The mean damage preview of [param profile]'s basic attack (its right hand's strike) on a level-[param level]
## standard monster of [param template_id] (no Armour or Evasion of its own counts: the preview reads them, so pick a
## kind without): the hit a weapon gives (LV31's Legendary case).
static func hit_of(profile: PlayerProfile, template_id: String, level: int) -> float:
	var card := card_of([[template_id, level]], 1)
	var rules := DB.config.colosseum
	var selection := RunSelection.make_bout(profile.name, card, rules)
	selection.bout_paid = {"fee": rules.fee_of(card.tier), "pay": 0, "lines": []}
	var run := RunSession.create(DB.config, selection, profile, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	run.start()
	var foe := run.current_floor.occupancy.combatant_at(card.cells[0])
	var hero_entity := run.player
	var basic := hero_entity.skills.basic_attack()
	var span := run.damage.preview(hero_entity, basic, foe) if foe != null and basic != null else Vector2.ZERO
	run.dispose()
	return (span.x + span.y) * 0.5


## A Colosseum card for [param roster] (each entry [template id, level]) of the Champion tier in the arena
## [param seed_value] picks among the Colosseum's arenas (in their order), its enemies on the arena's first enemy
## cells, with [param seed_value] as the bout's run seed: no board is rolled, so the arena never moves with the rules a
## fit changes, and the seeds spread the fights over the arenas. Its enemies keep their kinds' ranks.
static func card_of(roster: Array, seed_value: int, day: int = 20261102) -> BoutCard:
	var rules := DB.config.colosseum
	var card := BoutCard.new()
	card.tier = Enums.BoutTier.CHAMPION
	card.date_key = day
	card.tier_def = rules.tier_def(Enums.BoutTier.CHAMPION)
	card.arena = rules.arenas[posmod(seed_value, rules.arenas.size())]
	card.run_seed = seed_value
	var cells := ArenaLayout.parse(card.arena).enemy_cells
	var levels := PackedInt32Array()
	var ranks := PackedInt32Array()
	for i in roster.size():
		var template := DB.get_def(StringName(str(roster[i][0]))) as EntityTemplate
		card.enemies.append(template)
		card.cells.append(cells[i % cells.size()])
		levels.append(int(roster[i][1]))
		ranks.append(template.rank)
	card.levels = levels
	card.ranks = ranks
	return card


## Plays [param card] for [param profile] with its members [param uids] (the hero's class bot, the members' own
## AI): until the arena is cleared, the hero falls or [constant FIGHT_ROUNDS] pass. Returns {won, rounds, hp_share
## (the party's Max Health kept, 0..1, the fallen at 0), heals (potions and heals the hero and the members used),
## techniques (techniques the hero cast), deaths (members fallen)}.
static func fight(profile: PlayerProfile, uids: PackedStringArray, card: BoutCard, class_key: String = "warrior") \
		-> Dictionary:
	var rules := DB.config.colosseum
	var selection := RunSelection.make_bout(profile.name, card, rules)
	selection.bout_paid = {"fee": rules.fee_of(card.tier), "pay": 0, "lines": []}
	selection.party = uids
	var run := RunSession.create(DB.config, selection, profile, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	var tally := {"heals": 0, "techniques": 0}
	run.round_resolved.connect(func(batch: VisualBatch) -> void: _count_casts(run, batch, tally))
	run.start()
	var bot := SweepBot.new(card.run_seed)
	bot.focus = focus_of(class_key)
	bot.use_stash = false
	bot.keep_gear = true
	var rounds := 0
	var won := false
	for _step in FIGHT_ROUNDS:
		if run.ended:
			break
		if run.bout_won or run.bout_cleared():
			won = true
			break
		bot.free_commands(run)
		var action := bot.next_action(run)
		var result := run.submit(action)
		if not result.accepted:
			run.submit(WaitAction.new())
		rounds += 1
		if trace and rounds % trace_every == 0:
			_trace(run, rounds, action)
	if not won and (run.bout_won or (not run.ended and run.bout_cleared())):
		won = true
	var out := {"won": won and run.player.is_alive(), "rounds": rounds, "hp_share": _hp_share(run),
		"heals": int(tally["heals"]) + int(bot.tally.get(&"heal_item", 0)) + int(bot.tally.get(&"heal_skill", 0)),
		"techniques": int(tally["techniques"]), "deaths": uids.size() - run.party.living().size()}
	run.dispose()
	return out


## Plays floor [param floor_index] (0-based) of the daily of [param date] ("YYYY-MM-DD", an online daily) for
## [param profile] and its members [param uids]: the run starts on floor 1 and goes straight down to it (a test device:
## a player crosses the floors above, LV10), then the class bot explores it for [constant FLOOR_EXPLORE] rounds and
## leaves by the exit door. Returns {died, left, rounds, kills, xp, gold, deaths (members fallen), level (the band's
## top)}.
static func ladder_floor(profile: PlayerProfile, uids: PackedStringArray, floor_index: int, date: String,
		class_key: String = "warrior") -> Dictionary:
	var game := DB.config
	var selection := RunSelection.make(profile.name, game.default_run.id, date.replace("-", "").to_int(),
			Enums.DungeonKind.DAILY, true, date)
	selection.party = uids
	var run := RunSession.create(game, selection, profile, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	run.start()
	for i in floor_index:
		run.descend()
	var bot := SweepBot.new(selection.run_seed)
	bot.focus = focus_of(class_key)
	bot.use_stash = false
	bot.keep_gear = true
	bot.leave_floor = floor_index
	bot.leave_after = FLOOR_EXPLORE
	bot.descend_after = FLOOR_ROUNDS * 2
	var start_round := run.turns.round_index
	for _step in FLOOR_ROUNDS:
		if run.ended:
			break
		bot.free_commands(run)
		if bot.wants_to_leave(run):
			bot.leave(run)
			break
		var action := bot.next_action(run)
		var result := run.submit(action)
		if not result.accepted:
			run.submit(WaitAction.new())
		if trace and not run.ended and run.player.is_alive() \
				and (run.turns.round_index - start_round) % trace_every == 0:
			_trace_floor(run, run.turns.round_index - start_round, action)
	var rounds := run.turns.round_index - start_round
	var deaths := uids.size() - run.party.living().size()
	if not run.ended:
		run.abandon()
	var summary := run.result()
	var out := {"died": summary.end == Enums.RunEnd.DIED, "left": summary.end == Enums.RunEnd.LEFT_SAVED,
		"rounds": rounds, "kills": summary.kills, "xp": summary.xp_gained, "killer": summary.cause_of_death,
		"gold": summary.purse, "deaths": deaths,
		"level": run.band(floor_index).y}
	run.dispose()
	return out


## Debugging: when true, [method fight] prints the fighters every [member trace_every] rounds.
static var trace: bool = false
static var trace_every: int = 5


static func _trace(run: RunSession, rounds: int, action: Action) -> void:
	var parts := PackedStringArray()
	for e: Entity in run.registry.live():
		if e.is_combatant() and e.stats != null and e.stats.hp != null:
			parts.append("%s%s@%s %d/%d" % [e.display_name(), " L%d" % e.level if e.level > 0 else "", e.cell,
				roundi(e.stats.hp.current), roundi(e.stats.hp.maximum())])
	print("  r%d %s | %s" % [rounds, action.get_class() if action != null else "-", "; ".join(parts)])


static func _trace_floor(run: RunSession, rounds: int, action: Action) -> void:
	var foes := PackedStringArray()
	for e: Entity in run.living_enemies():
		if run.current_floor.is_visible(e.cell):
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


# The party's Max Health kept at the end: the hero's and the members' HP over their Max Health (the fallen at 0).
static func _hp_share(run: RunSession) -> float:
	var hp := 0.0
	var max_hp := 0.0
	var people: Array[Entity] = [run.player]
	people.append_array(run.party.guild_members())
	for e: Entity in people:
		if e == null or e.stats == null or e.stats.hp == null:
			continue
		max_hp += e.stats.hp.maximum()
		hp += maxf(0.0, e.stats.hp.current) if e.is_alive() else 0.0
	return hp / max_hp if max_hp > 0.0 else 0.0


# Counts the heals and the hero's techniques cast in [param batch] (CAST events of the party's side).
static func _count_casts(run: RunSession, batch: VisualBatch, tally: Dictionary) -> void:
	for event: VisualEvent in batch.events:
		if event.kind != Enums.VisualKind.CAST:
			continue
		var skill := DB.get_def(event.tag) as SkillDef
		var caster := run.registry.get_entity(event.entity_id)
		if skill == null or caster == null or caster.faction == Enums.Faction.MONSTER:
			continue
		if skill.technique and caster == run.player:
			tally["techniques"] = int(tally["techniques"]) + 1
		if caster != run.player and _heals(skill):
			tally["heals"] = int(tally["heals"]) + 1


static func _heals(skill: SkillDef) -> bool:
	for effect: SkillEffect in skill.effects:
		if effect is HealEffect:
			return true
	return false
