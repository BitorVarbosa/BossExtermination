extends TestCase
## The content values: Unity's intended tables (content spec §4) and the port's decisions applied to them
## (DECISIONS G3 cooldowns, G7 enemy Attack and threat, G8 Guarded, G11 item costs, G23 slot categories, G28
## summons, G30 chests, S6 multipliers, C1-C4 content fixes). Reads the shipped data through the DB.

## Bestiary (content spec §4.12.1): id, name, behaviour class, aggro, HP, Unity attack (now the threat), basic,
## innate skills in order, XP, gold, resistances {element short id: fraction}, blocks line of sight.
const BESTIARY: Array = [
	["rat2", "Giant Rat", "ChaserBehavior", 10, 10, 3, "e.bite", [], 5, 2, {}, false],
	["adder", "Adder", "ChaserBehavior", 10, 9, 2, "e.sting", [], 7, 2, {}, false],
	["goblin", "Goblin", "ChaserBehavior", 12, 14, 4, "e.claw", [], 8, 4, {}, false],
	["gnoll", "Gnoll", "ChaserBehavior", 12, 18, 5, "e.gore", [], 11, 5, {}, false],
	["corpse", "Crawling Corpse", "ChaserBehavior", 9, 16, 4, "e.claw", [], 9, 3, {"cold": 0.4, "shadow": 0.5}, false],
	["ghoul", "Ghoul", "ChaserBehavior", 11, 22, 5, "e.rend", [], 14, 6, {"cold": 0.4, "shadow": 0.5}, false],
	["ogre2", "Ogre", "ChaserBehavior", 12, 36, 7, "e.slam", [], 18, 10, {}, false],
	["cyclops", "Cyclops", "ChaserBehavior", 13, 48, 9, "e.crush", [], 26, 16, {}, true],
	["kobold", "Kobold Slinger", "SkirmisherBehavior", 12, 12, 3, "e.claw", ["e.rock"], 9, 4, {}, false],
	["wraith", "Freezing Wraith", "SkirmisherBehavior", 12, 20, 4, "e.chill", ["e.frostbolt"], 16, 7,
		{"cold": 0.8, "shadow": 0.5}, false],
	["bat", "Giant Bat", "WandererBehavior", 12, 7, 2, "e.bite", [], 5, 1, {}, false],
	["mushroom", "Wandering Mushroom", "WandererBehavior", 12, 24, 5, "e.claw", [], 12, 4, {"poison": 0.8}, false],
	["ooze", "Brown Ooze", "WandererBehavior", 12, 28, 4, "e.acidtouch", [], 13, 4,
		{"poison": 0.8, "slashing": 0.4}, false],
	["oklob", "Oklob Plant", "SentryBehavior", 8, 30, 0, "e.acidtouch", ["e.acidspit"], 15, 6, {"poison": 0.9},
		false],
	["mage2", "Deep Elf Mage", "RangedCasterBehavior", 14, 12, 2, "e.claw", ["e.frostbolt"], 14, 8, {"cold": 0.5},
		false],
	["conjurer", "Deep Elf Conjurer", "RangedCasterBehavior", 14, 14, 2, "e.claw", ["e.firebreath"], 20, 11,
		{"fire": 0.5}, false],
	["lich", "Lich", "RangedCasterBehavior", 16, 58, 6, "e.claw", ["e.shadowbolt", "e.darkblast"], 60, 40,
		{"cold": 0.6, "shadow": 0.8, "poison": 0.6}, false],
	["firedrake", "Fire Drake", "RangedCasterBehavior", 14, 40, 6, "e.claw", ["e.firebreath"], 28, 16, {"fire": 0.8},
		false],
	["icedragon", "Ice Dragon", "RangedCasterBehavior", 16, 72, 8, "e.slam", ["e.frostbreath"], 70, 50,
		{"cold": 0.9}, true],
	["cacodemon", "Cacodemon", "RangedCasterBehavior", 15, 52, 6, "e.claw", ["e.shadowbolt"], 40, 24,
		{"fire": 0.6, "shadow": 0.5}, false],
	["necro", "Necromancer", "SummonerBehavior", 15, 38, 4, "e.claw", ["e.summon", "e.shadowbolt"], 50, 30,
		{"cold": 0.5, "shadow": 0.7, "poison": 0.5}, false],
	["priest", "Deep Elf Priest", "HealerBehavior", 14, 16, 2, "e.claw", ["e.healally", "e.frostbolt"], 24, 14,
		{"cold": 0.5}, false],
	["imp", "Imp", "TeleporterBehavior", 14, 14, 4, "e.claw", ["e.blink"], 16, 8, {"fire": 0.6, "shadow": 0.4}, false],
	["trollzerk", "Troll Berserker", "BerserkerBehavior", 12, 40, 6, "e.slam", ["e.enrage"], 32, 18, {}, false],
]
## Bestiary melee skills: id, damage, element, condition applied (or ""), stacks.
const MELEE: Array = [
	["e.bite", 3.0, "slashing", "", 0], ["e.claw", 5.0, "slashing", "", 0], ["e.gore", 6.0, "slashing", "", 0],
	["e.slam", 9.0, "slashing", "", 0], ["e.crush", 10.0, "slashing", "", 0], ["e.sting", 3.0, "poison", "poisoned", 2],
	["e.rend", 5.0, "slashing", "weakened", 1], ["e.acidtouch", 4.0, "poison", "poisoned", 1],
	["e.chill", 4.0, "cold", "weakened", 1],
]
## Bestiary ranged skills: id, damage, element, range, blast radius (0 = single cell), condition, stacks.
const RANGED: Array = [
	["e.frostbolt", 6.0, "cold", 6, 0, "", 0], ["e.shadowbolt", 7.0, "shadow", 7, 0, "", 0],
	["e.rock", 5.0, "slashing", 5, 0, "", 0], ["e.acidspit", 6.0, "poison", 5, 0, "poisoned", 2],
	["e.firebreath", 8.0, "fire", 5, 1, "", 0], ["e.frostbreath", 9.0, "cold", 5, 1, "", 0],
	["e.darkblast", 9.0, "shadow", 6, 1, "", 0],
]
## Weapons: item id, granted basic skill id, its name, damage, crit chance (DECISIONS C3).
const WEAPONS: Array = [
	["item.sword", "skill.swordbasic", "Sword Strike", 6.0, 0.05],
	["it.dagger", "skill.daggerbasic", "Stab", 5.0, 0.15],
	["it.shortsword", "skill.swordbasic", "Sword Strike", 6.0, 0.05],
	["it.longsword", "skill.swordbasic", "Sword Strike", 6.0, 0.05],
	["it.mace", "skill.macebasic", "Smash", 8.0, 0.0],
	["it.axe", "skill.axebasic", "Chop", 7.0, 0.05],
	["it.spear", "skill.spearbasic", "Thrust", 6.0, 0.1],
	["it.whip", "skill.whipbasic", "Lash", 5.0, 0.1],
	["it.runedsword", "skill.swordbasic", "Sword Strike", 6.0, 0.05],
]
## Gear: item id, slot category name, rarity, grants as [stat short id, value, "flat" | "pct"] (content spec §4.10).
## Milestone 22 step 4 (DECISIONS LV16, LV19): a striking weapon's Attack and an armour piece's Max Health are their
## Basic numbers (by weight or the type's basis, and rarity: ItemQuality at Basic), the first grant.
const GEAR: Array = [
	["item.sword", "MAIN_HAND", 0, [["attack", 3.0, "flat"]]],
	# Milestone 22 step 5 (DECISIONS LV22): a staff's Spell Power is its quality's Attack (a Rare's 3 at Basic).
	["item.firestaff", "EITHER_HAND", 2, [["int", 3.0, "flat"], ["spell_power", 3.0, "flat"]]],
	["item.armor", "CHEST", 2, [["str", 0.2, "pct"], ["dex", 0.1, "pct"], ["armour", 1.0, "flat"]]],
	["it.dagger", "MAIN_HAND", 0, [["attack", 2.0, "flat"], ["dex", 1.0, "flat"], ["crit", 0.02, "flat"]]],
	["it.shortsword", "MAIN_HAND", 0, [["attack", 3.0, "flat"]]],
	["it.longsword", "MAIN_HAND", 1, [["attack", 3.0, "flat"]]],
	["it.mace", "MAIN_HAND", 1, [["attack", 4.0, "flat"], ["dex", -1.0, "flat"]]],
	["it.axe", "MAIN_HAND", 2, [["attack", 3.0, "flat"], ["str", 0.1, "pct"], ["crit_damage", 0.2, "flat"]]],
	["it.spear", "MAIN_HAND", 1, [["attack", 3.0, "flat"], ["dex", 1.0, "flat"]]],
	["it.whip", "MAIN_HAND", 2, [["attack", 3.0, "flat"], ["dex", 0.2, "pct"], ["sneak", 0.2, "flat"]]],
	["it.runedsword", "MAIN_HAND", 3, [["attack", 3.0, "flat"], ["str", 0.15, "pct"], ["dex", 0.1, "pct"]]],
	["it.leather", "CHEST", 0, [["maxhp", 8.0, "flat"], ["armour", 1.0, "flat"], ["evasion", 0.02, "flat"]]],
	["it.ringmail", "CHEST", 1, [["maxhp", 8.0, "flat"], ["armour", 2.0, "flat"]]],
	["it.plate", "CHEST", 2, [["maxhp", 9.0, "flat"], ["armour", 4.0, "flat"], ["evasion", -0.03, "flat"]]],
	["it.robe", "CHEST", 2, [["int", 0.2, "pct"], ["maxmana", 10.0, "flat"], ["spell_power", 2.0, "flat"],
		["mana_regen", 1.0, "flat"]]],
	["it.helm", "HEAD", 0, [["maxhp", 4.0, "flat"], ["armour", 1.0, "flat"]]],
	["it.hat", "HEAD", 1, [["int", 3.0, "flat"], ["spell_power", 1.0, "flat"]]],
	["it.cloak", "CAPE", 2, [["dex", 0.15, "pct"], ["evasion", 0.04, "flat"], ["sneak", 0.2, "flat"]]],
	["it.shield", "OFF_HAND", 1, [["maxhp", 4.0, "flat"], ["attack", 1.0, "flat"], ["armour", 2.0, "flat"],
		["evasion", -0.03, "flat"]]],
	["it.gloves", "GLOVES", 1, [["attack", 2.0, "flat"]]],
	["it.boots", "BOOTS", 0, [["evasion", 0.02, "flat"]]],
	["it.boots2", "BOOTS", 2, [["maxhp", 4.0, "flat"], ["dex", 0.15, "pct"], ["evasion", 0.04, "flat"]]],
	["it.ringstr", "RING", 1, [["str", 0.15, "pct"]]],
	["it.ringhp", "RING", 1, [["maxhp", 8.0, "flat"], ["armour", 1.0, "flat"]]],
	["it.ringint", "RING", 2, [["int", 0.2, "pct"], ["maxmana", 8.0, "flat"]]],
	["it.amuletvig", "NECKLACE", 2, [["str", 0.1, "pct"], ["dex", 0.1, "pct"]]],
	["it.amuletmag", "NECKLACE", 3, [["int", 0.25, "pct"], ["maxmana", 15.0, "flat"]]],
]
## The 33 catalog items in loot-pool order (content spec §4.10.2), the Tome of Frost at the Tome of Guarding's index.
const CATALOG: Array[StringName] = [
	&"it.dagger", &"it.shortsword", &"it.longsword", &"it.mace", &"it.axe", &"it.spear", &"it.whip", &"it.runedsword",
	&"it.leather", &"it.ringmail", &"it.plate", &"it.robe", &"it.helm", &"it.hat", &"it.cloak", &"it.shield",
	&"it.gloves", &"it.boots", &"it.boots2", &"it.ringstr", &"it.ringhp", &"it.ringint", &"it.amuletvig",
	&"it.amuletmag", &"it.heal", &"it.scrollfire", &"it.scrollfrost", &"it.wandfire", &"it.tomeheal", &"it.tomefrost",
	&"it.respec2", &"it.gem", &"it.bread",
]
## The bows the Guild added to the chest pool (DECISIONS GU27; the hoard takes the Long and Elven Bows).
const BOWS: Array[StringName] = [&"item.shortbow", &"item.longbow", &"item.elvenbow"]
## Unity XpForNext for levels 1..44, where float64 matches Unity's float32 (content spec §4.16).
const XP_FOR_NEXT: Array[int] = [
	100, 115, 132, 152, 175, 201, 231, 266, 306, 352, 405, 465, 535, 615, 708, 814, 936, 1076, 1238, 1423, 1637,
	1882, 2164, 2489, 2863, 3292, 3786, 4354, 5007, 5758, 6621, 7614, 8757, 10070, 11580, 13318, 15315, 17612, 20254,
	23292, 26786, 30804, 35425, 40739,
]


func test_guarded_reduces_damage_instead_of_raising_attack() -> void:
	var guarded := _condition("cond.shield")
	assert_eq(guarded.display_name, "Guarded")
	assert_eq(guarded.max_stacks, 5)
	assert_eq(guarded.decay, Enums.DecayMode.LOSE_PER_TURN)
	assert_false(guarded.is_harmful)
	assert_eq(guarded.effects.size(), 2)
	assert_true(guarded.effects[0] is DamageReductionConditionEffect, "G8: damage reduction first")
	assert_near((guarded.effects[0] as DamageReductionConditionEffect).flat_per_stack, 1.0)
	assert_true(guarded.effects[1] is SpawnVisualConditionEffect, "the shield aura stays")
	assert_eq((guarded.effects[1] as SpawnVisualConditionEffect).attachment_id, &"shield")
	for effect: ConditionEffect in guarded.effects:
		assert_false(effect is StatModifierConditionEffect, "G8: no Attack modifier on Guarded")
	var guard := _skill("skill.guard")
	# Milestone 22 step 5 (DECISIONS LV23): Guard is a circle-1 technique, 1 to 2 MP (3 before).
	assert_eq([guard.mana_cost, guard.cooldown_turns], [2, 4])
	assert_eq(guard.targeting.mode, Enums.TargetMode.SELF)
	var apply := guard.effects[0] as ApplyConditionEffect
	assert_true(apply.condition == guarded and apply.stacks == 5 and apply.apply_to_caster)


func test_other_conditions() -> void:
	var burn := _condition("cond.burn")
	assert_eq([burn.display_name, burn.max_stacks, burn.decay], ["Burn", 5, Enums.DecayMode.LOSE_PER_TURN])
	_assert_tick(burn, "fire", 2.0)
	var poisoned := _condition("cond.poisoned")
	assert_eq([poisoned.display_name, poisoned.max_stacks], ["Poisoned", 8])
	_assert_tick(poisoned, "poison", 2.0)
	var weakened := _condition("cond.weakened")
	assert_eq([weakened.display_name, weakened.max_stacks], ["Weakened", 5])
	_assert_attack_modifier(weakened, -1.0)
	var enraged := _condition("cond.enraged")
	assert_eq([enraged.display_name, enraged.max_stacks, enraged.decay], ["Enraged", 1, Enums.DecayMode.NONE])
	_assert_attack_modifier(enraged, 4.0)
	assert_true(burn.is_harmful and poisoned.is_harmful and weakened.is_harmful)
	assert_false(enraged.is_harmful)


func test_bestiary_table() -> void:
	for row: Array in BESTIARY:
		var enemy := DB.get_def(StringName("enemy." + String(row[0]))) as EntityTemplate
		assert_not_null(enemy, "enemy.%s" % row[0])
		if enemy == null:
			continue
		var label := String(enemy.id)
		assert_eq(enemy.display_name, row[1], label)
		assert_eq(enemy.kind.display_name, row[1], label + " kind name (K1: no blank kinds)")
		assert_eq(enemy.kind.id, StringName("kind." + String(row[0])), label)
		assert_eq(enemy.kind.kind_tag, &"enemy", label)
		assert_true(enemy.kind.leaves_corpse, label)
		assert_true(enemy.kind.portrait == enemy.texture, label + " portrait is its sprite")
		assert_eq(_class_of(enemy.behavior), StringName(row[2]), label)
		assert_eq(enemy.aggro_range, row[3], label)
		assert_eq(enemy.threat, row[5], label + " threat keeps Unity's attack (G7)")
		assert_eq(enemy.basic_skill.id, StringName("skill." + String(row[6])), label)
		var innate: Array = []
		for innate_skill: SkillDef in enemy.innate_skills:
			innate.append(String(innate_skill.id).trim_prefix("skill."))
		assert_eq(innate, row[7], label + " innate skills in order")
		assert_eq(enemy.xp_reward, row[8], label)
		assert_eq(enemy.drop_item.id, &"item.gold", label)
		assert_eq(enemy.drop_count, row[9], label)
		assert_eq(enemy.blocks_sight, row[11], label)
		assert_eq(enemy.faction, Enums.Faction.MONSTER, label)
		assert_true(enemy.blocks_movement and enemy.can_move and enemy.pushable, label)
		assert_eq(enemy.initiative, 0, label + " (G2)")
		_assert_enemy_block(enemy, row[4] as int, row[10] as Dictionary)


func test_enemy_skills() -> void:
	for row: Array in MELEE:
		var skill_def := _skill("skill." + String(row[0]))
		assert_true(skill_def.is_basic, skill_def.id)
		assert_eq([skill_def.mana_cost, skill_def.cooldown_turns], [0, 0], skill_def.id)
		assert_eq([skill_def.targeting.mode, skill_def.targeting.max_range, skill_def.targeting.requires_los],
			[Enums.TargetMode.ENTITY, 1, false], skill_def.id)
		assert_near(skill_def.crit_chance, 0.0)
		assert_true(skill_def.effects[0] is LungeEffect, skill_def.id)
		_assert_hit(skill_def, skill_def.effects[1], row[1] as float, String(row[2]))
		_assert_rider(skill_def, 2, String(row[3]), row[4] as int)
	for row: Array in RANGED:
		var skill_def := _skill("skill." + String(row[0]))
		assert_false(skill_def.is_basic, skill_def.id)
		assert_eq(skill_def.cooldown_turns, 1, "%s: G3 lowers the enemy cooldown 2 -> 1" % skill_def.id)
		assert_eq([skill_def.targeting.mode, skill_def.targeting.max_range, skill_def.targeting.requires_los],
			[Enums.TargetMode.ENTITY, row[3], true], skill_def.id)
		assert_near(skill_def.crit_chance, 0.05)
		assert_true(skill_def.effects[0] is ProjectileTravelEffect, skill_def.id)
		assert_not_null(skill_def.projectile, skill_def.id)
		_assert_hit(skill_def, skill_def.effects[1], row[1] as float, String(row[2]))
		if int(row[4]) == 0:
			assert_true(skill_def.aoe is SingleCellAoe, skill_def.id)
		else:
			assert_true(skill_def.aoe is RadiusAoe and (skill_def.aoe as RadiusAoe).radius == row[4], skill_def.id)
		_assert_rider(skill_def, 2, String(row[5]), row[6] as int)


func test_enemy_only_cooldowns_are_one_lower() -> void:
	assert_eq(_skill("skill.e.summon").cooldown_turns, 4, "Raise Dead 5 -> 4")
	assert_eq(_skill("skill.e.healally").cooldown_turns, 2, "Mend Ally 3 -> 2")
	assert_eq(_skill("skill.e.blink").cooldown_turns, 2, "Blink 3 -> 2")
	assert_eq(_skill("skill.e.enrage").cooldown_turns, 98, "Enrage 99 -> 98")
	# Player skills keep their Unity cooldowns.
	assert_eq(_skill("skill.fireball").cooldown_turns, 2)
	assert_eq(_skill("skill.heal").cooldown_turns, 3)
	assert_eq(_skill("skill.guard").cooldown_turns, 4)


func test_support_skills() -> void:
	var mend := _skill("skill.e.healally")
	assert_eq([mend.targeting.mode, mend.targeting.max_range, mend.targeting.requires_los],
		[Enums.TargetMode.ENTITY, 5, false])
	assert_true(mend.targeting.predicate is AllyPredicate, "Mend Ally heals its own faction (G16)")
	var heal_ally := mend.effects[0] as HealEffect
	assert_true(heal_ally.amount == 8.0 and not heal_ally.heal_caster)
	var blink := _skill("skill.e.blink")
	assert_eq([blink.targeting.max_range, blink.targeting.requires_los], [10, false])
	assert_true(blink.targeting.predicate is HostilePredicate)
	assert_true(blink.effects[0] is BlinkEffect)
	var enrage := _skill("skill.e.enrage")
	var rage := enrage.effects[0] as ApplyConditionEffect
	assert_true(rage.condition.id == &"cond.enraged" and rage.stacks == 1 and rage.apply_to_caster)
	var raise := _skill("skill.e.summon")
	assert_eq(raise.targeting.mode, Enums.TargetMode.SELF)
	var spawn := raise.effects[0] as SpawnMinionEffect
	assert_eq(spawn.template.id, &"enemy.corpse", "G28: summons are Crawling Corpses")
	assert_eq(spawn.count, 1)
	assert_true((_behavior("summoner") as SummonerBehavior).summon_skill == raise)
	assert_true((_behavior("healer") as HealerBehavior).heal_skill == mend)
	assert_true((_behavior("teleporter") as TeleporterBehavior).blink_skill == blink)
	var berserker := _behavior("berserker") as BerserkerBehavior
	assert_true(berserker.rage_skill == enrage)
	assert_near(berserker.rage_below, 0.5)


func test_player_skills() -> void:
	var fists := _skill("skill.fists")
	assert_true(fists.is_basic)
	_assert_hit(fists, fists.effects[1], 3.0, "slashing")
	var fireball := _skill("skill.fireball")
	assert_eq([fireball.mana_cost, fireball.cooldown_turns], [5, 2])
	assert_eq([fireball.targeting.mode, fireball.targeting.max_range, fireball.targeting.requires_los],
		[Enums.TargetMode.ENTITY, 6, true])
	assert_true(fireball.aoe is RadiusAoe and (fireball.aoe as RadiusAoe).radius == 1)
	assert_near(fireball.crit_chance, 0.1)
	assert_eq((fireball.effects[0] as ProjectileTravelEffect).projectile_tag, &"fireball")
	_assert_hit(fireball, fireball.effects[1], 8.0, "fire")
	_assert_rider(fireball, 2, "burn", 2)
	var heal := _skill("skill.heal")
	assert_eq([heal.mana_cost, heal.cooldown_turns, heal.targeting.mode], [6, 3, Enums.TargetMode.SELF],
		"6 MP since milestone 17 step 4 (AT18 as tuned)")
	assert_true((heal.effects[0] as HealEffect).amount == 15.0 and (heal.effects[0] as HealEffect).heal_caster)
	var potion := _skill("skill.potionheal")
	assert_eq([potion.mana_cost, potion.cooldown_turns], [0, 0])
	# Milestone 22 step 6 (DECISIONS LV29): the Health Potion heals 30 % of Max Health, no flat amount.
	assert_near((potion.effects[0] as HealEffect).amount, 0.0)
	assert_near((potion.effects[0] as HealEffect).percent, 30.0)


func test_frost_bolt() -> void:
	var frost := _skill("skill.frostbolt")
	assert_eq(frost.display_name, "Frost Bolt")
	assert_false(frost.is_basic)
	assert_eq([frost.mana_cost, frost.cooldown_turns], [4, 1])
	assert_eq([frost.targeting.mode, frost.targeting.max_range, frost.targeting.requires_los],
		[Enums.TargetMode.ENTITY, 6, true])
	assert_true(frost.aoe is SingleCellAoe, "single target")
	assert_near(frost.crit_chance, 0.05)
	assert_true(frost.effects[0] is ProjectileTravelEffect)
	assert_eq(frost.projectile.resource_path, "res://assets/dcss/effect/icicle_2.png", "a frost projectile")
	_assert_hit(frost, frost.effects[1], 7.0, "cold")
	var scroll := (_item("it.scrollfrost").facet(UsableFacet) as UsableFacet)
	assert_true(scroll.use_skill == frost, "C3: the Scroll of Frost casts Frost Bolt")
	var tome := DB.item(&"it.tomefrost")
	assert_eq(tome.display_name, "Tome of Frost")
	assert_true((tome.facet(TeachesSkillFacet) as TeachesSkillFacet).skill == frost)
	assert_eq(tome.rarity, Enums.Rarity.UNCOMMON)


func test_weapon_basics() -> void:
	for row: Array in WEAPONS:
		var weapon := _item(String(row[0]))
		var equip := weapon.equippable()
		assert_eq(equip.granted_skills.size(), 1, weapon.id)
		var basic := equip.granted_skills[0]
		assert_eq(basic.id, StringName(row[1]), weapon.id)
		assert_eq(basic.display_name, row[2], weapon.id)
		assert_true(basic.is_basic, basic.id)
		assert_eq([basic.targeting.mode, basic.targeting.max_range], [Enums.TargetMode.ENTITY, 1], basic.id)
		assert_near(basic.crit_chance, row[4] as float, 0.0001, String(basic.id))
		assert_true(basic.effects[0] is LungeEffect, "%s lunges" % basic.id)
		_assert_hit(basic, basic.effects[1], row[3] as float, "slashing")
	assert_eq(_item("item.firestaff").equippable().category, Enums.SlotCategory.EITHER_HAND, "C3: either hand")


func test_gear_table() -> void:
	for row: Array in GEAR:
		var gear := _item(String(row[0]))
		var equip := gear.equippable()
		assert_not_null(equip, gear.id)
		if equip == null:
			continue
		assert_eq(equip.category, Enums.SlotCategory[String(row[1])], gear.id)
		assert_eq(gear.rarity, row[2], gear.id)
		assert_eq(gear.max_stack(), 1, "%s: equipment never stacks" % gear.id)
		var grants: PackedStringArray = []
		for grant: StatGrant in equip.granted_stats:
			var kind := "flat" if grant.mod_type == Enums.StatModType.FLAT else "pct"
			grants.append(_line([String(grant.stat.id).trim_prefix("stat."), grant.value, kind]))
		var expected: PackedStringArray = []
		for line: Array in row[3]:
			expected.append(_line(line))
		assert_eq(grants, expected, "%s grants" % gear.id)
	# Milestone 17 step 2 (AT16): every port weapon names the attribute it strikes with.
	var attributes := {
		"item.sword": Enums.Scaling.STRENGTH, "item.firestaff": Enums.Scaling.AUTO,
		"it.dagger": Enums.Scaling.DEXTERITY, "it.whip": Enums.Scaling.DEXTERITY, "it.axe": Enums.Scaling.STRENGTH,
		"it.shortsword": Enums.Scaling.STRENGTH, "it.longsword": Enums.Scaling.STRENGTH,
		"it.runedsword": Enums.Scaling.STRENGTH, "it.mace": Enums.Scaling.STRENGTH, "it.spear": Enums.Scaling.STRENGTH,
		"item.shortbow": Enums.Scaling.DEXTERITY, "item.longbow": Enums.Scaling.DEXTERITY,
		"item.elvenbow": Enums.Scaling.DEXTERITY,
	}
	for id: String in attributes:
		assert_eq(_item(id).equippable().attribute, int(attributes[id]), "%s's attribute" % id)
	var staff := _item("item.firestaff").equippable()
	assert_eq(staff.granted_skills[0].id, &"skill.fireball")
	assert_eq(staff.granted_passives.size(), 1)
	var ward := staff.granted_passives[0] as GoldWardPassive
	assert_eq(ward.id, &"passive.goldward")
	assert_eq(ward.gold_item.id, &"item.gold")
	assert_eq(ward.warded_element.id, &"element.fire")


func test_consumables_and_item_costs() -> void:
	_assert_use("item.healthpotion", 3, "skill.potionheal", true)
	_assert_use("it.heal", 5, "skill.potionheal", true)
	_assert_use("item.scrollfireball", 5, "skill.fireball", true)
	_assert_use("it.scrollfire", 5, "skill.fireball", true)
	_assert_use("it.scrollfrost", 5, "skill.frostbolt", true)
	_assert_use("item.wandfireball", 1, "skill.fireball", false)
	_assert_use("it.wandfire", 1, "skill.fireball", false)
	for id: String in ["item.scrollfireball", "it.scrollfire", "it.scrollfrost", "item.healthpotion", "it.heal"]:
		assert_null(_item(id).facet(ManaCostFacet), "G11: %s costs nothing but itself" % id)
	for id: String in ["item.wandfireball", "it.wandfire"]:
		assert_eq((_item(id).facet(ManaCostFacet) as ManaCostFacet).cost, 5, "G11: %s keeps its mana cost" % id)
	for id: String in ["item.bookheal", "it.tomeheal"]:
		assert_eq((_item(id).facet(TeachesSkillFacet) as TeachesSkillFacet).skill.id, &"skill.heal", id)
	for id: String in ["item.respec", "it.respec2"]:
		assert_not_null(_item(id).facet(RespecFacet), id)
		assert_eq(_item(id).max_stack(), 3, id)
	var gold := _item("item.gold")
	assert_true(gold.is_currency)
	assert_eq(gold.max_stack(), 999)


func test_stale_bread_and_gemstone() -> void:
	var bread := _item("it.bread")
	assert_eq(bread.max_stack(), 9)
	var use := bread.facet(UsableFacet) as UsableFacet
	assert_not_null(use, "C3: Stale Bread can be eaten")
	assert_true(use.consume_on_use)
	assert_eq(use.use_skill.display_name, "Eat")
	assert_eq(use.use_skill.targeting.mode, Enums.TargetMode.SELF)
	var heal := use.use_skill.effects[0] as HealEffect
	assert_true(heal.amount == 5.0 and heal.heal_caster, "a self heal of 5 HP")
	var gem := _item("it.gem")
	assert_eq(gem.max_stack(), 99)
	assert_eq(gem.rarity, Enums.Rarity.RARE)
	assert_true(gem.value > 0, "C3: the Gemstone is a valuable")
	assert_true(gem.description.length() > 20, "C3: flavour text")
	assert_null(gem.facet(UsableFacet))


func test_chests_and_hoard() -> void:
	var chest := DB.get_def(&"prop.chest") as EntityTemplate
	assert_eq(chest.interact, Enums.InteractKind.CHEST)
	assert_eq(chest.loot_rolls, 1)
	assert_eq(chest.interact_xp, 10)
	var pool: Array[StringName] = []
	for loot: ItemDef in chest.loot_pool:
		pool.append(loot.id)
	var port := CATALOG + BOWS
	assert_eq(pool.slice(0, port.size()), port,
		"the Unity pool: the catalog in catalog order, then the bows (DECISIONS GU27)")
	# Milestone 16 (DECISIONS CU15, CU17, CU61): then every generated base but the legendaries, in table order.
	for loot: ItemDef in chest.loot_pool.slice(port.size()):
		assert_true(_generated(loot), "%s is a base of the tables" % loot.id)
		assert_ne(loot.rarity, Enums.Rarity.LEGENDARY, "no Legendary in a loose chest: %s" % loot.id)
	assert_not_null(chest.open_texture)
	var hoard := DB.get_def(&"prop.hoard") as EntityTemplate
	assert_eq(hoard.interact, Enums.InteractKind.CHEST)
	assert_eq(hoard.loot_rolls, 2, "G30: the hoard rolls two items")
	assert_true(hoard.interact_xp >= chest.interact_xp)
	assert_false(hoard.loot_pool.is_empty())
	for loot: ItemDef in hoard.loot_pool:
		assert_true(loot.rarity >= Enums.Rarity.UNCOMMON, "the hoard favours Uncommon and better: %s" % loot.id)
		assert_true(CATALOG.has(loot.id) or BOWS.has(loot.id) or _generated(loot),
			"%s comes from the catalog, the bows or the tables" % loot.id)
	assert_true(hoard.loot_pool.any(func(d: ItemDef) -> bool: return d.rarity == Enums.Rarity.LEGENDARY),
		"the hoard holds the legendaries (CU15)")
	assert_eq(hoard.loot_weights, PackedFloat64Array([45, 35, 17, 3, 1]), "its own weights: Legendary 1 (CU60)")
	assert_true(chest.loot_weights.is_empty(), "a loose chest rolls the run's weights: Legendary 0")
	assert_true(hoard.texture != chest.texture, "the hoard looks different")
	var stash := DB.get_def(&"prop.stash") as EntityTemplate
	assert_eq(stash.interact, Enums.InteractKind.STASH)
	assert_true(stash.texture != chest.texture and stash.texture != hoard.texture, "a distinct stash chest")
	for prop: EntityTemplate in [chest, hoard, stash]:
		assert_true(prop.blocks_movement and not prop.can_move and not prop.pushable, prop.id)
		assert_eq(prop.faction, Enums.Faction.NEUTRAL, prop.id)


func test_other_props() -> void:
	var pillar := DB.get_def(&"prop.pillar") as EntityTemplate
	assert_true(pillar.blocks_movement and pillar.blocks_sight and pillar.stat_block == null)
	var stairs := DB.get_def(&"prop.stairs") as EntityTemplate
	assert_eq(stairs.interact, Enums.InteractKind.STAIRS_DOWN)
	var exit_door := DB.get_def(&"prop.exit") as EntityTemplate
	assert_eq(exit_door.interact, Enums.InteractKind.EXIT)
	var pile := DB.get_def(&"prop.pile") as EntityTemplate
	for prop: EntityTemplate in [stairs, exit_door, pile]:
		assert_false(prop.blocks_movement, "%s does not block (G17)" % prop.id)
		assert_eq(prop.faction, Enums.Faction.NEUTRAL, prop.id)
	var player := DB.get_def(&"player.default") as EntityTemplate
	assert_eq(player.faction, Enums.Faction.PLAYER)
	assert_eq(player.stat_block.id, &"statblock.player")
	assert_eq(player.basic_skill.id, &"skill.fists")
	assert_null(player.behavior)


func test_shrine() -> void:
	var shrine := DB.get_def(&"structure.shrine") as StructureDef
	var cells: Array = []
	for cell: StructureCell in shrine.cells:
		cells.append([cell.offset, cell.template.id])
	assert_eq(cells, [[Vector2i(0, 0), &"prop.chest"], [Vector2i(-1, 0), &"prop.pillar"],
		[Vector2i(1, 0), &"prop.pillar"], [Vector2i(0, -1), &"enemy.ogre2"]], "Unity's cell order and offsets")


func test_spawn_tables() -> void:
	# Milestone 16 (DECISIONS CU7, CU17, CU67): the port's entries stay first, in their order; the content update's
	# kinds follow them, and every weight is its tier's share over its tier's kinds (tests/test_hordes_tables.gd).
	var ruins := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
	assert_true(ruins.enemies.size() > 24)
	for i: int in BESTIARY.size():
		var entry := ruins.enemies[i]
		assert_eq(entry.template.id, StringName("enemy." + String(BESTIARY[i][0])), "Ruins order = bestiary order")
	_assert_first(&"biome.catacombs", ["corpse", "ghoul", "wraith", "bat", "rat2", "necro", "cacodemon", "lich"])
	_assert_first(&"biome.mire", ["rat2", "bat", "adder", "ooze", "mushroom", "gnoll", "oklob", "trollzerk"])
	for biome_id: StringName in [&"biome.ruins", &"biome.catacombs", &"biome.mire"]:
		var table := (DB.get_def(biome_id) as BiomeDef).spawn_table
		assert_eq([table.min_enemies, table.max_enemies, table.chests_per_floor], [4, 8, 1], biome_id)
		assert_eq(table.chest_template.id, &"prop.chest", biome_id)
		assert_eq(table.structures.size(), 1, biome_id)
		assert_eq(table.structures[0].structure.id, &"structure.shrine", biome_id)
		assert_near(table.structures[0].weight, 1.0)
		assert_near(table.structure_chance_per_room, 0.25)


func test_biomes_and_run_config() -> void:
	_assert_biome(&"biome.ruins", "Stone Ruins", Color(1, 1, 1), "black_cobalt_1.png", "cobalt_stone_1.png")
	_assert_biome(&"biome.catacombs", "Catacombs", Color(0.72, 0.76, 0.88), "grey_dirt_0_new.png",
		"brick_brown_0.png")
	_assert_biome(&"biome.mire", "Sunken Mire", Color(0.72, 0.86, 0.66), "bog_green_0_new.png",
		"brick_brown-vines_1.png")
	var run := DB.run_config(&"dungeon.basicruins")
	assert_eq(run.display_name, "Basic Ruins")
	assert_eq([run.generator.width, run.generator.height, run.generator.min_leaf, run.generator.min_room,
		run.generator.max_depth], [40, 40, 7, 4, 5], "milestone 17 step 4 (AT26): twice the rooms")
	assert_true(not run.wall_terrain.walkable and run.wall_terrain.blocks_sight)
	assert_true(run.floor_terrain.walkable and not run.floor_terrain.blocks_sight)
	var biomes: PackedStringArray = []
	for entry: BiomeEntry in run.biomes:
		biomes.append(_line([entry.biome.id, entry.weight]))
	# The content update's biomes join after the port's (milestone 16 step 7, DECISIONS CU17, CU69: test_biomes.gd).
	assert_eq(biomes.slice(0, 3), PackedStringArray([_line(["biome.ruins", 1.0]), _line(["biome.catacombs", 0.55]),
		_line(["biome.mire", 0.55])]))
	var rooms: PackedStringArray = []
	for entry: BiomeEntry in run.room_biomes:
		rooms.append(_line([entry.biome.id, entry.weight]))
	assert_eq(rooms.slice(0, 2), PackedStringArray([_line(["biome.catacombs", 1.0]), _line(["biome.mire", 1.0])]))
	assert_near(run.room_biome_chance, 0.3)
	assert_eq(run.floor_count, 6, "a weekday daily's six floors (milestone 22 step 2, DECISIONS LV7)")
	assert_eq(run.floor_bands.size(), 9, "the ladder's nine bands (LV7, LV8)")
	assert_eq(run.stairs_template.id, &"prop.stairs")
	assert_eq(run.exit_template.id, &"prop.exit")
	assert_eq(run.stash_template.id, &"prop.stash")
	assert_eq(run.hoard_template.id, &"prop.hoard")
	assert_eq(run.pile_template.id, &"prop.pile")


func test_progression_and_rules() -> void:
	var progression := DB.config.progression
	assert_near(progression.online_daily_multiplier, 10.0)
	assert_near(progression.offline_daily_multiplier, 1.0, 0.0001, "S6: offline daily x1 (Unity content had x2)")
	assert_near(progression.random_multiplier, 1.0)
	assert_eq([progression.leave_xp, progression.descend_xp, progression.skill_points_per_level], [50, 15, 2],
			"two attribute points a level (DECISIONS AT3)")
	assert_near(progression.multiplier_for(Enums.DungeonKind.DAILY, true), 10.0)
	assert_near(progression.multiplier_for(Enums.DungeonKind.DAILY, false), 1.0)
	assert_near(progression.multiplier_for(Enums.DungeonKind.RANDOM, true), 1.0)
	var shipped := progression.level_curve
	# Milestone 17 step 4 (DECISIONS AT27, the user's request): the shipped curve was base 800, x1.07, the cap 99; base
	# 1,000 since milestone 22 step 2 (DECISIONS LV5, the user's answer to Q4: AT27 as amended); a bare
	# LevelCurve keeps Unity's numbers, checked below.
	assert_eq([shipped.max_level, shipped.base_xp], [99, 1000])
	assert_near(shipped.growth, 1.07)
	assert_eq([shipped.xp_for_next(1), shipped.xp_for_next(2), shipped.xp_for_next(30)], [1000, 1070, 7114])
	var curve := LevelCurve.new()
	assert_eq([curve.max_level, curve.base_xp], [99, 100])
	assert_near(curve.growth, 1.15)
	var cumulative := 0
	for level: int in range(1, XP_FOR_NEXT.size() + 1):
		assert_eq(curve.xp_for_next(level), XP_FOR_NEXT[level - 1], "XpForNext(%d)" % level)
		if level <= 9:
			cumulative += curve.xp_for_next(level)
	assert_eq(cumulative, 1678, "cumulative XP to level 10")
	var limits := DB.config.limits
	assert_eq([limits.bag_slots, limits.stash_slots, limits.hotbar_slots], [25, 50, 9])
	var rules := DB.config.rules
	assert_eq(rules.resource_path, "res://data/config/combat_rules.tres", "the file DECISIONS G7 and G9 name")
	assert_near(rules.attack_to_basic, 1.0)
	assert_near(rules.str_pct, 0.04, 0.0001, "DECISIONS AT7: 4 % a point")
	assert_near(rules.dex_pct, 0.04)
	# Milestone 22 step 5 (DECISIONS LV22): spells and heals 5 % a point.
	assert_near(rules.int_pct, 0.05)
	assert_near(rules.wil_heal_pct, 0.05)
	assert_near(rules.dex_crit_pct, 0.01)
	assert_eq([rules.derivations.size(), rules.fov_radius, rules.hearing_radius, rules.forget_turns,
		rules.max_resolutions], [4, 8, 2, 10, 256])
	assert_eq(DB.config.rarity.colors.size(), 5)


func test_loadout() -> void:
	var loadout := DB.config.loadout
	assert_eq(loadout.id, &"loadout.default")
	# DECISIONS AT19: the old kit moved to the Adventurer; the loadout's lists are empty.
	assert_true(loadout.starting_items.is_empty())
	assert_true(loadout.starting_skills.is_empty())
	var adventurer := DB.config.default_class
	var items: Array[StringName] = []
	for item_def: ItemDef in adventurer.starting_items:
		items.append(item_def.id)
	var kit: Array[StringName] = [&"item.sword", &"item.firestaff", &"item.healthpotion", &"item.gold",
		&"item.scrollfireball", &"item.wandfireball", &"item.bookheal", &"item.armor", &"item.respec"]
	assert_eq(items, kit)
	assert_eq(adventurer.starting_skills.size(), 1)
	assert_eq(adventurer.starting_skills[0].id, &"skill.guard")
	assert_eq(loadout.default_basic.id, &"skill.fists")
	assert_eq(loadout.player_template.id, &"player.default")
	var block := loadout.base_stats
	assert_eq(block.id, &"statblock.player")
	assert_eq(_block_values(block), {"str": 5.0, "dex": 5.0, "int": 5.0, "wil": 5.0, "vit": 5.0, "maxhp": 30.0,
		"maxmana": 10.0, "mana_regen": 1.25, "attack": 4.0}, "AT18; step 4: Max Health 30, Max Mana 10, Mana Regen 1.25")
	assert_true(block.resistances.is_empty())


func test_stats_and_elements() -> void:
	var stats := {"stat.str": ["Strength", "STR", 5.0], "stat.dex": ["Dexterity", "DEX", 5.0],
		"stat.int": ["Intellect", "INT", 5.0], "stat.maxhp": ["Max Health", "HP", 30.0],
		"stat.maxmana": ["Max Mana", "MP", 20.0], "stat.attack": ["Attack", "ATK", 0.0]}
	# Lowest values: the attributes and Max Mana never go below 0 and Max Health below 1 (G10), while Attack is
	# unbounded so Weakened can push the basic-attack bonus negative (G7).
	var floors := {"stat.str": 0.0, "stat.dex": 0.0, "stat.int": 0.0, "stat.maxhp": 1.0, "stat.maxmana": 0.0,
		"stat.attack": -1e9}
	for id: String in stats:
		var stat_def := DB.get_def(StringName(id)) as StatDef
		var row: Array = stats[id]
		assert_eq([stat_def.display_name, stat_def.short_name], [row[0], row[1]], "C4 human names: %s" % id)
		assert_near(stat_def.default_base, row[2] as float)
		assert_near(stat_def.min_value, floors[id] as float, 0.0001, "%s min_value" % id)
		assert_near(stat_def.max_value, 1e9, 0.0001, "%s max_value" % id)
	var elements := {"element.slashing": ["Slashing", Color(0.9, 0.9, 0.9), true],
		"element.fire": ["Fire", Color(1.0, 0.5, 0.1), false], "element.cold": ["Cold", Color(0.5, 0.8, 1.0), false],
		"element.poison": ["Poison", Color(0.45, 0.85, 0.3), false],
		"element.shadow": ["Shadow", Color(0.55, 0.4, 0.8), false]}
	for id: String in elements:
		var element := DB.get_def(StringName(id)) as ElementDef
		var row: Array = elements[id]
		assert_eq(element.display_name, row[0])
		assert_true(element.number_color.is_equal_approx(row[1] as Color), "%s colour" % id)
		assert_eq(element.is_physical, row[2], id)
		assert_not_null(element.icon, id)


func test_bodies() -> void:
	var expected := [["body.human_m", "human_male"], ["body.human_f", "human_female"], ["body.elf", "deep_elf_male"],
		["body.elf_f", "deep_elf_female"], ["body.dwarf_m", "dwarf_male"], ["body.dwarf_f", "dwarf_female"],
		["body.orc_m", "orc_male"], ["body.orc_f", "orc_female"], ["body.halfling_m", "halfling_male"],
		["body.halfling_f", "halfling_female"]]
	var bodies := DB.config.bodies
	assert_eq(bodies.size(), expected.size())
	for i: int in expected.size():
		var row: Array = expected[i]
		assert_eq(bodies[i].id, StringName(row[0]))
		assert_eq(bodies[i].texture.resource_path, "res://assets/dcss/player/base/%s.png" % row[1], "C2/K2")
	assert_ne(DB.body(&"body.human_m").texture, DB.body(&"body.human_f").texture, "K2: distinct male and female")


func test_doll_layers() -> void:
	var expected := {"item.sword": "hand_right", "item.firestaff": "hand_right", "item.armor": "body",
		"it.dagger": "hand_right", "it.runedsword": "hand_right", "it.leather": "body", "it.helm": "head",
		"it.hat": "head", "it.cloak": "cloak", "it.shield": "hand_left", "it.gloves": "gloves", "it.boots": "boots",
		"it.boots2": "boots"}
	for id: String in expected:
		var doll := _item(id).doll_texture
		assert_not_null(doll, "%s has a paperdoll layer (P4)" % id)
		if doll != null:
			assert_true(doll.resource_path.begins_with("res://assets/dcss/player/%s/" % expected[id]),
				"%s layer folder: %s" % [id, doll.resource_path])
	for id: String in ["it.ringstr", "it.amuletmag", "it.heal"]:
		assert_null(_item(id).doll_texture, "%s has no paperdoll layer" % id)


# --- helpers -------------------------------------------------------------------------------------------------

func _skill(id: String) -> SkillDef:
	var skill_def := DB.skill(StringName(id))
	assert_not_null(skill_def, id)
	return skill_def


func _item(id: String) -> ItemDef:
	var item_def := DB.item(StringName(id))
	assert_not_null(item_def, id)
	return item_def


func _condition(id: String) -> ConditionDef:
	var condition := DB.get_def(StringName(id)) as ConditionDef
	assert_not_null(condition, id)
	return condition


func _behavior(short_name: String) -> EnemyBehavior:
	var path := "res://data/behaviors/behavior_%s.tres" % short_name
	var behavior := load(path) as EnemyBehavior
	assert_not_null(behavior, path)
	return behavior


func _class_of(obj: Object) -> StringName:
	if obj == null:
		return &""
	var script := obj.get_script() as Script
	if script == null:
		return &""
	return script.get_global_name()


# One comparable line for a row of names and numbers: floats are printed with 4 decimals, so float noise never
# breaks an equality on arrays (Array == is exact and type-strict).
func _line(values: Array) -> String:
	var parts: PackedStringArray = []
	for value: Variant in values:
		if value is float or value is int:
			parts.append("%.4f" % float(value))
		else:
			parts.append(str(value))
	return " ".join(parts)


func _assert_tick(condition: ConditionDef, element_name: String, per_stack: float) -> void:
	assert_eq(condition.effects.size(), 1, condition.id)
	var tick := condition.effects[0] as TickDamageConditionEffect
	assert_not_null(tick, condition.id)
	assert_eq(tick.element.id, StringName("element." + element_name), condition.id)
	assert_near(tick.flat_per_stack, per_stack)
	assert_near(tick.pct_max_hp_per_stack, 0.0)


func _assert_attack_modifier(condition: ConditionDef, per_stack: float) -> void:
	assert_eq(condition.effects.size(), 1, condition.id)
	var modifier := condition.effects[0] as StatModifierConditionEffect
	assert_not_null(modifier, condition.id)
	assert_eq(modifier.stat.id, &"stat.attack", condition.id)
	assert_near(modifier.value_per_stack, per_stack)
	assert_eq(modifier.mod_type, Enums.StatModType.FLAT)


func _assert_hit(skill_def: SkillDef, effect: SkillEffect, base: float, element_name: String) -> void:
	var hit := effect as DealDamageEffect
	assert_not_null(hit, "%s: expected a DealDamageEffect" % skill_def.id)
	if hit == null:
		return
	assert_near(hit.base_damage, base, 0.0001, String(skill_def.id))
	assert_eq(hit.element.id, StringName("element." + element_name), skill_def.id)
	assert_true(hit.can_crit and hit.hits == 1, String(skill_def.id))


# The effect at [param index] applies [param condition_name] x [param stacks] to the targets, or there is none.
func _assert_rider(skill_def: SkillDef, index: int, condition_name: String, stacks: int) -> void:
	if condition_name.is_empty():
		assert_eq(skill_def.effects.size(), index, "%s has no extra effect" % skill_def.id)
		return
	assert_eq(skill_def.effects.size(), index + 1, String(skill_def.id))
	var apply := skill_def.effects[index] as ApplyConditionEffect
	assert_not_null(apply, String(skill_def.id))
	assert_eq(apply.condition.id, StringName("cond." + condition_name), skill_def.id)
	assert_eq(apply.stacks, stacks, skill_def.id)
	assert_false(apply.apply_to_caster, skill_def.id)


func _assert_enemy_block(enemy: EntityTemplate, hp: int, resistances: Dictionary) -> void:
	var block := enemy.stat_block
	assert_eq(block.id, StringName("statblock." + String(enemy.id).trim_prefix("enemy.")))
	var want := {"maxhp": float(hp), "maxmana": 0.0, "attack": 0.0}
	# Milestone 17 step 4 (DECISIONS AT15 as built): the port's Giant Bat dodges 10 %.
	if enemy.id == &"enemy.bat":
		want["evasion"] = 0.1
	assert_eq(_block_values(block), want, "%s: Max Health, Max Mana 0 and Attack 0 (G7)" % enemy.id)
	var resists: PackedStringArray = []
	for entry: ResistanceEntry in block.resistances:
		resists.append(_line([String(entry.element.id).trim_prefix("element."), entry.value]))
	var expected: PackedStringArray = []
	for element_name: String in resistances:
		expected.append(_line([element_name, resistances[element_name]]))
	assert_eq(resists, expected, "%s resistances (in order)" % enemy.id)
	assert_eq(block.max_health_stat.id, &"stat.maxhp")
	assert_eq(block.max_mana_stat.id, &"stat.maxmana")


func _block_values(block: StatBlockDef) -> Dictionary:
	var values := {}
	for entry: StatEntry in block.stats:
		values[String(entry.stat.id).trim_prefix("stat.")] = entry.value
	return values


func _assert_first(biome_id: StringName, expected: Array) -> void:
	var table := (DB.get_def(biome_id) as BiomeDef).spawn_table
	var entries: PackedStringArray = []
	for i: int in mini(expected.size(), table.enemies.size()):
		entries.append(String(table.enemies[i].template.id).trim_prefix("enemy."))
	assert_eq(entries, PackedStringArray(expected), "%s spawn table: the port's entries first, in order" % biome_id)


func _assert_biome(id: StringName, display: String, tint: Color, first_floor: String, first_wall: String) -> void:
	var biome := DB.get_def(id) as BiomeDef
	assert_eq(biome.display_name, display)
	assert_true(biome.ambient_tint.is_equal_approx(tint), "%s tint" % id)
	assert_true(biome.tiles.floor_textures.size() >= 4, "%s: several floor variants (P5)" % id)
	assert_true(biome.tiles.wall_textures.size() >= 4, "%s: several wall variants (P5)" % id)
	assert_eq(biome.tiles.floor_textures[0].resource_path.get_file(), first_floor, "%s main floor" % id)
	assert_eq(biome.tiles.wall_textures[0].resource_path.get_file(), first_wall, "%s main wall" % id)


func _assert_use(id: String, max_stack: int, skill_id: String, consume: bool) -> void:
	var item_def := _item(id)
	assert_eq(item_def.max_stack(), max_stack, "%s max stack" % id)
	var use := item_def.facet(UsableFacet) as UsableFacet
	assert_not_null(use, id)
	if use == null:
		return
	assert_eq(use.use_skill.id, StringName(skill_id), id)
	assert_eq(use.consume_on_use, consume, id)


# True for a definition the content tables' generator wrote (DECISIONS CU41: its file's second line is the mark).
func _generated(def: Definition) -> bool:
	var lines := FileAccess.get_file_as_string(def.resource_path).split("\n", true, 2)
	return lines.size() > 1 and lines[1].begins_with("; Generated by tools/content/build_tables.gd")
