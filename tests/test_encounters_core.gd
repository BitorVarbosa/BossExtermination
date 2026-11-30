extends TestCase
## The encounters' core (roadmap milestone 13, slice 1; DECISIONS EN3 to EN6, EN9 to EN11, EN13, EN15 to EN17, EN19;
## ARCHITECTURE §32.3, §32.4, §32.6): the content and its validator, the floor's roll (the rate, the kinds left out
## without their rules, the same encounter for the same seed), the placement (never room 0 or the goal room, never a
## corridor, a choke or beside a fixed prop, nothing cut off), the stream contract (a floor without its prop is the
## floor without encounters), the prices, the Grateful trait outside the board's draw, the schema 7 migration and the
## grateful list's round trip, signing a grateful applicant.

const SEEDS := 160


func _rules() -> EncounterRules:
	return DB.config.encounters


# A copy of the shipped config without the encounters' rules (EN17).
func _plain() -> GameConfig:
	var plain := DB.config.duplicate() as GameConfig
	plain.encounters = null
	return plain


# Builds floor [param f] of [param run_seed] on [param game] (null: DB.config); returns [floor, run].
func _build(run_seed: int, f: int = 0, game: GameConfig = null) -> Array:
	var run := DungeonAiWorld.make_build_run(run_seed)
	if game != null:
		run.game = game
	return [FloorBuilder.build(run, f), run]


# Every live entity of [param run] but the encounter's prop and the decoration props (CU31) and traps (FR6) placed
# after it: id, template, cell and loot names.
static func _entities_text(run: RunSession) -> String:
	var lines := PackedStringArray()
	for e: Entity in DungeonAiWorld.spawned(run):
		if e.encounter != null or e.champion != null or Dressing.is_decoration(e) or Traps.is_trap(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append(stack.def.display_name if stack.def != null else "-")
		lines.append("%d %s %s %s" % [e.id, String(e.template.id) if e.template != null else "-", e.cell,
				",".join(loot)])
	return "\n".join(lines)


# The cells reachable from [param origin] walking 8-way over walkable terrain not taken by a blocking entity that never
# moves (a chest, a pillar, a prop), without cutting corners.
static func _reach(dfloor: DungeonFloor, origin: Vector2i) -> Dictionary:
	var seen := {origin: true}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for d: Vector2i in Dir8.ALL8:
			var next := cell + d
			if seen.has(next) or not dfloor.is_walkable(next) or not dfloor.corner_ok(cell, next):
				continue
			var blocker := dfloor.occupancy.blocker_at(next)
			seen[next] = true
			if blocker != null and not blocker.can_move:
				continue
			queue.append(next)
	return seen


# --- content -------------------------------------------------------------------------------------------------------


func test_the_rules_hold_the_four_kinds_and_their_props() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.encounters")
	assert_eq(rules.id, EncounterRules.ID)
	assert_eq(rules.kinds.size(), 4)
	for kind: int in [Enums.EncounterKind.PRISONER, Enums.EncounterKind.MERCHANT, Enums.EncounterKind.FOUNTAIN,
			Enums.EncounterKind.ALTAR]:
		var def := rules.kind_def(kind)
		assert_not_null(def, "kind %d" % kind)
		assert_eq(def.template.interact, Enums.InteractKind.ENCOUNTER)
		assert_eq(def.template.faction, Enums.Faction.NEUTRAL)
		assert_null(def.template.stat_block, "a prop cannot be hurt (EN2)")
		assert_false(def.template.can_move)
		assert_true(def.template.blocks_movement)
		assert_false(def.discovery.is_empty())
	assert_not_null(rules.kind_def(Enums.EncounterKind.FOUNTAIN).template.open_texture, "the dry fountain")
	assert_not_null(rules.kind_def(Enums.EncounterKind.ALTAR).template.open_texture, "the cold altar")
	assert_eq(rules.chance, 0.25)
	assert_eq(rules.merchant_wares, 3)
	assert_eq(rules.merchant_percent, 125)
	assert_eq(rules.altar_percent(Enums.Rarity.RARE), 30)
	assert_eq(rules.altar_percent(Enums.Rarity.EPIC), 50)
	assert_eq(rules.grateful_max, 3)


func test_the_curse_never_fades_and_stacks_to_three() -> void:
	var curse := _rules().curse
	assert_eq(curse.id, &"cond.cursed")
	assert_eq(curse.max_stacks, 3)
	assert_eq(curse.decay, Enums.DecayMode.NONE)
	assert_true(curse.is_harmful, "a cleanse lifts it (EN12)")


func test_the_grateful_trait_is_found_but_never_rolled_for_the_board() -> void:
	var guild := DB.config.guild
	var grateful := _rules().prisoner_trait
	assert_eq(grateful.id, &"trait.grateful")
	assert_eq(grateful.wage_percent, 75)
	assert_false(guild.traits.has(grateful), "the board's draw is over GuildConfig.traits only (EN10)")
	assert_eq(guild.traits.size(), 8)
	assert_eq(guild.trait_def("trait.grateful"), grateful, "trait_def searches extra_traits")
	var record := CompanionKit.new_record(guild.archetype("archetype.ranger"), null, grateful, "body.human_m",
			"Garrick", 9, "g1")
	var plain := CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null, "body.human_m", "Garrick", 9,
			"g2")
	assert_eq(Payroll.wage_of(record, guild), 26, "34 at level 9, -25 % (rounded half up)")
	assert_eq(Payroll.wage_of(plain, guild), 34)


func test_the_validator_accepts_the_shipped_content() -> void:
	var problems := DB.check(_rules())
	assert_eq(problems, PackedStringArray(), "the rules")
	for def: EncounterDef in _rules().kinds:
		assert_eq(DB.check(def), PackedStringArray(), String(def.id))


func test_the_validator_refuses_a_kind_twice_and_a_prop_with_stats() -> void:
	var rules := _rules().duplicate() as EncounterRules
	rules.kinds = [_rules().kinds[0], _rules().kinds[0]]
	assert_true(DB.check(rules).size() > 0, "a kind twice")
	var def := _rules().kinds[0].duplicate() as EncounterDef
	def.template = DB.get_def(&"enemy.goblin") as EntityTemplate
	assert_true(DB.check(def).size() > 0, "a prop with stats")


# --- the roll ------------------------------------------------------------------------------------------------------


func test_about_one_floor_in_four_rolls_an_encounter_and_every_kind_appears() -> void:
	var hits := 0
	var kinds := {}
	for s: int in SEEDS:
		var built := _build(1000 + s)
		var dfloor: DungeonFloor = built[0]
		if dfloor.encounter != null:
			hits += 1
			kinds[dfloor.encounter.kind()] = true
		DungeonAiWorld.teardown(built[1])
	var rate := float(hits) / SEEDS
	assert_true(rate > 0.15 and rate < 0.35, "EN4: about 25 %% of floors, got %.2f" % rate)
	assert_eq(kinds.size(), 4, "all four kinds appear over %d floors" % SEEDS)


func test_the_same_seed_rolls_the_same_encounter() -> void:
	for s: int in 40:
		var a := _build(2000 + s, 1)
		var b := _build(2000 + s, 1)
		var ea: Encounter = (a[0] as DungeonFloor).encounter
		var eb: Encounter = (b[0] as DungeonFloor).encounter
		assert_eq(ea == null, eb == null)
		if ea != null:
			assert_eq(ea.def, eb.def)
			assert_eq(ea.cell, eb.cell)
			assert_eq(ea.member_name, eb.member_name)
			assert_eq(ea.prices, eb.prices)
			assert_eq(ea.wares.size(), eb.wares.size())
			for i in ea.wares.size():
				assert_eq(ea.wares[i].def.display_name, eb.wares[i].def.display_name)
			if ea.offer != null:
				assert_eq(ea.offer.def.display_name, eb.offer.def.display_name)
		DungeonAiWorld.teardown(a[1])
		DungeonAiWorld.teardown(b[1])


func test_a_floor_without_its_prop_is_the_floor_without_encounters() -> void:
	var compared := 0
	for s: int in SEEDS:
		for f: int in 2:
			var with := _build(3000 + s, f)
			var without := _build(3000 + s, f, _plain())
			var dfloor: DungeonFloor = with[0]
			assert_null((without[0] as DungeonFloor).encounter, "no encounter without the rules (EN17)")
			if dfloor.encounter != null:
				compared += 1
				assert_eq(_entities_text(with[1]), _entities_text(without[1]),
						"EN16: seed %d floor %d keeps every other entity, id and loot" % [3000 + s, f])
			DungeonAiWorld.teardown(with[1])
			DungeonAiWorld.teardown(without[1])
	assert_true(compared > 20, "enough floors with an encounter were compared (%d)" % compared)


func test_the_kinds_without_their_rules_are_left_out() -> void:
	var built := _build(12345)
	var run: RunSession = built[1]
	var dfloor: DungeonFloor = built[0]
	assert_eq(EncounterRoll.kinds_for(run, dfloor, _rules()).size(), 4)
	var no_guild := DB.config.duplicate() as GameConfig
	no_guild.guild = null
	run.game = no_guild
	for def: EncounterDef in EncounterRoll.kinds_for(run, dfloor, _rules()):
		assert_ne(def.kind, Enums.EncounterKind.PRISONER, "the prisoner needs the guild (EN4)")
	var no_market := DB.config.duplicate() as GameConfig
	no_market.market = null
	run.game = no_market
	for def: EncounterDef in EncounterRoll.kinds_for(run, dfloor, _rules()):
		assert_ne(def.kind, Enums.EncounterKind.MERCHANT, "the merchant needs the Market (EN4)")
	DungeonAiWorld.teardown(run)


# --- placement -----------------------------------------------------------------------------------------------------


func test_a_prop_stands_in_an_eligible_room_and_cuts_nothing_off() -> void:
	var placed := 0
	for s: int in SEEDS:
		for f: int in 2:
			var built := _build(4000 + s, f)
			var dfloor: DungeonFloor = built[0]
			var encounter := dfloor.encounter
			if encounter == null:
				DungeonAiWorld.teardown(built[1])
				continue
			placed += 1
			var cell := encounter.cell
			var room := dfloor.room_at(cell)
			assert_ne(room, 0, "never the entrance room (EN6)")
			assert_ne(room, dfloor.room_at(FloorBuilder.goal_cell(dfloor)), "never the goal room")
			assert_eq(room, encounter.room)
			assert_false(dfloor.is_corridor(cell))
			assert_false(Spawner.is_reserved(dfloor, cell))
			var props := 0
			for e: Entity in dfloor.occupancy.at(cell):
				if e.encounter == encounter:
					props += 1
			assert_eq(props, 1, "the prop on its cell")
			for d: Vector2i in Dir8.ALL8:
				var blocker := dfloor.occupancy.blocker_at(cell + d)
				assert_true(blocker == null or blocker.can_move, "no fixed prop beside it")
			var reach := _reach(dfloor, dfloor.spawn)
			for e: Entity in DungeonAiWorld.spawned(built[1]):
				if e.interact != Enums.InteractKind.NONE and e.encounter == null:
					var near := false
					for d: Vector2i in Dir8.ALL8:
						if reach.has(e.cell + d) and dfloor.is_walkable(e.cell + d):
							near = true
					assert_true(near or reach.has(e.cell), "seed %d floor %d: %s still reachable" % [4000 + s, f,
							e.template.id])
			var beside := false
			for d: Vector2i in Dir8.ALL8:
				if reach.has(cell + d):
					beside = true
			assert_true(beside, "the prop can be reached")
			DungeonAiWorld.teardown(built[1])
	assert_true(placed > 20, "enough props were placed (%d)" % placed)


func test_the_placement_cell_is_the_free_cell_nearest_the_centre() -> void:
	var rows: Array[String] = [
		"##########",
		"#....#####",
		"#....#####",
		"#........#",
		"#....#...#",
		"#....#...#",
		"#....#...#",
		"##########",
	]
	var dfloor := DungeonAiWorld.floor_from_rows(rows)
	dfloor.rooms.assign([Rect2i(1, 1, 4, 6), Rect2i(6, 3, 3, 4)])
	dfloor.spawn = Vector2i(2, 2)
	dfloor.exit = Vector2i(1, 1)
	var centre := RawMap.room_center(dfloor.rooms[1])
	assert_eq(EncounterRoll.placement_cell(dfloor, 1), centre, "the centre when it is free")
	var pillar := DungeonAiWorld.make_run(dfloor)
	pillar.factory.spawn(DB.get_def(&"prop.pillar") as EntityTemplate, centre + Vector2i(1, 0), {"dfloor": dfloor})
	var moved := EncounterRoll.placement_cell(dfloor, 1)
	assert_ne(moved, centre, "never beside a fixed prop (EN6)")
	assert_ne(moved, FloorBuilder.NO_CELL)
	assert_true(Dir8.chebyshev(moved, centre + Vector2i(1, 0)) > 1, "away from the pillar")
	assert_eq(EncounterRoll.placement_cell(dfloor, 5), FloorBuilder.NO_CELL, "no such room")
	DungeonAiWorld.teardown(pillar)


# --- prices --------------------------------------------------------------------------------------------------------


func test_the_merchant_asks_a_quarter_more_than_the_value() -> void:
	var rules := _rules()
	assert_eq(EncounterRoll.price_of(DB.get_def(&"it.longsword") as ItemDef, rules), 60, "48 x 1.25")
	assert_eq(EncounterRoll.price_of(DB.get_def(&"it.ringmail") as ItemDef, rules), 56, "45 x 1.25 = 56.25")
	assert_eq(EncounterRoll.price_of(DB.get_def(&"it.ringint") as ItemDef, rules), 144, "115 x 1.25 = 143.75")
	assert_eq(EncounterRoll.price_of(DB.get_def(&"it.leather") as ItemDef, rules), 25, "20 x 1.25")


func test_the_altar_pool_is_the_chest_pool_s_gear() -> void:
	var built := _build(12345)
	var pool := EncounterRoll.altar_pool(built[0])
	assert_true(pool.size() > 10)
	for def: ItemDef in pool:
		assert_true(SmithRules.is_gear(def), "%s is gear" % def.id)
	DungeonAiWorld.teardown(built[1])


func test_a_rolled_altar_offers_a_rare_or_an_epic_piece() -> void:
	var offers := 0
	for s: int in SEEDS * 2:
		var built := _build(5000 + s)
		var encounter: Encounter = (built[0] as DungeonFloor).encounter
		if encounter != null and encounter.kind() == Enums.EncounterKind.ALTAR:
			offers += 1
			assert_not_null(encounter.offer)
			var base: ItemDef = encounter.offer.def.base_item if encounter.offer.def.base_item != null \
					else encounter.offer.def
			assert_true(int(base.rarity) >= Enums.Rarity.RARE, "%s is Rare or better" % base.id)
			assert_eq(encounter.hp_percent, _rules().altar_percent(int(base.rarity)))
		if encounter != null and encounter.kind() == Enums.EncounterKind.MERCHANT:
			assert_eq(encounter.wares.size(), 3)
			var ids := {}
			for i in encounter.wares.size():
				var ware := encounter.wares[i].def
				var ware_base: ItemDef = ware.base_item if ware.base_item != null else ware
				assert_false(ids.has(ware_base.id), "no ware twice")
				ids[ware_base.id] = true
				assert_eq(encounter.prices[i], EncounterRoll.price_of(ware, _rules()))
		DungeonAiWorld.teardown(built[1])
	assert_true(offers > 0, "an altar was rolled")


# --- saves ---------------------------------------------------------------------------------------------------------


func test_a_version_6_save_migrates_to_the_current_version_unchanged() -> void:
	var data := {"version": 6, "profiles": [{"name": "Aria", "level": 3}], "stash": []}
	var doc := SaveDocument.from_dict(data)
	assert_eq(doc.version, SaveDocument.CURRENT_VERSION)
	assert_true(SaveDocument.CURRENT_VERSION >= 7, "version 7 added the grateful applicants (EN15)")
	assert_eq(doc.profiles.size(), 1)
	assert_true(doc.profiles[0].grateful.is_empty(), "no prisoner waits for a version-6 profile")
	assert_false(doc.profiles[0].to_dict().has("grateful"), "written only when not empty")


func test_the_grateful_list_round_trips() -> void:
	var profile := RunFixture.kit_profile()
	var guild := DB.config.guild
	var record := CompanionKit.new_record(guild.archetype("archetype.ranger"), null, _rules().prisoner_trait,
			"body.human_m", "Garrick", 9, "grateful-20261127-1")
	record.record[EncounterRecords.FREED_ON] = "2026-11-27"
	record.record[EncounterRecords.FREED_IN] = "Basic Ruins, floor 2"
	profile.grateful.append(record)
	var read := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	assert_eq(read.grateful.size(), 1)
	var back := read.grateful_record("grateful-20261127-1")
	assert_not_null(back)
	assert_eq(back.name, "Garrick")
	assert_eq(back.trait_id, "trait.grateful")
	assert_eq(back.level, 9)
	assert_eq(EncounterRecords.freed_on(back), "2026-11-27")
	assert_eq(EncounterRecords.freed_in(back), "Basic Ruins, floor 2")


func test_signing_a_grateful_applicant_moves_it_to_the_roster() -> void:
	var guild := DB.config.guild
	var profile := RunFixture.kit_profile()
	var record := CompanionKit.new_record(guild.archetype("archetype.ranger"), null, _rules().prisoner_trait,
			"body.human_m", "Garrick", 9, "g-1")
	profile.grateful.append(record)
	assert_eq(RosterOps.sign_grateful(profile, "nobody", "2026-11-28", guild), RosterOps.UNKNOWN_MEMBER_REASON)
	assert_eq(RosterOps.sign_grateful(profile, "g-1", "2026-11-28", guild), "")
	assert_true(profile.grateful.is_empty(), "off the waiting list (EN9)")
	var member := profile.companion("g-1")
	assert_not_null(member)
	assert_eq(str(member.record["signed_on"]), "2026-11-28")
	assert_eq(member.trait_id, "trait.grateful")
	assert_eq(str(profile.guild.get("date", "")), "", "the day's board is untouched")


func test_a_full_roster_refuses_a_grateful_applicant() -> void:
	var guild := DB.config.guild
	var profile := RunFixture.kit_profile()
	for i: int in guild.roster_cap:
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "M%d" % i, 3, "m%d" % i))
	profile.grateful.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null, "body.human_m",
			"Garrick", 9, "g-1"))
	assert_eq(RosterOps.sign_grateful(profile, "g-1", "2026-11-28", guild), RosterOps.ROSTER_FULL_REASON)
	assert_eq(profile.grateful.size(), 1)


func test_uids_are_unique_and_the_list_keeps_the_newest() -> void:
	var guild := DB.config.guild
	var profile := RunFixture.kit_profile()
	assert_eq(EncounterRecords.uid_for(profile, 20261127, 1), "grateful-20261127-1")
	profile.grateful.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null, "body.human_m",
			"A", 3, "grateful-20261127-1"))
	assert_eq(EncounterRecords.uid_for(profile, 20261127, 1), "grateful-20261127-1-2")
	for name_text: String in ["B", "C"]:
		EncounterRecords.add_grateful(profile, CompanionKit.new_record(guild.archetype("archetype.ranger"), null,
				null, "body.human_m", name_text, 3, name_text), _rules())
	var pushed := EncounterRecords.add_grateful(profile, CompanionKit.new_record(guild.archetype("archetype.ranger"),
			null, null, "body.human_m", "D", 3, "D"), _rules())
	assert_eq(pushed.size(), 1)
	assert_eq(pushed[0].name, "A", "the one waiting longest leaves (EN8)")
	assert_eq(profile.grateful.size(), 3)
	assert_eq(profile.grateful[2].name, "D")
