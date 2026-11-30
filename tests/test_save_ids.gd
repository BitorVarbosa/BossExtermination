extends TestCase
## DungeonId and DailySeed (ARCHITECTURE §12, DECISIONS S6): the visited-gate id of a dungeon (offline dailies get
## their own id) and the daily seed as a pure function of the UTC date (saving_menus spec §3.1, §8.2 items 12-13).


func test_dungeon_id_format() -> void:
	assert_eq(DungeonId.make("dungeon.basicruins", 20261022, false), "dungeon.basicruins#20261022")
	assert_eq(DungeonId.make("dungeon.basicruins", 20261022, true), "dungeon.basicruins#20261022@offline")
	assert_eq(DungeonId.make("ruins", -5, false), "ruins#-5", "a negative seed keeps an ASCII minus")
	assert_eq(DungeonId.make("ruins", -2147483648, false), "ruins#-2147483648")
	assert_eq(DungeonId.make("ruins", 0, false), "ruins#0")


func test_online_and_offline_ids_differ() -> void:
	var online := DungeonId.make("dungeon.basicruins", 20261023, false)
	var offline := DungeonId.make("dungeon.basicruins", 20261023, true)
	assert_ne(online, offline, "playing offline never consumes the online daily (S6)")
	assert_true(offline.ends_with(DungeonId.OFFLINE_SUFFIX))


func test_daily_seed_is_the_date_as_a_number() -> void:
	assert_eq(DailySeed.from_date(2026, 10, 22), 20261022)
	assert_eq(DailySeed.from_date(2000, 1, 1), 20000101)
	assert_eq(DailySeed.from_date(2026, 12, 31), 20261231)
	assert_eq(DailySeed.from_dict({"year": 2026, "month": 10, "day": 23}), 20261023)
	assert_eq(DailySeed.from_dict({"year": 2026.0, "month": 10.0, "day": 23.0, "hour": 5}), 20261023,
			"floats from JSON work too")
	assert_eq(DailySeed.from_dict({}), 0)


func test_daily_seeds_are_ordered_like_dates() -> void:
	assert_true(DailySeed.from_date(2026, 12, 31) < DailySeed.from_date(2027, 1, 1))
	assert_true(DailySeed.from_date(2026, 1, 31) < DailySeed.from_date(2026, 2, 1))


func test_date_text() -> void:
	assert_eq(DailySeed.format_date(2026, 1, 5), "2026-01-05")
	assert_eq(DailySeed.format_dict({"year": 2026, "month": 10, "day": 23}), "2026-10-23")
