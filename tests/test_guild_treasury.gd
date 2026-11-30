extends TestCase
## The treasury (roadmap milestone 1, slice 1; DECISIONS GU2, GU3, GU30; ARCHITECTURE §20.4, §20.9): gold is a
## per-profile counter; in a run the hero's pickups, chest loot and stash withdrawals of gold go into the purse
## instead of the bag; the Gold Fire Ward spends the purse; a saved leave banks the purse into the treasury and any
## other end keeps nothing; the starting kit's gold goes to the treasury; save schema version 2 migrates the bag's
## gold of a version-1 profile into its treasury and keeps everything else.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func _gold() -> ItemDef:
	return DB.item(&"item.gold")


# --- The profile and the save --------------------------------------------------------------------------------------


func test_the_starting_kit_puts_its_gold_in_the_treasury() -> void:
	var profile := RunFixture.kit_profile()
	assert_eq(profile.gold, 1, "the shipped kit holds one gold coin")
	for entry: Dictionary in profile.bag:
		assert_ne(str(entry["item"]), "item.gold", "no gold stack in the bag")


func test_a_version_2_profile_round_trips_its_guild_keys() -> void:
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	profile.gold = 120
	var member := CompanionRecord.new()
	member.uid = "20261029-1"
	member.name = "Brannoc"
	member.archetype_id = "archetype.guardian"
	member.level = 4
	member.equipment.append({"slot": "right_hand", "item": "item.sword"})
	profile.companions.append(member)
	profile.party_last.append("20261029-1")
	profile.guild = {"date": "20261029", "applicants_taken": [1]}
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(copy.to_dict(), profile.to_dict())
	assert_eq(copy.gold, 120)
	assert_eq(copy.companions.size(), 1)
	assert_eq(copy.companion("20261029-1").name, "Brannoc")
	assert_null(copy.companion("nobody"))
	assert_eq(copy.party_last, ["20261029-1"] as Array[String])
	assert_eq(copy.guild["applicants_taken"], [1])


func test_profile_reading_normalises_the_guild_keys() -> void:
	var data := {"name": "Ana", "gold": -5, "companions": [{"uid": "a", "level": 0, "growth": "sleeping",
		"state": "wounded", "behaviour": {"potion_pct": 250}}, {"uid": "a", "name": "twin"}, "not a member"],
		"party_last": ["a", "a", 3], "guild": {"date": 20261029, "applicants_taken": [2, 2, "x", 0]},
		"ledger": [{"found": 70}, 4]}
	var profile := PlayerProfile.from_dict(data)
	assert_eq(profile.gold, 0, "the treasury is never negative")
	assert_eq(profile.companions.size(), 1, "a repeated uid and a non-object are dropped")
	var member := profile.companions[0]
	assert_eq(member.level, 1)
	assert_eq(member.growth, CompanionRecord.GROWTH_LEARNING, "an unknown growth is Learning")
	assert_true(member.is_wounded())
	assert_eq(member.behaviour["potion_pct"], 100)
	assert_eq(member.behaviour["order"], "follow")
	assert_eq(profile.party_last, ["a"] as Array[String])
	assert_eq(profile.guild, {"date": "", "applicants_taken": [2, 0]})
	assert_eq(profile.ledger, [{"found": 70}] as Array[Dictionary])


func test_version_1_saves_move_the_bag_gold_into_the_treasury() -> void:
	var data := {"version": 1, "profiles": [
		{"name": "Ana", "bag": [{"slot": 0, "item": "item.gold", "count": 30}, {"slot": 1, "item": "it.dagger",
			"count": 1}, {"slot": 4, "item": "item.gold", "count": 12}]},
		{"name": "Bo"}],
		"stash": [{"slot": 0, "item": "item.gold", "count": 7}]}
	var migrated := SaveDocument.migrate(data)
	assert_eq(migrated["version"], SaveDocument.CURRENT_VERSION, "upgraded through version 2 (and 3, SM13)")
	var ana: Dictionary = migrated["profiles"][0]
	assert_eq(ana["gold"], 42, "both bag stacks are banked")
	assert_eq(ana["bag"], [{"slot": 1, "item": "it.dagger", "count": 1}], "the other stacks keep their slots")
	assert_eq(ana["companions"], [])
	assert_eq(ana["party_last"], [])
	assert_eq(ana["guild"], {})
	assert_eq(ana["ledger"], [])
	assert_eq(migrated["profiles"][1]["gold"], 0)
	assert_eq(migrated["stash"], data["stash"], "gold in the shared stash stays an item")
	assert_eq(data["profiles"][0]["bag"].size(), 3, "migrate works on a copy")
	var doc := SaveDocument.from_dict(data)
	assert_eq(doc.version, SaveDocument.CURRENT_VERSION)
	assert_eq(doc.find_profile("Ana").gold, 42)
	assert_eq(doc.to_dict()["version"], SaveDocument.CURRENT_VERSION)


# --- The purse -----------------------------------------------------------------------------------------------------


func test_a_gold_pile_goes_into_the_purse() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var bag_before := _fx.run.player.inventory.to_records()
	ItemPiles.drop(_fx.run, Vector2i(3, 2), [ItemStack.new(_gold(), 9)] as Array[ItemStack])
	assert_true(_fx.submit(MoveAction.new(Vector2i(3, 2))).accepted)
	assert_eq(_fx.run.player.purse, 9)
	assert_eq(_fx.run.player.inventory.to_records(), bag_before, "no bag slot taken")
	var pickups := RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.PICKUP)
	assert_eq(pickups.size(), 1)
	assert_eq(pickups[0].text, "+9 Gold")
	assert_true(RunFixture.log_lines(_fx.last_batch()).has("You pick up: Gold ×9."))
	assert_true(_fx.run.tracker.items_found.has("Gold ×9"), "found gold is still counted for the summary")


func test_gold_fits_even_in_a_full_bag() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var bag := _fx.run.player.inventory
	while bag.first_empty() >= 0:
		bag.add(DB.item(&"it.dagger"), 1)
	ItemPiles.drop(_fx.run, Vector2i(2, 2), [ItemStack.new(_gold(), 5)] as Array[ItemStack])
	assert_eq(PickupAction.new().validate(_fx.run, _fx.run.player), "", "the purse has room")
	assert_true(_fx.submit(PickupAction.new()).accepted)
	assert_eq(_fx.run.player.purse, 5)
	assert_null(_fx.run.current_floor.occupancy.pile_at(Vector2i(2, 2)), "the pile is gone")


func test_chest_gold_goes_into_the_purse() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var chest := _fx.spawn(&"prop.chest", Vector2i(3, 2))
	chest.loot.assign([ItemStack.new(_gold(), 6)] as Array[ItemStack])
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted)
	assert_eq(_fx.run.player.purse, 6)
	assert_eq(_fx.run.player.inventory.count_of(_gold()), 0)


func test_a_stash_withdrawal_of_gold_goes_into_the_purse() -> void:
	_fx = RunFixture.make(RunFixture.SEED, null, [{"slot": 2, "item": "item.gold", "count": 14}])
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var chest := _fx.spawn(&"prop.stash", Vector2i(3, 2))
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted)
	assert_eq(_fx.run.stash_withdraw(2, 5), "")
	assert_eq(_fx.run.player.purse, 5)
	assert_eq(_fx.run.stash.stack_at(2).count, 9, "the rest stays in the stash")
	assert_eq(_fx.messages[_fx.messages.size() - 1], "You take from the stash: Gold ×5.")
	assert_eq(_fx.run.stash_withdraw(2, 99), "")
	assert_eq(_fx.run.player.purse, 14)
	assert_null(_fx.run.stash.stack_at(2))
	assert_eq(_fx.run.player.inventory.count_of(_gold()), 0, "never in the bag")


func test_add_gold_ignores_nothing_and_counts() -> void:
	_fx = RunFixture.make()
	assert_eq(_fx.run.add_gold(0), 0)
	assert_eq(_fx.run.add_gold(-3), 0)
	assert_eq(_fx.run.add_gold(4), 4)
	assert_eq(_fx.run.purse(), 4)


# --- The Fire Ward -------------------------------------------------------------------------------------------------


func test_the_fire_ward_spends_the_purse() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	var hero := _fx.run.player
	hero.purse = 2
	var fire := DB.get_def(&"element.fire") as ElementDef
	var hp := hero.stats.hp.current
	_burn(hero, fire)
	assert_eq(hero.purse, 1, "one coin per warded hit")
	assert_eq(hero.stats.hp.current, hp, "the hit was cancelled")
	_burn(hero, fire)
	assert_eq(hero.purse, 0)
	_burn(hero, fire)
	assert_true(hero.stats.hp.current < hp, "an empty purse wards nothing")


func _burn(hero: Entity, fire: ElementDef) -> void:
	var req := DamageRequest.new()
	req.attacker_id = 0
	req.victim_id = hero.id
	req.amount = 3.0
	req.element = fire
	_fx.run.damage.apply(req)


# --- The commit ----------------------------------------------------------------------------------------------------


func test_a_saved_leave_banks_the_purse() -> void:
	var stored := RunFixture.kit_profile()
	stored.gold = 50
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_fx.run.player.purse = 23
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(_fx.sink.last_committed_profile().gold, 73, "the committed treasury holds the purse")
	assert_eq(_fx.run.profile.gold, 73, "and so does the working copy")
	assert_eq(outcome.result.purse, 23)
	assert_eq(outcome.result.treasury_before, 50)
	assert_eq(outcome.result.treasury_after, 73)


func test_a_failed_commit_banks_nothing() -> void:
	var stored := RunFixture.kit_profile()
	stored.gold = 50
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_fx.run.player.purse = 23
	_fx.sink.commit_error = "disk full"
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	_fx.run.request_leave()
	assert_false(_fx.run.confirm_leave().ok)
	assert_eq(_fx.run.profile.gold, 50, "the working copy is unchanged")
	_fx.sink.commit_error = ""
	assert_true(_fx.run.confirm_leave().ok, "the retry banks once")
	assert_eq(_fx.sink.last_committed_profile().gold, 73)
	assert_eq(_fx.run.profile.gold, 73)


func test_an_abandon_keeps_nothing_of_the_purse() -> void:
	var stored := RunFixture.kit_profile()
	stored.gold = 50
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_fx.run.player.purse = 23
	var result := _fx.run.abandon()
	assert_eq(_fx.sink.commit_count(), 0)
	assert_eq(result.purse, 23)
	assert_eq(result.treasury_before, 50)
	assert_eq(result.treasury_after, 50, "the purse is lost with the run")


func test_a_revisit_leave_keeps_nothing_of_the_purse() -> void:
	var stored := RunFixture.kit_profile()
	stored.gold = 50
	_fx = RunFixture.make(RunFixture.SEED, stored, [], Enums.DungeonKind.RANDOM, false, false)
	stored.visited.append(_fx.run.dungeon_id)
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_fx.run.player.purse = 23
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	_fx.run.request_leave()
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_false(outcome.result.saved)
	assert_eq(_fx.sink.commit_count(), 0)
	assert_eq(outcome.result.treasury_after, 50)
