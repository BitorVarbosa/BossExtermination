extends Node
## The hunt's balance sweep (BE phase D3; GDD §18.9 "Balance sweep", §3 "Pacing targets", §19.11-19.12): the hunt bot
## (tools/balance/hunt_bot.gd) plays whole hunts headless through WorldSession (no scene, no view), one per seed, and
## the sweep reports what §18.9 lists against §3's and §19's targets: the win, DIED and CORRUPTED rates; the winning
## turn (p10 / p50 / p90); the level by turn and at the boss, the turns and levels at the milestones (R2, R3, the
## lair); the turn budget by activity (§19.11); turns per stage; XP by source; damage per round; gold flow; deaths by
## cause; potion, food and fountain use. It changes nothing; it never gates (§20 Q41: advisory). Built on DD's
## tools/content/balance_sweep.gd (options, groups, a summary and rows written outside the project).
##
## Usage (through tools/dev/godot_locked.sh; a scene, since it needs the DB autoload):
##   godot --headless --path . res://tools/balance/hunt_sweep.tscn -- [--quick | --full | --seeds=N] [--first=K]
##       [--boss=boss.morvath] [--character=character.warden] [--expert] [--max-rounds=N] [--report=PATH.md]
##       [--records=PATH.jsonl] [--merge=A.jsonl,B.jsonl] [--title=TEXT] [--trace=SEED]
## --quick: 10 seeds; --full: 50 seeds (M3a has one matchup, the Warden against Morvath on Standard, so §18.9's
## 50 × 3 × 4 × 2 grid is this one cell); --seeds=N: N seeds; --first=K: start at seed index K (to split a sweep over
## processes: each writes --records, then a --merge run reads them all and writes the report); --report: the Markdown
## report (default: printed only); --trace=SEED: plays that seed alone and prints the bot's every action.
## Seed i is [constant BASE_SEED] + i × [constant SEED_STEP]. The last line reads "SWEEP DONE hunts=.. time=..".

## The hunt bot.
const Bot := preload("res://tools/balance/hunt_bot.gd")
## The first seed; hunt i plays BASE_SEED + SEED_STEP × i.
const BASE_SEED := 20261130
## The step between two hunts' seeds.
const SEED_STEP := 7919
## Seeds of --quick.
const QUICK_SEEDS := 10
## Seeds of --full.
const FULL_SEEDS := 50
## Rounds after which a hunt is abandoned (the clock ends a Standard hunt at 1,200; Expert 2,400).
const MAX_ROUNDS := 2500
## The turns at which the level is sampled (§19.12's "Expected level by turn").
const SAMPLE_TURNS: Array[int] = [150, 260, 450, 560, 700, 800, 900, 1000, 1100]
## §19.12's expected level at those turns (Standard).
const SAMPLE_TARGETS := {150: "3", 260: "5", 450: "7", 560: "9", 700: "10", 800: "12", 900: "12-13", 1000: "13-14",
	1100: "15"}
## The levels whose first turn is reported.
const LEVEL_MARKS: Array[int] = [3, 5, 7, 9, 11, 12, 13]
## The activity groups of the turn budget (§19.11), by the bot's action kinds.
const ACTIVITY := {
	&"explore": "travel", &"travel": "travel", &"lair": "travel", &"to_chest": "travel", &"to_trade": "travel",
	&"to_fountain": "travel",
	&"fight": "fights", &"chase": "fights",
	&"clue": "objectives", &"structure": "objectives", &"demolish": "objectives",
	&"quest": "quests",
	&"chest": "interact", &"loot": "interact", &"equip": "interact", &"trade": "interact", &"fountain": "interact",
	&"heal": "interact", &"eat": "interact",
	&"recover": "recovery", &"rest": "recovery",
	&"boss": "boss",
	&"wait": "idle", &"refused": "idle",
}
## §19.11's Standard budget of a winning hunt, by activity group (turns).
const BUDGET := {"travel": 430, "fights": 230, "objectives": 80, "quests": 60, "interact": 60, "recovery": 40,
	"boss": 60, "idle": 0}
## The activity groups in report order.
const ACTIVITY_ORDER: Array[String] = ["travel", "fights", "objectives", "quests", "interact", "recovery", "boss",
	"idle"]
## XP sources, in report order.
const XP_SOURCES: Array[String] = ["kill", "undead", "champion", "boss_kin", "structure", "chest", "quest", "region",
	"clue", "other"]

var _xp_pattern := RegEx.create_from_string("\\(\\+(\\d+) XP\\)")
var _popup_pattern := RegEx.create_from_string("^\\+(\\d+) XP$")


func _ready() -> void:
	_sweep.call_deferred()


func _sweep() -> void:
	var started := Time.get_ticks_msec()
	var options := _options(OS.get_cmdline_user_args())
	var records: Array[Dictionary] = []
	var merge: PackedStringArray = options["merge"]
	if not merge.is_empty():
		for path: String in merge:
			records.append_array(_read_records(path))
	else:
		var count: int = options["seeds"]
		var first: int = options["first"]
		var trace: int = options["trace"]
		var out_records: String = options["records"]
		var file: FileAccess = null
		if not out_records.is_empty():
			file = FileAccess.open(out_records, FileAccess.WRITE)
		if trace >= 0:
			records.append(_play(trace, options, true))
		else:
			for i: int in range(first, first + count):
				var run_seed := BASE_SEED + SEED_STEP * i
				var record := _play(run_seed, options, false)
				records.append(record)
				print("HUNT %d seed=%d end=%s turns=%d level=%d boss_level=%d time=%.1fs refused=%d" % [i, run_seed,
						record["end"], record["turns"], record["level"], record["boss_fight_level"], record["seconds"],
						record["refused"]])
				if file != null:
					file.store_line(JSON.stringify(record))
					file.flush()
		if file != null:
			file.close()
	var report := _report(records, options)
	print(report)
	var out: String = options["report"]
	if not out.is_empty():
		var report_file := FileAccess.open(out, FileAccess.WRITE)
		if report_file != null:
			report_file.store_string(report)
			report_file.close()
			print("SWEEP REPORT %s" % out)
	print("SWEEP DONE hunts=%d time=%.0fs" % [records.size(), (Time.get_ticks_msec() - started) / 1000.0])
	get_tree().quit(0)


# The options of the command line (see the script's description).
static func _options(args: PackedStringArray) -> Dictionary:
	var options := {"seeds": QUICK_SEEDS, "first": 0, "boss": &"boss.morvath", "character": &"character.warden",
		"mode": Enums.Mode.STANDARD, "max_rounds": MAX_ROUNDS, "report": "", "records": "",
		"merge": PackedStringArray(), "title": "", "trace": -1}
	for arg: String in args:
		var key := arg.get_slice("=", 0)
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		match key:
			"--quick":
				options["seeds"] = QUICK_SEEDS
			"--full":
				options["seeds"] = FULL_SEEDS
			"--seeds":
				options["seeds"] = maxi(1, value.to_int())
			"--first":
				options["first"] = maxi(0, value.to_int())
			"--boss":
				options["boss"] = StringName(value)
			"--character":
				options["character"] = StringName(value)
			"--expert":
				options["mode"] = Enums.Mode.EXPERT
			"--max-rounds":
				options["max_rounds"] = maxi(1, value.to_int())
			"--report":
				options["report"] = value
			"--records":
				options["records"] = value
			"--merge":
				options["merge"] = value.split(",", false)
			"--title":
				options["title"] = value
			"--trace":
				options["trace"] = value.to_int()
	return options


# --- One hunt ---


# Plays one hunt of [param run_seed] with the bot to its end (or the round limit) and returns its record.
func _play(run_seed: int, options: Dictionary, trace: bool) -> Dictionary:
	var started := Time.get_ticks_msec()
	var selection := RunSelection.hunt(options["boss"], options["character"], options["mode"], run_seed)
	var session := WorldSession.create(selection, DB.get_def, DB.config)
	var rec := _new_record(run_seed)
	if session == null:
		rec["end"] = "NO_SESSION"
		return rec
	var state := {"batch": null}
	session.round_resolved.connect(func(batch: VisualBatch) -> void: state["batch"] = batch)
	session.start()
	rec["build_seconds"] = (Time.get_ticks_msec() - started) / 1000.0
	rec["census"] = _census(session, trace)
	var bot := Bot.new()
	var hero := session.player
	var tracker := session.tracker
	var max_rounds: int = options["max_rounds"]
	var stage_xp: Dictionary = rec["stage_xp"]
	var stage_kills: Dictionary = rec["stage_kills"]
	var stage_level: Dictionary = rec["stage_level"]
	var activity: Dictionary = rec["activity"]
	var xp_by: Dictionary = rec["xp_by"]
	var gold_by: Dictionary = rec["gold_by"]
	stage_level["1"] = 1
	var fight_damage := 0.0
	var fight_rounds := 0
	var boss_taken := 0.0
	var played := 0
	while not session.ended and played < max_rounds:
		var purse_free := hero.purse
		bot.free_commands(session)
		var action: Action = bot.next_action(session)
		var kind: StringName = bot.last_kind
		if trace:
			print("  t%d %s %s L%d xp=%d hp=%.0f/%.0f en=%.0f cell=%s potions=%d gold=%d intel=%d %s" % [
					session.turns_spent(), kind, _action_text(action), session.hero_state.level, session.hero_state.xp,
					hero.stats.hp.current, hero.stats.hp.maximum(), hero.stats.mana.current, hero.cell,
					Bot._count_of(hero, Bot.HEALTH_POTION), hero.purse, session.hunt.intel.level, _near_text(session)])
		var free_delta := hero.purse - purse_free
		if free_delta != 0:
			gold_by["trade"] = int(gold_by.get("trade", 0)) + free_delta
		var before := _snapshot(session)
		var undead_before := {}
		for id: int in session.director.spawned_ids():
			undead_before[id] = true
		var submitted := session.submit(action)
		if not submitted.accepted:
			rec["refused"] = int(rec["refused"]) + 1
			var reasons: Dictionary = rec["refusals"]
			var why := "%s: %s" % [kind, submitted.reason]
			reasons[why] = int(reasons.get(why, 0)) + 1
			kind = &"refused"
			session.submit(WaitAction.new())
		played += 1
		var spent := session.turns_spent()
		var group: String = ACTIVITY.get(kind, "idle")
		activity[group] = int(activity.get(group, 0)) + 1
		var kinds: Dictionary = rec["kinds"]
		kinds[String(kind)] = int(kinds.get(String(kind), 0)) + 1
		# XP by source.
		var gained := tracker.xp_gained - int(before["xp"])
		if gained > 0:
			_attribute_xp(session, state["batch"] as VisualBatch, gained, kind, undead_before, xp_by)
		var stage := clampi(1 + floori((spent - 1) / 200.0), 1, 6) if spent > 0 else 1
		stage_xp[str(stage)] = int(stage_xp.get(str(stage), 0)) + gained
		var kills := _kill_total(tracker) - int(before["kills"])
		stage_kills[str(stage)] = int(stage_kills.get(str(stage), 0)) + kills
		var new_stage := 1 + floori(spent / 200.0)
		if new_stage <= 6 and not stage_level.has(str(new_stage)):
			stage_level[str(new_stage)] = session.hero_state.level
		# Gold by source.
		var purse_delta := hero.purse - int(before["purse"])
		if purse_delta != 0:
			var source := "found"
			if kind == &"quest":
				source = "quest"
			elif kind == &"trade":
				source = "trade"
			gold_by[source] = int(gold_by.get(source, 0)) + purse_delta
		# Damage.
		var dealt := tracker.damage_dealt - float(before["dealt"])
		var taken := tracker.damage_taken - float(before["taken"])
		if kind == &"fight" or kind == &"boss" or (kind == &"chase" and dealt > 0.0):
			fight_damage += dealt
			fight_rounds += 1
		if kind == &"boss" or tracker.boss_rounds > int(before["boss_rounds"]):
			boss_taken += taken
		_note_marks(session, rec, bot)
		if int(rec["boss_fight_turn"]) == spent and not rec.has("boss_hit"):
			var boss := session.boss_spawn.boss() if session.boss_spawn != null else null
			var basic := hero.skills.basic_attack() if hero.skills != null else null
			if boss != null and basic != null and session.damage != null:
				var hit := session.damage.preview(hero, basic, boss)
				rec["boss_hit"] = (hit.x + hit.y) * 0.5
				rec["boss_fight_gear"] = _gear_level(hero)
		if SAMPLE_TURNS.has(spent):
			var levels: Dictionary = rec["level_at"]
			levels[str(spent)] = session.hero_state.level
	var end_name := _end_name(session.end_kind) if session.ended else "UNFINISHED"
	rec["end"] = end_name
	rec["turns"] = session.turns_spent()
	rec["level"] = session.hero_state.level
	rec["xp_total"] = tracker.xp_gained
	rec["seconds"] = (Time.get_ticks_msec() - started) / 1000.0
	var result := session.result() if session.ended else null
	if result != null:
		rec["cause"] = result.cause_of_death
		rec["boss_hp_left"] = result.boss_hp_left
		rec["boss_hp_max"] = result.boss_hp_max
		rec["regions"] = result.regions_discovered
		rec["regions_total"] = result.regions_total
		rec["explored"] = result.explored_share
		rec["quests_done"] = result.quests_completed
		rec["intel"] = result.lair_intel
		rec["structures"] = result.structures_destroyed
		rec["undead_risen"] = result.undead_risen
		rec["recent_hits"] = Array(result.recent_hits)
	var quests := {}
	for q: QuestState in session.hunt.quests.states:
		var giver := session.registry.get_entity(q.giver_id)
		quests[String(q.def.id) if q.def != null else "?"] = {"state": q.state, "ring": q.ring,
			"accepted": q.accepted_round, "done": q.done_round, "giver_seen": giver != null and giver.seen,
			"progress": q.progress, "total": q.total}
	rec["quests"] = quests
	var gear := PackedStringArray()
	for item: ItemDef in hero.equipment.items():
		gear.append("%s IL%d %s" % [ItemPiles.item_name(item), ItemLevel.of(item), Enums.rarity_name(item.rarity)])
	rec["gear"] = ", ".join(gear)
	rec["gear_level"] = _gear_level(hero)
	var gear_found := 0
	var rare_found := 0
	var supplies_found := 0
	for entry: Dictionary in tracker.found_items:
		var def: ItemDef = entry.get("def")
		var count := int(entry.get("count", 0))
		if def == null:
			continue
		if def.equippable() != null:
			gear_found += count
			if def.rarity >= Enums.Rarity.RARE:
				rare_found += count
		elif not def.is_currency:
			supplies_found += count
	rec["gear_found"] = gear_found
	rec["rare_found"] = rare_found
	rec["other_found"] = supplies_found
	var attack_def := DB.get_def(&"stat.attack") as StatDef
	rec["attack"] = hero.stats.value(attack_def) if attack_def != null else 0.0
	rec["max_hp"] = hero.stats.hp.maximum()
	rec["kills"] = _kill_total(tracker)
	rec["kills_by_rank"] = _rank_counts(tracker)
	rec["champions"] = tracker.champions_slain.size()
	rec["undead_slain"] = tracker.undead_slain
	rec["chests"] = tracker.chests_opened
	rec["fountains"] = tracker.fountains_used
	rec["potions_used"] = tracker.potions_used
	rec["food_used"] = tracker.food_used
	rec["second_wind"] = tracker.second_wind_saves
	rec["gold_earned"] = tracker.gold_earned
	rec["purse"] = hero.purse
	rec["potions_bought"] = bot.potions_bought
	rec["potion_gold"] = bot.potion_gold
	rec["rumors"] = bot.rumors_bought
	rec["sale_gold"] = bot.sale_gold
	rec["other_gold_spent"] = bot.other_gold_spent
	rec["damage_dealt"] = tracker.damage_dealt
	rec["damage_taken"] = tracker.damage_taken
	rec["fight_damage"] = fight_damage
	rec["fight_rounds"] = fight_rounds
	rec["boss_rounds"] = tracker.boss_rounds
	rec["boss_damage"] = tracker.boss_damage
	rec["boss_taken"] = boss_taken
	rec["lair_push_turn"] = bot.lair_round
	rec["tally"] = _plain(bot.tally)
	rec["died_in_lair"] = end_name == "DIED" and bot.lair_push
	if end_name == "DIED":
		rec["death_stage"] = session.stage()
	session.dispose()
	return rec


# The island's creatures at turn 0 by ring ("0"-"3", "excl"): {count, levels (sum), xp (base kill XP sum), by kind};
# with [param verbose], one line per creature (template, level, rank, ring, distance from the centre).
static func _census(session: WorldSession, verbose: bool) -> Dictionary:
	var out := {}
	var map := session.current_floor
	var center := Vector2(map.width * 0.5, map.height * 0.5)
	var levels := session.game.levels if session.game != null else null
	for e: Entity in session.registry.live():
		if e == session.player or e.brain == null or not e.is_alive() or e.boss_def != null or e.is_structure():
			continue
		var region := map.region_of(e.cell)
		var key := "?" if region == null else ("excl" if region.exclusive else str(region.ring))
		var row: Dictionary = out.get(key, {"count": 0, "levels": 0, "xp": 0, "kinds": {}})
		row["count"] = int(row["count"]) + 1
		row["levels"] = int(row["levels"]) + e.level
		var xp := Levels.kill_xp(e.level, e.rank, 0, levels, levels.kill_xp_factor) if levels != null else 0
		if e.is_champion():
			xp *= 3
		row["xp"] = int(row["xp"]) + xp
		var kinds: Dictionary = row["kinds"]
		var kind := String(e.template.id).get_slice(".", 1) if e.template != null else "?"
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		out[key] = row
		if verbose:
			print("  census %s L%d rank=%d ring=%s d=%.1f cell=%s%s" % [kind, e.level, e.rank, key,
					Vector2(e.cell).distance_to(center), e.cell, " CHAMPION" if e.is_champion() else ""])
	return out


# The trace's words for [param action]: its class and its target cell or skill.
static func _action_text(action: Action) -> String:
	if action is MoveAction:
		return "Move>%s" % (action as MoveAction).to
	if action is UseSkillAction:
		var use := action as UseSkillAction
		return "Skill(%s)" % (use.skill.id if use.skill != null else &"?")
	if action is UseItemAction:
		return "Item"
	if action is PoiAction:
		return "Poi(%d)" % (action as PoiAction).act
	if action is WaitAction:
		return "Rest" if (action as WaitAction).resting else "Wait"
	var script: Script = action.get_script()
	return str(script.get_global_name()) if script != null else action.get_class()


# The trace's list of the living creatures within 8 of the hero on visible cells: template, level, distance and a
# "!" for a threat.
static func _near_text(session: WorldSession) -> String:
	var parts := PackedStringArray()
	for e: Entity in session.current_floor.occupancy.within(session.player.cell, 8):
		if e == session.player or e.brain == null or not e.is_alive() or not session.current_floor.is_visible(e.cell):
			continue
		var id := String(e.template.id).get_slice(".", 1) if e.template != null else "?"
		parts.append("%s%s L%d d%d" % ["!" if Dispositions.is_threat(e) else "", id, e.level,
				Dir8.chebyshev(e.cell, session.player.cell)])
	return "[" + ", ".join(parts) + "]"


# The mean item level of what [param hero] wears (0 with nothing on).
static func _gear_level(hero: Entity) -> float:
	var total := 0
	var count := 0
	for item: ItemDef in hero.equipment.items():
		total += ItemLevel.of(item)
		count += 1
	return float(total) / count if count > 0 else 0.0


# A fresh record of the hunt of [param run_seed].
static func _new_record(run_seed: int) -> Dictionary:
	return {"seed": run_seed, "end": "", "turns": 0, "level": 1, "seconds": 0.0, "build_seconds": 0.0, "refused": 0,
		"refusals": {}, "level_at": {}, "level_turn": {}, "ring_turn": {}, "ring_level": {}, "intel_turn": {},
		"boss_seen_turn": -1, "boss_seen_level": 0, "boss_fight_turn": -1, "boss_fight_level": 0, "lair_push_turn": -1,
		"activity": {}, "kinds": {}, "xp_by": {}, "gold_by": {}, "stage_xp": {}, "stage_kills": {}, "stage_level": {},
		"cause": "", "death_stage": 0}


# The numbers a round's attribution compares against.
static func _snapshot(session: WorldSession) -> Dictionary:
	var t := session.tracker
	return {"xp": t.xp_gained, "kills": _kill_total(t), "purse": session.player.purse, "dealt": t.damage_dealt,
		"taken": t.damage_taken, "boss_rounds": t.boss_rounds}


# Splits [param gained] XP of a round between its sources: the kill popups ("+N XP" on the victim: a director undead,
# a champion, the boss's structure, the boss's summons, else a kill), the log lines "(+N XP)" of a region's discovery,
# a chest or a clue site, and the rest to the bot's act (a quest turn-in or a clue site), else "other".
func _attribute_xp(session: WorldSession, batch: VisualBatch, gained: int, kind: StringName, undead: Dictionary,
		xp_by: Dictionary) -> void:
	var left := gained
	if batch != null:
		for ev: VisualEvent in batch.flattened():
			if ev.kind == Enums.VisualKind.POPUP:
				var m := _popup_pattern.search(ev.text)
				if m == null:
					continue
				var amount := m.get_string(1).to_int()
				var victim := session.registry.get_entity(ev.entity_id)
				var source := "kill"
				if undead.has(ev.entity_id):
					source = "undead"
				elif victim != null and victim.is_structure():
					source = "structure"
				elif victim != null and victim.is_champion():
					source = "champion"
				elif victim != null and victim.is_summon:
					source = "boss_kin"
				amount = mini(amount, left)
				xp_by[source] = int(xp_by.get(source, 0)) + amount
				left -= amount
			elif ev.kind == Enums.VisualKind.LOG:
				var m := _xp_pattern.search(ev.text)
				if m == null or ev.text.contains(" dies"):
					continue
				var amount := mini(m.get_string(1).to_int(), left)
				var source := "other"
				if ev.text.begins_with("You discover"):
					source = "region"
				elif ev.text.begins_with("You open"):
					source = "chest"
				elif kind == &"clue":
					source = "clue"
				xp_by[source] = int(xp_by.get(source, 0)) + amount
				left -= amount
	if left > 0:
		var source := "other"
		if kind == &"quest":
			source = "quest"
		elif kind == &"clue":
			source = "clue"
		elif kind == &"chest":
			source = "chest"
		xp_by[source] = int(xp_by.get(source, 0)) + left


# The milestones of the round just played: first turns at each level mark, each ring, each Intel level, the boss seen
# and first struck.
static func _note_marks(session: WorldSession, rec: Dictionary, bot: Variant) -> void:
	var spent := session.turns_spent()
	var level := session.hero_state.level
	var level_turn: Dictionary = rec["level_turn"]
	for mark: int in LEVEL_MARKS:
		if level >= mark and not level_turn.has(str(mark)):
			level_turn[str(mark)] = spent
	var region := session.current_floor.region_of(session.player.cell)
	if region != null:
		var ring_key := "excl" if region.exclusive else str(region.ring)
		var ring_turn: Dictionary = rec["ring_turn"]
		if not ring_turn.has(ring_key):
			ring_turn[ring_key] = spent
			var ring_level: Dictionary = rec["ring_level"]
			ring_level[ring_key] = level
	var intel := session.hunt.intel
	if intel != null:
		var intel_turn: Dictionary = rec["intel_turn"]
		for i: int in range(1, intel.level + 1):
			if not intel_turn.has(str(i)):
				intel_turn[str(i)] = spent
	var t := session.tracker
	if int(rec["boss_seen_turn"]) < 0 and t.boss_seen_round >= 0:
		rec["boss_seen_turn"] = spent
		rec["boss_seen_level"] = level
	if int(rec["boss_fight_turn"]) < 0 and t.boss_damage > 0.0:
		rec["boss_fight_turn"] = spent
		rec["boss_fight_level"] = level
	if int(rec["lair_push_turn"]) < 0 and bot.lair_round >= 0:
		rec["lair_push_level"] = level


static func _kill_total(tracker: RunTracker) -> int:
	var total := 0
	for rank: Variant in tracker.kills_by_rank:
		total += int(tracker.kills_by_rank[rank])
	return total


static func _rank_counts(tracker: RunTracker) -> Dictionary:
	var out := {}
	for rank: Variant in tracker.kills_by_rank:
		out[_rank_name(int(rank))] = int(tracker.kills_by_rank[rank])
	return out


static func _rank_name(rank: int) -> String:
	for key: String in Enums.Rank.keys():
		if int(Enums.Rank[key]) == rank:
			return key.to_lower()
	return str(rank)


static func _plain(d: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in d:
		out[str(key)] = d[key]
	return out


static func _end_name(kind: int) -> String:
	match kind:
		Enums.RunEnd.BOSS_SLAIN:
			return "BOSS_SLAIN"
		Enums.RunEnd.DIED:
			return "DIED"
		Enums.RunEnd.CORRUPTED:
			return "CORRUPTED"
		Enums.RunEnd.ABANDONED:
			return "ABANDONED"
	return "NONE"


static func _read_records(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("hunt_sweep: cannot read %s" % path)
		return out
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			out.append(parsed as Dictionary)
	return out


# --- The report ---


# The Markdown report of [param records].
func _report(records: Array[Dictionary], options: Dictionary) -> String:
	var lines := PackedStringArray()
	var title: String = options["title"]
	lines.append("# Hunt sweep%s" % (": " + title if not title.is_empty() else ""))
	lines.append("")
	var n := records.size()
	if n == 0:
		lines.append("No hunts.")
		return "\n".join(lines)
	var wins := _where(records, "end", "BOSS_SLAIN")
	var died := _where(records, "end", "DIED")
	var corrupted := _where(records, "end", "CORRUPTED")
	var other := n - wins.size() - died.size() - corrupted.size()
	lines.append("%d hunts: %s vs %s, %s; seeds %d + %d × i. Hunt bot `tools/balance/hunt_bot.gd`." % [n,
			options["character"], options["boss"], "Expert" if int(options["mode"]) == Enums.Mode.EXPERT else "Standard",
			BASE_SEED, SEED_STEP])
	lines.append("")
	lines.append("## Outcomes")
	lines.append("")
	lines.append("| Outcome | Hunts | Share | Target (§3, §19) |")
	lines.append("|---|---|---|---|")
	lines.append("| BOSS_SLAIN | %d | %s | most hunts |" % [wins.size(), _pct(wins.size(), n)])
	lines.append("| DIED | %d | %s | Warden lowest of the three |" % [died.size(), _pct(died.size(), n)])
	lines.append("| CORRUPTED | %d | %s | ≤ 25 %% of losses (%s of losses here) |" % [corrupted.size(),
			_pct(corrupted.size(), n), _pct(corrupted.size(), died.size() + corrupted.size())])
	if other > 0:
		lines.append("| other (unfinished) | %d | %s | 0 |" % [other, _pct(other, n)])
	lines.append("")
	lines.append("| Measure | p10 | p50 | p90 | mean | Target |")
	lines.append("|---|---|---|---|---|---|")
	lines.append(_stat_row("Winning turn", _values(wins, "turns"), "900-1,100 (p50 ≈ 960)"))
	lines.append(_stat_row("Level entering the boss fight (wins)", _values(wins, "boss_fight_level"), "12-13"))
	lines.append(_stat_row("Level entering the boss fight (all who fought)", _positive(_values(records,
			"boss_fight_level")), "12-13"))
	lines.append(_stat_row("Turn of the first blow on the boss", _positive(_values(records, "boss_fight_turn")),
			"850-950"))
	lines.append(_stat_row("Turn the bot went for the lair", _positive(_values(records, "lair_push_turn")), "—"))
	lines.append(_stat_row("Boss fight rounds (wins)", _values(wins, "boss_rounds"), "15-25 (Warden ≈ 23)"))
	lines.append(_stat_row("Final level (all)", _values(records, "level"), "—"))
	lines.append(_stat_row("Hunt seconds (headless, this machine)", _values(records, "seconds"), "—"))
	lines.append("")
	lines.append("## Level by turn")
	lines.append("")
	lines.append("Level at the turn, over the hunts still running then (p10 / p50 / p90).")
	lines.append("")
	lines.append("| Turn | Hunts | p10 | p50 | p90 | Target (§19.12) |")
	lines.append("|---|---|---|---|---|---|")
	for turn: int in SAMPLE_TURNS:
		var values: Array[float] = []
		for r: Dictionary in records:
			var at: Dictionary = r["level_at"]
			if at.has(str(turn)):
				values.append(float(at[str(turn)]))
		if values.is_empty():
			continue
		lines.append("| %d | %d | %s | %s | %s | %s |" % [turn, values.size(), _num(_quantile(values, 0.1)),
				_num(_quantile(values, 0.5)), _num(_quantile(values, 0.9)), SAMPLE_TARGETS.get(turn, "")])
	lines.append("")
	lines.append("| Milestone | Reached | p10 | p50 | p90 | Target |")
	lines.append("|---|---|---|---|---|---|")
	for mark: int in LEVEL_MARKS:
		var target := ""
		match mark:
			5:
				target = "≈ 260"
			9:
				target = "≈ 560"
			12:
				target = "≈ 795"
			13:
				target = "≈ 885"
			3:
				target = "≈ 150"
			7:
				target = "≈ 450"
			11:
				target = "≈ 700-750"
		lines.append(_milestone_row("Turn of level %d" % mark, records, "level_turn", str(mark), target))
	lines.append(_milestone_row("Turn entering R1", records, "ring_turn", "1", "—"))
	lines.append(_milestone_row("Turn entering R2", records, "ring_turn", "2", "≈ 260 (at L5)"))
	lines.append(_milestone_row("Turn entering R3", records, "ring_turn", "3", "≈ 560 (at L9)"))
	lines.append(_milestone_row("Turn entering the Necropolis", records, "ring_turn", "excl", "—"))
	lines.append(_milestone_row("Level entering R2", records, "ring_level", "2", "5"))
	lines.append(_milestone_row("Level entering R3", records, "ring_level", "3", "9"))
	lines.append(_milestone_row("Turn of Lair Intel 1", records, "intel_turn", "1", "≈ 150"))
	lines.append(_milestone_row("Turn of Lair Intel 2", records, "intel_turn", "2", "≈ 350"))
	lines.append(_milestone_row("Turn of Lair Intel 3", records, "intel_turn", "3", "≈ 550"))
	lines.append("")
	lines.append("## The island's creatures at turn 0")
	lines.append("")
	lines.append("Mean per hunt by ring (roaming and fixed creatures, the boss and its structures excepted); base kill XP " +
			"(with the kill XP factor, before the hunt XP rate; champions ×3), against §6.11's roaming supply " +
			"(2 + 20 / 34 / 56 creatures: 122 / 323 / 784 base XP; R2 and R3 add 93 and 210 of fixed creatures).")
	lines.append("")
	lines.append("| Ring | Creatures | Mean level | Base kill XP | §6.11 | Kinds (mean count) |")
	lines.append("|---|---|---|---|---|---|")
	for ring_key: String in ["0", "1", "2", "3", "excl"]:
		var counts: Array[float] = []
		var level_sum := 0.0
		var xps: Array[float] = []
		var kinds_total := {}
		for r: Dictionary in records:
			var census: Dictionary = r.get("census", {})
			var row: Dictionary = census.get(ring_key, {})
			counts.append(float(row.get("count", 0)))
			level_sum += float(row.get("levels", 0))
			xps.append(float(row.get("xp", 0)))
			var kinds: Dictionary = row.get("kinds", {})
			for kind: Variant in kinds:
				kinds_total[kind] = float(kinds_total.get(kind, 0.0)) + float(kinds[kind])
		var total_count := 0.0
		for c: float in counts:
			total_count += c
		var kind_text := PackedStringArray()
		var kind_keys := kinds_total.keys()
		kind_keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(kinds_total[a]) > float(kinds_total[b]))
		for kind: Variant in kind_keys:
			kind_text.append("%s %s" % [str(kind), _num(float(kinds_total[kind]) / n)])
		var supply: String = {"0": "2 creatures", "1": "20 creatures, 122 (with R0)", "2": "34, 323 + 93 fixed",
			"3": "56, 784 + 210 fixed", "excl": "in R3"}[ring_key]
		lines.append("| %s | %s | %s | %s | %s | %s |" % [ring_key, _num(_mean_of(counts)),
				_num(level_sum / total_count) if total_count > 0.0 else "—", _num(_mean_of(xps)), supply,
				", ".join(kind_text)])
	lines.append("")
	lines.append("## Turn budget by activity")
	lines.append("")
	lines.append("Mean turns per hunt by the bot's action kind, against §19.11's budget of a winning Standard hunt " +
			"(travel: explore, walks, the walk to the lair; fights: fights and chases; objectives: clue sites; " +
			"interact: chests, piles, gear, traders, fountains, potions, food; recovery: walks back and rests).")
	lines.append("")
	lines.append("| Activity | All hunts | Wins | Budget (win) |")
	lines.append("|---|---|---|---|")
	for group: String in ACTIVITY_ORDER:
		lines.append("| %s | %s | %s | %d |" % [group, _num(_mean_of(_sub_values(records, "activity", group))),
				_num(_mean_of(_sub_values(wins, "activity", group))), int(BUDGET.get(group, 0))])
	lines.append("")
	var kind_names := {}
	for r: Dictionary in records:
		for key: Variant in (r["kinds"] as Dictionary):
			kind_names[str(key)] = true
	var kind_list := kind_names.keys()
	kind_list.sort()
	var kind_cells := PackedStringArray()
	for key: Variant in kind_list:
		kind_cells.append("%s %s" % [str(key), _num(_mean_of(_sub_values(records, "kinds", str(key))))])
	lines.append("By action kind (mean turns per hunt, all hunts): " + " · ".join(kind_cells) + ".")
	lines.append("")
	lines.append("## Turns per stage")
	lines.append("")
	lines.append("| Stage | Turns | Hunts alive at its start | Level at its start (p50) | XP gained (mean) | Kills (mean) | Deaths in it |")
	lines.append("|---|---|---|---|---|---|---|")
	for stage: int in range(1, 7):
		var levels: Array[float] = []
		var xps: Array[float] = []
		var kills: Array[float] = []
		var deaths := 0
		for r: Dictionary in records:
			var stage_level: Dictionary = r["stage_level"]
			if not stage_level.has(str(stage)):
				continue
			levels.append(float(stage_level[str(stage)]))
			xps.append(float((r["stage_xp"] as Dictionary).get(str(stage), 0)))
			kills.append(float((r["stage_kills"] as Dictionary).get(str(stage), 0)))
			if str(r["end"]) == "DIED" and int(r.get("death_stage", 0)) == stage:
				deaths += 1
		lines.append("| %d | %d-%d | %d | %s | %s | %s | %d |" % [stage, (stage - 1) * 200, stage * 200 - 1,
				levels.size(), _num(_quantile(levels, 0.5)), _num(_mean_of(xps)), _num(_mean_of(kills)), deaths])
	lines.append("")
	lines.append("## XP by source")
	lines.append("")
	var world_config := DB.get_def(&"world.standard") as WorldConfig
	var rate := world_config.hunt_xp_rate if world_config != null else 1.0
	lines.append("Mean XP earned per hunt (after the hunt XP rate ×%s)." % _num(rate))
	lines.append("")
	lines.append("| Source | All hunts | Wins | Share (all) |")
	lines.append("|---|---|---|---|")
	var total_all := _mean_of(_values(records, "xp_total"))
	for source: String in XP_SOURCES:
		var all_mean := _mean_of(_sub_values(records, "xp_by", source))
		lines.append("| %s | %s | %s | %s |" % [source, _num(all_mean), _num(_mean_of(_sub_values(wins, "xp_by",
				source))), _pct_f(all_mean, total_all)])
	lines.append("| **total** | %s | %s | |" % [_num(total_all), _num(_mean_of(_values(wins, "xp_total")))])
	lines.append("")
	lines.append("| Count per hunt (mean) | All | Wins | Typical win (§6.11, §19) |")
	lines.append("|---|---|---|---|")
	lines.append(_count_row("Kills (all ranks)", records, wins, "kills", "≈ 60"))
	lines.append(_count_row("Director undead slain", records, wins, "undead_slain", "—"))
	lines.append(_count_row("Champions slain", records, wins, "champions", "≈ 1"))
	lines.append(_count_row("Chests opened", records, wins, "chests", "≈ 12"))
	lines.append(_count_row("Quests turned in", records, wins, "quests_done", "4 of 6"))
	lines.append(_count_row("Regions discovered", records, wins, "regions", "9"))
	lines.append(_count_row("Structures destroyed", records, wins, "structures", "3 (optional for Morvath)"))
	lines.append(_count_row("Lair Intel at the end", records, wins, "intel", "3"))
	lines.append("")
	lines.append("| Quest | On the island | Giver seen | Accepted | Turned in | Turn in (p50) | Giver ring |")
	lines.append("|---|---|---|---|---|---|---|")
	var quest_ids := {}
	for r: Dictionary in records:
		for key: Variant in (r.get("quests", {}) as Dictionary):
			quest_ids[str(key)] = true
	var quest_list := quest_ids.keys()
	quest_list.sort()
	for qid: Variant in quest_list:
		var present := 0
		var seen := 0
		var accepted := 0
		var done := 0
		var done_turns: Array[float] = []
		var rings := {}
		for r: Dictionary in records:
			var q: Dictionary = (r.get("quests", {}) as Dictionary).get(qid, {})
			if q.is_empty():
				continue
			present += 1
			seen += 1 if bool(q.get("giver_seen", false)) else 0
			accepted += 1 if int(q.get("accepted", -1)) >= 0 else 0
			if int(q.get("done", -1)) >= 0:
				done += 1
				done_turns.append(float(q["done"]))
			rings[str(int(q.get("ring", 0)))] = true
		lines.append("| %s | %d | %d | %d | %d | %s | %s |" % [str(qid), present, seen, accepted, done,
				_num(_quantile(done_turns, 0.5)), ", ".join(PackedStringArray(rings.keys()))])
	lines.append("")
	lines.append("## Combat")
	lines.append("")
	lines.append("| Measure (mean per hunt) | All | Wins | Target |")
	lines.append("|---|---|---|---|")
	var dpr_all := _ratio(records, "fight_damage", "fight_rounds")
	var dpr_win := _ratio(wins, "fight_damage", "fight_rounds")
	lines.append("| Damage dealt per fight round | %s | %s | Warden ≈ 49 at L13 on the boss (§19.13) |" % [_num(dpr_all),
			_num(dpr_win)])
	lines.append("| Damage on the boss per boss round | %s | %s | ≈ 49 (58 × 85 %%) |" % [
			_num(_ratio(_positive_records(records, "boss_rounds"), "boss_damage", "boss_rounds")),
			_num(_ratio(wins, "boss_damage", "boss_rounds"))])
	lines.append("| Damage taken per boss round | %s | %s | ≈ 17 + 6-8 from skeletons |" % [
			_num(_ratio(_positive_records(records, "boss_rounds"), "boss_taken", "boss_rounds")),
			_num(_ratio(wins, "boss_taken", "boss_rounds"))])
	lines.append("| Basic attack on the boss at the first blow (preview mean) | %s | %s | Sword Strike 50.4 at L13 |" % [
			_num(_mean_of(_values(_positive_records(records, "boss_hit"), "boss_hit"))),
			_num(_mean_of(_values(_positive_records(wins, "boss_hit"), "boss_hit")))])
	lines.append("| Mean item level worn at the first blow on the boss | %s | %s | on-level (12-13) |" % [
			_num(_mean_of(_values(_positive_records(records, "boss_hit"), "boss_fight_gear"))),
			_num(_mean_of(_values(_positive_records(wins, "boss_hit"), "boss_fight_gear")))])
	lines.append("| Mean item level worn at the end / hero level at the end | %s / %s | %s / %s | on-level |" % [
			_num(_mean_of(_values(records, "gear_level"))), _num(_mean_of(_values(records, "level"))),
			_num(_mean_of(_values(wins, "gear_level"))), _num(_mean_of(_values(wins, "level")))])
	lines.append("| Attack at the end · Max HP at the end | %s · %s | %s · %s | — |" % [
			_num(_mean_of(_values(records, "attack"))), _num(_mean_of(_values(records, "max_hp"))),
			_num(_mean_of(_values(wins, "attack"))), _num(_mean_of(_values(wins, "max_hp")))])
	lines.append("| Fight rounds | %s | %s | ≈ 230 |" % [_num(_mean_of(_values(records, "fight_rounds"))),
			_num(_mean_of(_values(wins, "fight_rounds")))])
	lines.append("| Damage dealt (total) | %s | %s | — |" % [_num(_mean_of(_values(records, "damage_dealt"))),
			_num(_mean_of(_values(wins, "damage_dealt")))])
	lines.append("| Damage taken (total) | %s | %s | — |" % [_num(_mean_of(_values(records, "damage_taken"))),
			_num(_mean_of(_values(wins, "damage_taken")))])
	lines.append("| Second Wind saves | %s | %s | — |" % [_num(_mean_of(_values(records, "second_wind"))),
			_num(_mean_of(_values(wins, "second_wind")))])
	lines.append("")
	lines.append("## Gold flow")
	lines.append("")
	lines.append("| Measure (mean per hunt) | All | Wins | Target (§19.14) |")
	lines.append("|---|---|---|---|")
	lines.append(_count_row("Gold earned (every gain, sales included)", records, wins, "gold_earned", "2,500-3,500"))
	lines.append(_count_row("Gold from sales", records, wins, "sale_gold", "about half"))
	lines.append("| Gold found (piles: kills, chests) | %s | %s | — |" % [_num(_mean_of(_sub_values(records, "gold_by",
			"found"))), _num(_mean_of(_sub_values(wins, "gold_by", "found")))])
	lines.append("| Gold from quests | %s | %s | 336 if all 6 |" % [_num(_mean_of(_sub_values(records, "gold_by",
			"quest"))), _num(_mean_of(_sub_values(wins, "gold_by", "quest")))])
	lines.append(_count_row("Gold spent on Health Potions", records, wins, "potion_gold", "—"))
	lines.append(_count_row("Gold spent on rumors, scrolls, food", records, wins, "other_gold_spent", "—"))
	lines.append(_count_row("Purse at the end", records, wins, "purse", "—"))
	lines.append(_count_row("Gear found (items picked up)", records, wins, "gear_found", "30-40 by a win (§19.14)"))
	lines.append(_count_row("Rare or better gear found", records, wins, "rare_found", "13-18 by a win"))
	lines.append(_count_row("Other items found (supplies, food, valuables)", records, wins, "other_found",
			"potions and scrolls 10-14, food 20-30"))
	lines.append("")
	lines.append("## Sustain")
	lines.append("")
	lines.append("| Measure (mean per hunt) | All | Wins | Target (§19.15) |")
	lines.append("|---|---|---|---|")
	lines.append(_count_row("Health Potions and tonics drunk", records, wins, "potions_used", "boss fight: Warden 2-3"))
	lines.append(_count_row("Health Potions bought", records, wins, "potions_bought", "—"))
	lines.append(_count_row("Food eaten", records, wins, "food_used", "found 20-30"))
	lines.append(_count_row("Fountain drinks", records, wins, "fountains", "≈ 6 (Pyromancer)"))
	lines.append(_count_row("Rumors bought", records, wins, "rumors", "—"))
	lines.append("")
	lines.append("## Deaths")
	lines.append("")
	if died.is_empty():
		lines.append("No deaths.")
	else:
		var causes := {}
		for r: Dictionary in died:
			var cause := str(r.get("cause", ""))
			var where := "lair" if bool(r.get("died_in_lair", false)) else "stage %d" % int(r.get("death_stage", 0))
			var key := "%s (%s)" % [cause if not cause.is_empty() else "?", where]
			causes[key] = int(causes.get(key, 0)) + 1
		lines.append("| Cause (where) | Deaths |")
		lines.append("|---|---|")
		var keys := causes.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(causes[a]) > int(causes[b]))
		for key: Variant in keys:
			lines.append("| %s | %d |" % [str(key), int(causes[key])])
		lines.append("")
		lines.append(_stat_row("Turn of death", _values(died, "turns"), "—"))
		lines.append(_stat_row("Level at death", _values(died, "level"), "—"))
	lines.append("")
	lines.append("## The bot")
	lines.append("")
	var refused_total := 0
	var refusals := {}
	for r: Dictionary in records:
		refused_total += int(r["refused"])
		var reasons: Dictionary = r["refusals"]
		for key: Variant in reasons:
			refusals[key] = int(refusals.get(key, 0)) + int(reasons[key])
	lines.append("Refused actions: %d in all (each became a wait)." % refused_total)
	if not refusals.is_empty():
		lines.append("")
		lines.append("| Refusal | Count |")
		lines.append("|---|---|")
		var keys := refusals.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(refusals[a]) > int(refusals[b]))
		for key: Variant in keys.slice(0, 12):
			lines.append("| %s | %d |" % [str(key), int(refusals[key])])
	lines.append("")
	lines.append("| Seed | End | Turns | Level | Boss L | Lair push | Kills | Undead | Chests | Quests | Intel | Potions | Cause |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for r: Dictionary in records:
		lines.append("| %d | %s | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d | %s |" % [int(r["seed"]), r["end"],
				int(r["turns"]), int(r["level"]), int(r["boss_fight_level"]), int(r["lair_push_turn"]),
				int(r.get("kills", 0)), int(r.get("undead_slain", 0)), int(r.get("chests", 0)),
				int(r.get("quests_done", 0)), int(r.get("intel", 0)), int(r.get("potions_used", 0)),
				str(r.get("cause", ""))])
	return "\n".join(lines) + "\n"


static func _where(records: Array[Dictionary], key: String, value: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in records:
		if str(r.get(key, "")) == value:
			out.append(r)
	return out


static func _positive_records(records: Array[Dictionary], key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in records:
		if float(r.get(key, 0)) > 0.0:
			out.append(r)
	return out


static func _values(records: Array[Dictionary], key: String) -> Array[float]:
	var out: Array[float] = []
	for r: Dictionary in records:
		if r.has(key):
			out.append(float(r[key]))
	return out


static func _sub_values(records: Array[Dictionary], key: String, sub: String) -> Array[float]:
	var out: Array[float] = []
	for r: Dictionary in records:
		var d: Dictionary = r.get(key, {})
		out.append(float(d.get(sub, 0)))
	return out


static func _positive(values: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for v: float in values:
		if v > 0.0:
			out.append(v)
	return out


static func _quantile(values: Array[float], q: float) -> float:
	if values.is_empty():
		return NAN
	var sorted := values.duplicate()
	sorted.sort()
	var index := clampi(int(round(q * float(sorted.size() - 1))), 0, sorted.size() - 1)
	return sorted[index]


static func _mean_of(values: Array[float]) -> float:
	if values.is_empty():
		return NAN
	var total := 0.0
	for v: float in values:
		total += v
	return total / float(values.size())


static func _ratio(records: Array[Dictionary], numerator: String, denominator: String) -> float:
	var top := 0.0
	var bottom := 0.0
	for r: Dictionary in records:
		top += float(r.get(numerator, 0))
		bottom += float(r.get(denominator, 0))
	return top / bottom if bottom > 0.0 else NAN


static func _num(value: float) -> String:
	if is_nan(value):
		return "—"
	if absf(value - roundf(value)) < 0.05:
		return str(int(roundf(value)))
	return "%.1f" % value


static func _pct(part: int, whole: int) -> String:
	return "%d %%" % int(roundf(100.0 * part / whole)) if whole > 0 else "—"


static func _pct_f(part: float, whole: float) -> String:
	return "%d %%" % int(roundf(100.0 * part / whole)) if whole > 0.0 and not is_nan(part) else "—"


static func _stat_row(label: String, values: Array[float], target: String) -> String:
	return "| %s | %s | %s | %s | %s | %s |" % [label, _num(_quantile(values, 0.1)), _num(_quantile(values, 0.5)),
			_num(_quantile(values, 0.9)), _num(_mean_of(values)), target]


static func _milestone_row(label: String, records: Array[Dictionary], key: String, sub: String, target: String) -> String:
	var values: Array[float] = []
	for r: Dictionary in records:
		var d: Dictionary = r.get(key, {})
		if d.has(sub):
			values.append(float(d[sub]))
	return "| %s | %d/%d | %s | %s | %s | %s |" % [label, values.size(), records.size(), _num(_quantile(values, 0.1)),
			_num(_quantile(values, 0.5)), _num(_quantile(values, 0.9)), target]


static func _count_row(label: String, records: Array[Dictionary], wins: Array[Dictionary], key: String,
		target: String) -> String:
	return "| %s | %s | %s | %s |" % [label, _num(_mean_of(_values(records, key))), _num(_mean_of(_values(wins, key))),
			target]
