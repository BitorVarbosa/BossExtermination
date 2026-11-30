extends TestCase
## Weekend dailies in a real run (roadmap milestone 11, slice 1; DECISIONS WE1 to WE7, WE10 to WE13, WE15; ARCHITECTURE
## §30.4, §30.7): weekday dailies build exactly the floors they built before this milestone (pinned), with or without
## the rules; a Saturday and a Sunday have their floor counts, stairs, hoard items, enemies and chests; random runs and
## Abyss descents are never sized; the leave reward grows with the floor reached; the contracts pay their sized terms
## from the weekend's last floor; the opening lines. Amended (milestone 22 step 2, DECISIONS LV8, LV13): 9 floors on both
## days, a weekend's first floors the weekday's (the extras retired), the leave XP and the contracts by the band.

## Every floor of a weekday daily, as it was built before milestone 11 (computed on develop at e5b97c0, the code
## without any weekend part): the md5 of [method _run_print] for each date, online. A change here means a weekday
## daily's dungeon changed for everyone (DECISIONS WE1): find why before re-pinning anything. The prints leave out the
## encounters' props (DECISIONS EN16, milestone 13): they are rolled last from their own stream, so every pin here
## stands; tests/test_encounters_run.gd pins the encounters. Likewise a champion room's door (DECISIONS CH15, milestone
## 14): the room stays rock until opened, the door is registered last, and tests/test_champions_run.gd pins the rooms.
## Re-pinned for the content update's properties (2026-10-31, milestone 16 step 2, DECISIONS CU24, CU27): the chests'
## gear rolls from 43 properties on its own props:<f> stream, so the loot's names changed; with the smith switched off
## every floor printed the same on the code before and after (checked when re-pinning), and test_terrain_prints.gd
## holds.
## Re-pinned for the content update's pools (2026-10-31, milestone 16 step 4, DECISIONS CU17, CU27, CU61): the chests
## and the hoard roll from every base of the tables (the hoard with its own Legendary weight), so the loot changed;
## with the pool and weight files of the code before put back, every floor printed its old pin, and
## test_terrain_prints.gd holds.
## Re-pinned for the content update's tables (2026-11-01, milestone 16 step 6, DECISIONS CU5 to CU7, CU10, CU27, CU67):
## the biomes' tables hold every kind of their families with the tier shares' weights and the dungeon's cap bites, so
## the spawns changed; test_terrain_prints.gd holds.
## Re-pinned for the content update's biomes and dressing (2026-11-02, milestone 16 step 7, DECISIONS CU27, CU30, CU31,
## CU68, CU69): the run config lists 17 default biomes and 9 room biomes, so the biome draws pick others and their
## tables spawn (the print's biome ids and spawns changed); the decoration props come last on dressing:<f> and are left
## out and numbered as the props are (CU31). With the two run configs and the port's three biomes of the code before
## put back, every daily printed its old pin; test_terrain_prints.gd holds.
## Re-pinned for the content update's balance pass (2026-11-03, milestone 16 step 8, DECISIONS CU27, CU73): the Demonic
## Plant, now 41 XP, no longer fits floor 1's cap of 40, so the first floors of three dailies in fungi biomes pick over
## other entries (20261026 the Swamp, 20261029 the Slime Pits, 20270104 the Verdant Grove); the other seven did not
## move. With the twelve tuned data files of the code before put back, every daily printed its old pin, and
## test_terrain_prints.gd holds.
## Re-pinned for milestone 17's gear (2026-11-04, step 2, DECISIONS AT16, AT24, CU27): the smith rolls 54 properties
## instead of 43, so the chests' and the hoards' gear has other names in all ten dailies; the spawns, the loot's bases
## and the floors are unchanged. With the smith's first 43 properties every daily printed its old pin, and
## test_terrain_prints.gd holds.
## Re-pinned for milestone 17's balance (2026-11-04, step 4, DECISIONS AT26, AT24, CU27; the user's request): every
## daily builds 40 x 40 floors with twice the enemies and chests, so every daily's print moved (WE1's "weekday dailies do
## not change" holds between a weekday and its weekend rules, not across this step). With the run config and the data
## of the code before put back, every daily printed its old pin; test_terrain_prints.gd moved with AT26 on purpose.
## Re-pinned for milestone 22's ladder (2026-11-08, step 2, DECISIONS LV7 to LV9, LV33, LV34, CU27): a weekday daily
## has six floors, each with its band (its kinds and their levels, drawn on spawn:<f>), its own biome (drawn on
## generation:<f> after the layout) and its shrines' guardians at the band's top + 2, so every daily's print moved.
## With develop's code and data before the step (40c63924, a scratch export) every daily printed its old pin, and
## test_terrain_prints.gd's golden floors held (its weekday terrain moved with the six floors).
## Re-pinned for milestone 22's gear (2026-11-09, step 4, DECISIONS LV16, LV20, LV33, LV34, CU27): every gear item a
## chest holds takes its floor band's quality on quality:<f> (Fine from floor 3, Superior on 4 and 5, Masterwork on 6),
## which its print names, so every daily's print moved; the floors, the spawns, the loot's bases and their properties
## held (test_gear_quality.gd compares them with the gear rules switched off). With develop's code and data before the
## step (19a2a5e7, a scratch export) every pinned test printed its old pin (206 passed).
## Re-pinned for milestone 22's spells (2026-11-09, step 5, DECISIONS LV23, LV33, LV34, CU17, CU27): the ten manuals join the
## chests' and the hoards' pools (appended), so their picks on loot:<f> land on other items (and the later gear on other
## properties and qualities); the floors and the spawns held. With develop's code and data before the step (72571eaa, a
## scratch export) every pinned test printed its old pin (203 passed).

## Re-pinned for milestone 22's balance (2026-11-09, step 7, DECISIONS LV7, LV34, CU27): the rank shares of the bands
## from 30 up (strong 22 % at 30 and 15 % at 41, elites 6 % at 30 and 10 % at 41: fewer of both) move the picks of
## floors 4 to 6, and every later draw of those floors. With develop's code and data before the step (ad5f9dd6, a
## scratch export) every pinned test printed its old pin (203 passed).

const WEEKDAY_PRINTS := {
	20261026: "6d665bd31e08563d64428984d36fe39d",
	20261027: "0c7d0fd5bc1c1a08823035b457ca8f4b",
	20261028: "2a141f15b866cd3a3be5f180d28b66a4",
	20261029: "71ab92c26be87984e7e11b8d1ab26029",
	20261030: "b13a89e1c6fe949efc0e7e9cbe9e47f1",
	20261102: "063df3407bd91e14ab2d6c64353a0d67",
	20261113: "f8d4ec26bedf75fa705e72b187a1d7e1",
	20261123: "99a83be10555899532e4b0ed58ab0164",
	20261231: "b53415b6745a58c6e6e5a9312a126189",
	20270104: "b76a6d3c6db2d90a08e74343c358acf9",
}

const SATURDAY := 20261128
const SUNDAY := 20261129

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


# The floor being played, one line per fact: its index, terrain and biomes (md5), the spawn, exit, stairs and hoard
# cells, then every live entity but the player and an encounter's prop by id: its template, cell and loot (names, so
# properties show). DECISIONS EN16: a prop is registered last on its floor (CU31: the decoration props after it, FR6:
# the traps after them), so it takes an id the run would otherwise give to the next entity; [param props] collects the
# props' ids over the run's floors and each id prints as the run would have numbered it without them (the floor's own
# ids never change; the later floors' shift by one per prop).
static func _floor_print(run: RunSession, props: Array[int] = []) -> String:
	var dfloor := run.current_floor
	var biome_names := PackedStringArray()
	for biome: BiomeDef in dfloor.biomes:
		biome_names.append(String(biome.id) if biome != null else "-")
	var lines := PackedStringArray()
	lines.append("floor %d terrain %s biomes %s %s" % [dfloor.index, dfloor.terrain.hex_encode().md5_text(),
			",".join(biome_names), var_to_str(dfloor.biome_index).md5_text()])
	lines.append("spawn %s exit %s stairs %s hoard %s" % [dfloor.spawn, dfloor.exit,
			dfloor.stairs if dfloor.has_stairs else Vector2i(-1, -1), dfloor.hoard_cell if dfloor.has_hoard
			else Vector2i(-1, -1)])
	for e: Entity in run.registry.live():
		if _left_out(e) and not props.has(e.id):
			props.append(e.id)
	for e: Entity in run.registry.live():
		if e == run.player or _left_out(e):
			continue
		var loot := PackedStringArray()
		for stack: ItemStack in e.loot:
			loot.append("%s×%d" % [stack.def.display_name if stack.def != null else "-", stack.count])
		var earlier := 0
		for prop_id: int in props:
			if prop_id < e.id:
				earlier += 1
		lines.append("%d %s %s [%s]" % [e.id - earlier, String(e.template.id) if e.template != null else "-",
				e.cell, ", ".join(loot)])
	return "\n".join(lines)


# The props the print leaves out (EN16, CH15, CU31, FR6): an encounter's, a champion room's door, the decorations and
# the traps.
static func _left_out(e: Entity) -> bool:
	return e.encounter != null or e.champion != null or Dressing.is_decoration(e) or Traps.is_trap(e)


# Every floor of a fresh online daily of [param day_seed] on [param game] (null: DB.config), going down by the stairs.
static func _run_print(day_seed: int, game: GameConfig = null) -> String:
	var fx := RunFixture.make(day_seed, null, [], Enums.DungeonKind.DAILY, true, true, game)
	var props: Array[int] = []
	var floor_prints := PackedStringArray([_floor_print(fx.run, props)])
	while fx.run.can_descend():
		fx.run.descend()
		floor_prints.append(_floor_print(fx.run, props))
	fx.dispose()
	return "\n".join(floor_prints)


# A config copy without the weekend rules (WE12).
func _plain() -> GameConfig:
	var plain := DB.config.duplicate() as GameConfig
	plain.weekend = null
	return plain


# The live entities of the current floor whose template is [param template].
func _with_template(template: EntityTemplate) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in _fx.run.registry.live():
		if e.template == template:
			out.append(e)
	return out


func _daily(day_seed: int, game: GameConfig = null, online: bool = true) -> RunFixture:
	_fx = RunFixture.make(day_seed, null, [], Enums.DungeonKind.DAILY, online, true, game)
	return _fx


# --- tests ---------------------------------------------------------------------------------------------------------


func test_weekday_dailies_build_the_floors_they_built_before() -> void:
	var missing := PackedStringArray()
	for day_seed: int in WEEKDAY_PRINTS:
		var printed := _run_print(day_seed).md5_text()
		if str(WEEKDAY_PRINTS[day_seed]).is_empty():
			missing.append("%d: \"%s\"," % [day_seed, printed])
			continue
		assert_eq(printed, WEEKDAY_PRINTS[day_seed], "the weekday daily of %d is unchanged (WE1)" % day_seed)
		assert_eq(_run_print(day_seed, _plain()).md5_text(), printed, "with or without the rules")
	if not missing.is_empty():
		fail("WEEKDAY_PRINTS is not pinned yet:\n%s" % "\n".join(missing))


func test_weekday_dailies_are_never_sized() -> void:
	for day_seed: int in WEEKDAY_PRINTS:
		_daily(day_seed)
		assert_null(_fx.run.weekend, "%d is a weekday" % day_seed)
		assert_eq(_fx.run.floor_count(), 6, "the ladder's six floors (milestone 22 step 2, DECISIONS LV7)")
		_fx.dispose()
		_fx = null


func test_without_the_rules_a_weekend_daily_is_a_weekdays() -> void:
	_daily(SUNDAY, _plain())
	assert_null(_fx.run.weekend)
	assert_false(_fx.run.is_weekend())
	assert_eq(_fx.run.floor_count(), 6, "the dungeon type's count (WE12)")
	assert_false(RunFixture.log_lines(_fx.opening).has(RunSession.WEEKEND_LINE % [9, 6]))


# Milestone 22 step 2 (DECISIONS LV8, WE3 to WE5 as amended): 9 floors on both days, the extra rolls retired. Step 3
# (LV13, LV15): the last floor's hoard is its boss's (two rolls), no hoard chest.
func test_a_saturday_and_a_sunday_have_nine_floors() -> void:
	for day_seed: int in [SATURDAY, SUNDAY]:
		_daily(day_seed)
		var run := _fx.run
		assert_true(run.is_weekend())
		assert_eq(run.floor_count(), 9)
		var hoard := run.config.hoard_template
		for f: int in 9:
			var last := f == 8
			assert_eq(run.floor_index, f)
			assert_eq(run.current_floor.has_stairs, not last, "stairs on every floor but the last (WE3)")
			# Milestone 22 step 3 (DECISIONS LV13, LV15): floor 9's hoard is its boss's, no hoard chest.
			assert_false(run.current_floor.has_hoard, "no hoard chest on a weekend's floors")
			assert_not_null(_fx.interactable(Enums.InteractKind.EXIT), "the exit door on every floor")
			if last:
				assert_eq(_with_template(hoard).size(), 0, "no hoard chest on floor 9")
				assert_not_null(run.current_floor.boss, "the boss holds floor 9's hoard")
				assert_eq(run.current_floor.boss.hoard.size(), DB.config.bosses.hoard_rolls, "its two rolls")
				assert_false(run.can_descend())
			else:
				assert_true(run.can_descend())
				run.descend()
		_fx.dispose()
		_fx = null


# Milestone 22 step 2 (DECISIONS LV8, WE4 and WE5 as amended): the extras retired, so a weekend's floors 1 to 5 are the
# weekday's of the same seed (the same streams, bands and counts; floor 6 differs by its stairs).
func test_a_weekend_s_first_floors_are_the_weekday_s() -> void:
	var plain := _plain()
	for day_seed: int in [SATURDAY, SUNDAY, 20261205]:
		_daily(day_seed, plain)
		var weekday := PackedStringArray()
		for f: int in 5:
			weekday.append(_floor_print(_fx.run))
			_fx.run.descend()
		_fx.dispose()
		_daily(day_seed)
		for f: int in 5:
			assert_eq(_floor_print(_fx.run), weekday[f], "%d floor %d" % [day_seed, f + 1])
			_fx.run.descend()
		_fx.dispose()
		_fx = null


func test_random_runs_and_abyss_descents_are_never_sized() -> void:
	_fx = RunFixture.make(SUNDAY, null, [], Enums.DungeonKind.RANDOM, false, false)
	assert_null(_fx.run.weekend, "a random run, even on a date's seed")
	assert_eq(_fx.run.floor_count(), 2)
	_fx.dispose()
	_fx = RunFixture.make(SUNDAY, null, [], Enums.DungeonKind.ABYSS, false, false)
	assert_null(_fx.run.weekend, "an Abyss descent")


func test_the_opening_lines_name_the_size() -> void:
	_daily(SUNDAY)
	var lines := RunFixture.log_lines(_fx.opening)
	assert_true(lines.has("You enter Basic Ruins, floor 1 of 9."), str(lines))
	assert_true(lines.has("A weekend daily: 9 floors instead of 6."), str(lines))
	_fx.dispose()
	_daily(20261127)
	lines = RunFixture.log_lines(_fx.opening)
	assert_true(lines.has("You enter Basic Ruins, floor 1 of 6."), str(lines))
	for line: String in lines:
		assert_false(line.begins_with("A weekend daily"), "a weekday has no weekend line")


# Milestone 22 step 2 (DECISIONS LV13, WE6 as amended): the leave XP follows the band of the deepest floor reached
# (50 × 1.045 a level from floor 1's top: floor 2 65, floor 3 101, floor 9 332), ×10 online, ×1.1 for the Human.
func test_the_leave_reward_grows_with_the_floor_reached() -> void:
	# Milestone 22 step 7 (DECISIONS LV5's "As tuned"): the leave's XP grows 6 % a level of the band's top (4.5 % at the
	# first pass: floor 9's 332, floor 2's 65, floor 3's 101).
	_daily(SUNDAY)
	var run := _fx.run
	var info := run.leave_info()
	assert_eq(info.xp_reward, 550, "floor 1: 50 ×10, ×1.1 for the Human (AT17)")
	assert_eq([info.weekend_floor, info.weekend_xp], [9, 6743], "what floor 9 would earn: 613 ×10 ×1.1")
	run.descend()
	assert_eq(run.leave_info().xp_reward, 781, "floor 2: 71 ×10 ×1.1")
	run.descend()
	info = run.leave_info()
	assert_eq(info.xp_reward, 1397, "floor 3: 127 ×10 ×1.1")
	assert_eq(info.weekend_xp, 6743)
	var level_before := run.profile.level
	var xp_before := run.profile.xp
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	assert_eq(run.request_leave(), "")
	var outcome := run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.result.leave_xp, 1397, "granted after the commit")
	assert_true(outcome.result.weekend)
	assert_true(run.profile.level > level_before or run.profile.xp > xp_before)
	_fx.dispose()
	_daily(SUNDAY)
	for _i in 8:
		_fx.run.descend()
	info = _fx.run.leave_info()
	assert_eq(info.xp_reward, 6743, "floor 9")
	assert_eq([info.weekend_floor, info.weekend_xp], [0, 0], "nothing more to earn on the last floor")
	_fx.dispose()
	_daily(SATURDAY, null, false)
	assert_eq(_fx.run.leave_info().weekend_xp, 674, "offline: ×1, ×1.1 for the Human (674.3)")
	_fx.dispose()
	_daily(20261127)
	info = _fx.run.leave_info()
	assert_eq([info.xp_reward, info.weekend_floor, info.weekend_xp], [550, 0, 0], "a weekday's leave")


# Milestone 22 step 2 (DECISIONS LV13, WE7 and GU14 as amended): the contracts pay at any saved leave, their counts and
# pay sized by the weekend's factor after the pay's growth by the deepest band reached.
func test_contracts_pay_their_sized_terms_at_any_floor() -> void:
	var guild := DB.config.guild
	var rules := DB.config.levels
	var stored := RunFixture.kit_profile()
	stored.gold = 10
	_fx = RunFixture.make(SUNDAY, stored, [], Enums.DungeonKind.DAILY, true)
	var size := _fx.run.weekend
	for _i in 3:
		_fx.run.descend()
	_fx.run.tracker.kills = 40
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.result.floor_count, 9)
	assert_eq(outcome.result.floors_reached, 4)
	var factor := Levels.band_reward(1.0, 30, rules.gold_growth, rules)
	assert_near(_fx.run.contract_factor(), factor, 0.0001, "floor 4's band tops at 30")
	var expected := ContractBoard.payout(guild, SUNDAY, outcome.result, size, factor)
	assert_eq(outcome.result.contracts, expected, "the sized names, pay and counts (WE7)")
	for i: int in expected.size():
		var def := ContractBoard.roll(guild, SUNDAY)[i]
		assert_eq(expected[i]["reward"], ceili(roundi(def.reward * factor) * 1.5))
	assert_eq(_fx.sink.last_committed_profile().gold, 10 + outcome.result.purse + ContractBoard.gold_of(expected))
	_fx.dispose()
	# Leaving from floor 2 measures them too, at floor 2's band.
	_fx = RunFixture.make(SUNDAY, RunFixture.kit_profile(), [], Enums.DungeonKind.DAILY, true)
	_fx.run.descend()
	_fx.run.tracker.kills = 40
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	_fx.run.request_leave()
	outcome = _fx.run.confirm_leave()
	assert_true(outcome.ok)
	var floor_two := Levels.band_reward(1.0, 11, rules.gold_growth, rules)
	assert_eq(outcome.result.contracts, ContractBoard.payout(guild, SUNDAY, outcome.result, size, floor_two))
	assert_eq(outcome.result.contract_gold, ContractBoard.gold_of(outcome.result.contracts))
