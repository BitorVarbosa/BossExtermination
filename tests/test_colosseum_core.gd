extends TestCase
## The Colosseum's core (roadmap milestone 3, slice 1; DECISIONS CO2-CO6, CO10, CO15-CO17, CO22, CO23; ARCHITECTURE
## §22.3, §22.4, §22.6): the content (the tiers, the four arenas, the bout's dungeon type), a date's board from the
## stream colosseum:<day seed> (pinned for two days, the same on every roll, every roster within its tier over many
## days, no arena twice a day), the prizes and the bout pay, the quote and entering, the card states and the date rule.

## The bouts of two days, pinned (ColosseumBoard's draw order; change only on purpose): per tier [arena id, the enemy
## ids in roster order, their cells, the run seed, their levels, the difficulty, the purse]. Re-pinned for the content
## update's pools (2026-11-01, milestone 16 step 6, DECISIONS CU12, CU27, CU67). Re-pinned for milestone 22 step 6
## (2026-11-09, DECISIONS LV24, LV25, LV34, CU27; the old pins proven first on an export of develop 06af80e7): the
## pools hold the kinds by level and rank, the rosters are drawn by difficulty into the tiers' windows (each kind at its
## level nearest the middle of the tier's enemy levels) and the Champion bout draws whether it is a boss bout first, so
## every roster, its cells and the Champion bout's run seed changed; the levels, the difficulty and the purse join the
## pin. Neither day is a boss bout's.
## Re-pinned for milestone 22 step 7 (2026-11-09, DECISIONS LV1, LV4, LV24, LV34, CU27; the old pins proven first on an
## export of develop ad5f9dd6): the bouts' model reads the fitted numbers (an elite's ×3 damage, a boss's ×3.2, the
## gap's 10 % a level, k and t, `bout_balance` 0.7), so the same draws measure other difficulties and the rosters take
## other kinds and sizes: every roster after its first kinds, its cells and run seed. 29 Oct's Champion bout is a level-42
## Dragon Simulacrum and a Lurking Horror, difficulty 36 (a level-42 Five-Headed Hydra and a Tentacled Monstrosity,
## difficulty 35, before). Neither day is a boss bout's.
const GOLDEN_BOARDS := {
	20261119: [
		["arena.pillars", ["enemy.mottled_draconian", "enemy.shock_serpent", "enemy.fire_crab", "enemy.brown_bear"],
			[Vector2i(15, 6), Vector2i(9, 2), Vector2i(9, 6), Vector2i(15, 2)], 1006175799, [22, 18, 16, 16], 10, 27],
		["arena.lanes", ["enemy.deep_elf_demonologist", "enemy.treant", "enemy.lorocyproca", "enemy.silent_spectre"],
			[Vector2i(12, 3), Vector2i(9, 2), Vector2i(6, 3), Vector2i(9, 5)], 431743080, [32, 30, 32, 32], 22, 66],
		["arena.ring", ["enemy.dragon_skeleton", "enemy.death_knight"], [Vector2i(3, 5), Vector2i(4, 2)], 35541551,
			[42, 38], 36, 137],
	],
	20261029: [
		["arena.lanes", ["enemy.hell_hound", "enemy.formicid", "enemy.simulacrum_naga", "enemy.hell_beast"],
			[Vector2i(9, 5), Vector2i(9, 2), Vector2i(6, 3), Vector2i(3, 2)], 70584739, [21, 16, 21, 21], 12, 30],
		["arena.sand", ["enemy.unseen_horror", "enemy.killer_klown", "enemy.two_headed_hydra", "enemy.manticore"],
			[Vector2i(3, 4), Vector2i(9, 6), Vector2i(15, 4), Vector2i(6, 2)], 1892563347, [32, 30, 30, 28], 23, 68],
		["arena.pillars", ["enemy.simulacrum_dragon", "enemy.lurking_horror"], [Vector2i(15, 2), Vector2i(3, 2)],
			446599480, [42, 39], 36, 137],
	],
}
## Days in the range check.
const DAYS := 200

var _rules: ColosseumRules
var _guild: GuildConfig


func before_each() -> void:
	_rules = DB.config.colosseum
	_guild = DB.config.guild


func _member(uid: String, level: int) -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype("archetype.guardian"), null, null, "body.human_m", "M " + uid, level,
			uid)


func _profile(gold: int, level: int = 9) -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-11-19")
	profile.gold = gold
	profile.level = level
	return profile


func _board_ids(board: ColosseumBoard) -> Array:
	var out: Array = []
	for card: BoutCard in board.bouts:
		var enemies: Array = []
		for template: EntityTemplate in card.enemies:
			enemies.append(String(template.id))
		var cells: Array = []
		for c: Vector2i in card.cells:
			cells.append(c)
		out.append([String(card.arena.id), enemies, cells, card.run_seed, Array(card.levels), card.difficulty,
			card.purse])
	return out


func test_the_colosseum_content_is_loaded() -> void:
	assert_not_null(_rules)
	var tiers: Array = []
	for def: BoutTierDef in _rules.tiers:
		tiers.append([int(def.tier), def.fee, def.purse, def.min_enemies, def.max_enemies, def.min_difficulty,
			def.max_difficulty, def.enemy_levels, def.pool.size(), def.champions.size()])
	# Milestone 22 step 6 (DECISIONS LV24, CO2 as amended): the windows of difficulty and the enemies' levels; the pools
	# by level and rank (the minion, standard and strong kinds meeting each tier's levels: Novice 163, Veteran 109, the
	# Champion bout 32, its champions the 17 elites meeting 38 to 46); fees, purses at the windows' lowest and counts as
	# before.
	assert_eq(tiers, [[0, 5, 25, 2, 4, 8, 12, Vector2i(16, 22), 163, 0],
		[1, 15, 60, 3, 5, 20, 25, Vector2i(26, 34), 109, 0], [2, 30, 120, 2, 4, 33, 37, Vector2i(38, 46), 32, 17]], "CO2's tiers as amended")
	var arenas: Array = []
	for arena: ArenaDef in _rules.arenas:
		arenas.append(String(arena.id))
		var layout := ArenaLayout.parse(arena)
		assert_true(layout.is_valid(), "%s is 19 x 15 with a hero, a south gate and enough enemy cells" % arena.id)
		assert_false(layout.is_wall(layout.hero), "%s: the hero stands on sand" % arena.id)
		assert_eq(layout.south_gate()[1], layout.hero + Vector2i.DOWN, "%s: the gate is behind the hero" % arena.id)
		for c: Vector2i in layout.enemy_cells:
			assert_true(c.y < 7, "%s: enemy cell %s in the north half" % [arena.id, c])
	assert_eq(arenas, ["arena.sand", "arena.pillars", "arena.lanes", "arena.ring"])
	assert_eq(ArenaLayout.parse(DB.get_def(&"arena.pillars") as ArenaDef).columns.size(), 6, "six columns")
	assert_eq(_rules.run_config.id, &"dungeon.colosseum")
	assert_eq(_rules.run_config.floor_count, 1)
	assert_true(DB.config.find_run_config(&"dungeon.colosseum") == _rules.run_config)
	assert_eq(_rules.gate_textures.size(), 3)
	assert_eq(_rules.pillar_template.id, &"prop.pillar")
	assert_eq(DB.config.progression.multiplier_for(Enums.DungeonKind.BOUT, true), 0.0, "no XP in a bout (CO7)")


func test_the_enum_helpers() -> void:
	assert_eq([Enums.tier_key(0), Enums.tier_key(1), Enums.tier_key(2), Enums.tier_key(3)],
		[&"novice", &"veteran", &"champion", &""])
	assert_eq([Enums.tier_from_key(&"champion"), Enums.tier_from_key(&"nope")], [2, -1])
	assert_eq(Enums.tier_name(Enums.BoutTier.VETERAN), "Veteran")


func test_the_layout_reads_the_legend() -> void:
	var arena := DB.get_def(&"arena.sand") as ArenaDef
	var layout := ArenaLayout.parse(arena)
	assert_eq(layout.size, Vector2i(19, 15))
	assert_eq(layout.hero, Vector2i(9, 13))
	assert_eq(layout.gate, [Vector2i(8, 0), Vector2i(9, 0), Vector2i(10, 0), Vector2i(8, 14), Vector2i(9, 14),
		Vector2i(10, 14)])
	assert_eq([layout.gate_part(Vector2i(8, 14)), layout.gate_part(Vector2i(9, 14)), layout.gate_part(Vector2i(10, 14)),
		layout.gate_part(Vector2i(5, 5))], [0, 1, 2, -1])
	assert_eq(layout.enemy_cells.size(), 8)
	assert_eq(layout.enemy_cells[0], Vector2i(6, 2), "row-major order")
	assert_true(layout.is_wall(Vector2i(0, 0)) and layout.is_wall(Vector2i(-1, 3)) and not layout.is_wall(Vector2i(9, 7)))
	assert_eq(ArenaLayout.parse(null).size, Vector2i.ZERO)


func test_two_days_are_pinned() -> void:
	for day: int in [20261119, 20261029]:
		var actual := _board_ids(ColosseumBoard.roll(_rules, day, DB.config))
		if not GOLDEN_BOARDS.has(day):
			fail("no golden board for %d: %s" % [day, var_to_str(actual)])
			continue
		assert_eq(actual, GOLDEN_BOARDS[day], "the board of %d" % day)


func test_a_day_is_the_same_on_every_roll() -> void:
	var first := _board_ids(ColosseumBoard.roll(_rules, 20261119, DB.config))
	for i: int in 3:
		assert_eq(_board_ids(ColosseumBoard.roll(_rules, 20261119, DB.config)), first)
	assert_ne(_board_ids(ColosseumBoard.roll(_rules, 20261120, DB.config)), first, "another day, other bouts")
	assert_eq(ColosseumBoard.stream_name(20261119), "colosseum:20261119")
	assert_eq(ColosseumBoard.roll(null, 20261119).bouts.size(), 0)


func test_every_roster_stays_within_its_tier() -> void:
	var day := 20261101
	var champions_seen := {}
	var sizes := {}
	for i: int in DAYS:
		var board := ColosseumBoard.roll(_rules, day, DB.config)
		assert_eq(board.bouts.size(), 3)
		var arenas := {}
		for card: BoutCard in board.bouts:
			var def := card.tier_def
			var where := "%s of %d" % [Enums.tier_name(card.tier), day]
			# Milestone 22 step 6 (DECISIONS LV24, LV25): by difficulty, a boss bout's about 48 with the boss alone or guarded.
			var window := DB.config.bosses.bout_difficulty if card.is_boss_bout() \
					else Vector2i(def.min_difficulty, def.max_difficulty)
			assert_true(card.difficulty >= window.x and card.difficulty <= window.y,
				"%s: difficulty %d" % [where, card.difficulty])
			var fewest := 1 if card.is_boss_bout() else def.min_enemies
			assert_true(card.enemy_count() >= fewest and card.enemy_count() <= def.max_enemies,
				"%s: %d enemies" % [where, card.enemy_count()])
			assert_eq(card.cells.size(), card.enemy_count(), where)
			var cells := {}
			var layout := ArenaLayout.parse(card.arena)
			for c: Vector2i in card.cells:
				assert_false(cells.has(c), "%s: one enemy per cell" % where)
				assert_true(layout.enemy_cells.has(c), "%s: %s is an enemy cell" % [where, c])
				cells[c] = true
			assert_false(arenas.has(card.arena), "%s: no arena twice a day" % where)
			arenas[card.arena] = true
			assert_true(card.run_seed >= 1 and card.run_seed < ColosseumBoard.SEED_LIMIT)
			for j: int in card.enemies.size():
				var template := card.enemies[j]
				if j == 0 and card.is_boss_bout():
					assert_true(DB.config.bosses.kinds.has(template), "%s leads with its boss" % where)
				elif j == 0 and not def.champions.is_empty():
					assert_true(def.champions.has(template), "%s leads with a champion" % where)
					champions_seen[template.id] = true
				else:
					assert_true(def.pool.has(template), "%s: %s from the pool" % [where, template.id])
			sizes["%d:%d" % [card.tier, card.enemy_count()]] = true
		var champion_card := board.bout(Enums.BoutTier.CHAMPION)
		if not champion_card.is_boss_bout():
			assert_eq(champion_card.champion(), champion_card.enemies[0])
		assert_null(board.bout(Enums.BoutTier.NOVICE).champion())
		day = MarketCalendar.add_days(day, 1)
	# Milestone 22 step 6: the Champion bout's champions are the elites meeting its levels; most of them come up.
	var champions := _rules.tier_def(Enums.BoutTier.CHAMPION).champions.size()
	assert_true(champions_seen.size() * 2 > champions, "most champions come up (%d of %d)" % [champions_seen.size(),
		champions])
	assert_true(sizes.has("0:2") and sizes.has("0:3") and sizes.has("1:3") and sizes.has("1:4"),
		"rosters of several sizes: %s" % [sizes.keys()])


func test_prizes_and_bout_pay() -> void:
	assert_eq([_rules.purse_of(0), _rules.purse_of(1), _rules.purse_of(2), _rules.purse_of(7)], [25, 60, 120, 0])
	assert_eq([_rules.clean_bonus_of(0), _rules.clean_bonus_of(1), _rules.clean_bonus_of(2)], [6, 15, 30])
	assert_eq([_rules.prize(1, false), _rules.prize(1, true)], [60, 75])
	assert_eq([_rules.fee_of(0), _rules.fee_of(1), _rules.fee_of(2)], [5, 15, 30])
	var pays: Array = []
	for level: int in [5, 7, 9, 10, 12, 15]:
		pays.append(ColosseumOps.bout_pay(_member("m%d" % level, level), _guild, _rules))
	assert_eq(pays, [8, 12, 17, 20, 27, 38], "CO10's bout pay: half the wage, rounded up")
	var half := _rules.duplicate() as ColosseumRules
	half.purse_scale = 0.5
	assert_eq([half.purse_of(0), half.purse_of(1), half.purse_of(2), half.clean_bonus_of(1)], [13, 30, 60, 7],
		"the dial scales purses (half up) and bonuses")


func test_a_quote_and_entering_a_bout() -> void:
	var board := ColosseumBoard.roll(_rules, 20261119, DB.config)
	var card := board.bout(Enums.BoutTier.VETERAN)
	var profile := _profile(138)
	var brannoc := _member("brannoc", 10)
	var sylla := _member("sylla", 9)
	profile.companions.assign([brannoc, sylla])
	var solo := ColosseumOps.quote(profile, card, PackedStringArray(), _guild, _rules)
	assert_eq([solo["fee"], solo["pay"], solo["total"], solo["short"], solo["reason"]], [15, 0, 15, 0, ""])
	var both := ColosseumOps.quote(profile, card, PackedStringArray(["brannoc", "sylla"]), _guild, _rules)
	assert_eq([both["pay"], both["total"], (both["lines"] as Array).size(), both["reason"]], [37, 52, 2, ""])
	var entered := ColosseumOps.enter(profile, card, PackedStringArray(["brannoc", "sylla"]), _guild, _rules)
	assert_eq(entered["reason"], "")
	assert_eq(profile.gold, 86, "138 - 52")
	assert_eq([int(brannoc.record.get("paid_total", 0)), int(sylla.record.get("paid_total", 0))], [20, 17])
	assert_eq(int(brannoc.record.get("runs", 0)), 0, "a bout is no run (CO18)")
	assert_eq(ColosseumState.day_net(profile, 20261119), -52)
	assert_eq(int(profile.colosseum[ColosseumState.KEY_COSTS]), 52)
	assert_eq(profile.party_last, [] as Array[String], "the last party is untouched (CO6)")


func test_refusals_change_nothing() -> void:
	var card := ColosseumBoard.roll(_rules, 20261119, DB.config).bout(Enums.BoutTier.CHAMPION)
	var profile := _profile(20)
	var wounded := _member("w", 8)
	wounded.state = CompanionRecord.STATE_WOUNDED
	profile.companions.assign([wounded, _member("ok", 8)])
	var before := profile.to_dict()
	var poor := ColosseumOps.enter(profile, card, PackedStringArray(), _guild, _rules)
	assert_eq(poor["reason"], "Not enough gold: you need 10 more.")
	var hurt := ColosseumOps.enter(profile, card, PackedStringArray(["w"]), _guild, _rules)
	assert_eq(hurt["reason"], "M w is wounded and can't fight.")
	var twice := ColosseumOps.quote(profile, card, PackedStringArray(["ok", "ok"]), _guild, _rules)
	assert_eq(twice["reason"], ColosseumOps.TWICE_REASON)
	var stranger := ColosseumOps.quote(profile, card, PackedStringArray(["nobody"]), _guild, _rules)
	assert_eq(stranger["reason"], ColosseumOps.NOT_IN_GUILD_REASON)
	profile.gold = 500
	profile.level = 3
	var crowd := ColosseumOps.quote(profile, card, PackedStringArray(["ok", "w"]), _guild, _rules)
	assert_eq(crowd["reason"], "M w is wounded and can't fight.", "the first reason wins")
	var too_many := ColosseumOps.quote(profile, card, PackedStringArray(["ok", "ok2"]), _guild, _rules)
	assert_eq(too_many["reason"], ColosseumOps.NOT_IN_GUILD_REASON)
	profile.gold = 20
	profile.level = 9
	assert_eq(profile.to_dict(), before, "refusals change nothing")
	assert_eq(ColosseumOps.quote(profile, null, PackedStringArray(), _guild, _rules)["reason"],
		ColosseumOps.NO_BOUT_REASON)
	assert_eq(ColosseumOps.able_fighters(profile, PackedStringArray(["w", "ok", "ghost"]), _guild),
		PackedStringArray(["ok"]))


func test_a_win_pays_once_and_sets_the_card_state() -> void:
	var board := ColosseumBoard.roll(_rules, 20261119, DB.config)
	var novice := board.bout(Enums.BoutTier.NOVICE)
	var champion := board.bout(Enums.BoutTier.CHAMPION)
	var profile := _profile(112)
	assert_eq(ColosseumOps.state_of(profile, novice, _rules), ColosseumOps.STATE_NONE)
	assert_eq(ColosseumOps.enter(profile, novice, PackedStringArray(), _guild, _rules)["reason"], "")
	assert_eq(ColosseumOps.win(profile, novice.tier, true, novice.date_key, _rules), 31, "25 + 6 clean")
	assert_eq(profile.gold, 138, "112 - 5 + 31")
	assert_eq(ColosseumOps.state_of(profile, novice, _rules), ColosseumOps.STATE_WON)
	assert_true(ColosseumState.won_clean(profile, novice.tier, novice.date_key))
	assert_eq(ColosseumOps.quote(profile, novice, PackedStringArray(), _guild, _rules)["reason"],
		ColosseumOps.WON_REASON, "a bout pays once a day (CO4)")
	assert_eq([ColosseumState.won_count(profile, 20261119), ColosseumState.day_net(profile, 20261119)], [1, 26])
	ColosseumState.mark_lost(profile, champion.tier, champion.date_key)
	ColosseumState.mark_lost(profile, champion.tier, champion.date_key)
	assert_eq(ColosseumState.losses(profile, champion.tier, champion.date_key), 2)
	assert_eq(ColosseumOps.state_of(profile, champion, _rules), ColosseumOps.STATE_LOST)
	profile.gold = 29
	assert_eq(ColosseumOps.state_of(profile, champion, _rules), ColosseumOps.STATE_TOO_DEAR, "too dear wins over lost")
	var record := profile.colosseum
	assert_eq([record[ColosseumState.KEY_PURSES], record[ColosseumState.KEY_COSTS], record[ColosseumState.KEY_BOUTS]],
		[31, 5, 1], "the ledger's running totals (CO12)")


func test_the_date_never_goes_back() -> void:
	var profile := _profile(200)
	assert_eq(ColosseumState.colosseum_date(profile, 20261119), 20261119)
	assert_true(ColosseumState.settle(profile, 20261119))
	assert_false(ColosseumState.settle(profile, 20261119), "the same date changes nothing")
	ColosseumOps.win(profile, Enums.BoutTier.NOVICE, false, 20261119, _rules)
	assert_eq(ColosseumState.colosseum_date(profile, 20261118), 20261119, "a clock set back keeps the last date")
	assert_false(ColosseumState.settle(profile, 20261118))
	assert_true(ColosseumState.is_won(profile, Enums.BoutTier.NOVICE, 20261119), "the win stays: no reroll")
	assert_false(ColosseumState.is_won(profile, Enums.BoutTier.NOVICE, 20261118))
	assert_true(ColosseumState.settle(profile, 20261120))
	assert_false(ColosseumState.is_won(profile, Enums.BoutTier.NOVICE, 20261120), "a new day, new bouts")
	assert_eq(ColosseumState.day_net(profile, 20261120), 0)
	assert_eq(int(profile.colosseum[ColosseumState.KEY_PURSES]), 25, "the ledger's totals stay")


func test_the_record_reads_back() -> void:
	var source := {"date": "20261119", "won": {"novice": true, "veteran": false, "bogus": true},
		"lost": {"champion": 2, "veteran": 0, "x": 4}, "net": -12, "purses": 91, "costs": "50", "bouts": -3,
		"extra": 1}
	var clean := ColosseumState.normalized(source)
	assert_eq(clean, {"date": "20261119", "won": {"novice": true, "veteran": false}, "lost": {"champion": 2},
		"net": -12, "purses": 91, "costs": 50, "bouts": 0})
	assert_eq(ColosseumState.normalized({}), {})
	assert_eq(ColosseumState.normalized({"date": "2026111"})["date"], "")
	var profile := _profile(10)
	profile.colosseum = clean
	var back := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(back.colosseum, clean, "the profile saves and reads its record")
	assert_eq(PlayerProfile.from_dict({"name": "Old"}).colosseum, {}, "an older save reads it as empty")
