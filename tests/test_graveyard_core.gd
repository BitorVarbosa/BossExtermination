extends TestCase
## The save's graveyard (roadmap milestone 15, slice 1; DECISIONS GY2 to GY7, GY13 to GY17; ARCHITECTURE §34.2,
## §34.4): Graveyard (reading the stones and their typing, burying and its date, newest first, a run's and a loss's
## stone); schema version 8 (a version-7 save loads with no stones); SaveService.bury_profile (the deletion and the
## stone in one write, a failed write changing nothing); an unclean ironman exit buried at the next launch with its
## place and title, a normal one not; SaveManager's place of a lost run.

## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var _store: MemoryFileStore
var _service: SaveService


func after_each() -> void:
	_service = null
	_store = null


func _stored(profiles: Array[PlayerProfile]) -> void:
	_store = MemoryFileStore.new()
	_service = Fixtures.service(_store)
	for profile: PlayerProfile in profiles:
		assert_eq(_service.create_profile(profile), "")


func _iron(profile_name: String = "Borin") -> PlayerProfile:
	var profile := PlayerProfile.create(profile_name, "body.dwarf_m", true, "2026-10-30")
	profile.level = 11
	return profile


func _result(kind: Enums.DungeonKind, end: Enums.RunEnd = Enums.RunEnd.DIED) -> RunResult:
	var result := RunResult.new()
	result.profile_name = "Borin"
	result.end = end
	result.kind = kind
	result.title_text = "the Ironclad"
	result.end_level = 12
	result.cause_of_death = "the Troll Berserker's Axe"
	result.dungeon_name = "Basic Ruins"
	result.floors_reached = 3
	result.floor_count = 4
	result.date_text = "2026-11-22"
	result.run_seed = 48213
	return result


# --- Reading the stones ----------------------------------------------------------------------------------------


func test_stones_are_read_typed_and_a_nameless_one_is_dropped() -> void:
	var stones := Graveyard.normalized([
		{"name": "Borin", "level": 11.0, "floor": -2, "floors": 4.0, "seed": -5.0, "end": "eaten", "kind": "moon",
			"cause": 7, "extra": "kept out"},
		{"name": "  ", "level": 3},
		"not a stone",
		{"name": "Sylla", "end": "lost", "kind": "abyss", "title": &"the Deep"},
	])
	assert_eq(stones.size(), 2, "a nameless stone and a non-dictionary are dropped")
	var borin := stones[0]
	assert_eq(borin.keys(), Array(Graveyard.KEYS), "every key, in GY4's order, and nothing else")
	assert_eq(borin["level"], 11)
	assert_true(borin["level"] is int, "JSON's float reads as a whole number")
	assert_eq(borin["floor"], 0, "a negative floor reads as 0")
	assert_eq(borin["floors"], 4)
	assert_eq(borin["seed"], -5, "a seed may be negative (S7)")
	assert_eq(borin["end"], Graveyard.END_DIED, "an unknown end reads as a death")
	assert_eq(borin["kind"], "", "an unknown kind reads as empty")
	assert_eq(borin["cause"], "", "a cause that is not text reads as empty")
	assert_eq(stones[1]["name"], "Sylla", "the order is kept")
	assert_eq(stones[1]["end"], Graveyard.END_LOST)
	assert_eq(stones[1]["title"], "the Deep")
	assert_eq(Graveyard.normalized("nothing"), [] as Array[Dictionary])


func test_burying_appends_a_dated_stone_and_newest_first_reverses() -> void:
	var stones := Graveyard.bury([], {"name": "Grosh", "died": "2026-11-02"}, "2026-11-30")
	stones = Graveyard.bury(stones, {"name": "Borin"}, "2026-11-22")
	assert_eq(stones.size(), 2)
	assert_eq(stones[0]["died"], "2026-11-02", "a stone with its date keeps it")
	assert_eq(stones[1]["died"], "2026-11-22", "an undated stone takes the burial's date")
	assert_eq(Graveyard.bury(stones, {"title": "nameless"}, "2026-11-23").size(), 2, "an unreadable stone changes nothing")
	var newest := Graveyard.newest_first(stones)
	assert_eq(newest[0]["name"], "Borin")
	assert_eq(newest[1]["name"], "Grosh")
	assert_eq(stones[0]["name"], "Grosh", "the save's own order is untouched")


# --- A run's stone and a loss's ---------------------------------------------------------------------------------


func test_a_daily_death_makes_its_stone_from_the_result() -> void:
	var stone := Graveyard.stone_of_result(_result(Enums.DungeonKind.DAILY), _iron())
	assert_eq(stone["name"], "Borin")
	assert_eq(stone["title"], "the Ironclad", "the run's title (AC10)")
	assert_eq(stone["body"], "body.dwarf_m")
	assert_eq(stone["level"], 12, "the level it fell at: the run's level-ups count (GY4)")
	assert_eq(stone["born"], "2026-10-30")
	assert_eq(stone["died"], "", "the burial dates it")
	assert_eq(stone["end"], Graveyard.END_DIED)
	assert_eq(stone["cause"], "the Troll Berserker's Axe")
	assert_eq(stone["kind"], Graveyard.KIND_DAILY)
	assert_eq(stone["dungeon"], "Basic Ruins")
	assert_eq(stone["floor"], 3)
	assert_eq(stone["floors"], 4)
	assert_eq(stone["date"], "2026-11-22")
	assert_eq(stone["seed"], 0, "a daily keeps its date, not its seed")


func test_an_abandon_a_random_run_the_abyss_and_a_bout_make_their_stones() -> void:
	var abandon := Graveyard.stone_of_result(_result(Enums.DungeonKind.RANDOM, Enums.RunEnd.ABANDONED), _iron())
	assert_eq(abandon["end"], Graveyard.END_ABANDONED)
	assert_eq(abandon["cause"], "", "an abandon has no cause")
	assert_eq(abandon["kind"], Graveyard.KIND_RANDOM)
	assert_eq(abandon["seed"], 48213, "a random run keeps its seed")
	assert_eq(abandon["date"], "")
	var deep := _result(Enums.DungeonKind.ABYSS)
	deep.dungeon_name = "The Abyss"
	deep.floors_reached = 16
	deep.abyss_deepest = 17
	var abyss := Graveyard.stone_of_result(deep, _iron())
	assert_eq(abyss["kind"], Graveyard.KIND_ABYSS)
	assert_eq(abyss["floor"], 17, "the Abyss's deepest floor")
	assert_eq(abyss["floors"], 0, "the Abyss has no last floor")
	assert_eq(abyss["date"], "")
	var fight := _result(Enums.DungeonKind.BOUT)
	fight.bout_tier = Enums.BoutTier.CHAMPION
	fight.bout_arena = "The Pillars"
	fight.bout_date = 20261114
	var bout := Graveyard.stone_of_result(fight, _iron())
	assert_eq(bout["kind"], Graveyard.KIND_BOUT)
	assert_eq(bout["dungeon"], "Champion bout at The Pillars")
	assert_eq(bout["floor"], 0, "an arena has no floor")
	assert_eq(bout["floors"], 0)
	assert_eq(bout["date"], "2026-11-14")
	assert_eq(Graveyard.bout_place(Enums.BoutTier.VETERAN, ""), "Veteran bout")
	assert_eq(Graveyard.bout_place(-1, "The Ring"), "The Ring")


func test_a_loss_makes_its_stone_from_the_profile_and_the_place() -> void:
	var stone := Graveyard.stone_of_profile(_iron("Grosh"), "the Survivor",
			{"kind": "daily", "dungeon": "Basic Ruins", "date": "2026-11-02", "seed": 0, "died": "2026-11-02"})
	assert_eq(stone["name"], "Grosh")
	assert_eq(stone["title"], "the Survivor")
	assert_eq(stone["level"], 11, "the stored level")
	assert_eq(stone["end"], Graveyard.END_LOST)
	assert_eq(stone["cause"], "")
	assert_eq(stone["kind"], Graveyard.KIND_DAILY)
	assert_eq(stone["floor"], 0, "the floor of a lost run is unknown")
	assert_eq(stone["died"], "2026-11-02")
	assert_eq(Graveyard.stone_of_profile(null, "", {}), {})


# --- Schema version 8 -------------------------------------------------------------------------------------------


func test_a_version_7_save_loads_with_no_stones_and_is_written_as_8() -> void:
	var doc := SaveDocument.from_dict({"version": 7, "profiles": [], "stash": [], "unknown_stash": []})
	assert_true(SaveDocument.CURRENT_VERSION >= 8, "version 8 added the graveyard (GY7)")
	assert_eq(doc.version, SaveDocument.CURRENT_VERSION)
	assert_true(doc.graveyard.is_empty())
	assert_false(doc.to_dict().has("graveyard"), "no stones, no key")
	doc.graveyard = Graveyard.bury([], {"name": "Borin", "level": 11}, "2026-11-22")
	var again := SaveDocument.from_dict(doc.to_dict())
	assert_eq(again.graveyard, doc.graveyard, "the stones round-trip")
	assert_eq(doc.duplicate_deep().graveyard, doc.graveyard)
	var keys: Array = doc.to_dict().keys()
	assert_eq(keys.find("graveyard"), keys.size() - 1, "the graveyard is written last, after the books")


# --- Burying a profile --------------------------------------------------------------------------------------------


func test_burying_deletes_the_profile_and_keeps_its_stone_in_one_write() -> void:
	_stored([_iron(), PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")])
	var stone := Graveyard.stone_of_result(_result(Enums.DungeonKind.DAILY), _iron())
	assert_eq(_service.bury_profile("Borin", stone, "2026-11-22"), "")
	assert_null(_service.get_profile("Borin"))
	var reloaded := Fixtures.service(_store)
	assert_null(reloaded.get_profile("Borin"), "the deletion was written")
	assert_not_null(reloaded.get_profile("Aria"), "the other heroes stay")
	var stones := reloaded.graveyard()
	assert_eq(stones.size(), 1)
	assert_eq(stones[0]["name"], "Borin")
	assert_eq(stones[0]["died"], "2026-11-22")
	assert_eq(Fixtures.stored_json(_store, SaveService.SAVE_KEY).get("version"), SaveDocument.CURRENT_VERSION)
	assert_eq(_service.delete_profile("Aria"), "")
	assert_eq(Fixtures.service(_store).graveyard().size(), 1, "a deletion from the menu leaves no stone (GY3)")


func test_a_failed_burial_and_an_unknown_name_change_nothing() -> void:
	_stored([_iron()])
	var before := _store.read_text(SaveService.SAVE_KEY)
	assert_ne(_service.bury_profile("Nobody", {"name": "Nobody"}, "2026-11-22"), "", "an unknown name is refused")
	_store.fail_writes = true
	assert_ne(_service.bury_profile("Borin", {"name": "Borin"}, "2026-11-22"), "", "the write fails")
	_store.fail_writes = false
	assert_not_null(_service.get_profile("Borin"), "the profile stays (GY5)")
	assert_true(_service.graveyard().is_empty(), "and no stone is written")
	assert_eq(_store.read_text(SaveService.SAVE_KEY), before)


func test_an_unclean_ironman_exit_is_buried_at_the_next_launch() -> void:
	var iron := _iron("Grosh")
	iron.feats = {"earned": {"feat.survivor": "2026-11-01"}, "title": "feat.survivor"}
	_stored([iron])
	assert_eq(_service.begin_run_marker("Grosh", true, "dungeon.basicruins#20261102"), "")
	var next_launch := Fixtures.service(_store)
	var place := {"kind": "daily", "dungeon": "Basic Ruins", "date": "2026-11-02", "seed": 0}
	var info := next_launch.resolve_unclean_run(place, DB.config.feats)
	assert_true(info["profile_deleted"])
	assert_null(next_launch.get_profile("Grosh"))
	var stones := Fixtures.service(_store).graveyard()
	assert_eq(stones.size(), 1, "the stone was written with the deletion")
	var stone := stones[0]
	assert_eq(stone["end"], Graveyard.END_LOST)
	assert_eq(stone["title"], "the Survivor", "the title it wore")
	assert_eq(stone["level"], 11)
	assert_eq(stone["dungeon"], "Basic Ruins")
	assert_eq(stone["date"], "2026-11-02")
	assert_eq(stone["died"], SaveService._stamp_of(Fixtures.FIXED_UNIX), "dated with the run's start (GY14)")


func test_an_unclean_normal_exit_leaves_no_stone() -> void:
	_stored([PlayerProfile.create("Soft", "", false, "")])
	assert_eq(_service.begin_run_marker("Soft", false, "dungeon.basicruins#5"), "")
	var next_launch := Fixtures.service(_store)
	assert_false(next_launch.resolve_unclean_run({"kind": "random"}, null)["profile_deleted"])
	assert_true(Fixtures.service(_store).graveyard().is_empty())


# --- The place of a lost run (SaveManager, GY15) ------------------------------------------------------------------


func test_the_place_of_a_lost_run_comes_from_the_marker() -> void:
	var daily := SaveManager.unclean_place({"dungeon_id": "dungeon.basicruins#20261102@offline"})
	assert_eq(daily, {"kind": "daily", "dungeon": "Basic Ruins", "date": "2026-11-02", "seed": 0},
			"a seed that is a date was a daily's")
	var random := SaveManager.unclean_place({"dungeon_id": "dungeon.basicruins#48213"})
	assert_eq(random, {"kind": "random", "dungeon": "Basic Ruins", "date": "", "seed": 48213})
	var abyss := SaveManager.unclean_place({"dungeon_id": "dungeon.abyss#991"})
	assert_eq(abyss["kind"], "abyss")
	assert_eq(abyss["dungeon"], "The Abyss")
	var bout := SaveManager.unclean_place({"dungeon_id": "dungeon.colosseum#1",
			"bout": {"date": 20261114, "tier": Enums.BoutTier.CHAMPION}})
	assert_eq(bout["kind"], "bout")
	assert_true(str(bout["dungeon"]).begins_with("Champion bout at "), str(bout["dungeon"]))
	assert_eq(bout["date"], "2026-11-14")
	assert_eq(SaveManager.unclean_place({}), {})
	assert_eq(SaveManager.unclean_place({"dungeon_id": "dungeon.gone#7"})["dungeon"], "", "an unknown dungeon type")
