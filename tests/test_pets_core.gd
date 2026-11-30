extends TestCase
## The pets' core (roadmap milestone 12, slice 1; DECISIONS PE3, PE7, PE8, PE9, PE10, PE14, PE17, PE18,
## PE22, PE23; ARCHITECTURE §31.2, §31.3, §31.5): the three kinds and their templates as content and the validator;
## PetRecord round trips; the meal (the bag, hungry), the payday (the meal taken, the wounded pets at home healed, the
## last pet), its refusals; releasing; names, uids and PetProgress. BE phase A2 removed DD's save (its schema, the
## payroll's write, the run end's record) and the guild hall's kitchen.

func _rules() -> PetRules:
	return DB.config.pets


# A level-9 profile named Aria without food in the bag, keeping [param pets] pets (Nibbles the rat first).
func _aria(pets: int = 1) -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.name = "Aria"
	_clear_food(profile)
	var names := ["Nibbles", "Flit", "Hiss"]
	var kinds := ["pet.rat", "pet.bat", "pet.adder"]
	for i: int in pets:
		profile.pets.append(PetOps.new_record(_rules().species_def(StringName(kinds[i])), names[i], "pet-1-%d" % i,
				"2026-11-26", "Basic Ruins, floor 1"))
	return profile


func _clear_food(profile: PlayerProfile) -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in profile.bag:
		if not _rules().is_food(StringName(str(entry.get("item", "")))):
			kept.append(entry)
	profile.bag = kept


func _give_bread(profile: PlayerProfile, slot: int, count: int) -> void:
	profile.bag.append({"slot": slot, "item": "it.bread", "count": count})


func _bread_count(profile: PlayerProfile) -> int:
	var total := 0
	for entry: Dictionary in profile.bag:
		if str(entry.get("item", "")) == "it.bread":
			total += int(entry.get("count", 0))
	return total


# --- the content ---------------------------------------------------------------------------------------------------


func test_the_rules_hold_the_port_s_three_kinds_tamed_from_the_animals() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.pets is set")
	assert_eq(rules.id, PetRules.ID)
	assert_eq(rules.keep, 3)
	assert_eq(rules.xp_percent, 50)
	assert_eq(rules.max_level, 10)
	assert_eq(rules.names.size(), 24)
	assert_true(rules.is_food(&"it.bread"))
	assert_false(rules.is_food(&"it.heal"))
	assert_eq(rules.food_name(), "Stale Bread")
	var expected := {&"pet.rat": [&"enemy.rat2", 10.0, 4.0], &"pet.bat": [&"enemy.bat", 7.0, 3.0],
		&"pet.adder": [&"enemy.adder", 9.0, 3.0]}
	# DECISIONS CU11: the port's three first, then pets.tsv's nine (test_hordes_named.gd).
	assert_eq(rules.species.size(), 12)
	for kind: PetSpeciesDef in rules.species.slice(0, 3):
		var row: Array = expected[kind.id]
		assert_eq(kind.tamed_from.id, row[0])
		assert_eq(rules.species_for(row[0]), kind, "found by its enemy")
		assert_eq(kind.hp_per_level, row[2])
		assert_eq(kind.attack_per_level, 1.0)
		assert_eq(kind.template.faction, Enums.Faction.PLAYER, "the pet is on the party's side")
		assert_null(kind.template.behavior, "no enemy behaviour")
		assert_eq(kind.template.kind.kind_tag, &"pet")
		assert_eq(kind.template.texture, kind.tamed_from.texture, "the animal's tile")
		assert_eq(kind.template.basic_skill, kind.tamed_from.basic_skill, "the animal's attack")
		assert_eq(kind.template.stat_block, kind.tamed_from.stat_block)
		assert_eq(kind.template.xp_reward, 0)
		var block := kind.template.stat_block
		var hp := 0.0
		for entry: StatEntry in block.stats:
			if entry.stat == block.max_health_stat:
				hp = entry.value
		assert_eq(hp, row[1], "%s starts at its HP" % kind.id)
		assert_false(kind.blurb.is_empty())
		assert_eq(DB.get_def(kind.id), kind)
	assert_null(rules.species_for(&"enemy.goblin"), "a goblin is no pet")
	assert_eq(rules.tameable_text(), "a Giant Rat, a Giant Bat or 10 other animals")
	assert_eq(DB.check(rules).size(), 0, "the shipped rules pass the validator")


func test_the_validator_refuses_broken_rules() -> void:
	var broken := _rules().duplicate() as PetRules
	broken.keep = 0
	broken.xp_percent = 120
	broken.names = PackedStringArray()
	var problems := DB.check(broken)
	assert_true(problems.size() >= 3, "keep, percent and names: %s" % [problems])
	var twice := _rules().duplicate() as PetRules
	var same: Array[PetSpeciesDef] = [_rules().species[0], _rules().species[0]]
	twice.species = same
	assert_true(DB.check(twice).size() >= 1, "two kinds tamed from the same enemy")
	var kind := _rules().species[0].duplicate() as PetSpeciesDef
	kind.template = _rules().species[0].tamed_from
	assert_true(DB.check(kind).size() >= 1, "an enemy template is no pet template")


# --- the record and the save ---------------------------------------------------------------------------------------


func test_a_pet_record_round_trips_and_never_fails() -> void:
	var pet := PetOps.new_record(_rules().species[0], "Nibbles", "pet-20261126-41", "2026-11-26",
			"Basic Ruins, floor 1")
	pet.level = 3
	pet.xp = 40
	pet.state = PetRecord.WOUNDED
	pet.record["kills"] = 11
	var data := pet.to_dict()
	assert_eq(data.keys(), ["uid", "name", "species", "level", "xp", "state", "record"])
	var again := PetRecord.from_dict(JSON.parse_string(JSON.stringify(data)))
	assert_eq(again.to_dict(), data, "the same after a trip through JSON")
	assert_true(again.is_wounded())
	var odd := PetRecord.from_dict({"uid": "x", "species": "pet.gone", "level": -4, "xp": "lots", "state": 7,
		"record": "none"})
	assert_eq(odd.species_id, "pet.gone", "an unknown kind is kept (S1)")
	assert_eq(odd.level, 1)
	assert_eq(odd.xp, 0)
	assert_eq(odd.state, PetRecord.READY)
	assert_eq(odd.record, PetRecord.default_record())


# --- the meal and the payday ---------------------------------------------------------------------------------------


func test_the_meal_comes_from_the_kitchen_else_the_bag_else_none() -> void:
	var profile := _aria()
	assert_eq(PetOps.meal_source(profile, _rules()), &"", "no bread, no kitchen: hungry")
	assert_eq(PetOps.come_reason(profile, "pet-1-0", _rules()), "Nibbles is hungry: carry a Stale Bread.")
	assert_true(PetOps.ready_pets(profile, _rules()).is_empty())
	_give_bread(profile, 7, 2)
	_give_bread(profile, 4, 1)
	assert_eq(PetOps.food_slot(profile, _rules()), 4, "the first stack in bag order")
	assert_eq(PetOps.meal_source(profile, _rules()), PetOps.MEAL_BAG)
	assert_eq(PetOps.come_reason(profile, "pet-1-0", _rules()), "")
	profile.pets[0].state = PetRecord.WOUNDED
	assert_eq(PetOps.come_reason(profile, "pet-1-0", _rules()), "Nibbles is wounded: it sits out this run.")
	assert_eq(PetOps.come_reason(profile, "pet-9", _rules()), PetOps.UNKNOWN_REASON)


func test_the_payday_takes_one_bread_heals_the_pets_at_home_and_sets_the_last_pet() -> void:
	var profile := _aria(3)
	_give_bread(profile, 5, 2)
	profile.pets[2].state = PetRecord.WOUNDED
	assert_eq(PetOps.payday(profile, "pet-1-0", _rules())["reason"], "")
	assert_eq(_bread_count(profile), 1, "one Stale Bread eaten")
	assert_eq(profile.pet_last, "pet-1-0")
	assert_false(profile.pet("pet-1-2").is_wounded(), "the wounded adder sat the run out at home (PE10)")
	assert_eq(PetOps.payday(profile, "pet-1-1", _rules())["reason"], "")
	assert_eq(_bread_count(profile), 0, "the emptied stack leaves the bag")
	assert_eq(profile.pet_last, "pet-1-1")
	assert_eq(PetOps.payday(profile, "pet-1-0", _rules())["reason"], "Nibbles is hungry: carry a Stale Bread.",
			"refused, nothing changed")
	assert_eq(profile.pet_last, "pet-1-1")
	assert_eq(PetOps.payday(profile, "", _rules())["reason"], "", "a run without a pet")
	assert_eq(profile.pet_last, "", "no pet came")


func test_a_wounded_pet_cannot_come_and_a_payday_without_pet_rules_keeps_it() -> void:
	var profile := _aria()
	_give_bread(profile, 2, 1)
	profile.pets[0].state = PetRecord.WOUNDED
	assert_eq(PetOps.payday(profile, "pet-1-0", _rules())["reason"], "Nibbles is wounded: it sits out this run.")
	assert_eq(PetOps.payday(profile, "", null)["reason"], "", "no pet rules: nothing to do")
	assert_true(profile.pet("pet-1-0").is_wounded(), "PE16: the pets are kept untouched")
	assert_eq(PetOps.payday(profile, "pet-9", _rules())["reason"], PetOps.UNKNOWN_REASON)


# --- releasing ----------------------------------------------------------------------------------------------------


func test_releasing_a_pet_is_final_and_clears_the_last_pet() -> void:
	var profile := _aria(2)
	profile.pet_last = "pet-1-0"
	assert_eq(PetOps.release(profile, "pet-1-0"), "")
	assert_eq(profile.pets.size(), 1)
	assert_null(profile.pet("pet-1-0"))
	assert_eq(profile.pet_last, "")
	assert_eq(PetOps.release(profile, "pet-1-0"), PetOps.UNKNOWN_REASON)
	assert_eq(PetOps.RELEASED_LINE % "Nibbles", "Nibbles is free.")


# --- names, uids and levels ----------------------------------------------------------------------------------------


func test_names_take_the_first_free_one_from_the_round() -> void:
	var rules := _rules()
	var profile := _aria(0)
	assert_eq(PetOps.name_for(rules, profile, 0), "Nibbles")
	assert_eq(PetOps.name_for(rules, profile, 25), "Flit", "the round mod the table")
	profile.pets.append(PetOps.new_record(rules.species[0], "Flit", "a", "", ""))
	assert_eq(PetOps.name_for(rules, profile, 1), "Hiss", "a name in use is skipped")
	assert_eq(PetOps.name_for(rules, profile, 23, PackedStringArray(["Fang"])), "Nibbles", "and it wraps round")
	assert_eq(PetOps.uid_for(profile, 20261126, 41), "pet-20261126-41")
	profile.pets.append(PetOps.new_record(rules.species[0], "Hiss", "pet-20261126-41", "", ""))
	profile.pets.append(PetOps.new_record(rules.species[0], "Tuft", "pet-20261126-41-2", "", ""))
	assert_eq(PetOps.uid_for(profile, 20261126, 41), "pet-20261126-41-3", "made unique (PE18)")
	assert_eq(PetOps.species_name(rules, "pet.adder"), "Adder")
	assert_eq(PetOps.species_name(rules, "pet.gone"), "pet.gone")
	assert_false(PetOps.can_keep(profile, rules), "three kept")


func test_a_pet_gains_half_a_members_xp_up_to_level_10() -> void:
	var rules := _rules()
	var curve := DB.config.progression.level_curve
	assert_eq(PetProgress.gain_for(50, rules), 25)
	assert_eq(PetProgress.gain_for(5, rules), 2, "2.5 rounds half to even")
	assert_eq(PetProgress.gain_for(7, rules), 4, "3.5 rounds half to even")
	assert_eq(PetProgress.gain_for(0, rules), 0)
	var pet := PetOps.new_record(rules.species[0], "Nibbles", "u", "", "")
	var needed := curve.xp_for_next(1)
	assert_eq(PetProgress.add_xp(pet, needed - 1, curve, rules), 0)
	assert_eq(PetProgress.add_xp(pet, 1, curve, rules), 1, "a level")
	assert_eq(pet.level, 2)
	assert_eq(pet.xp, 0)
	assert_eq(PetProgress.add_xp(pet, 1000000000, curve, rules), 8, "up to the cap")
	assert_eq(pet.level, 10)
	assert_eq(pet.xp, 0, "the XP stays 0 at the cap")
	assert_eq(PetProgress.add_xp(pet, 50, curve, rules), 0)
	assert_eq(pet.xp, 0)
