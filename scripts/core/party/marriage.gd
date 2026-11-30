class_name Marriage
extends RefCounted
## The hero's marriage to one guild member (DECISIONS MA; ARCHITECTURE §23.3), as pure functions over a profile and
## the guild config, like RosterOps: who can marry, the wedding's fee and how each divorce raises it, the wedding, the
## divorce, and the spouse leaving the guild. The spouse is the member whose record has [code]married_on[/code]; the
## hero's divorces are [code]profile.guild.divorces[/code]. Nothing here looks at a body or its sex: any pairing may
## marry. SaveService applies these to a candidate document and writes it, so a refusal changes nothing.

## The refusal of a command on a member that is not on the roster.
const UNKNOWN_MEMBER_REASON := "That member is not in your guild."
## The refusal of a wedding before the member's runs are enough: its name and the runs still missing.
const NOT_YET_REASON := "%s needs %d more runs with you first."
## The refusal of a wedding while the hero has a spouse: the hero's name and the spouse's.
const MARRIED_REASON := "%s is married to %s: a divorce comes first."
## The refusal of a wedding to the spouse itself.
const ALREADY_REASON := "%s is already your spouse."
## The refusal of a wedding the treasury cannot pay: the fee and the treasury.
const FEE_REASON := "The wedding costs %d: your treasury holds %d."
## The refusal of a wedding to a member that leaves at the next payday (GU13).
const LEAVING_REASON := "%s leaves at the next payday: pay the debt first."
## The refusal of a divorce from a member that is not the spouse.
const NOT_SPOUSE_REASON := "%s is not your spouse."
## The refusal of a command without a guild in the content.
const NO_GUILD_REASON := "The guild is not available."
## The most divorces the fee grows for (MA11): 100 × 2^20 already passes any treasury.
const MAX_STEPS := 20
## The key of the hero's divorce count in [code]profile.guild[/code] (MA9).
const KEY_DIVORCES := "divorces"


## The hero's spouse: the first member of [param profile]'s roster whose record has a wedding date, or null.
static func spouse_of(profile: PlayerProfile) -> CompanionRecord:
	if profile == null:
		return null
	for member: CompanionRecord in profile.companions:
		if member != null and member.is_spouse():
			return member
	return null


## How many times [param profile]'s hero has divorced (MA5, MA6).
static func divorces(profile: PlayerProfile) -> int:
	return maxi(0, int(profile.guild.get(KEY_DIVORCES, 0))) if profile != null else 0


## The wedding's fee after [param divorce_count] divorces (MA3, MA11): the guild's first fee, then for each divorce
## × the growth percent / 100, rounded down, at most [constant MAX_STEPS] times.
static func fee_after(divorce_count: int, guild: GuildConfig) -> int:
	var fee := maxi(0, guild.wedding_fee if guild != null else 100)
	var growth := maxi(0, guild.wedding_growth_percent if guild != null else 200)
	for _step: int in mini(maxi(0, divorce_count), MAX_STEPS):
		@warning_ignore("integer_division")
		fee = fee * growth / 100
	return fee


## What [param profile]'s hero pays for its next wedding.
static func wedding_fee(profile: PlayerProfile, guild: GuildConfig) -> int:
	return fee_after(divorces(profile), guild)


## The runs [param member] has come on with the hero (its record's runs; a bout does not count, CO18).
static func runs_together(member: CompanionRecord) -> int:
	return maxi(0, int(member.record.get("runs", 0))) if member != null else 0


## The runs [param member] still needs before it can marry (MA2); 0 once it has enough.
static func runs_needed(member: CompanionRecord, guild: GuildConfig) -> int:
	var needed := maxi(0, guild.marriage_runs if guild != null else 10)
	return maxi(0, needed - runs_together(member))


## Why [param uid] cannot marry [param profile]'s hero now, or "" when the wedding can go ahead (MA2): an unknown
## member, the spouse itself, another spouse, too few runs, a member leaving at the next payday, a treasury short of
## the fee. Nothing about the body is ever asked.
static func marry_reason(profile: PlayerProfile, uid: String, guild: GuildConfig) -> String:
	if guild == null:
		return NO_GUILD_REASON
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	if member.is_spouse():
		return ALREADY_REASON % member.name
	var spouse := spouse_of(profile)
	if spouse != null:
		return MARRIED_REASON % [profile.name, spouse.name]
	var missing := runs_needed(member, guild)
	if missing > 0:
		return NOT_YET_REASON % [member.name, missing]
	if Payroll.leaves_at_payday(member, guild):
		return LEAVING_REASON % member.name
	var fee := wedding_fee(profile, guild)
	if profile.gold < fee:
		return FEE_REASON % [fee, profile.gold]
	return ""


## Marries [param uid] to [param profile]'s hero on [param date_text] (YYYY-MM-DD; MA3, MA12): the fee leaves the
## treasury and joins the next ledger entry's fees, and the member's record keeps the date. "" or the reason of
## [method marry_reason]; nothing changes on one.
static func marry(profile: PlayerProfile, uid: String, guild: GuildConfig, date_text: String) -> String:
	var reason := marry_reason(profile, uid, guild)
	if not reason.is_empty():
		return reason
	var fee := wedding_fee(profile, guild)
	profile.gold -= fee
	RosterOps.add_fee(profile, fee)
	profile.companion(uid).married_on = date_text if not date_text.is_empty() else "-"
	return ""


## Divorces [param uid] from [param profile]'s hero (MA5): the date is cleared and the hero's divorce count rises, so
## every later wedding costs more; the member stays on the roster at its full wage. "" or the reason (an unknown member,
## a member that is not the spouse); nothing changes on one.
static func divorce(profile: PlayerProfile, uid: String) -> String:
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return UNKNOWN_MEMBER_REASON
	if not member.is_spouse():
		return NOT_SPOUSE_REASON % member.name
	member.married_on = ""
	_count_divorce(profile)
	return ""


## Called before [param uid] leaves [param profile]'s roster alive (a release, Make room, a debt leaving; MA6): when
## it is the spouse, the marriage ends as a divorce. A death never calls it: the hero is widowed (MA17).
static func on_leaving(profile: PlayerProfile, uid: String) -> void:
	var member := profile.companion(uid) if profile != null else null
	if member == null or not member.is_spouse():
		return
	member.married_on = ""
	_count_divorce(profile)


## Keeps one spouse in [param profile] (MA9, a save edited by hand): the first in roster order stays married, every
## later one is not.
static func keep_one(profile: PlayerProfile) -> void:
	if profile == null:
		return
	var found := false
	for member: CompanionRecord in profile.companions:
		if member == null or not member.is_spouse():
			continue
		if found:
			member.married_on = ""
		found = true


static func _count_divorce(profile: PlayerProfile) -> void:
	var day := profile.guild.duplicate(true)
	day[KEY_DIVORCES] = divorces(profile) + 1
	profile.guild = PlayerProfile.normalized_guild(day)
