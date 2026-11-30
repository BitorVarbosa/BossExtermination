extends RefCounted
## The fixed world of the screenshot tool (tools/screenshot.tscn, M17): a save in memory behind the SaveManager autoload
## with three characters and a shared stash, and the run every dungeon capture plays (the online daily of 2026-10-23).
##
## Why it exists: a capture is only worth comparing with the next one when everything it shows is fixed: names, bodies,
## levels, play records and "last played" times (written with a fixed clock), the bag and the hotbar of the hero, the
## stash, the dungeon seed and the date. Nothing here reads the system clock or touches user://saves: the real
## SaveManager runs on a MemoryFileStore ([method install]), so the menus and the run's own save path (the leave
## commit, the run marker, the hotbar prefs) are the shipped code paths, writing into memory.

## The hero of every dungeon capture (the most recently played character, so the menu selects it).
const HERO := "Aria"
## A second character: an ironman dwarf, played earlier.
const SECOND := "Borin"
## A third character: level 7, today's daily done.
const THIRD := "Celeste"
## The daily's seed (DailySeed of 2026-10-23).
const RUN_SEED := 20261023
## The daily's date text.
const DATE_TEXT := "2026-10-23"
## The fixed "now" of the save service (UTC), as Time date fields.
const NOW := {"year": 2026, "month": 10, "day": 23, "hour": 10, "minute": 17, "second": 55}
## Bag additions of the hero beyond the starting kit: [item id, count] (a Long Sword for the IF EQUIPPED comparison,
## Scrolls of Frost, Potions of Healing and bread).
const HERO_EXTRAS: Array = [["it.longsword", 1], ["it.scrollfrost", 2], ["it.heal", 2], ["it.bread", 3]]
## The shared stash: [item id, count].
const STASH: Array = [["it.gem", 3], ["it.ringhp", 1], ["it.bread", 5], ["it.helm", 1], ["it.scrollfire", 2]]


## Builds the save in a new MemoryFileStore, points SaveManager at it and returns the store.
static func install() -> MemoryFileStore:
	var store := MemoryFileStore.new()
	var service := SaveService.new(store)
	service.clock = func() -> int: return Time.get_unix_time_from_datetime_dict(NOW)
	service.reload()
	var game := DB.config
	var curve := game.progression.level_curve if game.progression != null else null
	var hero := _profile(HERO, "body.human_f", false, 3, "2026-10-01")
	hero.skill_points = 2
	hero.xp = int((curve.xp_for_next(3) if curve != null else 100) * 0.3)
	hero.known_skills.append("skill.frostbolt")
	hero.known_skills.append("skill.heal")
	for extra: Array in HERO_EXTRAS:
		_add_to_bag(hero, str(extra[0]), int(extra[1]))
	hero.visited.append(DungeonId.make(String(game.default_run.id), 20261022, false))
	_store(service, hero, {"runs": 9, "deaths": 3, "dailies_completed": 2, "last_daily": "2026-10-22",
			"last_played": _unix(2026, 10, 22, 20)})
	service.save_prefs(HERO, {"hotbar": _hotbar([["skill", "skill.fireball"], ["skill", "skill.frostbolt"],
			["skill", "skill.heal"], ["skill", "skill.guard"], ["item", "item.healthpotion"],
			["item", "it.scrollfrost"], [], [], []])})
	var second := _profile(SECOND, "body.dwarf_m", true, 1, "2026-10-19")
	_store(service, second, {"runs": 1, "deaths": 0, "dailies_completed": 0, "last_daily": "",
			"last_played": _unix(2026, 10, 20, 18)})
	var third := _profile(THIRD, "body.elf_f", false, 7, "2026-09-12")
	third.skill_points = 0
	third.strength = 2
	third.dexterity = 2
	third.intellect = 2
	third.visited.append(DungeonId.make(String(game.default_run.id), RUN_SEED, false))
	_store(service, third, {"runs": 31, "deaths": 12, "dailies_completed": 5, "last_daily": DATE_TEXT,
			"last_played": _unix(2026, 10, 21, 9)})
	var records: Array = []
	for i in STASH.size():
		var entry: Array = STASH[i]
		records.append({"slot": i, "item": str(entry[0]), "count": int(entry[1])})
	var stored_hero := service.get_profile(HERO)
	var error := service.commit_run(stored_hero, records)
	if not error.is_empty():
		push_warning("Screenshot: the stash could not be stored: %s" % error)
	SaveManager.use_store(store)
	return store


## The hero's online daily of the fixed date.
static func daily_selection(profile_name: String = HERO) -> RunSelection:
	return RunSelection.make(profile_name, DB.config.default_run.id, RUN_SEED, Enums.DungeonKind.DAILY, true,
			DATE_TEXT)


## A level-[param level] profile with the starting kit, the points of its level unspent.
static func _profile(profile_name: String, body: String, ironman: bool, level: int, created: String) -> PlayerProfile:
	var profile := PlayerProfile.create(profile_name, body, ironman, created)
	StartingKit.grant(profile, DB.config)
	profile.level = level
	profile.skill_points = level - 1
	return profile


## Creates [param profile] in [param service] and writes its play [param record].
static func _store(service: SaveService, profile: PlayerProfile, record: Dictionary) -> void:
	var error := service.create_profile(profile)
	if error.is_empty():
		error = service.save_record(profile.name, record)
	if not error.is_empty():
		push_warning("Screenshot: the character %s could not be stored: %s" % [profile.name, error])


## Puts [param count] of [param item_id] in the first free bag slot of [param profile].
static func _add_to_bag(profile: PlayerProfile, item_id: String, count: int) -> void:
	var used := {}
	for record: Dictionary in profile.bag:
		used[int(record.get("slot", -1))] = true
	var slot := 0
	while used.has(slot):
		slot += 1
	profile.bag.append({"slot": slot, "item": item_id, "count": count})


## Hotbar prefs from [kind, id] pairs ([] = an empty slot).
static func _hotbar(pairs: Array) -> Array:
	var list: Array = []
	for pair: Array in pairs:
		var entry: Variant = null
		if pair.size() == 2:
			entry = {"kind": str(pair[0]), "id": str(pair[1])}
		list.append(entry)
	return list


## Unix seconds of a UTC date and hour.
static func _unix(year: int, month: int, day: int, hour: int) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": hour,
			"minute": 0, "second": 0})
