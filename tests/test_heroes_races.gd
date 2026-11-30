extends TestCase
## Milestone 17's races (DECISIONS AT17, AT20; ARCHITECTURE §36.3, §36.9): every body names a race, the five races'
## numbers, the bonuses added to the hero's and the members' base values at build, and the XP bonus after the run's
## multiplier for the hero and the members.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func _game() -> GameConfig:
	return DB.config


# A bare level-1 profile (no kit, the Adventurer: no class bonus) of [param body_id].
static func _bare(body_id: String) -> PlayerProfile:
	return PlayerProfile.create(RunFixture.PROFILE_NAME, body_id, false, "2026-10-23")


# The hero of a started run of [param profile].
func _hero_of(profile: PlayerProfile) -> Entity:
	_fx = RunFixture.make(RunFixture.SEED, profile)
	return _fx.run.player


# {short attribute key: value} of [param e]'s five attributes.
func _attributes(e: Entity) -> Dictionary:
	var game := _game()
	return {"str": e.stats.value(game.stat_strength), "dex": e.stats.value(game.stat_dexterity),
		"int": e.stats.value(game.stat_intellect), "wil": e.stats.value(game.stat_willpower),
		"vit": e.stats.value(game.stat_vitality)}


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


# --- The content ---------------------------------------------------------------------------------------------------


func test_every_body_names_a_race_and_every_race_has_a_body() -> void:
	var game := _game()
	var races: Array[StringName] = []
	for race: RaceDef in game.races:
		races.append(race.id)
	assert_eq(races, [&"race.human", &"race.elf", &"race.dwarf", &"race.halfling", &"race.orc"] as Array[StringName])
	var used := {}
	for body: BodyDef in game.bodies:
		assert_not_null(body.race, "%s names a race" % body.id)
		if body.race != null:
			used[body.race.id] = true
			var stem := String(body.id).trim_prefix("body.").split("_")[0]
			assert_eq(String(body.race.id), "race." + stem, "%s is of its own race" % body.id)
	assert_eq(used.size(), 5, "every race has a body")


func test_the_races_hold_the_numbers_of_at17_as_tuned() -> void:
	# Milestone 17 step 4 (AT23): the Elf lost its Vitality -1, the Orc a Vitality point and half its Health Regen.
	var expected := {
		&"race.human": [{"stat.str": 1.0, "stat.dex": 1.0, "stat.int": 1.0, "stat.wil": 1.0, "stat.vit": 1.0}, {}, {},
				0.1],
		&"race.elf": [{"stat.dex": 2.0, "stat.int": 2.0, "stat.wil": 1.0},
				{"stat.evasion": 0.03, "stat.mana_regen": 1.0}, {}, 0.0],
		&"race.dwarf": [{"stat.vit": 3.0, "stat.str": 2.0, "stat.wil": 1.0, "stat.dex": -1.0}, {"stat.armour": 1.0},
				{"element.poison": 0.2}, 0.0],
		&"race.halfling": [{"stat.dex": 3.0, "stat.vit": 1.0, "stat.wil": 1.0, "stat.str": -1.0},
				{"stat.evasion": 0.05, "stat.sneak": 0.25}, {}, 0.0],
		&"race.orc": [{"stat.str": 3.0, "stat.vit": 1.0, "stat.int": -1.0}, {"stat.attack": 1.0, "stat.hp_regen": 0.5},
				{}, 0.0],
	}
	for race: RaceDef in _game().races:
		var want: Array = expected[race.id]
		var attributes := {}
		for entry: StatEntry in race.attributes:
			attributes[String(entry.stat.id)] = entry.value
		var stats := {}
		for entry: StatEntry in race.stats:
			stats[String(entry.stat.id)] = entry.value
		var resists := {}
		for entry: ResistanceEntry in race.resistances:
			resists[String(entry.element.id)] = entry.value
		assert_eq(attributes, want[0], "%s attributes" % race.id)
		assert_eq(stats, want[1], "%s stats" % race.id)
		assert_eq(resists, want[2], "%s resistances" % race.id)
		assert_near(race.xp_bonus, float(want[3]), 0.0001, "%s XP bonus" % race.id)
		assert_false(race.blurb.is_empty(), "%s has a line of flavour" % race.id)


# --- The hero's build ------------------------------------------------------------------------------------------------


func test_a_dwarf_hero_gets_its_race_at_build() -> void:
	var game := _game()
	var hero := _hero_of(_bare("body.dwarf_m"))
	assert_eq(_attributes(hero), {"str": 7.0, "dex": 4.0, "int": 5.0, "wil": 6.0, "vit": 8.0})
	assert_near(hero.stats.hp.maximum(), 61.0, 0.0001, "30 + STR 7 + VIT 8 x 3")
	assert_near(hero.stats.hp.current, 61.0, 0.0001, "full")
	assert_near(hero.stats.value(game.stat_armour), 1.0, 0.0001, "Armour +1")
	assert_near(hero.stats.resistance(_element(&"element.poison")), 0.2, 0.0001, "Poison resistance +20 %")
	assert_near(hero.stats.value(game.stat_mana_regen), 2.75, 0.0001, "1.25 + WIL 6 x 0.25 (step 4)")


func test_an_elf_a_halfling_an_orc_and_a_human_get_theirs() -> void:
	var game := _game()
	var elf := _hero_of(_bare("body.elf_f"))
	assert_eq(_attributes(elf), {"str": 5.0, "dex": 7.0, "int": 7.0, "wil": 6.0, "vit": 5.0})
	assert_near(elf.stats.hp.maximum(), 50.0, 0.0001)
	assert_near(elf.stats.mana.maximum(), 17.0, 0.0001, "10 + INT 7 x 1 (step 4)")
	assert_near(elf.stats.value(game.stat_evasion), 0.03, 0.0001)
	assert_near(elf.stats.value(game.stat_mana_regen), 3.75, 0.0001, "1.25 + 1.5 + the race's 1")
	_fx.dispose()
	var halfling := _hero_of(_bare("body.halfling_m"))
	assert_eq(_attributes(halfling), {"str": 4.0, "dex": 8.0, "int": 5.0, "wil": 6.0, "vit": 6.0})
	assert_near(halfling.stats.value(game.stat_evasion), 0.05, 0.0001)
	assert_near(halfling.stats.value(game.stat_sneak), 0.25, 0.0001)
	_fx.dispose()
	var orc := _hero_of(_bare("body.orc_f"))
	assert_eq(_attributes(orc), {"str": 8.0, "dex": 5.0, "int": 4.0, "wil": 5.0, "vit": 6.0})
	assert_near(orc.stats.hp.maximum(), 56.0, 0.0001)
	assert_near(orc.stats.value(game.stat_attack), 5.0, 0.0001, "Attack 4 + 1")
	assert_near(orc.stats.value(game.stat_hp_regen), 0.5, 0.0001)
	_fx.dispose()
	var human := _hero_of(_bare("body.human_f"))
	assert_eq(_attributes(human), {"str": 6.0, "dex": 6.0, "int": 6.0, "wil": 6.0, "vit": 6.0})
	assert_near(human.stats.hp.maximum(), 54.0, 0.0001)
	assert_near(human.stats.mana.maximum(), 16.0, 0.0001)


func test_the_race_is_not_saved_it_comes_from_the_body() -> void:
	var profile := _bare("body.dwarf_f")
	var data := profile.to_dict()
	assert_false(data.has("race"), "no race key: the body names it")
	assert_eq(PlayerBuilder.race_of(_game(), profile).id, &"race.dwarf")
	profile.body_id = "body.nope"
	assert_eq(PlayerBuilder.race_of(_game(), profile).id, &"race.human", "an unknown body reads as the first body")


# --- XP --------------------------------------------------------------------------------------------------------------


func test_a_human_gains_ten_percent_more_xp_after_the_run_multiplier() -> void:
	_hero_of(_bare("body.human_m"))
	var experience := _fx.run.experience
	assert_eq(experience.gain_for(10), 11)
	assert_eq(experience.gain_for(15), 16, "16.5 rounds half to even")
	experience.multiplier = 10.0
	assert_eq(experience.gain_for(10), 110, "x 10, then x 1.1")
	experience.multiplier = 1.0
	var before := _fx.run.profile.xp
	assert_eq(experience.grant(10), 11)
	assert_eq(_fx.run.profile.xp - before, 11)
	assert_eq(HeroRules.xp_after_race(0, _game().races[0]), 0)


func test_other_races_gain_the_plain_xp() -> void:
	_hero_of(_bare("body.dwarf_m"))
	assert_eq(_fx.run.experience.gain_for(10), 10)


# --- Members ---------------------------------------------------------------------------------------------------------


# A run whose hero (a Dwarf) brings a level-1 Dwarf Guardian (m1) and a level-1 Human Ranger (m2), both stripped of
# their kits.
func _party_run() -> void:
	var profile := _bare("body.dwarf_m")
	var guild := _game().guild
	for spec: Array in [["archetype.guardian", "body.dwarf_m", "Borin", "m1"],
			["archetype.ranger", "body.human_f", "Maelis", "m2"]]:
		var record := CompanionKit.new_record(guild.archetype(spec[0]), null, null, spec[1], spec[2], 1, spec[3])
		record.equipment.clear()
		profile.companions.append(record)
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = PackedStringArray(["m1", "m2"])
	_fx.opening = _fx.run.start()


func _member(uid: String) -> Entity:
	for e: Entity in _fx.run.party.members:
		if e.member_uid == uid:
			return e
	return null


func test_a_member_gets_its_body_s_race_at_build() -> void:
	_party_run()
	var game := _game()
	var guardian := _member("m1")
	assert_not_null(guardian)
	var block := game.guild.archetype("archetype.guardian").base_stats
	var base := {}
	for entry: StatEntry in block.stats:
		base[entry.stat.id] = entry.value
	assert_near(guardian.stats.value(game.stat_strength), float(base[&"stat.str"]) + 2.0, 0.0001, "STR +2")
	assert_near(guardian.stats.value(game.stat_dexterity), float(base[&"stat.dex"]) - 1.0, 0.0001, "DEX -1")
	assert_near(guardian.stats.value(game.stat_vitality), float(base[&"stat.vit"]) + 3.0, 0.0001, "VIT +3")
	assert_near(guardian.stats.value(game.stat_armour), 1.0, 0.0001, "the race's Armour, no kit worn")
	assert_near(guardian.stats.resistance(_element(&"element.poison")), 0.2, 0.0001)
	var ranger := _member("m2")
	assert_near(ranger.stats.value(game.stat_willpower), 6.0, 0.0001, "a Human member: +1 every attribute")


func test_a_human_member_gains_ten_percent_more_xp_and_the_leave_commit_matches() -> void:
	_party_run()
	var profile := _fx.run.profile
	var dwarf := profile.companion("m1")
	var human := profile.companion("m2")
	_fx.run.party.grant_xp(10, 1.0)
	assert_eq(dwarf.xp, 10, "a Dwarf member gains the plain XP")
	assert_eq(human.xp, 11, "a Human member gains 10 % more")
	assert_eq(MemberProgress.race_gain(10, human, _game()), 11)
	assert_eq(MemberProgress.race_gain(10, dwarf, _game()), 10)
	assert_eq(MemberProgress.race_gain(10, null, _game()), 10)
