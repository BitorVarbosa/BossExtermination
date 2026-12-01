class_name RunSession
extends RefCounted
## The services of one run and the presentation's only door into its simulation (ARCHITECTURE §7.1): it owns every core
## service, the map, the player and the run's hooks. The presentation reads its state, listens to its notify-only
## signals and changes it only through submit() (turn actions) and the free commands (DECISIONS G20).
##
## BE phase B7b: DD's dungeon run is retired (its floors and FloorBuilder, the descend and the stairs, the exit door and
## the leave dialog, the ladder's descent XP, the floor encounters, the floor bosses' first sight). What is left is the
## base every run shares, which [WorldSession] (the hunt, the game's only run) extends: the services, the free bag and
## point commands, the central feedback, the ending and the summary. On its own it is the bare run the engine's tests
## play (tests/fakes/run_fixture.gd): [method create_arena] builds the services and a working copy of a profile,
## [method start] puts the profile's hero (PlayerBuilder) on an open arena of [constant ARENA_SIZE] cells, and the turn
## system resolves the bare round (no bubble, no world phase, no clock); a test then draws the arena it needs.
##
## Lifecycle: [method create_arena] (or WorldSession.create); the game layer injects [member def_resolver];
## [method start] returns the opening batch; every accepted [method submit] resolves a round (TurnSystem) and emits
## round_resolved; the run ends exactly once, through [method end_run] (a death from the turn system, or
## [method abandon]), which emits run_ended with the summary. [method dispose] breaks the object graph.
##
## Central feedback (ARCHITECTURE §6.2): the HP, MANA and CONDITIONS visual events are recorded here, from the
## changed signals of every spawned combatant's pools and conditions (followed through EntityFactory.entity_spawned
## and entity_despawned), at the moment they change, so they land in the cast scope and carrier of whatever changed
## them. No other module records those three kinds.
##
## BE phase A2: nothing is saved. BE phase A3: every run is the hero alone (no party, pet, stealth, traps or prisoners).

## Emitted once per accepted round, after it fully resolved, with its recorded visual batch. TurnSystem emits it
## (it owns the round), hence the warning annotation: the signal is emitted outside this class.
@warning_ignore("unused_signal")
signal round_resolved(batch: VisualBatch)
## Emitted once when the run ends (after that round's round_resolved when the player died).
signal run_ended(result: RunResult)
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
## Proposed: true: the field of view also reveals the walls that border what the player sees (Fov.compute's
## reveal_walls, a picture-only pass: it adds wall cells, where no entity stands, so Entity.seen and every gameplay
## rule are unchanged; M1 core_util's request).
const REVEAL_WALLS := true
## BE phase B7b: the side of the open arena a bare run starts on (walls on its border, the hero in its middle).
const ARENA_SIZE := 21
## BE phase B7b: the opening line of a bare run.
const ARENA_LINE := "You enter the arena."

## The run's content root.
var game: GameConfig
## The dungeon type of a bare run (its pile template and its level bands; BE phase B7b: a DD leftover the arena keeps).
var config: DungeonRunConfig
## What the menu chose.
var selection: RunSelection
## The working copy of the profile a bare run's hero is built from (null for a hunt).
var profile: PlayerProfile
## Name of the stored profile this run came from.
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
## The map being played (the island of a hunt).
var current_floor: WorldMap
## 0-based index of [member current_floor] (always 0 since BE phase B7b: a run has one map).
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
## AlertContext). Modules register their handlers on it (WorldSession installs them). Its ordinals come from
## [method next_ordinal], like every combatant's hooks.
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
## Kills, items found, damage and the hunt's counters, for the run summary.
var tracker: RunTracker
## True once the run ended.
var ended: bool = false
## How the run ended (NONE while it goes on).
var end_kind: Enums.RunEnd = Enums.RunEnd.NONE
## BE gate D (GDD §9.14, §15.8 "Auto-pickup: All / Skip Common gear / Off"): what the hero's step onto a pile takes,
## as a PickupRules value (ALL by default; WorldScene.apply_auto_pickup writes the setting here). G or a click on the
## hero's own cell (PickupAction) always takes everything that fits.
var auto_pickup: int = PickupRules.ALL
## Proposed: maps a saved definition id (StringName) to its Definition or null. Injected by the game layer
## ([code]DB.get_def[/code]) before start(), because the core never loads content by path (§1); tests pass their own.
var def_resolver: Callable

var _ordinal: int = 0
var _started: bool = false
var _start_level: int = 1
# The working copy's treasury when the run was created (RunResult.treasury_before).
var _treasury_before: int = 0
var _result: RunResult
# Entity id -> the [source object, signal name, Callable] triples of its central feedback connections.
var _feedback: Dictionary[int, Array] = {}
# While > 0 the central feedback records nothing (the player's build: its intermediate pool values mean nothing).
var _feedback_muted: int = 0


## Creates a bare run without building anything (the class description): its services and the working copy of
## [param source_profile]; inject [member def_resolver] before [method start]. Its dungeon type is
## [param run_selection]'s config id (the default one, with a warning, when it is unknown). Null for a missing
## GameConfig or selection (push_error).
## BE phase B7b: DD's [code]create_dungeon[/code] without the dungeon; the hunt is WorldSession.create.
static func create_arena(game_config: GameConfig, run_selection: RunSelection,
		source_profile: PlayerProfile) -> RunSession:
	if game_config == null or run_selection == null:
		push_error("RunSession.create_arena: a GameConfig and a RunSelection are required")
		return null
	var run := RunSession.new()
	run.game = game_config
	run.selection = run_selection
	run.config = game_config.find_run_config(run_selection.config_id)
	if run.config == null:
		run.config = game_config.default_run
		push_warning("RunSession.create_arena: unknown dungeon '%s'; the default run is played"
				% run_selection.config_id)
	if source_profile != null:
		run.profile = source_profile.duplicate_deep()
		run.stored_profile_name = source_profile.name
	else:
		push_warning("RunSession.create_arena: no profile; a blank one is played")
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


## Puts the profile's hero (PlayerBuilder) in the middle of an open arena of [constant ARENA_SIZE] cells and returns
## the opening batch: the hero's SPAWN, then [constant ARENA_LINE], with the field of view already computed. Called
## once (a second call is a programmer error and returns an empty batch). WorldSession builds the island instead.
func start() -> VisualBatch:
	if _started:
		push_error("RunSession.start: the run has already started")
		return VisualBatch.new()
	if game == null or seeds == null or factory == null or recorder == null:
		push_error("RunSession.start: build the run with RunSession.create_arena")
		return VisualBatch.new()
	_started = true
	# DECISIONS LV12 (step 2): a random run's bands follow the hero's level.
	if selection.party_level <= 0:
		selection.party_level = RunSelection.party_level_of(profile)
	if not def_resolver.is_valid():
		push_warning("RunSession.start: no def_resolver was injected; saved ids cannot be resolved")
	recorder.begin_round()
	floor_index = 0
	current_floor = WorldMap.from_text(open_rows(ARENA_SIZE, ARENA_SIZE))
	# The arena wears its dungeon type's first biome (its tiles, its spawn table's chest for a box), with no draw.
	for entry: BiomeEntry in config.biomes if config != null else []:
		if entry != null and entry.biome != null:
			current_floor.biomes.append(entry.biome)
			break
	@warning_ignore("integer_division")
	var center := Vector2i(ARENA_SIZE / 2, ARENA_SIZE / 2)
	current_floor.spawn = center
	_feedback_muted += 1
	player = PlayerBuilder.build(self, center)
	_feedback_muted -= 1
	if tracker != null:
		tracker.record_floor(floor_index)
	recorder.emit(VisualEvent.log_line(ARENA_LINE, VisualEvent.TONE_INFO))
	update_fov()
	var batch := recorder.take_batch()
	batch.round_index = turns.round_index if turns != null else 0
	return batch


## BE phase B7b: the rows of an open [param width] × [param height] arena (WorldMap.from_text: "#" on the border, "."
## inside).
static func open_rows(width: int, height: int) -> Array[String]:
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	return rows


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


## The next per-run hook ordinal (HookRegistry's tie-break, §7.5).
func next_ordinal() -> int:
	_ordinal += 1
	return _ordinal


## Abandons the run (the escape menu). Returns the summary (the existing one when the run already ended).
func abandon() -> RunResult:
	if ended:
		return _result
	return end_run(Enums.RunEnd.ABANDONED)


## Breaks the object graph's back-references (§1 rule 6); the world scene calls it when it leaves the tree.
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


## Proposed: recomputes the map's visible cells from the player's cell and adds them to the explored memory (§7.11)
## through WorldMap.apply_view, which also marks the entities standing there as seen (§16); the turn system calls it
## at the end of every bare round. The radius is rules.fov_radius and [constant REVEAL_WALLS] applies. A hunt computes
## its view in its 13 × 13 box (WorldSession.update_fov, close_view).
func update_fov() -> void:
	if current_floor == null or player == null:
		return
	var radius := game.rules.fov_radius if game != null and game.rules != null else GameRules.new().fov_radius
	current_floor.apply_view(Fov.compute(current_floor, player.cell, radius, REVEAL_WALLS))


## Proposed: ends the run as [param kind] (with [param cause_of_death] for a death): commits nothing, sets [member ended]
## and [member end_kind], emits run_ended and returns the summary. The turn system calls it on a player death; abandon
## uses it. Idempotent: once the run ended it returns the existing summary and emits nothing.
func end_run(kind: Enums.RunEnd, cause_of_death: String = "") -> RunResult:
	if ended:
		return _result
	ended = true
	end_kind = kind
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


## Proposed addition: the number of maps of this run: 1 (BE phase B7b: no floors).
func floor_count() -> int:
	return 1


## Addition (step 2, DECISIONS LV7, LV12; ARCHITECTURE §41.4): the monster levels of the map (FloorBands.band_of of its
## dungeon type; FloorBands.NONE without bands or for a hunt, whose levels come from its rings).
func band(index: int = -1) -> Vector2i:
	return FloorBands.band_of(self, floor_index if index < 0 else index)


## Addition (step 2, LV12): the level a bare run's bands follow: the selection's (the hero's,
## RunSelection.party_level_of when the menu left it unset), else the hero's.
func band_level() -> int:
	if selection != null and selection.party_level > 0:
		return selection.party_level
	return profile.level if profile != null else 1


## Addition (step 2, DECISIONS LV11; ARCHITECTURE §41.4): the hero's level now (MonsterLevels.party_level).
func party_level() -> int:
	return MonsterLevels.party_level(self)


## Proposed addition: the summary of the ended run (null while it goes on).
func result() -> RunResult:
	return _result


## BE phase B7a: the template of the item piles drops and chests leave (ItemPiles): the dungeon type's
## [code]pile_template[/code] here; WorldSession overrides it with BE's [code]pile.loot[/code]. Null without one.
func pile_template() -> EntityTemplate:
	return config.pile_template if config != null else null


## BE phase B7a: true for a hunt (WorldSession): the turn system resolves GDD §4.1's hunt round instead of the bare one.
func is_hunt() -> bool:
	return false


# --- private -------------------------------------------------------------------------------------------------------


func _make_result(kind: Enums.RunEnd, cause_of_death: String) -> RunResult:
	var summary := RunResult.new()
	summary.end = kind
	summary.profile_name = stored_profile_name
	summary.dungeon_name = config.display_name if config != null else ""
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
	summary.purse = purse()
	summary.treasury_before = _treasury_before
	summary.treasury_after = profile.gold if profile != null else _treasury_before
	summary.health_fraction = player.stats.hp.fraction() if player != null and player.is_alive() \
			and player.stats != null and player.stats.hp != null else 0.0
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
