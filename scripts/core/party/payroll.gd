class_name Payroll
extends RefCounted
## Wages, bench pay and the payday (DECISIONS GU11, GU12, GU19; ARCHITECTURE §20.5). Pure functions over a profile
## and the guild config, in integers only, so every player computes the same numbers. The game layer pays a payroll
## through [method pay] on a copy of the stored profile and writes it before the run starts.

## The refusal of a party member that is not on the roster.
const NOT_IN_GUILD_REASON := "That member is not in your guild."
## The refusal of a member named twice.
const TWICE_REASON := "A member can only come once."


## A member's wage at [param level] (GU11): round half up of (linear × L + L² / divisor) × the trait's factor, in
## integers. Defaults to the proposal's curve (2L + L²/5) without a config. The trait's factor applies from phase 3
## only, and only when [param guild] says so. The hero's [param spouse] is paid the guild's spouse percent of it
## (DECISIONS MA4), that factor joining the trait's before the one rounding, so a factor of 100 % changes nothing.
static func wage(level: int, member_trait: TraitDef = null, guild: GuildConfig = null, spouse: bool = false) -> int:
	var lvl := maxi(1, level)
	var linear := guild.wage_linear if guild != null else 2
	var divisor := maxi(1, guild.wage_square_divisor if guild != null else 5)
	var percent := 100
	if member_trait != null and guild != null and guild.has_phase(3):
		percent = maxi(0, member_trait.wage_percent)
	var bond := 100
	if spouse and guild != null:
		bond = maxi(0, guild.spouse_wage_percent)
	var numerator := (linear * divisor * lvl + lvl * lvl) * percent * bond
	var denominator := divisor * 100 * 100
	@warning_ignore("integer_division")
	return (2 * numerator + denominator) / (2 * denominator)


## Bench pay at [param level]: ceil(wage / bench divisor) (GU11), so a spouse's follows its halved wage (MA4).
static func bench(level: int, member_trait: TraitDef = null, guild: GuildConfig = null, spouse: bool = false) -> int:
	var divisor := maxi(1, guild.bench_divisor if guild != null else 4)
	var amount := wage(level, member_trait, guild, spouse)
	@warning_ignore("integer_division")
	return (amount + divisor - 1) / divisor


## The wage of roster member [param member] (its trait and, for the hero's spouse, its marriage).
static func wage_of(member: CompanionRecord, guild: GuildConfig) -> int:
	return wage_at(member, member.level, guild) if member != null else 0


## The bench pay of roster member [param member].
static func bench_of(member: CompanionRecord, guild: GuildConfig) -> int:
	return bench_at(member, member.level, guild) if member != null else 0


## Proposed addition (ARCHITECTURE §23.3): the wage [param member] would draw at [param level], with its trait and
## its marriage (the sheet's next level, the run summary's wage before).
static func wage_at(member: CompanionRecord, level: int, guild: GuildConfig) -> int:
	if member == null:
		return 0
	return wage(level, _trait_of(member, guild), guild, member.is_spouse())


## Proposed addition: the bench pay [param member] would draw at [param level].
static func bench_at(member: CompanionRecord, level: int, guild: GuildConfig) -> int:
	if member == null:
		return 0
	return bench(level, _trait_of(member, guild), guild, member.is_spouse())


## The recovery fee of [param member] (GU17): recovery_per_level × its level, so a wounded member can come on the
## next run. Addition (DECISIONS HL6): [param percent] of it, rounded up in integers (the infirmary's 50); 100 gives
## the fee itself.
static func recovery_fee(member: CompanionRecord, guild: GuildConfig, percent: int = 100) -> int:
	if member == null:
		return 0
	var fee := maxi(0, guild.recovery_per_level if guild != null else 5) * maxi(1, member.level)
	if percent == 100:
		return fee
	@warning_ignore("integer_division")
	return (fee * maxi(0, percent) + 99) / 100


## The retraining fee of [param member] (GU17): retrain_per_level × its level (a Potion of Respec pays instead).
static func retrain_fee(member: CompanionRecord, guild: GuildConfig) -> int:
	if member == null:
		return 0
	return maxi(0, guild.retrain_per_level if guild != null else 10) * maxi(1, member.level)


## The debt of [param member] (GU13's phase-2 note): the runs it is owed × its bench pay at its current level.
static func debt_of(member: CompanionRecord, guild: GuildConfig) -> int:
	if member == null:
		return 0
	return maxi(0, member.owed) * bench_of(member, guild)


## True when [param member] leaves the guild at the next payday (GU13, phase 2): it is owed for the owed limit or more.
static func leaves_at_payday(member: CompanionRecord, guild: GuildConfig) -> bool:
	return member != null and guild != null and guild.has_phase(2) and member.owed >= maxi(1, guild.owed_limit)


## The payroll of a run of [param profile] with the party [param party_uids] (slot order; empty = solo) against its
## treasury (GU12). A party is refused (the quote's reason) when a uid is not on the roster or named twice, a member
## leaves at this payday (GU13, phase 2: such members are in [member PayrollQuote.leaving], not in the lines, and draw
## no bench pay), a member is wounded, the party is larger than the hero's open slots (GU19), or the treasury lacks the total. A solo run is
## always payable: its bench pay is paid member by member in roster order, each one in full or not at all, and a
## member it could not pay is owed this run.
static func quote(profile: PlayerProfile, party_uids: PackedStringArray, guild: GuildConfig) -> PayrollQuote:
	var result := PayrollQuote.new()
	result.party = party_uids.duplicate()
	if profile == null:
		result.reason = NOT_IN_GUILD_REASON if not party_uids.is_empty() else ""
		return result
	result.treasury = profile.gold
	var seen := {}
	for uid: String in party_uids:
		if seen.has(uid):
			result.reason = TWICE_REASON
		seen[uid] = true
		var member := profile.companion(uid)
		if member == null:
			result.reason = NOT_IN_GUILD_REASON
		elif leaves_at_payday(member, guild) and result.reason.is_empty():
			result.reason = "%s leaves at the next payday: pay the debt first." % member.name
		elif member.is_wounded() and result.reason.is_empty():
			result.reason = "%s is wounded and sits this run out." % member.name
	var slots := guild.slots_for_level(profile.level) if guild != null else 0
	if party_uids.size() > slots and result.reason.is_empty():
		result.reason = "Your party has room for %d." % slots if slots > 0 else "You can't take a party yet."
	for member: CompanionRecord in profile.companions:
		if member == null:
			continue
		if leaves_at_payday(member, guild):
			result.leaving.append(member.uid)
			continue
		var comes := seen.has(member.uid)
		var amount := wage_of(member, guild) if comes else bench_of(member, guild)
		if comes:
			result.wages += amount
		else:
			result.bench += amount
		result.lines.append({"uid": member.uid, "name": member.name, "level": member.level, "comes": comes,
			"amount": amount, "paid": 0, "owed": false, "wounded": member.is_wounded()})
	result.total = result.wages + result.bench
	result.short = maxi(0, result.total - result.treasury)
	if not party_uids.is_empty():
		if result.short > 0 and result.reason.is_empty():
			result.reason = "Your treasury holds %d: this payroll is %d." % [result.treasury, result.total]
		if result.reason.is_empty():
			result.paid = result.total
			for line: Dictionary in result.lines:
				line["paid"] = line["amount"]
		return result
	var left := result.treasury
	for line: Dictionary in result.lines:
		var amount: int = line["amount"]
		if amount <= left:
			line["paid"] = amount
			left -= amount
			result.paid += amount
		else:
			line["owed"] = true
	return result


## Pays the payroll of [param party_uids] from [param profile]'s treasury and returns the quote (GU12): nothing changes
## when the quote is refused. Else the treasury loses what is paid; each member's paid total grows by its pay; a member
## that comes counts one more run; a member a solo run could not pay is owed one more run; a wounded member that stayed
## home has sat its run out and is ready again (GU28; or recovered for a fee, GU17); the party becomes the last party.
## The members that leave at this payday are left as they are: SaveService.pay_payroll lets them go first (GU13).
static func pay(profile: PlayerProfile, party_uids: PackedStringArray, guild: GuildConfig) -> PayrollQuote:
	var result := quote(profile, party_uids, guild)
	if not result.is_payable() or profile == null:
		return result
	profile.gold = maxi(0, profile.gold - result.paid)
	for line: Dictionary in result.lines:
		var member := profile.companion(str(line["uid"]))
		if member == null:
			continue
		member.record["paid_total"] = int(member.record.get("paid_total", 0)) + int(line["paid"])
		if bool(line["comes"]):
			member.record["runs"] = int(member.record.get("runs", 0)) + 1
		else:
			if bool(line["owed"]):
				member.owed += 1
			if member.is_wounded():
				member.state = CompanionRecord.STATE_READY
	profile.party_last.assign(Array(party_uids))
	return result


## The cheapest party changes that fit the treasury when [param party_uids] does not (GU19, UI_DESIGN 13.8): first
## each member staying home (the dearest party left first), then each member swapped for a cheaper ready member who
## stays home, then always the solo run last; at most [param limit] entries, solo included. Each entry is
## [code]{"label": String, "party": PackedStringArray, "total": int, "left": int}[/code] ("left" is negative for a
## solo run the treasury cannot cover in full: the rest is owed). Empty when the party fits.
static func fixes(profile: PlayerProfile, party_uids: PackedStringArray, guild: GuildConfig,
		limit: int = 3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	var current := quote(profile, party_uids, guild)
	if party_uids.is_empty() or current.short <= 0:
		return out
	var drops: Array[Dictionary] = []
	for uid: String in party_uids:
		var party := party_uids.duplicate()
		party.remove_at(party.find(uid))
		var option := quote(profile, party, guild)
		if option.is_payable() and not party.is_empty():
			drops.append(_fix("%s stays home" % profile.companion(uid).name, option))
	drops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["total"]) > int(b["total"]))
	var swaps: Array[Dictionary] = []
	for uid: String in party_uids:
		var leaving := profile.companion(uid)
		for member: CompanionRecord in profile.companions:
			if member == null or party_uids.has(member.uid) or member.is_wounded() or leaves_at_payday(member, guild):
				continue
			if wage_of(member, guild) >= wage_of(leaving, guild):
				continue
			var party := party_uids.duplicate()
			party[party.find(uid)] = member.uid
			var option := quote(profile, party, guild)
			if option.is_payable():
				swaps.append(_fix("%s instead of %s" % [member.name, leaving.name], option))
	swaps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["total"]) > int(b["total"]))
	for option: Dictionary in drops + swaps:
		if out.size() >= maxi(0, limit - 1):
			break
		out.append(option)
	out.append(_fix("Go solo", quote(profile, PackedStringArray(), guild)))
	return out


static func _fix(label: String, option: PayrollQuote) -> Dictionary:
	return {"label": label, "party": option.party, "total": option.total, "left": option.treasury - option.total}


static func _trait_of(member: CompanionRecord, guild: GuildConfig) -> TraitDef:
	if member == null or guild == null or member.trait_id.is_empty():
		return null
	return guild.trait_def(member.trait_id)
