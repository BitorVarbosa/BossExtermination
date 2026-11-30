class_name ContractBoard
extends RefCounted
## The day's contracts (DECISIONS GU14, GU31 with GU14's phase-2 note; ARCHITECTURE §20.11): rolled from the named
## stream [code]contracts:<day seed>[/code] of the day's daily seed, so every player gets the same three, and checked
## against a run's result at the leave commit. Pure: the same day and config always give the same board.
##
## Draw order (fixed by tests/test_guild_contracts.gd's golden board; change it only on purpose): a Fisher-Yates shuffle
## of GuildConfig.contracts, from the last index down, one next_int(0, i + 1) per step; then the first
## contracts_per_day definitions in that order whose goals differ from the ones already taken.
##
## Addition (DECISIONS WE7, WE14; ARCHITECTURE §30.4): a weekend daily keeps the same board but sizes its terms: with
## the day's WeekendSize, a scaled goal's count and every pay are multiplied by the day's factor, rounded up, and the
## name shows the sized count. Without a size every term is the definition's.

## The stream name prefix (GU31).
const STREAM_PREFIX := "contracts:"


## The stream name of [param day_seed]'s contracts.
static func stream_name(day_seed: int) -> String:
	return "%s%d" % [STREAM_PREFIX, day_seed]


## The contracts of [param day_seed] (DailySeed.from_date): [member GuildConfig.contracts_per_day] of them with
## different goals; none without a guild, before phase 2 or without contract definitions.
static func roll(guild: GuildConfig, day_seed: int) -> Array[ContractDef]:
	var board: Array[ContractDef] = []
	if guild == null or not guild.has_phase(2):
		return board
	var pool: Array[ContractDef] = []
	for def: ContractDef in guild.contracts:
		if def != null:
			pool.append(def)
	var rng := SeedService.new(day_seed).stream(stream_name(day_seed))
	for i: int in range(pool.size() - 1, 0, -1):
		var j := rng.next_int(0, i + 1)
		var held := pool[i]
		pool[i] = pool[j]
		pool[j] = held
	var goals := {}
	for def: ContractDef in pool:
		if board.size() >= guild.contracts_per_day:
			break
		if goals.has(def.goal):
			continue
		goals[def.goal] = true
		board.append(def)
	return board


## Addition (DECISIONS WE7): [param contract]'s count on a day of [param size]: the definition's amount, times the
## day's factor rounded up when its goal scales (null: the definition's).
static func amount_of(contract: ContractDef, size: WeekendSize = null) -> int:
	if contract == null:
		return 0
	if size == null or not size.scales(contract.goal):
		return contract.amount
	return size.scale_count(contract.amount)


## Addition (WE7): [param contract]'s pay on a day of [param size]: the definition's reward times the day's factor,
## rounded up (null: the definition's). Addition (step 2, DECISIONS LV13): times [param band_factor] first, the pay's
## growth with the deepest band reached (RunSession.contract_factor; 1 = floor 1's band, the definition's reward),
## rounded, at least 1; the weekend's factor stays on top (WE7 as amended, step 2's record).
static func reward_of(contract: ContractDef, size: WeekendSize = null, band_factor: float = 1.0) -> int:
	if contract == null:
		return 0
	var base := contract.reward if is_equal_approx(band_factor, 1.0) \
			else maxi(1, roundi(contract.reward * band_factor))
	return base if size == null else size.scale_pay(base)


## Addition (WE7, WE14): [param contract]'s line on a day of [param size]: its display name with the definition's count
## replaced by the sized one ("Kill 30 or more enemies"); the name as it is when the count does not change or the
## name does not hold it.
static func name_of(contract: ContractDef, size: WeekendSize = null) -> String:
	if contract == null:
		return ""
	var sized := amount_of(contract, size)
	if sized == contract.amount:
		return contract.display_name
	return contract.display_name.replace(str(contract.amount), str(sized))


## True when [param result] meets [param contract] (GU14): the run had a member when the goal needs one, and the goal
## holds. **Changed** (WE7): the count is [method amount_of] for [param size]. **Changed** (step 2, DECISIONS LV13, GU14
## as amended): the run no longer needs its dungeon's last floor, which a low-level party could never reach.
static func met(contract: ContractDef, result: RunResult, size: WeekendSize = null) -> bool:
	if contract == null or result == null:
		return false
	if contract.needs_members and result.members.is_empty():
		return false
	var amount := amount_of(contract, size)
	match contract.goal:
		&"kills":
			return result.kills >= amount
		&"turns_under":
			return result.rounds < amount
		&"damage_under":
			return result.damage_taken < float(amount)
		&"health_at_least":
			return result.health_fraction * 100.0 >= float(amount) - 0.0001
		&"gold_at_least":
			return result.purse >= amount
		&"items_at_least":
			return items_found(result) >= amount
		&"nobody_falls":
			for member: Dictionary in result.members:
				if bool(member.get("fell", false)) or bool(member.get("died", false)):
					return false
			return true
		&"member_kills":
			var kills := 0
			for member: Dictionary in result.members:
				kills += int(member.get("kills", 0))
			return kills >= amount
	return false


## What [param day_seed]'s contracts pay for [param result]: [code]{id, name, reward, met}[/code] per contract in board
## order (Array[Dictionary]); the reward counts only where met is true. **Changed** (WE7): on a day of [param size]
## the names, rewards and counts are the sized ones. Addition (step 2, LV13): the rewards grow by [param band_factor]
## ([method reward_of]).
static func payout(guild: GuildConfig, day_seed: int, result: RunResult, size: WeekendSize = null,
		band_factor: float = 1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for contract: ContractDef in roll(guild, day_seed):
		out.append({"id": String(contract.id), "name": name_of(contract, size),
				"reward": reward_of(contract, size, band_factor), "met": met(contract, result, size)})
	return out


## The gold of the met contracts of [param lines] ([method payout]'s).
static func gold_of(lines: Array[Dictionary]) -> int:
	var total := 0
	for line: Dictionary in lines:
		if bool(line.get("met", false)):
			total += int(line.get("reward", 0))
	return total


## The items [param result] found, gold not counted (the items_at_least goal).
static func items_found(result: RunResult) -> int:
	var count := 0
	for entry: Dictionary in result.found_items:
		var def := entry.get("def") as ItemDef
		if def != null and not def.is_currency:
			count += int(entry.get("count", 0))
	return count
