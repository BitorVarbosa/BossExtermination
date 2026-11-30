extends TestCase
## The balance pass's scenarios, milestone 22 step 7 (DECISIONS LV31; ARCHITECTURE §41.9): the user's own cases over
## many seeds through the core alone (RunSession, no scene), each against its target in LV31's table: a level-10 hero
## alone against the Five-Headed Hydra, a level-35 party of four with potions, a level-50 party in Mythic Epic +5
## gear, a level-8 hero's best Basic Legendary against a Common, a fighter with Intellect 5 paying for techniques,
## on-level and off-level parties on their floors of the ladder, and the Champion bout at its difficulty. The harness
## (tools/content/levels_scenario.gd) is the balance sweep's, so these are the numbers step 7 fitted with more seeds
## (balance_sweep.tscn's --scenarios; docs/status/rebalance_balance.md has the sweep's tables).
##
## A fight's or a floor's seeds are few next to the sweep's (the runner's watchdog is 120 s a test), so a floor's
## targets are asserted over several floors pooled, with the margin of so small a sample stated at each assert.

const Scenario := preload("res://tools/content/levels_scenario.gd")
## Seeds per Hydra case and Champion bouts.
const FIGHTS := 16
## Seeds per floor in the ladder cases (3: a ladder floor takes 4 to 8 s, and the runner's watchdog is 120 s a test).
const FLOOR_SEEDS := 3


func test_a_level_10_hero_alone_never_beats_the_hydra() -> void:
	var won := 0
	for s in FIGHTS:
		var row := Scenario.hydra_fight(10, false, Scenario.gear(1, Enums.Rarity.UNCOMMON, 0), 1000 + s)
		won += 1 if row["won"] else 0
	assert_eq(won, 0, "LV31: the Hydra (level 42, elite) wins every fight against a level-10 hero in Fine gear")


func test_a_level_35_party_with_potions_wins_about_half() -> void:
	var rows := _hydra(35, Scenario.gear(3, Enums.Rarity.UNCOMMON), 3)
	var won := _count(rows, "won")
	var heals := 0.0
	for row: Dictionary in rows:
		heals += float(row["heals"])
	print("  L35 party: won %d/%d, heals %.1f a fight" % [won, rows.size(), heals / rows.size()])
	_assert_within(won, ceili(0.4 * FIGHTS), floori(0.7 * FIGHTS), "LV31: a level-35 party wins 40 % to 70 %")
	assert_true(heals / rows.size() >= 2.0, "LV31: using heals (%.1f a fight)" % (heals / rows.size()))


func test_a_level_50_mythic_epic_party_wins_almost_always() -> void:
	var rows := _hydra(50, Scenario.gear(5, Enums.Rarity.EPIC, 5), 2)
	var kept := 0.0
	for row: Dictionary in rows:
		kept += float(row["hp_share"])
	print("  L50 Mythic Epic +5 party: won %d/%d, health kept %.0f%%" % [_count(rows, "won"), rows.size(),
		100.0 * kept / rows.size()])
	assert_true(_count(rows, "won") >= ceili(0.98 * FIGHTS), "LV31: at least 98 % wins")
	assert_true(kept / rows.size() > 0.6, "LV31: losing under 40 %% of its health (kept %.0f%%)"
		% (100.0 * kept / rows.size()))


func test_a_basic_legendary_at_level_8() -> void:
	var focused := Scenario.hero("warrior", 8, {}, 1, Scenario.focus_by(1, 0, 0, 0, 0))
	var common := Scenario.best_weapon(focused, 8, Enums.Rarity.COMMON, 0, 5, 0)
	var legendary := Scenario.best_weapon(focused, 8, Enums.Rarity.LEGENDARY, 0, 5)
	var ratio := float(legendary["hit"]) / float(common["hit"])
	print("  L8: Common +5 %s %.1f, Legendary +5 %s %.1f: x%.2f" % [common["id"], common["hit"], legendary["id"],
		legendary["hit"], ratio])
	_assert_within(ratio, 1.7, 2.4, "LV31: about x2 damage (x%.2f)" % ratio)
	assert_eq(legendary["need"], "", "a focused build wears it")
	var spread := Scenario.hero("adventurer", 8)
	var def := DB.get_def(StringName(str(legendary["id"]))) as ItemDef
	var mods := ItemMods.new()
	mods.plus = 5
	var need := Requirements.reason(Requirements.hero_attributes(spread, DB.config), 8,
		ItemForge.forge(def, mods, DB.config.smith), DB.config.gear)
	assert_eq(need, "Requires Strength 15.", "LV31: wearable only with a focused build (Strength 15)")
	var died := 0
	for s in FLOOR_SEEDS:
		var profile := Scenario.hero("warrior", 8, Scenario.gear(), 3000 + s, Scenario.focus_by(1, 0, 0, 0, 0))
		var uids := Scenario.add_members(profile, 8, Scenario.gear(), 3000 + s)
		Scenario.wield(profile, def, mods)
		var row := Scenario.ladder_floor(profile, uids, 2, _date(Scenario.day_for(3, s)))
		died += 1 if row["died"] else 0
	assert_true(died >= FLOOR_SEEDS - 1, "LV31: floor 3 still out of reach for a level-8 party (%d of %d died)"
		% [died, FLOOR_SEEDS])


func test_a_low_intellect_fighter_pays_for_techniques() -> void:
	for level: int in [10, 30, 50]:
		var casts := 0
		var rounds := 0
		for s in 6:
			var profile := Scenario.hero("warrior", level, Scenario.gear(), 4000 + s, null, "body.dwarf_m")
			assert_eq(int(Requirements.hero_attributes(profile, DB.config)[Enums.Scaling.INTELLECT]), 5,
				"the fighter's Intellect")
			profile.known_skills.append("skill.power_strike")
			var row := Scenario.fight(profile, PackedStringArray(), Scenario.card_of([["enemy.goblin", level],
				["enemy.goblin", level], ["enemy.goblin", level]], 4000 + s))
			casts += int(row["techniques"])
			rounds += int(row["rounds"])
		print("  L%d Intellect 5: a technique every %.1f rounds" % [level, float(rounds) / maxi(1, casts)])
		assert_true(casts > 0 and float(rounds) / casts <= 5.0,
			"LV31: a technique every few rounds at level %d (%d in %d rounds)" % [level, casts, rounds])


# LV31's on-level target is 10 % to 25 % deaths a floor. As tuned (DECISIONS LV31's "As tuned"; the sweep's 16 to 24
# seeds a floor in docs/status/rebalance_balance.md; the guardian at its band's top, the user's choice after step 7)
# the ladder lands under it on floors 1 to 4 (0 % to 8 %), on it on floors 5 to 7 (17 % to 25 %) and over it on the
# weekend's floor 8 (50 %): the shapes LV2 binds (k rises then stays, t falls then stays) cannot make the deep floors'
# heavier mix (packs, elites) and the shallow floors' lighter one land alike. These asserts pin the tuned state with a
# small sample's margin: safe shallow floors, deaths on the deep ones, never a massacre.
func test_an_on_level_party_on_its_upper_floors() -> void:
	var died := _ladder([2, 3], 0)
	_assert_within(died, 0, 2, "floors 2 and 3 for their recommended parties (%d of %d)" % [died, 2 * FLOOR_SEEDS])


func test_an_on_level_party_on_floors_4_and_5() -> void:
	var died := _ladder([4, 5], 0)
	_assert_within(died, 0, 4, "floors 4 and 5 for their recommended parties (%d of %d)" % [died, 2 * FLOOR_SEEDS])


func test_an_on_level_party_on_floor_6() -> void:
	var died := _ladder([6], 0)
	_assert_within(died, 0, 2, "floor 6 for a level-40 party (%d of %d)" % [died, FLOOR_SEEDS])


func test_a_party_5_levels_under() -> void:
	# Four floors (12 runs): LV31's 40 % to 60 % with the margin of so small a sample (the sweep's 32 runs of floors 3
	# and 5: 34 %, the band of floor 3 6 % and of floor 5 63 %).
	var died := _ladder([3, 4, 5, 6], -5)
	_assert_within(died, 3, 9, "LV31: 40 %% to 60 %% deaths 5 levels under (%d of %d)" % [died, 4 * FLOOR_SEEDS])


func test_a_party_10_levels_under() -> void:
	var died := _ladder([3, 5], -10)
	assert_true(died >= 2 * FLOOR_SEEDS - 1, "LV31: over 80 %% deaths 10 levels under (%d of %d)"
		% [died, 2 * FLOOR_SEEDS])


func test_a_party_10_levels_over() -> void:
	var died := _ladder([3, 5], 10)
	assert_true(died <= 1, "LV31: under 5 %% deaths 10 levels over (%d of %d)" % [died, 2 * FLOOR_SEEDS])


func test_the_champion_bout_at_its_difficulty() -> void:
	var cards := _champion_cards(FIGHTS)
	var won := 0
	var under := 0
	for i in cards.size():
		won += 1 if Scenario.bout_fight(cards[i], cards[i].difficulty, 2000 + i)["won"] else 0
		under += 1 if Scenario.bout_fight(cards[i], cards[i].difficulty - 10, 2000 + i)["won"] else 0
	print("  Champion bouts: won %d/%d at their difficulty, %d/%d ten levels under" % [won, cards.size(), under,
		cards.size()])
	_assert_within(won, ceili(0.4 * FIGHTS), floori(0.7 * FIGHTS),
		"LV31: a party at the bout's difficulty wins 40 % to 70 %")
	assert_true(under <= floori(0.1 * FIGHTS), "LV31: a party ten levels under wins under 10 %")


# --- helpers ----------------------------------------------------------------------------------------------------

func _hydra(level: int, spec: Dictionary, potions: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for s in FIGHTS:
		rows.append(Scenario.hydra_fight(level, true, spec, 1000 + s, potions))
	return rows


static func _count(rows: Array[Dictionary], key: String) -> int:
	var n := 0
	for row: Dictionary in rows:
		n += 1 if row[key] else 0
	return n


# The deaths of [constant FLOOR_SEEDS] runs a floor of [param floors] (1-based) for full parties [param offset]
# levels from each floor's recommended level (Scenario.RECOMMENDED), printed with the floors' rows.
func _ladder(floors: Array[int], offset: int) -> int:
	var died := 0
	for f: int in floors:
		var level := maxi(1, Scenario.RECOMMENDED[f - 1] + offset)
		var here := 0
		for s in FLOOR_SEEDS:
			var row := Scenario.ladder_party(f - 1, level, _date(Scenario.day_for(f, s)), 3000 + s)
			here += 1 if row["died"] else 0
		print("  floor %d, a party of %d (%+d): %d of %d died" % [f, level, offset, here, FLOOR_SEEDS])
		died += here
	return died


# The first [param count] Champion bouts from 1 Nov 2026 that are not boss bouts.
static func _champion_cards(count: int) -> Array[BoutCard]:
	var cards: Array[BoutCard] = []
	var day := 0
	while cards.size() < count and day < count * 4:
		var key := _date(day - 1).replace("-", "").to_int()
		var card := ColosseumBoard.roll(DB.config.colosseum, key, DB.config).bout(Enums.BoutTier.CHAMPION)
		if not card.is_boss_bout():
			cards.append(card)
		day += 1
	return cards


# The date [param days] after Monday 2 Nov 2026, "YYYY-MM-DD".
static func _date(days: int) -> String:
	var first := Time.get_unix_time_from_datetime_string("2026-11-02T12:00:00")
	return Time.get_date_string_from_unix_time(first + days * 86400)


# Asserts [param low] <= [param value] <= [param high].
func _assert_within(value: float, low: float, high: float, message: String) -> void:
	assert_true(value >= low and value <= high, "%s: %s not within %s to %s" % [message, value, low, high])
