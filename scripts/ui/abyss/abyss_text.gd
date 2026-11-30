class_name AbyssText
extends RefCounted
## The Abyss's wording (UI_DESIGN 17.1-17.6; DECISIONS AB), in one place so the main menu's chip, the Abyss screen,
## party select's line, the HUD's rows and banner, the descend prompt, the leave dialog and the summary say the same
## thing. Never instantiated.

## The Abyss's icon (the main menu's button and the screen's header).
const ICON_PATH := "res://assets/dcss/dungeon/gateways/enter_abyss.png"
## The ABYSS chip's variation (UI_DESIGN 17.1).
const CHIP := &"BadgeAbyss"
## The leave dialog's title in the Abyss (UI_DESIGN 17.5).
const LEAVE_TITLE := "Leave the Abyss?"
## The screen's subtitle.
const SUBTITLE := "Endless floors, each harder than the last. Leave by the exit door on any floor."
## The ladder's note under its rows (UI_DESIGN 17.3.2).
const LADDER_NOTE := "A landing restores health and mana. Its purse comes every descent; its bounty once, at a " \
		+ "saved leave."
## The depth table's note (UI_DESIGN 17.3.3).
const DEPTH_NOTE := "One more enemy every 2 floors · a kind joins when its threat fits · from floor 6 the weakest " \
		+ "leave · no end"
## Addition (DECISIONS CU67): a depth row's cell when no kind joins there.
const NO_NEW_KINDS := "none new"
## Addition (DECISIONS CU67): past this many kinds joining at once, a later row names two and counts the rest.
const LISTED_KINDS := 3
## Addition (2026-11-14, DECISIONS BL1): a boss floor's kinds cell: its lair holds the boss alone.
const BOSS_ALONE := "the boss alone"
## The rules card's lines (UI_DESIGN 17.3).
const RULE_LEAVE := "Leave from any floor: the purse, the loot, the XP and the bounties are saved."
const RULE_DEATH := "Die, and the descent is lost: only the record stays."
const RULE_DEATH_IRONMAN := "Die, and the descent is lost: only the record stays. On ironman, a death is a death."
## The payroll card's lines (UI_DESIGN 17.3.4).
const PAYROLL_NOTE := "Wages for the party, bench pay for the rest. The later paydays are owed and paid from the " \
		+ "treasury when the descent ends, even after a death."
const NO_ROSTER := "Your guild is empty: a descent costs nothing to enter."
## Party select's payroll box note (UI_DESIGN 17.4).
const PARTY_NOTE := "Pays floors 1 to 5. Each 5 floors deeper is another payday, paid when the descent ends."
## The floors the depth table shows.
const DEPTH_ROWS: Array[int] = [1, 5, 10, 15, 20]
## Addition (milestone 22 step 6, UI_DESIGN 34.10): with the Abyss's ladder the depth table shows floor 1, the landings
## 5, 10 and 15 and the boss floors 9 and 14 before them (floor 9's band then 45 to 48, the boss 50; floor 14's 62).
const BAND_ROWS: Array[int] = [1, 5, 9, 10, 14, 15]
## Addition (step 6): the depth table's note with the ladder.
const BAND_NOTE := "A boss before each landing · no end"
## Addition (step 6): a deep row's kinds cell when every kind there is raised past its range (LV26).
const RAISED_KINDS := "the deepest, raised"


## The main menu's chip (UI_DESIGN 17.2, AB15): {text, variation}; "" before the first descent.
static func menu_chip(profile: PlayerProfile, rules: AbyssRules) -> Dictionary:
	if profile == null or rules == null or AbyssState.deepest(profile) <= 0:
		return {"text": "", "variation": &""}
	if AbyssState.waiting_bounty(profile, rules) > 0:
		return {"text": "Bounty waits", "variation": &"BadgePractice"}
	return {"text": "Record %d" % AbyssState.deepest(profile), "variation": CHIP}


## The ladder's rows (UI_DESIGN 17.3.2): the paid landings (at most two, the deepest), then the next ones, five rows
## in all; each {floor, purse, bounty, state} with the state &"paid", &"waiting", &"next" or &"".
static func ladder(profile: PlayerProfile, rules: AbyssRules, count: int = 5) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rules == null or rules.landing_every <= 0:
		return out
	var paid := AbyssState.paid_to(profile)
	var deepest := AbyssState.deepest(profile)
	var first := maxi(rules.landing_every, paid - rules.landing_every)
	var next_marked := false
	var landing := first
	while out.size() < count:
		var state := &""
		if landing <= paid:
			state = &"paid"
		elif landing <= deepest:
			state = &"waiting"
		elif not next_marked:
			state = &"next"
			next_marked = true
		# Milestone 22 step 6 (DECISIONS LV5, AB6 as amended): the landing's purse grows with its band.
		out.append({"floor": landing, "purse": landing_purse(rules, landing), "bounty": rules.bounty_of(landing),
			"state": state})
		landing += rules.landing_every
	return out


## A ladder state's chip: {text, variation}.
static func state_chip(state: StringName) -> Dictionary:
	match state:
		&"paid":
			return {"text": "Paid", "variation": &"BadgeOnline"}
		&"waiting":
			return {"text": "Waiting", "variation": &"BadgePractice"}
		&"next":
			return {"text": "Next", "variation": &"BadgeRandom"}
	return {"text": "", "variation": &""}


## The depth table's row of floor [param floor_number]: [floor, enemies, new kinds, health, attack] as texts.
static func depth_row(rules: AbyssRules, floor_number: int, previous: int, kinds: Array[EntityTemplate]) \
		-> PackedStringArray:
	var d := rules.depth(floor_number)
	var before := rules.depth(previous) if previous > 0 else null
	# DECISIONS CU69: a kind joins where it fits and a biome of the floor's lists holds it (the deep biomes start deep).
	var here := _set_of(rules.kinds_at(floor_number))
	var there := _set_of(rules.kinds_at(previous)) if previous > 0 else {}
	var opened := PackedStringArray()
	for template: EntityTemplate in kinds:
		var now := d.fits(template) and here.has(template)
		var earlier := before != null and before.fits(template) and there.has(template)
		if now and not earlier:
			opened.append(template.display_name)
	var new_kinds := NO_NEW_KINDS if opened.is_empty() else ", ".join(_shortened(opened, before == null))
	return PackedStringArray([str(floor_number), "%d-%d" % [d.min_enemies, d.max_enemies], new_kinds,
		"+%d%%" % d.hp_percent, "+%d%%" % d.attack_percent])


# The kinds of [param templates] as a set (template -> true).
static func _set_of(templates: Array[EntityTemplate]) -> Dictionary:
	var out: Dictionary = {}
	for template: EntityTemplate in templates:
		out[template] = true
	return out


## The record card's date line: "Set Sun 22 Nov 2026", or "" without one.
static func record_date(profile: PlayerProfile) -> String:
	var day := MenuText.date_text_long(AbyssState.deepest_on(profile))
	return "Set %s" % day if not day.is_empty() else ""


## The HUD's mode text (UI_DESIGN 17.5) on [param shown_floor] (the replayed floor; 0 = the run's): "record 9", or
## "record 13 · new" once the descent beats the record it started with; "first descent" for a profile's first.
static func hud_record(run: RunSession, shown_floor: int = 0) -> String:
	var here := shown_floor if shown_floor > 0 else run.floor_number()
	if run.record_before <= 0:
		return "first descent"
	if here > run.record_before:
		return "record %d · new" % here
	return "record %d" % run.record_before


## The floor banner's goal line on floor [param floor_number] (UI_DESIGN 17.5). Amended (milestone 22 step 6, UI_DESIGN
## 34.10): with the Abyss's ladder a floor names its monsters' levels ("Monsters of levels 29 to 33. Next landing: floor
## 10.") and a boss floor its boss ("The boss waits in the largest room; the stairs lead on. Next landing: floor 15."),
## in place of the depth's percent; a landing's purse grows with its band.
static func banner_goal(rules: AbyssRules, floor_number: int) -> String:
	var d := rules.depth(floor_number)
	if d.landing:
		return "+%d in your purse. Health and mana restored." % landing_purse(rules, floor_number)
	if floor_number <= 1:
		return "Find the stairs down (>). The door beside you is the exit (<)."
	var game := DB.config
	var band := AbyssOps.band_of(game, floor_number)
	if band != FloorBands.NONE:
		if Bosses.abyss_boss_level(game, floor_number) > 0:
			return "The boss waits in the largest room; the stairs lead on. Next landing: floor %d." % \
					rules.next_landing(floor_number)
		return "Monsters of %s. Next landing: floor %d." % [FloorBands.words(band), rules.next_landing(floor_number)]
	return "Enemies +%d%% health, +%d%% attack. Next landing: floor %d." % [d.hp_percent, d.attack_percent,
		rules.next_landing(floor_number)]


## Addition (milestone 22 step 6, DECISIONS LV5, AB6 as amended): the purse a landing on [param floor_number] pays
## (AbyssOps.landing_purse with the content's level rules: grown with its band; 10 × the floor without them).
static func landing_purse(rules: AbyssRules, floor_number: int) -> int:
	return AbyssOps.landing_purse(rules, floor_number, DB.config)


## Addition (step 6, UI_DESIGN 34.10): the depth table's row of floor [param floor_number] with the Abyss's ladder:
## [floor, levels, enemies, new kinds] as texts: "Lv 29–33" or, on a boss floor, "BOSS · Lv 62" (amended 2026-11-14,
## DECISIONS BL1: one enemy, [constant BOSS_ALONE] in the kinds cell); the kinds of the floor's biome lists ([param kinds], AbyssRules.kinds_at) whose range meets its band and
## did not meet [param previous]'s; [constant RAISED_KINDS] when none meets it (LV26). Empty without the ladder.
static func band_row(rules: AbyssRules, floor_number: int, previous: int, kinds: Array[EntityTemplate]) \
		-> PackedStringArray:
	var game := DB.config
	var band := AbyssOps.band_of(game, floor_number)
	if rules == null or band == FloorBands.NONE:
		return PackedStringArray()
	var d := rules.depth(floor_number)
	var boss := Bosses.abyss_boss_level(game, floor_number)
	var levels := "BOSS · Lv %d" % boss if boss > 0 else "Lv %s" % FloorBands.range_text(band)
	var before := AbyssOps.band_of(game, previous) if previous > 0 else FloorBands.NONE
	var here := _set_of(rules.kinds_at(floor_number))
	var there := _set_of(rules.kinds_at(previous)) if previous > 0 else {}
	var opened := PackedStringArray()
	var any := false
	for template: EntityTemplate in kinds:
		if not here.has(template) or not Levels.fits(template, band):
			continue
		any = true
		var earlier := before != FloorBands.NONE and there.has(template) and Levels.fits(template, before)
		if not earlier:
			opened.append(template.display_name)
	var new_kinds := NO_NEW_KINDS if opened.is_empty() else ", ".join(_shortened(opened, previous <= 0))
	if not any:
		new_kinds = RAISED_KINDS
	var enemies := "%d-%d" % [d.min_enemies, d.max_enemies]
	if boss > 0:
		# DECISIONS BL1 (2026-11-14): a boss floor is the boss's lair, with the boss alone.
		enemies = "1"
		new_kinds = BOSS_ALONE
	return PackedStringArray([str(floor_number), levels, enemies, new_kinds])


## The descend prompt's lines for [param payday] (UI_DESIGN 17.5): the stretch line, the wages and bench lines, the
## owed line, the note; [param owed] is what is owed before this payday.
static func payday_lines(payday: Dictionary, owed: int, rules: AbyssRules) -> PackedStringArray:
	var out := PackedStringArray()
	var total := int(payday.get("total", 0))
	var next := int(payday.get("floor", 0))
	out.append("A new stretch begins: another payday, %d, paid from the treasury when the descent ends." % total)
	var wages := PackedStringArray()
	var bench := PackedStringArray()
	for line: Dictionary in payday.get("lines", []):
		if bool(line.get("wage", false)):
			wages.append("%s %d" % [str(line.get("name", "")), int(line.get("amount", 0))])
		else:
			bench.append(str(line.get("name", "")))
	if not wages.is_empty():
		var sum := " (%d)" % int(payday.get("wages", 0)) if wages.size() > 1 else ""
		out.append("Wages: %s%s." % [", ".join(wages), sum])
	if not bench.is_empty():
		out.append("Bench pay: %s (%d)." % [", ".join(bench), int(payday.get("bench", 0))])
	out.append("Owed so far: %d » %d." % [owed, owed + total])
	var landing := rules.next_landing(next) if rules != null else 0
	out.append("Floors %d to %d lie below. The next landing is floor %d. Health and mana do not refill until then."
			% [next, next + maxi(1, rules.stretch_floors if rules != null else 5) - 1, landing])
	return out


## The leave dialog's Abyss lines (UI_DESIGN 17.5) for [param info]: {text, tone}.
static func leave_lines(info: LeaveInfo) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kept := "the purse (%d)" % info.purse
	if info.bounty_gold > 0:
		var floors := PackedStringArray()
		for landing: int in info.bounty_floors:
			floors.append(str(landing))
		kept += " and the bount%s of floor%s %s (%d)" % ["ies" if floors.size() > 1 else "y",
			"s" if floors.size() > 1 else "", " and ".join(floors), info.bounty_gold]
	out.append({"text": "You leave from floor %d. Your progress will be saved: %s." % [info.floor_number, kept],
		"tone": &"success"})
	return out


## The leave dialog's owed line, "" when nothing is owed.
static func owed_line(info: LeaveInfo) -> String:
	if info.paydays_owed <= 0:
		return ""
	return "The paydays owed (%d) are paid from the treasury." % info.paydays_owed


## The summary's descent lines (UI_DESIGN 17.6) for [param result]: {text, variation}.
static func summary_lines(result: RunResult) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if result.abyss_new_record:
		var was := " (was %d)" % result.abyss_record_before if result.abyss_record_before > 0 else ""
		out.append({"text": "A new record: floor %d%s." % [result.abyss_deepest, was], "variation": &"SuccessLabel"})
	if result.bounty_gold > 0:
		var paid := PackedStringArray()
		for landing: int in result.bounty_floors:
			paid.append(str(landing))
		out.append({"text": "Bount%s of floor%s %s: +%d into the treasury." % ["ies" if paid.size() > 1 else "y",
			"s" if paid.size() > 1 else "", " and ".join(paid), result.bounty_gold], "variation": &"SuccessLabel"})
	if not result.paydays.is_empty():
		out.append({"text": "%s owed (%d), paid from the treasury: %d." % [UiFormat.count_noun(result.paydays.size(),
			"later payday"), result.paydays_owed, result.paydays_paid], "variation": &"WarningLabel"})
	if not result.paydays_short.is_empty():
		out.append({"text": "The treasury could not pay every payday: %s %s owed a run." % [
			" and ".join(result.paydays_short), "is" if result.paydays_short.size() == 1 else "are"],
			"variation": &"WarningLabel"})
	if not result.saved and not result.profile_deleted:
		out.append({"text": "Nothing of the descent is kept, but floor %d counts toward the record."
			% result.abyss_deepest, "variation": &"MutedLabel"})
	# The landings last: the card shows the first four lines (UI_DESIGN 17.6).
	if not result.abyss_landings.is_empty():
		var floors := PackedStringArray()
		for landing: int in result.abyss_landings:
			floors.append(str(landing))
		var landed := "Landing%s: floor%s %s" % ["s" if floors.size() > 1 else "", "s" if floors.size() > 1 else "",
			" and ".join(floors)]
		if result.saved:
			out.append({"text": "%s (+%d in the purse)." % [landed, result.landing_gold], "variation": &"BodyLabel"})
		else:
			out.append({"text": "%s: the purse is lost." % landed, "variation": &"MutedLabel"})
	return out


## The summary's first row: "13 · new record" or "7 · record 13".
static func deepest_value(result: RunResult) -> String:
	if result.abyss_new_record:
		return "%d · new record" % result.abyss_deepest
	return "%d · record %d" % [result.abyss_deepest, maxi(result.abyss_record_before, result.abyss_deepest)]


# The opened kinds' names: on floor 1 (many) "rats to wraiths" style, the first and last of the list; on a later row
# past [constant LISTED_KINDS] the first two and a count ("Ogre, Cyclops and 40 more", CU67); else the names.
static func _shortened(names: PackedStringArray, first_row: bool) -> PackedStringArray:
	if first_row and names.size() > 2:
		return PackedStringArray(["%s to %s" % [names[0], names[names.size() - 1]]])
	if names.size() > LISTED_KINDS:
		return PackedStringArray(["%s, %s and %d more" % [names[0], names[1], names.size() - 2]])
	return names
