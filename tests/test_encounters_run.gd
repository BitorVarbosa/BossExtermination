extends TestCase
## Encounters in a real run (roadmap milestone 13, slice 1; DECISIONS EN7, EN8, EN11 to EN14, EN16, EN18 to EN20;
## ARCHITECTURE §32.4, §32.5): each act and its refusals (adjacency, the purse, the bag, the HP, a used one), the curse
## and its cleanse, the discovery line once, the freed prisoner kept at a saved leave (level, trait, uid, place) and
## lost without one, the waiting list's cap, the run result's lines, no encounter in a bout, and the encounters of ten
## pinned weekday dailies (their floors without the props are pinned in tests/test_weekend_run.gd).

## The encounters of every floor of ten weekday dailies (the dates of test_weekend_run.gd's WEEKDAY_PRINTS), as the
## code of milestone 13 rolls them: the md5 of [method _encounters_print]. A change here means a daily's encounters
## changed for everyone (DECISIONS EN16): find why before re-pinning. Re-pinned for the content update's properties
## (2026-10-31, milestone 16 step 2, DECISIONS CU24, CU27): the altar's prize and the merchants' wares roll from 43
## properties, so four dailies' names and prices changed; with the smith switched off every encounter printed the same
## on the code before and after (checked when re-pinning). Re-pinned for the content update's pools (2026-10-31,
## milestone 16 step 4, DECISIONS CU17, CU61): the altar and the merchants draw from the grown chest and goods pools,
## so the same four dailies' prizes and wares changed (an altar's Vampiric Fine Battle Axe of the Owl, a Rod of the
## Sure Blade); with the pool and weight files of the code before put back, every encounter printed its old pin.
## Re-pinned for milestone 17's gear (2026-11-04, step 2, DECISIONS AT16, AT24, CU27): the smith rolls 54 properties
## instead of 43, so three dailies' merchants sell differently named wares (a Devout Staff of Death); the altar's
## prize, the prisoner, the sites and the prices' rules are unchanged. With the smith's first 43 properties every
## encounter printed its old pin, and test_terrain_prints.gd holds.
## Re-pinned for milestone 17's balance (2026-11-04, step 4, DECISIONS AT26, AT24, CU27; the user's request): the
## dailies' floors are 40 x 40 with more rooms, so the four encounters stand in other rooms and cells and their
## prizes and wares roll on other positions of their streams; the dailies without one still have none. With the data
## of the code before put back every encounter printed its old pin; test_terrain_prints.gd moved with AT26 on purpose.
## Re-pinned for milestone 22's ladder (2026-11-08, step 2, DECISIONS LV7 to LV9, LV33, LV34, CU27): a weekday daily
## has six floors, so each print covers four more (the encounters of floors 0 and 1 held: the altar's Vampiric Fine
## Battle Axe of the Owl, Tobble), and floors 2 to 5 roll theirs. With develop's code and data before the step
## (40c63924, a scratch export) every encounter printed its old pin.
## Re-pinned for milestone 22's gear (2026-11-09, step 4, DECISIONS LV20, LV33, LV34, CU27): the merchant's wares and
## the altar's offer take the floor band's quality on quality:<f> (a Masterwork Elven Dagger of Faith, a Superior Orcish
## Short Sword), so their names and prices moved; the sites, the kinds of encounter, the prisoners and every other
## stream held. With develop's code and data before the step (19a2a5e7, a scratch export) every pinned test printed its
## old pin (206 passed).
## Re-pinned for milestone 22's spells (2026-11-09, step 5, DECISIONS LV23, LV33, LV34, CU17, CU27): the ten manuals join the
## chests' pool (appended), so the floor's chests pick other items on loot:<f> and the gear before the merchant and the altar
## draws other properties and qualities on props:<f> and quality:<f> (the altar's Mighty Fine Battle Axe of the Owl); the
## sites, the kinds of encounter and the prisoners held. With develop's code and data before the step (72571eaa, a scratch
## export) every pinned test printed its old pin (203 passed).

const ENCOUNTER_PRINTS := {
	20261026: "8f476ccdb44ef1901b6e030fa6dbf67f",  # floors 1 and 2: altars (a Vampiric Fine Battle Axe of the Owl)
	20261027: "5dbbb14dc5e9f6f40e6993ab50e5a8d4",  # floors 1 and 2: merchants
	20261028: "5d88de71cf710bca3b8938306d4ec3f7",  # floor 4: an altar
	20261029: "211c0fc4a2b0c3ba6e0e866ba936b82c",  # floor 0: a merchant; floor 1: a prisoner (Tobble, a Cleric)
	20261030: "4a34ff51919ed042519be37c6c8bf5b4",  # floor 5: a merchant
	20261102: "7bff367aac68f7c6aaacc11872f4a9bd",  # floor 5: a merchant
	20261113: "dc6af1ddfde88fed0dcfe80a486930ea",  # floor 2: a merchant; floor 5: an altar
	20261123: "0520caae9780610cd3f7012bef17103d",  # floor 4: an altar; floor 5: a prisoner (Murza)
	20261231: "37cd536a4f429f738825f626f4cdbd4a",
	20270104: "17adc7b5b35afdf67f6b8cb6ee0d0f02",  # floor 1: a merchant
}

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> EncounterRules:
	return DB.config.encounters


# A started random run of the kit profile (or [param profile]) moved to an open arena with the hero at (5, 4).
func _arena_run(profile: PlayerProfile = null) -> void:
	_fx = RunFixture.make(RunFixture.SEED, profile)
	_fx.open_arena(14, 9, Vector2i(5, 4))


# Places an encounter of [param kind] on [param cell] of the arena, its offer set by hand: Garrick the Ranger, the
# merchant's Long Sword, Ring Mail and Ring of Wizardry, the altar's Amulet of Vigour at 30 %.
func _place(kind: Enums.EncounterKind, cell: Vector2i = Vector2i(6, 4)) -> Entity:
	var rules := _rules()
	var encounter := Encounter.new()
	encounter.def = rules.kind_def(kind)
	encounter.floor_index = 0
	encounter.cell = cell
	match kind:
		Enums.EncounterKind.PRISONER:
			encounter.archetype = DB.config.guild.archetype("archetype.ranger")
			encounter.body = DB.body(&"body.human_m")
			encounter.member_name = "Garrick"
			encounter.focus = encounter.archetype.focus_builds[0]
		Enums.EncounterKind.MERCHANT:
			for item_id: StringName in [&"it.longsword", &"it.ringmail", &"it.ringint"]:
				var def := DB.item(item_id)
				encounter.wares.append(ItemStack.new(def, 1))
				encounter.prices.append(EncounterRoll.price_of(def, rules))
				encounter.sold.append(false)
		Enums.EncounterKind.ALTAR:
			encounter.offer = ItemStack.new(DB.item(&"it.amuletvig"), 1)
			encounter.hp_percent = rules.altar_percent(Enums.Rarity.RARE)
	var prop := _fx.spawn(encounter.def.template.id, cell)
	prop.encounter = encounter
	_fx.run.current_floor.encounter = encounter
	return prop


func _fill_bag() -> void:
	var bag := _fx.run.player.inventory
	var dagger := DB.item(&"it.dagger")
	while not bag.is_full():
		bag.add(dagger, 1)


func _leave() -> void:
	var exit_door := _fx.spawn(&"prop.exit", Vector2i(3, 4))
	_fx.teleport_player(exit_door.cell)
	assert_eq(_fx.run.request_leave(), "")
	assert_true(_fx.run.confirm_leave().ok)


# Every floor's encounter of the online daily of [param day_seed], one line each: kind, cell, room, the prisoner, the
# wares and their prices, the altar's offer and its percent ("-" for a floor without one).
static func _encounters_print(day_seed: int) -> String:
	var fx := RunFixture.make(day_seed, null, [], Enums.DungeonKind.DAILY, true, true)
	var lines := PackedStringArray([_floor_encounter(fx.run.current_floor)])
	while fx.run.can_descend():
		fx.run.descend()
		lines.append(_floor_encounter(fx.run.current_floor))
	fx.dispose()
	return "\n".join(lines)


static func _floor_encounter(dfloor: DungeonFloor) -> String:
	var encounter := dfloor.encounter
	if encounter == null:
		return "floor %d -" % dfloor.index
	var wares := PackedStringArray()
	for i in encounter.wares.size():
		wares.append("%s %d" % [encounter.wares[i].def.display_name, encounter.prices[i]])
	return "floor %d %s %s room %d %s %s [%s] %s %d" % [dfloor.index, encounter.def.id, encounter.cell, encounter.room,
			encounter.member_name, String(encounter.archetype.id) if encounter.archetype != null else "-", ", ".join(wares),
			encounter.offer.def.display_name if encounter.offer != null else "-", encounter.hp_percent]


# --- the pins ------------------------------------------------------------------------------------------------------


func test_weekday_dailies_roll_their_pinned_encounters() -> void:
	var missing := PackedStringArray()
	var hits := 0
	for day_seed: int in ENCOUNTER_PRINTS:
		var text := _encounters_print(day_seed)
		if text.contains(" encounter."):
			hits += 1
		var printed := text.md5_text()
		if str(ENCOUNTER_PRINTS[day_seed]).is_empty():
			missing.append("\t%d: \"%s\",  # %s" % [day_seed, printed, text.replace("\n", " | ")])
			continue
		assert_eq(printed, ENCOUNTER_PRINTS[day_seed], "the daily of %d rolls the same encounters (EN16)\n%s" % [
				day_seed, text])
	if not missing.is_empty():
		fail("ENCOUNTER_PRINTS is not pinned yet:\n%s" % "\n".join(missing))
	assert_true(hits > 0, "some pinned daily has an encounter")


# --- the prisoner --------------------------------------------------------------------------------------------------


func test_freeing_the_prisoner_takes_a_turn_and_removes_the_prop() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.PRISONER)
	var round_before := _fx.run.turns.round_index
	var result := _fx.submit(EncounterAction.new(prop.id))
	assert_true(result.accepted, result.reason)
	assert_eq(_fx.run.turns.round_index, round_before + 1, "1 turn (EN7)")
	assert_false(prop.is_alive(), "the prisoner leaves the floor (EN8)")
	assert_eq(_fx.run.freed.size(), 1)
	assert_true(Array(RunFixture.log_lines(_fx.last_batch())).has(
			"You break Garrick's chain. 'I will not forget this. Look for me at the Guild.'"))


func test_a_freed_prisoner_waits_as_a_grateful_applicant_after_a_saved_leave() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.PRISONER)
	assert_true(_fx.submit(EncounterAction.new(prop.id)).accepted)
	_leave()
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.grateful.size(), 1)
	var record := committed.grateful[0]
	assert_eq(record.name, "Garrick")
	assert_eq(record.archetype_id, "archetype.ranger")
	assert_eq(record.trait_id, "trait.grateful", "EN10")
	assert_eq(record.level, committed.level, "the hero's level as the commit writes it (EN19)")
	assert_eq(record.uid, "grateful-%d-0" % RunFixture.SEED)
	assert_eq(EncounterRecords.freed_in(record), "%s, floor 1" % _fx.run.config.display_name)
	assert_true(committed.companions.is_empty(), "not signed yet (EN9)")
	assert_eq(_fx.run.profile.grateful.size(), 1, "the working copy follows the commit")
	var lines := _fx.results[0].encounters
	assert_eq(lines.size(), 1)
	assert_eq(str(lines[0]["text"]), "Freed: Garrick the Ranger waits among your applicants.")
	assert_eq(lines[0]["tone"], &"success")


func test_a_freed_prisoner_is_lost_without_a_saved_leave() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.PRISONER)
	assert_true(_fx.submit(EncounterAction.new(prop.id)).accepted)
	_fx.run.abandon()
	var committed := _fx.sink.last_committed_profile()
	assert_true(committed == null or committed.grateful.is_empty(), "EN8: an abandon keeps none")
	var lines := _fx.results[0].encounters
	assert_eq(str(lines[0]["text"]), "Garrick could not follow: the run was not saved.")
	assert_eq(lines[0]["tone"], &"muted")


func test_a_fourth_grateful_applicant_pushes_out_the_one_waiting_longest() -> void:
	var guild := DB.config.guild
	var profile := RunFixture.kit_profile()
	for name_text: String in ["Hobb", "Edwin", "Rowan"]:
		profile.grateful.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null,
				_rules().prisoner_trait, "body.human_m", name_text, 3, "g-" + name_text))
	_arena_run(profile)
	var prop := _place(Enums.EncounterKind.PRISONER)
	assert_true(_fx.submit(EncounterAction.new(prop.id)).accepted)
	_leave()
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.grateful.size(), 3, "grateful_max (EN8)")
	assert_eq(committed.grateful[0].name, "Edwin")
	assert_eq(committed.grateful[2].name, "Garrick")
	var lines := _fx.results[0].encounters
	assert_eq(str(lines[lines.size() - 1]["text"]), "Hobb could wait no longer.")


# --- the merchant --------------------------------------------------------------------------------------------------


func test_buying_a_ware_takes_its_price_from_the_purse() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.MERCHANT)
	var hero := _fx.run.player
	hero.purse = 100
	var sword := DB.item(&"it.longsword")
	var before := hero.inventory.count_of(sword)
	assert_true(_fx.submit(EncounterAction.new(prop.id, 0)).accepted)
	assert_eq(hero.purse, 40, "100 - 60 (EN11)")
	assert_eq(hero.inventory.count_of(sword), before + 1, "into the bag")
	assert_true(prop.encounter.sold[0])
	assert_true(prop.is_alive(), "the merchant stays")
	assert_true(Array(RunFixture.log_lines(_fx.last_batch())).has("You buy: Long Sword (60 gold)."))
	assert_eq(Encounters.reason(_fx.run, prop, 0), Encounters.SOLD_REASON)
	assert_eq(Encounters.reason(_fx.run, prop, 2), "Not enough gold: you need 104 more.")
	assert_eq(Encounters.reason(_fx.run, prop, 7), Encounters.NO_WARE_REASON)


func test_the_merchant_refuses_a_full_bag_and_passes_no_turn() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.MERCHANT)
	_fx.run.player.purse = 500
	_fill_bag()
	var round_before := _fx.run.turns.round_index
	var result := _fx.submit(EncounterAction.new(prop.id, 1))
	assert_false(result.accepted)
	assert_eq(result.reason, Encounters.NO_ROOM_REASON)
	assert_eq(_fx.run.turns.round_index, round_before, "a refusal passes no turn (EN7)")
	assert_eq(_fx.run.player.purse, 500)


func test_a_merchant_with_every_ware_sold_is_used() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.MERCHANT)
	_fx.run.player.purse = 1000
	for i: int in 3:
		assert_true(_fx.submit(EncounterAction.new(prop.id, i)).accepted)
	assert_true(prop.encounter.is_used())
	assert_eq(Encounters.reason(_fx.run, prop, 0), "The merchant has nothing left to sell.")
	assert_null(Encounters.near(_fx.run), "[e] skips a used prop")
	assert_eq(_fx.results.size(), 0)
	_fx.run.abandon()
	assert_eq(_fx.results[0].encounters.size(), 3, "one line a purchase (EN20)")


# --- the fountain --------------------------------------------------------------------------------------------------


func test_the_fountain_heals_in_full_then_curses() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.FOUNTAIN)
	var hero := _fx.run.player
	var attack_before := hero.stats.value(DB.config.stat_attack)
	hero.stats.hp.set_current(3)
	hero.stats.mana.set_current(0)
	assert_true(_fx.submit(EncounterAction.new(prop.id)).accepted)
	assert_eq(hero.stats.hp.current, hero.stats.hp.maximum(), "HP in full (EN12)")
	assert_eq(hero.stats.mana.current, hero.stats.mana.maximum(), "mana in full")
	assert_eq(hero.conditions.stacks_of(_rules().curse), 1)
	assert_eq(hero.stats.value(DB.config.stat_attack), attack_before - 2.0, "-2 Attack a stack")
	assert_true(prop.encounter.used)
	assert_true(prop.is_alive(), "the dry fountain stays")
	assert_eq(RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.OPEN).size(), 1, "its used look")
	assert_eq(Encounters.reason(_fx.run, prop), "The fountain is dry.")
	_fx.wait_rounds(20)
	assert_eq(hero.conditions.stacks_of(_rules().curse), 1, "the curse never fades")
	hero.conditions.cleanse()
	assert_eq(hero.conditions.stacks_of(_rules().curse), 0, "a cleanse lifts it")


# --- the altar -----------------------------------------------------------------------------------------------------


func test_the_altar_takes_its_price_from_current_hp() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.ALTAR)
	var hero := _fx.run.player
	var price := Encounters.altar_price(_fx.run, prop.encounter)
	var max_hp := roundi(hero.stats.hp.maximum())
	@warning_ignore("integer_division")
	assert_eq(price, (max_hp * 30 + 99) / 100, "ceil of 30 % of max HP (EN13)")
	hero.stats.hp.set_current(price)
	assert_eq(Encounters.reason(_fx.run, prop), Encounters.TOO_WEAK_REASON % price, "never lethal")
	hero.stats.hp.refill()
	var amulet := DB.item(&"it.amuletvig")
	var before := hero.inventory.count_of(amulet)
	assert_true(_fx.submit(EncounterAction.new(prop.id)).accepted)
	assert_eq(roundi(hero.stats.hp.current), max_hp - price)
	assert_eq(hero.inventory.count_of(amulet), before + 1)
	assert_true(prop.encounter.used)
	assert_true(Array(RunFixture.log_lines(_fx.last_batch())).has(
			"You bleed on the altar: -%d HP. The flame parts: Amulet of Vigour." % price))
	assert_eq(Encounters.reason(_fx.run, prop), "The altar has gone cold.")


# --- reach, [e], the view, the discovery line ----------------------------------------------------------------------


func test_only_an_adjacent_hero_can_act() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.FOUNTAIN, Vector2i(8, 4))
	assert_eq(Encounters.reason(_fx.run, prop), Encounters.NOT_ADJACENT_REASON)
	assert_false(_fx.submit(EncounterAction.new(prop.id)).accepted)
	assert_null(Encounters.near(_fx.run))
	_fx.teleport_player(Vector2i(7, 4))
	assert_eq(Encounters.near(_fx.run), prop, "[e]'s prop (EN21)")
	assert_eq(_fx.run.queries.encounter_near(), prop)
	assert_eq(_fx.run.queries.encounter_at(prop.cell), prop)
	assert_null(_fx.run.queries.encounter_at(Vector2i(2, 2)))


func test_the_view_names_the_offer_and_its_prices() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.MERCHANT)
	_fx.run.player.purse = 70
	var view := _fx.run.queries.encounter_view(prop.id)
	assert_eq(view["title"], "A wandering merchant")
	assert_eq(int(view["purse"]), 70)
	var rows: Array = view["rows"]
	assert_eq(rows.size(), 3)
	assert_eq(int(rows[0]["price"]), 60)
	assert_eq(str(rows[0]["reason"]), "")
	assert_eq(str(rows[2]["reason"]), "Not enough gold: you need 74 more.")
	var altar := _place(Enums.EncounterKind.ALTAR, Vector2i(4, 4))
	var altar_view := _fx.run.queries.encounter_view(altar.id)
	assert_eq(int(altar_view["hp_price"]), Encounters.altar_price(_fx.run, altar.encounter))
	assert_true(_fx.run.queries.encounter_view(_fx.run.player.id).is_empty())


func test_the_discovery_line_is_logged_once() -> void:
	_arena_run()
	_place(Enums.EncounterKind.ALTAR, Vector2i(9, 4))
	_fx.run.update_fov()
	var lines := RunFixture.log_lines(_fx.run.recorder.take_batch())
	assert_true(Array(lines).has("An altar burns with a cold flame."), "EN18")
	_fx.run.update_fov()
	assert_false(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has("An altar burns with a cold flame."),
			"once")


func test_an_act_makes_a_chest_s_noise() -> void:
	_arena_run()
	var prop := _place(Enums.EncounterKind.FOUNTAIN)
	var action := EncounterAction.new(prop.id)
	_fx.run.stealth.begin_round()
	_fx.run.stealth.note_action(_fx.run, _fx.run.player, action)
	assert_eq(_fx.run.stealth.action_noise(_fx.run.player), DB.config.stealth.noise_open, "ST3: noise_open (EN7)")


func test_bouts_have_no_encounter_rules() -> void:
	_arena_run()
	assert_not_null(EncounterRoll.rules_of(_fx.run))
	_fx.run.selection.kind = Enums.DungeonKind.BOUT
	_fx.run.selection.bout = BoutCard.new()
	assert_null(EncounterRoll.rules_of(_fx.run), "never a bout (EN4)")
	_fx.run.selection.kind = Enums.DungeonKind.RANDOM
	_fx.run.selection.bout = null
