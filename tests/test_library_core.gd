extends TestCase
## The Library's books in the save (roadmap milestone 8, slice 1; DECISIONS BC2 to BC9, BC12, BC13, BC16, BC17, BC19;
## ARCHITECTURE §27.2, §27.3, §27.5): the rules as content (the bestiary's order, the items book's pages and chapters,
## the properties' chapters); Codex (normalizing, merging, chapters, ready rewards, claims and their refusals); schema
## version 4 (a version-3 save loads with empty books); the run-end write (with the play record, alone for a deleted
## profile, nothing for an unknown one); a claim's one write; the ledger's rewards.

## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var _store: MemoryFileStore
var _service: SaveService


func after_each() -> void:
	_service = null
	_store = null


func _rules() -> LibraryRules:
	return DB.config.library


func _smith() -> SmithRules:
	return DB.config.smith


func _stored(profile: PlayerProfile) -> void:
	_store = MemoryFileStore.new()
	_service = Fixtures.service(_store)
	_service.def_resolver = DB.get_def
	assert_eq(_service.create_profile(profile), "")


func _aria(gold: int = 100) -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.name = "Aria"
	profile.gold = gold
	return profile


# The page count of the items chapter [param chapter_id].
func _size(chapter_id: String) -> int:
	for chapter: Dictionary in _rules().item_chapters():
		if chapter["id"] == chapter_id:
			return (chapter["pages"] as Array).size()
	return 0


# The pages _with_chapter(WEAPON) opens, less the Runed Sword the refusal test leaves out.
func _weapons_found() -> int:
	var found := 0
	for item: ItemDef in _rules().item_pages():
		found += int(item.category == Enums.ItemCategory.WEAPON and item.id != &"it.runedsword")
	return found


# Books with every page of the items chapter [param category] found once.
func _with_chapter(category: int) -> Dictionary:
	var codex := {}
	var items := {}
	for item: ItemDef in _rules().item_pages():
		if item.category == category:
			items[String(item.id)] = 1
	Codex.merge(codex, {"items": items}, "Bram", "2026-11-02")
	return codex


func test_the_rules_list_the_enemies_and_read_them_by_xp_then_name() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.library")
	assert_eq(rules.id, LibraryRules.ID)
	# DECISIONS CU17, CU67: the port's 24 first, then every kind of the content update in its table's order; the
	# pages read by XP then name all the same (BC13).
	assert_true(rules.beasts.size() > 400, "the port's 24 and the content update's kinds")
	assert_eq(rules.beasts[0].id, &"enemy.bat")
	assert_eq(rules.beasts[1].id, &"enemy.rat2")
	assert_eq(rules.beasts[23].id, &"enemy.icedragon")
	var pages := rules.bestiary()
	assert_eq(pages.size(), rules.beasts.size())
	for i: int in range(1, pages.size()):
		var a := pages[i - 1]
		var b := pages[i]
		assert_true(a.xp_reward < b.xp_reward or (a.xp_reward == b.xp_reward and a.display_name < b.display_name),
				"%s before %s (BC13)" % [a.display_name, b.display_name])
	assert_eq(rules.steps, PackedInt32Array([1, 3, 10]))
	assert_eq([rules.step_for(0), rules.step_for(1), rules.step_for(2), rules.step_for(3), rules.step_for(9),
		rules.step_for(10), rules.step_for(37)], [0, 1, 1, 2, 2, 3, 3])


func test_the_items_book_lists_the_pools_in_seven_chapters() -> void:
	# Milestone 16 grew the pools from 36 pages to every base of steps 3 and 4 (DECISIONS CU17, CU18): the chapters
	# are the Market's six categories and the Legendary one (X8), 15 gold a page.
	var pages := _rules().item_pages()
	var ids := {}
	for item: ItemDef in pages:
		assert_false(ids.has(item.id), "%s once" % item.id)
		ids[item.id] = true
	for port_id: StringName in [&"it.dagger", &"it.runedsword", &"it.plate", &"it.ringstr", &"it.wandfire",
			&"it.tomefrost", &"it.heal", &"it.bread", &"it.gem", &"item.elvenbow"]:
		assert_true(ids.has(port_id), "milestone 8's %s stays" % port_id)
	assert_false(ids.has(&"item.sword"), "the kit's items are not in it")
	assert_false(ids.has(&"item.gold"))
	var chapters := _rules().item_chapters()
	var labels: Array = []
	var total := 0
	for chapter: Dictionary in chapters:
		labels.append(chapter["label"])
		var members: Array = chapter["pages"]
		total += members.size()
		assert_eq(chapter["gold"], members.size() * 15, "%s pays 15 a page" % chapter["label"])
		for i: int in range(1, members.size()):
			var a := members[i - 1] as ItemDef
			var b := members[i] as ItemDef
			assert_true(a.category < b.category or (a.category == b.category and (a.rarity < b.rarity
					or (a.rarity == b.rarity and a.value <= b.value))),
				"%s: %s before %s (category, rarity, then value)" % [chapter["label"], a.id, b.id])
	assert_eq(labels, ["Weapons", "Armour", "Jewellery", "Tomes and wands", "Supplies", "Valuables", "Legendary"])
	assert_eq(total, pages.size(), "every page in one chapter")
	assert_eq(chapters[0]["id"], "items.weapon")
	assert_eq(chapters[6]["id"], LibraryRules.LEGENDARY_CHAPTER)
	for item: ItemDef in chapters[6]["pages"]:
		assert_eq(item.rarity, Enums.Rarity.LEGENDARY, "%s is Legendary" % item.id)
	assert_eq((pages[pages.size() - 1] as ItemDef).rarity, Enums.Rarity.LEGENDARY, "the Legendary pages come last")


func test_the_properties_book_has_prefixes_and_suffixes() -> void:
	var chapters := _rules().prop_chapters(_smith())
	assert_eq(chapters.size(), 2)
	# Milestone 16 grew the properties from 9 to 43 (DECISIONS CU24), milestone 17 to 54 (AT16): 28 prefixes and 26
	# suffixes, 2 scrap a page.
	assert_eq([chapters[0]["id"], (chapters[0]["pages"] as Array).size(), chapters[0]["scrap"]],
		[LibraryRules.PREFIX_CHAPTER, 28, 56])
	assert_eq([chapters[1]["id"], (chapters[1]["pages"] as Array).size(), chapters[1]["scrap"]],
		[LibraryRules.SUFFIX_CHAPTER, 26, 52])
	assert_true(_rules().prop_chapters(null).is_empty(), "no smith, no properties book")


func test_normalized_books_keep_good_entries_and_unknown_ids() -> void:
	var raw := {"beasts": {"enemy.goblin": {"n": 3.0, "on": "2026-11-03", "by": "Aria"}, "enemy.gone": {"n": 2},
		"enemy.none": {"n": 0}, "": {"n": 4}, "enemy.bad": "x"},
		"props": {"prop.vampiric": {"tiers": [3, 1, 3, 9, 1.5]}, "prop.empty": {"tiers": []}},
		"claimed": {"items.weapon": {"by": "Aria", "on": "2026-11-12"}}, "noise": 4}
	var books := Codex.normalized(raw)
	assert_eq(books["beasts"], {"enemy.goblin": {"n": 3, "on": "2026-11-03", "by": "Aria"},
		"enemy.gone": {"n": 2}}, "an unknown id is kept (S1); counts below 1 and bad entries are dropped")
	assert_eq(books["props"], {"prop.vampiric": {"tiers": [1, 3]}}, "tiers 1 to 5, whole, sorted, once")
	assert_false(books.has("items"), "an empty book is left out")
	assert_false(books.has("noise"))
	assert_eq(Codex.normalized({}), {})
	assert_eq(Codex.kills(books, "enemy.goblin"), 3)
	assert_eq(Codex.tiers(books, "prop.vampiric"), PackedInt32Array([1, 3]))
	assert_true(Codex.is_open(books, Codex.KEY_PROPS, "prop.vampiric"))
	assert_false(Codex.is_open(books, Codex.KEY_ITEMS, "it.longsword"))


func test_merging_sums_counts_joins_tiers_and_keeps_the_first_finder() -> void:
	var codex := {}
	Codex.merge(codex, {"beasts": {"enemy.goblin": 2}, "items": {"it.longsword": 1},
		"props": {"prop.bear": [2]}}, "Aria", "2026-11-03")
	Codex.merge(codex, {"beasts": {"enemy.goblin": 9, "enemy.bat": 1}, "props": {"prop.bear": [4, 2]}}, "Bram",
		"2026-11-04")
	assert_eq(codex["beasts"]["enemy.goblin"], {"n": 11, "on": "2026-11-03", "by": "Aria"})
	assert_eq(codex["beasts"]["enemy.bat"], {"n": 1, "on": "2026-11-04", "by": "Bram"})
	assert_eq(codex["props"]["prop.bear"], {"tiers": [2, 4], "on": "2026-11-03", "by": "Aria"})
	assert_true(Codex.is_mastered(codex, "enemy.goblin", _rules()), "eleven kills master it")
	assert_false(Codex.is_mastered(codex, "enemy.bat", _rules()))


# DECISIONS UL2 (the user's item 2, 2026-11-14): a merge marks the pages it opens new, and with the rules the pages it
# adds to (a beast's next step, a property's new tier); looking at one clears it; the books keep the list through a
# save's normalizing, and a save without it has nothing new.
func test_merging_marks_new_pages_until_they_are_seen() -> void:
	var codex := {}
	Codex.merge(codex, {"beasts": {"enemy.goblin": 1}, "items": {"it.longsword": 1}, "props": {"prop.bear": [2]}},
		"Aria", "2026-11-03", _rules())
	assert_eq(Codex.new_count(codex), 3, "three pages opened")
	assert_true(Codex.is_new(codex, Codex.KEY_BEASTS, "enemy.goblin"))
	assert_eq(Codex.new_count(codex, Codex.KEY_ITEMS), 1)
	assert_true(Codex.mark_seen(codex, Codex.KEY_BEASTS, "enemy.goblin"))
	assert_true(Codex.mark_seen(codex, Codex.KEY_ITEMS, "it.longsword"))
	assert_true(Codex.mark_seen(codex, Codex.KEY_PROPS, "prop.bear"))
	assert_false(Codex.mark_seen(codex, Codex.KEY_PROPS, "prop.bear"), "once")
	assert_false(codex.has(Codex.KEY_NEW), "an empty list goes")
	Codex.merge(codex, {"beasts": {"enemy.goblin": 1}, "items": {"it.longsword": 3}, "props": {"prop.bear": [2]}},
		"Aria", "2026-11-04", _rules())
	assert_eq(Codex.new_count(codex), 0, "a second kill, more swords and a known tier reveal nothing")
	Codex.merge(codex, {"beasts": {"enemy.goblin": 1}, "props": {"prop.bear": [4]}}, "Aria", "2026-11-05", _rules())
	assert_true(Codex.is_new(codex, Codex.KEY_BEASTS, "enemy.goblin"), "the third kill learns its stats")
	assert_true(Codex.is_new(codex, Codex.KEY_PROPS, "prop.bear"), "a new tier")
	var kept := Codex.normalized(codex)
	assert_eq(kept[Codex.KEY_NEW], {"beasts": ["enemy.goblin"], "props": ["prop.bear"]}, "kept through a load")
	assert_eq(Codex.normalized({"new": {"beasts": ["a", "a", "", 3], "noise": ["b"]}})[Codex.KEY_NEW],
		{"beasts": ["a"]}, "unique text ids of the three books")
	var plain := {}
	Codex.merge(plain, {"beasts": {"enemy.bat": 1}}, "Aria", "2026-11-03")
	Codex.merge(plain, {"beasts": {"enemy.bat": 2}}, "Aria", "2026-11-03")
	Codex.mark_seen(plain, Codex.KEY_BEASTS, "enemy.bat")
	Codex.merge(plain, {"beasts": {"enemy.bat": 9}}, "Aria", "2026-11-03")
	assert_eq(Codex.new_count(plain), 0, "without rules only an opened page is new")


func test_a_complete_chapter_is_ready_once() -> void:
	var codex := _with_chapter(Enums.ItemCategory.VALUABLE)
	var valuables := _size("items.valuable")
	var all := _rules().item_pages().size()
	var ready := Codex.ready(codex, _rules(), _smith())
	assert_eq(ready.size(), 1)
	assert_eq([ready[0]["id"], ready[0]["name"], ready[0]["gold"], ready[0]["open"], ready[0]["total"]],
		["items.valuable", "Valuables", valuables * 15, valuables, valuables])
	var weapons := Codex.chapter(codex, "items.weapon", _rules(), _smith())
	assert_eq([weapons["open"], weapons["total"], weapons["ready"]], [0, _size("items.weapon"), false])
	var book := Codex.chapter(codex, LibraryRules.ITEMS_BOOK_CHAPTER, _rules(), _smith())
	assert_eq([book["name"], book["open"], book["total"], book["gold"]], ["Items book", valuables, all, 150])
	var profile := _aria(100)
	assert_eq(Codex.claim(codex, profile, "items.valuable", "2026-11-12", _rules(), _smith()), "")
	assert_eq(profile.gold, 100 + valuables * 15)
	assert_eq(profile.guild.get(Codex.KEY_REWARDS), valuables * 15, "the gold waits for the next ledger entry (BC19)")
	assert_eq(codex["claimed"], {"items.valuable": {"by": "Aria", "on": "2026-11-12", "pages": valuables}},
		"a claim records its pages (DECISIONS CU28)")
	assert_true(Codex.ready(codex, _rules(), _smith()).is_empty())
	assert_eq(Codex.claim(codex, _aria(), "items.valuable", "2026-11-13", _rules(), _smith()),
		"Aria already claimed the Valuables reward.")


func test_claims_refuse_with_their_reasons_and_change_nothing() -> void:
	var codex := _with_chapter(Enums.ItemCategory.WEAPON)
	codex["items"].erase("it.runedsword")
	var profile := _aria(100)
	var before := codex.duplicate(true)
	assert_eq(Codex.claim(codex, profile, "items.weapon", "2026-11-12", _rules(), _smith()),
		"The Weapons chapter has 1 page to go.")
	assert_eq(Codex.claim(codex, profile, "items.armour", "2026-11-12", _rules(), _smith()),
		"The Armour chapter has %d pages to go." % _size("items.armour"))
	assert_eq(Codex.claim(codex, profile, LibraryRules.ITEMS_BOOK_CHAPTER, "2026-11-12", _rules(), _smith()),
		"The Items book has %d pages to go." % (_rules().item_pages().size() - _weapons_found()))
	assert_eq(Codex.claim(codex, null, "items.weapon", "2026-11-12", _rules(), _smith()), Codex.NO_PROFILE_REASON)
	assert_eq(Codex.claim(codex, profile, "items.nothing", "2026-11-12", _rules(), _smith()),
		Codex.UNKNOWN_CHAPTER_REASON)
	assert_eq(Codex.claim(codex, profile, "items.weapon", "2026-11-12", null, _smith()), Codex.NO_LIBRARY_REASON)
	assert_eq(codex, before)
	assert_eq(profile.gold, 100)
	assert_false(profile.guild.has(Codex.KEY_REWARDS))


func test_a_properties_chapter_pays_scrap() -> void:
	var codex := {}
	var tiers := {}
	for prop: PropertyDef in _smith().properties:
		if prop.affix == PropertyDef.Affix.PREFIX:
			tiers[String(prop.id)] = [1]
	Codex.merge(codex, {"props": tiers}, "Aria", "2026-11-03")
	var profile := _aria(100)
	assert_eq(Codex.claim(codex, profile, LibraryRules.PREFIX_CHAPTER, "2026-11-12", _rules(), _smith()), "")
	assert_eq(SmithState.scrap(profile), 56, "28 prefixes at 2 scrap (DECISIONS CU24, AT16)")
	assert_eq(profile.gold, 100, "scrap, not gold")
	assert_false(profile.guild.has(Codex.KEY_REWARDS), "scrap is not in the ledger")


func test_a_version_3_save_loads_with_empty_books_and_is_written_as_4() -> void:
	var data := {"version": 3, "profiles": [], "stash": [], "unknown_stash": []}
	var doc := SaveDocument.from_dict(data)
	assert_true(SaveDocument.CURRENT_VERSION >= 4, "version 4 added the books (BC12)")
	assert_eq(doc.codex, {})
	assert_false(doc.to_dict().has("codex"), "no books, no key")
	doc.codex = {"beasts": {"enemy.goblin": {"n": 1, "on": "2026-11-03", "by": "Aria"}}}
	var again := SaveDocument.from_dict(doc.to_dict())
	assert_eq(again.version, SaveDocument.CURRENT_VERSION)
	assert_eq(again.codex, doc.codex, "the books round-trip")
	assert_eq(doc.duplicate_deep().codex, doc.codex)


func test_the_run_end_writes_the_books_with_the_play_record() -> void:
	_stored(_aria())
	var record := {"beasts": {"enemy.goblin": 3}, "items": {"it.longsword": 1}, "props": {"prop.vampiric": [2]}}
	assert_eq(_service.record_run("Aria", Enums.RunEnd.LEFT_SAVED, false, "", -1, false, record, "2026-11-03"), "")
	var reloaded := Fixtures.service(_store)
	assert_eq(reloaded.get_profile("Aria").record["runs"], 1, "the play record in the same write")
	var books := reloaded.codex()
	assert_eq(books["beasts"]["enemy.goblin"], {"n": 3, "on": "2026-11-03", "by": "Aria"})
	assert_eq(books["props"]["prop.vampiric"]["tiers"], [2])
	assert_eq(Fixtures.stored_json(_store, SaveService.SAVE_KEY).get("version"), SaveDocument.CURRENT_VERSION)


func test_a_deleted_profile_still_writes_its_books_and_an_unknown_one_nothing() -> void:
	_stored(_aria())
	assert_eq(_service.record_run("Cass", Enums.RunEnd.DIED, false, "", -1, false, {"beasts": {"enemy.bat": 1}},
		"2026-11-03"), "", "an ironman deleted by its death (BC17)")
	assert_eq(Fixtures.service(_store).codex()["beasts"]["enemy.bat"]["by"], "Cass")
	var before := _store.read_text(SaveService.SAVE_KEY)
	assert_eq(_service.record_run("Dev", Enums.RunEnd.DIED, false, "", -1, false, {}, "2026-11-03"), "")
	assert_eq(_store.read_text(SaveService.SAVE_KEY), before, "nothing to write")


func test_a_bout_writes_its_kills() -> void:
	_stored(_aria())
	assert_eq(_service.record_run("Aria", Enums.RunEnd.WON, false, "", -1, true, {"beasts": {"enemy.ogre2": 2}},
		"2026-11-03"), "")
	var reloaded := Fixtures.service(_store)
	assert_eq(Codex.kills(reloaded.codex(), "enemy.ogre2"), 2)
	assert_eq(reloaded.get_profile("Aria").record["runs"], 0, "a bout is no run (CO18)")


func test_claiming_is_one_write_and_refused_during_a_run() -> void:
	_stored(_aria(100))
	var weapons := {}
	for item: ItemDef in _rules().item_pages():
		if item.category == Enums.ItemCategory.VALUABLE:
			weapons[String(item.id)] = 1
	assert_eq(_service.record_run("Aria", Enums.RunEnd.LEFT_SAVED, false, "", -1, false, {"items": weapons},
		"2026-11-03"), "")
	assert_eq(_service.claim_reward("Nobody", "items.valuable", "2026-11-12", _rules(), _smith()),
		Codex.NO_PROFILE_REASON)
	assert_eq(_service.begin_run_marker("Aria", false, "random:1"), "")
	assert_eq(_service.claim_reward("Aria", "items.valuable", "2026-11-12", _rules(), _smith()),
		SaveService.IN_RUN_REASON)
	_service.end_run_marker()
	assert_eq(_service.claim_reward("Aria", "items.valuable", "2026-11-12", _rules(), _smith()), "")
	var reloaded := Fixtures.service(_store)
	var valuables := _size("items.valuable")
	assert_eq(reloaded.get_profile("Aria").gold, 100 + valuables * 15)
	assert_eq(reloaded.get_profile("Aria").guild.get(Codex.KEY_REWARDS), valuables * 15)
	assert_eq(reloaded.codex()["claimed"]["items.valuable"], {"by": "Aria", "on": "2026-11-12", "pages": valuables})


func test_claimed_gold_joins_the_next_ledger_entry() -> void:
	var profile := _aria(100)
	profile.guild = {"date": "20261112", "applicants_taken": [], "fees": 7, "rewards": 165}
	var round_trip := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(round_trip.guild.get("rewards"), 165, "the guild day keeps the rewards")
	Ledger.append(profile, {"run": 1, "found": 20, "contracts": 0, "wages": 10, "bench": 0, "fees": 0})
	var entry: Dictionary = profile.ledger[0]
	assert_eq(entry.get("rewards"), 165)
	assert_eq(entry.get("fees"), 7)
	assert_eq(Ledger.income(entry), 185)
	assert_false(profile.guild.has("rewards"), "moved out of the guild day")
	assert_false(profile.guild.has("fees"))
