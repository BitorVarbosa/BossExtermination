class_name AutoplayChecker
extends RefCounted
## The checks of one autoplay run (M17 integration; ARCHITECTURE §6, §7.10, §13; DECISIONS G15, T6; UI_DESIGN 6.8,
## 8.1): after every round, the round's batch (RunInvariants.check_batch) and the replay model of the views
## (RunReplayModel: no event names a view the replay cannot have, the views match the floor); whenever the replay has
## caught up, the state (RunInvariants.check_state), the views on screen (every EntityView on its entity's cell, one
## view per entity standing on the floor, the fog rule G15: a living thing out of view is hidden, one in view shown,
## remembered props stay drawn, a lurker is always hidden) and the HUD's shown state (HP, mana, level, XP, floor, the turn counter and the log
## round) against the run; and every engine error or warning logged meanwhile (AutoplayErrors). It also hashes every
## batch (RunFixture.batch_text) into the run's checksum, so the same seed and mode can be compared.
##
## Pure observer: it reads the run, the views and the HUD, never changes them. Problems are readable lines prefixed
## with where they happened; the caller caps what it prints.

## The most problems one run keeps (the rest are counted).
const MAX_PROBLEMS := 120
## HP and mana slack between the HUD's bars and the run.
const EPSILON := 0.01

## The run's problems, in order.
var problems: PackedStringArray = PackedStringArray()
## Problems beyond [constant MAX_PROBLEMS].
var dropped: int = 0
## Rounds checked (batches seen).
var rounds_checked: int = 0
## Caught-up checks made (state, views, HUD).
var screens_checked: int = 0
## The deepest floor index seen.
var deepest: int = 0
## The floor changes seen.
var floor_changes: int = 0
## Engine messages logged during the run.
var engine_messages: int = 0
## ReplayPlayer.caught_up emissions seen.
var caught_ups: int = 0

var _ctx: DungeonContext = null
var _run: RunSession = null
var _errors: AutoplayErrors = null
var _model: RunReplayModel = RunReplayModel.new()
var _hash: HashingContext = HashingContext.new()
var _label: String = ""
var _last_round_seen: int = -1
var _screen_round: int = -2


## Starts checking [param ctx]'s run: seeds the view model from the floor the opening batch shows (the opening batch
## is already queued when the scene hands the context over), then follows round_resolved and caught_up.
## [param errors] is the soak's engine log capture; [param label] prefixes every problem.
func bind(ctx: DungeonContext, errors: AutoplayErrors, label: String) -> void:
	_ctx = ctx
	_run = ctx.run
	_errors = errors
	_label = label
	_hash.start(HashingContext.HASH_MD5)
	for e: Entity in _run.current_floor.occupancy.entities():
		if e.life != Enums.LifeState.REMOVED:
			_model.views[e.id] = true
	_hash_text("opening floor=%d hero=%s" % [_run.floor_index, _run.player.cell])
	_run.round_resolved.connect(_on_round_resolved)
	ctx.replay.caught_up.connect(_on_caught_up)
	ctx.messages.line_added.connect(_on_line_added)


## Stops following the run (before the scene frees it).
func unbind() -> void:
	if _run != null and _run.round_resolved.is_connected(_on_round_resolved):
		_run.round_resolved.disconnect(_on_round_resolved)
	if _ctx != null and _ctx.replay != null and _ctx.replay.caught_up.is_connected(_on_caught_up):
		_ctx.replay.caught_up.disconnect(_on_caught_up)
	if _ctx != null and _ctx.messages != null and _ctx.messages.line_added.is_connected(_on_line_added):
		_ctx.messages.line_added.disconnect(_on_line_added)
	_ctx = null
	_run = null


## Adds a problem (prefixed with the run's label and the round).
func add(text: String) -> void:
	if AutoplayDriver.tracing:
		print("TRACE PROBLEM %s r%d: %s" % [_label, _round(), text])
	if problems.size() >= MAX_PROBLEMS:
		dropped += 1
		return
	problems.append("%s r%d: %s" % [_label, _round(), text])


## Adds every problem of [param list] (already prefixed by RunInvariants' "where").
func add_all(list: PackedStringArray) -> void:
	for text: String in list:
		if problems.size() >= MAX_PROBLEMS:
			dropped += 1
		else:
			problems.append("%s %s" % [_label, text])


## The engine messages logged since the last call become problems.
func collect_engine(where: String) -> void:
	if _errors == null:
		return
	for message: String in _errors.take():
		engine_messages += 1
		add("engine %s: %s" % [where, message])


## Checks the state now (RunInvariants.check_state): the caller does it after free commands, which have no batch.
func check_state(where: String) -> void:
	if _run == null:
		return
	var found := PackedStringArray()
	RunInvariants.check_state(_run, found, "r%d %s" % [_round(), where])
	add_all(found)


## The full screen check (state, views, HUD), when the picture shows the simulation: no batch queued or playing.
## Returns false when the replay has not caught up (nothing is checked then). With [param once_per_round] it is
## skipped when this round's screen was already checked (the caught-up check and the rest that follows it).
func check_screen(where: String, once_per_round: bool = false) -> bool:
	if _ctx == null or _run == null or _ctx.replay == null:
		return false
	if _ctx.replay.is_busy() or _ctx.replay.pending_batches() > 0:
		return false
	if once_per_round and _screen_round == _round():
		return true
	_screen_round = _round()
	screens_checked += 1
	check_state(where)
	_check_views(where)
	if not _run.ended:
		_check_hud(where)
	return true


## Hashes [param text] into the run's checksum (the player adds its run-level facts).
func hash_text(text: String) -> void:
	_hash_text(text)


## The run's checksum: every batch and every fact hashed so far.
func checksum() -> String:
	return _hash.finish().hex_encode()


# --- signals ------------------------------------------------------------------------------------------------------


func _on_round_resolved(batch: VisualBatch) -> void:
	rounds_checked += 1
	var where := "r%d" % batch.round_index
	var found := PackedStringArray()
	RunInvariants.check_batch(_run, batch, found, where)
	_model.apply_batch(batch, found, where)
	_model.check_against(_run, found, where)
	add_all(found)
	if batch.floor_changed:
		floor_changes += 1
	deepest = maxi(deepest, _run.floor_index)
	if batch.round_index <= _last_round_seen:
		add("round %d resolved after round %d" % [batch.round_index, _last_round_seen])
	_last_round_seen = batch.round_index
	_hash_text(RunFixture.batch_text(batch))


# Every line the message log takes (replayed, free commands, the UI's refusals and stop reasons) follows UI_DESIGN 8.5.
func _on_line_added(entry: Dictionary) -> void:
	var lint := RunInvariants.log_line_problem(str(entry.get("text", "")))
	if not lint.is_empty():
		add("the message log took %s" % lint)


func _on_caught_up() -> void:
	caught_ups += 1
	check_screen("caught up")
	collect_engine("while playing")


# --- views (UI_DESIGN 8.1 step 6; DECISIONS G15, T6) --------------------------------------------------------------


func _check_views(where: String) -> void:
	var world := _ctx.world
	var dfloor := _run.current_floor
	if world == null or dfloor == null:
		return
	var standing: Dictionary[int, Entity] = {}
	for e: Entity in dfloor.occupancy.entities():
		if e.life != Enums.LifeState.REMOVED:
			standing[e.id] = e
	var shown: Dictionary[int, bool] = {}
	for view: EntityView in world.views():
		var id := view.entity_id
		if shown.has(id):
			add("%s: two views of #%d" % [where, id])
		shown[id] = true
		var e: Entity = standing.get(id)
		if e == null:
			var gone := _run.registry.find_any(id)
			add("%s: the view of #%d %s stays on screen but the entity is not on the floor" % [where, id,
				gone.display_name() if gone != null else "?"])
			continue
		if view.cell != e.cell:
			add("%s: the view of #%d %s shows cell %s, the entity stands on %s" % [where, id, e.display_name(),
				view.cell, e.cell])
		elif view.target_position() != world.cell_to_world(e.cell):
			add("%s: the view of #%d %s rests at %s, its cell %s is at %s" % [where, id, e.display_name(),
				view.target_position(), e.cell, world.cell_to_world(e.cell)])
		if e == _run.player:
			if view.fog_hidden:
				add("%s: the hero's view is hidden by the fog" % where)
			continue
		var in_view := dfloor.is_visible(e.cell)
		var remembered := e.seen and view.is_remembered()
		# A lurker waiting unseen (Entity.lurking, DECISIONS CU9; a hidden trap, FR6) is hidden wherever it stands, as
		# DungeonView and ReplayPlayer draw it: in view, it is still hidden.
		var expect_hidden := e.lurking or (not in_view and not remembered)
		if view.fog_hidden != expect_hidden:
			add("%s: G15: #%d %s at %s (%s, %s) is %s" % [where, id, e.display_name(), e.cell,
				"in view" if in_view else "out of view", "remembered" if remembered else "not remembered",
				"hidden" if view.fog_hidden else "shown"])
		if e.is_alive() != view.alive:
			add("%s: #%d %s is %s but its view shows it %s" % [where, id, e.display_name(),
				"alive" if e.is_alive() else "dead", "alive" if view.alive else "dead"])
	for id: int in standing:
		if not shown.has(id):
			var e: Entity = standing[id]
			add("%s: #%d %s stands on %s without a view" % [where, id, e.display_name(), e.cell])
	var replay_ids := _ctx.replay.view_ids()
	if replay_ids.size() != shown.size():
		add("%s: the replay knows %d views, the world shows %d" % [where, replay_ids.size(), shown.size()])


# --- HUD (UI_DESIGN 3.3, contract 6) ------------------------------------------------------------------------------


func _check_hud(where: String) -> void:
	var hud := _ctx.hud
	if hud == null or not is_instance_valid(hud):
		return
	var state := hud.shown_state()
	var round_index := _run.turns.round_index
	var mismatches := PackedStringArray()
	if int(state.get("round", -1)) != round_index:
		mismatches.append("turn %s (run %d)" % [state.get("round"), round_index])
	if int(state.get("floor", -1)) != _run.floor_index:
		mismatches.append("floor %s (run %d)" % [state.get("floor"), _run.floor_index])
	if int(state.get("level", -1)) != _run.profile.level:
		mismatches.append("level %s (run %d)" % [state.get("level"), _run.profile.level])
	if int(state.get("xp", -1)) != _run.profile.xp:
		mismatches.append("xp %s (run %d)" % [state.get("xp"), _run.profile.xp])
	if int(state.get("log_round", -1)) != round_index:
		mismatches.append("log round %s (run %d)" % [state.get("log_round"), round_index])
	var hero := _run.player
	var vitals := hud.sidebar().vitals() if hud.sidebar() != null else null
	if hero != null and hero.stats != null and vitals != null:
		var hp := vitals.health_bar()
		var mana := vitals.mana_bar()
		if absf(hp.current - hero.stats.hp.current) > EPSILON or absf(hp.maximum - hero.stats.hp.maximum()) > EPSILON:
			mismatches.append("HP %.2f/%.2f (run %.2f/%.2f)" % [hp.current, hp.maximum, hero.stats.hp.current,
				hero.stats.hp.maximum()])
		if absf(mana.current - hero.stats.mana.current) > EPSILON \
				or absf(mana.maximum - hero.stats.mana.maximum()) > EPSILON:
			mismatches.append("mana %.2f/%.2f (run %.2f/%.2f)" % [mana.current, mana.maximum, hero.stats.mana.current,
				hero.stats.mana.maximum()])
	var in_view := hud.in_view()
	if in_view != null:
		var expected := PackedInt32Array()
		for e: Entity in InViewList.hostiles_in_order(_run):
			expected.append(e.id)
		if in_view.entity_ids() != expected:
			mismatches.append("in view %s (run %s)" % [in_view.entity_ids(), expected])
	if _ctx.messages != null and _ctx.messages.latest_round() > round_index:
		mismatches.append("a log line dated round %d (run %d)" % [_ctx.messages.latest_round(), round_index])
	if not mismatches.is_empty():
		add("%s: the HUD shows %s" % [where, ", ".join(mismatches)])


# --- helpers ------------------------------------------------------------------------------------------------------


func _round() -> int:
	return _run.turns.round_index if _run != null and _run.turns != null else -1


func _hash_text(text: String) -> void:
	_hash.update((text + "\n").to_utf8_buffer())
