class_name GuildHall
extends RefCounted
## The guild hall's rules (DECISIONS HL3 to HL19; ARCHITECTURE §25.3): pure functions over a profile's
## [code]profile.hall[/code] (the rooms it built, [code]{room id: "YYYY-MM-DD"}[/code]) and the save's
## [code]hall_shared[/code] (the shared rooms, [code]{room id: {"by": name, "on": "YYYY-MM-DD"}}[/code]: the vault,
## HL7). A room costs gold once and adds no upkeep, so everything here is either the one-time build or a built room's
## lasting effect. Integer rules only, no random numbers (HL19). Never instantiated.

## The refusal of a room the content does not have.
const UNKNOWN_ROOM_REASON := "There is no such room."
## The refusal of a room already built ("The kitchen is already built.").
const BUILT_REASON := "The %s is already built."
## The refusal of a treasury short of the cost ("The vault costs 300: your treasury holds 112.").
const COST_REASON := "The %s costs %d: your treasury holds %d."
## The refusal of a shared room another profile built ("Bram built the vault: it serves every profile.").
const SHARED_REASON := "%s built the %s: it serves every profile."
## The log line of the kitchen's bread ("The kitchen packed 2 Stale Bread.").
const KITCHEN_LINE := "The %s packed %d %s."
## [code]hall_shared[/code]'s keys per room.
const KEY_BY := "by"
const KEY_ON := "on"


## [param source] (a profile's [code]hall[/code]) read back from a save: text room ids to text dates; an id without a
## date keeps "" (still built), so an unknown room is written back as it was (S1).
static func normalized(source: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in source:
		var room_id := str(key)
		if room_id.is_empty():
			continue
		var value: Variant = source[key]
		out[room_id] = str(value) if value is String or value is StringName else ""
	return out


## [param source] (the save's [code]hall_shared[/code]) read back: text room ids to [code]{"by", "on"}[/code] texts.
static func normalized_shared(source: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in source:
		var room_id := str(key)
		if room_id.is_empty():
			continue
		var value: Variant = source[key]
		var entry: Dictionary = value if value is Dictionary else {}
		out[room_id] = {KEY_BY: _text(entry.get(KEY_BY, "")), KEY_ON: _text(entry.get(KEY_ON, ""))}
	return out


## True when [param room] is built: a shared room in [param shared], any other in [param profile]'s hall.
static func is_built(profile: PlayerProfile, shared: Dictionary, room: HallRoomDef) -> bool:
	if room == null:
		return false
	if room.shared:
		return shared.has(String(room.id))
	return profile != null and profile.hall.has(String(room.id))


## The date [param room] was built ("" when it is not, or the date is unknown).
static func built_on(profile: PlayerProfile, shared: Dictionary, room: HallRoomDef) -> String:
	if not is_built(profile, shared, room):
		return ""
	if room.shared:
		return _text((shared.get(String(room.id), {}) as Dictionary).get(KEY_ON, ""))
	return _text(profile.hall.get(String(room.id), ""))


## The profile that built the shared [param room] ("" for a private room or one not built).
static func built_by(shared: Dictionary, room: HallRoomDef) -> String:
	if room == null or not room.shared or not shared.has(String(room.id)):
		return ""
	return _text((shared.get(String(room.id), {}) as Dictionary).get(KEY_BY, ""))


## How many of [param rules]' rooms are built for [param profile] (the shared ones included: the tab's "2/4").
static func built_count(profile: PlayerProfile, shared: Dictionary, rules: HallRules) -> int:
	var count := 0
	if rules == null:
		return count
	for room: HallRoomDef in rules.rooms:
		if is_built(profile, shared, room):
			count += 1
	return count


## "" when [param profile] can build [param room] now, else HL3's reason (the in-run refusal is SaveService's).
static func build_reason(profile: PlayerProfile, shared: Dictionary, room: HallRoomDef) -> String:
	if room == null or profile == null:
		return UNKNOWN_ROOM_REASON
	var label := room_label(room)
	if is_built(profile, shared, room):
		var builder := built_by(shared, room)
		if room.shared and not builder.is_empty() and builder != profile.name:
			return SHARED_REASON % [builder, label]
		return BUILT_REASON % label
	var cost := maxi(0, room.cost)
	if profile.gold < cost:
		return COST_REASON % [label, cost, profile.gold]
	return ""


## Builds [param room] for [param profile] on [param date_text] (HL3, HL11): the cost leaves the treasury and joins
## the next ledger entry's fees, and the room goes into the profile's hall, or into [param shared] (which the caller
## writes back) for a shared room, with the builder's name. "" or the reason; nothing changes on one.
static func build(profile: PlayerProfile, shared: Dictionary, room: HallRoomDef, date_text: String) -> String:
	var reason := build_reason(profile, shared, room)
	if not reason.is_empty():
		return reason
	var cost := maxi(0, room.cost)
	profile.gold -= cost
	RosterOps.add_fee(profile, cost)
	if room.shared:
		shared[String(room.id)] = {KEY_BY: profile.name, KEY_ON: date_text}
	else:
		profile.hall[String(room.id)] = date_text
	return ""


## The room's name inside a sentence ("the training yard": [code]"training yard"[/code]).
static func room_label(room: HallRoomDef) -> String:
	if room == null:
		return "room"
	var label := room.display_name if not room.display_name.is_empty() else String(room.id)
	return label.to_lower()


## The built room of [param rules] with [param effect] for [param profile] (shared rooms read [param shared]), or null.
static func active(profile: PlayerProfile, shared: Dictionary, rules: HallRules,
		effect: HallRoomDef.Effect) -> HallRoomDef:
	if rules == null:
		return null
	for room: HallRoomDef in rules.rooms:
		if room != null and room.effect == effect and is_built(profile, shared, room):
			return room
	return null


## The recovery fee's percent for [param profile] (HL6): the infirmary's amount once built, else 100.
static func recovery_percent(profile: PlayerProfile, rules: HallRules) -> int:
	var room := active(profile, {}, rules, HallRoomDef.Effect.INFIRMARY)
	return maxi(0, room.amount) if room != null else 100


## The recovery fee of [param member] for [param profile] (GU17 with HL6's percent).
static func recovery_fee(profile: PlayerProfile, member: CompanionRecord, guild: GuildConfig, rules: HallRules) -> int:
	return Payroll.recovery_fee(member, guild, recovery_percent(profile, rules))


## True when a wounded member of [param profile] heals by sitting out a bout (HL6: the infirmary).
static func heals_at_bouts(profile: PlayerProfile, rules: HallRules) -> bool:
	return active(profile, {}, rules, HallRoomDef.Effect.INFIRMARY) != null


## Marks every wounded member of [param profile] ready (HL14: the bout the infirmary lets them sit out); their names.
static func heal_wounded(profile: PlayerProfile) -> PackedStringArray:
	var names := PackedStringArray()
	if profile == null:
		return names
	for member: CompanionRecord in profile.companions:
		if member != null and member.is_wounded():
			member.state = CompanionRecord.STATE_READY
			names.append(member.name)
	return names


## The slots the shared rooms of [param shared] add to the stash (HL7: the vault's amount once built).
static func stash_bonus(shared: Dictionary, rules: HallRules) -> int:
	var bonus := 0
	if rules == null:
		return bonus
	for room: HallRoomDef in rules.rooms:
		if room != null and room.shared and room.effect == HallRoomDef.Effect.VAULT and shared.has(String(room.id)):
			bonus += maxi(0, room.amount)
	return bonus


## The save's stash capacity (HL16): [param limits]' slots plus the shared rooms' bonus.
static func stash_slots(limits: InventoryLimits, shared: Dictionary, rules: HallRules) -> int:
	var base := limits.stash_slots if limits != null else InventoryLimits.new().stash_slots
	return base + stash_bonus(shared, rules)


## [param profile]'s built kitchen with a food and a count (HL5), or null.
static func kitchen(profile: PlayerProfile, rules: HallRules) -> HallRoomDef:
	var room := active(profile, {}, rules, HallRoomDef.Effect.KITCHEN)
	return room if room != null and room.item != null and room.amount > 0 else null


## Tops [param bag] up to the kitchen's count of its food (HL5): the stacks already there count, and the difference is
## added as the bag allows. Returns how many were packed (0 without a kitchen or with enough already).
static func pack(bag: Inventory, profile: PlayerProfile, rules: HallRules) -> int:
	var room := kitchen(profile, rules)
	if room == null or bag == null:
		return 0
	var need := room.amount - bag.count_of(room.item)
	if need <= 0:
		return 0
	return need - bag.add(room.item, need)


## The kitchen's log line for [param count] packed ("The kitchen packed 2 Stale Bread."); "" for none.
static func kitchen_line(room: HallRoomDef, count: int) -> String:
	if room == null or count <= 0:
		return ""
	var food := room.item.display_name if room.item != null else "food"
	return KITCHEN_LINE % [room_label(room), count, food]


## The XP the training yard gives [param member] of [param profile] at a payday (HL8), before its trait: 0 without the
## yard, for a holding member, at or above the hero's level, or at the curve's cap; else max(1, the yard's percent of
## the XP its next level needs, rounded down). The payday's other conditions (at home, not wounded, paid in full) are
## [method yard_plan]'s.
static func yard_xp(member: CompanionRecord, rules: HallRules, curve: LevelCurve, profile: PlayerProfile) -> int:
	return _yard_base(member, active(profile, {}, rules, HallRoomDef.Effect.YARD), curve, profile)


## The XP the training yard [param room] would give [param member] at a payday, its trait applied (HL8; the Hall tab's
## "+50 XP a run"), whether or not the room is built: 0 for a holding member, at or above the hero's level, or at the
## curve's cap.
static func yard_gain(member: CompanionRecord, room: HallRoomDef, curve: LevelCurve, profile: PlayerProfile,
		guild: GuildConfig) -> int:
	var base := _yard_base(member, room, curve, profile)
	var member_trait := MemberBuilder.trait_of(guild, member) if base > 0 else null
	if member_trait != null and member_trait.xp_percent != 100:
		return maxi(0, Num.round_to_int(float(base) * float(member_trait.xp_percent) / 100.0))
	return base


static func _yard_base(member: CompanionRecord, room: HallRoomDef, curve: LevelCurve, profile: PlayerProfile) -> int:
	if room == null or member == null or curve == null or profile == null or not member.is_learning():
		return 0
	if member.level >= profile.level or member.level >= curve.max_level:
		return 0
	@warning_ignore("integer_division")
	return maxi(1, curve.xp_for_next(member.level) * maxi(0, room.amount) / 100)


## Who the training yard trains at the payday of [param quote] (HL8, HL15; the quote read before it is paid): each line
## that stays home, was not wounded, was not owed and was paid its amount in full, whose member [method yard_xp]
## trains. Computed on copies, so [param profile] is unchanged. Each entry, in roster order:
## [code]{"uid", "name", "base": int (before the trait), "xp": int (gained), "level_before": int,
## "level_after": int}[/code].
static func yard_plan(profile: PlayerProfile, quote: PayrollQuote, rules: HallRules, curve: LevelCurve,
		guild: GuildConfig) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	if profile == null or quote == null or active(profile, {}, rules, HallRoomDef.Effect.YARD) == null:
		return plan
	for line: Dictionary in quote.lines:
		if bool(line.get("comes", false)) or bool(line.get("wounded", false)) or bool(line.get("owed", false)):
			continue
		if int(line.get("paid", 0)) < int(line.get("amount", 0)):
			continue
		var member := profile.companion(str(line.get("uid", "")))
		var base := yard_xp(member, rules, curve, profile)
		if base <= 0:
			continue
		var copy := member.duplicate_deep()
		var xp_before := _total_xp(copy, curve)
		MemberProgress.add_xp(copy, base, curve, guild)
		plan.append({"uid": member.uid, "name": member.name, "base": base,
			"xp": _total_xp(copy, curve) - xp_before, "level_before": member.level, "level_after": copy.level})
	return plan


## Applies the training yard to [param profile] at the payday of [param quote] (HL8): [method yard_plan]'s grants go
## through the member progress rules (a level-up spends its point and learns its skill). Returns the plan.
static func train(profile: PlayerProfile, quote: PayrollQuote, rules: HallRules, curve: LevelCurve,
		guild: GuildConfig) -> Array[Dictionary]:
	var plan := yard_plan(profile, quote, rules, curve, guild)
	for entry: Dictionary in plan:
		MemberProgress.add_xp(profile.companion(str(entry["uid"])), int(entry["base"]), curve, guild)
	return plan


# The XP a record holds from level 1 (the levels' needs plus its XP into the current one): the gain a grant made.
static func _total_xp(record: CompanionRecord, curve: LevelCurve) -> int:
	var total := record.xp
	for level in range(1, record.level):
		total += curve.xp_for_next(level)
	return total


static func _text(value: Variant) -> String:
	return str(value) if value is String or value is StringName else ""
