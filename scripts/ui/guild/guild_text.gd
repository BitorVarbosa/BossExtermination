class_name GuildText
extends RefCounted
## The guild's words for the menus (UI_DESIGN 13): a member's line, its state chip, its wage and next level, the
## applicant's offset chip and one-line read, the payroll lines. Pure functions over a profile, a member and the guild
## config, so the Guild screen, the home card and party select say the same thing. Addition (UI_DESIGN 18): the
## guild hall's words (the room cards and panel, the build dialog, the yard's lines elsewhere).

## Proposed addition (UI_DESIGN 16.1): the spouse's chip, on the roster, the sheet and party select.
const SPOUSE_CHIP := "SPOUSE"


## The day key of the applicant board (yyyymmdd, the save's guild.date).
static func day_key(date: Dictionary) -> String:
	return str(DailySeed.from_dict(date))


## The archetype's display name of [param member] ("Guardian"), or its id when the content lacks it.
static func archetype_name(member: CompanionRecord, guild: GuildConfig) -> String:
	if member == null:
		return ""
	var def := guild.archetype(member.archetype_id) if guild != null else null
	return def.display_name if def != null else member.archetype_id


## Addition (DECISIONS MS9; UI_DESIGN 38.5): an applicant's skills by level, for its card: "Knows Mend Ally, Bless.
## Learns Purify at 6, Sanctuary at 10, Lesser Healing at 13." ("" without an archetype). With [param linked]
## (DECISIONS UL21), BBCode: each name a [code][url][/code] whose meta is the skill's id, for its tooltip.
static func skills_line(archetype: CompanionArchetypeDef, level: int, linked: bool = false) -> String:
	if archetype == null:
		return ""
	var known := PackedStringArray()
	var later := PackedStringArray()
	for entry: Dictionary in MemberSkills.book(archetype, null, level):
		var skill := entry["skill"] as SkillDef
		var skill_name := SkillText.skill_name(skill)
		if linked:
			# DECISIONS UL21: each name a link to its tooltip (underlined; the meta is the skill's id).
			skill_name = "[url=%s]%s[/url]" % [String(skill.id), UiFormat.escape_bbcode(skill_name)]
		if bool(entry["known"]):
			known.append(skill_name)
		else:
			later.append("%s at %d" % [skill_name, int(entry["level"])])
	var parts := PackedStringArray()
	if not known.is_empty():
		parts.append("Knows %s." % ", ".join(known))
	if not later.is_empty():
		parts.append("Learns %s." % ", ".join(later))
	return " ".join(parts)


## "Guardian · Level 10" (UI_DESIGN 13.5, 13.6).
static func class_line(member: CompanionRecord, guild: GuildConfig) -> String:
	return "%s · Level %d" % [archetype_name(member, guild), member.level]


## "GUARDIAN 10" (the roster's micro line; the trait joins it in phase 3).
static func micro_line(member: CompanionRecord, guild: GuildConfig) -> String:
	var line := "%s %d" % [archetype_name(member, guild).to_upper(), member.level]
	if guild != null and guild.has_phase(3) and not member.trait_id.is_empty():
		var found := guild.trait_def(member.trait_id)
		if found != null:
			line += " · " + found.display_name.to_upper()
	return line


## The state chip of [param member] in [param profile]: {"text", "variation"} (UI_DESIGN 13.4, 13.17): LEAVING
## (owed for the limit, phase 2: [param guild] given), WOUNDED · 1 RUN, LAST PARTY or READY.
static func state_chip(member: CompanionRecord, profile: PlayerProfile, guild: GuildConfig = null) -> Dictionary:
	if Payroll.leaves_at_payday(member, guild):
		return {"text": "LEAVING", "variation": &"DangerBadge"}
	if member.is_wounded():
		return {"text": "WOUNDED · 1 RUN", "variation": &"BadgePractice"}
	if profile != null and profile.party_last.has(member.uid):
		return {"text": "LAST PARTY", "variation": &"AllyBadge"}
	return {"text": "READY", "variation": &"BadgeOffline"}


## "L11: 46" and its rise "+6" (UI_DESIGN 13.4): [text, rise]; a spouse's figures are halved (16.5).
static func next_level(member: CompanionRecord, guild: GuildConfig) -> Array[String]:
	var next := member.level + 1
	var now := Payroll.wage_of(member, guild)
	var then := Payroll.wage_at(member, next, guild)
	return ["L%d: %d" % [next, then], "+%d" % (then - now)]


## Proposed addition (UI_DESIGN 16.2): the member sheet's marriage block for [param member] of [param profile]: lines
## [code]{"text", "variation"}[/code], a [code]BadgeSpouse[/code] line being the SPOUSE chip. The spouse: the chip and
## "SINCE SAT 21 NOV · HALF PAY"; a member leaving at the payday: nothing; otherwise "ARIA IS MARRIED TO SYLLA", "CAN
## MARRY IN 6 RUNS" or "CAN MARRY · WEDDING 100", then "WEDDINGS COST 200" once the hero has divorced.
static func marriage_block(member: CompanionRecord, profile: PlayerProfile, guild: GuildConfig) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if member == null or profile == null or guild == null:
		return lines
	if member.is_spouse():
		lines.append({"text": SPOUSE_CHIP, "variation": &"BadgeSpouse"})
		var since := wedding_date(member)
		lines.append({"text": ("SINCE %s · HALF PAY" % since.to_upper()) if not since.is_empty() else "HALF PAY",
			"variation": &"SpouseMicroLabel"})
		return lines
	if Payroll.leaves_at_payday(member, guild):
		return lines
	var spouse := Marriage.spouse_of(profile)
	var missing := Marriage.runs_needed(member, guild)
	if spouse != null:
		lines.append({"text": "%s IS MARRIED TO %s" % [profile.name.to_upper(), spouse.name.to_upper()],
			"variation": &"MicroDimLabel"})
	elif missing > 0:
		lines.append({"text": "CAN MARRY IN %s" % UiFormat.count_noun(missing, "run").to_upper(),
			"variation": &"MicroDimLabel"})
	else:
		lines.append({"text": "CAN MARRY · WEDDING %d" % Marriage.wedding_fee(profile, guild),
			"variation": &"MicroLabel"})
	if spouse == null and Marriage.divorces(profile) > 0:
		lines.append({"text": "WEDDINGS COST %d" % Marriage.wedding_fee(profile, guild),
			"variation": &"MicroWarningLabel"})
	return lines


## Proposed addition (UI_DESIGN 16.2): the wedding's date of [param member] as "Sat 21 Nov", or "" when it has none
## or it does not read as a date.
static func wedding_date(member: CompanionRecord) -> String:
	if member == null:
		return ""
	var key := member.married_on.replace("-", "")
	if key.length() != 8 or not key.is_valid_int() or not MarketCalendar.is_valid(key.to_int()):
		return ""
	return MarketCalendar.short_text(key.to_int())


## Proposed addition (UI_DESIGN 16.1): the wedding's toast, "Aria and Brannoc are married. Brannoc's wage is now 20."
## ([param member] as it is after the wedding).
static func married(profile: PlayerProfile, member: CompanionRecord, guild: GuildConfig) -> String:
	return "%s and %s are married. %s's wage is now %d." % [profile.name, member.name, member.name,
			Payroll.wage_of(member, guild)]


## Proposed addition: the divorce's toast, "Aria and Brannoc are divorced. Brannoc stays in the guild at the full
## wage, 40." ([param member] as it is after the divorce).
static func divorced(profile: PlayerProfile, member: CompanionRecord, guild: GuildConfig) -> String:
	return "%s and %s are divorced. %s stays in the guild at the full wage, %d." % [profile.name, member.name,
			member.name, Payroll.wage_of(member, guild)]


## Proposed addition (UI_DESIGN 16.4): the release and Make room line for the spouse: "Brannoc is your spouse: a
## release counts as a divorce. Aria's next wedding will cost 200."
static func divorce_line(profile: PlayerProfile, member: CompanionRecord, guild: GuildConfig) -> String:
	return "%s is your spouse: a release counts as a divorce. %s" % [member.name, next_wedding(profile, guild)]


## Proposed addition: "Aria's next wedding will cost 200." (the fee after one more divorce).
static func next_wedding(profile: PlayerProfile, guild: GuildConfig) -> String:
	return "%s's next wedding will cost %d." % [profile.name, Marriage.fee_after(Marriage.divorces(profile) + 1,
			guild)]


## "none", "2 runs · 10", or at the owed limit "3 runs · 15 · leaves" (UI_DESIGN 13.4, 13.17).
static func owed_text(member: CompanionRecord, guild: GuildConfig) -> String:
	if member.owed <= 0:
		return "none"
	var text := "%s · %d" % [UiFormat.count_noun(member.owed, "run"), Payroll.debt_of(member, guild)]
	return text + (" · leaves" if Payroll.leaves_at_payday(member, guild) else "")


## [param noun] after "a" or "an" ("an Avenger", "a Hunter"), by its first letter.
static func with_article(noun: String) -> String:
	if noun.is_empty():
		return noun
	return ("an " if "AEIOUaeiou".contains(noun[0]) else "a ") + noun


## The Retrain dialog's attribute line (UI_DESIGN 13.17): "Strength 13 » 16, Dexterity 6 » 3" for the attributes that
## change when [param member] spends every point again by [param target]; "" when none would.
static func retrain_line(member: CompanionRecord, target: FocusBuildDef, guild: GuildConfig,
		game: GameConfig) -> String:
	if member == null or target == null:
		return ""
	var after := member.duplicate_deep()
	PointAllocator.respend(after, target)
	var before_rows := stat_rows(member, guild, game)
	var after_rows := stat_rows(after, guild, game)
	var parts := PackedStringArray()
	for i: int in mini(before_rows.size(), after_rows.size()):
		if str(before_rows[i][1]) != str(after_rows[i][1]):
			parts.append("%s %s" % [before_rows[i][0], UiFormat.becomes(str(before_rows[i][1]), str(after_rows[i][1]))
					.strip_edges()])
	return ", ".join(parts)


## The applicant card's offset chip: {"text", "variation"} ("YOUR LEVEL", "VETERAN +2", "-1 LEVEL").
static func offset_chip(offset: int) -> Dictionary:
	if offset == 0:
		return {"text": "YOUR LEVEL", "variation": &"BadgeOffline"}
	if offset > 0:
		return {"text": "VETERAN +%d" % offset, "variation": &"BadgeDaily"}
	return {"text": "-%d LEVEL" % -offset, "variation": &"BadgeOffline"}


## The applicant card's one-line read: the archetype's blurb.
static func read_line(applicant: Applicant) -> String:
	if applicant == null or applicant.archetype == null:
		return ""
	return applicant.archetype.blurb


## A member's stat lines for the detail panel: [[label, value], ...] (Max Health, Max Mana, Strength, Dexterity,
## Intellect, Willpower, Vitality, Attack), from [method member_stats], with what its attributes derive (DECISIONS AT4,
## AT20). Addition (DECISIONS UL3 as amended): each row's third element is its stat's id, for its icon and colour.
static func stat_rows(member: CompanionRecord, guild: GuildConfig, game: GameConfig) -> Array:
	var rows: Array = []
	var stats := member_stats(member, guild, game)
	if stats == null:
		return rows
	for pair: Array in [["Max Health", game.stat_max_health], ["Max Mana", game.stat_max_mana],
			["Strength", game.stat_strength], ["Dexterity", game.stat_dexterity], ["Intellect", game.stat_intellect],
			["Willpower", game.stat_willpower], ["Vitality", game.stat_vitality], ["Attack", game.stat_attack]]:
		var stat_def := pair[1] as StatDef
		rows.append([pair[0], UiFormat.number(stats.value(stat_def)), stat_def.id if stat_def != null else &""])
	stats.dispose()
	return rows


## Addition (UI_DESIGN 29.4): the applicant card's attribute line: "STR 7 · DEX 5 · INT 4 · WIL 5 · VIT 8" (the
## member's five attributes as [method member_stats] gives them); with [param break_after] > 0 the line breaks after that
## many attributes (the card's 154 px hold three); "" without its archetype.
static func attributes_line(member: CompanionRecord, guild: GuildConfig, game: GameConfig,
		break_after: int = 0) -> String:
	var stats := member_stats(member, guild, game)
	if stats == null:
		return ""
	var parts := PackedStringArray()
	for def: StatDef in [game.stat_strength, game.stat_dexterity, game.stat_intellect, game.stat_willpower,
			game.stat_vitality]:
		if def != null:
			parts.append("%s %s" % [def.short_name, UiFormat.number(stats.value(def))])
	stats.dispose()
	if break_after > 0 and parts.size() > break_after:
		return UiFormat.join(parts.slice(0, break_after)) + "\n" + UiFormat.join(parts.slice(break_after))
	return UiFormat.join(parts)


## Addition (UI_DESIGN 29.4): the race of [param member]'s body ("Dwarf"), or "".
static func race_name(member: CompanionRecord, game: GameConfig) -> String:
	var race := HeroRules.race_of(game, member.body_id) if member != null else null
	return race.display_name if race != null else ""


## Addition: a scratch StatsComponent holding [param member]'s numbers as MemberBuilder makes them (its archetype's
## block, its body's race, DECISIONS AT17, the growth of its levels, GU6, its spent points and its trait's max HP and
## Attack, GU9, phase 3), so the attributes' derived Max Health and Max Mana count; its gear is not worn here. The
## caller disposes it. Null without the member's archetype, its block or a config.
static func member_stats(member: CompanionRecord, guild: GuildConfig, game: GameConfig) -> StatsComponent:
	var def := guild.archetype(member.archetype_id) if guild != null and member != null else null
	if def == null or def.base_stats == null or game == null:
		return null
	var stats := StatsComponent.new()
	stats.build_from(def.base_stats, game)
	HeroRules.add_race(stats, HeroRules.race_of(game, member.body_id))
	var growth := maxi(0, member.level - 1)
	var member_trait := MemberBuilder.trait_of(guild, member)
	var bases := [[game.stat_max_health, def.hp_per_level * growth], [game.stat_max_mana, def.mp_per_level * growth],
		[game.stat_strength, float(member.strength)], [game.stat_dexterity, float(member.dexterity)],
		[game.stat_intellect, float(member.intellect)], [game.stat_willpower, float(member.willpower)],
		[game.stat_vitality, float(member.vitality)]]
	if member_trait != null:
		bases.append([game.stat_max_health, member_trait.max_hp_bonus])
		bases.append([game.stat_attack, member_trait.attack_bonus])
	for pair: Array in bases:
		var stat_def: StatDef = pair[0]
		if stat_def != null and not is_zero_approx(float(pair[1])):
			stats.stat(stat_def).base_value += float(pair[1])
	return stats


## What [param member_trait] does, in words (GU9): "wage and bench pay -20 %", "Attack +1", "+5 max HP", "sees 2 cells
## farther", "+10 % XP", "retreats only below 15 % HP", "drinks a potion at 50 % HP", "never Taunted", joined by ", ".
static func trait_effect(member_trait: TraitDef) -> String:
	if member_trait == null:
		return ""
	var parts := PackedStringArray()
	if member_trait.wage_percent != 100:
		parts.append("wage and bench pay %+d %%" % (member_trait.wage_percent - 100))
	if member_trait.attack_bonus != 0.0:
		parts.append("Attack %s" % UiFormat.signed(member_trait.attack_bonus))
	if member_trait.max_hp_bonus != 0.0:
		parts.append("%s max HP" % UiFormat.signed(member_trait.max_hp_bonus))
	if member_trait.vision_bonus > 0:
		parts.append("sees %d cells farther" % member_trait.vision_bonus)
	if member_trait.xp_percent != 100:
		parts.append("%+d %% XP" % (member_trait.xp_percent - 100))
	if member_trait.retreat_threshold >= 0.0:
		parts.append("retreats only below %d %% HP" % roundi(member_trait.retreat_threshold * 100.0))
	if member_trait.potion_threshold >= 0.0:
		parts.append("drinks a potion at %d %% HP" % roundi(member_trait.potion_threshold * 100.0))
	if member_trait.taunt_immune:
		parts.append("never Taunted")
	return ", ".join(parts)


## The trait chip of [param member_trait] (UI_DESIGN 13.5, GU9): {"text", "variation"}: a payroll trait (Frugal,
## Greedy) in BadgePractice, a gift (more XP, vision or HP) in BadgeOnline, any other in BadgeRandom; {} for none.
static func trait_chip(member_trait: TraitDef) -> Dictionary:
	if member_trait == null:
		return {}
	var variation := &"BadgeRandom"
	if member_trait.wage_percent != 100:
		variation = &"BadgePractice"
	elif member_trait.xp_percent > 100 or member_trait.vision_bonus > 0 or member_trait.max_hp_bonus > 0.0:
		variation = &"BadgeOnline"
	return {"text": member_trait.display_name.to_upper(), "variation": variation}


## The payroll panel's two lines of names: "Brannoc 40 · Maelis 34" (comes) and "Pip 5 · Grusk 5" (home).
static func names_line(quote: PayrollQuote, coming: bool) -> String:
	var parts := PackedStringArray()
	for line: Dictionary in quote.lines:
		if bool(line["comes"]) == coming:
			parts.append("%s %d" % [line["name"], int(line["amount"])])
	return UiFormat.SEPARATOR.join(parts)


# --- The guild hall (UI_DESIGN 18; DECISIONS HL) -------------------------------------------------------------------


## Addition (UI_DESIGN 18.2): a room card's two lines for [param profile] (the rule with this guild's numbers, then a
## muted line).
static func room_card(room: HallRoomDef, profile: PlayerProfile, shared: Dictionary, guild: GuildConfig,
		_rules: HallRules) -> PackedStringArray:
	if room == null:
		return PackedStringArray()
	match room.effect:
		HallRoomDef.Effect.KITCHEN:
			return PackedStringArray(["Every dungeon run starts with your bag topped up to %d %s." % [room.amount,
					_food(room)], "Bouts get none."])
		HallRoomDef.Effect.INFIRMARY:
			return PackedStringArray([_infirmary_line(room, profile, guild),
					"A wounded member also heals by sitting out a bout."])
		HallRoomDef.Effect.VAULT:
			var base := _stash_base()
			var note := "Built once for the whole save. It stays if the hero who built it dies."
			if GuildHall.is_built(profile, shared, room):
				note = "Built once for the whole save: every profile has it."
			return PackedStringArray(["The shared stash gains %d slots: %d » %d." % [room.amount, base,
					base + room.amount], note])
		HallRoomDef.Effect.YARD:
			var train := "Members at home who are learning train: %d%% of a level each run, up to %s's level." \
					% [room.amount, _hero(profile)]
			return PackedStringArray([train, "A level still raises the wage."])
	return PackedStringArray([room.description])


## Addition (UI_DESIGN 18.2): the room panel's "WHAT IT DOES" lines (the rule, then a muted line).
static func room_rule(room: HallRoomDef, profile: PlayerProfile, _rules: HallRules) -> PackedStringArray:
	if room == null:
		return PackedStringArray()
	match room.effect:
		HallRoomDef.Effect.KITCHEN:
			return PackedStringArray(["At the start of every dungeon run the kitchen tops your bag up to %d %s."
					% [room.amount, _food(room)], "Bouts get none. The bread is the run's: a saved leave keeps it, a "
					+ "death loses it."])
		HallRoomDef.Effect.INFIRMARY:
			var fee := "Recovery costs %s, rounded up. A wounded member also heals by sitting out a bout." \
					% _share(room.amount)
			return PackedStringArray([fee, "Without it, only a dungeon run sat out heals a wound."])
		HallRoomDef.Effect.VAULT:
			return PackedStringArray(["The shared stash gains %d slots, for every profile of this save." % room.amount,
					"It belongs to the save, so it stays if the hero who built it dies."])
		HallRoomDef.Effect.YARD:
			return PackedStringArray(["At each run's payday, every member at home who is learning, paid in full and "
					+ "below %s's level gains %d%% of a level in XP." % [_hero(profile), room.amount],
					"A level raises the member's wage and bench pay. Holding opts a member out."])
	return PackedStringArray([room.description])


## Addition (UI_DESIGN 18.2): a built room's card line: "BUILT SAT 21 NOV", or "BY BRAM · SHARED" for a shared room
## another profile built.
static func room_built_short(room: HallRoomDef, profile: PlayerProfile, shared: Dictionary) -> String:
	var builder := GuildHall.built_by(shared, room)
	if room != null and room.shared and not builder.is_empty() and (profile == null or builder != profile.name):
		return "BY %s · SHARED" % builder.to_upper()
	var day := _day(GuildHall.built_on(profile, shared, room))
	return ("BUILT %s" % day).to_upper() if not day.is_empty() else "BUILT"


## Addition (UI_DESIGN 18.2): a built room's panel line: "Built Mon 23 Nov.", or "Bram built it on Sun 18 Oct. It
## serves every profile."
static func room_built_long(room: HallRoomDef, profile: PlayerProfile, shared: Dictionary) -> String:
	var day := _day(GuildHall.built_on(profile, shared, room))
	var builder := GuildHall.built_by(shared, room)
	if room != null and room.shared and not builder.is_empty() and (profile == null or builder != profile.name):
		return ("%s built it on %s. It serves every profile." % [builder, day]) if not day.is_empty() \
				else "%s built it. It serves every profile." % builder
	return "Built %s." % day if not day.is_empty() else "Built."


## Addition (UI_DESIGN 18.2): the kitchen's line for today: what the bag holds and what the kitchen packs.
static func kitchen_today(room: HallRoomDef, profile: PlayerProfile) -> String:
	var held := bag_count(profile, room.item if room != null else null)
	var food := _food(room)
	if held <= 0:
		return "Your bag holds no %s: the kitchen packs %d each run." % [food, room.amount]
	if held >= room.amount:
		return "Your bag already holds %d %s: the kitchen packs none until you eat some." % [held, food]
	return "Your bag holds %d %s: the kitchen packs %d more each run." % [held, food, room.amount - held]


## Addition: how many of [param item] [param profile]'s bag holds.
static func bag_count(profile: PlayerProfile, item: ItemDef) -> int:
	if profile == null or item == null:
		return 0
	var total := 0
	for record: Dictionary in profile.bag:
		if str(record.get("item", "")) == String(item.id):
			total += int(record.get("count", 0))
	return total


## Addition (UI_DESIGN 18.2): the yard's forecast for its first trainee: "GRUSK: LEVEL 7 IN ABOUT 5 RUNS · BENCH 5 » 6".
static func yard_forecast(member: CompanionRecord, gain: int, curve: LevelCurve, guild: GuildConfig) -> String:
	if member == null or gain <= 0 or curve == null:
		return ""
	var missing := maxi(1, curve.xp_for_next(member.level) - member.xp)
	var runs := ceili(float(missing) / float(gain))
	return ("%s: level %d in about %s · bench %d » %d" % [member.name, member.level + 1,
			UiFormat.count_noun(runs, "run", "runs"), Payroll.bench_of(member, guild),
			Payroll.bench_at(member, member.level + 1, guild)]).to_upper()


## Addition (UI_DESIGN 18.4, DECISIONS HL18): party select's yard line: "THE YARD TRAINS GRUSK AT HOME" ("" for no
## one).
static func yard_line(plan: Array[Dictionary]) -> String:
	var names := PackedStringArray()
	for entry: Dictionary in plan:
		names.append(str(entry.get("name", "")))
	if names.is_empty():
		return ""
	return ("The yard trains %s at home" % and_list(names)).to_upper()


## Addition (DECISIONS HL18): the run summary's line of a yard entry: "At home: Grusk trained in the yard (+50 XP)."
## (", level 7" when it levelled).
static func trained_line(entry: Dictionary) -> String:
	var level := ""
	if int(entry.get("level_after", 0)) > int(entry.get("level_before", 0)):
		level = ", level %d" % int(entry.get("level_after", 0))
	return "At home: %s trained in the yard (+%d XP%s)." % [str(entry.get("name", "")), int(entry.get("xp", 0)), level]


## Addition (UI_DESIGN 18.1): the toast of a built room: "The training yard is built. (-400)".
static func built_toast(room: HallRoomDef) -> String:
	return "The %s is built. (-%d)" % [GuildHall.room_label(room), maxi(0, room.cost) if room != null else 0]


## Addition (UI_DESIGN 18.3): the build dialog's lines for [param room], each [code]{text, tone}[/code].
static func build_lines(room: HallRoomDef, profile: PlayerProfile, guild: GuildConfig) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gold := profile.gold if profile != null else 0
	var cost := maxi(0, room.cost)
	out.append({"text": "It costs %d once (treasury %d » %d). It adds no upkeep." % [cost, gold, gold - cost],
		"tone": &""})
	match room.effect:
		HallRoomDef.Effect.KITCHEN:
			out.append({"text": "From the next run, every dungeon run starts with your bag topped up to %d %s."
					% [room.amount, _food(room)], "tone": &""})
			out.append({"text": kitchen_today(room, profile), "tone": &""})
		HallRoomDef.Effect.INFIRMARY:
			out.append({"text": "From now on recovery costs %s, and a wounded member heals by sitting out a bout."
					% _share(room.amount), "tone": &""})
			out.append({"text": _infirmary_today(room, profile, guild), "tone": &""})
		HallRoomDef.Effect.VAULT:
			var base := _stash_base()
			out.append({"text": "The shared stash grows from %d to %d slots, for every profile of this save."
					% [base, base + room.amount], "tone": &""})
		HallRoomDef.Effect.YARD:
			out.append({"text": "From the next payday, members at home who are learning and below %s's level train: "
					% _hero(profile) + "%d%% of a level each run." % room.amount, "tone": &""})
			out.append({"text": _yard_today(room, profile, guild), "tone": &""})
	var note := "A room is never sold back."
	if room.shared:
		note += " It serves every profile of this save."
	out.append({"text": note, "tone": MenuText.TONE_MUTED})
	return out


## "Grusk, Pip and Orrin".
static func and_list(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]


static func _infirmary_line(room: HallRoomDef, profile: PlayerProfile, guild: GuildConfig) -> String:
	var wounded := _first_wounded(profile)
	if wounded == null:
		return "Recovery costs %s, rounded up." % _share(room.amount)
	return "Recovery costs %s: %s's %d » %d." % [_share(room.amount), wounded.name,
			Payroll.recovery_fee(wounded, guild), Payroll.recovery_fee(wounded, guild, room.amount)]


static func _infirmary_today(room: HallRoomDef, profile: PlayerProfile, guild: GuildConfig) -> String:
	var wounded := _first_wounded(profile)
	if wounded == null:
		return "Nobody is wounded today."
	return "Today: %s's recovery %d » %d." % [wounded.name, Payroll.recovery_fee(wounded, guild),
			Payroll.recovery_fee(wounded, guild, room.amount)]


static func _yard_today(room: HallRoomDef, profile: PlayerProfile, guild: GuildConfig) -> String:
	if profile == null or profile.companions.is_empty():
		return "Your guild has no members yet."
	var curve := DB.config.progression.level_curve if DB.config != null and DB.config.progression != null else null
	var trainees := PackedStringArray()
	var others := PackedStringArray()
	for member: CompanionRecord in profile.companions:
		if member == null or profile.party_last.has(member.uid):
			continue
		var gain := GuildHall.yard_gain(member, room, curve, profile, guild)
		if Payroll.leaves_at_payday(member, guild):
			others.append("%s leaves at the payday" % member.name)
		elif member.is_wounded():
			others.append("%s is wounded" % member.name)
		elif not member.is_learning():
			others.append("%s holds" % member.name)
		elif gain <= 0:
			others.append("%s is at %s's level" % [member.name, _hero(profile)])
		else:
			trainees.append("%s (+%d XP a run)" % [member.name, gain])
	if trainees.is_empty() and others.is_empty():
		return "Everyone came on the last run: nobody is at home to train."
	var text := "Today: %s." % (and_list(trainees) if not trainees.is_empty() else "nobody would train")
	if not others.is_empty():
		text += " %s." % "; ".join(others)
	return text


static func _first_wounded(profile: PlayerProfile) -> CompanionRecord:
	if profile == null:
		return null
	for member: CompanionRecord in profile.companions:
		if member != null and member.is_wounded():
			return member
	return null


static func _share(percent: int) -> String:
	return "half" if percent == 50 else "%d%% of its fee" % percent


static func _food(room: HallRoomDef) -> String:
	return room.item.display_name if room != null and room.item != null else "food"


static func _hero(profile: PlayerProfile) -> String:
	return profile.name if profile != null and not profile.name.is_empty() else "your hero"


static func _stash_base() -> int:
	return DB.config.limits.stash_slots if DB.config != null and DB.config.limits != null else 50


static func _day(date_text: String) -> String:
	var key := date_text.replace("-", "")
	if key.length() != 8 or not key.is_valid_int() or not MarketCalendar.is_valid(key.to_int()):
		return ""
	return MarketCalendar.short_text(key.to_int())


# --- pets (UI_DESIGN 24) -------------------------------------------------------------------------------------------


## Addition (UI_DESIGN 24.3): the level-1 max HP of [param species] (its template's stat block); 0 without one.
static func pet_max_hp(species: PetSpeciesDef) -> float:
	if species == null or species.template == null or species.template.stat_block == null:
		return 0.0
	var block := species.template.stat_block
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == block.max_health_stat:
			return entry.value
	return 0.0


## Addition (UI_DESIGN 24.3): a pet card's numbers, "HP 18 · Attack +2 · Bite". Amended (milestone 22 step 6, DECISIONS
## LV28): under level rules "HP 23 · hits 8 · Bite", the minion budget at its level ([method pet_hp], [method pet_hit]).
static func pet_numbers(pet: PetRecord, species: PetSpeciesDef) -> String:
	if pet == null or species == null:
		return ""
	if _pet_levels() != null:
		var basic := species.template.basic_skill if species.template != null else null
		return "HP %d · hits %d · %s" % [pet_hp(pet, species), pet_hit(pet, species),
				basic.display_name if basic != null else "-"]
	var growth := maxi(0, pet.level - 1)
	var skill := species.template.basic_skill if species.template != null else null
	return "HP %d · Attack +%d · %s" % [roundi(pet_max_hp(species) + species.hp_per_level * growth),
			roundi(species.attack_per_level * growth), skill.display_name if skill != null else "-"]


## Addition (UI_DESIGN 24.3): a pet card's record, "4 RUNS · 11 KILLS" (+ " · 1 FALL").
static func pet_record_line(pet: PetRecord) -> String:
	if pet == null:
		return ""
	var runs := int(pet.record.get("runs", 0))
	var kills := int(pet.record.get("kills", 0))
	var falls := int(pet.record.get("falls", 0))
	var text := "%d RUN%s · %d KILL%s" % [runs, "" if runs == 1 else "S", kills, "" if kills == 1 else "S"]
	if falls > 0:
		text += " · %d FALL%s" % [falls, "" if falls == 1 else "S"]
	return text


## Addition (UI_DESIGN 24.3): what a level gives, "Gains half the XP a member gains. Each level: +4 HP, +1 Attack."
static func pet_growth_line(species: PetSpeciesDef) -> String:
	var rules := DB.config.pets if DB.config != null else null
	var share := "half" if rules == null or rules.xp_percent == 50 else "%d%% of" % rules.xp_percent
	if species == null:
		return "Gains %s the XP a member gains." % share
	if _pet_levels() != null:
		# Milestone 22 step 6 (DECISIONS LV28): up to its owner's level, a minion of its level.
		return "Gains %s the XP a member gains, up to your level; it fights as a minion of its level." % share
	return "Gains %s the XP a member gains. Each level: +%d HP, +%d Attack." % [share, roundi(species.hp_per_level),
			roundi(species.attack_per_level)]


## Addition (milestone 22 step 6, DECISIONS LV28): [param pet]'s Max Health in a run: under level rules the minion
## budget at its level (Levels.health_for with its form's shape), else its form's plus the kind's growth a level.
static func pet_hp(pet: PetRecord, species: PetSpeciesDef) -> int:
	if pet == null or species == null:
		return 0
	var rules := _pet_levels()
	if rules == null or species.template == null:
		return roundi(pet_max_hp(species) + species.hp_per_level * maxi(0, pet.level - 1))
	return Levels.health_for(maxi(1, pet.level), Enums.Rank.MINION, MonsterLevels.health_shape(species.template, rules),
			rules, DB.config)


## Addition (step 6, LV28): what [param pet]'s basic attack hits for under level rules (its first damage × the minion
## budget's damage factor at its level, before Armour and the level gap); its Attack bonus without them.
static func pet_hit(pet: PetRecord, species: PetSpeciesDef) -> int:
	if pet == null or species == null:
		return 0
	var rules := _pet_levels()
	if rules == null or species.template == null:
		return roundi(species.attack_per_level * maxi(0, pet.level - 1))
	var factor := Levels.damage_factor_for(maxi(1, pet.level), Enums.Rank.MINION,
			MonsterLevels.tier_hit(species.template, rules), rules, DB.config)
	return roundi(maxf(0.0, CombatFormulas.first_damage_base(species.template.basic_skill)) * factor)


# The level rules pets read (null without them: the per-level growth).
static func _pet_levels() -> LevelRules:
	return DB.config.levels if DB.config != null else null


## Addition (UI_DESIGN 24.3): "Giant Rat · tamed Thu 26 Nov 2026, Basic Ruins, floor 1" (the date or the place left
## out when the record lacks them).
static func pet_tamed_line(pet: PetRecord, rules: PetRules) -> String:
	if pet == null:
		return ""
	var kind := PetOps.species_name(rules, pet.species_id)
	var when := MenuText.date_text_long(str(pet.record.get("tamed_on", "")))
	var where := str(pet.record.get("tamed_in", ""))
	var parts := PackedStringArray()
	if not when.is_empty():
		parts.append(when)
	if not where.is_empty():
		parts.append(where)
	return kind if parts.is_empty() else "%s · tamed %s" % [kind, ", ".join(parts)]


## Addition (UI_DESIGN 24.2): party select's pet line, "PET NIBBLES · RAT 3" (the kind's last word).
static func pet_card_line(pet: PetRecord, rules: PetRules) -> String:
	if pet == null:
		return "NO PET"
	var kind := PetOps.species_name(rules, pet.species_id)
	var words := kind.split(" ")
	return ("PET %s · %s %d" % [pet.name, words[words.size() - 1], pet.level]).to_upper()


## Addition (UI_DESIGN 24.2): the payroll box's meal line, "Meal · Nibbles eats 1 Stale Bread (4 in your bag)" or
## "Meal · the kitchen feeds Nibbles"; "" without a pet or a meal.
static func meal_line(profile: PlayerProfile, pet: PetRecord, rules: PetRules, hall: HallRules) -> String:
	if profile == null or pet == null or rules == null:
		return ""
	match PetOps.meal_source(profile, rules, hall):
		PetOps.MEAL_KITCHEN:
			return "Meal · the kitchen feeds %s" % pet.name
		PetOps.MEAL_BAG:
			var count := 0
			for entry: Dictionary in profile.bag:
				if rules.is_food(StringName(str(entry.get("item", "")))):
					count += int(entry.get("count", 0))
			return "Meal · %s eats 1 %s (%d in your bag)" % [pet.name, rules.food_name(), count]
	return ""
