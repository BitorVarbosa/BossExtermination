extends TestCase
## The roster core (roadmap milestone 1, slice 2; DECISIONS GU5-GU9, GU11, GU12, GU15, GU19, GU27, GU31; ARCHITECTURE
## §20.3, §20.5): the guild content, wages and bench pay, the point allocator, new members' kits, the payroll and its
## fixes, and the day's applicant board (pinned by a golden board).

## The pinned board: ApplicantBoard.roll for [constant BOARD_DAY] and a level-5 hero, one line per applicant
## ([method _board_text]). Re-pin only after an intended change of the draw order or the content it draws from.
const GOLDEN_BOARD := ("0 20261029-0 archetype.cleric body.elf_f L7 +2 Lirael focus.warpriest trait.brave\n"
		+ "1 20261029-1 archetype.rogue body.dwarf_m L4 -1 Korvin focus.cutthroat trait.keeneyed\n"
		+ "2 20261029-2 archetype.ranger body.elf L5 +0 Thaelis focus.hunter trait.cautious")
## The day of the pinned board.
const BOARD_DAY := 20261029

var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild


func after_each() -> void:
	_guild = null


# --- Content -------------------------------------------------------------------------------------------------------


func test_the_guild_content_is_loaded() -> void:
	assert_not_null(_guild, "GameConfig.guild")
	var ids := PackedStringArray()
	for def: CompanionArchetypeDef in _guild.archetypes:
		ids.append(String(def.id))
	assert_eq(ids, PackedStringArray(["archetype.guardian", "archetype.ranger", "archetype.arcanist", "archetype.rogue",
			"archetype.cleric"]), "phase 1 ships three archetypes, phase 3 two more (GU5, GU8)")
	assert_eq(_guild.phase, 3, "phase 3, depth, is on (GU1)")
	assert_eq(_guild.traits.size(), 8, "eight traits (GU9)")
	assert_eq(_guild.roster_cap, 6)
	assert_eq(_guild.taunt_condition.id, &"cond.taunted")
	assert_true(_guild.taunt_condition.is_harmful)
	assert_eq(_guild.hidden_condition.id, &"cond.hidden", "Vanish's condition (GU8, phase 3)")
	assert_false(_guild.hidden_condition.is_harmful)
	assert_eq(_guild.member_template.faction, Enums.Faction.PLAYER, "members are PLAYER faction (GU4)")
	for def: CompanionArchetypeDef in _guild.archetypes:
		assert_eq(def.focus_builds.size(), 2, "%s has two focus builds" % def.id)
		assert_not_null(def.base_stats, "%s has a stat block" % def.id)
		for unlock: SkillUnlock in def.unlocks:
			assert_not_null(unlock.skill, "%s unlocks a skill at %d" % [def.id, unlock.level])
		for item: ItemDef in def.starting_items:
			assert_not_null(item.equippable(), "%s's kit item %s is equippable" % [def.id, item.id])
		assert_false(_guild.names_for(String(DB.config.bodies[0].id)).is_empty())


func test_the_archetypes_match_their_table() -> void:
	var guardian := _guild.archetype("archetype.guardian")
	assert_eq(_total(guardian, &"stat.maxhp"), 40.0, "GU5's total (AT20: the block plus what STR and VIT derive)")
	assert_eq(_total(guardian, &"stat.maxmana"), 10.0)
	assert_eq([_stat(guardian, &"stat.wil"), _stat(guardian, &"stat.vit"), _stat(guardian, &"stat.mana_regen")],
			[5.0, 5.0, 1.25], "the two new attributes and Mana Regen (ARCHITECTURE §36.3; step 4: 1.25)")
	assert_eq(_stat(guardian, &"stat.str"), 7.0)
	assert_eq(guardian.hp_per_level, 1.5, "halved by milestone 17 step 4: two points a level raise Max Health too")
	assert_eq(_unlock_ids(guardian), PackedStringArray(["1 skill.guard", "3 skill.challenge", "6 skill.shieldbash",
			"10 skill.bulwark", "13 skill.ozocubus_armour", "16 skill.statue_form", "20 skill.shatter"]),
			"GU8, then CU20's three spells at levels 13, 16 and 20")
	var ranger := _guild.archetype("archetype.ranger")
	assert_true(ranger.is_ranged)
	assert_eq(_stat(ranger, &"stat.dex"), 8.0)
	assert_eq(_unlock_ids(ranger), PackedStringArray(["3 skill.aimedshot", "6 skill.poisonarrow", "10 skill.volley",
			"13 skill.venom_bolt", "16 skill.swiftness", "20 skill.airstrike"]), "GU8, then CU20")
	var arcanist := _guild.archetype("archetype.arcanist")
	assert_eq(_total(arcanist, &"stat.maxmana"), 30.0)
	assert_eq(arcanist.mp_per_level, 1.0, "halved by milestone 17 step 4")
	assert_eq(arcanist.reserve_skill.id, &"skill.frostbolt")
	assert_eq(arcanist.skills_at(3).size(), 2, "Frost Bolt and Fireball by level 3")


func test_the_bows_are_two_handed_and_grant_their_shot() -> void:
	for pair: Array in [[&"item.shortbow", &"skill.shoot", 5], [&"item.longbow", &"skill.shootlong", 6],
			[&"item.elvenbow", &"skill.shootelven", 6]]:
		var bow := DB.item(pair[0])
		assert_not_null(bow, str(pair[0]))
		assert_eq(bow.equippable().category, Enums.SlotCategory.TWO_HANDED)
		var shot := bow.equippable().granted_skills[0]
		assert_eq(shot.id, pair[1])
		assert_false(shot.is_basic, "Shoot is cast from the hotbar or by the AI, not bumped")
		assert_eq(shot.targeting.max_range, int(pair[2]))
		assert_true(shot.targeting.requires_los)


# --- Wages ---------------------------------------------------------------------------------------------------------


func test_wages_and_bench_pay_follow_the_table() -> void:
	var table := {1: [2, 1], 3: [8, 2], 5: [15, 4], 6: [19, 5], 7: [24, 6], 8: [29, 8], 9: [34, 9], 10: [40, 10],
		11: [46, 12], 12: [53, 14], 15: [75, 19]}
	for level: int in table:
		assert_eq(Payroll.wage(level, null, _guild), int(table[level][0]), "wage at L%d (GU11)" % level)
		assert_eq(Payroll.bench(level, null, _guild), int(table[level][1]), "bench pay at L%d" % level)
		assert_eq(Payroll.wage(level), int(table[level][0]), "the same curve without a config")


func test_the_trait_factor_waits_for_phase_3() -> void:
	var frugal := _guild.trait_def("trait.frugal")
	var greedy := _guild.trait_def("trait.greedy")
	var before := _guild.duplicate() as GuildConfig
	before.phase = 2
	assert_eq(Payroll.wage(10, frugal, before), 40, "before phase 3 traits change nothing (GU9)")
	var later := _guild.duplicate() as GuildConfig
	later.phase = 3
	assert_eq(Payroll.wage(10, frugal, later), 32, "Frugal: 80 %")
	assert_eq(Payroll.bench(10, frugal, later), 8)
	assert_eq(Payroll.wage(10, greedy, later), 48, "Greedy: 120 %")
	assert_eq(Payroll.bench(10, greedy, later), 12)


# --- Points --------------------------------------------------------------------------------------------------------


func test_the_point_allocator_follows_each_focus() -> void:
	assert_eq(_sequence(&"focus.bulwark", 6), "S V D S V S", "STR 2 : DEX 1 : VIT 2 (DECISIONS AT20)")
	assert_eq(_sequence(&"focus.avenger", 3), "S S V", "STR 3 : VIT 1")
	assert_eq(_sequence(&"focus.hunter", 4), "S D V S", "equal shares: STR first")
	assert_eq(_sequence(&"focus.sharpshooter", 4), "D S D V", "ties go to the main attribute")
	assert_eq(_sequence(&"focus.pyromancer", 3), "I I W", "INT 3 : WIL 1")
	assert_eq(_sequence(&"focus.battlemage", 3), "I D V")
	assert_eq(PointAllocator.next_attribute(null, {}), &"strength", "no focus: Strength")


func test_respending_moves_every_point_to_the_new_focus() -> void:
	var member := CompanionRecord.new()
	PointAllocator.spend(member, DB.get_def(&"focus.bulwark") as FocusBuildDef, 6)
	assert_eq([member.strength, member.dexterity, member.intellect, member.vitality], [3, 1, 0, 2])
	PointAllocator.respend(member, DB.get_def(&"focus.avenger") as FocusBuildDef)
	assert_eq([member.strength, member.dexterity, member.intellect, member.vitality], [5, 0, 0, 1])


# --- New members ---------------------------------------------------------------------------------------------------


func test_a_new_member_wears_its_kit_and_spent_its_points() -> void:
	var guardian := _guild.archetype("archetype.guardian")
	var member := CompanionKit.new_record(guardian, null, null, "body.human_m", "Brannoc", 4, "x-1", "2026-10-29")
	assert_eq(member.archetype_id, "archetype.guardian")
	assert_eq(member.focus_id, "focus.bulwark", "the first focus by default")
	assert_eq([member.strength, member.dexterity, member.intellect, member.vitality], [3, 1, 0, 2],
			"six points (two a level, AT20) by Bulwark")
	assert_eq(member.signed_level, 4)
	assert_eq(member.record["signed_on"], "2026-10-29")
	assert_eq(member.equipment, [{"slot": "right_hand", "item": "it.mace"}, {"slot": "left_hand", "item": "it.shield"},
			{"slot": "chest", "item": "it.leather"}] as Array[Dictionary])
	assert_eq(member.belt, [{"slot": 0, "item": "item.healthpotion", "count": 1}] as Array[Dictionary])
	var ranger := CompanionKit.new_record(_guild.archetype("archetype.ranger"), null, null, "body.elf_f", "Sylla", 1,
			"x-2")
	assert_eq(ranger.equipment[0], {"slot": "right_hand", "item": "item.shortbow"}, "the bow takes both hands")
	assert_eq(ranger.equipment.size(), 2)


# --- The payroll ---------------------------------------------------------------------------------------------------


func test_a_payroll_counts_wages_and_bench_pay() -> void:
	var profile := _roster(100, 4, [5, 7, 3])
	var quote := Payroll.quote(profile, PackedStringArray(["m1"]), _guild)
	assert_true(quote.is_payable(), quote.reason)
	assert_eq(quote.wages, 15, "m1 at L5 comes")
	assert_eq(quote.bench, 6 + 2, "m2 at L7 and m3 at L3 stay home")
	assert_eq(quote.total, 23)
	assert_eq(quote.short, 0)
	assert_eq(quote.wage_names(), "M1 15")
	assert_eq(quote.bench_names(), "M2 6, M3 2")
	var paid := Payroll.pay(profile, PackedStringArray(["m1"]), _guild)
	assert_eq(paid.paid, 23)
	assert_eq(profile.gold, 77)
	assert_eq(profile.companion("m1").record["paid_total"], 15)
	assert_eq(profile.companion("m1").record["runs"], 1, "it came")
	assert_eq(profile.companion("m2").record["paid_total"], 6)
	assert_eq(profile.companion("m2").record["runs"], 0)
	assert_eq(profile.party_last, ["m1"] as Array[String])


func test_a_party_the_treasury_cannot_pay_is_refused() -> void:
	var profile := _roster(20, 4, [5, 7, 3])
	var quote := Payroll.quote(profile, PackedStringArray(["m1", "m2"]), _guild)
	assert_eq(quote.total, 15 + 24 + 2)
	assert_eq(quote.short, 21)
	assert_eq(quote.reason, "Your treasury holds 20: this payroll is 41.")
	var paid := Payroll.pay(profile, PackedStringArray(["m1", "m2"]), _guild)
	assert_false(paid.is_payable())
	assert_eq(profile.gold, 20, "nothing was paid")
	assert_eq(profile.party_last, [] as Array[String])


func test_party_rules_refuse_with_reasons() -> void:
	var profile := _roster(500, 1, [5, 7, 3])
	assert_eq(Payroll.quote(profile, PackedStringArray(["m1", "m2"]), _guild).reason, "Your party has room for 1.",
			"one slot at hero level 1 (GU19)")
	profile.level = 4
	assert_eq(Payroll.quote(profile, PackedStringArray(["m1", "m2"]), _guild).reason, "", "two at level 4")
	profile.level = 8
	assert_eq(Payroll.quote(profile, PackedStringArray(["m1", "m2", "m3"]), _guild).reason, "",
			"three at level 8 (the third slot, phase 3)")
	assert_eq(Payroll.quote(profile, PackedStringArray(["zz"]), _guild).reason, Payroll.NOT_IN_GUILD_REASON)
	assert_eq(Payroll.quote(profile, PackedStringArray(["m1", "m1"]), _guild).reason, Payroll.TWICE_REASON)
	profile.companion("m2").state = CompanionRecord.STATE_WOUNDED
	assert_eq(Payroll.quote(profile, PackedStringArray(["m2"]), _guild).reason, "M2 is wounded and sits this run out.")
	assert_eq(_guild.slots_for_level(1), 1)
	assert_eq(_guild.slots_for_level(3), 1)
	assert_eq(_guild.slots_for_level(4), 2)
	assert_eq(_guild.slots_for_level(9), 3, "three from level 8 (phase 3)")


func test_a_solo_run_pays_what_it_can_and_owes_the_rest() -> void:
	var profile := _roster(7, 1, [7, 5, 3])
	var quote := Payroll.pay(profile, PackedStringArray(), _guild)
	assert_true(quote.is_payable(), "a solo run is always allowed (GU12)")
	assert_eq(quote.total, 6 + 4 + 2)
	assert_eq(quote.paid, 6, "M1's 6 fits; then 1 is left, too little for M2's 4 or M3's 2")
	assert_eq(profile.gold, 1)
	assert_eq(profile.companion("m1").owed, 0)
	assert_eq(profile.companion("m2").owed, 1, "owed one run")
	assert_eq(profile.companion("m3").owed, 1)


func test_a_wounded_member_heals_by_sitting_a_run_out() -> void:
	var profile := _roster(100, 4, [5, 7])
	profile.companion("m2").state = CompanionRecord.STATE_WOUNDED
	var quote := Payroll.pay(profile, PackedStringArray(["m1"]), _guild)
	assert_true(quote.is_payable())
	assert_eq(quote.bench, 6, "a wounded member draws bench pay (GU12)")
	assert_false(profile.companion("m2").is_wounded(), "it sat this run out (GU28, before phase 2's recovery)")


func test_fixes_list_the_cheapest_parties_that_fit() -> void:
	var profile := _roster(30, 4, [7, 5, 2])
	var party := PackedStringArray(["m1", "m2"])
	var quote := Payroll.quote(profile, party, _guild)
	assert_eq(quote.total, 24 + 15 + 2, "wages 24 and 15, M3's bench pay 2")
	assert_eq(quote.short, 11)
	var labels := PackedStringArray()
	for fix: Dictionary in Payroll.fixes(profile, party, _guild):
		labels.append("%s · %d · %d left" % [fix["label"], fix["total"], fix["left"]])
	assert_eq(labels, PackedStringArray(["M2 stays home · 30 · 0 left", "M1 stays home · 23 · 7 left",
			"Go solo · 12 · 18 left"]), "drops first, the dearest party left first, then solo (UI_DESIGN 13.8)")
	var four := Payroll.fixes(profile, party, _guild, 4)
	assert_eq(four[2]["label"], "M3 instead of M1", "then the swaps")
	assert_eq(four[2]["total"], 26)
	assert_true(Payroll.fixes(profile, PackedStringArray(["m3"]), _guild).is_empty(), "a payable party needs no fix")


# --- Applicants ----------------------------------------------------------------------------------------------------


func test_the_applicant_board_is_the_same_for_the_same_day() -> void:
	var first := ApplicantBoard.roll(_guild, DB.config.bodies, BOARD_DAY, 5)
	var second := ApplicantBoard.roll(_guild, DB.config.bodies, BOARD_DAY, 5)
	assert_eq(_board_text(first), _board_text(second), "same day, same board (GU15, GU31)")
	assert_eq(first.size(), 3)
	var archetypes := {}
	var offsets: Array[int] = []
	for applicant: Applicant in first:
		archetypes[applicant.record.archetype_id] = true
		offsets.append(applicant.offset)
		assert_eq(applicant.record.level, maxi(1, 5 + applicant.offset))
		assert_eq(applicant.record.uid, "%d-%d" % [BOARD_DAY, applicant.index])
		assert_false(applicant.record.name.is_empty())
	assert_eq(archetypes.size(), 3, "three different archetypes")
	offsets.sort()
	assert_eq(offsets, [-1, 0, 2] as Array[int], "one each of -1, 0 and +2")
	var low := ApplicantBoard.roll(_guild, DB.config.bodies, BOARD_DAY, 1)
	for applicant: Applicant in low:
		assert_true(applicant.record.level >= 1, "a level is never below 1")
	assert_ne(_board_text(ApplicantBoard.roll(_guild, DB.config.bodies, BOARD_DAY + 1, 5)), _board_text(first),
			"another day, another board")


func test_the_board_of_a_pinned_day() -> void:
	var text := _board_text(ApplicantBoard.roll(_guild, DB.config.bodies, BOARD_DAY, 5))
	if GOLDEN_BOARD.is_empty():
		fail("GOLDEN_BOARD is not pinned yet:\n%s" % text)
		return
	assert_eq(text, GOLDEN_BOARD, "the draw order of ApplicantBoard (re-pin only after an intended change)")


# --- helpers -------------------------------------------------------------------------------------------------------


func _stat(def: CompanionArchetypeDef, stat_id: StringName) -> float:
	for entry: StatEntry in def.base_stats.stats:
		if entry.stat != null and entry.stat.id == stat_id:
			return entry.value
	return -1.0


func _unlock_ids(def: CompanionArchetypeDef) -> PackedStringArray:
	var out := PackedStringArray()
	for unlock: SkillUnlock in def.unlocks:
		out.append("%d %s" % [unlock.level, unlock.skill.id])
	return out


# The first [param count] points of [param focus_id] as "S D S…".
func _sequence(focus_id: StringName, count: int) -> String:
	var focus := DB.get_def(focus_id) as FocusBuildDef
	var member := CompanionRecord.new()
	var out := PackedStringArray()
	for i: int in count:
		var attribute := PointAllocator.next_attribute(focus, PointAllocator.points_of(member))
		out.append(String(attribute).substr(0, 1).to_upper())
		PointAllocator.spend(member, focus, 1)
	return " ".join(out)


# A profile at hero [param level] with [param gold] and one Guardian per entry of [param levels], uids m1, m2…
func _roster(gold: int, level: int, levels: Array) -> PlayerProfile:
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	profile.gold = gold
	profile.level = level
	for i: int in levels.size():
		var member := CompanionRecord.new()
		member.uid = "m%d" % (i + 1)
		member.name = "M%d" % (i + 1)
		member.archetype_id = "archetype.guardian"
		member.level = int(levels[i])
		profile.companions.append(member)
	return profile


static func _board_text(board: Array[Applicant]) -> String:
	var lines := PackedStringArray()
	for applicant: Applicant in board:
		var member := applicant.record
		lines.append("%d %s %s %s L%d %+d %s %s %s" % [applicant.index, member.uid, member.archetype_id, member.body_id,
				member.level, applicant.offset, member.name, member.focus_id, member.trait_id])
	return "\n".join(lines)


# The total of [param stat_id] a member of [param def] has at level 1 with no point spent: the block's value plus
# what the attributes derive (DECISIONS AT4, AT20), the number GU5's table gives.
func _total(def: CompanionArchetypeDef, stat_id: StringName) -> float:
	var stats := StatsComponent.new()
	stats.build_from(def.base_stats, DB.config)
	var value := stats.value(stat_id)
	stats.dispose()
	return value
