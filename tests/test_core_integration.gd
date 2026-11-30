extends TestCase
## The core integration test (M10 run, review and integration; ARCHITECTURE §6, §7, §12, §13): complete runs of the
## shipped content played headless through the presentation's doors only (RunSession's commands, RunQueries and the
## signals), by RunPlayBot over many seeds, with a real SaveService over a MemoryFileStore as the save (SaveManager's
## own core, so commits, deletions and reloads are the real ones). The bot explores, fights with bump attacks, skills
## and item casts, heals, guards, reads books, equips and drops gear, opens chests and the stash, moves items for free,
## spends attribute points, goes down the stairs, and leaves (first visit and revisit), dies or abandons.
##
## After every free command and every round, RunInvariants checks the state (occupancy against entity cells, one
## blocker per cell, HP and mana in range, the scheduler, piles, the bag, the profile, the phase, the field of view)
## and the round's batch (turn order and bounds, known entity ids, balanced cast scopes, HP and mana within their
## maximum, log wording); RunReplayModel replays every batch's SPAWN, DESPAWN and DEATH events as the view would and
## checks that no event names a view the replay cannot have and that the views match the floor after every batch; the
## test runner also fails on any engine or script error. Every run must end the way its style says, with the save
## showing exactly that ending, and must be freed after dispose(). The same seed must replay to the same state and
## visual log (the first seed of every style is played twice), also when every presentation query is asked every round
## (queries never perturb the simulation). Finally the targeting overlay must agree with the validator on generated
## floors (UI_DESIGN Appendix B.6).

## The seeds of the many-seed test; seed i plays style i % 4 (see [method _bot_for]).
const SEEDS: Array[int] = [12345, 777, 4242, 9001, 20261023, 31337, 2718, 161803, 5150, 8675309, 42, 1999]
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
## The seed of the save test, whose leaver survives to the exit door (floor 1, round 64).
const SAVE_SEED := 31337
## How many problems a failing test prints.
const MAX_SHOWN := 25
## The profile every run plays.
const PROFILE_NAME := "Integrator"
## The frail hero's max HP malus (Max Health 30 becomes 2: 8 until milestone 22 step 2, whose floor 1 holds levels 1
## to 5 and its random runs the party's band, where an 8-HP hero could outlive the run), so a reckless run dies in real
## combat.
const FRAIL_MALUS := -28.0
## Milestone 22 step 2 (DECISIONS LV5, AT27 as amended): the XP the whole runs' profile starts with, 100 short of level
## 2 on the base-1,000 curve, so the runs still level up and allocate their points (on the 800 curve they did).
const HEAD_START_XP := 900
## Milestone 22 step 2 (DECISIONS LV12): the party level the frail hero's random run follows (bands 7 to 11), so it meets
## enemies that hit hard enough to kill it: at its own level its floors hold minions it kills first.
const FRAIL_PARTY_LEVEL := 10
## The bot actions the many-seed test must have used at least once (the brief's coverage).
const REQUIRED: Array[StringName] = [&"explore", &"melee", &"cast", &"item_cast", &"chase", &"chest", &"learn",
	&"stash_bump", &"stash_rebump", &"stash_deposit", &"stash_withdraw", &"allocate", &"descend", &"leave"]

## Style of [method _bot_for]: explores, goes down and leaves from the last floor.
const STYLE_EXPLORER := 0
## Style: uses the stash and leaves from floor 0.
const STYLE_LEAVER := 1
## Style: a frail, reckless ironman who dies in combat.
const STYLE_FRAIL := 2
## Style: never leaves; abandons after WANDER_ROUNDS.
const STYLE_WANDERER := 3
## The run kinds of [method _play]: a random run.
const DAILY_NONE := 0
## An offline daily (x1, its own dungeon id).
const DAILY_OFFLINE := 1
## An online daily (x10).
const DAILY_ONLINE := 2


## A SaveSink over a real SaveService (what SaveManager.run_sink() forwards to), counting the calls.
class ServiceSink extends SaveSink:
	## Commit attempts, successful or not.
	var commits: int = 0
	## Deletion attempts.
	var deletes: int = 0
	var _service: SaveService

	func _init(service: SaveService) -> void:
		_service = service

	## Forwards to SaveService.commit_run.
	func commit_run(profile: PlayerProfile, stash_records: Array) -> String:
		commits += 1
		return _service.commit_run(profile, stash_records)

	## Forwards to SaveService.delete_profile.
	func delete_profile(name: String) -> String:
		deletes += 1
		return _service.delete_profile(name)


## A save file in memory holding one profile created with the starting kit, as SaveManager.create_profile makes it
## (DECISIONS S2), and the runs played from it (RunSession.create over the stored profile and the shared stash).
class SaveWorld extends RefCounted:
	## The file store (fail_writes simulates a failing disk).
	var store: MemoryFileStore = MemoryFileStore.new()
	## The save service, replaced by a fresh one on [method reload] (a new launch).
	var service: SaveService
	## Addition (milestone 22 step 1): the content its runs play (RunFixture.level_free for the long bot runs).
	var game: GameConfig = DB.config

	func _init(ironman: bool, xp: int = 0) -> void:
		service = _open(store)
		var profile := PlayerProfile.create(PROFILE_NAME, "body.human_f", ironman, "2026-10-23")
		StartingKit.grant(profile, DB.config)
		profile.xp = xp
		var error := service.create_profile(profile)
		if not error.is_empty():
			push_error("SaveWorld: the profile could not be created: %s" % error)

	## The stored profile, or null.
	func stored() -> PlayerProfile:
		return service.get_profile(PROFILE_NAME)

	## A run of the default dungeon from the stored profile and stash, committing through a ServiceSink; not started.
	func make_run(run_seed: int, kind: Enums.DungeonKind = Enums.DungeonKind.RANDOM,
			from_network: bool = false) -> RunSession:
		var date := "2026-10-23" if kind == Enums.DungeonKind.DAILY else ""
		var selection := RunSelection.make(PROFILE_NAME, game.default_run.id, run_seed, kind, from_network, date)
		var run := RunSession.create(game, selection, stored(), service.stash_records())
		run.save_sink = ServiceSink.new(service)
		run.def_resolver = DB.get_def
		return run

	## Reopens the save from the store, as the next launch would.
	func reload() -> void:
		service = _open(store)

	static func _open(file_store: MemoryFileStore) -> SaveService:
		var opened := SaveService.new(file_store)
		opened.id_known = func(id: String) -> bool: return DB.get_def(StringName(id)) != null
		opened.reload()
		return opened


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
		var report := _play(_shipped_world(_ironman(style)), SEEDS[i], style, _daily_of(i), true, false)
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
		var again := _play(_shipped_world(_ironman(i % 4)), SEEDS[i], i % 4, _daily_of(i), false, false)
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
	var first := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, DAILY_ONLINE, false, false)
	var second := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, DAILY_ONLINE, false, false)
	var probed := _play(_shipped_world(false), REPLAY_SEED, STYLE_EXPLORER, DAILY_ONLINE, false, true)
	assert_true(int(first["rounds"]) > 50, "the run lasted")
	assert_eq(first["state"], second["state"], "the same seed ends in the same state")
	assert_eq(first["log_md5"], second["log_md5"], "with the same visual log")
	assert_eq(probed["state"], first["state"], "every query asked every round changes nothing")
	assert_eq(probed["log_md5"], first["log_md5"], "and records nothing")
	_report(probed["problems"])


func test_a_failed_save_a_leave_a_reload_and_a_revisit() -> void:
	var world := SaveWorld.new(false)
	var before := world.stored().to_dict()
	var run := world.make_run(SAVE_SEED)
	var events := _listen(run)
	var problems := PackedStringArray()
	_start(run, events, problems, "the first run")
	var bot := RunPlayBot.new(SAVE_SEED)
	bot.leave_floor = 0
	bot.leave_after = 40
	_play_until(run, bot, events, problems, func() -> bool: return bot.wants_to_leave(run), 400)
	assert_true(bot.wants_to_leave(run), "the bot reached the exit door")
	var sink := run.save_sink as ServiceSink
	# A failing disk: the commit fails, the run goes on, nothing is granted or written (S3).
	world.store.fail_writes = true
	var xp := run.profile.xp
	assert_eq(run.request_leave(), "")
	var failed := run.confirm_leave()
	assert_false(failed.ok, "the save failed")
	assert_false(failed.error.is_empty(), "with its reason")
	assert_false(run.ended, "the run goes on")
	assert_eq(run.profile.xp, xp, "no leave XP before a successful commit")
	world.store.fail_writes = false
	world.reload()
	assert_eq(world.stored().to_dict(), before, "nothing reached the disk")
	# The dialog's "Try again": the request is still pending.
	var outcome := run.confirm_leave()
	assert_true(outcome.ok, "the retry saved: %s" % outcome.error)
	assert_eq(outcome.result.end, Enums.RunEnd.LEFT_SAVED)
	# Milestone 22 step 2 (DECISIONS LV13, LV12): the leave XP of the deepest floor's band (a level-1 party's random run).
	var leave_base := FloorBands.leave_xp(run.band(run.deepest() - 1), DB.config.levels, DB.config.progression.leave_xp)
	assert_eq(outcome.result.leave_xp, run.experience.gain_for(leave_base),
			"the leave XP once, x1 for a random run (and the hero's race, AT17)")
	assert_eq(sink.commits, 2, "one failed and one successful commit")
	RunInvariants.check_state(run, problems, "after the leave")
	# A new launch reads exactly what the run kept.
	world.reload()
	var saved := world.stored()
	assert_true(saved.has_visited(run.dungeon_id), "the dungeon is marked visited")
	_assert_same_progress(saved, run.profile)
	assert_eq(_records(world.service.stash_records()), _records(run.stash_commit_records()), "the stash as committed")
	var kept_bag := run.profile.bag.duplicate(true)
	var kept_gear := run.profile.equipment.duplicate(true)
	var kept_skills := run.profile.known_skills.duplicate()
	_dispose(run, events)
	# A revisit keeps nothing and writes nothing.
	var revisit := world.make_run(SAVE_SEED)
	var revisit_events := _listen(revisit)
	_start(revisit, revisit_events, problems, "the revisit")
	assert_false(revisit.leave_info().first_visit, "the dungeon was already completed")
	assert_eq(revisit.leave_info().xp_reward, 0)
	var walker := RunPlayBot.new(SAVE_SEED + 1)
	walker.leave_floor = 0
	walker.use_stash = false
	_play_until(revisit, walker, revisit_events, problems, func() -> bool: return walker.wants_to_leave(revisit), 120)
	var files := world.store.files.duplicate()
	var ops := world.store.op_log.size()
	assert_eq(revisit.request_leave(), "")
	var unsaved := revisit.confirm_leave()
	assert_true(unsaved.ok)
	assert_eq(unsaved.result.end, Enums.RunEnd.LEFT_UNSAVED)
	assert_false(unsaved.result.saved)
	assert_eq(world.store.op_log.size(), ops, "a revisit writes nothing (S3)")
	assert_eq(world.store.files, files)
	_dispose(revisit, revisit_events)
	# The next run restores the hero exactly as saved, without a bag round trip (G21, C6).
	world.reload()
	var next := world.make_run(SEEDS[0])
	var next_events := _listen(next)
	_start(next, next_events, problems, "the next run")
	assert_eq(next.player.inventory.to_records(), kept_bag, "the bag as saved")
	assert_eq(next.player.equipment.to_records(), kept_gear, "the equipment as saved")
	var learned: Array[String] = []
	for skill: SkillDef in next.player.skills.learned():
		learned.append(String(skill.id))
	assert_eq(learned, kept_skills, "the learned skills as saved")
	assert_eq(_records(next.stash.to_records()), _records(world.service.stash_records()), "the shared stash")
	RunInvariants.check_state(next, problems, "the next run")
	_dispose(next, next_events)
	_report(problems)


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
		bot.use_stash = false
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

# Plays one whole run of [param style] (and the run kind [param daily], a DAILY_* constant) from [param run_seed] on
# [param world]'s profile (see the class description): returns {"state", "log_md5", "rounds", "end", "result",
# "tally", "problems"}. [param check] runs the invariants after every step and the ending's checks; [param probe] asks
# every presentation query every round before the bot decides.
func _play(world: SaveWorld, run_seed: int, style: int, daily: int, check: bool, probe: bool) -> Dictionary:
	var stored_before := world.stored().to_dict()
	var stash_before := _records(world.service.stash_records())
	var kind := Enums.DungeonKind.DAILY if daily != DAILY_NONE else Enums.DungeonKind.RANDOM
	var run := world.make_run(run_seed, kind, daily == DAILY_ONLINE)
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
		_check_ending(world, run, style, stored_before, stash_before, events, problems, where)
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
# leaves from the last floor; a leaver that uses the stash and leaves from floor 0; a frail, reckless ironman who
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
			bot.use_stash = false
		STYLE_WANDERER:
			bot.descend_after = 60
	return bot


# True when [param style] plays an ironman profile (the frail hero and the wanderer: their death or abandon deletes
# it, DECISIONS S5).
static func _ironman(style: int) -> bool:
	return style == STYLE_FRAIL or style == STYLE_WANDERER


# The run kind of [constant SEEDS][[param index]] (a DAILY_* constant): the explorers play dailies, online (x10) then
# offline (its own dungeon id, DECISIONS S6); the others play random runs.
static func _daily_of(index: int) -> int:
	if index % 4 != STYLE_EXPLORER:
		return DAILY_NONE
	return DAILY_ONLINE if index < 4 else DAILY_OFFLINE


# Plays rounds of [param bot] (its free commands, then its action) until [param stop] says so, the run ends or
# [param limit] rounds pass, checking every round's batch.
func _play_until(run: RunSession, bot: RunPlayBot, events: Dictionary, problems: PackedStringArray, stop: Callable,
		limit: int) -> void:
	for _step in limit:
		if run.ended or stop.call():
			return
		bot.free_commands(run)
		if stop.call():
			return
		var where := "round %d" % run.turns.round_index
		var batch := _submit(run, events, bot.next_action(run), problems, where)
		if batch != null:
			RunInvariants.check_batch(run, batch, problems, where)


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
# submit), "stash" (every stash_changed value), "lines" (the free-command log lines), "results" (run_ended), "model"
# (the RunReplayModel that [method _start] and [method _submit] feed) and "handlers" (what [method _dispose]
# disconnects). No handler holds the run.
func _listen(run: RunSession) -> Dictionary:
	var batches: Array[VisualBatch] = []
	var stash_events: Array[bool] = []
	var lines := PackedStringArray()
	var results: Array[RunResult] = []
	var on_round := func(batch: VisualBatch) -> void: batches.append(batch)
	var on_stash := func(open: bool) -> void: stash_events.append(open)
	var on_line := func(line: String, _tone: StringName) -> void: lines.append(line)
	var on_end := func(result: RunResult) -> void: results.append(result)
	run.round_resolved.connect(on_round)
	run.stash_changed.connect(on_stash)
	run.message_logged.connect(on_line)
	run.run_ended.connect(on_end)
	return {"batches": batches, "stash": stash_events, "lines": lines, "results": results,
		"model": RunReplayModel.new(),
		"handlers": [[run.round_resolved, on_round], [run.stash_changed, on_stash], [run.message_logged, on_line],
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

# The ending of a finished run against its style and against the save (DECISIONS S3, S4, S5): one RunResult; the
# summary's numbers agree with the run; a first-visit leave is on disk (visited, progress, stash), a revisit, a death
# or an abandon of a normal profile wrote nothing, and an ironman death or abandon deleted the profile; the stash
# events alternate sensibly and every free-command line follows the log rules.
func _check_ending(world: SaveWorld, run: RunSession, style: int, stored_before: Dictionary, stash_before: Array,
		events: Dictionary, problems: PackedStringArray, where: String) -> void:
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
	world.reload()
	var stored := world.stored()
	match run.end_kind:
		Enums.RunEnd.LEFT_SAVED:
			if stored == null or not stored.has_visited(run.dungeon_id):
				problems.append("%s: the leave did not mark %s visited" % [where, run.dungeon_id])
			else:
				var mismatch := _progress_mismatch(stored, run.profile)
				if not mismatch.is_empty():
					problems.append("%s: the save differs from the run: %s" % [where, mismatch])
			if _records(world.service.stash_records()) != _records(run.stash_commit_records()):
				problems.append("%s: the saved stash differs from the run's" % where)
			if not result.saved or result.leave_xp <= 0:
				problems.append("%s: a saved leave without its XP" % where)
		_:
			var deleted := run.profile.ironman and run.end_kind != Enums.RunEnd.LEFT_UNSAVED
			if deleted:
				if stored != null or not result.profile_deleted:
					problems.append("%s: the ironman profile survived its %s" % [where, Enums.RunEnd.keys()[run.end_kind]])
			elif stored == null or stored.to_dict() != stored_before:
				problems.append("%s: a %s changed the save" % [where, Enums.RunEnd.keys()[run.end_kind]])
			if _records(world.service.stash_records()) != stash_before:
				problems.append("%s: an unsaved run changed the stash" % where)
	var stash_events: Array[bool] = events["stash"]
	for i in range(1, stash_events.size()):
		if not stash_events[i] and not stash_events[i - 1]:
			problems.append("%s: the stash closed twice in a row" % where)
	if not stash_events.is_empty() and stash_events[stash_events.size() - 1]:
		problems.append("%s: the run ended with the stash open" % where)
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


# "" when [param saved] holds the progress of [param working] (DECISIONS S3: what a first-visit leave keeps), else
# the first difference.
static func _progress_mismatch(saved: PlayerProfile, working: PlayerProfile) -> String:
	var a := saved.to_dict()
	var b := working.to_dict()
	for key: String in ["level", "xp", "skill_points", "strength", "dexterity", "intellect", "bag", "equipment",
			"known_skills", "visited", "unknown"]:
		if a[key] != b[key]:
			return "%s: %s against %s" % [key, a[key], b[key]]
	return ""


func _assert_same_progress(saved: PlayerProfile, working: PlayerProfile) -> void:
	assert_eq(_progress_mismatch(saved, working), "", "the save holds the run's progress")


# [param records] as save.json stores them (PlayerProfile.item_record), for comparisons across a reload.
static func _records(records: Array) -> Array:
	var out: Array = []
	for value: Variant in records:
		if value is Dictionary:
			out.append(PlayerProfile.item_record(value))
	return out


# Fails with the first problems of [param problems], if any.
func _report(problems: PackedStringArray) -> void:
	if problems.is_empty():
		return
	var shown := problems.slice(0, MAX_SHOWN)
	fail("%d problem(s):\n%s" % [problems.size(), "\n".join(shown)])
