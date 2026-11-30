class_name ColosseumOps
extends RefCounted
## The Colosseum's commands over a profile (DECISIONS CO6, CO8, CO10, CO22, CO23; ARCHITECTURE §22.4), like MarketOps:
## pure functions that the save service runs on a copy of the stored profile and writes in one go. What a bout costs
## (the fee and each fighter's bout pay), entering it (paying both), the prize of a win and a bout card's state. Money
## is integers only, so every player computes the same numbers. Never instantiated.

## The refusal of a bout already won on its date (the screen adds the countdown, UI_DESIGN 15.1).
const WON_REASON := "Already won today."
## The refusal of a bout the treasury can't pay; the shortfall fills it in.
const NOT_ENOUGH_GOLD := "Not enough gold: you need %d more."
## The refusal without a bout card.
const NO_BOUT_REASON := "There is no such bout today."
## The refusal of a fighter who is not on the roster.
const NOT_IN_GUILD_REASON := "That member is not in your guild."
## The refusal of a fighter named twice.
const TWICE_REASON := "A member can only fight once."

## The states of a bout card (CO22).
const STATE_NONE := &""
const STATE_WON := &"won"
const STATE_TOO_DEAR := &"too_dear"
const STATE_LOST := &"lost"


## [param member]'s bout pay (CO23): [code]pay_percent[/code] of its wage at its level and trait, rounded up.
static func bout_pay(member: CompanionRecord, guild: GuildConfig, rules: ColosseumRules) -> int:
	if member == null:
		return 0
	var percent := maxi(0, rules.pay_percent) if rules != null else 50
	@warning_ignore("integer_division")
	return (Payroll.wage_of(member, guild) * percent + 99) / 100


## "" when [param member] may fight, else why not (CO6): wounded, or leaving at the next payday (GU13).
static func fighter_reason(member: CompanionRecord, guild: GuildConfig) -> String:
	if member == null:
		return NOT_IN_GUILD_REASON
	if Payroll.leaves_at_payday(member, guild):
		return "%s leaves at the next payday: pay the debt first." % member.name
	if member.is_wounded():
		return "%s is wounded and can't fight." % member.name
	return ""


## What [param card] costs [param profile] with the fighters [param party_uids] (slot order; empty = solo), against its
## treasury: [code]{"fee": int, "pay": int, "lines": [{uid, name, level, amount}], "total": int, "treasury": int,
## "short": int, "reason": String}[/code]; the reason is "" when the bout can start (CO6): the card exists, is not won
## on its date, every fighter is on the roster once, can fight and has a slot (GU19), and the treasury covers the total.
static func quote(profile: PlayerProfile, card: BoutCard, party_uids: PackedStringArray, guild: GuildConfig,
		rules: ColosseumRules) -> Dictionary:
	var out := {"fee": 0, "pay": 0, "lines": [], "total": 0, "treasury": 0, "short": 0, "reason": ""}
	if card == null or rules == null:
		out["reason"] = NO_BOUT_REASON
		return out
	out["fee"] = rules.fee_of(card.tier)
	if profile == null:
		out["reason"] = NOT_IN_GUILD_REASON
		return out
	out["treasury"] = profile.gold
	var reason := ""
	if ColosseumState.is_won(profile, card.tier, card.date_key):
		reason = WON_REASON
	var seen := {}
	var lines: Array = []
	var pay := 0
	for uid: String in party_uids:
		if seen.has(uid) and reason.is_empty():
			reason = TWICE_REASON
		seen[uid] = true
		var member := profile.companion(uid)
		var why := fighter_reason(member, guild)
		if not why.is_empty():
			if reason.is_empty():
				reason = why
			continue
		var amount := bout_pay(member, guild, rules)
		pay += amount
		lines.append({"uid": member.uid, "name": member.name, "level": member.level, "amount": amount})
	var slots := guild.slots_for_level(profile.level) if guild != null else 0
	if party_uids.size() > slots and reason.is_empty():
		reason = "Your party has room for %d." % slots if slots > 0 else "You can't take a party yet."
	out["lines"] = lines
	out["pay"] = pay
	out["total"] = int(out["fee"]) + pay
	out["short"] = maxi(0, int(out["total"]) - profile.gold)
	if reason.is_empty() and int(out["short"]) > 0:
		reason = NOT_ENOUGH_GOLD % int(out["short"])
	out["reason"] = reason
	return out


## Enters [param card]: the [method quote], and when it can start, [param profile]'s treasury pays its total, each
## fighter's paid total grows by its pay (GU12) and the cost joins the record (the day's net, the ledger's costs).
## Nothing changes on a refusal. Returns the quote.
static func enter(profile: PlayerProfile, card: BoutCard, party_uids: PackedStringArray, guild: GuildConfig,
		rules: ColosseumRules) -> Dictionary:
	var result := quote(profile, card, party_uids, guild, rules)
	if not str(result["reason"]).is_empty():
		return result
	var total := int(result["total"])
	profile.gold = maxi(0, profile.gold - total)
	for line: Dictionary in result["lines"]:
		var member := profile.companion(str(line["uid"]))
		if member != null:
			member.record["paid_total"] = int(member.record.get("paid_total", 0)) + int(line["amount"])
	ColosseumState.add_cost(profile, total, card.date_key)
	return result


## Pays the win of [param tier] on [param date_key] into [param profile]'s treasury (the purse, plus the clean bonus
## when [param clean], CO8) and marks it won. Returns the prize.
static func win(profile: PlayerProfile, tier: int, clean: bool, date_key: int, rules: ColosseumRules) -> int:
	if profile == null or rules == null:
		return 0
	var prize := rules.prize(tier, clean)
	profile.gold += prize
	ColosseumState.mark_won(profile, tier, clean, prize, date_key)
	return prize


## Addition (milestone 22 step 6, DECISIONS LV24, LV25): pays the win of [param card] into [param profile]'s treasury
## (its purse by difficulty, ×3 for a boss bout, plus the clean bonus when [param clean]: ColosseumRules.prize_for) and
## marks its tier won on its date. Returns the prize.
static func win_card(profile: PlayerProfile, card: BoutCard, clean: bool, rules: ColosseumRules) -> int:
	if profile == null or rules == null or card == null:
		return 0
	var prize := rules.prize_for(card, clean)
	profile.gold += prize
	ColosseumState.mark_won(profile, card.tier, clean, prize, card.date_key)
	return prize


## [param card]'s state for [param profile] (CO22): won on its date, else too dear (the treasury can't pay the fee
## alone), else lost (lost or yielded that day), else none.
static func state_of(profile: PlayerProfile, card: BoutCard, rules: ColosseumRules) -> StringName:
	if profile == null or card == null or rules == null:
		return STATE_NONE
	if ColosseumState.is_won(profile, card.tier, card.date_key):
		return STATE_WON
	if profile.gold < rules.fee_of(card.tier):
		return STATE_TOO_DEAR
	if ColosseumState.losses(profile, card.tier, card.date_key) > 0:
		return STATE_LOST
	return STATE_NONE


## The fighters of [param party_uids] that can fight now, in order (Choose your fighters preselects the last party
## without the others, CO6), at most the hero's open slots.
static func able_fighters(profile: PlayerProfile, party_uids: PackedStringArray, guild: GuildConfig) -> PackedStringArray:
	var out := PackedStringArray()
	if profile == null:
		return out
	var slots := guild.slots_for_level(profile.level) if guild != null else 0
	for uid: String in party_uids:
		if out.size() >= slots:
			break
		if not out.has(uid) and fighter_reason(profile.companion(uid), guild).is_empty():
			out.append(uid)
	return out
