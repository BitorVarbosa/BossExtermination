class_name AutoplayPlayer
extends RefCounted
## Plays one whole autoplay run through the real dungeon scene (M17 integration; ARCHITECTURE §13; UI_DESIGN 6.8,
## Appendix B 11): starts the scene for an AutoplaySpec, lets RunPlayBot choose every turn action from RunQueries (its
## traits set by the spec's style), plays it through the spec's mode (AutoplayDriver: api; AutoplayKeys; AutoplayMouse)
## together with the free commands and the other actions of 6.2 (AutoplayChores), and checks the run all the way
## (AutoplayChecker after every round and whenever the replay caught up; engine messages; soft-locks: input must
## return after every command; a bot that keeps repeating a command nothing accepts). The run ends by death, by the
## exit door's leave dialog, or by the escape menu's abandon at the round cap; then the end transition must hand on a
## RunResult whose numbers agree with the run, and the save sink must show exactly that ending.

## Commands in a row that resolve nothing before the run is stopped as stuck.
const STUCK_LIMIT := 6
## The longest the screen may take to come to rest after a command with no round resolving meanwhile, in seconds.
const SETTLE_INSTANT := 10.0
const SETTLE_NORMAL := 30.0
## The longest the end transition may take to hand the result on, in seconds.
const END_WAIT := 20.0
## The orphan nodes a run may leave over its start (pooled tooltips and the like); more means a leak.
const ORPHAN_SLACK := 64

var _spec: AutoplaySpec = null
var _tree: SceneTree = null
var _errors: AutoplayErrors = null
var _report: AutoplayReport = null
var _end_result: RunResult = null
var _end_state: String = ""
var _end_facts: Dictionary = {}


## A player of [param spec] on [param tree], reporting engine messages from [param errors].
func _init(spec: AutoplaySpec, tree: SceneTree, errors: AutoplayErrors) -> void:
	_spec = spec
	_tree = tree
	_errors = errors


## Plays the run and returns its report (the scene is freed before it returns).
func play() -> AutoplayReport:
	var started := Time.get_ticks_msec()
	_report = AutoplayReport.new()
	_report.spec = _spec
	_errors.take()
	var stage := AutoplayStage.make(_tree, _spec)
	if stage == null:
		_report.problems.append("run %d: the dungeon scene started no run" % _spec.index)
		return _report
	var checker := AutoplayChecker.new()
	checker.bind(stage.ctx, _errors, "run %d" % _spec.index)
	if AutoplayStage.is_headless():
		var shown := Vector2i(_tree.root.get_visible_rect().size)
		if shown != stage.canvas:
			checker.add("the run lays out on a %dx%d canvas, not its own %dx%d" % [shown.x, shown.y, stage.canvas.x,
				stage.canvas.y])
	var driver := _driver_for(_spec.mode)
	driver.setup(_spec, stage, _report, _tree)
	var bot := configure_bot(_spec, stage.run)
	var chores := AutoplayChores.new(_spec)
	stage.run.run_ended.connect(_on_run_ended.bind(stage.run, stage.sink))
	var settle_limit := SETTLE_INSTANT if _spec.speed == AutoplaySpec.SPEED_INSTANT else SETTLE_NORMAL
	var orphans_start := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var floor_seen := stage.run.floor_index
	if not await driver.settle(settle_limit):
		checker.add("soft-lock: the opening batch never finished playing")
	checker.check_screen("start")
	checker.collect_engine("at the start")
	var stuck := 0
	var stayed := false
	var rested_round := driver.round_index()
	var rested_caught_ups := checker.caught_ups
	var rng := SeedService.new(_spec.run_seed).stream("autoplay.player")
	while not driver.run_over():
		if not await driver.settle(settle_limit):
			checker.add("soft-lock: the screen never came to rest (%s)" % _busy_text(driver))
			break
		if driver.run_over():
			break
		# Every round played since the last rest must have ended with the replay's caught_up (the HUD and the windows
		# refresh there, contract 5).
		if driver.round_index() > rested_round and checker.caught_ups == rested_caught_ups:
			checker.add("rounds %d-%d played but the replay never emitted caught_up" % [rested_round + 1,
				driver.round_index()])
		rested_round = driver.round_index()
		rested_caught_ups = checker.caught_ups
		_take_issues(driver, checker)
		await _tidy(driver, checker)
		checker.check_screen("idle", true)
		checker.collect_engine("between rounds")
		if stage.run.floor_index != floor_seen:
			floor_seen = stage.run.floor_index
			var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			if orphans > orphans_start + ORPHAN_SLACK:
				checker.add("%d orphan nodes on floor %d (%d at the start)" % [orphans, floor_seen + 1, orphans_start])
		if driver.round_index() >= _spec.max_rounds:
			_report.count(&"cap_abandon")
			_snapshot(stage.run, stage.sink)
			if not await driver.abandon():
				checker.add("the escape menu's abandon did not end the run")
			break
		# The free commands of this moment (G20): RunSession's command methods in the api mode, keys or clicks else.
		if _spec.mode == AutoplaySpec.MODE_API:
			bot.free_commands(stage.run)
		else:
			await chores.free_commands(driver, bot)
		if driver.run_over():
			break
		checker.check_screen("after the free commands")
		var extra := await chores.extra(driver)
		if driver.run_over():
			break
		if extra != &"":
			continue
		if bot.wants_to_leave(stage.run):
			var stay_first := not stayed and _spec.run_seed % 2 == 0
			stayed = true
			_snapshot(stage.run, stage.sink)
			if not await driver.leave(stay_first):
				checker.add("the leave dialog did not end the run on the exit door")
				break
			continue
		await chores.maybe_inspect(driver)
		await chores.maybe_look_nearest(driver)
		if driver.run_over():
			break
		var tally_before: Dictionary[StringName, int] = bot.tally.duplicate()
		var action := bot.next_action(stage.run)
		var far := await _far_action(driver, bot, tally_before, rng, stage)
		if far == AutoplayDriver.DONE:
			stuck = 0
			continue
		if driver.run_over():
			break
		if action is WaitAction:
			var step := unstick(stage.run)
			if step != null:
				action = step
				_report.count(&"unstick")
		var intent := driver.intent_of(action)
		var outcome := await driver.act(intent)
		if outcome == AutoplayDriver.DONE:
			stuck = 0
			if intent["kind"] == AutoplayDriver.STEP:
				await _buffered_step(driver, bot, checker, rng)
			continue
		stuck += 1
		var what := "%s %s" % [intent["kind"], _action_text(action)]
		if outcome == AutoplayDriver.REFUSED and (driver.refused_by_core() or _spec.mode == AutoplaySpec.MODE_API):
			checker.add("the validated %s was refused: %s" % [what, driver.last_refusal])
		elif outcome == AutoplayDriver.NOTHING:
			checker.add("the %s resolved no round" % what)
		if stuck >= STUCK_LIMIT:
			checker.add("stuck: %d commands in a row resolved nothing (last: %s)" % [stuck, what])
			break
	for kind: StringName in bot.tally:
		_report.count(StringName("bot:%s" % kind), bot.tally[kind])
	_take_issues(driver, checker)
	await _finish(stage, checker, driver)
	_report.seconds = (Time.get_ticks_msec() - started) / 1000.0
	return _report


## The bot of [param spec]'s style over [param run] (RunPlayBot's traits; its choices follow the run seed).
static func configure_bot(spec: AutoplaySpec, run: RunSession) -> RunPlayBot:
	var bot := RunPlayBot.new(spec.run_seed)
	var last := run.floor_count() - 1
	match spec.style:
		AutoplaySpec.STYLE_EXPLORER:
			bot.leave_floor = last
			bot.leave_after = 0
			bot.descend_after = 60
		AutoplaySpec.STYLE_LEAVER:
			bot.leave_floor = 0
			bot.leave_after = 40
		AutoplaySpec.STYLE_RECKLESS:
			bot.reckless = true
			bot.use_stash = false
			bot.descend_after = 30
		AutoplaySpec.STYLE_CHORES:
			bot.leave_floor = last
			bot.leave_after = 120
			bot.descend_after = 90
		AutoplaySpec.STYLE_WANDERER:
			bot.descend_after = 70
	return bot


## A step toward the nearest open frontier when the bot would only wait with no hostile in view (RunBot.frontier_cell
## counts a pillar or a chest that borders unexplored cells as a frontier it can never step onto, so the bot would
## wait beside it for the rest of the run), or null.
static func unstick(run: RunSession) -> Action:
	if not RunPlayBot.visible_hostiles(run).is_empty():
		return null
	var goal := open_frontier(run)
	if goal == RunBot.NO_CELL:
		return null
	var path := run.queries.travel_path(goal)
	if path.is_empty() or run.queries.bump_hint(path[0]) != RunQueries.HINT_MOVE:
		return null
	var step := MoveAction.new(path[0])
	return step if step.validate(run, run.player).is_empty() else null


## The nearest explored cell the hero can stand on (walkable, no blocker the player knows of) that borders an
## unexplored walkable cell, by a breadth-first search over such cells (8-way, no corner cutting); RunBot.NO_CELL when
## the floor holds nothing more to explore.
static func open_frontier(run: RunSession) -> Vector2i:
	var dfloor := run.current_floor
	var start := run.player.cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != start and _borders_unexplored(dfloor, c):
			return c
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			if not _known_blocker(run, n):
				queue.append(n)
	return RunBot.NO_CELL


static func _borders_unexplored(dfloor: DungeonFloor, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if dfloor.in_bounds(n) and dfloor.is_walkable(n) and not dfloor.is_explored(n):
			return true
	return false


static func _known_blocker(run: RunSession, c: Vector2i) -> bool:
	for e: Entity in run.current_floor.occupancy.at(c):
		if e != run.player and e.blocks_cell() and e.seen and not e.can_move:
			return true
	return false


# The bot's step serves a longer goal now and then played the long way, as a player would (UI_DESIGN 6.2, 6.5): a
# chase becomes a travel to the hostile and an attack, a step toward the stairs becomes `>` from afar (or a click on
# the stairs), a step toward the exit door becomes `<` from afar (or a click on the door) and its leave dialog.
# Returns DONE when it played one (the bot's own step is then skipped), else NOTHING.
func _far_action(driver: AutoplayDriver, bot: RunPlayBot, tally_before: Dictionary[StringName, int], rng: SeededRng,
		stage: AutoplayStage) -> StringName:
	var run := stage.run
	var before := driver.round_index()
	if _grew(bot, tally_before, &"chase") and rng.chance(0.25):
		var target := _nearest_hostile(run)
		if target != null and Dir8.chebyshev(run.player.cell, target.cell) >= 2:
			var outcome := await driver.attack_far(target.id)
			_report.count(&"far_attack" if outcome == AutoplayDriver.DONE else &"far_attack_none")
			return _played(driver, before, outcome)
	if _grew(bot, tally_before, &"to_stairs") and run.can_descend() and rng.chance(0.3):
		var outcome := await driver.descend_far()
		_report.count(&"far_descend" if outcome == AutoplayDriver.DONE else &"far_descend_none")
		return _played(driver, before, outcome)
	if _grew(bot, tally_before, &"to_exit") and rng.chance(0.3):
		_snapshot(run, stage.sink)
		var left := await driver.leave_far()
		_report.count(&"far_leave" if left else &"far_leave_none")
		return _played(driver, before, AutoplayDriver.DONE if left else AutoplayDriver.NOTHING)
	return AutoplayDriver.NOTHING


# A long action that played a round (or ended the run) replaces the bot's step, whose decision is stale now.
static func _played(driver: AutoplayDriver, before: int, outcome: StringName) -> StringName:
	if driver.run_over() or driver.round_index() > before:
		return AutoplayDriver.DONE
	return outcome


static func _grew(bot: RunPlayBot, before: Dictionary[StringName, int], kind: StringName) -> bool:
	return bot.tally.get(kind, 0) > before.get(kind, 0)


# The nearest visible hostile (Chebyshev, then registration order: the one RunPlayBot chases), or null.
static func _nearest_hostile(run: RunSession) -> Entity:
	var best: Entity = null
	var best_distance := 1 << 30
	for e: Entity in RunPlayBot.visible_hostiles(run):
		var distance := Dir8.chebyshev(run.player.cell, e.cell)
		if distance < best_distance:
			best = e
			best_distance = distance
	return best


# UI_DESIGN 6.8 at the Normal speed in the keys mode: now and then the next step is pressed while the last one's
# replay still plays, so it is buffered (the replay fast-forwards) and submitted when the replay ends. It may be refused
# with the 6.8 reasons (a hostile stepped into the cell meanwhile), never turned into another command.
func _buffered_step(driver: AutoplayDriver, bot: RunPlayBot, checker: AutoplayChecker, rng: SeededRng) -> void:
	if _spec.mode != AutoplaySpec.MODE_KEYS or _spec.speed != AutoplaySpec.SPEED_NORMAL or driver.run_over():
		return
	if not driver.ctx.replay.is_busy() or not rng.chance(0.35):
		return
	var action := bot.next_action(driver.run)
	if not (action is MoveAction):
		return
	var outcome := await (driver as AutoplayKeys).step_now((action as MoveAction).to)
	_report.count(&"buffered_step")
	if outcome == AutoplayDriver.REFUSED and driver.last_refusal.begins_with("Stopped:"):
		_report.count(&"buffered_step_stopped")
	elif outcome != AutoplayDriver.DONE:
		checker.add("a buffered step to %s %s: %s" % [(action as MoveAction).to, outcome, driver.last_refusal])


# --- the end ------------------------------------------------------------------------------------------------------


# Waits for the end transition, checks the result against the run and the sink, frees the scene.
func _finish(stage: AutoplayStage, checker: AutoplayChecker, driver: AutoplayDriver) -> void:
	if not stage.run.ended:
		checker.add("the run never ended")
	else:
		var deadline := Time.get_ticks_msec() + int(END_WAIT * 1000.0)
		while not stage.is_finished() and Time.get_ticks_msec() < deadline:
			await _tree.process_frame
		if not stage.is_finished():
			checker.add("soft-lock: the end transition never handed the result on")
	checker.collect_engine("at the end")
	_check_result(stage, checker)
	for refusal: String in driver.core_refusals:
		_report.count(&"core_refusal")
		if _spec.mode == AutoplaySpec.MODE_API:
			continue
		_report.gap("%s: command refused by the core" % _spec.mode, refusal)
	checker.hash_text(_end_state)
	_report.checksum = checker.checksum()
	_report.rounds = int(_end_facts.get("rounds", driver.round_index()))
	_report.floors = int(_end_facts.get("floors", checker.deepest + 1))
	_report.problems = checker.problems
	_report.dropped = checker.dropped
	_report.count(&"rounds_checked", checker.rounds_checked)
	_report.count(&"screens_checked", checker.screens_checked)
	checker.unbind()
	driver.teardown()
	stage.dispose()
	_end_result = null


# The RunResult handed on must be the run's own, with numbers that agree with the run; the sink must show the ending.
func _check_result(stage: AutoplayStage, checker: AutoplayChecker) -> void:
	if _end_result == null:
		return
	if _end_facts.is_empty():
		checker.add("the run ended with no snapshot of its end")
		return
	var result := _end_result
	_report.outcome = Enums.RunEnd.keys()[result.end]
	_report.kills = result.kills
	_report.xp_gained = result.xp_gained
	_report.levels_gained = result.levels_gained
	if stage.ended.size() != 1 or stage.ended[0] != result:
		checker.add("the end handed on %d results (the run's own: %s)" % [stage.ended.size(),
			not stage.ended.is_empty() and stage.ended[0] == result])
	var mismatches := PackedStringArray()
	if result.end != int(_end_facts["end"]):
		mismatches.append("end %d (run %d)" % [result.end, _end_facts["end"]])
	if result.rounds != int(_end_facts["rounds"]):
		mismatches.append("rounds %d (run %d)" % [result.rounds, _end_facts["rounds"]])
	if result.floors_reached != int(_end_facts["floors"]):
		mismatches.append("floors %d (run %d)" % [result.floors_reached, _end_facts["floors"]])
	if result.kills != int(_end_facts["kills"]):
		mismatches.append("kills %d (run %d)" % [result.kills, _end_facts["kills"]])
	if result.floor_count != int(_end_facts["floor_count"]):
		mismatches.append("floor count %d (run %d)" % [result.floor_count, _end_facts["floor_count"]])
	if result.end_level - result.start_level != result.levels_gained:
		mismatches.append("levels %d -> %d but %d gained" % [result.start_level, result.end_level,
			result.levels_gained])
	if result.run_seed != _spec.run_seed or result.date_text != (_spec.date if _spec.daily else ""):
		mismatches.append("seed %d date '%s'" % [result.run_seed, result.date_text])
	if not mismatches.is_empty():
		checker.add("the result disagrees with the run: %s" % ", ".join(mismatches))
	var sink := stage.sink
	var commits := int(_end_facts.get("commits", sink.commit_count()))
	var deletes := int(_end_facts.get("deletes", sink.deletes.size()))
	match result.end:
		Enums.RunEnd.LEFT_SAVED:
			if commits != 1 or not result.saved or result.leave_xp <= 0:
				checker.add("a saved leave with %d commits, saved %s, leave XP %d" % [commits, result.saved,
					result.leave_xp])
		Enums.RunEnd.DIED, Enums.RunEnd.ABANDONED:
			if result.end == Enums.RunEnd.DIED and result.cause_of_death.is_empty():
				checker.add("a death without its cause")
			if commits != 0:
				checker.add("a %s committed the save" % _report.outcome)
			if _spec.ironman != (deletes == 1) or _spec.ironman != result.profile_deleted:
				checker.add("an %s %s: %d deletions, profile_deleted %s" % ["ironman" if _spec.ironman else "normal",
					_report.outcome, deletes, result.profile_deleted])
	if stage.quits != 0:
		checker.add("quitting was asked %d times" % stage.quits)


# The run as it ended. DungeonScene finishes an abandon or an unsaved leave inside run_ended itself (it disposes the
# run before this later listener runs: reported to M15), so those keep the snapshot taken right before the command.
func _on_run_ended(result: RunResult, run: RunSession, sink: FakeSaveSink) -> void:
	_end_result = result
	if run.turns != null and run.registry != null:
		_snapshot(run, sink)
	_end_facts["end"] = run.end_kind
	_end_facts["commits"] = sink.commit_count()
	_end_facts["deletes"] = sink.deletes.size()


# The facts the end is checked against and the state hashed into the checksum (RunFixture.state_text).
func _snapshot(run: RunSession, sink: FakeSaveSink) -> void:
	_end_state = RunFixture.state_text(run)
	_end_facts = {"end": run.end_kind, "rounds": run.turns.round_index, "floors": run.floor_index + 1,
		"kills": run.tracker.kills, "floor_count": run.floor_count(), "commits": sink.commit_count(),
		"deletes": sink.deletes.size()}


# --- helpers ------------------------------------------------------------------------------------------------------


func _driver_for(mode: StringName) -> AutoplayDriver:
	match mode:
		AutoplaySpec.MODE_KEYS:
			return AutoplayKeys.new()
		AutoplaySpec.MODE_MOUSE:
			return AutoplayMouse.new()
	return AutoplayDriver.new()


# The problems the driver saw become the run's.
static func _take_issues(driver: AutoplayDriver, checker: AutoplayChecker) -> void:
	for text: String in driver.issues:
		checker.add(text)
	driver.issues.clear()


# Leftovers at rest are defects of a module (a dialog left open, targeting still active): each is reported and closed
# so the run can go on.
func _tidy(driver: AutoplayDriver, checker: AutoplayChecker) -> void:
	var ctx := driver.ctx
	if not driver.alive():
		return
	if ctx.targeting.is_active():
		checker.add("targeting stayed active at rest (%s)" % ctx.targeting.current_skill().id)
		ctx.targeting.cancel()
	if Overlay.has_modal():
		checker.add("a modal stayed open at rest (%s)" % _node_text(Overlay.top_modal()))
		while Overlay.has_modal():
			var top := Overlay.top_modal()
			await driver.close_top_modal()
			if Overlay.top_modal() == top:
				Overlay.pop_modal(top)
	if Overlay.is_context_menu_open():
		checker.add("a context menu stayed open at rest")
		Overlay.close_context_menu()
	if ctx.look.is_active():
		checker.add("look mode stayed active at rest")
		ctx.look.end_look()


static func _node_text(node: Node) -> String:
	if node == null:
		return "null"
	var script := node.get_script() as Script
	var named := String(script.get_global_name()) if script != null else ""
	return "%s %s" % [node.name, named if not named.is_empty() else node.get_class()]


static func _busy_text(driver: AutoplayDriver) -> String:
	if not driver.alive():
		return "the run is gone"
	var ctx := driver.ctx
	return "replay busy %s, %d batches, mover %s, phase %d, modal %s" % [ctx.replay.is_busy(),
		ctx.replay.pending_batches(), ctx.travel.mode(), driver.run.turns.phase, Overlay.has_modal()]


static func _action_text(action: Action) -> String:
	if action == null:
		return "null"
	var script := action.get_script() as Script
	var text := String(script.get_global_name()) if script != null else "Action"
	if action is MoveAction:
		text += " to %s" % (action as MoveAction).to
	elif action is UseSkillAction:
		text += " %s" % (action as UseSkillAction).skill.id
	elif action is UseItemAction:
		text += " uid %d" % (action as UseItemAction).stack_uid
	elif action is InteractAction:
		text += " #%d" % (action as InteractAction).target_id
	return text
