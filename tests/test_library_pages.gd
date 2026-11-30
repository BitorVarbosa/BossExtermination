extends TestCase
## The Library's claims that pay their new pages (roadmap milestone 16, step 2, slice 2; DECISIONS CU18, CU28, X9;
## ARCHITECTURE §35.3, §35.8): a claim records its pages; schema version 9 and its identity migration (a version-8
## claim paid its chapter's count of milestone 8, LibraryRules.claimed_pages_v8); a chapter that grew is claimable
## again once complete, for the pages since its claim; a whole book is claimed once; the strip's states.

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


func _aria() -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")
	profile.gold = 100
	return profile


# Every page of [param affix]'s chapter seen at tier 1.
func _open_chapter(codex: Dictionary, affix: PropertyDef.Affix) -> void:
	var tiers := {}
	for prop: PropertyDef in _smith().properties:
		if prop.affix == affix:
			tiers[String(prop.id)] = [1]
	Codex.merge(codex, {"props": tiers}, "Aria", "2026-11-03")


# A version-8 save document whose books opened the nine properties of milestone 7 and claimed both property chapters
# and the whole properties book, as the build of milestone 15 wrote them (no "pages").
func _version_8_data() -> Dictionary:
	var props := {}
	for id: String in ["prop.sharp", "prop.vampiric", "prop.sturdy", "prop.swift", "prop.arcane", "prop.bear",
			"prop.owl", "prop.vigour", "prop.thorns"]:
		props[id] = {"tiers": [1, 2], "on": "2026-11-03", "by": "Aria"}
	return {"version": 8, "profiles": [], "stash": [], "unknown_stash": [], "codex": {"props": props, "claimed": {
		"props.prefix": {"by": "Aria", "on": "2026-11-04"}, "props.suffix": {"by": "Aria", "on": "2026-11-04"},
		"props.book": {"by": "Aria", "on": "2026-11-04"}, "items.weapon": {"by": "Aria", "on": "2026-11-05"},
	}}}


func test_a_version_8_save_loads_and_its_claims_paid_milestone_8s_pages() -> void:
	assert_true(SaveDocument.CURRENT_VERSION >= 9, "version 9 lets a claim record its pages (CU28)")
	var doc := SaveDocument.from_dict(_version_8_data())
	assert_eq(doc.version, SaveDocument.CURRENT_VERSION)
	var claim := Codex.entry(doc.codex, Codex.KEY_CLAIMED, LibraryRules.PREFIX_CHAPTER)
	assert_eq(claim, {"by": "Aria", "on": "2026-11-04"}, "the identity migration: the claim is kept as it was")
	assert_eq(Codex.paid_pages(doc.codex, LibraryRules.PREFIX_CHAPTER, 23, _rules()), 5, "Prefixes had 5 pages")
	assert_eq(Codex.paid_pages(doc.codex, LibraryRules.SUFFIX_CHAPTER, 20, _rules()), 4)
	assert_eq(Codex.paid_pages(doc.codex, "items.weapon", 11, _rules()), 11)
	var row := Codex.chapter(doc.codex, LibraryRules.PREFIX_CHAPTER, _rules(), _smith())
	assert_eq(int(row["due"]), 23, "23 new prefixes since the claim (milestones 16 and 17)")
	assert_eq(int(row["scrap"]), 46, "2 scrap a new page")
	assert_false(bool(row["ready"]), "not complete yet")
	assert_eq(LibraryText.chapter_state(row), "23 TO GO")
	# Milestone 16's step 4 grew the Weapons too (DECISIONS CU61): the claim paid 11, the new pages are due.
	var weapons := Codex.chapter(doc.codex, "items.weapon", _rules(), _smith())
	var grown := int(weapons["total"])
	assert_true(grown > 11, "the Weapons grew")
	assert_eq(int(weapons["paid"]), 11, "what its claim paid")
	assert_eq(int(weapons["due"]), grown - 11, "the pages since the claim are due")
	assert_eq(int(weapons["gold"]), (grown - 11) * 15, "15 gold a new page")
	assert_false(bool(weapons["ready"]), "not complete again yet")
	assert_true(LibraryText.chapter_state(weapons).ends_with("TO GO"), LibraryText.chapter_state(weapons))
	assert_eq(doc.to_dict()["version"], SaveDocument.CURRENT_VERSION, "written as the current version")


func test_a_grown_chapter_pays_its_new_pages_once_complete() -> void:
	var doc := SaveDocument.from_dict(_version_8_data())
	var codex := doc.codex
	var profile := _aria()
	var reason := Codex.claim(codex, profile, LibraryRules.PREFIX_CHAPTER, "2026-11-12", _rules(), _smith())
	assert_eq(reason, "The Prefixes chapter has 23 pages to go.", "incomplete: refused")
	_open_chapter(codex, PropertyDef.Affix.PREFIX)
	var row := Codex.chapter(codex, LibraryRules.PREFIX_CHAPTER, _rules(), _smith())
	assert_true(bool(row["ready"]))
	assert_eq(LibraryText.chapter_state(row), "READY")
	assert_eq(Codex.claim(codex, profile, LibraryRules.PREFIX_CHAPTER, "2026-11-12", _rules(), _smith()), "")
	assert_eq(SmithState.scrap(profile), 46, "23 new pages at 2 scrap")
	var claim := Codex.entry(codex, Codex.KEY_CLAIMED, LibraryRules.PREFIX_CHAPTER)
	assert_eq(claim, {"by": "Aria", "on": "2026-11-12", "pages": 28}, "the claim records its pages")
	assert_eq(Codex.claim(codex, profile, LibraryRules.PREFIX_CHAPTER, "2026-11-13", _rules(), _smith()),
		"Aria already claimed the Prefixes reward.", "nothing more is due")
	assert_eq(SmithState.scrap(profile), 46)
	_open_chapter(codex, PropertyDef.Affix.SUFFIX)
	assert_eq(Codex.claim(codex, profile, LibraryRules.PROPS_BOOK_CHAPTER, "2026-11-13", _rules(), _smith()),
		"Aria already claimed the Properties book reward.", "a whole book is claimed once (CU18)")
	assert_eq(Codex.claim(codex, profile, LibraryRules.SUFFIX_CHAPTER, "2026-11-13", _rules(), _smith()), "")
	assert_eq(SmithState.scrap(profile), 46 + 44, "22 new suffixes")


func test_a_new_claim_pays_the_whole_chapter_and_records_its_pages() -> void:
	var codex := {}
	_open_chapter(codex, PropertyDef.Affix.SUFFIX)
	var profile := _aria()
	assert_eq(Codex.claim(codex, profile, LibraryRules.SUFFIX_CHAPTER, "2026-11-12", _rules(), _smith()), "")
	assert_eq(SmithState.scrap(profile), 52, "26 suffixes at 2 scrap")
	assert_eq(int(Codex.entry(codex, Codex.KEY_CLAIMED, LibraryRules.SUFFIX_CHAPTER)["pages"]), 26)
	_open_chapter(codex, PropertyDef.Affix.PREFIX)
	assert_eq(Codex.claim(codex, profile, LibraryRules.PROPS_BOOK_CHAPTER, "2026-11-12", _rules(), _smith()), "")
	assert_eq(SmithState.scrap(profile), 52 + 10, "the whole book's 10 scrap")


func test_the_pages_are_normalized_and_round_trip() -> void:
	var raw := {"claimed": {"props.prefix": {"by": "Aria", "on": "2026-11-12", "pages": 23.0},
		"props.suffix": {"by": "Aria", "pages": "many"}, "items.weapon": {"by": "Aria", "pages": -3}}}
	var codex := Codex.normalized(raw)
	assert_eq(Codex.entry(codex, Codex.KEY_CLAIMED, "props.prefix"), {"by": "Aria", "on": "2026-11-12", "pages": 23})
	assert_eq(Codex.entry(codex, Codex.KEY_CLAIMED, "props.suffix"), {"by": "Aria"}, "a bad count is dropped")
	assert_eq(Codex.entry(codex, Codex.KEY_CLAIMED, "items.weapon"), {"by": "Aria"})
	var doc := SaveDocument.from_dict({"version": 9, "profiles": [], "stash": [], "unknown_stash": [],
		"codex": codex})
	var again := SaveDocument.from_dict(doc.to_dict())
	assert_eq(again.codex, codex, "the pages round-trip")


func test_a_claim_through_the_service_writes_its_pages() -> void:
	_store = MemoryFileStore.new()
	_store.write_text(SaveService.SAVE_KEY, JSON.stringify(_version_8_data()))
	_service = Fixtures.service(_store)
	_service.def_resolver = DB.get_def
	assert_eq(_service.create_profile(_aria()), "")
	var tiers := {}
	for prop: PropertyDef in _smith().properties:
		if prop.affix == PropertyDef.Affix.PREFIX:
			tiers[String(prop.id)] = [3]
	assert_eq(_service.record_run("Aria", Enums.RunEnd.LEFT_SAVED, false, "", -1, false, {"props": tiers},
		"2026-11-12"), "")
	assert_eq(_service.claim_reward("Aria", LibraryRules.PREFIX_CHAPTER, "2026-11-12", _rules(), _smith()), "")
	var stored := Fixtures.stored_json(_store, SaveService.SAVE_KEY)
	assert_eq(stored.get("version"), float(SaveDocument.CURRENT_VERSION))
	var claim: Dictionary = stored["codex"]["claimed"]["props.prefix"]
	assert_eq(claim.get("pages"), 28.0, "written with the claim")
	assert_eq(SmithState.scrap(_service.get_profile("Aria")), 46)
