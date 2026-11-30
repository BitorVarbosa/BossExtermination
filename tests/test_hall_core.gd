extends TestCase
## The guild hall's rooms (roadmap milestone 6, slice 1; DECISIONS HL; ARCHITECTURE §25): the content; building (the
## cost once, the ledger's fees, every refusal changing nothing, during a run, the shared vault); the kitchen's bread
## at a run's start (not a bout's); the infirmary's fee and its bout heal; the vault's stash capacity; the training
## yard at the payday (who trains and who does not, the cap, a level-up, the preview equal to the payday); the save
## round trip of `hall` and `hall_shared`, and a save without a hall written as before.

## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")
## The day of the Colosseum's bouts in these tests.
const DAY := 20261119

var _store: MemoryFileStore
var _service: SaveService
var _fx: RunFixture
var _run: RunSession


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	if _run != null:
		_run.dispose()
		_run = null
	_service = null
	_store = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _hall() -> HallRules:
	return DB.config.hall


func _guild() -> GuildConfig:
	return DB.config.guild


func _curve() -> LevelCurve:
	return DB.config.progression.level_curve


func _room(room_id: String) -> HallRoomDef:
	return _hall().room(room_id)


func _member(uid: String, member_name: String, level: int, archetype: String = "archetype.guardian",
		trait_id: String = "") -> CompanionRecord:
	var guild := _guild()
	return CompanionKit.new_record(guild.archetype(archetype), null, guild.trait_def(trait_id) if not trait_id.is_empty()
			else null, "body.human_m", member_name, level, uid)


# A level-9 hero with [param gold] and the rooms [param rooms] built on 2026-11-21.
func _profile(gold: int = 828, rooms: Array = []) -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.name = "Aria"
	profile.level = 9
	profile.gold = gold
	for room_id: Variant in rooms:
		profile.hall[str(room_id)] = "2026-11-21"
	return profile


# The board-31 roster: Brannoc (10) and Sylla (9) come; Grusk (6, learning), Pip (7, holding) and Orrin (7, wounded)
# stay home.
func _roster(profile: PlayerProfile) -> void:
	profile.companions.append(_member("m1", "Brannoc", 10))
	profile.companions.append(_member("m2", "Sylla", 9, "archetype.ranger"))
	profile.companions.append(_member("m3", "Grusk", 6))
	var pip := _member("m4", "Pip", 7, "archetype.rogue")
	pip.growth = CompanionRecord.GROWTH_HOLDING
	profile.companions.append(pip)
	var orrin := _member("m5", "Orrin", 7, "archetype.arcanist")
	orrin.state = CompanionRecord.STATE_WOUNDED
	profile.companions.append(orrin)


func _stored(profile: PlayerProfile) -> void:
	_store = MemoryFileStore.new()
	_service = Fixtures.service(_store)
	_service.def_resolver = DB.get_def
	assert_eq(_service.create_profile(profile), "")


func _reloaded(profile_name: String) -> PlayerProfile:
	return Fixtures.service(_store).get_profile(profile_name)


func _party() -> PackedStringArray:
	return PackedStringArray(["m1", "m2"])


# --- the content (HL4, HL12) ---------------------------------------------------------------------------------------


func test_the_four_rooms_load_in_order() -> void:
	var hall := _hall()
	assert_not_null(hall, "GameConfig.hall")
	var ids := PackedStringArray()
	for room: HallRoomDef in hall.rooms:
		ids.append(String(room.id))
	assert_eq(ids, PackedStringArray(["room.kitchen", "room.infirmary", "room.vault", "room.yard"]))
	var expected := {"room.kitchen": [150, HallRoomDef.Effect.KITCHEN, 3, false],
		"room.infirmary": [200, HallRoomDef.Effect.INFIRMARY, 50, false],
		"room.vault": [300, HallRoomDef.Effect.VAULT, 20, true],
		"room.yard": [400, HallRoomDef.Effect.YARD, 25, false]}
	for room_id: String in expected:
		var room := _room(room_id)
		var row: Array = expected[room_id]
		assert_eq(room.cost, int(row[0]), "%s's cost" % room_id)
		assert_eq(room.effect, int(row[1]), "%s's effect" % room_id)
		assert_eq(room.amount, int(row[2]), "%s's amount" % room_id)
		assert_eq(room.shared, bool(row[3]), "%s is shared" % room_id)
		assert_not_null(room.icon, "%s's icon" % room_id)
	assert_eq(String(_room("room.kitchen").item.id), "it.bread", "the kitchen's Stale Bread")
	assert_null(_hall().room("room.kennel"))
	assert_eq(_hall().room_for(HallRoomDef.Effect.YARD), _room("room.yard"))


# --- building (HL3, HL11) ------------------------------------------------------------------------------------------


func test_building_costs_once_and_joins_the_fees() -> void:
	var profile := _profile(828)
	var shared := {}
	assert_eq(GuildHall.build(profile, shared, _room("room.yard"), "2026-11-24"), "")
	assert_eq(profile.gold, 428, "400 once")
	assert_eq(int(profile.guild.get("fees", 0)), 400, "into the next ledger entry's fees")
	assert_eq(profile.hall, {"room.yard": "2026-11-24"})
	assert_true(GuildHall.is_built(profile, shared, _room("room.yard")))
	assert_eq(GuildHall.built_on(profile, shared, _room("room.yard")), "2026-11-24")
	assert_eq(GuildHall.built_count(profile, shared, _hall()), 1)
	assert_true(shared.is_empty(), "a private room stays in the profile")


func test_every_refusal_changes_nothing() -> void:
	var profile := _profile(112, ["room.kitchen"])
	var shared := {}
	var before := profile.to_dict()
	assert_eq(GuildHall.build(profile, shared, _room("room.vault"), "2026-11-24"),
			"The vault costs 300: your treasury holds 112.")
	assert_eq(GuildHall.build(profile, shared, _room("room.kitchen"), "2026-11-24"), "The kitchen is already built.")
	assert_eq(GuildHall.build(profile, shared, null, "2026-11-24"), GuildHall.UNKNOWN_ROOM_REASON)
	assert_eq(profile.to_dict(), before)
	assert_true(shared.is_empty())


func test_the_vault_is_the_saves() -> void:
	var bram := _profile(500)
	bram.name = "Bram"
	var shared := {}
	assert_eq(GuildHall.build(bram, shared, _room("room.vault"), "2026-11-18"), "")
	assert_eq(shared, {"room.vault": {"by": "Bram", "on": "2026-11-18"}})
	assert_false(bram.hall.has("room.vault"), "a shared room is not the profile's")
	var aria := _profile(828)
	assert_true(GuildHall.is_built(aria, shared, _room("room.vault")), "it serves every profile")
	assert_eq(GuildHall.built_by(shared, _room("room.vault")), "Bram")
	assert_eq(GuildHall.built_count(aria, shared, _hall()), 1)
	assert_eq(GuildHall.build(aria, shared, _room("room.vault"), "2026-11-24"),
			"Bram built the vault: it serves every profile.")
	assert_eq(aria.gold, 828)
	assert_eq(GuildHall.build(bram, shared, _room("room.vault"), "2026-11-24"), "The vault is already built.")
	assert_eq(GuildHall.stash_bonus(shared, _hall()), 20)
	assert_eq(GuildHall.stash_slots(DB.config.limits, shared, _hall()), 70)
	assert_eq(GuildHall.stash_slots(DB.config.limits, {}, _hall()), 50)


func test_the_save_service_builds_in_one_write() -> void:
	_stored(_profile(828))
	assert_eq(_service.build_room("Aria", _room("room.kitchen"), "2026-11-21"), "")
	assert_eq(_service.build_room("Aria", _room("room.vault"), "2026-11-21"), "")
	var reloaded := _reloaded("Aria")
	assert_eq(reloaded.gold, 378)
	assert_eq(reloaded.hall, {"room.kitchen": "2026-11-21"})
	assert_eq(int(reloaded.guild.get("fees", 0)), 450)
	assert_eq(Fixtures.service(_store).hall_shared(), {"room.vault": {"by": "Aria", "on": "2026-11-21"}})
	assert_eq(_service.build_room("Nobody", _room("room.yard"), "2026-11-21"), "There is no character named 'Nobody'.")
	assert_eq(_service.build_room("Aria", _room("room.yard"), "2026-11-21"),
			"The training yard costs 400: your treasury holds 378.")
	assert_eq(_reloaded("Aria").gold, 378, "nothing changed")


func test_building_is_refused_during_a_run() -> void:
	_stored(_profile(828))
	assert_eq(_service.begin_run_marker("Aria", false, "daily"), "")
	assert_eq(_service.build_room("Aria", _room("room.kitchen"), "2026-11-21"), SaveService.IN_RUN_REASON)
	assert_true(_reloaded("Aria").hall.is_empty())


func test_the_vault_stays_when_its_builder_is_deleted() -> void:
	var bram := _profile(500)
	bram.name = "Bram"
	bram.ironman = true
	_stored(bram)
	assert_eq(_service.create_profile(_profile(10)), "")
	assert_eq(_service.build_room("Bram", _room("room.vault"), "2026-11-18"), "")
	assert_eq(_service.delete_profile("Bram"), "")
	var shared := Fixtures.service(_store).hall_shared()
	assert_eq(shared, {"room.vault": {"by": "Bram", "on": "2026-11-18"}}, "the stash never shrinks")
	assert_true(GuildHall.is_built(_reloaded("Aria"), shared, _room("room.vault")))


# --- the save (HL10) -----------------------------------------------------------------------------------------------


func test_a_profile_without_a_hall_is_written_as_before() -> void:
	var profile := _profile()
	assert_false(profile.to_dict().has("hall"))
	var doc := SaveDocument.new()
	doc.profiles.append(profile)
	assert_false(doc.to_dict().has("hall_shared"))
	assert_true(SaveDocument.from_dict(doc.to_dict()).hall_shared.is_empty())


func test_the_hall_round_trips() -> void:
	var profile := _profile(828, ["room.kitchen", "room.yard"])
	profile.hall["room.kennel"] = "2027-01-02"
	var copy := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	assert_eq(copy.hall, {"room.kitchen": "2026-11-21", "room.yard": "2026-11-21", "room.kennel": "2027-01-02"},
			"an unknown room is kept (S1)")
	var doc := SaveDocument.new()
	doc.hall_shared = {"room.vault": {"by": "Bram", "on": "2026-11-18"}}
	var read := SaveDocument.from_dict(JSON.parse_string(JSON.stringify(doc.to_dict())))
	assert_eq(read.hall_shared, doc.hall_shared)
	assert_eq(GuildHall.normalized({"room.kitchen": 5, "": "x"}), {"room.kitchen": ""}, "a bad date stays built")
	assert_eq(GuildHall.normalized_shared({"room.vault": 3}), {"room.vault": {"by": "", "on": ""}})


# --- the kitchen (HL5, HL13) ---------------------------------------------------------------------------------------


func _bread() -> ItemDef:
	return _room("room.kitchen").item


func test_the_kitchen_tops_the_bag_up_to_three() -> void:
	var profile := _profile(0, ["room.kitchen"])
	var bag := Inventory.new(25)
	assert_eq(GuildHall.pack(bag, profile, _hall()), 3, "an empty bag gets 3")
	assert_eq(bag.count_of(_bread()), 3)
	assert_eq(GuildHall.pack(bag, profile, _hall()), 0, "3 already: nothing")
	var some := Inventory.new(25)
	some.add(_bread(), 1)
	assert_eq(GuildHall.pack(some, profile, _hall()), 2)
	assert_eq(some.count_of(_bread()), 3)
	assert_eq(some.used_slots(), 1, "the stack is topped up")
	var plenty := Inventory.new(25)
	plenty.add(_bread(), 7)
	assert_eq(GuildHall.pack(plenty, profile, _hall()), 0, "more than 3 is kept as it is")
	assert_eq(GuildHall.pack(Inventory.new(25), _profile(0), _hall()), 0, "no kitchen, no bread")


func test_a_full_bag_gets_what_fits() -> void:
	var profile := _profile(0, ["room.kitchen"])
	var full := Inventory.new(2)
	full.add(DB.item(&"it.dagger"), 1)
	full.add(DB.item(&"it.helm"), 1)
	assert_eq(GuildHall.pack(full, profile, _hall()), 0)
	var almost := Inventory.new(2)
	almost.add(DB.item(&"it.dagger"), 1)
	almost.add(_bread(), 8)
	assert_eq(GuildHall.pack(almost, profile, _hall()), 0, "8 already")
	var partial := Inventory.new(1)
	partial.add(_bread(), 1)
	assert_eq(GuildHall.pack(partial, profile, _hall()), 2)


func test_a_run_starts_with_the_kitchens_bread() -> void:
	var profile := _profile(0, ["room.kitchen"])
	var before := 0
	for record: Dictionary in profile.bag:
		if str(record["item"]) == "it.bread":
			before += int(record["count"])
	_fx = RunFixture.make(RunFixture.SEED, profile)
	var bag := _fx.run.player.inventory
	assert_eq(bag.count_of(_bread()), maxi(3, before), "topped up to 3")
	var lines := RunFixture.log_lines(_fx.opening)
	if before < 3:
		assert_true(lines.has("The kitchen packed %d Stale Bread." % (3 - before)), "the log says it: %s" % lines)
	var stored_bread := 0
	for record: Dictionary in _fx.stored.bag:
		if str(record["item"]) == "it.bread":
			stored_bread += int(record["count"])
	assert_eq(stored_bread, before, "the stored bag is unchanged: the bread is the run's")


func test_a_run_without_a_kitchen_logs_nothing() -> void:
	_fx = RunFixture.make(RunFixture.SEED, _profile(0))
	for line: String in RunFixture.log_lines(_fx.opening):
		assert_false(line.begins_with("The kitchen"), line)


func test_a_bout_gets_no_bread() -> void:
	var profile := _profile(0, ["room.kitchen"])
	var bread_before := 0
	for record: Dictionary in profile.bag:
		if str(record["item"]) == "it.bread":
			bread_before += int(record["count"])
	var selection := RunSelection.make_bout(profile.name, ColosseumBoard.roll(DB.config.colosseum, DAY, DB.config).bout(
			Enums.BoutTier.NOVICE), DB.config.colosseum)
	_run = RunSession.create(DB.config, selection, profile, [])
	_run.save_sink = FakeSaveSink.new()
	_run.def_resolver = DB.get_def
	var opening := _run.start()
	assert_eq(_run.player.inventory.count_of(_bread()), bread_before, "no bread in the arena")
	for line: String in RunFixture.log_lines(opening):
		assert_false(line.begins_with("The kitchen"), line)


# --- the infirmary (HL6, HL14) -------------------------------------------------------------------------------------


func test_the_infirmary_halves_the_fee_rounded_up() -> void:
	var guild := _guild()
	var with_room := _profile(0, ["room.infirmary"])
	var without := _profile(0)
	var fees := {5: [25, 13], 7: [35, 18], 10: [50, 25], 15: [75, 38]}
	for level: int in fees:
		var member := _member("m", "M", level)
		var row: Array = fees[level]
		assert_eq(GuildHall.recovery_fee(without, member, guild, _hall()), int(row[0]), "L%d without" % level)
		assert_eq(GuildHall.recovery_fee(with_room, member, guild, _hall()), int(row[1]), "L%d with" % level)
		assert_eq(Payroll.recovery_fee(member, guild), int(row[0]), "the percent defaults to 100")
	assert_eq(GuildHall.recovery_percent(with_room, _hall()), 50)
	assert_eq(GuildHall.recovery_percent(without, _hall()), 100)
	assert_eq(GuildHall.recovery_percent(with_room, null), 100, "no hall in the content")


func test_recovering_with_the_infirmary() -> void:
	var profile := _profile(40, ["room.infirmary"])
	_roster(profile)
	_stored(profile)
	assert_eq(_service.recover("Aria", "m5", _guild(), _hall()), "")
	var reloaded := _reloaded("Aria")
	assert_eq(reloaded.gold, 22, "Orrin (7): 18 instead of 35")
	assert_false(reloaded.companion("m5").is_wounded())
	assert_eq(int(reloaded.guild.get("fees", 0)), 18)


func test_a_bout_heals_the_wounded_with_the_infirmary() -> void:
	for built: bool in [true, false]:
		var profile := _profile(500, ["room.infirmary"] if built else [])
		_roster(profile)
		_stored(profile)
		var card := ColosseumBoard.roll(DB.config.colosseum, DAY, DB.config).bout(Enums.BoutTier.NOVICE)
		var paid := _service.colosseum_enter("Aria", card, PackedStringArray(["m1"]), _guild(), DB.config.colosseum,
				_hall())
		assert_eq(paid["reason"], "")
		assert_eq(_reloaded("Aria").companion("m5").is_wounded(), not built,
				"Orrin sits the bout out: healed with the infirmary only")


# --- the training yard (HL8, HL15) ---------------------------------------------------------------------------------


func test_the_yard_trains_who_stays_home_learning() -> void:
	var profile := _profile(828, ["room.yard"])
	_roster(profile)
	var quote := Payroll.quote(profile, _party(), _guild())
	var plan := GuildHall.yard_plan(profile, quote, _hall(), _curve(), _guild())
	assert_eq(plan.size(), 1, "Grusk only: the party comes, Pip holds, Orrin is wounded: %s" % [plan])
	assert_eq(plan[0]["name"], "Grusk")
	assert_eq(int(plan[0]["base"]), 350, "25 % of 1,403 (level 6 on LV5's curve, milestone 22 step 2), rounded down")
	assert_eq(int(plan[0]["xp"]), 350)
	assert_eq(int(plan[0]["level_before"]), 6)
	assert_eq(int(plan[0]["level_after"]), 6)
	assert_eq(profile.companion("m3").xp, 0, "the plan works on copies")
	var none := GuildHall.yard_plan(_with_roster(_profile(828)), quote, _hall(), _curve(), _guild())
	assert_true(none.is_empty(), "no yard, no training")


func _with_roster(profile: PlayerProfile) -> PlayerProfile:
	_roster(profile)
	return profile


func test_the_yard_stops_at_the_heros_level() -> void:
	var profile := _profile(828, ["room.yard"])
	profile.companions.append(_member("a", "Even", 9))
	profile.companions.append(_member("b", "Above", 11))
	profile.companions.append(_member("c", "Below", 8))
	var plan := GuildHall.yard_plan(profile, Payroll.quote(profile, PackedStringArray(), _guild()), _hall(), _curve(),
			_guild())
	assert_eq(plan.size(), 1)
	assert_eq(plan[0]["name"], "Below", "a member at or above the hero's level never trains")


func test_an_owed_member_does_not_train() -> void:
	var profile := _profile(5, ["room.yard"])
	profile.companions.append(_member("a", "Paid", 6))
	profile.companions.append(_member("b", "Short", 6))
	var quote := Payroll.quote(profile, PackedStringArray(), _guild())
	var plan := GuildHall.yard_plan(profile, quote, _hall(), _curve(), _guild())
	assert_eq(plan.size(), 1, "the solo payday pays 5 of 10: %s" % [quote.lines])
	assert_eq(plan[0]["name"], "Paid")


func test_a_quick_learner_gains_more_and_a_level_up_spends_its_point() -> void:
	var profile := _profile(828, ["room.yard"])
	var quick := _member("q", "Quick", 6, "archetype.guardian", "trait.quicklearner")
	quick.xp = 1100
	profile.companions.append(quick)
	var points_before := quick.points_spent()
	var quote := Payroll.quote(profile, PackedStringArray(), _guild())
	var plan := GuildHall.yard_plan(profile, quote, _hall(), _curve(), _guild())
	assert_eq(int(plan[0]["xp"]), 385, "350 × 110 %")
	assert_eq(int(plan[0]["level_after"]), 7)
	var applied := GuildHall.train(profile, quote, _hall(), _curve(), _guild())
	assert_eq(applied, plan, "the payday applies the preview")
	assert_eq(quick.level, 7)
	assert_eq(quick.xp, 1100 + 385 - 1403)
	assert_eq(quick.points_spent(), points_before + 2, "the focus spent the level's two points (AT20)")


func test_the_payday_writes_the_yards_xp() -> void:
	var profile := _profile(828, ["room.yard"])
	_roster(profile)
	_stored(profile)
	assert_eq(_service.pay_payroll("Aria", _party(), _guild(), 25, 50, _hall(), _curve()), "")
	var reloaded := _reloaded("Aria")
	assert_eq(reloaded.companion("m3").xp, 350, "Grusk trained")
	assert_eq(reloaded.companion("m4").xp, 0, "Pip holds")
	assert_eq(reloaded.companion("m5").xp, 0, "Orrin was wounded (and is ready now)")
	assert_false(reloaded.companion("m5").is_wounded())
	assert_eq(reloaded.companion("m1").xp, 0, "Brannoc came")


func test_a_payday_without_the_hall_trains_nobody() -> void:
	var profile := _profile(828, ["room.yard"])
	_roster(profile)
	_stored(profile)
	assert_eq(_service.pay_payroll("Aria", _party(), _guild()), "")
	assert_eq(_reloaded("Aria").companion("m3").xp, 0, "no rules passed: the old call is unchanged")


# --- the vault in the run (HL7, HL16) ------------------------------------------------------------------------------


func test_the_runs_stash_takes_the_saves_capacity() -> void:
	_fx = RunFixture.make(RunFixture.SEED, _profile(0), [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.stash_slots = 70
	_fx.opening = _fx.run.start()
	assert_eq(_fx.run.stash.capacity, 70)
	var plain := RunFixture.make(RunFixture.SEED + 1, _profile(0))
	assert_eq(plain.run.stash.capacity, 50, "0 keeps the content's 50")
	plain.dispose()
