class_name RunSession
extends RefCounted
## The composition root of one run and the presentation's only door into the simulation (ARCHITECTURE §7.1): it owns
## every core service, the floor, the player and the working copy of the profile. The presentation reads its state,
## listens to its notify-only signals and changes it only through submit() (turn actions) and the free commands
## (DECISIONS G20). Replaces Unity's RunController, GameServices and GameContext (turns_run spec §2.14-§2.17).
##
## Lifecycle: [method create] builds the services and the working copy; the game layer injects
## [member def_resolver]; [method start] builds floor 0 and the player and returns the opening batch; every accepted
## [method submit] resolves a round (TurnSystem) and emits round_resolved; the run ends exactly once, through
## [method end_run]: a death (the turn system), a leave ([method confirm_leave]) or [method abandon], which emits
## run_ended with the summary. [method dispose] breaks the object graph when the dungeon scene leaves the tree.
##
## Central feedback (ARCHITECTURE §6.2): the HP, MANA and CONDITIONS visual events are recorded here, from the
## changed signals of every spawned combatant's pools and conditions (followed through EntityFactory.entity_spawned
## and entity_despawned), at the moment they change, so they land in the cast scope and carrier of whatever changed
## them. No other module records those three kinds.
##
## BE phase A2: nothing is saved. DD's save sink, the shared stash, the first-visit gate, ironman deletion, dailies,
## weekend dailies, Colosseum bouts, Abyss descents, the codex and feats were removed; a leave through the exit door
## grants the leave XP and banks the purse into the working copy's treasury, and the run ends.
## BE phase A3: the guild party (its members, orders, stances and cast requests), the pet, stealth (sneaking), the traps
## and the freed prisoners were removed: every run is the hero alone.

## Emitted once per accepted round, after it fully resolved, with its recorded visual batch. TurnSystem emits it
## (it owns the round), hence the warning annotation: the signal is emitted outside this class.
@warning_ignore("unused_signal")
signal round_resolved(batch: VisualBatch)
## Emitted once when the run ends (after that round's round_resolved when the player died).
signal run_ended(result: RunResult)
## Emitted when the player, standing on the exit door, asked to leave (request_leave); the UI opens the dialog.
signal leave_requested(info: LeaveInfo)
## Emitted when the profile's XP, level, points or attributes changed (the HUD and the character sheet). Experience
## and SkillPoints emit it themselves (M6 combat), hence the warning annotation: the signal is emitted outside this
## class, and relaying their own changed signals as well would notify twice.
@warning_ignore("unused_signal")
signal profile_changed
## Proposed addition: a message-log line that belongs to no round, from a free command (UI_DESIGN 8.5), emitted
## when it happens: no batch carries it, so the log appends it at once.
signal message_logged(line: String, tone: StringName)

## Proposed: the refusal of a free command once the run has ended.
const ENDED_REASON := "The run is over."
## Proposed: the refusal of a command on an empty slot.
const EMPTY_SLOT_REASON := "That slot is empty."
## Proposed: the refusal of a command on a slot that does not exist.
const NO_SLOT_REASON := "There is no such slot."
## Proposed: the refusal of a withdrawal or split with no room in the bag (UI_DESIGN 6.12).
const BAG_FULL_REASON := "Your bag is full."
## Proposed: the refusal of a free command without a player or a bag.
const NO_BAG_REASON := "You have no bag."
## Proposed: the refusal of request_leave and confirm_leave away from the exit door.
const NOT_ON_EXIT_REASON := "Stand on the exit door (<) to leave the dungeon."
## Proposed: the refusal of confirm_leave without a pending request.
const NO_REQUEST_REASON := "Ask to leave first."
## Proposed: true: the field of view also reveals the walls that border what the player sees (Fov.compute's
## reveal_walls, a picture-only pass: it adds wall cells, where no entity stands, so Entity.seen and every gameplay
## rule are unchanged; M1 core_util's request).
const REVEAL_WALLS := true

## The run's content root.
var game: GameConfig
## The dungeon type being played.
var config: DungeonRunConfig
## What the menu chose.
var selection: RunSelection
## The working copy of the profile; the stored profile changes only through a commit (DECISIONS S3).
var profile: PlayerProfile
## Name of the stored profile this run came from (the commit and delete key).
var stored_profile_name: String = ""
## The run's named RNG streams (§6.4).
var seeds: SeedService
## The combat stream (crit rolls), shared by the whole run.
var combat_rng: SeededRng
## Addition (DECISIONS AT9; ARCHITECTURE §36.4): the dodge stream ("dodge"), shared by the whole run: one draw per
## dodgeable target with 0 < Evasion < 1 (EffectContext.dodged), so Evasion never moves the combat stream.
var dodge_rng: SeededRng
## Addition (2026-11-14, DECISIONS UL20): the boxes' stream ("box"), shared by the whole run: what each box opened
## holds (BoxFacet.roll), so opening one never moves any other draw.
var box_rng: SeededRng
## Every entity of the run, by id.
var registry: EntityRegistry
## The floor being played.
var current_floor: WorldMap
## 0-based index of [member current_floor].
var floor_index: int = 0
## The player entity (the same object for the whole run).
var player: Entity
## The round loop.
var turns: TurnSystem
## The damage pipeline.
var damage: DamageService
## Death handling.
var deaths: DeathService
## BE phase B0 (GDD §18.3): the run's own hooks, for run-wide notifications that are no one combatant's:
## ENTITY_DYING and ENTITY_DIED (DeathService, with a DeathContext) and VICTIM_ALERTED (DamageService, with an
## AlertContext). Modules register their handlers on it (WorldSession, B7, installs them); DD registers none. Its
## ordinals come from [method next_ordinal], like every combatant's hooks.
var hooks: HookRegistry = HookRegistry.new(next_ordinal)
## Spawns entities and owns the one despawn routine.
var factory: EntityFactory
## Records the current round's visual events.
var recorder: VisualRecorder
## XP and levels.
var experience: Experience
## Attribute points.
var points: SkillPoints
## Pure queries for the presentation.
var queries: RunQueries
## Kills, items found, damage and floors, for the run summary.
var tracker: RunTracker
## True once the run ended.
var ended: bool = false
## How the run ended (NONE while it goes on).
var end_kind: Enums.RunEnd = Enums.RunEnd.NONE
## Set by DescendAction.execute; the turn system calls [method descend] after the player's action (§7.10).
var pending_descend: bool = false
## Proposed: maps a saved definition id (StringName) to its Definition or null. Injected by the game layer
## ([code]DB.get_def[/code]) before start(), because the core never loads content by path (§1); tests pass their own.
var def_resolver: Callable
## Addition (DECISIONS EN20): the run's encounter acts as they happen ([code]{kind, ...}[/code], Encounters' entries),
## for the run result's lines.
var encounter_log: Array[Dictionary] = []

var _ordinal: int = 0
var _started: bool = false
var _leave_pending: bool = false
var _leave_xp_granted: int = 0
var _start_level: int = 1
# The working copy's treasury when the run was created (RunResult.treasury_before).
var _treasury_before: int = 0
var _result: RunResult
# Entity id -> the [source object, signal name, Callable] triples of its central feedback connections.
var _feedback: Dictionary[int, Array] = {}
# While > 0 the central feedback records nothing (the player's build: its intermediate pool values mean nothing).
var _feedback_muted: int = 0


## Creates a run without building anything: its services and the working copy of [param source_profile]; inject
## [member def_resolver] before [method start]. The dungeon type is [param run_selection]'s config id (the default
## run, with a warning, when it is unknown). Null for a missing GameConfig or selection (push_error).
## BE phase B7a: DD's [code]create[/code], renamed so WorldSession (which extends this class until B7b retires DD's
## run) can own [code]WorldSession.create(selection, def_resolver)[/code]: GDScript refuses a static method of the
## same name with another signature in a subclass.
static func create_dungeon(game_config: GameConfig, run_selection: RunSelection,
		source_profile: PlayerProfile) -> RunSession:
	if game_config == null or run_selection == null:
		push_error("RunSession.create_dungeon: a GameConfig and a RunSelection are required")
		return null
	var run := RunSession.new()
	run.game = game_config
	run.selection = run_selection
	run.config = game_config.find_run_config(run_selection.config_id)
	if run.config == null:
		run.config = game_config.default_run
		push_warning("RunSession.create_dungeon: unknown dungeon '%s'; the default run is played"
				% run_selection.config_id)
	if source_profile != null:
		run.profile = source_profile.duplicate_deep()
		run.stored_profile_name = source_profile.name
	else:
		push_warning("RunSession.create_dungeon: no profile; a blank one is played")
		run.profile = PlayerProfile.create(run_selection.profile_name, "", false, "")
		run.stored_profile_name = run_selection.profile_name
	run._start_level = run.profile.level
	run._treasury_before = run.profile.gold
	run.seeds = SeedService.new(run_selection.run_seed)
	run.combat_rng = run.seeds.stream(SeedService.COMBAT)
	run.dodge_rng = run.seeds.stream(SeedService.DODGE)
	run.box_rng = run.seeds.stream(SeedService.BOX)
	run.registry = EntityRegistry.new()
	run.recorder = VisualRecorder.new()
	run.tracker = RunTracker.new()
	run.turns = TurnSystem.new(run)
	run.factory = EntityFactory.new(run)
	run.damage = DamageService.new(run)
	run.deaths = DeathService.new(run)
	run.experience = Experience.new(run)
	run.points = SkillPoints.new(run)
	run.queries = RunQueries.new(run)
	run.factory.entity_spawned.connect(run._on_entity_spawned)
	run.factory.entity_despawned.connect(run._on_entity_despawned)
	return run


## Builds floor 0 and the player (PlayerBuilder, at the floor's spawn) and returns the opening batch: every SPAWN of
## floor 0, the player's, then "You enter {dungeon}, floor 1 of {n}." (UI_DESIGN 8.5), with the field of view
## already computed. Called once (a second call is a programmer
## error and returns an empty batch).
func start() -> VisualBatch:
	if _started:
		push_error("RunSession.start: the run has already started")
		return VisualBatch.new()
	if game == null or config == null or seeds == null or factory == null or recorder == null:
		push_error("RunSession.start: build the run with RunSession.create_dungeon")
		return VisualBatch.new()
	_started = true
	# DECISIONS LV12 (step 2): a random run's bands follow the hero's level, fixed when its first floor is built.
	if selection.party_level <= 0:
		selection.party_level = RunSelection.party_level_of(profile)
	if not def_resolver.is_valid():
		push_warning("RunSession.start: no def_resolver was injected; saved ids cannot be resolved")
	recorder.begin_round()
	# Roadmap milestone 24 (DECISIONS TB5): a debug visit starts on its floor (0: the first, as every played run).
	floor_index = maxi(0, selection.debug_floor - 1)
	current_floor = FloorBuilder.build(self, floor_index)
	if current_floor == null:
		push_error("RunSession.start: floor %d of '%s' could not be built" % [floor_index, config.id])
		return recorder.take_batch()
	_feedback_muted += 1
	# DECISIONS TB5 as amended (2026-11-14): a debug visit starts where a played run does, on the floor's spawn (a boss
	# floor's safe room).
	player = PlayerBuilder.build(self, current_floor.spawn)
	_feedback_muted -= 1
	if tracker != null:
		tracker.record_floor(floor_index)
	recorder.emit(VisualEvent.log_line("You enter %s, floor %d of %d." % [_dungeon_name(), floor_index + 1,
			floor_count()], VisualEvent.TONE_INFO))
	update_fov()
	var batch := recorder.take_batch()
	batch.round_index = turns.round_index if turns != null else 0
	batch.floor_index = floor_index
	return batch


## Submits a turn action for the player (= turns.submit_player_action).
func submit(action: Action) -> SubmitResult:
	if turns == null:
		return SubmitResult.rejected(TurnSystem.UNABLE_REASON)
	return turns.submit_player_action(action)


## Free: moves a bag stack to [param to_slot] (a swap, or a merge with the same item); "" or a reason. Moving a stack
## onto its own slot does nothing.
func bag_move(from_slot: int, to_slot: int) -> String:
	var reason := _bag_reason()
	if not reason.is_empty():
		return reason
	var bag := player.inventory
	if not _has_slot(bag, from_slot) or not _has_slot(bag, to_slot):
		return NO_SLOT_REASON
	if bag.stack_at(from_slot) == null:
		return EMPTY_SLOT_REASON
	if from_slot == to_slot:
		return ""
	bag.move(from_slot, to_slot)
	return ""


## Free: splits [param count] items off a bag stack into [param to_slot] (-1 = the first empty slot); "" or a reason.
func bag_split(slot: int, count: int, to_slot: int = -1) -> String:
	var reason := _bag_reason()
	if not reason.is_empty():
		return reason
	var bag := player.inventory
	if not _has_slot(bag, slot) or (to_slot != -1 and not _has_slot(bag, to_slot)):
		return NO_SLOT_REASON
	var stack := bag.stack_at(slot)
	if stack == null:
		return EMPTY_SLOT_REASON
	if stack.count < 2:
		return "A single item can't be split."
	if count < 1 or count >= stack.count:
		return "Choose between 1 and %d to split off." % (stack.count - 1)
	if to_slot == -1 and bag.first_empty() < 0:
		return BAG_FULL_REASON
	if to_slot != -1 and bag.stack_at(to_slot) != null:
		return "Split into an empty slot."
	bag.split(slot, count, to_slot)
	return ""


## Free: sorts the bag (Inventory.sort; ignored once the run ended).
func bag_sort() -> void:
	if _bag_reason().is_empty():
		player.inventory.sort()


## Proposed addition (DECISIONS GU2, ARCHITECTURE §20.4): adds [param amount] gold to the hero's purse, the one way
## into it (found gold through [method add_found_gold]); returns the amount added
## (0 for nothing, a negative amount or without a hero). It records nothing itself: the callers record their PICKUP or
## log line.
func add_gold(amount: int) -> int:
	if amount <= 0 or player == null:
		return 0
	player.purse += amount
	return amount


## Addition (DECISIONS AT13; ARCHITECTURE §36.4): adds gold the hero found (a pickup, a chest's or a champion's
## hoard's gold, a gold pile: ItemPiles.take_into_bag) to its purse: [param amount] x (1 + the hero's Gold Find),
## rounded half to even, after the amount was rolled, so the seed's draws never change. Returns what went in (0 for
## nothing or without a hero).
func add_found_gold(amount: int) -> int:
	if amount <= 0 or player == null:
		return 0
	return add_gold(found_gold(amount))


## Addition (AT13): what [param amount] found gold is worth to the hero: x (1 + its Gold Find, at least 0), rounded
## half to even; the amount itself without a hero or the stat.
func found_gold(amount: int) -> int:
	if player == null or player.stats == null or game == null or game.stat_gold_find == null:
		return amount
	var bonus := maxf(0.0, player.stats.value(game.stat_gold_find))
	return Num.round_to_int(float(amount) * (1.0 + bonus))


## Proposed addition: the gold the hero carries in this run (its purse; 0 without a hero).
func purse() -> int:
	return player.purse if player != null else 0


## Free: spends attribute points, [code]{&"strength": n, &"dexterity": n, &"intellect": n}[/code], all or nothing;
## "" or a reason (SkillPoints.allocate, which notifies profile_changed).
func allocate_points(alloc: Dictionary) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if points == null:
		return "There is no character to train."
	return points.allocate(alloc)


## Free: valid while the player stands on the exit door between rounds; records the pending request and emits
## leave_requested(info) (the dialog, DECISIONS S3). "" or a reason.
func request_leave() -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if player == null or not player.is_alive():
		return TurnSystem.UNABLE_REASON
	if not is_on_exit():
		return NOT_ON_EXIT_REASON
	_leave_pending = true
	leave_requested.emit(leave_info())
	return ""


## Needs a pending leave request. The bag, equipment and known skills are written into the working copy, the purse is
## banked into its treasury (DECISIONS GU2), the leave XP is granted, and the run ends as LEFT_SAVED. Nothing is saved
## (BE phase A2: DD's save commit, first-visit gate and daily contracts were removed).
func confirm_leave() -> LeaveResult:
	var outcome := LeaveResult.new()
	if ended:
		outcome.error = ENDED_REASON
		return outcome
	if not _leave_pending:
		outcome.error = NO_REQUEST_REASON
		return outcome
	if player == null or not player.is_alive() or not is_on_exit():
		_leave_pending = false
		outcome.error = NOT_ON_EXIT_REASON
		return outcome
	PlayerBuilder.sync_to_profile(player, profile)
	var leave_xp := _leave_xp_base()
	_leave_pending = false
	profile.gold += purse()
	_leave_xp_granted = experience.grant(leave_xp) if experience != null and leave_xp > 0 else 0
	outcome.ok = true
	outcome.result = end_run(Enums.RunEnd.LEFT_SAVED)
	return outcome


## Drops the pending leave request.
func cancel_leave() -> void:
	_leave_pending = false


## The next per-run hook ordinal (HookRegistry's tie-break, §7.5).
func next_ordinal() -> int:
	_ordinal += 1
	return _ordinal


## Abandons the run (the escape menu). Returns the summary (the existing one when the run already ended).
func abandon() -> RunResult:
	if ended:
		return _result
	return end_run(Enums.RunEnd.ABANDONED)


## Addition: the floor being played, 1-based.
func floor_number() -> int:
	return floor_index + 1


## Addition (DECISIONS AB8): the deepest floor the run reached (floors only go down, so the current one), 1-based.
func deepest() -> int:
	return floor_index + 1


## Breaks the object graph's back-references (§1 rule 6); the dungeon scene calls it when it leaves the tree.
## Idempotent: disconnects the central feedback, disposes every entity the run ever held (EntityRegistry.dispose,
## the player included), disposes every service that holds the run (DamageService, DeathService, Experience,
## SkillPoints, EntityFactory, TurnSystem, RunQueries: each references the run that references it, so a service a
## caller kept would otherwise keep the whole run alive) and drops them all.
func dispose() -> void:
	for entity_id: int in _feedback.keys():
		_unwatch_id(entity_id)
	if factory != null:
		if factory.entity_spawned.is_connected(_on_entity_spawned):
			factory.entity_spawned.disconnect(_on_entity_spawned)
		if factory.entity_despawned.is_connected(_on_entity_despawned):
			factory.entity_despawned.disconnect(_on_entity_despawned)
	if registry != null:
		registry.dispose()
	if factory != null:
		factory.dispose()
	if turns != null:
		turns.dispose()
	if damage != null:
		damage.dispose()
	if deaths != null:
		deaths.dispose()
	if experience != null:
		experience.dispose()
	if points != null:
		points.dispose()
	if queries != null:
		queries.dispose()
	if hooks != null:
		hooks.dispose()
	hooks = null
	player = null
	current_floor = null
	registry = null
	factory = null
	turns = null
	damage = null
	deaths = null
	experience = null
	points = null
	queries = null
	tracker = null
	recorder = null
	seeds = null
	combat_rng = null
	dodge_rng = null
	def_resolver = Callable()


## Performs the pending descend (§7.10): despawns every non-player entity, clears the registry except the player,
## builds floor f+1, places the player at its spawn, grants descend_xp, records the new floor's SPAWN events and marks
## the batch floor_changed. The turn system calls it after the player's DescendAction.
##
## In order: every other entity is despawned silently (the batch's floor_changed drops every view) and the registry
## keeps only the player; the recorder marks the floor change; FloorBuilder builds the next floor (its SPAWN events);
## the player arrives on its spawn (SPAWN); "You go down to floor {f}: {biome}. (+15 XP)" with the
## XP actually granted; the field of view. HP and mana are not refilled (G6).
func descend() -> void:
	pending_descend = false
	if not can_descend() or player == null or current_floor == null or factory == null:
		return
	var old_floor := current_floor
	var travellers: Array[Entity] = [player]
	for e: Entity in registry.live():
		if not travellers.has(e):
			factory.despawn(e, true)
	turns.scheduler.clear()
	registry.clear_except_all(travellers)
	for e: Entity in travellers:
		old_floor.occupancy.remove(e)
	recorder.mark_floor_changed()
	var next_floor := FloorBuilder.build(self, floor_index + 1)
	if next_floor == null:
		push_error("RunSession.descend: floor %d of '%s' could not be built" % [floor_index + 1, config.id])
		for e: Entity in travellers:
			old_floor.occupancy.add(e)
		return
	floor_index += 1
	current_floor = next_floor
	next_floor.occupancy.move(player, next_floor.spawn)
	recorder.emit(VisualEvent.spawn(player.id, player.cell))
	if tracker != null:
		tracker.record_floor(floor_index)
	var line := VisualEvent.log_line("", VisualEvent.TONE_INFO)
	recorder.emit(line)
	var descend_xp := descent_xp_of(floor_index)
	var xp := experience.grant(descend_xp) if experience != null and descend_xp > 0 else 0
	line.text = "You go down to floor %d: %s." % [floor_index + 1, _biome_name(next_floor)]
	if xp > 0:
		line.text += " (+%d XP)" % xp
	update_fov()


## True when the run can descend: not ended and not on the final floor (DescendAction checks it).
func can_descend() -> bool:
	return not ended and floor_index < floor_count() - 1


## Proposed: recomputes the floor's visible cells from the player's cell and adds them to the explored memory
## (§7.11) through WorldMap.apply_view, which also marks the entities standing there as seen (§16); the turn
## system calls it at the end of every round and RunSession after every floor build. The radius is rules.fov_radius
## and [constant REVEAL_WALLS] applies.
func update_fov() -> void:
	if current_floor == null or player == null:
		return
	var radius := game.rules.fov_radius if game != null and game.rules != null else GameRules.new().fov_radius
	current_floor.apply_view(Fov.compute(current_floor, player.cell, radius, REVEAL_WALLS))
	# DECISIONS EN18: the first sight of the floor's encounter logs its discovery line.
	Encounters.note_seen(self, current_floor)
	# Milestone 22 step 3 (DECISIONS LV15): the boss's first sight logs its line, which the HUD shows as its banner.
	Bosses.note_seen(self, current_floor)


## Proposed: ends the run as [param kind] (with [param cause_of_death] for a death): commits nothing, sets [member ended] and [member end_kind], emits run_ended and
## returns the summary. The turn system calls it on a player death; leave and abandon use it. Idempotent: once the run
## ended it returns the existing summary and emits nothing.
func end_run(kind: Enums.RunEnd, cause_of_death: String = "") -> RunResult:
	if ended:
		return _result
	ended = true
	end_kind = kind
	_leave_pending = false
	pending_descend = false
	if turns != null:
		turns.phase = Enums.TurnPhase.ENDED
	_result = _make_result(kind, cause_of_death)
	run_ended.emit(_result)
	return _result


## Proposed: the Definition whose id is [param id] through [member def_resolver], or null when unknown or when no
## resolver was injected.
func resolve_def(id: StringName) -> Definition:
	if not def_resolver.is_valid():
		return null
	var found: Variant = def_resolver.call(id)
	if not (found is Definition):
		return null
	var def: Definition = found
	return def


## Proposed addition: the number of floors of this dungeon (at least 1). **Changed** (step 2, DECISIONS LV12): a random run whose bands follow the party has one floor per
## LevelRules.random_bands entry (2, as before).
func floor_count() -> int:
	if FloorBands.follows_party(config, selection, game):
		return game.levels.random_bands.size()
	return maxi(1, config.floor_count) if config != null else 1


## Addition (step 2, DECISIONS LV7, LV12; ARCHITECTURE §41.4): the monster levels of floor [param index] (0-based; -1
## = the current floor): FloorBands.band_of; FloorBands.NONE without bands (no level rules).
func band(index: int = -1) -> Vector2i:
	return FloorBands.band_of(self, floor_index if index < 0 else index)


## Addition (step 2, LV12): the level a random run's bands follow: the selection's (the hero's,
## RunSelection.party_level_of when the menu left it unset), else the hero's.
func band_level() -> int:
	if selection != null and selection.party_level > 0:
		return selection.party_level
	return profile.level if profile != null else 1


## Addition (step 2, DECISIONS LV11; ARCHITECTURE §41.4): the hero's level now (MonsterLevels.party_level).
func party_level() -> int:
	return MonsterLevels.party_level(self)


## Addition (step 2, DECISIONS LV11; UI_DESIGN 34.3): what the descent dialog says about the next floor:
## [code]{floor: int (1-based), band: Vector2i, recommended: Vector2i, party: [{name, level, tone}], above: bool,
## top_tone: int}[/code]. The party is the hero alone (BE phase A3), its level's tone that of
## the floor's top level against it (Enums.GapTone); [code]above[/code] is true when the floor's top level is above
## the hero's (the dialog always opens), [code]top_tone[/code] the
## top level's tone against the hero. Empty on the last floor, or without a band (no level rules).
## Addition (milestone 22 step 3, DECISIONS LV7, LV11, LV15; UI_DESIGN 34.3): [code]boss: int[/code], the next floor's
## boss's level (0 for none); on the boss's floor its level is the floor's top: the recommended levels run from the
## band's bottom to it (45 to 50), and the party's tones, [code]top_tone[/code] and [code]above[/code] read it.
func descent_info() -> Dictionary:
	if not can_descend():
		return {}
	var next := band(floor_index + 1)
	if next == FloorBands.NONE:
		return {}
	var boss_level := Bosses.level_of(self, floor_index + 1)
	var top := Vector2i(next.x, maxi(next.y, boss_level)) if boss_level > 0 else next
	var rules := MonsterLevels.rules_of(game)
	var people: Array[Dictionary] = []
	if player != null:
		# The hero by its name (the profile's), not its class's ("Aria 24", UI_DESIGN 34.3).
		var hero_name := profile.name if profile != null and not profile.name.is_empty() else player.display_name()
		people.append(_descent_person(hero_name, MonsterLevels.hero_level(self), top, rules))
	var top_tone := Levels.tone(top.y - MonsterLevels.hero_level(self), rules) if rules != null \
			else Enums.GapTone.EVEN
	return {"floor": floor_index + 2, "band": next, "recommended": top, "party": people,
			"above": FloorBands.is_above(top, party_level()), "top_tone": top_tone, "boss": boss_level}


## Addition (step 2, DECISIONS LV13): the XP a descent into floor [param index] (0-based) grants before the multiplier:
## LevelRules.descent_xp grown by the band's top level (Levels.band_reward), at least 1; the progression's flat
## descend_xp without a band.
func descent_xp_of(index: int) -> int:
	var flat := game.progression.descend_xp if game != null and game.progression != null else 0
	var rules := MonsterLevels.rules_of(game)
	var next := band(index)
	if rules == null or next == FloorBands.NONE or flat <= 0:
		return flat
	return maxi(1, roundi(Levels.band_reward(rules.descent_xp, next.y, rules.xp_growth, rules)))


## Proposed addition: true when the living player stands on the exit door (DECISIONS S3: the only way out).
func is_on_exit() -> bool:
	if player == null or current_floor == null:
		return false
	var feature := current_floor.occupancy.feature_at(player.cell)
	return feature != null and feature.interact == Enums.InteractKind.EXIT


## Proposed addition: what the leave dialog says now (request_leave emits it): the leave XP the leave would grant
## (Experience.added_for: 0 at the level cap, and only what counts below the cap, so the dialog never promises more
## than the summary reports) and the run's XP multiplier (UI_DESIGN 4.17).
func leave_info() -> LeaveInfo:
	var info := LeaveInfo.new()
	if experience != null:
		info.xp_reward = experience.added_for(_leave_xp_base())
	info.multiplier = experience.multiplier if experience != null else 1.0
	return info


## Proposed addition: the summary of the ended run (null while it goes on).
func result() -> RunResult:
	return _result


## BE phase B7a: the template of the item piles drops and chests leave (ItemPiles): the dungeon type's
## [code]pile_template[/code] here; WorldSession overrides it with BE's [code]pile.loot[/code]. Null without one.
func pile_template() -> EntityTemplate:
	return config.pile_template if config != null else null


## BE phase B7a: true for a hunt (WorldSession): the turn system resolves GDD §4.1's hunt round instead of DD's.
func is_hunt() -> bool:
	return false


# --- private -------------------------------------------------------------------------------------------------------


func _dungeon_name() -> String:
	if config == null:
		return "the dungeon"
	return config.display_name if not config.display_name.is_empty() else String(config.id)


static func _biome_name(dfloor: WorldMap) -> String:
	var biome: BiomeDef = dfloor.biomes[0] if not dfloor.biomes.is_empty() else null
	if biome == null:
		return "unknown depths"
	return biome.display_name if not biome.display_name.is_empty() else String(biome.id)


func _leave_xp_base() -> int:
	return _leave_xp_from(deepest())


# The leave XP base of a leave whose deepest floor is [param reached]: the progression's leave XP. **Changed** (step 2,
# DECISIONS LV13): with a band, LevelRules.leave_xp grown by the band's top level of the floor reached
# (Levels.band_reward), at least 1.
func _leave_xp_from(reached: int) -> int:
	var base := game.progression.leave_xp if game != null and game.progression != null else 0
	return FloorBands.leave_xp(band(maxi(0, reached - 1)), MonsterLevels.rules_of(game), base)


# One person of descent_info's party: [param who]'s name and level, its tone the floor's top level against it.
static func _descent_person(who: String, level: int, next: Vector2i, rules: LevelRules) -> Dictionary:
	var tone := Levels.tone(next.y - level, rules) if rules != null and level > 0 else Enums.GapTone.EVEN
	return {"name": who, "level": level, "tone": tone}


func _make_result(kind: Enums.RunEnd, cause_of_death: String) -> RunResult:
	var summary := RunResult.new()
	summary.end = kind
	summary.saved = kind == Enums.RunEnd.LEFT_SAVED
	summary.profile_name = stored_profile_name
	summary.dungeon_name = _dungeon_name()
	if selection != null:
		summary.run_seed = selection.run_seed
	if tracker != null:
		tracker.fill_result(summary)
	if turns != null:
		summary.rounds = maxi(summary.rounds, turns.round_index)
	if kind != Enums.RunEnd.DIED:
		summary.cause_of_death = ""
	elif not cause_of_death.is_empty():
		summary.cause_of_death = cause_of_death
	summary.floor_count = floor_count()
	summary.xp_multiplier = experience.multiplier if experience != null else 1.0
	summary.start_level = _start_level
	summary.end_level = profile.level if profile != null else _start_level
	summary.leave_xp = _leave_xp_granted
	summary.purse = purse()
	summary.treasury_before = _treasury_before
	summary.treasury_after = profile.gold if profile != null else _treasury_before
	summary.health_fraction = CompanionBrain.fraction_of(player) if player != null and player.is_alive() else 0.0
	summary.encounters = Encounters.result_lines(encounter_log)
	return summary


# "" when a free command may run now: the run goes on and no round is resolving (a re-entrant call).
func _command_reason() -> String:
	if ended:
		return ENDED_REASON
	if turns != null and turns.phase == Enums.TurnPhase.RESOLVING:
		return TurnSystem.BUSY_REASON
	return ""


func _bag_reason() -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if player == null or player.inventory == null:
		return NO_BAG_REASON
	return ""


static func _has_slot(inventory: Inventory, slot: int) -> bool:
	return inventory != null and slot >= 0 and slot < inventory.slots.size()


func _log_free(line: String, tone: StringName) -> void:
	message_logged.emit(line, tone)


# --- central feedback (ARCHITECTURE §6.2) --------------------------------------------------------------------------

func _on_entity_spawned(e: Entity) -> void:
	_watch(e)


func _on_entity_despawned(e: Entity) -> void:
	if e != null:
		_unwatch_id(e.id)


# Connects the HP, MANA and CONDITIONS recorders to [param e]'s pools and conditions (once per entity id). The
# handlers are bound to the id, never to the entity, so no connection keeps an entity alive.
func _watch(e: Entity) -> void:
	if e == null or e.id == 0 or _feedback.has(e.id):
		return
	var links: Array = []
	if e.stats != null:
		if e.stats.hp != null:
			links.append(_link(e.stats.hp, &"changed", _on_hp_changed.bind(e.id)))
		if e.stats.mana != null:
			links.append(_link(e.stats.mana, &"changed", _on_mana_changed.bind(e.id)))
	if e.conditions != null:
		links.append(_link(e.conditions, &"changed", _on_conditions_changed.bind(e.id)))
	if not links.is_empty():
		_feedback[e.id] = links


static func _link(source: Object, signal_name: StringName, handler: Callable) -> Array:
	source.connect(signal_name, handler)
	return [source, signal_name, handler]


func _unwatch_id(entity_id: int) -> void:
	var links: Array = _feedback.get(entity_id, [])
	for link: Variant in links:
		var triple: Array = link
		var source: Object = triple[0]
		var signal_name: StringName = triple[1]
		var handler: Callable = triple[2]
		if is_instance_valid(source) and source.is_connected(signal_name, handler):
			source.disconnect(signal_name, handler)
	_feedback.erase(entity_id)


func _feedback_entity(entity_id: int) -> Entity:
	if _feedback_muted > 0 or recorder == null or registry == null:
		return null
	return registry.find_any(entity_id)


func _on_hp_changed(entity_id: int) -> void:
	var e := _feedback_entity(entity_id)
	if e != null and e.stats != null and e.stats.hp != null:
		recorder.emit(VisualEvent.hp(entity_id, e.stats.hp.current, e.stats.hp.maximum()))


func _on_mana_changed(entity_id: int) -> void:
	var e := _feedback_entity(entity_id)
	if e != null and e.stats != null and e.stats.mana != null:
		recorder.emit(VisualEvent.mana(entity_id, e.stats.mana.current, e.stats.mana.maximum()))


func _on_conditions_changed(entity_id: int) -> void:
	if _feedback_entity(entity_id) != null:
		recorder.emit(VisualEvent.conditions(entity_id))
