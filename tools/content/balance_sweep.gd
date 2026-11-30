extends Node
## The content update's balance sweep (roadmap milestone 16, step 8 slice 1; DECISIONS CU70): RunPlayBot plays many
## whole runs of the shipped content headless through RunSession alone (the core integration test's loop: no scene,
## no view, so a run takes a second or two), random runs (BE phase A2 removed DD's dailies and Abyss descents), for
## heroes of several levels,
## alone or with a party; and the Market is rolled for many days. It prints, per group, the deaths and where they
## happened, the floors reached, the rounds, the XP and gold a run brings, what killed the hero (by kind and tier), the
## finds and their values, the biomes and how deadly each is, and the Market's prices next to the
## gold a run brings home: the numbers the tables' bands are tuned by. It changes nothing; it is not a gate.
##
## Usage (through tools/dev/godot_locked.sh; a scene, since it needs the DB autoload):
##   godot --headless --path . res://tools/content/balance_sweep.tscn -- [--runs=N] [--levels=1,5,10]
##       [--classes=all|warrior,mage,..] [--bodies=body.human_f,..] [--plain-bot] [--party] [--market=DAYS] [--out=PATH]
## --runs: runs per class, body and level; --classes: the classes played (the part after "class."; "all" = the
## offered ones and the Adventurer; default the Adventurer, the kit of every hero made before milestone 17);
## --bodies: the bodies played, so their races (default [constant BODY]);
## --plain-bot: RunPlayBot as CU70 played it (random points, no class skills) instead of the class bot;
## --party: every hero brings a Guardian and a Cleric of its level; --out: one TSV row
## per run (write it outside the project). After the groups a SUMMARY table lists every group on one line. The last line
## reads "SWEEP DONE runs=.. time=..".
##
## A hero of level L is its class's starting kit with (L - 1) x ProgressionConfig.skill_points_per_level attribute
## points spent by its class's focus ([constant CLASS_FOCUS], PointAllocator's rule; the plain bot spreads them over
## Strength, Dexterity and Intellect in turn, as CU70 did), so the sweep measures the content against the levels alone;
## the bot equips what it finds and spends the points it gains the same way. The class bot (sweep_bot.gd, milestone 17
## step 4, DECISIONS AT23) also casts the hero's attack skills and drinks mana potions. Runs earn XP x1.
##
## Milestone 22 step 7 (DECISIONS LV31): [code]--onlevel[/code] dresses the hero and its members in on-level gear,
## [code]--full[/code] brings the full party (a Guardian, a Cleric and a Ranger of the hero's level),
## [code]--to=recommended[/code] leaves a run on the party's recommended floor (the groups print GOLD and PACING),
## and [code]--trace=N[/code] prints the floor every N rounds, through the harness levels_scenario.gd
## (tools/content/README.md). BE phase A2 removed LV31's scenario table (--scenarios: Colosseum bouts and the daily
## ladder).

## The hero levels a sweep plays without --levels.
const LEVELS: Array[int] = [1, 5, 10]
## Runs per kind and level without --runs.
const RUNS := 24
## The first day (a Monday): the heroes' creation date and the Market's first day.
const FIRST_DAY := "2026-11-02"
## The base seed of the random runs and the descents; run i plays BASE_SEED + SEED_STEP x i.
const BASE_SEED := 4100
## The step between two runs' seeds.
const SEED_STEP := 7919
## Rounds a dungeon run may last per floor before it is abandoned (a bot stuck somewhere).
const ROUNDS_PER_FLOOR := 180
## Market days rolled without --market.
const MARKET_DAYS := 56
## Killers printed per group.
const SHOWN_KILLERS := 8
## The profile's name.
const PROFILE_NAME := "Sweeper"
## The body played without --bodies (a Human since milestone 17's races).
const BODY := "body.human_f"
## The class played without --classes (the part after "class.").
const DEFAULT_CLASS := "adventurer"
## Each class's focus for the sweep (DECISIONS AT23, the proposal's §11: "Warrior STR and VIT, Archer DEX, ..."): the
## shares of Strength, Dexterity, Intellect, Willpower and Vitality its points follow (PointAllocator.next_attribute).
const CLASS_FOCUS := {
	"adventurer": [1, 1, 1, 0, 0],
	"warrior": [1, 0, 0, 0, 1],
	"archer": [0, 3, 0, 0, 1],
	"rogue": [0, 3, 0, 0, 1],
	"mage": [0, 0, 3, 1, 0],
	"cleric": [1, 0, 0, 1, 1],
	"warlock": [0, 0, 3, 1, 0],
}
## The class bot (milestone 17 step 4): RunPlayBot with focus points, the hero's attack skills and mana potions.
const SweepBot := preload("res://tools/content/sweep_bot.gd")
## The rarities' names, by Enums.Rarity.
const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
## Milestone 22 step 7 (DECISIONS LV31): the scenario harness (on-level heroes, their gear and members).
const Scenario := preload("res://tools/content/levels_scenario.gd")

var _names: Array[String] = []
var _by_name: Dictionary = {}
var _rows: PackedStringArray = PackedStringArray()
## Per family (EntityKindDef.family): enemies met (spawned on the floors the hero reached) and the heroes they killed.
var _families: Dictionary = {}
## Per tier: enemies met and the heroes they killed (the rate a family is weighed against).
var _tiers: Dictionary = {}
## Per enemy kind (its display name): its tier, enemies met and the heroes it killed.
var _kinds: Dictionary = {}
## One line a group for the SUMMARY table.
var _summary: PackedStringArray = PackedStringArray()
## Addition (milestone 22 step 7): the run options of the groups (--onlevel, --full, --to).
var _opts: Dictionary = {}
## Addition (milestone 22 step 7): per group, its level and the XP and gold a day brings (the pacing projection).
var _pacing: Array[Dictionary] = []


func _ready() -> void:
	_sweep.call_deferred()


func _sweep() -> void:
	var started := Time.get_ticks_msec()
	var options := _options(OS.get_cmdline_user_args())
	_opts = options
	_index_kinds()
	var levels: Array[int] = options["levels"]
	var kinds: PackedStringArray = options["kinds"]
	var party: bool = options["party"]
	var classes: PackedStringArray = options["classes"]
	var bodies: PackedStringArray = options["bodies"]
	var plain: bool = options["plain"]
	var played := 0
	var biomes: Dictionary = {}
	_rows.append("\t".join(PackedStringArray(["kind", "class", "body", "level", "party", "run", "biome", "end",
		"floors", "rounds", "kills", "xp", "levels", "gold", "finds", "value", "best", "killer", "tier", "biomes"])))
	_summary.append("%-7s %-11s %-9s %-3s %4s %5s %6s %5s %6s %6s %5s" % ["kind", "class", "race", "L", "n", "died",
		"floors", "kills", "xp", "levels", "gold"])
	for kind: String in kinds:
		for class_key: String in classes:
			for body_id: String in bodies:
				for level: int in levels:
					var reports: Array[Dictionary] = []
					for i in int(options["runs"]):
						var report := _play(kind, class_key, body_id, level, i, party, plain)
						reports.append(report)
						played += 1
						_count_biome(biomes, level, report)
					_print_group(kind, _group_tag(class_key, body_id), level, party, reports)
					_note_pacing(level, reports)
	_print_pacing()
	_print_biomes(biomes, levels)
	_print_families()
	_print_market(int(options["market"]))
	print("SUMMARY (deaths %, then per run: floors reached, kills, XP, levels gained, gold)")
	for line: String in _summary:
		print("  " + line)
	var out: String = options["out"]
	if not out.is_empty():
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(_rows) + "\n")
			file.close()
			print("SWEEP ROWS %s" % out)
	print("SWEEP DONE runs=%d time=%.0fs" % [played, (Time.get_ticks_msec() - started) / 1000.0])
	get_tree().quit(0)


# The options of the command line (see the script's description).
static func _options(args: PackedStringArray) -> Dictionary:
	var options := {"runs": RUNS, "levels": LEVELS.duplicate(), "kinds": PackedStringArray(["random"]),
		"party": false, "market": MARKET_DAYS, "out": "", "classes": PackedStringArray([DEFAULT_CLASS]),
		"bodies": PackedStringArray([BODY]), "plain": false, "onlevel": false, "full": false, "to": "last"}
	for arg: String in args:
		var key := arg.get_slice("=", 0)
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		match key:
			"--runs":
				options["runs"] = maxi(1, value.to_int())
			"--levels":
				var levels: Array[int] = []
				for part: String in value.split(",", false):
					levels.append(maxi(1, part.to_int()))
				options["levels"] = levels
			"--classes":
				options["classes"] = PackedStringArray(CLASS_FOCUS.keys()) if value == "all" \
						else value.split(",", false)
			"--bodies":
				options["bodies"] = value.split(",", false)
			"--plain-bot":
				options["plain"] = true
			"--party":
				options["party"] = true
			"--onlevel":
				options["onlevel"] = true
			"--full":
				options["party"] = true
				options["full"] = true
			"--to":
				options["to"] = value
			"--market":
				options["market"] = maxi(0, value.to_int())
			"--out":
				options["out"] = value
			"--trace":
				Scenario.trace = true
				Scenario.trace_every = maxi(1, value.to_int())
	return options


# Every enemy kind's display name, longest first (a cause of death names its killer inside a longer text).
func _index_kinds() -> void:
	for template: EntityTemplate in DB.all(&"EntityTemplate"):
		if template.faction != Enums.Faction.MONSTER or template.kind == null or template.xp_reward <= 0:
			continue
		var name_text := template.display_name
		if name_text.is_empty() or _by_name.has(name_text):
			continue
		_by_name[name_text] = template
		_names.append(name_text)
	_names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())


# One run of [param kind] (always "random") for a hero of [param class_key] (the class id after
# "class."), [param body_id] and [param level], the run's [param index]; its numbers as a Dictionary (see
# [method _print_group]). [param plain]: RunPlayBot as CU70 played it.
func _play(kind: String, class_key: String, body_id: String, level: int, index: int, party: bool, plain: bool) \
		-> Dictionary:
	var profile := _profile(class_key, body_id, level, party, plain)
	# Milestone 22 step 7 (DECISIONS LV31): on-level gear and a full party from the scenario harness.
	if bool(_opts.get("onlevel", false)) or bool(_opts.get("full", false)):
		profile = Scenario.hero(class_key, level, Scenario.gear() if bool(_opts.get("onlevel", false)) else {},
				index + 1)
		if party:
			var spec := Scenario.gear() if bool(_opts.get("onlevel", false)) else {}
			if bool(_opts.get("full", false)):
				Scenario.add_members(profile, level, spec, index + 1)
			else:
				Scenario.add_members(profile, level, spec, index + 1,
						["archetype.guardian", "archetype.cleric"] as Array[String])
	var selection := RunSelection.make(profile.name, DB.config.default_run.id, BASE_SEED + SEED_STEP * index)
	var label := str(selection.run_seed)
	if party:
		var uids := PackedStringArray()
		for record: CompanionRecord in profile.companions:
			uids.append(record.uid)
		selection.party = uids
	var run := RunSession.create(DB.config, selection, profile)
	run.def_resolver = DB.get_def
	run.start()
	var floors := run.floor_count()
	var bot: RunPlayBot = RunPlayBot.new(selection.run_seed)
	if not plain:
		var class_bot := SweepBot.new(selection.run_seed)
		class_bot.focus = focus_of(class_key)
		class_bot.keep_gear = bool(_opts.get("onlevel", false))
		bot = class_bot
	# Milestone 17 step 4 (DECISIONS AT26): a floor's rounds follow its area (28 x 28 = 1), so the bot explores a
	# bigger floor as far as it did a small one.
	var area := _area_factor(run.config)
	bot.leave_floor = floors - 1
	# Milestone 22 step 7 (LV5's pacing): down to the party's recommended floor (LV10), leaving there.
	if str(_opts.get("to", "last")) == "recommended":
		bot.leave_floor = mini(floors, FloorBands.recommended_floor(FloorBands.bands_of(run),
				run.party_level())) - 1
	bot.leave_after = roundi(150 * area)
	bot.descend_after = roundi(70 * area)
	var limit := roundi(ROUNDS_PER_FLOOR * area) * floors
	var gold := 0
	var seen_floor := -1
	var floor_biomes := PackedStringArray()
	for _step in limit:
		if run.ended:
			break
		if run.floor_index != seen_floor and run.current_floor != null:
			seen_floor = run.floor_index
			floor_biomes.append(_biome_name(run.current_floor))
			_meet(run)
		bot.free_commands(run)
		if bot.wants_to_leave(run):
			bot.leave(run)
			break
		var action := bot.next_action(run)
		var result := run.submit(action)
		if not result.accepted:
			run.submit(WaitAction.new())
		if Scenario.trace and not run.ended and run.turns.round_index % Scenario.trace_every == 0:
			Scenario._trace_floor(run, run.turns.round_index, action)
		gold = maxi(gold, run.purse())
	var timed_out := not run.ended
	if timed_out:
		run.abandon()
	var summary := run.result()
	var end := "left"
	match summary.end:
		Enums.RunEnd.DIED:
			end = "died"
		Enums.RunEnd.ABANDONED:
			end = "cap"
	var finds := 0
	var value := 0
	var best := -1
	var rarities: Array[int] = [0, 0, 0, 0, 0]
	for found: Dictionary in summary.found_items:
		var def := found["def"] as ItemDef
		if def == null or def.is_currency:
			continue
		var count := int(found["count"])
		finds += count
		value += def.value * count
		rarities[def.rarity] += 1
		best = maxi(best, def.rarity)
	var killer := ""
	var tier := 0
	if end == "died":
		killer = _killer(summary.cause_of_death)
		if Scenario.trace:
			print("    death on floor %d: %s" % [summary.floors_reached, summary.cause_of_death])
		var template := _by_name.get(killer) as EntityTemplate
		tier = _tier(template)
		if template != null and template.kind != null:
			_family_row(String(template.kind.get("family")))["killed"] += 1
			_tier_row(tier)["killed"] += 1
			_kind_row(killer, tier)["killed"] += 1
	var report := {"kind": kind, "class": class_key, "body": body_id, "level": level, "label": label, "end": end, "floors": summary.floors_reached,
		"rounds": summary.rounds, "kills": summary.kills, "xp": summary.xp_gained, "levels": summary.levels_gained,
		"gold": gold, "finds": finds, "value": value, "best": best, "rarities": rarities, "killer": killer,
		"tier": tier, "biome": floor_biomes[0] if not floor_biomes.is_empty() else "",
		"biomes": floor_biomes, "floor_count": floors}
	_rows.append("\t".join(PackedStringArray([kind, class_key, body_id, str(level), str(party), label, report["biome"],
		end,
		str(report["floors"]), str(report["rounds"]), str(report["kills"]), str(report["xp"]), str(report["levels"]),
		str(gold), str(finds), str(value), RARITY_NAMES[best] if best >= 0 else "-", killer, str(tier),
		",".join(floor_biomes)])))
	run.dispose()
	return report


# A profile of [param class_key]'s class, [param body_id] and [param level] with its class's kit and (level - 1) x the
# progression's points (see the script's description), with a Guardian and a Cleric of that level when [param party]
# (uids m1 and m2).
static func _profile(class_key: String, body_id: String, level: int, party: bool, plain: bool) -> PlayerProfile:
	var profile := PlayerProfile.create(PROFILE_NAME, body_id, false, FIRST_DAY)
	var hero_class := HeroRules.class_of(DB.config, "class." + class_key)
	profile.hero_class = String(hero_class.id)
	StartingKit.grant(profile, DB.config, hero_class)
	profile.level = level
	var points := (level - 1) * maxi(0, DB.config.progression.skill_points_per_level)
	var focus := focus_of(class_key)
	for point in points:
		if plain:
			match point % 3:
				0:
					profile.strength += 1
				1:
					profile.dexterity += 1
				_:
					profile.intellect += 1
			continue
		match PointAllocator.next_attribute(focus, SweepBot.spent_points(profile)):
			&"strength":
				profile.strength += 1
			&"dexterity":
				profile.dexterity += 1
			&"intellect":
				profile.intellect += 1
			&"willpower":
				profile.willpower += 1
			_:
				profile.vitality += 1
	if party:
		var guild := DB.config.guild
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", level, "m1"))
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.cleric"), null, null,
				"body.elf_f", "Ilsa", level, "m2"))
	return profile


## The sweep's focus of [param class_key] ([constant CLASS_FOCUS]; an unknown class spreads over STR, DEX and INT), a
## new FocusBuildDef (never a content resource).
static func focus_of(class_key: String) -> FocusBuildDef:
	var shares: Array = CLASS_FOCUS.get(class_key, [1, 1, 1, 0, 0])
	var focus := FocusBuildDef.new()
	focus.strength = int(shares[0])
	focus.dexterity = int(shares[1])
	focus.intellect = int(shares[2])
	focus.willpower = int(shares[3])
	focus.vitality = int(shares[4])
	return focus


# A dungeon run's floor area against the port's 28 x 28 (1 without a generator).
static func _area_factor(config: DungeonRunConfig) -> float:
	if config == null or config.generator == null:
		return 1.0
	return float(config.generator.width * config.generator.height) / (28.0 * 28.0)


# A group's name: the class and the body's race ("warrior human").
static func _group_tag(class_key: String, body_id: String) -> String:
	var race := HeroRules.race_of(DB.config, body_id)
	var race_name := String(race.display_name).to_lower() if race != null else body_id
	return "%s %s" % [class_key, race_name]


# The date [param days] after [constant FIRST_DAY], "YYYY-MM-DD".
static func _date(days: int) -> String:
	var first := Time.get_unix_time_from_datetime_string(FIRST_DAY + "T12:00:00")
	return Time.get_date_string_from_unix_time(first + days * 86400)


# The default biome's name of [param dfloor] ("" without one).
static func _biome_name(dfloor: DungeonFloor) -> String:
	if dfloor.biomes.is_empty() or dfloor.biomes[0] == null:
		return ""
	var biome: BiomeDef = dfloor.biomes[0]
	return biome.display_name if not biome.display_name.is_empty() else String(biome.id)


# The enemy kind named in [param cause] (the longest name it holds), or "" (a champion's own name, the hero's wounds).
func _killer(cause: String) -> String:
	for name_text: String in _names:
		if cause.contains(name_text):
			return name_text
	return "(other: %s)" % cause if not cause.is_empty() else ""


# Adds [param report]'s run to the biomes' counts of its level.
static func _count_biome(biomes: Dictionary, level: int, report: Dictionary) -> void:
	var key := "%s|%d" % [report["biome"], level]
	if not biomes.has(key):
		biomes[key] = {"runs": 0, "died": 0, "died_f1": 0, "floors": 0.0}
	var row: Dictionary = biomes[key]
	row["runs"] = int(row["runs"]) + 1
	row["floors"] = float(row["floors"]) + float(report["floors"]) / float(report["floor_count"])
	if report["end"] == "died":
		row["died"] = int(row["died"]) + 1
		if int(report["floors"]) <= 1:
			row["died_f1"] = int(row["died_f1"]) + 1


func _print_group(kind: String, who: String, level: int, party: bool, reports: Array[Dictionary]) -> void:
	var n := reports.size()
	var ends := {"died": 0, "left": 0, "cap": 0}
	var died_on: Dictionary = {}
	var sums := {"floors": 0.0, "rounds": 0.0, "kills": 0.0, "xp": 0.0, "levels": 0.0, "gold": 0.0, "finds": 0.0,
		"value": 0.0}
	var left_gold := 0.0
	var rarities: Array[int] = [0, 0, 0, 0, 0]
	var killers: Dictionary = {}
	var tiers: Array[int] = [0, 0, 0, 0, 0, 0, 0]
	for report: Dictionary in reports:
		ends[report["end"]] = int(ends[report["end"]]) + 1
		for key: String in sums:
			sums[key] = float(sums[key]) + float(report[key])
		var found: Array[int] = report["rarities"]
		for r in found.size():
			rarities[r] += found[r]
		if report["end"] == "left":
			left_gold += float(report["gold"])
		if report["end"] == "died":
			var where := int(report["floors"])
			died_on[where] = int(died_on.get(where, 0)) + 1
			var killer: String = report["killer"]
			killers[killer] = int(killers.get(killer, 0)) + 1
			tiers[int(report["tier"])] += 1
	var tag := "%s %s L%d%s" % [kind, who, level, " party" if party else ""]
	var floors_text := PackedStringArray()
	var keys := died_on.keys()
	keys.sort()
	for where: int in keys:
		floors_text.append("f%d:%d" % [where, died_on[where]])
	print("GROUP %s n=%d died=%d (%d%%) left=%d cap=%d died_on=[%s]" % [tag, n, ends["died"],
		roundi(100.0 * int(ends["died"]) / n), ends["left"], ends["cap"], " ".join(floors_text)])
	print("  per run: floors %.2f rounds %.0f kills %.1f xp %.0f levels %.2f gold %.1f finds %.1f value %.0f;"
		% [float(sums["floors"]) / n, float(sums["rounds"]) / n, float(sums["kills"]) / n, float(sums["xp"]) / n,
		float(sums["levels"]) / n, float(sums["gold"]) / n, float(sums["finds"]) / n, float(sums["value"]) / n]
		+ " gold when left %.1f; finds by rarity %s" % [left_gold / maxi(1, int(ends["left"])), str(rarities)])
	var who_parts := who.split(" ")
	_summary.append("%-7s %-11s %-9s %-3d %4d %4d%% %6.2f %5.1f %6.0f %6.2f %5.1f" % [kind, who_parts[0],
		who_parts[1] if who_parts.size() > 1 else "", level, n, roundi(100.0 * int(ends["died"]) / n),
		float(sums["floors"]) / n, float(sums["kills"]) / n, float(sums["xp"]) / n, float(sums["levels"]) / n,
		float(sums["gold"]) / n])
	var ranked := killers.keys()
	ranked.sort_custom(func(a: String, b: String) -> bool: return int(killers[a]) > int(killers[b]) \
			or (int(killers[a]) == int(killers[b]) and a < b))
	var shown := PackedStringArray()
	for killer: String in ranked.slice(0, SHOWN_KILLERS):
		var template := _by_name.get(killer) as EntityTemplate
		shown.append("%s%s x%d" % [killer, " T%d" % _tier(template) if template != null else "", killers[killer]])
	if not shown.is_empty():
		print("  killers by tier %s: %s" % [str(tiers.slice(1)), ", ".join(shown)])


func _print_biomes(biomes: Dictionary, levels: Array[int]) -> void:
	if biomes.is_empty():
		return
	var names := {}
	for key: String in biomes:
		names[key.get_slice("|", 0)] = true
	var ordered := names.keys()
	ordered.sort()
	print("BIOMES (dungeon runs: runs, deaths %, deaths on floor 1, share of the floors reached) by level " + str(levels))
	for biome: String in ordered:
		var cells := PackedStringArray()
		for level: int in levels:
			var row: Dictionary = biomes.get("%s|%d" % [biome, level], {})
			if row.is_empty():
				cells.append("L%d -" % level)
				continue
			var runs := int(row["runs"])
			cells.append("L%d %d %d%% f1:%d %.2f" % [level, runs, roundi(100.0 * int(row["died"]) / runs),
				row["died_f1"], float(row["floors"]) / runs])
		print("  %-26s %s" % [biome, " | ".join(cells)])


func _print_market(days: int) -> void:
	if days <= 0 or DB.config.market == null:
		return
	var weights := DB.config.rules.rarity_weights
	var prices: Array = [[], [], [], [], []]
	var values: Array = [[], [], [], [], []]
	for day in days:
		var day_seed := _date(day).replace("-", "").to_int()
		var stock := MarketStock.roll(DB.config.market, weights, day_seed)
		for good: MarketGood in stock.goods:
			(prices[good.item.rarity] as Array).append(good.price)
			(values[good.item.rarity] as Array).append(good.item.value)
	print("MARKET %d days: goods by rarity (count, price min-median-max, mean value)" % days)
	for r in prices.size():
		var list: Array = prices[r]
		if list.is_empty():
			continue
		list.sort()
		var value_sum := 0.0
		for v: int in values[r]:
			value_sum += v
		print("  %-9s %4d  %d-%d-%d  value %.0f" % [RARITY_NAMES[r], list.size(), list[0], list[list.size() >> 1],
			list[list.size() - 1], value_sum / list.size()])


# The tier of [param template]'s kind (0 without one; read by name, so the sweep also runs on the code before
# milestone 16's step 5, which had no tiers, for a baseline).
static func _tier(template: EntityTemplate) -> int:
	if template == null or template.kind == null:
		return 0
	var tier: Variant = template.kind.get("tier")
	return int(tier) if tier != null else 0


# Counts the enemies of the floor the hero just reached by family (summons and kinds without a family left out).
func _meet(run: RunSession) -> void:
	for e: Entity in run.registry.live():
		if e.faction != Enums.Faction.MONSTER or e.is_summon or e.kind == null or e.template == null \
				or e.template.xp_reward <= 0:
			continue
		var family: Variant = e.kind.get("family")
		var row := _family_row(String(family) if family != null else "")
		row["met"] += 1
		var tier := _tier(e.template)
		row["tiers"][tier] = int(row["tiers"].get(tier, 0)) + 1
		_tier_row(tier)["met"] += 1
		_kind_row(e.template.display_name, tier)["met"] += 1


# The counts of [param family] (created empty).
func _family_row(family: String) -> Dictionary:
	var key := family if not family.is_empty() else "(none)"
	if not _families.has(key):
		_families[key] = {"met": 0, "killed": 0, "tiers": {}}
	return _families[key]


# The counts of tier [param tier] (created empty).
func _tier_row(tier: int) -> Dictionary:
	if not _tiers.has(tier):
		_tiers[tier] = {"met": 0, "killed": 0}
	return _tiers[tier]


func _print_families() -> void:
	if _families.is_empty():
		return
	var tiers := _tiers.keys()
	tiers.sort()
	var tier_text := PackedStringArray()
	for tier: int in tiers:
		var t: Dictionary = _tiers[tier]
		tier_text.append("T%d %d/%d %.1f" % [tier, t["killed"], t["met"], _rate(t)])
	print("TIERS (heroes killed / enemies met, per 100): " + ", ".join(tier_text))
	var expected := {}
	for family: String in _families:
		var sum := 0.0
		var by_tier: Dictionary = _families[family]["tiers"]
		for tier: int in by_tier:
			sum += float(by_tier[tier]) * _rate(_tiers[tier]) / 100.0
		expected[family] = sum
	var keys := _families.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var ra := float(_families[a]["killed"]) / maxf(0.5, float(expected[a]))
		var rb := float(_families[b]["killed"]) / maxf(0.5, float(expected[b]))
		return ra > rb or (ra == rb and a < b))
	print("FAMILIES (enemies met on the floors reached, heroes killed, expected from their tiers' rates, ratio)")
	for family: String in keys:
		var row: Dictionary = _families[family]
		print("  %-12s met %5d killed %4d expected %5.1f ratio %.2f" % [family, row["met"], row["killed"],
			expected[family], float(row["killed"]) / maxf(0.5, float(expected[family]))])
	var excess := PackedStringArray()
	for name_text: String in _kinds:
		var k: Dictionary = _kinds[name_text]
		var tier_rate := _rate(_tiers.get(k["tier"], {"met": 0, "killed": 0}))
		if int(k["killed"]) >= 3 and _rate(k) > 2.0 * tier_rate:
			excess.append("%s T%d %d/%d (%.0f, tier %.1f)" % [name_text, k["tier"], k["killed"], k["met"], _rate(k),
				tier_rate])
	print("KINDS killing over twice their tier's rate (at least 3 heroes): " + ", ".join(excess))


# The counts of the kind named [param name_text] (created empty).
func _kind_row(name_text: String, tier: int) -> Dictionary:
	if not _kinds.has(name_text):
		_kinds[name_text] = {"met": 0, "killed": 0, "tier": tier}
	return _kinds[name_text]


# Heroes killed per 100 enemies met of [param row].
static func _rate(row: Dictionary) -> float:
	return 100.0 * float(row["killed"]) / maxf(1.0, float(row["met"]))



# --- milestone 22 step 7: the pacing projection and the gold check (DECISIONS LV5, LV30) -----------------------

# Notes a group's day (one run a day): the XP a day brings (a death keeps none: XP only on a saved leave), its gold kept (the
# purse of a saved leave) and its members' wages (GU11, Payroll.wage at the level).
func _note_pacing(level: int, reports: Array[Dictionary]) -> void:
	var xp := 0.0
	var gold := 0.0
	var died := 0
	for report: Dictionary in reports:
		if report["end"] == "left":
			xp += float(report["xp"])
			gold += float(report["gold"])
		elif report["end"] == "died":
			died += 1
	var n := maxf(1.0, float(reports.size()))
	var members := 3 if bool(_opts.get("full", false)) else (2 if bool(_opts.get("party", false)) else 0)
	var wages := float(members * Payroll.wage(level, null, DB.config.guild))
	_pacing.append({"level": level, "xp": xp / n, "gold": gold / n, "wages": wages, "died": float(died) / n})


# The days to each level for a player who plays one run a day as the groups did (their XP a day, linear
# between the levels measured, the last one's past it), from level 1 on the shipped curve; and the gold check: a day's
# gold kept against its wages.
func _print_pacing() -> void:
	if _pacing.size() < 1:
		return
	print("GOLD (a run a day: gold kept on a saved leave per run, the members' wages a run, deaths)")
	for row: Dictionary in _pacing:
		print("  L%-3d xp/day %7.0f  gold/day %6.0f  wages %5.0f  ratio %.2f  deaths %.0f%%" % [row["level"],
			row["xp"], row["gold"], row["wages"], float(row["gold"]) / maxf(1.0, float(row["wages"])),
			100.0 * float(row["died"])])
	if _pacing.size() < 2:
		return
	var curve: LevelCurve = DB.config.progression.level_curve
	var level := 1
	var xp := 0.0
	var days := 0
	var marks := PackedStringArray()
	var next_mark := 5
	while level < 60 and days < 5000:
		xp += _xp_a_day(level)
		days += 1
		while level < curve.max_level and xp >= float(curve.xp_for_next(level)):
			xp -= float(curve.xp_for_next(level))
			level += 1
			if level >= next_mark:
				marks.append("L%d day %d" % [level, days])
				next_mark += 5
	print("PACING (one run a day as measured, base %d x%.2f): %s" % [curve.base_xp, curve.growth,
		", ".join(marks)])


func _xp_a_day(level: int) -> float:
	var low: Dictionary = _pacing[0]
	for row: Dictionary in _pacing:
		if int(row["level"]) <= level:
			low = row
	var high: Dictionary = _pacing[_pacing.size() - 1]
	for i in range(_pacing.size() - 1, -1, -1):
		if int(_pacing[i]["level"]) >= level:
			high = _pacing[i]
	if int(high["level"]) == int(low["level"]):
		return maxf(1.0, float(low["xp"]))
	var t := float(level - int(low["level"])) / float(int(high["level"]) - int(low["level"]))
	return maxf(1.0, lerpf(float(low["xp"]), float(high["xp"]), t))

