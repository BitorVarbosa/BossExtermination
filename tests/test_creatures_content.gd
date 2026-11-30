extends TestCase
## BE phase B3 (GDD §11.6, §11.7, §11.8, §19.4, §6.10, §9.13): the M3a slice's creature content. The 11 kinds load as
## island creatures with the identity, kit, perception and roaming numbers of §11.6; at the levels §11.6 B samples,
## their Max HP and main hit under BE's level rules match the roster; the three biomes' spawn tables, the drop tables,
## the champion powers' BE forms and the BE Boss rank row are as the GDD writes them.

## The 11 kinds: id -> [tier, HP×, rank, level min, level max, aggro, initiative, disposition, roam, leash, sprite].
const KINDS := {
	&"enemy.wild_boar": [2, 1.0, Enums.Rank.STANDARD, 1, 8, 7, 0, Enums.Disposition.PASSIVE, 6, 14, "wild_boar"],
	&"enemy.stag": [3, 1.2, Enums.Rank.MINION, 1, 19, 7, 1, Enums.Disposition.SKITTISH, 6, -1, "stag"],
	&"enemy.coin_goblin": [1, 1.0, Enums.Rank.MINION, 1, 19, 7, 1, Enums.Disposition.TIMID, 6, -1, "coin_goblin"],
	&"enemy.giant_rat": [1, 1.0, Enums.Rank.MINION, 1, 19, 7, 1, Enums.Disposition.HOSTILE, 6, 14, "giant_rat"],
	&"enemy.rat_king": [2, 1.2, Enums.Rank.STANDARD, 3, 19, 7, 0, Enums.Disposition.HOSTILE, 6, 14, "rat_king"],
	&"enemy.owlbear": [2, 1.4, Enums.Rank.STANDARD, 3, 19, 7, 0, Enums.Disposition.PASSIVE, 6, 14, "owlbear"],
	&"enemy.ogre_brute": [4, 1.2, Enums.Rank.STRONG, 6, 19, 7, 0, Enums.Disposition.HOSTILE, 6, 14, "ogre_brute"],
	&"enemy.living_armor": [3, 1.0, Enums.Rank.STRONG, 5, 19, 7, 0, Enums.Disposition.PASSIVE, 0, 6,
		"living_armor"],
	&"enemy.shadow_wraith_be": [2, 1.0, Enums.Rank.STANDARD, 6, 19, 7, 0, Enums.Disposition.HOSTILE, 0, 14,
		"shadow_wraith"],
	&"enemy.skeleton_spearman": [3, 0.8, Enums.Rank.STANDARD, 1, 20, 7, 0, Enums.Disposition.HOSTILE, 6, 14,
		"skeleton_spearman"],
	&"enemy.zombie": [3, 1.5, Enums.Rank.STANDARD, 1, 20, 5, 0, Enums.Disposition.HOSTILE, 6, 14, "zombie"],
}
## GDD §11.6 B's samples: id -> [level, Max HP, main hit].
const SAMPLES := {
	&"enemy.wild_boar": [3, 29, 8.2], &"enemy.stag": [3, 14, 5.7], &"enemy.coin_goblin": [3, 12, 5.1],
	&"enemy.giant_rat": [3, 12, 3.9], &"enemy.rat_king": [4, 46, 6.0], &"enemy.owlbear": [5, 67, 8.1],
	&"enemy.ogre_brute": [9, 243, 12.9], &"enemy.living_armor": [9, 202, 8.4],
	&"enemy.shadow_wraith_be": [8, 86, 9.9], &"enemy.skeleton_spearman": [11, 101, 9.4],
	&"enemy.zombie": [11, 189, 11.0],
}
## The tiers' average Max HP (LevelRules.tier_health): a block's HP is HP× times it.
const TIER_HEALTH: Array[float] = [9.71, 18.86, 31.9, 45.75, 71.31, 130.54]


func test_the_eleven_kinds_are_island_creatures_with_their_identity() -> void:
	for id: StringName in KINDS:
		var row: Array = KINDS[id]
		var template := DB.get_def(id) as EntityTemplate
		assert_not_null(template, "%s loads" % id)
		if template == null:
			continue
		var kind_name := String(id).substr(6)
		assert_eq(template.kind.id, StringName("kind." + kind_name), "%s's kind" % id)
		assert_eq(template.stat_block.id, StringName("statblock." + kind_name), "%s's stat block" % id)
		assert_eq(template.kind.tier, row[0], "%s's shape tier" % id)
		assert_near(_block_health(template), TIER_HEALTH[int(row[0]) - 1] * float(row[1]), 0.001, "%s's block" % id)
		assert_eq(template.rank, row[2], "%s's rank" % id)
		assert_eq(template.level_min, row[3], "%s's lowest level" % id)
		assert_eq(template.level_max, row[4], "%s's highest level" % id)
		assert_eq(template.aggro_range, row[5], "%s's aggro range" % id)
		assert_eq(template.initiative, row[6], "%s's initiative" % id)
		assert_true(template.behavior != null and template.behavior.island(), "%s is an island creature" % id)
		assert_eq(template.behavior.disposition(), row[7], "%s's disposition" % id)
		assert_eq(template.roam_radius, row[8], "%s's roam radius" % id)
		assert_eq(template.leash, row[9], "%s's leash" % id)
		assert_eq(template.hearing, 2, "%s hears 2 cells through cover" % id)
		assert_eq(template.texture.resource_path, "res://assets/sprites/creatures/%s.png" % row[10], "%s's art" % id)
		assert_eq(template.kind.portrait, template.texture, "%s's portrait" % id)
		assert_false(template.kind.lore.is_empty(), "%s has its lore line" % id)
		assert_eq(template.description, template.kind.description, "%s shows its kind's text" % id)
		assert_true(template.plate, "%s wears a plate" % id)
		assert_false(template.kind.leaves_corpse, "%s leaves no corpse entity (GDD §11.12)" % id)
		assert_not_null(template.drop_table, "%s drops through a table" % id)
		assert_null(template.drop_item, "%s has no DD drop item" % id)


func test_the_samples_of_the_roster_hold_under_be_s_level_rules() -> void:
	var game := _be_game()
	for id: StringName in SAMPLES:
		var sample: Array = SAMPLES[id]
		var template := DB.get_def(id) as EntityTemplate
		var level: int = sample[0]
		assert_eq(MonsterLevels.health_at(template, level, game), sample[1], "%s's Max HP at L%d" % [id, level])
		var hit := SkillTooltips.first_damage(template.basic_skill).base_damage \
				* MonsterLevels.damage_factor_at(template, level, game)
		assert_near(hit, float(sample[2]), 0.15, "%s's main hit at L%d" % [id, level])


func test_the_kits_follow_the_roster() -> void:
	var basics := {
		&"enemy.wild_boar": &"skill.e.gore", &"enemy.stag": &"skill.e.horn_charge",
		&"enemy.coin_goblin": &"skill.e.strike", &"enemy.giant_rat": &"skill.e.bite",
		&"enemy.rat_king": &"skill.e.venom_bite", &"enemy.owlbear": &"skill.e.maul", &"enemy.ogre_brute": &"skill.e.slam",
		&"enemy.living_armor": &"skill.e.slash", &"enemy.shadow_wraith_be": &"skill.e.draining_touch",
		&"enemy.skeleton_spearman": &"skill.e.thrust", &"enemy.zombie": &"skill.e.grave_touch",
	}
	for id: StringName in basics:
		var template := DB.get_def(id) as EntityTemplate
		assert_eq(template.basic_skill.id, basics[id], "%s's basic attack" % id)
	var reach := DB.skill(&"skill.creature.spear_reach")
	assert_not_null(reach)
	assert_eq(reach.all_steps()[0].max_range, 2, "Spear Reach: range 2")
	assert_true(reach.all_steps()[0].requires_los, "in line of sight")
	assert_eq(reach.cooldown_turns, 2)
	assert_near(SkillTooltips.first_damage(reach).base_damage, 6.0)
	var vermin := DB.skill(&"skill.creature.summon_vermin")
	assert_eq(vermin.cooldown_turns, 5)
	var summon := vermin.effects[0] as SpawnMinionEffect
	assert_eq(summon.template.id, &"enemy.giant_rat", "Summon Vermin calls Giant Rats")
	assert_eq(summon.count, 2)
	var king := DB.get_def(&"enemy.rat_king") as EntityTemplate
	assert_eq(king.innate_skills, [vermin] as Array[SkillDef])
	var summoner := (king.behavior as RoamIdle).fight as SummonerBehavior
	assert_eq(summoner.summon_skill, vermin)
	assert_eq(summoner.max_summons, 4, "at most 4 of its rats alive")
	var spearman := DB.get_def(&"enemy.skeleton_spearman") as EntityTemplate
	assert_eq(spearman.innate_skills, [reach] as Array[SkillDef])
	assert_true((spearman.behavior as RoamIdle).fight is BruteBehavior)
	for id: StringName in [&"enemy.owlbear", &"enemy.ogre_brute"]:
		var template := DB.get_def(id) as EntityTemplate
		assert_eq(template.behavior.rage(), DB.skill(&"skill.e.enrage"), "%s enrages" % id)
		assert_true(template.innate_skills.has(DB.skill(&"skill.e.enrage")))
	var armor := DB.get_def(&"enemy.living_armor") as EntityTemplate
	assert_false(armor.pushable, "the Living Armor is unpushable")
	assert_eq(armor.passives.size(), 1)
	assert_eq((armor.passives[0] as GuardPassive).amount, 2, "Guard 2")
	assert_near(_stat(armor, &"stat.armor"), 3.0, 0.001, "Armor 3")
	var wraith := DB.get_def(&"enemy.shadow_wraith_be") as EntityTemplate
	assert_true(wraith.behavior.lurks(), "the Shadow Wraith lurks")
	assert_eq(wraith.idle, Enums.IdleAnim.FLOAT)
	assert_near(_stat(wraith, &"stat.evasion"), 0.1, 0.0001)
	assert_near(_resist(wraith, &"element.shadow"), 0.8, 0.0001)
	assert_near(_resist(wraith, &"element.holy"), -0.5, 0.0001)
	assert_near(_resist(DB.get_def(&"enemy.rat_king") as EntityTemplate, &"element.poison"), 0.5, 0.0001)


func test_the_biomes_spawn_tables_follow_section_11_7() -> void:
	var meadow := load("res://data/creatures/spawns_heartland_meadow.tres") as SpawnTable
	var woods := load("res://data/creatures/spawns_whispering_woods.tres") as SpawnTable
	var necropolis := load("res://data/creatures/spawns_necropolis.tres") as SpawnTable
	assert_eq(_rows(meadow), ["wild_boar 30 R0 1-3", "stag 20 R0 1-3", "coin_goblin 15 R0 1-1",
			"giant_rat 18 R1 2-4", "rat_king 10 R1 1-1"] as Array[String])
	assert_eq(_rows(woods), ["wild_boar 14 R0 1-3", "stag 10 R0 1-3", "coin_goblin 6 R0 1-1", "rat_king 10 R0 1-1",
			"owlbear 18 R0 1-1", "ogre_brute 8 R2 1-1", "shadow_wraith_be 12 R2 1-1"] as Array[String])
	assert_eq(_rows(necropolis), ["shadow_wraith_be 15 R0 1-1", "skeleton_spearman 30 R0 2-3",
			"zombie 25 R0 2-3"] as Array[String])


func test_the_drop_tables_follow_section_11_6_c() -> void:
	for id: StringName in KINDS:
		var template := DB.get_def(id) as EntityTemplate
		var table := template.drop_table
		var expected := String(id).substr(6).trim_suffix("_be")
		assert_eq(table.id, StringName("drops." + expected), "%s's table" % id)
		for entry: DropEntry in table.entries:
			assert_true(entry.is_valid(), "%s: an entry is an item or a pool" % table.id)
	for id: StringName in [&"drops.stag", &"drops.coin_goblin"]:
		var table := DB.get_def(id) as DropTable
		assert_eq(table.gold_chance, 0.0, "%s carries no gold" % id)
		assert_eq(table.gear_chance, 0.0, "%s carries no gear" % id)
	for id: StringName in [&"drops.wild_boar", &"drops.ogre_brute", &"drops.zombie"]:
		var table := DB.get_def(id) as DropTable
		assert_eq(table.gold_chance, 0.6, "%s: the rank's gold" % id)
		assert_eq(table.gear_chance, -1.0, "%s: the rank's gear" % id)
	_assert_entry(&"drops.wild_boar", &"food.raw_meat", 0.9, 1, 2)
	_assert_entry(&"drops.stag", &"food.raw_meat", 0.95, 2, 2)
	_assert_entry(&"drops.coin_goblin", &"valuable.coin_sack", 1.0, 1, 1)
	_assert_entry(&"drops.giant_rat", &"food.cheese", 0.1, 1, 1)
	_assert_entry(&"drops.rat_king", &"food.cheese", 0.3, 1, 1)
	_assert_entry(&"drops.owlbear", &"food.raw_meat", 0.9, 1, 2)
	_assert_entry(&"drops.shadow_wraith", &"consumable.energy_tonic", 0.1, 1, 1)


func test_the_champion_powers_carry_their_be_forms() -> void:
	var rules := DB.config.champions
	var expected := {
		&"power.vampiric": ["the Bloodthirsty", 5, 6], &"power.thorny": ["the Thorned", 3, 4],
		&"power.mighty": ["the Mighty", 0, 0], &"power.stoneskin": ["the Stoneskinned", 3, 4],
		&"power.venomous": ["the Venomous", 0, 0], &"power.frenzied": ["the Frenzied", 0, 0],
	}
	for power: ChampionPowerDef in rules.powers:
		var row: Array = expected[power.id]
		assert_eq(power.epithet, row[0], "%s's epithet" % power.id)
		assert_eq(power.be_amount_at(9), row[1], "%s at L9 (GDD §11.8)" % power.id)
		assert_eq(power.be_amount_at(13), row[2], "%s at L13" % power.id)
		assert_false(power.be_line_at(9).is_empty())
	var stoneskin := DB.get_def(&"power.stoneskin") as ChampionPowerDef
	assert_true(stoneskin.make_be_passive(9) is GuardPassive, "BE's Stoneskin is a GuardPassive")
	assert_eq((stoneskin.make_be_passive(9) as GuardPassive).amount, 3)
	assert_eq(stoneskin.be_line_at(9), "every hit it takes is 3 lower.")
	var venomous := DB.get_def(&"power.venomous") as ChampionPowerDef
	assert_eq((venomous.make_be_passive(9) as OnHitConditionPassive).stacks, 2, "Poisoned ×2 (DD ×1)")
	assert_eq(rules.be_power_count(0), 0)
	assert_eq(rules.be_power_count(1), 0)
	assert_eq(rules.be_power_count(2), 1)
	assert_eq(rules.be_power_count(3), 2)
	assert_eq(rules.be_power_count(4), 2)
	assert_eq(rules.be_slay_powers, 2)
	for family: StringName in [&"giants", &"vermin", &"undead", &"humans", &"demons", &"constructs"]:
		assert_eq(rules.be_names_for(family).size(), 8, "%s's name pool" % family)
	assert_true(rules.be_names_for(&"giants").has("Grishna"))


func test_be_s_level_rules_hold_the_boss_rank_row_and_section_9_13_s_gold() -> void:
	var rules := load("res://data/levels/levels_rules_be.tres") as LevelRules
	assert_eq(rules.id, LevelRules.ID_BE)
	assert_near(LevelRules.factor_of(rules.rank_health, Enums.Rank.BOSS), 6.0, 0.0001, "Boss HP ×6")
	assert_near(LevelRules.factor_of(rules.rank_damage, Enums.Rank.BOSS), 2.0, 0.0001, "Boss damage ×2")
	assert_near(LevelRules.factor_of(rules.rank_reward, Enums.Rank.BOSS), 20.0, 0.0001)
	assert_near(LevelRules.factor_of(rules.rank_health, Enums.Rank.MINION), 0.4, 0.0001)
	assert_near(LevelRules.factor_of(rules.rank_damage, Enums.Rank.STRONG), 1.2, 0.0001)
	var gold := {1: 8, 5: 9, 9: 11, 13: 13, 20: 17}
	for level: int in gold:
		assert_eq(Levels.gold_for(level, Enums.Rank.STANDARD, rules), gold[level], "a Standard kill's gold at L%d"
				% level)
	var xp := {1: [2, 6, 12], 9: [3, 10, 19], 13: [4, 12, 24]}
	for level: int in xp:
		var row: Array = xp[level]
		assert_eq(Levels.kill_xp(level, Enums.Rank.MINION, 0, rules), row[0], "Minion XP at L%d" % level)
		assert_eq(Levels.kill_xp(level, Enums.Rank.STANDARD, 0, rules), row[1], "Standard XP at L%d" % level)
		assert_eq(Levels.kill_xp(level, Enums.Rank.STRONG, 0, rules), row[2], "Strong XP at L%d" % level)
	var game := _be_game()
	assert_eq(Levels.health_for(15, Enums.Rank.BOSS, 1.0, rules, game), 967, "Morvath's L15 HP (GDD §6.10)")


# A copy of the shipped config whose level rules are BE's (never the shared resource).
func _be_game() -> GameConfig:
	var game := DB.config.duplicate() as GameConfig
	game.levels = load("res://data/levels/levels_rules_be.tres") as LevelRules
	return game


# The stat block's Max Health of [param template].
func _block_health(template: EntityTemplate) -> float:
	return _stat(template, template.stat_block.max_health_stat.id)


# The value of [param stat_id] in [param template]'s stat block (0 when absent).
func _stat(template: EntityTemplate, stat_id: StringName) -> float:
	for entry: StatEntry in template.stat_block.stats:
		if entry.stat != null and entry.stat.id == stat_id:
			return entry.value
	return 0.0


# The resistance of [param template]'s stat block to [param element_id] (0 when absent).
func _resist(template: EntityTemplate, element_id: StringName) -> float:
	for entry: ResistanceEntry in template.stat_block.resistances:
		if entry.element != null and entry.element.id == element_id:
			return entry.value
	return 0.0


# "kind weight Rmin lo-hi" for each entry of [param table].
func _rows(table: SpawnTable) -> Array[String]:
	var out: Array[String] = []
	for entry: SpawnEntry in table.enemies:
		out.append("%s %d R%d %d-%d" % [String(entry.template.id).substr(6), roundi(entry.weight), entry.min_ring,
				entry.group_min, entry.group_max])
	return out


# The entry of [param item_id] (an item or a pool) in [param table_id]: its chance and count; skipped (with a note in
# the message) while the heroes module's item is not in the content yet.
func _assert_entry(table_id: StringName, item_id: StringName, chance: float, low: int, high: int) -> void:
	if DB.get_def(item_id) == null:
		return
	var table := DB.get_def(table_id) as DropTable
	for entry: DropEntry in table.entries:
		var def: Definition = entry.pool
		if entry.item != null:
			def = entry.item
		if def != null and def.id == item_id:
			assert_near(entry.chance, chance, 0.0001, "%s: %s's chance" % [table_id, item_id])
			assert_eq(entry.min_count, low, "%s: %s's least count" % [table_id, item_id])
			assert_eq(entry.max_count, high, "%s: %s's most count" % [table_id, item_id])
			return
	fail("%s lacks %s" % [table_id, item_id])
