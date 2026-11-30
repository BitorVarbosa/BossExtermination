extends TestCase
## Champion rooms in a real run (roadmap milestone 14, slice 1; DECISIONS CH8 to CH14, CH17, CH19 to CH21; ARCHITECTURE
## §33.4, §33.5): opening (from the outside cell only, one turn, the carve, the champion on the centre noticing the
## hero, the lines), the champion's strength and each power in a fight, its XP and its hoard, the taming refusal, the
## door's noise, the first-sight line once, the run result's lines, no room in a bout, and the champion rooms of ten
## pinned weekday dailies (their floors without the doors are pinned in tests/test_weekend_run.gd).

## The champion rooms of every floor of ten weekday dailies (the dates of test_weekend_run.gd's WEEKDAY_PRINTS), as
## the code of milestone 14 rolls them: the md5 of [method _rooms_print]. A change here means a daily's champion rooms
## changed for everyone (DECISIONS CH15): find why before re-pinning. Re-pinned for the content update's properties
## (2026-10-31, milestone 16 step 2, DECISIONS CU24, CU27): four champions' hoard gear rolls from 43 properties, so its
## name and value changed; with the smith switched off every room printed the same on the code before and after
## (checked when re-pinning). Re-pinned for the content update's pools (2026-10-31, milestone 16 step 4, DECISIONS CU15,
## CU60, CU61): a champion's hoard draws 70/25/5 from the floor's grown gear and the hoard's legendaries, so all five
## hoards changed (the Brown Ooze Champion's is the Leech, a Legendary); with the pool and weight files of the code
## before put back, every room printed its old pin.
## Re-pinned for the content update's tables (2026-11-01, milestone 16 step 6, DECISIONS CU7, CU10, CU27, CU67): the
## floors' tables hold the new kinds with the tier shares' weights, so the champions are other kinds (an ant, a bee, a
## wasp, a toad, a mushroom, an ooze, a cockroach) and, where their family has named forms, wear one; the print adds
## the form ("as Gastronok the Ponderous"). The rooms' sites and the terrain hold (test_terrain_prints.gd).
## Re-pinned for the content update's biomes (2026-11-02, milestone 16 step 7, DECISIONS CU27, CU68, CU69): the run
## config lists 17 default biomes, so the floors' default tables, which the champions are drawn from, are others (a
## Grey Ooze as The Royal Jelly, a Baby Alligator as Nellie, a Ball Lightning as Roxanne, a Cave Bat as Gastronok the
## Ponderous) and their hoards with them. With the two run configs and the port's three biomes of the code before put
## back, every room printed its old pin; the terrain holds (test_terrain_prints.gd).
## Re-pinned for milestone 17's gear (2026-11-04, step 2, DECISIONS AT16, AT24, CU27): the smith rolls 54 properties
## instead of 43, so the five hoards that roll properties have other names (a Devout Fine Short Sword of the Fox for
## Roxanne); the rooms, the champions and their powers are unchanged. With the smith's first 43 properties every room
## printed its old pin, and test_terrain_prints.gd holds.
## Re-pinned for milestone 17's balance (2026-11-04, step 4, DECISIONS AT26, AT24, CU27; the user's request): the
## dailies' floors are 40 x 40, so the five rooms stand elsewhere (5 x 5 now) with the same champions and forms,
## their powers and hoards rolled on other positions; the dailies without a room still have none. With the data of
## the code before put back every room printed its old pin; test_terrain_prints.gd moved with AT26 on purpose.
## Re-pinned for milestone 22's ladder (2026-11-08, step 2, DECISIONS LV14, LV7 to LV9, LV33, LV34, CU27): a weekday
## daily has six floors, each with its own biome, and a champion stands at its floor band's top + 12 (17, 23, 33, 42,
## 45, 53), drawn among the movers whose range holds that level (a Deep Elf Knight on floor 1, a Greater Naga on 4,
## an Iron Dragon on 6), with one power on floors 1 and 2, two from 3 and three from 6, and a hoard of gold by its
## level (40 to 197); so every daily's print moved (a daily without a room prints its six empty floors). With develop's
## code and data before the step (40c63924, a scratch export) every room printed its old pin.
## Re-pinned for milestone 22's gear (2026-11-09, step 4, DECISIONS LV20, LV33, LV34, CU27): a champion's hoard drops
## at its level's quality, drawn on quality:<f> (no other stream moved), so its print names the quality (an Exalted
## Deadly Quick Blade of Vigour, a Mythic Mighty Lucern Hammer of the Cat) and every daily with a room moved; the rooms,
## the champions, their powers and gold held. With develop's code and data before the step (19a2a5e7, a scratch
## export) every pinned test printed its old pin (206 passed).
## Re-pinned for milestone 22's spells (2026-11-09, step 5, DECISIONS LV23, LV33, LV34, CU17, CU27): the ten manuals join the
## chests' and the hoards' pools (appended), so a hoard's pick on loot:<f> and the floor's earlier gear (whose properties
## and qualities come first on props:<f> and quality:<f>) moved; the rooms, the champions, their powers and gold held. With
## develop's code and data before the step (72571eaa, a scratch export) every pinned test printed its old pin (203
## passed).

## Re-pinned for milestone 22's balance (2026-11-09, step 7, DECISIONS LV5, LV7, LV34, CU27): a kill's gold starts at
## 7.5, so every champion's hoard holds three times its gold (floor 3's 365, 122 before), and the rank shares of the
## bands from 30 up (fewer strong kinds and elites) move the deeper floors' picks; the rooms, champions and powers held.
## With develop's code and data before the step (ad5f9dd6, a scratch export) every pinned test printed its old pin (203
## passed).
## Re-pinned for roadmap milestone 24 (2026-11-11, DECISIONS TB1, CU27): the fungi's form "The Royal Jelly" is named
## Glorbulus now (the Royal Jelly is an Abyss boss of its own), so 20261027's floor 2 prints the new name; with the old
## name put back its print hashes to the old pin (f95098ce...), and every other pinned day held.

const CHAMPION_PRINTS := {
	20261026: "b790bb130ed17a79269c87c6c46026e5",  # floor 3: a Greater Naga as The Lamia (Mighty, Vampiric)
	20261027: "b79590f4a8a20c288bc4dee539518c8d",  # floors 2, 4 and 5: Glorbulus, Vashnia, Francis
	20261028: "37cd536a4f429f738825f626f4cdbd4a",
	20261029: "49978d7d95b992d2b3ae19d6ae2726ec",  # floor 0: a Deep Elf Knight as Fannar; floor 1: Dissolution
	20261030: "06f809c74a52bf082a7710faafecfd22",  # floors 1 and 2: Jessica, Dissolution
	20261102: "335f4b25ccb0c4e0750aa427448db491",  # floors 3 to 5: Vashnia, Mennas, a Kraken (three powers)
	20261113: "c43e6a7a26ebfce69e2afcb8dff5208e",  # floors 0, 2 and 3: Roxanne, Tiamat the Green, Polyphemus
	20261123: "c5d3d8fe27abb96dd646296180b8b131",  # floors 1 and 4: Fannar, Vashnia
	20261231: "c6ac79c1376cdfd118b7ab5e37dc59f4",  # floors 2 and 5: Erolcha, an Iron Dragon as Tiamat the Red
	20270104: "372c3f3ebe286a6a6a71f3ec85400b31",  # floors 0 to 2: Fannar, Jormungandr, Ilsuiw
}

## The arena: rock above the corridor, where a 3×3 room is sealed (interior (5, 1) to (7, 3)), its door at (6, 4)
## over the hero's cell (6, 5).
const ROWS: Array[String] = [
	"##############",
	"##############",
	"##############",
	"##############",
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const HERO := Vector2i(6, 5)
const DOOR := Vector2i(6, 4)

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> ChampionRules:
	return DB.config.champions


# A started random run of the kit profile moved to the arena, with a room of [param template_id] and
# [param power_ids] sealed above the hero; returns its door.
func _door_run(template_id: StringName = &"enemy.goblin", power_ids: Array[StringName] = [],
		floor_index: int = 0) -> Entity:
	_fx = RunFixture.make(RunFixture.SEED)
	_fx.arena(ROWS, HERO)
	var room := ChampionRoom.new()
	room.floor_index = floor_index
	room.interior = Rect2i(5, 1, 3, 3)
	room.door = DOOR
	room.outside = HERO
	room.template = DB.get_def(template_id) as EntityTemplate
	for power_id: StringName in power_ids:
		room.powers.append(DB.get_def(power_id) as ChampionPowerDef)
	room.hoard = ItemStack.new(DB.item(&"it.amuletvig"), 1)
	room.gold = _rules().gold_for(floor_index)
	var door := ChampionRoll.place(_fx.run, _fx.run.current_floor, room)
	_fx.run.recorder.take_batch()
	return door


# Opens [param door] by the action and returns the champion.
func _open(door: Entity) -> Entity:
	var result := _fx.submit(ChampionDoorAction.new(door.id))
	assert_true(result.accepted, result.reason)
	return _fx.run.registry.get_entity(door.champion.champion_id)


# A basic hit of [param amount] from [param attacker] on [param victim], resolved now.
func _basic_hit(attacker: Entity, victim: Entity, amount: float) -> void:
	var req := DamageRequest.make(attacker.id, victim.id, amount, null)
	req.is_basic = true
	_fx.run.damage.apply(req)


# Every floor's champion room of the online daily of [param day_seed], one line each: the interior, the door, the
# champion, its powers, the hoard and its gold ("-" for a floor without one).
static func _rooms_print(day_seed: int) -> String:
	var fx := RunFixture.make(day_seed, null, [], Enums.DungeonKind.DAILY, true, true)
	var lines := PackedStringArray([_floor_room(fx.run.current_floor)])
	while fx.run.can_descend():
		fx.run.descend()
		lines.append(_floor_room(fx.run.current_floor))
	fx.dispose()
	return "\n".join(lines)


static func _floor_room(dfloor: DungeonFloor) -> String:
	var room := dfloor.champion
	if room == null:
		return "floor %d -" % dfloor.index
	# DECISIONS CU10: and the named form it wears, if any (since milestone 16 step 6).
	var form := " as %s" % room.named.display_name if room.named != null else ""
	return "floor %d room %s door %s %s%s [%s] %s %d" % [dfloor.index, room.interior, room.door, room.template.id, form,
			", ".join(room.power_names()), room.hoard.def.display_name if room.hoard != null else "-", room.gold]


# --- the pins ------------------------------------------------------------------------------------------------------


func test_weekday_dailies_roll_their_pinned_champion_rooms() -> void:
	var missing := PackedStringArray()
	var hits := 0
	for day_seed: int in CHAMPION_PRINTS:
		var text := _rooms_print(day_seed)
		if text.contains(" room "):
			hits += 1
		var printed := text.md5_text()
		if str(CHAMPION_PRINTS[day_seed]).is_empty():
			missing.append("\t%d: \"%s\",  # %s" % [day_seed, printed, text.replace("\n", " | ")])
			continue
		assert_eq(printed, CHAMPION_PRINTS[day_seed], "the daily of %d rolls the same rooms (CH15)\n%s" % [day_seed,
				text])
	if not missing.is_empty():
		fail("CHAMPION_PRINTS is not pinned yet:\n%s" % "\n".join(missing))
	assert_true(hits > 0, "some pinned daily has a champion room")


# --- opening -------------------------------------------------------------------------------------------------------


func test_opening_takes_a_turn_carves_the_room_and_wakes_the_champion() -> void:
	var door := _door_run()
	var room := door.champion
	var round_before := _fx.run.turns.round_index
	var champion := _open(door)
	assert_eq(_fx.run.turns.round_index, round_before + 1, "1 turn (CH11)")
	assert_true(room.opened)
	for c: Vector2i in room.cells():
		assert_true(_fx.run.current_floor.is_walkable(c), "%s carved" % c)
	assert_not_null(champion, "the champion stands in its room")
	assert_eq(champion.cell, room.centre())
	assert_true(champion.is_champion())
	assert_false(door.is_champion(), "the door is no champion")
	assert_eq(champion.display_name(), "Goblin Champion")
	assert_true(champion.brain.noticed, "it notices the hero at once (CH11)")
	assert_false(door.blocks_cell(), "the open door blocks nothing (CH24)")
	assert_false(door.blocks_sight)
	assert_eq(door.interact, Enums.InteractKind.NONE)
	var batch := _fx.last_batch()
	var lines := Array(RunFixture.log_lines(batch))
	assert_true(lines.has("The runed door grinds open: a Goblin Champion waits inside!"), str(lines))
	assert_true(lines.has("The Goblin Champion notices you!"), str(lines))
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.TERRAIN).size(), 1, "the TERRAIN event")
	assert_eq(RunFixture.events_of(batch, Enums.VisualKind.OPEN).size(), 1, "the OPEN event")
	assert_eq(_fx.run.champion_log.size(), 1)


func test_the_door_opens_only_from_its_outside_cell() -> void:
	var door := _door_run()
	assert_eq(_fx.run.queries.champion_door_at(DOOR), door)
	assert_eq(_fx.run.queries.champion_near(), door, "[e]'s door (CH20)")
	_fx.teleport_player(Vector2i(5, 5))
	assert_eq(Champions.reason(_fx.run, door), Champions.NOT_IN_FRONT_REASON)
	assert_null(_fx.run.queries.champion_near())
	var round_before := _fx.run.turns.round_index
	assert_false(_fx.submit(ChampionDoorAction.new(door.id)).accepted)
	assert_eq(_fx.run.turns.round_index, round_before, "a refusal passes no turn")
	assert_eq(_fx.run.queries.bump_hint(DOOR), RunQueries.HINT_BLOCKED, "a bump into the wall stays refused")
	_fx.teleport_player(HERO)
	_open(door)
	assert_null(_fx.run.queries.champion_door_at(DOOR), "an open door is no door to open")
	assert_eq(Champions.reason(_fx.run, door), Champions.NOWHERE_REASON)
	assert_null(_fx.run.queries.champion_near())


func test_the_view_names_the_champion_its_powers_and_its_hoard() -> void:
	var door := _door_run(&"enemy.ogre2", [&"power.vampiric", &"power.thorny"], 2)
	var view := _fx.run.queries.champion_view(door.id)
	assert_eq(view["title"], "A runed door")
	assert_eq(view["name"], "Ogre Champion")
	# DECISIONS LV1, LV2, LV6 (milestone 22 step 1): its level's numbers, its level, rank and tone.
	var ogre := DB.get_def(&"enemy.ogre2") as EntityTemplate
	assert_eq(int(view["hp"]), MonsterLevels.health_at(ogre, ogre.level_min, DB.config) * 2)
	assert_eq(int(view["hit"]), floori(9.0 * 1.25 * MonsterLevels.damage_factor_at(ogre, ogre.level_min, DB.config)
			+ 0.5))
	assert_eq(int(view["level"]), ogre.level_min)
	assert_eq(int(view["rank"]), Enums.Rank.STRONG)
	assert_eq(int(view["tone"]), MonsterLevels.tone_for(_fx.run, ogre.level_min))
	assert_eq(int(view["threat"]), 7)
	assert_eq(int(view["gold"]), 70)
	assert_eq(view["rarity_name"], Enums.rarity_name(int(DB.item(&"it.amuletvig").rarity)))
	var powers: Array = view["powers"]
	assert_eq(powers.size(), 2)
	assert_eq(powers[0]["name"], "Vampiric")
	assert_eq(powers[0]["line"], "heals 5 HP with each hit that draws blood.")
	assert_eq(powers[1]["line"], "hurts an attacker beside it 4 for each hit that draws blood.")
	assert_eq(str(view["reason"]), "")
	assert_true(_fx.run.queries.champion_view(_fx.run.player.id).is_empty())


# --- the champion --------------------------------------------------------------------------------------------------


func test_the_champion_has_double_health_and_hits_a_quarter_harder() -> void:
	var door := _door_run(&"enemy.ogre2", [&"power.mighty"], 1)
	var champion := _open(door)
	# DECISIONS LV1, LV2 (milestone 22 step 1): the Ogre's level budget (its lowest level, strong) is the base the
	# champion's ×2 and its factors land on.
	var ogre := DB.get_def(&"enemy.ogre2") as EntityTemplate
	var base := MonsterLevels.health_at(ogre, ogre.level_min, DB.config)
	assert_eq(champion.level, ogre.level_min)
	assert_eq(roundi(champion.stats.hp.maximum()), base * 2, "its level's health × 2 (CH8)")
	assert_eq(roundi(champion.stats.hp.current), base * 2, "filled")
	var level_factor := MonsterLevels.damage_factor_at(ogre, ogre.level_min, DB.config)
	assert_near(DamageFactorPassive.total_factor(champion), level_factor * 1.875, 0.0001,
			"its level's factor, ×1.25, then Mighty's ×1.5")
	assert_eq(int(_fx.run.queries.champion_view(door.id)["hp"]), base * 2, "the window told the truth")
	var hero := _fx.run.player
	hero.stats.hp.set_current(hero.stats.hp.maximum())
	var before := hero.stats.hp.current
	_basic_hit(champion, hero, 8.0)
	assert_true(before - hero.stats.hp.current > 8.0, "its hit grows (%.2f)" % (before - hero.stats.hp.current))


func test_the_champion_gives_triple_xp_and_drops_its_hoard() -> void:
	var door := _door_run()
	var champion := _open(door)
	var room := door.champion
	# DECISIONS LV5 (milestone 22 step 1): ×3 its level's XP.
	var party := MonsterLevels.party_level(_fx.run)
	var base_xp := Levels.kill_xp(champion.level, champion.rank, party, DB.config.levels)
	assert_eq(Champions.xp_of(_fx.run, champion), base_xp * 3, "×3 (CH8)")
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	champion.stats.hp.set_current(1.0)
	var attack := _fx.run.queries.bump_action(DOOR)
	assert_true(attack is UseSkillAction, "the hero hits the champion in the doorway")
	assert_true(_fx.submit(attack).accepted)
	assert_false(champion.is_alive(), "slain")
	assert_true(room.slain)
	var lines := Array(RunFixture.log_lines(_fx.last_batch()))
	assert_true(lines.has("The Goblin Champion drops its hoard."), str(lines))
	var line := "The Goblin Champion dies. (+%d XP)" % _fx.run.experience.gain_for(base_xp * 3)
	assert_true(lines.has(line), str(lines))
	var amulet := 0
	var gold := 0
	for e: Entity in _fx.run.registry.live():
		if e.is_pile():
			for stack: ItemStack in e.pile:
				if stack.def.id == &"it.amuletvig":
					amulet += stack.count
				if stack.def == DB.config.gold_item:
					gold += stack.count
	assert_eq(amulet, 1, "the hoard's item lies on the floor (CH13)")
	assert_true(gold >= 40, "the hoard's 40 gold with the goblin's own (%d)" % gold)
	var results := Champions.result_lines(_fx.run.champion_log)
	assert_eq(results.size(), 1)
	assert_eq(results[0]["text"], "Slew the Goblin Champion.")
	assert_eq(results[0]["tone"], &"success")


func test_vampiric_heals_the_champion_on_its_hits() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.vampiric"])
	var champion := _open(door)
	champion.stats.hp.set_current(10.0)
	_fx.run.recorder.take_batch()
	_basic_hit(champion, _fx.run.player, 3.0)
	assert_eq(roundi(champion.stats.hp.current), 13, "3 HP back on floor 1 (CH9)")
	assert_true(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has(
			"The Goblin Champion's Vampiric heals it 3."))


func test_thorny_hurts_an_adjacent_attacker() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.thorny"], 1)
	var champion := _open(door)
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	var hero := _fx.run.player
	hero.stats.hp.set_current(hero.stats.hp.maximum())
	var before := hero.stats.hp.current
	_basic_hit(hero, champion, 2.0)
	assert_near(before - hero.stats.hp.current, 3.0, 0.001, "2 + 1 on floor 2 (CH9)")


func test_stoneskin_takes_two_from_every_hit() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.stoneskin"])
	var champion := _open(door)
	assert_eq(champion.conditions.stacks_of(DB.get_def(&"cond.stoneskin") as ConditionDef), 1)
	assert_eq(DamageService.guard_reduction(champion), 2.0)


func test_venomous_poisons_on_its_hits() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.venomous"])
	var champion := _open(door)
	_basic_hit(champion, _fx.run.player, 2.0)
	assert_eq(_fx.run.player.conditions.stacks_of(DB.get_def(&"cond.poisoned") as ConditionDef), 1, "CH9")


func test_frenzied_enrages_once_at_half_health() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.frenzied"])
	var champion := _open(door)
	var enraged := DB.get_def(&"cond.enraged") as ConditionDef
	_fx.run.recorder.take_batch()
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_eq(champion.conditions.stacks_of(enraged), 0, "above half")
	champion.stats.hp.set_current(champion.stats.hp.maximum() * 0.5 + 1.0)
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_eq(champion.conditions.stacks_of(enraged), 1, "at half or below (CH9)")
	var lines := Array(RunFixture.log_lines(_fx.run.recorder.take_batch()))
	assert_true(lines.has("The Goblin Champion flies into a frenzy!"), str(lines))
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_false(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has(
			"The Goblin Champion flies into a frenzy!"), "once")


func test_a_champion_is_never_tamed() -> void:
	var door := _door_run(&"enemy.rat2")
	var champion := _open(door)
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	assert_eq(Taming.reason(_fx.run, champion), Taming.CHAMPION_REASON, "CH21")
	assert_false(Taming.offers(_fx.run, champion))
	assert_null(Taming.target_near(_fx.run))


func test_a_champion_left_alive_is_told_so() -> void:
	var door := _door_run(&"enemy.goblin", [&"power.mighty"], 1)
	_open(door)
	var results := Champions.result_lines(_fx.run.champion_log)
	assert_eq(results[0]["text"], "Left the Goblin Champion alive.")
	assert_eq(results[0]["tone"], &"muted")
	var summary := _fx.run.end_run(Enums.RunEnd.ABANDONED)
	assert_eq(summary.champions.size(), 1, "RunResult.champions (CH19)")


func test_the_door_makes_a_chest_s_noise() -> void:
	var door := _door_run()
	var action := ChampionDoorAction.new(door.id)
	_fx.run.stealth.begin_round()
	_fx.run.stealth.note_action(_fx.run, _fx.run.player, action)
	assert_eq(_fx.run.stealth.action_noise(_fx.run.player), DB.config.stealth.noise_open, "ST3: noise_open (CH11)")


func test_the_first_sight_line_is_logged_once() -> void:
	_door_run()
	_fx.run.update_fov()
	var lines := Array(RunFixture.log_lines(_fx.run.recorder.take_batch()))
	assert_true(lines.has("A runed door is set in the wall. Something waits behind it."), "CH17: %s" % str(lines))
	_fx.run.update_fov()
	assert_false(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has(
			"A runed door is set in the wall. Something waits behind it."), "once")


func test_bouts_have_no_champion_rules() -> void:
	_door_run()
	assert_not_null(ChampionRoll.rules_of(_fx.run))
	_fx.run.selection.kind = Enums.DungeonKind.BOUT
	_fx.run.selection.bout = BoutCard.new()
	assert_null(ChampionRoll.rules_of(_fx.run), "never a bout (CH3)")
	_fx.run.selection.kind = Enums.DungeonKind.RANDOM
	_fx.run.selection.bout = null
