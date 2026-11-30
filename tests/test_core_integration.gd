extends TestCase
## The core integration test (M10 run, review and integration; ARCHITECTURE §6, §7, §12, §13): complete runs of the
## shipped content played headless through the presentation's doors only (RunSession's commands, RunQueries and the
## signals), by RunPlayBot over many seeds, from a hero held in memory (BE phase A2 removed DD's save file, and
## with it this test's commits, deletions and reloads). The bot explores, fights with bump attacks, skills
## and item casts, heals, guards, reads books, equips and drops gear, opens chests, moves items for free,
## spends attribute points, goes down the stairs, and leaves (first visit and revisit), dies or abandons.
##
## After every free command and every round, RunInvariants checks the state (occupancy against entity cells, one
## blocker per cell, HP and mana in range, the scheduler, piles, the bag, the profile, the phase, the field of view)
## and the round's batch (turn order and bounds, known entity ids, balanced cast scopes, HP and mana within their
## maximum, log wording); RunReplayModel replays every batch's SPAWN, DESPAWN and DEATH events as the view would and
## checks that no event names a view the replay cannot have and that the views match the floor after every batch; the
## test runner also fails on any engine or script error. Every run must end the way its style says and must be
## freed after dispose(). The same seed must replay to the same state and
## visual log (the first seed of every style is played twice), also when every presentation query is asked every round
## (queries never perturb the simulation). Finally the targeting overlay must agree with the validator on generated
## floors (UI_DESIGN Appendix B.6).

## The seeds of the many-seed test; seed i plays style i % 4 (see [method _bot_for]). BE phase A2: 5151 replaced
## 5150, whose explorer (DD's offline daily, now a random run) lost its way and ran out of rounds.
const SEEDS: Array[int] = [12345, 777, 4242, 9001, 20261023, 31337, 2718, 161803, 5151, 8675309, 42, 1999]
## How many of [constant SEEDS] the many-seed test plays twice (the first of every style).
const REPLAYED := 4
## The seed of the determinism test: a long explorer run (777 lasts about 160 rounds; 4242, the seed before milestone
## 17, now dies in about 20 with the step-1 hero of 25 HP, DECISIONS AT18, too short to prove much).
const REPLAY_SEED := 777
## The longest a run may last before the bot abandons it.
const MAX_ROUNDS := 260
## The wanderer's run length: it abandons then (DECISIONS S3: the escape menu's Abandon run).
const WANDER_ROUNDS := 30
## Milestone 22 step 2: the floor (0-based) the explorer leaves from: floor 2 of the ladder (DECISIONS LV7, LV10).
const EXPLORER_LAST_FLOOR := 1
## How many problems a failing test prints.
const MAX_SHOWN := 25
## The profile every run plays.
const PROFILE_NAME := "Integrator"
## The frail hero's max HP malus (Max Health 30 becomes 2: 8 until milestone 22 step 2, whose floor 1 holds levels 1
## to 5 and its random runs the party's band, where an 8-HP hero could outlive the run), so a reckless run dies in real
## combat.
const FRAIL_MALUS := -28.0
## Milestone 22 step 2 (DECISIONS LV5, AT27 as amended): the XP the whole runs' profile starts with, 10 short of level
## 2 on the base-1,000 curve, so the runs still level up and allocate their points (BE phase A2: 900 sufficed while
## DD's explorers played the online daily, ×10).
const HEAD_START_XP := 990
## Milestone 22 step 2 (DECISIONS LV12): the party level the frail hero's random run follows (bands 7 to 11), so it meets
## enemies that hit hard enough to kill it: at its own level its floors hold minions it kills first.
const FRAIL_PARTY_LEVEL := 10
## The bot actions the many-seed test must have used at least once (the brief's coverage).
const REQUIRED: Array[StringName] = [&"explore", &"melee", &"cast", &"item_cast", &"chase", &"chest", &"learn",
	&"allocate", &"descend", &"leave"]

## Style of [method _bot_for]: explores, goes down and leaves from the last floor.
const STYLE_EXPLORER := 0
## Style: leaves from floor 0.
const STYLE_LEAVER := 1
## Style: a frail, reckless ironman who dies in combat.
const STYLE_FRAIL := 2
## Style: never leaves; abandons after WANDER_ROUNDS.
const STYLE_WANDERER := 3


## The hero the runs are played from: one profile created with the starting kit (as App.dev_profile makes it), held
## in memory (BE phase A2 removed DD's save file, which this world wrapped).
class SaveWorld extends RefCounted:
	## The hero.
	var profile: PlayerProfile
	## Addition (milestone 22 step 1): the content its runs play (RunFixture.level_free for the long bot runs).
	var game: GameConfig = DB.config

	func _init(ironman: bool, xp: int = 0) -> void:
		profile = PlayerProfile.create(PROFILE_NAME, "body.human_f", ironman, "2026-10-23")
		StartingKit.grant(profile, DB.config)
		profile.xp = xp

	## The hero.
	func stored() -> PlayerProfile:
		return profile

	## A run of the default dungeon from the hero; not started.
	func make_run(run_seed: int) -> RunSession:
		var selection := RunSelection.make(PROFILE_NAME, game.default_run.id, run_seed)
		var run := RunSession.create_dungeon(game, selection, profile)
		run.def_resolver = DB.get_def
		return run


# --- the tests ----------------------------------------------------------------------------------------------------

# Milestone 22 step 1 (DECISIONS LV35) played these long bot runs on the level-free rules (RunFixture.level_free),
# where a level-1 bot lived its rounds; step 2's bands put floor 1 at levels 1 to 5, so they play the shipped rules
# again.
static func _shipped_world(ironman: bool) -> SaveWorld:
	var world := SaveWorld.new(ironman, HEAD_START_XP)
	return world


func test_whole_runs_keep_every_invariant_and_end_as_saved() -> void:
	var problems := PackedStringArray()
	var totals: Dictionary[StringName, int] = {}
	var endings: Dictionary[int, int] = {}
	var kills := 0
	var found := 0
	var levels := 0
	var deepest := 0
	var fingerprints: Array[String] = []
	for i in SEEDS.size():
		var style := i % 4
		var report := _play(_shipped_world(_ironman(style)), SEEDS[i], style, true, false)
		fingerprints.append("%s\n%s" % [report["state"], report["log_md5"]])
		problems.append_array(report["problems"])
		var tally: Dictionary[StringName, int] = report["tally"]
		for kind: StringName in tally:
			totals[kind] = totals.get(kind, 0) + tally[kind]
		var end: int = report["end"]
		endings[end] = endings.get(end, 0) + 1
		var result: RunResult = report["result"]
		kills += result.kills
		found += result.items_found.size()
		levels += result.levels_gained
		deepest = maxi(deepest, result.floors_reached)
	# Determinism: the first seed of every style, played again from a fresh save, ends in the same state with the
	# same visual log (the ItemStack, condition and passive counters have moved on meanwhile, and must not matter).
	for i in REPLAYED:
		var again := _play(_shipped_world(_ironman(i % 4)), SEEDS[i], i % 4, false, false)
		if "%s\n%s" % [again["state"], again["log_md5"]] != fingerprints[i]:
			problems.append("seed %d style %d: a second play ended differently:\n%s\nagainst\n%s" % [SEEDS[i], i % 4,
				again["state"], fingerprints[i]])
	_report(problems)
	for kind: StringName in REQUIRED:
		assert_true(totals.get(kind, 0) > 0, "some run did '%s' (tallies: %s)" % [kind, totals])
	for end: int in [Enums.RunEnd.LEFT_SAVED, Enums.RunEnd.DIED, Enums.RunEnd.ABANDONED]:
		assert_true(endings.get(end, 0) > 0, "some run ended as %s (endings: %s)" % [Enums.RunEnd.keys()[end], endings])
	assert_true(kills > 0, "enemies died")
	assert_true(found > 0, "items were found")
	assert_true(levels > 0, "a hero levelled up")
	assert_eq(deepest, EXPLORER_LAST_FLOOR + 1, "a run reached the explorer's last floor (floor 2 of the ladder)")


func test_a_seed_replays_identically_and_queries_never_perturb_it() -> void:
	var first := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, false, false)
	var second := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, false, false)
	var probed := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, false, true)
	assert_true(int(first["rounds"]) > 50, "the run lasted")
	assert_eq(first["state"], second["state"], "the same seed ends in the same state")
	assert_eq(first["log_md5"], second["log_md5"], "with the same visual log")
	assert_eq(probed["state"], first["state"], "every query asked every round changes nothing")
	assert_eq(probed["log_md5"], first["log_md5"], "and records nothing")
	_report(probed["problems"])


func test_targeting_agrees_with_the_validator_on_generated_floors() -> void:
	var problems := PackedStringArray()
	var checked := 0
	for run_seed: int in [101, 202, 303]:
		var world := _shipped_world(false)
		var run := world.make_run(run_seed)
		var events := _listen(run)
		_start(run, events, problems, "seed %d" % run_seed)
		var bot := RunPlayBot.new(run_seed)
		bot.descend_after = 50
		for round_number in 110:
			if run.ended:
				break
			if round_number % 5 == 0:
				checked += _check_targeting(run, problems, "seed %d round %d" % [run_seed, run.turns.round_index])
			bot.free_commands(run)
			_submit(run, events, bot.next_action(run), problems, "seed %d" % run_seed)
		_dispose(run, events)
	assert_true(checked > 2000, "enough cells were compared (%d)" % checked)
	_report(problems)


# --- playing ------------------------------------------------------------------------------------------------------

# Plays one whole run of [param style] from [param run_seed] on
# [param world]'s profile (see the class description): returns {"state", "log_md5", "rounds", "end", "result",
# "tally", "problems"}. [param check] runs the invariants after every step and the ending's checks; [param probe] asks
# every presentation query every round before the bot decides.
func _play(world: SaveWorld, run_seed: int, style: int, check: bool, probe: bool) -> Dictionary:
	var run := world.make_run(run_seed)
	if style == STYLE_FRAIL:
		run.selection.party_level = FRAIL_PARTY_LEVEL
	var events := _listen(run)
	var where := "seed %d style %d" % [run_seed, style]
	var problems := PackedStringArray()
	var opening := _start(run, events, problems, where)
	var log_text := PackedStringArray([RunFixture.batch_text(opening)])
	if style == STYLE_FRAIL:
		run.player.stats.stat(DB.config.stat_max_health).add_modifier(StatModifier.new(FRAIL_MALUS))
		run.recorder.take_batch()
	var bot := _bot_for(style, run_seed)
	if check:
		RunInvariants.check_state(run, problems, where + " start")
	var limit := WANDER_ROUNDS if style == STYLE_WANDERER else MAX_ROUNDS
	for _step in limit:
		if run.ended:
			break
		var here := "%s round %d" % [where, run.turns.round_index]
		bot.free_commands(run)
		if check:
			RunInvariants.check_state(run, problems, here + " (free commands)")
		if bot.wants_to_leave(run):
			var outcome := bot.leave(run)
			if outcome == null or not outcome.ok:
				problems.append("%s: the leave failed: %s" % [here, outcome.error if outcome != null else "refused"])
			break
		if probe:
			_probe(run)
		var batch := _submit(run, events, bot.next_action(run), problems, here)
		if batch != null:
			log_text.append(RunFixture.batch_text(batch))
			if check:
				RunInvariants.check_batch(run, batch, problems, here)
				RunInvariants.check_state(run, problems, here)
	if not run.ended:
		run.abandon()
	var result := run.result()
	if check:
		_check_ending(run, style, events, problems, where)
	var report := {"state": RunFixture.state_text(run), "log_md5": "\n".join(log_text).md5_text(),
		"rounds": run.turns.round_index, "end": run.end_kind, "result": result, "tally": bot.tally,
		"problems": problems}
	var run_ref: WeakRef = weakref(run)
	_dispose(run, events)
	run = null
	if run_ref.get_ref() != null:
		problems.append("%s: the run outlived dispose()" % where)
	return report


# The bot of [param style] (traits chosen so the set of seeds covers every ending): an explorer that goes down and
# leaves from the last floor; a leaver that leaves from floor 0; a frail, reckless ironman who
# dies; a wanderer that never leaves (the run is abandoned after WANDER_ROUNDS).
static func _bot_for(style: int, run_seed: int) -> RunPlayBot:
	var bot := RunPlayBot.new(run_seed)
	match style:
		STYLE_EXPLORER:
			# Milestone 22 step 2 (DECISIONS LV7, LV10): the explorer leaves from floor 2, the deepest a level-1 party is
			# sent to; the ladder's floors 3 to 6 are for parties of levels 17 to 41.
			bot.leave_floor = EXPLORER_LAST_FLOOR
			bot.leave_after = 150
			bot.descend_after = 70
		STYLE_LEAVER:
			bot.leave_floor = 0
			bot.leave_after = 45
		STYLE_FRAIL:
			bot.reckless = true
		STYLE_WANDERER:
			bot.descend_after = 60
	return bot


# True when [param style] plays an ironman profile (the frail hero and the wanderer; DD's death or abandon deleted it,
# DECISIONS S5, which BE phase A2 removed with the saves).
static func _ironman(style: int) -> bool:
	return style == STYLE_FRAIL or style == STYLE_WANDERER


# Submits the bot's validated [param action]; a refusal is a defect (validate and submit disagree), reported, and a
# WaitAction is played instead. Returns the round's batch ([method _listen] caught it; null when nothing resolved),
# after feeding it to the replay model and comparing the views with the floor.
func _submit(run: RunSession, events: Dictionary, action: Action, problems: PackedStringArray,
		where: String) -> VisualBatch:
	var batches: Array[VisualBatch] = events["batches"]
	batches.clear()
	var resolved_before := run.turns.round_index
	var result := run.submit(action)
	if not result.accepted:
		var script := action.get_script() as Script
		problems.append("%s: the validated %s was refused: %s" % [where, script.get_global_name(), result.reason])
		result = run.submit(WaitAction.new())
	if not result.accepted:
		problems.append("%s: even a wait was refused: %s" % [where, result.reason])
		return null
	if run.turns.round_index != resolved_before + 1 or batches.size() != 1:
		problems.append("%s: one submit resolved %d rounds and %d batches" % [where,
			run.turns.round_index - resolved_before, batches.size()])
	if batches.is_empty():
		return null
	var batch := batches[batches.size() - 1]
	var model: RunReplayModel = events["model"]
	model.apply_batch(batch, problems, where)
	model.check_against(run, problems, where)
	return batch


# Starts [param run] and feeds its opening batch to the replay model of [param events] (RunReplayModel: every view
# the replay must create comes from a SPAWN). Returns the opening batch.
static func _start(run: RunSession, events: Dictionary, problems: PackedStringArray, where: String) -> VisualBatch:
	var opening := run.start()
	var model: RunReplayModel = events["model"]
	model.apply_batch(opening, problems, where + " (opening)")
	model.check_against(run, problems, where + " (opening)")
	return opening


# Connects recorders to [param run]'s signals and returns them: "batches" (the round_resolved batches since the last
# submit), "lines" (the free-command log lines), "results" (run_ended), "model"
# (the RunReplayModel that [method _start] and [method _submit] feed) and "handlers" (what [method _dispose]
# disconnects). No handler holds the run.
func _listen(run: RunSession) -> Dictionary:
	var batches: Array[VisualBatch] = []
	var lines := PackedStringArray()
	var results: Array[RunResult] = []
	var on_round := func(batch: VisualBatch) -> void: batches.append(batch)
	var on_line := func(line: String, _tone: StringName) -> void: lines.append(line)
	var on_end := func(result: RunResult) -> void: results.append(result)
	run.round_resolved.connect(on_round)
	run.message_logged.connect(on_line)
	run.run_ended.connect(on_end)
	return {"batches": batches, "lines": lines, "results": results,
		"model": RunReplayModel.new(),
		"handlers": [[run.round_resolved, on_round], [run.message_logged, on_line],
			[run.run_ended, on_end]]}


# Disconnects the recorders of [method _listen] and disposes [param run].
static func _dispose(run: RunSession, events: Dictionary) -> void:
	var handlers: Array = events["handlers"]
	for pair: Array in handlers:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	run.dispose()


# --- checks -------------------------------------------------------------------------------------------------------

# The ending of a finished run against its style: one RunResult; the summary's numbers agree with the run; a leave
# grants its XP; every free-command line follows the log rules (BE phase A2 removed DD's checks against the save and
# the stash).
func _check_ending(run: RunSession, style: int, events: Dictionary, problems: PackedStringArray, where: String) \
		-> void:
	var results: Array[RunResult] = events["results"]
	var result := run.result()
	if results.size() != 1 or result == null or results[0] != result:
		problems.append("%s: %d run_ended signals" % [where, results.size()])
		return
	if result.end != run.end_kind or result.rounds != run.turns.round_index or result.kills != run.tracker.kills:
		problems.append("%s: the summary disagrees with the run (%s)" % [where, result.end])
	if result.floors_reached != run.floor_index + 1:
		problems.append("%s: floors reached %d on floor %d" % [where, result.floors_reached, run.floor_index])
	if result.end == Enums.RunEnd.DIED and result.cause_of_death.is_empty():
		problems.append("%s: a death without its cause" % where)
	if result.recent_hits.size() > RunTracker.RECENT_HITS:
		problems.append("%s: %d recent hits kept" % [where, result.recent_hits.size()])
	# A careful bot may still die (it is a roguelike); the frail one must; nobody may run out of rounds but the
	# wanderer.
	var expected: Array[int] = [Enums.RunEnd.DIED]
	match style:
		STYLE_EXPLORER, STYLE_LEAVER:
			expected.append(Enums.RunEnd.LEFT_SAVED)
		STYLE_WANDERER:
			expected.append(Enums.RunEnd.ABANDONED)
	if not expected.has(run.end_kind):
		problems.append("%s: ended as %s" % [where, Enums.RunEnd.keys()[run.end_kind]])
	if run.end_kind == Enums.RunEnd.LEFT_SAVED and (not result.saved or result.leave_xp <= 0):
		problems.append("%s: a leave without its XP" % where)
	var lines: PackedStringArray = events["lines"]
	for line: String in lines:
		var lint := RunInvariants.log_line_problem(line)
		if not lint.is_empty():
			problems.append("%s: %s" % [where, lint])


# Appendix B.6 for the hero now: for every aimed skill it can cast (and every aimed item's skill), every cell the
# overlay shows as aimable validates for a blast, or holds a valid target for a single-target step, and every other
# cell in range is refused; every listed target validates. Returns the number of cells compared.
func _check_targeting(run: RunSession, problems: PackedStringArray, where: String) -> int:
	var hero := run.player
	if hero == null or not hero.is_alive():
		return 0
	var q := run.queries
	var casts: Array[Dictionary] = []
	for skill: SkillDef in hero.skills.available():
		if q.skill_ready(skill).is_empty():
			casts.append({"skill": skill, "from_item": false})
	for stack: ItemStack in hero.inventory.stacks():
		var info := q.item_check(stack.uid)
		var kind: int = info["kind"]
		if kind == Enums.ItemUseKind.CAST_AIMED:
			casts.append({"skill": info["skill"], "from_item": true})
	var compared := 0
	for cast: Dictionary in casts:
		var skill: SkillDef = cast["skill"]
		var from_item: bool = cast["from_item"]
		var first := TargetResolver.step_of(skill, 0)
		if first == null or first.mode == Enums.TargetMode.SELF:
			continue
		var info := q.targeting(skill, 0, from_item)
		var blast := TargetResolver.cells(skill, 0, hero.cell, run.current_floor).size() > 1
		var target_cells: Dictionary[Vector2i, bool] = {}
		for target_id: int in info.valid_target_ids:
			var target := run.registry.get_entity(target_id)
			target_cells[target.cell] = true
			if not info.visible_cells.has(target.cell):
				problems.append("%s: %s lists #%d on a cell it does not show" % [where, skill.id, target_id])
			var reason := q.validate_plan(CastPlan.at_entity(skill, target), from_item)
			if not reason.is_empty():
				problems.append("%s: %s lists #%d, refused: %s" % [where, skill.id, target_id, reason])
		for c: Vector2i in info.range_cells:
			compared += 1
			var shown := info.visible_cells.has(c)
			var accepted := q.validate_plan(CastPlan.single(skill, c), from_item).is_empty()
			var expected := shown and (blast or target_cells.has(c))
			if accepted != expected:
				problems.append("%s: %s at %s: the overlay says %s, the validator %s" % [where, skill.id, c,
					"aimable" if shown else "out of range", "accepts" if accepted else "refuses"])
		for c: Vector2i in info.visible_cells:
			if not info.range_cells.has(c):
				problems.append("%s: %s shows %s outside its range" % [where, skill.id, c])
	return compared


# Asks every presentation query (RunQueries and RunSession's read-only helpers) about the hero, its neighbours, the
# visible hostiles and its bag, as the HUD, the windows, the tooltips and the targeting overlay would between rounds.
static func _probe(run: RunSession) -> void:
	var q := run.queries
	var hero := run.player
	run.turns.gate_reason()
	run.leave_info()
	run.is_on_exit()
	run.can_descend()
	q.incoming_if_wait()
	q.threat_cells()
	q.loot_left()
	q.describe_cell(hero.cell)
	for d: Vector2i in Dir8.ALL8:
		q.bump_hint(hero.cell + d)
		q.bump_action(hero.cell + d)
		q.entity_at(hero.cell + d * 2)
	for skill: SkillDef in hero.skills.available():
		q.skill_ready(skill)
		q.targeting(skill, 0, false)
		q.predict_heal(skill, hero.id)
	for e: Entity in RunPlayBot.visible_hostiles(run):
		q.threat_of(e.id)
		q.perceived_at(e.cell)
		q.describe_cell(e.cell)
		q.travel_path(e.cell)
		for skill: SkillDef in hero.skills.available():
			q.predict(skill, e.id)
			q.aoe_cells(skill, 0, e.cell)
			q.validate_plan(CastPlan.at_entity(skill, e), false)
	for stack: ItemStack in hero.inventory.stacks():
		q.item_check(stack.uid)
		q.equip_preview(stack.uid)
	var frontier := RunBot.frontier_cell(run)
	if frontier != RunBot.NO_CELL:
		q.travel_path(frontier)


# Fails with the first problems of [param problems], if any.
func _report(problems: PackedStringArray) -> void:
	if problems.is_empty():
		return
	var shown := problems.slice(0, MAX_SHOWN)
	fail("%d problem(s):\n%s" % [problems.size(), "\n".join(shown)])
