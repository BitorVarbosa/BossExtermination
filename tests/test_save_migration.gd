extends TestCase
## Save schema version 10 (roadmap milestone 17, step 1; DECISIONS AT20, AT21; ARCHITECTURE §36.5, §36.8, §36.9): the
## migration from version 9 refunds every hero's allocated points and tops them up to two a level, gives profiles and
## members Willpower and Vitality and every old hero the Adventurer class, and marks the one-time notice; the members'
## points are re-spread by their focus when the save loads; the notice is logged once by the first run. Schema 11
## (milestone 22 step 4, DECISIONS LV32): every item record may hold its quality "q"; the migration from 10 is the
## identity, so an old save loads with every item Basic.

const Fixtures := preload("res://tests/test_save_fixtures.gd")


# A version-9 save: Aria (level 4, STR 2 · DEX 1 · INT 0, 1 point unspent) with a level-5 Guardian on the roster
# (four points, one a level) and a grateful level-3 Ranger, and Bo (level 1, nothing allocated).
static func _version_9_data() -> Dictionary:
	var guardian := {"uid": "g-1", "name": "Brannoc", "body": "body.human_m", "archetype": "archetype.guardian",
		"focus": "", "trait": "", "level": 5, "xp": 0, "strength": 3, "dexterity": 1, "intellect": 0}
	var ranger := {"uid": "r-1", "name": "Sylla", "body": "body.elf_f", "archetype": "archetype.ranger", "focus": "",
		"trait": "", "level": 3, "xp": 0, "strength": 0, "dexterity": 2, "intellect": 0}
	return {"version": 9, "profiles": [
		{"name": "Aria", "body": "body.human_f", "level": 4, "xp": 10, "skill_points": 1, "strength": 2.0,
			"dexterity": 1, "intellect": 0, "prefs": {"hotbar": []}, "companions": [guardian],
			"grateful": [ranger]},
		{"name": "Bo", "body": "body.dwarf_m", "level": 1, "skill_points": 0},
	], "stash": [], "unknown_stash": []}


func test_version_9_migrates_to_10() -> void:
	# Milestone 22 step 4 (DECISIONS LV32): the chain goes on to version 11, whose step changes no data.
	assert_true(SaveDocument.CURRENT_VERSION >= 10, "version 10: the five attributes and the class (AT21)")
	var data := _version_9_data()
	var migrated := SaveDocument.migrate(data)
	assert_eq(migrated["version"], SaveDocument.CURRENT_VERSION)
	var aria: Dictionary = migrated["profiles"][0]
	assert_eq([aria["strength"], aria["dexterity"], aria["intellect"], aria["willpower"], aria["vitality"]],
			[0, 0, 0, 0, 0], "every point refunded")
	assert_eq(aria["skill_points"], 1 + 3 + 3, "1 unspent + 3 refunded + (level 4 - 1) for the new rate")
	assert_eq(aria["class"], "class.adventurer", "old heroes are Adventurers (AT19)")
	assert_eq(aria["prefs"], {"hotbar": [], "attributes_v10_seen": false}, "the notice is due once")
	var member: Dictionary = aria["companions"][0]
	assert_eq([member["willpower"], member["vitality"], member["strength"]], [0, 0, 3],
			"a member gains the two keys; its points wait for the load's re-spread")
	assert_eq(aria["grateful"][0]["vitality"], 0)
	var bo: Dictionary = migrated["profiles"][1]
	assert_eq([bo["skill_points"], bo["class"], bo["willpower"]], [0, "class.adventurer", 0])
	assert_eq(data["profiles"][0]["skill_points"], 1, "migrate works on a copy")
	var doc := SaveDocument.from_dict(data)
	var profile := doc.profiles[0]
	assert_eq([profile.skill_points, profile.hero_class, profile.willpower], [7, "class.adventurer", 0])
	assert_eq(doc.to_dict()["version"], SaveDocument.CURRENT_VERSION)


func test_a_new_profile_keeps_its_class_and_never_sees_the_notice() -> void:
	var profile := PlayerProfile.create("Cai", "body.elf_f", false, "2026-11-03")
	profile.willpower = 2
	profile.vitality = 1
	profile.hero_class = "class.mage"
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq([copy.willpower, copy.vitality, copy.hero_class], [2, 1, "class.mage"])
	assert_false(copy.prefs.has(SaveDocument.ATTRIBUTES_SEEN_PREF))
	var plain := PlayerProfile.from_dict({"name": "Dee"})
	assert_eq(plain.hero_class, "", "\"\" reads as the Adventurer (ARCHITECTURE §36.5)")


func test_the_members_are_re_spread_at_load() -> void:
	var store := MemoryFileStore.new()
	store.write_text(SaveService.SAVE_KEY, JSON.stringify(_version_9_data()))
	var service := SaveService.new(store)
	service.clock = Fixtures.fixed_clock
	service.respread_guild = DB.config.guild
	service.reload()
	var aria := service.get_profile("Aria")
	var guardian := aria.companion("g-1")
	assert_eq(guardian.points_spent(), 8, "level 5 at two points a level (AT20)")
	var focus := DB.config.guild.archetype("archetype.guardian").focus("")
	var expected := CompanionRecord.new()
	expected.level = 5
	PointAllocator.spend(expected, focus, 8)
	assert_eq(PointAllocator.points_of(guardian), PointAllocator.points_of(expected), "spent by its focus")
	assert_eq(aria.grateful_record("r-1").points_spent(), 4, "the grateful too")
	var plain := SaveService.new(MemoryFileStore.new())
	plain.reload()
	assert_null(plain.respread_guild, "without a guild nothing is re-spread")


func test_the_first_run_after_the_migration_logs_the_refund_once() -> void:
	var profile := RunFixture.kit_profile()
	profile.prefs[SaveDocument.ATTRIBUTES_SEEN_PREF] = false
	var fx := RunFixture.make(RunFixture.SEED, profile)
	assert_true(fx.run.attributes_notice_logged)
	var lines := PackedStringArray()
	for ev: VisualEvent in fx.opening.events:
		if ev.kind == Enums.VisualKind.LOG:
			lines.append(ev.text)
	assert_true(lines.has(RunSession.ATTRIBUTES_NOTICE), "\n".join(lines))
	assert_eq(RunSession.ATTRIBUTES_NOTICE,
			"Attributes changed: your points were refunded. Spend them on the Stats tab (C).")
	assert_eq(fx.run.profile.prefs[SaveDocument.ATTRIBUTES_SEEN_PREF], true, "the working copy marks it seen")
	fx.dispose()
	var again := RunFixture.make(RunFixture.SEED, RunFixture.kit_profile())
	assert_false(again.run.attributes_notice_logged, "a profile without the flag never sees it")
	again.dispose()


# --- schema 11 (milestone 22 step 4, DECISIONS LV32; ARCHITECTURE §41.8) --------------------------------------------


# A version-10 save: Aria with a rolled Long Sword +2 in her bag, a worn Ring Mail, a stashed Vampiric axe and a
# member wearing his kit.
static func _version_10_data() -> Dictionary:
	var guardian := {"uid": "g-1", "name": "Brannoc", "body": "body.human_m", "archetype": "archetype.guardian",
		"focus": "", "trait": "", "level": 5, "xp": 0, "strength": 6, "dexterity": 2, "intellect": 0, "willpower": 0,
		"vitality": 0, "equipment": [{"slot": "right_hand", "item": "it.mace"}]}
	return {"version": 10, "profiles": [
		{"name": "Aria", "body": "body.human_f", "level": 4, "xp": 10, "skill_points": 0, "strength": 4,
			"dexterity": 2, "intellect": 0, "willpower": 0, "vitality": 0, "class": "class.warrior",
			"bag": [{"slot": 0, "item": "it.longsword", "count": 1, "props": [{"id": "prop.sharp", "tier": 2}],
				"plus": 2}],
			"equipment": [{"slot": "chest", "item": "it.ringmail"}],
			"companions": [guardian]},
	], "stash": [{"slot": 3, "item": "it.axe", "count": 1, "props": [{"id": "prop.vampiric", "tier": 3}]}],
		"unknown_stash": []}


func test_version_10_migrates_to_11_and_keeps_every_item() -> void:
	assert_eq(SaveDocument.CURRENT_VERSION, 11, "version 11: the items' qualities (LV32)")
	var data := _version_10_data()
	var migrated := SaveDocument.migrate(data)
	assert_eq(migrated["version"], 11)
	var aria: Dictionary = migrated["profiles"][0]
	assert_eq(aria["bag"], data["profiles"][0]["bag"], "the identity: every record as it was")
	assert_eq([aria["level"], aria["strength"], aria["class"]], [4, 4, "class.warrior"],
		"heroes keep levels and points")
	var store := MemoryFileStore.new()
	store.write_text(SaveService.SAVE_KEY, JSON.stringify(_version_10_data()))
	var service := SaveService.new(store)
	service.def_resolver = DB.get_def
	service.reload()
	var profile := service.get_profile("Aria")
	assert_not_null(profile, "an old save loads")
	var sword := ItemForge.from_record(profile.bag[0], DB.get_def)
	assert_eq(sword.id, &"it.longsword", "the item keeps its id")
	assert_eq(sword.quality(), 0, "and becomes Basic")
	assert_eq(sword.plus(), 2, "its smith level")
	assert_eq(String(sword.mods.properties[0].id), "prop.sharp", "its properties")
	assert_eq(sword.display_name, "Sharp Long Sword +2", "named without a quality")
	assert_eq(ItemForge.from_record(profile.equipment[0], DB.get_def).id, &"it.ringmail")
	assert_eq(str(profile.companion("g-1").equipment[0]["item"]), "it.mace", "a member's gear too")
	assert_eq(str(service.stash_records()[0]["item"]), "it.axe", "the stash too")
	assert_eq(service.document().to_dict()["version"], 11, "written back as version 11")
	# A record with a quality round-trips through the profile.
	profile.bag[0][ItemMods.KEY_QUALITY] = 3
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(ItemForge.from_record(copy.bag[0], DB.get_def).quality(), 3, "q survives a save")
