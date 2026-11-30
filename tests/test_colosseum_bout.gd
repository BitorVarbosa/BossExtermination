extends TestCase
## A bout as a run (roadmap milestone 3, slice 2; DECISIONS CO4, CO7-CO10, CO18-CO21; ARCHITECTURE §22.4, §22.5): the
## arena's floor (lit, no exit, stairs, stash or chest; the columns, the gate's tiles), every enemy noticed at once, no
## XP and no drop, the win at the end of the round that leaves no hostile (summons included) and its commit (the prize
## once, the clean bonus, the items on the sand), beaten, yield and the ironman rules, the falls written whatever the
## outcome, and the save service's commands (paying before the marker, the loss, the interrupted bout, the ledger).

## The day of the bouts.
const DAY := 20261119
## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var _run: RunSession
var _sink: FakeSaveSink
var _results: Array[RunResult] = []
var _victories: Array[Dictionary] = []
var _batches: Array[VisualBatch] = []
var _opening: VisualBatch
var _store: MemoryFileStore
var _service: SaveService


func after_each() -> void:
	if _run != null:
		_run.dispose()
		_run = null
	_results.clear()
	_victories.clear()
	_batches.clear()


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> ColosseumRules:
	return DB.config.colosseum


func _card(tier: int) -> BoutCard:
	return ColosseumBoard.roll(_rules(), DAY, DB.config).bout(tier)


# A kit profile with a level-10 Guardian ("Brannoc", m1) and a level-9 Ranger ("Sylla", m2) on its roster.
func _profile(ironman: bool = false, level: int = 9) -> PlayerProfile:
	var profile := RunFixture.kit_profile(ironman)
	profile.level = level
	profile.gold = 138
	var guild := DB.config.guild
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 10, "m1"))
	profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null,
			"body.elf_f", "Sylla", 9, "m2"))
	return profile


# A started bout of [param tier] for [param profile] with the fighters [param party].
func _bout(tier: int, profile: PlayerProfile = null, party := PackedStringArray()) -> RunSession:
	var stored := profile if profile != null else _profile()
	var selection := RunSelection.make_bout(stored.name, _card(tier), _rules())
	selection.party = party
	selection.bout_paid = {"fee": _rules().fee_of(tier), "pay": 0, "lines": []}
	_run = RunSession.create(DB.config, selection, stored, [])
	_sink = FakeSaveSink.new()
	_run.save_sink = _sink
	_run.def_resolver = DB.get_def
	_run.run_ended.connect(func(result: RunResult) -> void: _results.append(result))
	_run.bout_victory.connect(func(info: Dictionary) -> void: _victories.append(info))
	_run.round_resolved.connect(func(batch: VisualBatch) -> void: _batches.append(batch))
	_opening = _run.start()
	return _run


func _kill(victim: Entity) -> void:
	_run.damage.apply(CombatFixture.hit(_run.player, victim, 1000.0, null))


func _kill_all() -> void:
	for foe: Entity in _run.living_enemies():
		_kill(foe)


func _wait() -> SubmitResult:
	return _run.submit(WaitAction.new())


func _lines(batch: VisualBatch) -> PackedStringArray:
	return RunFixture.log_lines(batch)


# --- the floor -----------------------------------------------------------------------------------------------------


func test_a_bout_is_built_on_its_arena() -> void:
	var card := _card(Enums.BoutTier.VETERAN)
	_bout(Enums.BoutTier.VETERAN)
	assert_true(_run.is_bout())
	assert_eq(_run.config.id, &"dungeon.colosseum")
	var dfloor := _run.current_floor
	assert_eq(Vector2i(dfloor.width, dfloor.height), Vector2i(19, 15))
	var layout := ArenaLayout.parse(card.arena)
	assert_eq(_run.player.cell, layout.hero, "the hero enters by the south gate")
	assert_eq(dfloor.tile_overrides.size(), layout.gate.size(), "the gates are drawn as gates")
	assert_eq(_run.living_enemies().size(), card.enemy_count())
	for i: int in card.enemies.size():
		var foe := _run.living_enemies()[i]
		assert_eq(foe.template, card.enemies[i])
		assert_eq(foe.cell, card.cells[i])
		assert_true(foe.brain != null and foe.brain.noticed, "%s noticed the party at once (CO21)" % foe.display_name())
	var pillars := 0
	for e: Entity in _run.registry.live():
		assert_ne(e.template.interact, Enums.InteractKind.EXIT, "no exit door")
		assert_ne(e.template.interact, Enums.InteractKind.STASH, "no stash")
		assert_ne(e.template.interact, Enums.InteractKind.CHEST, "no chest")
		assert_ne(e.template.interact, Enums.InteractKind.STAIRS_DOWN, "no stairs")
		pillars += int(e.template.id == &"prop.pillar")
	assert_eq(pillars, layout.columns.size())
	for y: int in dfloor.height:
		for x: int in dfloor.width:
			assert_true(dfloor.is_visible(Vector2i(x, y)), "the arena is lit (%d, %d)" % [x, y])
	assert_eq(_lines(_opening), PackedStringArray(["The gate closes behind you. %d enemies wait." % card.enemy_count()]))
	assert_eq(_run.request_leave(), RunSession.NO_GATE_REASON)
	assert_false(_run.can_descend())


func test_the_party_enters_beside_the_hero() -> void:
	_bout(Enums.BoutTier.VETERAN, null, PackedStringArray(["m1", "m2"]))
	assert_eq(_run.party.living().size(), 2)
	for member: Entity in _run.party.living():
		assert_eq(Dir8.chebyshev(member.cell, _run.player.cell), 1, "%s next to the hero" % member.display_name())


func test_no_xp_and_no_drop_in_a_bout() -> void:
	_bout(Enums.BoutTier.NOVICE)
	var xp := _run.profile.xp
	var foe := _run.living_enemies()[0]
	_run.recorder.begin_round()
	_kill(foe)
	assert_eq(_run.profile.xp, xp, "no XP (CO7)")
	assert_eq(_run.tracker.kills, 1)
	for e: Entity in _run.registry.live():
		assert_false(e.is_pile(), "no drop")
	assert_eq(_run.purse(), 0)


# --- winning -------------------------------------------------------------------------------------------------------


func test_the_bout_is_won_at_the_end_of_the_round_that_leaves_no_hostile() -> void:
	_bout(Enums.BoutTier.NOVICE)
	var foes := _run.living_enemies()
	for i: int in foes.size() - 1:
		_kill(foes[i])
	assert_eq(_wait().reason, "")
	assert_false(_run.bout_won, "one enemy stands")
	_kill(foes[foes.size() - 1])
	assert_false(_run.bout_won, "won only at the end of a round")
	assert_eq(_wait().reason, "")
	assert_true(_run.bout_won)
	assert_false(_run.ended, "the win is written by claim_victory")
	assert_eq(_victories.size(), 1)
	# Milestone 22 step 6 (DECISIONS LV24): the day's Novice bout at difficulty 9 pays 26 (25 × 1.045), +6 clean.
	# Milestone 22 step 7 (DECISIONS LV24's "As tuned"): the day's Novice bout measures difficulty 10 (9 before), so its
	# purse is 27 (26) and its prize with the clean bonus 33; the Veteran's 22 (20): 66 (60).
	assert_eq(_victories[0], {"tier": Enums.BoutTier.NOVICE, "prize": 33, "clean": true, "clean_bonus": 6})
	assert_ne(_wait().reason, "", "the hero acts no more")
	var outcome := _run.claim_victory()
	assert_true(outcome.ok)
	assert_true(_run.ended)
	assert_eq(_results.size(), 1)
	var result := _results[0]
	assert_eq(result.end, Enums.RunEnd.WON)
	assert_eq([result.prize, result.clean_bonus, result.clean, result.bout_tier], [33, 6, true, 0])
	var committed := _sink.last_committed_profile()
	assert_eq(committed.gold, 138 + 33)
	assert_true(ColosseumState.is_won(committed, Enums.BoutTier.NOVICE, DAY))
	assert_eq(_sink.party_records.size(), 0, "a win is one write")


func test_a_summon_must_fall_too() -> void:
	_bout(Enums.BoutTier.NOVICE)
	_kill_all()
	var bat := DB.get_def(&"enemy.bat") as EntityTemplate
	var summon := _run.factory.spawn(bat, Vector2i(9, 5), {"dfloor": _run.current_floor, "summon": true})
	assert_not_null(summon)
	_wait()
	assert_false(_run.bout_won, "a summon left standing keeps the bout going")
	_kill(summon)
	_wait()
	assert_true(_run.bout_won)


func test_a_used_up_item_or_a_fall_loses_the_clean_bonus() -> void:
	_bout(Enums.BoutTier.VETERAN, null, PackedStringArray(["m1"]))
	assert_true(_run.tracker.is_clean(_run.party))
	var potion := DB.get_def(&"item.healthpotion") as ItemDef
	_run.player.inventory.add(potion, 1)
	_run.player.stats.hp.damage(5.0)
	var uid := 0
	for stack: ItemStack in _run.player.inventory.stacks():
		if stack.def == potion:
			uid = stack.uid
	assert_eq(_run.submit(UseItemAction.new(uid)).reason, "")
	assert_false(_run.tracker.is_clean(_run.party))
	assert_eq(_run.tracker.clean_note(_run.party), "You drank a Health Potion.")
	assert_true(_lines(_batches[_batches.size() - 1]).has("The fight is no longer clean."))
	_kill_all()
	_wait()
	assert_eq(_victories[0]["prize"], 66, "no clean bonus")
	assert_true(_run.claim_victory().ok)
	assert_false(_results[0].clean)
	assert_eq(_results[0].clean_note, "You drank a Health Potion.")


func test_a_failed_write_keeps_the_win_for_a_retry() -> void:
	_bout(Enums.BoutTier.NOVICE)
	_kill_all()
	_wait()
	_sink.commit_error = "disk full"
	var first := _run.claim_victory()
	assert_false(first.ok)
	assert_eq(first.error, "disk full")
	assert_false(_run.ended)
	assert_true(_run.bout_won)
	_sink.commit_error = ""
	assert_true(_run.claim_victory().ok)
	assert_eq(_sink.last_committed_profile().gold, 138 + 33, "the prize is paid once")


func test_items_on_the_sand_are_gathered_on_a_win() -> void:
	_bout(Enums.BoutTier.NOVICE)
	var sword := DB.get_def(&"it.longsword") as ItemDef
	var stacks: Array[ItemStack] = [ItemStack.new(sword, 1)]
	_run.recorder.begin_round()
	ItemPiles.drop(_run, Vector2i(9, 8), stacks)
	_kill_all()
	_wait()
	assert_true(_run.claim_victory().ok)
	var committed := _sink.last_committed_profile()
	var found := false
	for record: Dictionary in committed.bag:
		found = found or str(record["item"]) == "it.longsword"
	assert_true(found, "the sword went back to the bag (CO19)")


# --- losing --------------------------------------------------------------------------------------------------------


func test_a_beaten_hero_keeps_nothing_and_the_falls_are_written() -> void:
	_bout(Enums.BoutTier.VETERAN, null, PackedStringArray(["m1"]))
	var brannoc := _run.party.living()[0]
	_run.recorder.begin_round()
	brannoc.stats.hp.damage(9999.0)
	_run.deaths.on_lethal(brannoc, null)
	_run.player.stats.hp.damage(9999.0)
	_run.deaths.on_lethal(_run.player, null)
	_run.end_run(Enums.RunEnd.DIED, "test")
	assert_true(_run.ended)
	assert_eq(_results[0].end, Enums.RunEnd.DIED)
	assert_false(_results[0].profile_deleted)
	assert_eq(_sink.commit_count(), 0, "nothing of the bout is kept")
	assert_eq(_sink.bout_records.size(), 1)
	var outcome: Dictionary = _sink.bout_records[0]["outcome"]
	assert_eq([outcome["tier"], outcome["date"], PackedStringArray(outcome["fallen"])],
		[Enums.BoutTier.VETERAN, DAY, PackedStringArray(["m1"])])
	assert_eq(_sink.party_records.size(), 0, "no ledger entry, no run counted")


func test_an_ironman_death_deletes_but_a_yield_never_does() -> void:
	_bout(Enums.BoutTier.CHAMPION, _profile(true))
	_run.recorder.begin_round()
	_run.player.stats.hp.damage(9999.0)
	_run.deaths.on_lethal(_run.player, null)
	_run.end_run(Enums.RunEnd.DIED, "test")
	assert_true(_results[0].profile_deleted)
	assert_eq(_sink.deletes, PackedStringArray([RunFixture.PROFILE_NAME]))
	_run.dispose()
	_results.clear()
	_bout(Enums.BoutTier.CHAMPION, _profile(true))
	var result := _run.yield_bout()
	assert_eq(result.end, Enums.RunEnd.YIELDED)
	assert_false(result.profile_deleted)
	assert_eq(_sink.deletes.size(), 0, "a yield never deletes (CO9)")
	assert_eq(_sink.bout_records.size(), 1, "the loss is counted")
	assert_true(_run.abandon() == result, "abandon in a bout is the yield")


# --- the save service ----------------------------------------------------------------------------------------------


func _stored(profile: PlayerProfile) -> void:
	_store = MemoryFileStore.new()
	_service = Fixtures.service(_store)
	assert_eq(_service.create_profile(profile), "")


func test_entering_writes_the_fee_and_the_pay_before_the_bout() -> void:
	var profile := _profile()
	_stored(profile)
	var card := _card(Enums.BoutTier.VETERAN)
	var paid := _service.colosseum_enter(profile.name, card, PackedStringArray(["m1", "m2"]), DB.config.guild, _rules())
	assert_eq(paid["reason"], "")
	assert_eq(paid["total"], 52)
	var reloaded := Fixtures.service(_store).get_profile(profile.name)
	assert_eq(reloaded.gold, 86, "written at once")
	assert_eq(int(reloaded.companion("m1").record.get("paid_total", 0)), 20)
	assert_eq(ColosseumState.day_net(reloaded, DAY), -52)
	_service.begin_run_marker(profile.name, false, "dungeon.colosseum#1", {"date": DAY, "tier": card.tier})
	assert_eq(_service.colosseum_enter(profile.name, card, PackedStringArray(), DB.config.guild, _rules())["reason"],
		SaveService.IN_RUN_REASON)
	_service.end_run_marker()
	var tomorrow := ColosseumBoard.roll(_rules(), DAY + 1, DB.config).bout(Enums.BoutTier.NOVICE)
	assert_eq(_service.colosseum_enter(profile.name, tomorrow, PackedStringArray(), DB.config.guild, _rules())["reason"],
		"")
	assert_eq(_service.colosseum_enter(profile.name, card, PackedStringArray(), DB.config.guild, _rules())["reason"],
		SaveService.BOUTS_MOVED_REASON, "yesterday's card is refused once the date moved on")


func test_a_loss_writes_the_falls_and_the_loss_count() -> void:
	var profile := _profile()
	_stored(profile)
	assert_eq(_service.record_bout(profile.name, {"tier": Enums.BoutTier.VETERAN, "date": DAY,
		"fallen": PackedStringArray(["m1"]), "dead": PackedStringArray()}), "")
	var reloaded := _service.get_profile(profile.name)
	assert_true(reloaded.companion("m1").is_wounded())
	assert_eq(int(reloaded.companion("m1").record.get("falls", 0)), 1)
	assert_eq(int(reloaded.companion("m1").record.get("runs", 0)), 0, "a bout is no run (CO18)")
	assert_eq(ColosseumState.losses(reloaded, Enums.BoutTier.VETERAN, DAY), 1)


func test_an_interrupted_bout_counts_as_a_yield() -> void:
	var profile := _profile()
	_stored(profile)
	assert_eq(_service.begin_run_marker(profile.name, false, "dungeon.colosseum#1",
		{"date": DAY, "tier": Enums.BoutTier.CHAMPION}), "")
	var next := Fixtures.service(_store)
	var info := next.resolve_unclean_run()
	assert_true(info.has("bout"))
	var reloaded := next.get_profile(profile.name)
	assert_eq(ColosseumState.losses(reloaded, Enums.BoutTier.CHAMPION, DAY), 1)
	assert_eq(int(reloaded.record.get("runs", 0)), 0, "not counted as a run")


func test_a_bout_only_updates_last_played() -> void:
	var profile := _profile()
	_stored(profile)
	assert_eq(_service.record_run(profile.name, Enums.RunEnd.DIED, false, "", 1700000000, true), "")
	var record := _service.get_profile(profile.name).record
	assert_eq([int(record.get("runs", 0)), int(record.get("deaths", 0)), int(record.get("last_played", 0))],
		[0, 0, 1700000000])


func test_the_ledger_takes_the_colosseum_lines() -> void:
	var profile := _profile()
	ColosseumOps.enter(profile, _card(Enums.BoutTier.NOVICE), PackedStringArray(), DB.config.guild, _rules())
	ColosseumOps.win(profile, Enums.BoutTier.NOVICE, true, DAY, _rules())
	Ledger.append(profile, {"run": 1, "found": 70, "contracts": 0, "wages": 0, "bench": 0, "fees": 0})
	var entry: Dictionary = profile.ledger[profile.ledger.size() - 1]
	assert_eq([entry.get("purses", 0), entry.get("arena", 0), entry.get("bouts", 0)], [31, 5, 1])
	assert_eq(Ledger.income(entry), 101)
	assert_eq(Ledger.fees(entry), 5)
	assert_eq([profile.colosseum["purses"], profile.colosseum["costs"], profile.colosseum["bouts"]], [0, 0, 0])
