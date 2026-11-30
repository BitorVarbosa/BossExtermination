class_name Ledger
extends RefCounted
## The guild's ledger (DECISIONS GU18 with its phase-2 note; ARCHITECTURE §20.9, §20.11): one entry per run end of a
## profile with a roster, the newest last, so the Guild's Ledger tab can show the payroll catching up with the income.
## Pure functions over a profile and its entries; RunSession builds an entry at the run end, SaveService appends it in
## the same write as the party's outcome (moving the fees the Guild took since the run before into it).
##
## An entry: [code]{"run": int, "date": "YYYY-MM-DD", "kind": "daily" | "random", "end": "left_saved" |
## "left_unsaved" | "died" | "abandoned", "party": int, "home": int, "found": int, "contracts": int, "wages": int,
## "bench": int, "fees": int}[/code]. Income = found + contracts; payroll = wages + bench; net = income - payroll - fees.

## The entries a profile keeps (GuildConfig.ledger_keep's default).
const KEEP := 20


## The ledger's word for a run end ("left_saved", "left_unsaved", "died", "abandoned"; "" for NONE).
static func end_key(end: int) -> String:
	match end:
		Enums.RunEnd.LEFT_SAVED:
			return "left_saved"
		Enums.RunEnd.LEFT_UNSAVED:
			return "left_unsaved"
		Enums.RunEnd.DIED:
			return "died"
		Enums.RunEnd.ABANDONED:
			return "abandoned"
	return ""


## The entry of [param result] for a profile whose roster held [param roster_size] members when the run started, as its
## [param run_number]th run, ended on [param date_text]: the members that came and stayed home, the purse banked (0
## unless the leave saved), the contract gold and the payday's wages and bench pay; "fees" starts at 0 (append adds
## the Guild's).
static func entry(result: RunResult, roster_size: int, run_number: int, date_text: String) -> Dictionary:
	var came := result.members.size() if result != null else 0
	var saved := result != null and result.saved
	var out := {"run": maxi(1, run_number), "date": date_text, "kind": _kind_key(result),
		"end": end_key(result.end) if result != null else "", "party": came, "home": maxi(0, roster_size - came),
		"found": result.purse if saved else 0, "contracts": result.contract_gold if saved else 0,
		"wages": int(result.payroll.get("wages", 0)) if result != null else 0,
		"bench": int(result.payroll.get("bench", 0)) if result != null else 0, "fees": 0}
	# DECISIONS AB22: a descent's deepest floor and its bounties (the settled paydays join the wages and bench pay in
	# SaveService.record_party, which alone knows what the treasury could pay).
	if result != null and result.kind == Enums.DungeonKind.ABYSS:
		out["deepest"] = result.abyss_deepest
		if saved and result.bounty_gold > 0:
			out["bounties"] = result.bounty_gold
	return out


# The ledger's kind of [param result]'s run: "daily", "abyss" (DECISIONS AB22) or "random".
static func _kind_key(result: RunResult) -> String:
	if result != null and result.kind == Enums.DungeonKind.DAILY:
		return "daily"
	if result != null and result.kind == Enums.DungeonKind.ABYSS:
		return "abyss"
	return "random"


## Appends [param new_entry] to [param profile]'s ledger: the fees kept in [code]profile.guild.fees[/code] move into it
## (and leave the guild day), as does the Library's claimed gold ("rewards", BC19), so do the Market's sales and
## purchases since the last entry (DECISIONS MK12: "sales" and "purchases", set back to 0 in [code]profile.market[/code])
## and the Colosseum's (CO12: "purses", "arena" and "bouts", set back to 0 in [code]profile.colosseum[/code]), and
## only the last [param keep] entries stay.
static func append(profile: PlayerProfile, new_entry: Dictionary, keep: int = KEEP) -> void:
	if profile == null:
		return
	var added := new_entry.duplicate(true)
	added["fees"] = int(added.get("fees", 0)) + int(profile.guild.get("fees", 0))
	# The Library's claimed gold (DECISIONS BC19) waits in the guild day like the fees and moves into this entry.
	var rewards := int(profile.guild.get(Codex.KEY_REWARDS, 0))
	if rewards > 0:
		added["rewards"] = int(added.get("rewards", 0)) + rewards
	if profile.guild.has("fees") or profile.guild.has(Codex.KEY_REWARDS):
		var day := profile.guild.duplicate(true)
		day.erase("fees")
		day.erase(Codex.KEY_REWARDS)
		profile.guild = PlayerProfile.normalized_guild(day)
	# The Market's line (DECISIONS MK12): its sales and spending since the last entry move into this one.
	var sales := int(profile.market.get(MarketState.KEY_SALES, 0))
	var purchases := int(profile.market.get(MarketState.KEY_PURCHASES, 0))
	if sales > 0 or purchases > 0:
		added["sales"] = int(added.get("sales", 0)) + sales
		added["purchases"] = int(added.get("purchases", 0)) + purchases
		profile.market[MarketState.KEY_SALES] = 0
		profile.market[MarketState.KEY_PURCHASES] = 0
	# The Colosseum's line (DECISIONS CO12): its purses, its fees and bout pay and the bouts won since the last entry.
	var purses := int(profile.colosseum.get(ColosseumState.KEY_PURSES, 0))
	var arena := int(profile.colosseum.get(ColosseumState.KEY_COSTS, 0))
	var bouts := int(profile.colosseum.get(ColosseumState.KEY_BOUTS, 0))
	if purses > 0 or arena > 0 or bouts > 0:
		added["purses"] = int(added.get("purses", 0)) + purses
		added["arena"] = int(added.get("arena", 0)) + arena
		added["bouts"] = int(added.get("bouts", 0)) + bouts
		profile.colosseum[ColosseumState.KEY_PURSES] = 0
		profile.colosseum[ColosseumState.KEY_COSTS] = 0
		profile.colosseum[ColosseumState.KEY_BOUTS] = 0
	profile.ledger.append(added)
	while profile.ledger.size() > maxi(1, keep):
		profile.ledger.remove_at(0)


## What [param e] brought in: the gold found, the contracts, the Market's sales, the Colosseum's purses (CO12), the
## Abyss's bounties and the Library's rewards (BC19).
static func income(e: Dictionary) -> int:
	return int(e.get("found", 0)) + int(e.get("contracts", 0)) + int(e.get("sales", 0)) + int(e.get("purses", 0)) \
			+ int(e.get("bounties", 0)) + int(e.get("rewards", 0))


## What [param e] paid its members: wages and bench pay.
static func payroll(e: Dictionary) -> int:
	return int(e.get("wages", 0)) + int(e.get("bench", 0))


## The fees and debts of [param e], the Market's purchases and the Colosseum's fees and bout pay (CO12).
static func fees(e: Dictionary) -> int:
	return int(e.get("fees", 0)) + int(e.get("purchases", 0)) + int(e.get("arena", 0))


## The net of [param e]: income - payroll - fees.
static func net(e: Dictionary) -> int:
	return income(e) - payroll(e) - fees(e)


## The last [param count] entries of [param profile], oldest first.
static func recent(profile: PlayerProfile, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	var start := maxi(0, profile.ledger.size() - maxi(0, count))
	for i: int in range(start, profile.ledger.size()):
		out.append(profile.ledger[i])
	return out


## The average income of [param profile]'s last [param runs] entries, rounded half up; 0 without one.
static func average_income(profile: PlayerProfile, runs: int = 5) -> int:
	var entries := recent(profile, runs)
	if entries.is_empty():
		return 0
	var total := 0
	for e: Dictionary in entries:
		total += income(e)
	@warning_ignore("integer_division")
	return (2 * total + entries.size()) / (2 * entries.size())


## How many runs [param treasury] lasts at [param net_per_run]: -1 when the net is not negative (it grows), else the
## whole runs it pays for.
static func runs_left(treasury: int, net_per_run: int) -> int:
	if net_per_run >= 0:
		return -1
	@warning_ignore("integer_division")
	return maxi(0, treasury) / -net_per_run


## What [param profile]'s roster has been paid in all: [code]{"total": int, "name": String, "best": int}[/code] (the
## best paid member's name and total; "" without members).
static func paid_to_members(profile: PlayerProfile) -> Dictionary:
	var out := {"total": 0, "name": "", "best": 0}
	if profile == null:
		return out
	for member: CompanionRecord in profile.companions:
		if member == null:
			continue
		var paid := int(member.record.get("paid_total", 0))
		out["total"] = int(out["total"]) + paid
		if paid > int(out["best"]) or str(out["name"]).is_empty():
			out["name"] = member.name
			out["best"] = paid
	return out
