class_name MenuText
extends RefCounted
## The menu's shared words and small rules (UI_DESIGN 4.2-4.5, 4.20; DECISIONS S2, S6), so the home card, the profile
## cards, the rename and delete dialogs, character creation and the run summary never word a thing twice: dates as the
## menus print them ("Fri 23 Oct 2026", "22 Oct 2026"), a character's level and body line and its dailies line, the
## character order (last played first), today's daily ids and completion, the live name feedback of creation and
## rename, and the stats a loadout gives with its starting kit worn. Pure functions of their arguments (the save rules
## come in as a Callable, normally SaveManager.check_name). Never instantiated.

## Month abbreviations, January first.
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## Weekday abbreviations in Time's order (0 = Sunday).
const WEEKDAYS: Array[String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
## The creation screen's line for an empty name field (UI_DESIGN 4.5, text_muted: not an error yet).
const NAME_EMPTY := "Choose a name (1 to 20 characters)"
## The creation screen's line for a valid name (UI_DESIGN 4.5, success).
const NAME_AVAILABLE := "Name available"
## Tone of a neutral hint line (MutedLabel).
const TONE_MUTED := &"muted"
## Tone of an error line (DangerLabel).
const TONE_DANGER := &"danger"
## Tone of a confirmation line (SuccessLabel).
const TONE_SUCCESS := &"success"
## Tone of a caution line (WarningLabel).
const TONE_WARNING := &"warning"
## Tone of plain text (BodyLabel).
const TONE_TEXT := &""


## "Fri 23 Oct 2026" for a date dictionary with year, month and day (TimeService's); "" for an invalid date.
static func date_long(date: Dictionary) -> String:
	if not is_valid_date(date):
		return ""
	return "%s %s" % [WEEKDAYS[weekday_of(date)], date_short(date)]


## "23 Oct 2026" for a date dictionary with year, month and day; "" for an invalid date.
static func date_short(date: Dictionary) -> String:
	if not is_valid_date(date):
		return ""
	return "%d %s %d" % [int(date["day"]), MONTHS[int(date["month"]) - 1], int(date["year"])]


## [method date_short] of a [code]"YYYY-MM-DD"[/code] text (a RunResult's or a record's date); "" when it is not one.
static func date_text_short(text: String) -> String:
	return date_short(parse_date_text(text))


## [method date_long] of a [code]"YYYY-MM-DD"[/code] text; "" when it is not one.
static func date_text_long(text: String) -> String:
	return date_long(parse_date_text(text))


## {year, month, day} of a [code]"YYYY-MM-DD"[/code] text, or {} when it is not a valid date.
static func parse_date_text(text: String) -> Dictionary:
	var parts := text.strip_edges().split("-")
	if parts.size() != 3:
		return {}
	for part: String in parts:
		if not part.is_valid_int():
			return {}
	var date := {"year": parts[0].to_int(), "month": parts[1].to_int(), "day": parts[2].to_int()}
	return date if is_valid_date(date) else {}


## Whether [param date] holds a real calendar day (year 1970 or later).
static func is_valid_date(date: Dictionary) -> bool:
	if not (date.has("year") and date.has("month") and date.has("day")):
		return false
	var y := int(date["year"])
	var m := int(date["month"])
	var d := int(date["day"])
	if y < 1970 or m < 1 or m > 12 or d < 1:
		return false
	var days := 31
	if m == 2:
		days = 29 if (y % 4 == 0 and y % 100 != 0) or y % 400 == 0 else 28
	elif [4, 6, 9, 11].has(m):
		days = 30
	return d <= days


## The weekday of a valid [param date] (0 = Sunday, as Time gives it).
static func weekday_of(date: Dictionary) -> int:
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(date["year"]), "month": int(date["month"]),
			"day": int(date["day"]), "hour": 12, "minute": 0, "second": 0})
	return int(Time.get_datetime_dict_from_unix_time(unix).get("weekday", 0))


## Whether two date dictionaries name the same day.
static func same_day(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("year", 0)) == int(b.get("year", 0)) and int(a.get("month", 0)) == int(b.get("month", 0)) \
			and int(a.get("day", 0)) == int(b.get("day", 0))


## The body a profile shows: its BodyDef, or the game's first body for an unknown id (as DollView draws it).
static func body_of(profile: PlayerProfile, game: GameConfig) -> BodyDef:
	if game == null:
		return null
	var body: BodyDef = null
	if profile != null:
		body = game.find_body(StringName(profile.body_id))
	if body == null and not game.bodies.is_empty():
		body = game.bodies[0]
	return body


## "Level 7 · Human (female)" (UI_DESIGN 4.2, 4.4).
static func level_line(profile: PlayerProfile, game: GameConfig) -> String:
	if profile == null:
		return ""
	var body := body_of(profile, game)
	var body_name := body.display_name if body != null and not body.display_name.is_empty() else "Unknown body"
	return UiFormat.join(PackedStringArray(["Level %d" % profile.level, body_name]))


## "3 dailies · last 22 Oct 2026", "1 daily · last 22 Oct 2026" or "No daily completed yet", from the play record
## (every saved daily leave counts once, online or offline: SaveManager.record_run).
static func dailies_line(profile: PlayerProfile) -> String:
	if profile == null:
		return ""
	var count := int(profile.record.get("dailies_completed", 0))
	if count <= 0:
		return "No daily completed yet"
	var text := UiFormat.count_noun(count, "daily", "dailies")
	var last := date_text_short(str(profile.record.get("last_daily", "")))
	return text if last.is_empty() else UiFormat.join(PackedStringArray([text, "last " + last]))


## The order key of a character: when it last finished a run (UTC unix seconds), or, never played, when it was
## created (DECISIONS: cards are sorted by record.last_played, falling back to the creation date).
static func sort_key(profile: PlayerProfile) -> int:
	var played := int(profile.record.get("last_played", 0))
	if played > 0:
		return played
	var created := parse_date_text(profile.created)
	if created.is_empty():
		return 0
	return Time.get_unix_time_from_datetime_dict({"year": created["year"], "month": created["month"],
			"day": created["day"], "hour": 0, "minute": 0, "second": 0})


## [param profiles] newest first by [method sort_key], ties by name (case-insensitive), a new array.
static func sorted_profiles(profiles: Array[PlayerProfile]) -> Array[PlayerProfile]:
	var out: Array[PlayerProfile] = profiles.duplicate()
	out.sort_custom(_newer_first)
	return out


## The visited-gate id of the daily of [param date] on [param config_id] (DungeonId: offline dailies have their own
## id, DECISIONS S6).
static func daily_id(config_id: StringName, date: Dictionary, from_network: bool) -> String:
	return DungeonId.make(String(config_id), DailySeed.from_dict(date), not from_network)


## Whether [param profile] completed the daily of [param date] with this network state (online or offline).
static func daily_done(profile: PlayerProfile, config_id: StringName, date: Dictionary, from_network: bool) -> bool:
	return profile != null and profile.has_visited(daily_id(config_id, date, from_network))


## Whether [param profile] completed the daily of [param date] online or offline (the TODAY: DONE badge, 4.4).
static func daily_done_any(profile: PlayerProfile, config_id: StringName, date: Dictionary) -> bool:
	return daily_done(profile, config_id, date, true) or daily_done(profile, config_id, date, false)


## The live line of the creation screen's name field (UI_DESIGN 4.5): {ok, text, tone}. Empty → NAME_EMPTY (muted);
## refused by [param check] (SaveManager.check_name(name, ignore)) → its reason (danger); else NAME_AVAILABLE (success).
static func create_name_feedback(text: String, check: Callable) -> Dictionary:
	if SaveService.trim_name(text).is_empty():
		return {"ok": false, "text": NAME_EMPTY, "tone": TONE_MUTED}
	var reason := str(check.call(text, "")) if check.is_valid() else ""
	if not reason.is_empty():
		return {"ok": false, "text": reason, "tone": TONE_DANGER}
	return {"ok": true, "text": NAME_AVAILABLE, "tone": TONE_SUCCESS}


## The live line of the rename dialog (UI_DESIGN 4.4): {ok, text, tone}; the reason of [param check] (with
## [param old_name] ignored, so a character may keep its name) in danger, else nothing.
static func rename_name_feedback(text: String, old_name: String, check: Callable) -> Dictionary:
	var reason := str(check.call(text, old_name)) if check.is_valid() else ""
	if not reason.is_empty():
		return {"ok": false, "text": reason, "tone": TONE_DANGER}
	return {"ok": true, "text": "", "tone": TONE_TEXT}


## The live character counter of a name field: "4/20".
static func name_counter(text: String) -> String:
	return "%d/%d" % [text.length(), SaveService.NAME_MAX_LENGTH]


## The Label variation of a [param tone] (TONE_*).
static func tone_variation(tone: StringName) -> StringName:
	match tone:
		TONE_MUTED:
			return &"MutedLabel"
		TONE_DANGER:
			return &"DangerLabel"
		TONE_SUCCESS:
			return &"SuccessLabel"
		TONE_WARNING:
			return &"WarningLabel"
	return &"BodyLabel"


## The stats a new character of [param game] has with its starting kit worn (UI_DESIGN 4.5 and 29.2 preview: "HP 26 ·
## MP 21", "STR 6 · DEX 5.5 · INT 8"): {StatDef: value} for every stat of the base block, of the race of
## [param body_id] and the class [param hero_class] (DECISIONS AT17, AT18: their bonuses at level 1; null = the first
## offered class, the one SaveManager.create_profile grants when none is named) and of the kit's grants, computed by the
## core's own StatsComponent (so the numbers are the ones the run will show, the attributes' derived Max Health, Max
## Mana and Mana Regen included: DECISIONS AT4). Only the items the starting kit places in an equipment slot count.
static func kit_stats(game: GameConfig, body_id: String = "", hero_class: HeroClassDef = null) -> Dictionary:
	var values := {}
	if game == null or game.loadout == null or game.loadout.base_stats == null:
		return values
	hero_class = kit_class(game, hero_class)
	var race := HeroRules.race_of(game, body_id)
	var stats := StatsComponent.new()
	stats.build_from(game.loadout.base_stats, game)
	HeroRules.add_race(stats, race)
	HeroRules.add_class(stats, hero_class, 1, game)
	var seen: Array[StatDef] = []
	for entry: StatEntry in game.loadout.base_stats.stats:
		if entry != null and entry.stat != null and not seen.has(entry.stat):
			seen.append(entry.stat)
	if race != null:
		for entry: StatEntry in race.stats:
			if entry != null and entry.stat != null and not seen.has(entry.stat):
				seen.append(entry.stat)
	for item: ItemDef in kit_equipped_items(game, hero_class):
		for grant: StatGrant in item.equippable().stat_grants():
			stats.stat(grant.stat).add_modifier(StatModifier.new(grant.value, grant.mod_type, item))
			if not seen.has(grant.stat):
				seen.append(grant.stat)
	for stat_def: StatDef in seen:
		values[stat_def] = stats.value(stat_def)
	stats.dispose()
	return values


## The class the creation screen's kit shows: [param hero_class], else the first offered class (HeroRules.first_offered,
## what SaveManager.create_profile grants when none is named); null only in a config without classes.
static func kit_class(game: GameConfig, hero_class: HeroClassDef = null) -> HeroClassDef:
	if hero_class != null:
		return hero_class
	return HeroRules.first_offered(game)


## The starting items the kit of [param hero_class] equips (StartingKit placement), in slot order.
static func kit_equipped_items(game: GameConfig, hero_class: HeroClassDef = null) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	hero_class = kit_class(game, hero_class)
	for record: Dictionary in kit_profile(game, "", hero_class).equipment:
		var def := kit_item(game, StringName(str(record.get("item", ""))), hero_class)
		if def != null and def.equippable() != null:
			out.append(def)
	return out


## A scratch profile holding the starting kit of [param hero_class] (null = [method kit_class]'s) exactly as
## SaveManager.create_profile grants it (the kit card and the preview read where each item goes from it, so they always
## match the created character).
static func kit_profile(game: GameConfig, body_id: String = "", hero_class: HeroClassDef = null) -> PlayerProfile:
	var profile := PlayerProfile.create("", body_id, false, "")
	if game != null:
		hero_class = kit_class(game, hero_class)
		if hero_class != null:
			profile.hero_class = String(hero_class.id)
		StartingKit.grant(profile, game, hero_class)
	return profile


## The starting item of the kit of [param hero_class] (null = [method kit_class]'s) with [param item_id], or null.
static func kit_item(game: GameConfig, item_id: StringName, hero_class: HeroClassDef = null) -> ItemDef:
	if game == null:
		return null
	for item: ItemDef in HeroRules.kit_items(game, kit_class(game, hero_class)):
		if item != null and item.id == item_id:
			return item
	return null


## The starting skills of the kit of [param hero_class] (null = [method kit_class]'s).
static func kit_skills(game: GameConfig, hero_class: HeroClassDef = null) -> Array[SkillDef]:
	return HeroRules.kit_skills(game, kit_class(game, hero_class))


## "right hand", "left ring", "chest": an equipment slot key ([code]Enums.slot_key[/code]) in words (DECISIONS C4).
static func slot_words(slot_key: String) -> String:
	return slot_key.replace("_", " ")


static func _newer_first(a: PlayerProfile, b: PlayerProfile) -> bool:
	var ka := sort_key(a)
	var kb := sort_key(b)
	if ka != kb:
		return ka > kb
	return a.name.nocasecmp_to(b.name) < 0


## Addition (UI_DESIGN 29.2): the race line's first line: "Dwarf: VIT +3, STR +2, WIL +1, DEX -1" (the attribute
## bonuses in the race's order, by their short names); "Human: every attribute +1" when the five are alike; the name
## alone without bonuses; "" without a race.
static func race_line(race: RaceDef) -> String:
	if race == null:
		return ""
	var parts := PackedStringArray()
	var values := {}
	for entry: StatEntry in race.attributes:
		if entry != null and entry.stat != null and not is_zero_approx(entry.value):
			parts.append("%s %s" % [_short_name(entry.stat), Num.fmt_signed(entry.value, 1)])
			values[entry.value] = true
	if parts.is_empty():
		return race.display_name
	if parts.size() == 5 and values.size() == 1:
		return "%s: every attribute %s" % [race.display_name, Num.fmt_signed(float(values.keys()[0]), 1)]
	return "%s: %s" % [race.display_name, ", ".join(parts)]


## Addition (UI_DESIGN 29.2): the race line's second line, its specials: "Armour +1 · Poison resist 20%", "Evasion +3% ·
## Mana Regen +1/10 turns", "XP +10%" (the stats in the item lines' units, EquippableFacet.stat_value_text, then the
## resistances, then the XP bonus); "" without any.
static func race_specials(race: RaceDef) -> String:
	if race == null:
		return ""
	var parts := PackedStringArray()
	for entry: StatEntry in race.stats:
		if entry != null and entry.stat != null and not is_zero_approx(entry.value):
			parts.append("%s %s" % [entry.stat.display_name, EquippableFacet.stat_value_text(entry.stat, entry.value,
					true)])
	for entry: ResistanceEntry in race.resistances:
		if entry != null and entry.element != null and not is_zero_approx(entry.value):
			parts.append("%s resist %s%%" % [entry.element.display_name, Num.fmt(entry.value * 100.0, 1)])
	if not is_zero_approx(race.xp_bonus):
		parts.append("XP %s%%" % Num.fmt_signed(race.xp_bonus * 100.0, 1))
	return UiFormat.join(parts)


## Addition (UI_DESIGN 29.2): the class card's accent line: "STR +2 · VIT +3 · ATK +6 · +2.5 HP a level", "DEX +3 · VIT
## +2 · +1.5 HP, +0.5 MP a level" (the attribute bonuses in the class's order, then its other stats by their short names
## in the item lines' units (AT28), then its growth); "" for nothing.
static func class_line(hero_class: HeroClassDef) -> String:
	if hero_class == null:
		return ""
	var parts := PackedStringArray()
	for entry: StatEntry in hero_class.attributes:
		if entry != null and entry.stat != null and not is_zero_approx(entry.value):
			parts.append("%s %s" % [_short_name(entry.stat), Num.fmt_signed(entry.value, 1)])
	for entry: StatEntry in hero_class.stats:
		if entry != null and entry.stat != null and not is_zero_approx(entry.value):
			parts.append("%s %s" % [_short_name(entry.stat), EquippableFacet.stat_value_text(entry.stat, entry.value,
					true)])
	var growth := PackedStringArray()
	if not is_zero_approx(hero_class.hp_per_level):
		growth.append("%s HP" % Num.fmt_signed(hero_class.hp_per_level, 1))
	if not is_zero_approx(hero_class.mp_per_level):
		growth.append("%s MP" % Num.fmt_signed(hero_class.mp_per_level, 1))
	if not growth.is_empty():
		parts.append("%s a level" % ", ".join(growth))
	return UiFormat.join(parts)


## Addition (UI_DESIGN 29.2): the preview's attribute line after the race and the class: "STR 12 DEX 4 INT 5 WIL 6
## VIT 10" (single spaces: the 176-px card), from [method kit_stats]'s values.
static func attributes_line(game: GameConfig, values: Dictionary) -> String:
	var parts := PackedStringArray()
	if game == null:
		return ""
	for stat_def: StatDef in [game.stat_strength, game.stat_dexterity, game.stat_intellect, game.stat_willpower,
			game.stat_vitality]:
		if stat_def != null and values.has(stat_def):
			parts.append("%s %s" % [_short_name(stat_def), UiFormat.number(float(values[stat_def]))])
	return " ".join(parts)


static func _short_name(def: StatDef) -> String:
	return def.short_name if not def.short_name.is_empty() else def.display_name
