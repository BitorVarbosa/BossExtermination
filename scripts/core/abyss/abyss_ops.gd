class_name AbyssOps
extends RefCounted
## The Abyss's operations on a profile and on a floor's enemies (DECISIONS AB5, AB9, AB16, AB20, AB21; ARCHITECTURE
## §24.4): a stretch's payday read from the run's working copy at the stairs, the paydays owed settled on the stored
## profile when the descent ends, and the depth's scaling of a floor enemy. Like MarketOps and ColosseumOps it works on
## the profile it is given and draws nothing. Never instantiated.


## The payday going down into a new stretch charges (AB9, AB20) for [param profile]'s roster with [param party_uids]
## still in the descent: each member's wage when it is in the party, else its bench pay (the wounded and the fallen
## included), in roster order, at the record's level now. [code]{"lines": [{uid, name, amount, wage}], "wages",
## "bench", "total"}[/code]; no lines and zeros for a profile without a roster.
static func payday(profile: PlayerProfile, party_uids: PackedStringArray, guild: GuildConfig) -> Dictionary:
	var lines: Array[Dictionary] = []
	var wages := 0
	var bench := 0
	if profile != null:
		for member: CompanionRecord in profile.companions:
			if member == null:
				continue
			var comes := party_uids.has(member.uid)
			var amount := Payroll.wage_of(member, guild) if comes else Payroll.bench_of(member, guild)
			if comes:
				wages += amount
			else:
				bench += amount
			lines.append({"uid": member.uid, "name": member.name, "amount": amount, "wage": comes})
	return {"lines": lines, "wages": wages, "bench": bench, "total": wages + bench}


## Settles [param paydays] (each a [method payday] dictionary) on [param profile] (AB21): payday by payday, line by
## line in order, the treasury pays each line in full or what is left; a paid amount grows the member's paid total, a
## line short of its amount raises the member's runs owed by one; a line whose member left the roster is dropped.
## Returns [code]{"paid", "wages", "bench", "short": PackedStringArray}[/code] (the names left owed, each once, in
## order of their first short line).
static func settle(profile: PlayerProfile, paydays: Array) -> Dictionary:
	var out := {"paid": 0, "wages": 0, "bench": 0, "short": PackedStringArray()}
	if profile == null:
		return out
	var short := PackedStringArray()
	for day: Variant in paydays:
		if not (day is Dictionary):
			continue
		for line: Variant in (day as Dictionary).get("lines", []):
			if not (line is Dictionary):
				continue
			var member := profile.companion(str((line as Dictionary).get("uid", "")))
			if member == null:
				continue
			var amount := maxi(0, int((line as Dictionary).get("amount", 0)))
			var paid := mini(amount, maxi(0, profile.gold))
			profile.gold -= paid
			member.record["paid_total"] = int(member.record.get("paid_total", 0)) + paid
			out["paid"] = int(out["paid"]) + paid
			var key := "wages" if bool((line as Dictionary).get("wage", false)) else "bench"
			out[key] = int(out[key]) + paid
			if paid < amount:
				member.owed += 1
				if not short.has(member.name):
					short.append(member.name)
	out["short"] = short
	return out


## Retired (milestone 22 step 6, DECISIONS LV26, AB5 as amended): read only without level rules (an Abyss floor with no
## band); with them the band sets every enemy's numbers.
## Scales [param e], a floor enemy, by [param depth] (AB5, AB16): a PERCENT_ADD modifier on its max HP and one on its
## Attack, then its HP refilled to the new maximum. Nothing on floor 1 (no bonus), for a null depth or an entity
## without stats.
static func scale(e: Entity, depth: AbyssDepth, game: GameConfig) -> void:
	if e == null or e.stats == null or depth == null or game == null:
		return
	if depth.hp_percent > 0 and e.stats.hp.max_stat != null:
		e.stats.hp.max_stat.add_modifier(StatModifier.new(depth.hp_percent / 100.0, Enums.StatModType.PERCENT_ADD,
				null))
		e.stats.hp.refill()
	if depth.attack_percent > 0 and game.stat_attack != null:
		e.stats.stat(game.stat_attack).add_modifier(StatModifier.new(depth.attack_percent / 100.0,
				Enums.StatModType.PERCENT_ADD, null))


## Addition (milestone 22 step 6, DECISIONS LV26; ARCHITECTURE §41.4): the monster levels of the Abyss's floor
## [param floor_number] (1-based) under [param game]'s rules: a weekend daily's floors 1 to 9, then floor 8's band + 2
## levels a floor (FloorBands.abyss_band); FloorBands.NONE without level rules, where [method scale] still applies.
static func band_of(game: GameConfig, floor_number: int) -> Vector2i:
	return FloorBands.abyss_band(game, floor_number)


## Addition (step 6, DECISIONS LV5: "gold grows with the level the same way ... per landing"; AB6 as amended): the gold
## a landing on [param floor_number] puts into the purse: with [param game]'s level rules, floor 5's purse
## (AbyssRules.landing_gold × landing_every, 50) grown by LevelRules.gold_growth a level from LevelRules.reward_level to
## its band's top (Levels.band_reward: floor 5's band tops at 33, 171 gold; floor 10's at 50, 362; floor 15's at 60,
## 563), rounded; AbyssRules.landing_purse (10 × the floor) without them; 0 off a landing. *First pass*.
static func landing_purse(rules: AbyssRules, floor_number: int, game: GameConfig) -> int:
	if rules == null or not rules.is_landing(floor_number):
		return 0
	var levels := MonsterLevels.rules_of(game)
	var band := band_of(game, floor_number)
	if levels == null or band == FloorBands.NONE:
		return rules.landing_purse(floor_number)
	var base := float(maxi(0, rules.landing_gold) * maxi(1, rules.landing_every))
	return maxi(0, roundi(Levels.band_reward(base, band.y, levels.gold_growth, levels)))
