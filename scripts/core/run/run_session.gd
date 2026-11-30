class_name RunSession
extends RefCounted
## The composition root of one run and the presentation's only door into the simulation (ARCHITECTURE §7.1): it owns
## every core service, the floor, the player and the working copy of the profile. The presentation reads its state,
## listens to its notify-only signals and changes it only through submit() (turn actions) and the free commands
## (DECISIONS G20). Replaces Unity's RunController, GameServices and GameContext (turns_run spec §2.14-§2.17).
##
## Lifecycle: [method create] builds the services and the working copy; the game layer injects [member save_sink]
## and [member def_resolver]; [method start] builds the stash, floor 0 and the player and returns the opening batch;
## every accepted [method submit] resolves a round (TurnSystem) and emits round_resolved; the run ends exactly once,
## through [method end_run]: a death (the turn system), a leave ([method confirm_leave]) or [method abandon], which
## emits run_ended with the summary. [method dispose] breaks the object graph when the dungeon scene leaves the tree.
##
## Central feedback (ARCHITECTURE §6.2): the HP, MANA and CONDITIONS visual events are recorded here, from the
## changed signals of every spawned combatant's pools and conditions (followed through EntityFactory.entity_spawned
## and entity_despawned), at the moment they change, so they land in the cast scope and carrier of whatever changed
## them. No other module records those three kinds.
##
## Saving (DECISIONS S3, S5): the only save point is a first-visit leave through the exit door. The commit carries a
## candidate profile with the leave XP already in it; the XP is granted to the working copy only after the commit
## succeeded, so a failed save keeps the run and grants nothing (Unity granted it again on every retry, turns_run spec
## Q7). A revisit leave writes nothing. A death or an abandon of an ironman profile deletes it through the sink.

## Emitted once per accepted round, after it fully resolved, with its recorded visual batch. TurnSystem emits it
## (it owns the round), hence the warning annotation: the signal is emitted outside this class.
@warning_ignore("unused_signal")
signal round_resolved(batch: VisualBatch)
## Emitted once when the run ends (after that round's round_resolved when the player died).
signal run_ended(result: RunResult)
## Emitted when the player, standing on the exit door, asked to leave (request_leave); the UI opens the dialog.
signal leave_requested(info: LeaveInfo)
## Emitted when the stash opened (the stash chest was bumped) or closed (closed, or the player walked away).
signal stash_changed(open: bool)
## Emitted when the profile's XP, level, points or attributes changed (the HUD and the character sheet). Experience
## and SkillPoints emit it themselves (M6 combat), hence the warning annotation: the signal is emitted outside this
## class, and relaying their own changed signals as well would notify twice.
@warning_ignore("unused_signal")
signal profile_changed
## Proposed addition: a message-log line that belongs to no round, from a free command (a stash transfer, UI_DESIGN
## 8.5), emitted when it happens: no batch carries it, so the log appends it at once.
signal message_logged(line: String, tone: StringName)
## Proposed addition (ARCHITECTURE §20.6): the party's orders, stances or members changed (an order, a fall, a level,
## an arrival); notify-only, for the party frames. [method order] emits it at once; TurnSystem after a round that
## changed the party.
signal party_changed
## Addition (DECISIONS CO8, ARCHITECTURE §22.4): a bout was won, at the end of the round that left no hostile combatant
## standing (after that round's round_resolved): [code]{"tier": int, "prize": int, "clean": bool, "clean_bonus":
## int}[/code]. The run is not over yet: the presentation shows the VICTORY banner, then calls [method claim_victory].
signal bout_victory(info: Dictionary)
## Addition (DECISIONS ST9, ARCHITECTURE §29.4): the party started ([param on] true) or stopped sneaking
## ([method set_sneaking]); notify-only.
signal sneak_changed(on: bool)

## Proposed: the refusal of a free command once the run has ended.
const ENDED_REASON := "The run is over."
## Proposed: the refusal of a stash command while the stash is closed (DECISIONS G24).
const STASH_CLOSED_REASON := "The stash is closed: bump the stash chest to open it."
## Proposed: the refusal of a command on an empty slot.
const EMPTY_SLOT_REASON := "That slot is empty."
## Proposed: the refusal of a command on a slot that does not exist.
const NO_SLOT_REASON := "There is no such slot."
## Proposed: the refusal of a transfer of fewer than one item.
const COUNT_REASON := "Choose how many to move."
## Proposed: the refusal of a partial stack dropped on another item (only a whole stack swaps).
const SWAP_REASON := "Move the whole stack to swap it."
## Proposed: the refusal of a transfer onto a full stack of the same item.
const STACK_FULL_REASON := "That stack is full."
## Proposed: the refusal of a withdrawal or split with no room in the bag (UI_DESIGN 6.12).
const BAG_FULL_REASON := "Your bag is full."
## Proposed: the refusal of a deposit of everything from an empty bag.
const BAG_EMPTY_REASON := "Your bag is empty."
## Proposed: the refusal of a free command without a player or a bag.
const NO_BAG_REASON := "You have no bag."
## Proposed: the refusal of request_leave and confirm_leave away from the exit door.
const NOT_ON_EXIT_REASON := "Stand on the exit door (<) to leave the dungeon."
## Proposed (ARCHITECTURE §20.6): the refusal of an order without a living member to give it to.
const NO_MEMBER_REASON := "Nobody in your party can take that order."
## Proposed: the refusal of an Attack order without a living enemy to attack.
const NO_ENEMY_REASON := "Choose an enemy to attack."
## Proposed: the refusal of an order or a stance the guild does not have yet (GU1: Go to, Scout, stances: phase 3).
const NOT_YET_REASON := "Your guild has not learned that yet."
## Proposed (GU21's phase-3 note, UI_DESIGN 13.18): the refusal of a Go to without an explored walkable cell.
const GO_TO_CELL_REASON := "Pick a cell you have explored."
## Proposed: the refusal of confirm_leave without a pending request.
const NO_REQUEST_REASON := "Ask to leave first."
## Addition (DECISIONS CO7): the refusal of request_leave in a bout: the arena has no exit door.
const NO_GATE_REASON := "The gate is shut: win the bout or yield (Esc)."
## Addition (DECISIONS CO8): the refusal of claim_victory before the bout is won.
const NOT_WON_REASON := "The bout is not won yet."
## Addition (DECISIONS CO8): the log line when a bout stops being clean (once).
const UNCLEAN_LINE := "The fight is no longer clean."
## Addition (DECISIONS WE10): the second opening line of a weekend daily (its floor count). Amended (step 2, DECISIONS
## LV8): the weekend's extra enemies and chests retired, its extra floors are the extra: "A weekend daily: 9 floors
## instead of 6."
const WEEKEND_LINE := "A weekend daily: %d floors instead of %d."
## Addition (step 2, DECISIONS LV11; UI_DESIGN 34.5): the exit door's one-time hint on a hero's first daily (the HUD's
## toast and its log line).
const EXIT_HINT := "This door ends the run and keeps your loot and XP."
## Addition (DECISIONS AT21): the one-time line of the first run after the migration to version 10 (the profile's
## prefs hold SaveDocument.ATTRIBUTES_SEEN_PREF false until it is logged).
const ATTRIBUTES_NOTICE := "Attributes changed: your points were refunded. Spend them on the Stats tab (C)."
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
## Addition (DECISIONS WE2 to WE7; ARCHITECTURE §30.4): a weekend daily's size (its floors, the extra enemies and
## chests, the leave bonus, the contracts' factor), read from the daily's seed when the run is created; null for every
## other run.
var weekend: WeekendSize
## The working copy of the profile; the stored profile changes only through a commit (DECISIONS S3).
var profile: PlayerProfile
## Name of the stored profile this run came from (the commit and delete key).
var stored_profile_name: String = ""
## The shared stash of this run, saved only with a first-visit leave (DECISIONS G24).
var stash: Inventory
## True while the stash is open (the player bumped the stash chest and stayed beside it).
var stash_open: bool = false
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
## Addition (DECISIONS AT21): true when [method start] logged [constant ATTRIBUTES_NOTICE] and marked the working
## copy's prefs seen; the game layer saves those prefs (SaveManager.save_prefs), which a commit keeps.
var attributes_notice_logged: bool = false
## Addition (step 2, DECISIONS LV11; UI_DESIGN 34.5): true when [method start] began a daily of a hero whose prefs had
## no SaveDocument.EXIT_HINT_PREF: the working copy's prefs now hold it (the game layer saves them, as AT21's), and the
## HUD shows [constant EXIT_HINT] once over the exit door when the first floor's banner has faded.
var exit_hint_due: bool = false
## Every entity of the run, by id.
var registry: EntityRegistry
## The floor being played.
var current_floor: DungeonFloor
## 0-based index of [member current_floor].
var floor_index: int = 0
## The player entity (the same object for the whole run).
var player: Entity
## Proposed addition (DECISIONS GU19-GU28; ARCHITECTURE §20.6): the guild members of this run, empty on a solo run.
var party: Party
## The round loop.
var turns: TurnSystem
## The damage pipeline.
var damage: DamageService
## Death handling.
var deaths: DeathService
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
## The id the first-visit gate uses (RunSelection.dungeon_id).
var dungeon_id: String = ""
## True once the run ended.
var ended: bool = false
## How the run ended (NONE while it goes on).
var end_kind: Enums.RunEnd = Enums.RunEnd.NONE
## Commits run results; injected by the game layer (§8) before start(). The SaveSink base class is a no-op sink;
## without any sink (a development run) a leave commits nothing and counts as saved, and nothing is deleted.
var save_sink: SaveSink
## Set by DescendAction.execute; the turn system calls [method descend] after the player's action (§7.10).
var pending_descend: bool = false
## Proposed: maps a saved definition id (StringName) to its Definition or null. Injected by the game layer
## ([code]DB.get_def[/code]) before start(), because the core never loads content by path (§1); tests pass their own.
var def_resolver: Callable
## Proposed (wave 5, UI_DESIGN 4.12 "Partial moves leave the rest in the source slot and say so"): the line the last
## [method stash_deposit] or [method stash_withdraw] logged about what it could not move ("The stash is full (50/50):
## Gold ×492 stays in your bag."), or "" when it moved everything asked for or was refused. The windows may toast it.
var last_transfer_note: String = ""
## Addition (DECISIONS CO8): true once a bout is won (no hostile combatant left at the end of a round); the hero acts
## no more and [method claim_victory] writes the win.
var bout_won: bool = false
## Addition (DECISIONS AB9, AB20; ARCHITECTURE §24.4): the paydays an Abyss descent owes after the first, in order
## (AbyssOps.payday's dictionaries plus "floor", the stretch's first floor); the run-end write settles them.
var paydays: Array[Dictionary] = []
## Addition (DECISIONS AB8): the profile's Abyss record when the descent started (0 = its first descent).
var record_before: int = 0
## Addition (DECISIONS HL16; ARCHITECTURE §25.3): the save's stash capacity (the vault's slots added), set by the game
## layer before [method start]; 0 = the content's [code]limits.stash_slots[/code].
var stash_slots: int = 0
## Addition (DECISIONS BC4, BC5, BC18; ARCHITECTURE §27.4): the run's view of the save's books: an empty view from
## [method create] under the content's Library rules, given the save's books by the game layer before [method start].
var codex: RunCodex = null
## Addition (DECISIONS AC4, AC5, AC18; ARCHITECTURE §28.5): the run's view of the hero's feats: an inactive view from
## [method create], set up with the hero's feats and the content's rules by the game layer before [method start].
var feats: RunFeats = null
## Addition (DECISIONS ST; ARCHITECTURE §29.4): the run's stealth state (the sneaking mode, the round's noises), set up
## from the content's rules in [method create] (inactive without them, ST21).
var stealth: Stealth = null
## Addition (DECISIONS EN8; ARCHITECTURE §32.5): the prisoners freed this run, in the order freed; a first-visit leave
## makes each a grateful applicant.
var freed: Array[Encounter] = []
## Addition (DECISIONS EN20): the run's encounter acts as they happen ([code]{kind, ...}[/code], Encounters' entries),
## for the run result's lines.
var encounter_log: Array[Dictionary] = []
## Addition (DECISIONS CH19; ARCHITECTURE §33.5): the doors opened this run, in order ([code]{room: ChampionRoom}[/code]),
## for the run result's champion lines.
var champion_log: Array[Dictionary] = []

var _ordinal: int = 0
# The stash records given to create(), placed by start().
var _stash_records: Array = []
# The stash records start() could not place (unknown ids, no room): written back with every commit (DECISIONS S1).
var _stash_left: Array[Dictionary] = []
var _started: bool = false
var _leave_pending: bool = false
var _leave_xp_granted: int = 0
var _start_level: int = 1
# The working copy's treasury when the run was created (the payroll already paid; RunResult.treasury_before).
var _treasury_before: int = 0
# The contracts the leave commit measured and paid (DECISIONS GU14; RunResult.contracts), their gold, and whether the
# date's contracts were paid by an earlier leave.
var _contracts: Array[Dictionary] = []
var _contract_gold: int = 0
var _contracts_paid_earlier: bool = false
# The roster's size when the run was created (the ledger entry's members at home, GU18).
var _roster_size: int = 0
# A bout's items gathered from the sand on a win that fitted nowhere (DECISIONS CO19), and whether the unclean line
# was logged (once a bout).
var _sand_lost: Array[String] = []
var _unclean_logged: bool = false
# An Abyss descent's landings reached and their purse gold (DECISIONS AB6), and the bounties its saved leave paid
# (AB7).
var _landings: Array[int] = []
var _landing_gold: int = 0
var _bounty_floors: Array[int] = []
var _bounty_gold: int = 0
# The names of the grateful applicants the leave commit pushed out of the waiting list (DECISIONS EN8).
var _grateful_pushed: PackedStringArray = PackedStringArray()
var _result: RunResult
# Entity id -> the [source object, signal name, Callable] triples of its central feedback connections.
var _feedback: Dictionary[int, Array] = {}
# While > 0 the central feedback records nothing (the player's build: its intermediate pool values mean nothing).
var _feedback_muted: int = 0


## Creates a run without building anything: its services and the working copy of [param source_profile]. The stash
## is built from [param stash_records] ([code][{"slot", "item", "count"}][/code]) by [method start], so inject
## [member save_sink] and [member def_resolver] in between. The dungeon type is [param run_selection]'s config id
## (the default run, with a warning, when it is unknown). Null for a missing GameConfig or selection (push_error).
static func create(game_config: GameConfig, run_selection: RunSelection, source_profile: PlayerProfile,
		stash_records: Array) -> RunSession:
	if game_config == null or run_selection == null:
		push_error("RunSession.create: a GameConfig and a RunSelection are required")
		return null
	var run := RunSession.new()
	run.game = game_config
	run.selection = run_selection
	run.config = game_config.find_run_config(run_selection.config_id)
	if run.config == null:
		run.config = game_config.default_run
		push_warning("RunSession.create: unknown dungeon '%s'; the default run is played" % run_selection.config_id)
	if run_selection.kind == Enums.DungeonKind.DAILY and game_config.weekend != null and run.config != null:
		run.weekend = game_config.weekend.size_for(run_selection.run_seed, run.config.floor_count)
	if source_profile != null:
		run.profile = source_profile.duplicate_deep()
		run.stored_profile_name = source_profile.name
	else:
		push_warning("RunSession.create: no profile; a blank one is played")
		run.profile = PlayerProfile.create(run_selection.profile_name, "", false, "")
		run.stored_profile_name = run_selection.profile_name
	run._start_level = run.profile.level
	run._treasury_before = run.profile.gold
	run.record_before = AbyssState.deepest(run.profile)
	run._roster_size = run.profile.companions.size()
	run._stash_records = stash_records.duplicate(true)
	run.dungeon_id = run_selection.dungeon_id()
	run.seeds = SeedService.new(run_selection.run_seed)
	run.combat_rng = run.seeds.stream(SeedService.COMBAT)
	run.dodge_rng = run.seeds.stream(SeedService.DODGE)
	run.box_rng = run.seeds.stream(SeedService.BOX)
	run.registry = EntityRegistry.new()
	run.recorder = VisualRecorder.new()
	run.tracker = RunTracker.new()
	run.codex = RunCodex.new()
	run.codex.setup({}, game_config.library, game_config.smith)
	run.feats = RunFeats.new()
	run.feats.setup({}, null)
	run.stealth = Stealth.new()
	run.stealth.setup(game_config.stealth)
	run.turns = TurnSystem.new(run)
	run.factory = EntityFactory.new(run)
	run.damage = DamageService.new(run)
	run.deaths = DeathService.new(run)
	run.experience = Experience.new(run)
	run.points = SkillPoints.new(run)
	run.queries = RunQueries.new(run)
	run.party = Party.new(run)
	run.factory.entity_spawned.connect(run._on_entity_spawned)
	run.factory.entity_despawned.connect(run._on_entity_despawned)
	return run


## Builds the stash, floor 0 and the player (PlayerBuilder, at the floor's spawn), then the guild members of
## [code]selection.party[/code] on the free cells nearest it (MemberBuilder, PartyPlacement; DECISIONS GU22), and
## returns the opening batch: every SPAWN of floor 0, the player's and the members', then "You enter {dungeon}, floor
## 1 of {n}." (UI_DESIGN 8.5), with the field of view already computed. Called once (a second call is a programmer
## error and returns an empty batch).
func start() -> VisualBatch:
	if _started:
		push_error("RunSession.start: the run has already started")
		return VisualBatch.new()
	if game == null or config == null or seeds == null or factory == null or recorder == null:
		push_error("RunSession.start: build the run with RunSession.create")
		return VisualBatch.new()
	_started = true
	# DECISIONS LV12 (step 2): a random run's bands follow the party's highest level (the hero and the chosen members),
	# fixed when its first floor is built.
	if selection.party_level <= 0:
		selection.party_level = RunSelection.party_level_of(profile, selection.party)
	if not def_resolver.is_valid():
		push_warning("RunSession.start: no def_resolver was injected; saved ids cannot be resolved")
	_build_stash()
	recorder.begin_round()
	# Roadmap milestone 24 (DECISIONS TB5): a debug visit starts on its floor (0: the first, as every played run).
	floor_index = maxi(0, selection.debug_floor - 1) if not is_bout() else 0
	current_floor = ArenaBuilder.build(self, selection.bout) if is_bout() else FloorBuilder.build(self, floor_index)
	if current_floor == null:
		push_error("RunSession.start: floor %d of '%s' could not be built" % [floor_index, config.id])
		return recorder.take_batch()
	_feedback_muted += 1
	# DECISIONS TB5 as amended (2026-11-14): a debug visit starts where a played run does, on the floor's spawn (a boss
	# floor's safe room).
	player = PlayerBuilder.build(self, current_floor.spawn)
	if player != null:
		_build_party()
		_build_pet()
	_feedback_muted -= 1
	if tracker != null:
		tracker.record_floor(floor_index)
	if is_bout():
		# DECISIONS CO21: every enemy has noticed the party when the gate closes; the opening line says so.
		var foes := living_enemies()
		for foe: Entity in foes:
			if foe.brain != null and player != null:
				foe.brain.notice_silently(player.cell)
		recorder.emit(VisualEvent.log_line("The gate closes behind you. %d enemies wait." % foes.size(),
				VisualEvent.TONE_INFO))
	elif is_abyss():
		# DECISIONS AB19: the descent's opening line names no floor count (the Abyss has no last floor).
		recorder.emit(VisualEvent.log_line("You enter the Abyss. Floor %d: %s." % [floor_index + 1,
				_biome_name(current_floor)], VisualEvent.TONE_INFO))
	else:
		recorder.emit(VisualEvent.log_line("You enter %s, floor %d of %d." % [_dungeon_name(), floor_index + 1,
				floor_count()], VisualEvent.TONE_INFO))
		if weekend != null:
			recorder.emit(VisualEvent.log_line(WEEKEND_LINE % [weekend.floor_count, weekend.base_floors],
					VisualEvent.TONE_INFO))
	# DECISIONS LV11 (UI_DESIGN 34.5): a hero's first daily marks the exit door's hint; the HUD shows it.
	if not is_bout() and not is_abyss() and selection.kind == Enums.DungeonKind.DAILY and profile != null \
			and not bool(profile.prefs.get(SaveDocument.EXIT_HINT_PREF, false)):
		profile.prefs[SaveDocument.EXIT_HINT_PREF] = true
		exit_hint_due = true
	# DECISIONS PE8: the pet's meal at the payday, said after the opening lines.
	var meal := _meal_line()
	if not meal.is_empty():
		recorder.emit(VisualEvent.log_line(meal, VisualEvent.TONE_INFO))
	# DECISIONS AT21: the first run after the migration to version 10 says once that the points were refunded.
	if profile != null and profile.prefs.get(SaveDocument.ATTRIBUTES_SEEN_PREF, true) == false:
		profile.prefs[SaveDocument.ATTRIBUTES_SEEN_PREF] = true
		attributes_notice_logged = true
		recorder.emit(VisualEvent.log_line(ATTRIBUTES_NOTICE, VisualEvent.TONE_PROGRESS))
	if not is_bout() and player != null:
		# DECISIONS HL5, HL13: the kitchen tops the run's bag up with its bread; it draws nothing.
		var packed := GuildHall.pack(player.inventory, profile, game.hall)
		if packed > 0:
			recorder.emit(VisualEvent.log_line(GuildHall.kitchen_line(GuildHall.kitchen(profile, game.hall), packed),
					VisualEvent.TONE_LOOT))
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


## Free, stash open only: moves [param count] items of a bag stack into the stash ([param to_slot] -1 = anywhere);
## "" or a reason ("The stash is full (50/50)."). Logs "You put in the stash: {items}." (message_logged). When only
## part of the request fits it also logs, and keeps in [member last_transfer_note], what stayed: "The stash is full
## (50/50): Gold ×492 stays in your bag." ("That stack is full: ..." for a drop on a stack that filled up; wave 5).
func stash_deposit(bag_slot: int, count: int, to_slot: int = -1) -> String:
	last_transfer_note = ""
	var reason := _stash_reason()
	if not reason.is_empty():
		return reason
	var moved: Array[Dictionary] = []
	var left: Array[Dictionary] = []
	reason = _transfer(player.inventory, bag_slot, count, stash, to_slot, moved, left)
	if not reason.is_empty():
		return reason
	_log_free("You put in the stash: %s." % ItemPiles.list_text(moved), VisualEvent.TONE_LOOT)
	_note_left(left, stash, to_slot, "in your bag")
	return ""


## Free, stash open only: moves [param count] items of a stash stack into the bag ([param to_slot] -1 = anywhere);
## "" or a reason ("Your bag is full."). Logs "You take from the stash: {items}." (message_logged). When only part
## of the request fits it also logs, and keeps in [member last_transfer_note], what stayed: "Your bag is full: Gold
## ×492 stays in the stash." ("That stack is full: ..." for a drop on a stack that filled up; wave 5). A currency
## stack goes into the purse instead of the bag, so it always fits (DECISIONS GU2).
func stash_withdraw(stash_slot: int, count: int, to_slot: int = -1) -> String:
	last_transfer_note = ""
	var reason := _stash_reason()
	if not reason.is_empty():
		return reason
	var source := stash.stack_at(stash_slot) if _has_slot(stash, stash_slot) else null
	if source != null and source.def != null and source.def.is_currency and count >= 1:
		return _withdraw_gold(stash_slot, count)
	var moved: Array[Dictionary] = []
	var left: Array[Dictionary] = []
	reason = _transfer(stash, stash_slot, count, player.inventory, to_slot, moved, left)
	if not reason.is_empty():
		return reason
	_log_free("You take from the stash: %s." % ItemPiles.list_text(moved), VisualEvent.TONE_LOOT)
	_note_left(left, player.inventory, to_slot, "in the stash")
	return ""


## Free, stash open only: moves a stash stack to [param to_slot] (a swap or a merge); "" or a reason.
func stash_move(from_slot: int, to_slot: int) -> String:
	var reason := _stash_reason()
	if not reason.is_empty():
		return reason
	if not _has_slot(stash, from_slot) or not _has_slot(stash, to_slot):
		return NO_SLOT_REASON
	if stash.stack_at(from_slot) == null:
		return EMPTY_SLOT_REASON
	if from_slot != to_slot:
		stash.move(from_slot, to_slot)
	return ""


## Proposed (wave-4 integration, M14's request; UI_DESIGN 4.12, 4.23, 6.2), free, stash open only: sorts the stash in
## the bag sort's order (Inventory.sort: stacks of the same item merge, then weapons, armour, jewellery, consumables,
## books and valuables, rarity from the highest, then the name; empty slots last). "" or the reason (the stash is
## closed, the run ended). The stash emits changed once when anything moved; nothing is logged (a sort is no transfer).
## Unity's stash kept its insertion order and had no sort (port spec items, Inventory UX); the port sorts both grids
## alike (DECISIONS G20: sorting is free).
func stash_sort() -> String:
	var reason := _stash_reason()
	if not reason.is_empty():
		return reason
	stash.sort()
	return ""


## Proposed (ARCHITECTURE §16), free, stash open only: moves every bag stack into the stash, in bag order, as much as
## fits (topping up the stash's stacks, then its first empty slots). "" when anything moved, logged as "You put in the
## stash: {items}." plus, when some did not fit, "The stash is full (50/50): {items} stay in your bag."
## (message_logged); else the reason: an empty bag, or "The stash is full (50/50).". The UI's own report ("Moved 5
## items. 1 did not fit", UI_DESIGN 4.12) can compare the bag before and after.
func stash_deposit_all() -> String:
	var reason := _stash_reason()
	if not reason.is_empty():
		return reason
	var bag := player.inventory
	if bag.used_slots() == 0:
		return BAG_EMPTY_REASON
	var moved: Array[Dictionary] = []
	var kept: Array[Dictionary] = []
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack == null:
			continue
		var def := stack.def
		var amount := bag.transfer(i, stack.count, stash, -1)
		if amount > 0:
			moved.append({ItemPiles.KEY_DEF: def, ItemPiles.KEY_COUNT: amount})
		var rest := bag.stack_at(i)
		if rest != null:
			kept.append({ItemPiles.KEY_DEF: rest.def, ItemPiles.KEY_COUNT: rest.count})
	if moved.is_empty():
		return _full_reason(stash)
	_log_free("You put in the stash: %s." % ItemPiles.list_text(moved), VisualEvent.TONE_LOOT)
	if not kept.is_empty():
		var verb := "stays" if kept.size() == 1 else "stay"
		_log_free("The stash is full (%d/%d): %s %s in your bag." % [stash.used_slots(), stash.capacity,
				ItemPiles.list_text(kept), verb], VisualEvent.TONE_INFO)
	return ""


## Proposed addition (DECISIONS GU2, ARCHITECTURE §20.4): adds [param amount] gold to the hero's purse, the one way
## into it (found gold through [method add_found_gold], a stash withdrawal, a landing's purse); returns the amount added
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


## Free: closes the stash (emits stash_changed(false) when it was open). The turn system also closes it at the end
## of a round when no stash chest is within reach (DECISIONS G24), and a descent or the end of the run closes it.
func close_stash() -> void:
	if not stash_open:
		return
	stash_open = false
	stash_changed.emit(false)


## Free: spends attribute points, [code]{&"strength": n, &"dexterity": n, &"intellect": n}[/code], all or nothing;
## "" or a reason (SkillPoints.allocate, which notifies profile_changed).
func allocate_points(alloc: Dictionary) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if points == null:
		return "There is no character to train."
	return points.allocate(alloc)


## Proposed addition (DECISIONS GU21; ARCHITECTURE §20.6), free: gives [param order] (Enums.CompanionOrder) to the
## living member whose entity id is [param member_id] (0 = every living member); it applies from the member's next
## decision, so an order given before the hero acts applies this round. Attack needs [param target_id], a living enemy;
## Hold holds [param cell] (default: where the member stands). Go to and Scout are phase 3. "" or a reason; emits
## party_changed.
func order(member_id: int, new_order: int, target_id: int = 0, cell: Vector2i = PartyOrders.NO_CELL) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	var guild := game.guild if game != null else null
	var later := new_order == Enums.CompanionOrder.GO_TO or new_order == Enums.CompanionOrder.SCOUT
	if later and (guild == null or not guild.has_phase(3)):
		return NOT_YET_REASON
	var targets := _order_takers(member_id)
	if targets.is_empty():
		return NO_MEMBER_REASON
	if new_order == Enums.CompanionOrder.ATTACK:
		var foe := registry.get_entity(target_id) if registry != null else null
		if foe == null or not foe.is_combatant() or not player.is_hostile_to(foe):
			return NO_ENEMY_REASON
	if new_order == Enums.CompanionOrder.GO_TO:
		if cell == PartyOrders.NO_CELL or current_floor == null or not current_floor.in_bounds(cell) \
				or not current_floor.is_explored(cell) or not current_floor.is_walkable(cell):
			return GO_TO_CELL_REASON
	var known := {}
	if new_order == Enums.CompanionOrder.SCOUT:
		for foe: Entity in queries.visible_hostiles():
			known[foe.id] = true
	for member: Entity in targets:
		var anchor := cell
		if new_order == Enums.CompanionOrder.HOLD and anchor == PartyOrders.NO_CELL:
			anchor = member.cell
		party.orders.give(member.id, new_order, target_id, anchor)
		if new_order == Enums.CompanionOrder.SCOUT:
			party.orders.set_scout_known(member.id, known)
	party.mark_changed()
	party.take_changed()
	party_changed.emit()
	return ""


## Proposed addition (DECISIONS GU21), free: sets the stance (Enums.Stance) of the living member [param member_id]
## (0 = every living member). Phase 3: refused before it. "" or a reason; emits party_changed.
func set_stance(member_id: int, stance: int) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if game == null or game.guild == null or not game.guild.has_phase(3):
		return NOT_YET_REASON
	var targets := _order_takers(member_id)
	if targets.is_empty():
		return NO_MEMBER_REASON
	for member: Entity in targets:
		party.orders.set_stance(member.id, stance)
	party_changed.emit()
	return ""


## Addition (DECISIONS MS4, MS5; ARCHITECTURE §45.2), free: asks the living guild member [param member_id] to cast
## [param skill] on the entity [param target_id] (0 for a self skill). Its next decision casts it, walks into reach or
## waits out a cooldown (CompanionBrain's request step); a new request replaces the old one, its order stays. "" or the
## reason (MemberSkills.request_reason: a skill it cannot use or pay for, a target it may not be asked to aim at, the
## core's own refusal when nothing else stands in the way); emits party_changed.
func request_cast(member_id: int, skill: SkillDef, target_id: int = 0) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	var member := party.member_by_id(member_id) if party != null else null
	var target: Entity = registry.get_entity(target_id) if target_id != 0 and registry != null else null
	reason = MemberSkills.request_reason(self, member, skill, target)
	if not reason.is_empty():
		return reason
	var self_cast := MemberSkills.kind_of(skill) == MemberSkills.KIND_SELF
	party.orders.request_cast(member.id, skill, 0 if self_cast or target == null else target.id,
			PartyOrders.NO_CELL if self_cast or target == null else target.cell)
	party.mark_changed()
	party.take_changed()
	party_changed.emit()
	return ""


## Addition (MS5), free: drops the cast request of the member [param member_id] (0 = every member's). "" or a reason;
## emits party_changed.
func cancel_request(member_id: int) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if party == null:
		return NO_MEMBER_REASON
	for member: Entity in party.members:
		if member_id == 0 or member.id == member_id:
			party.orders.cancel_request(member.id)
	party.mark_changed()
	party.take_changed()
	party_changed.emit()
	return ""


## Addition (DECISIONS ST9, ST12, ST21; ARCHITECTURE §29.4), free: the party starts ([param on] true) or stops
## sneaking. "" or the reason: the run is over or a round is resolving, or, to start, Stealth.sneak_reason (no stealth
## rules, a bout); stopping is never refused otherwise. A change logs "You start sneaking." or "You stop sneaking."
## (message_logged, info) and emits sneak_changed; asking for the mode the party is in changes nothing.
func set_sneaking(on: bool) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if stealth == null:
		return Stealth.OFF_REASON if on else ""
	if on:
		reason = stealth.sneak_reason(self)
		if not reason.is_empty():
			return reason
	if stealth.sneaking == on:
		return ""
	stealth.set_sneaking(on)
	_log_free(Stealth.LINE_ON if on else Stealth.LINE_OFF, VisualEvent.TONE_INFO)
	sneak_changed.emit(on)
	return ""


## Addition (DECISIONS ST9): true while the party sneaks.
func is_sneaking() -> bool:
	return stealth != null and stealth.sneaking


## Free: valid while the player stands on the exit door between rounds; records the pending request and emits
## leave_requested(info) (the dialog, DECISIONS S3). "" or a reason.
func request_leave() -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if player == null or not player.is_alive():
		return TurnSystem.UNABLE_REASON
	if is_bout():
		return NO_GATE_REASON
	if not is_on_exit():
		return NOT_ON_EXIT_REASON
	_leave_pending = true
	leave_requested.emit(leave_info())
	return ""


## Needs a pending leave request. A first visit commits through [member save_sink] and the leave XP is granted only
## after a successful commit (DECISIONS S3); a revisit keeps nothing. Ends the run, except after a failed commit,
## which keeps the run going and returns the error (the request stays pending, so the dialog can retry or cancel).
## On a first visit the bag, equipment and known skills are written into the working copy, the dungeon is marked
## visited (an offline daily under its own id, S6), and the committed candidate already holds the leave XP, the purse
## banked into its treasury (DECISIONS GU2) and a daily's met contracts (GU14, once per date); the working copy's
## treasury and guild day follow only after the commit succeeded.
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
	if profile.has_visited(dungeon_id):
		_leave_pending = false
		outcome.ok = true
		outcome.result = end_run(Enums.RunEnd.LEFT_UNSAVED)
		return outcome
	PlayerBuilder.sync_to_profile(player, profile)
	party.sync_to_profile(profile)
	var leave_xp := _leave_xp_base()
	var candidate := profile.duplicate_deep()
	candidate.gold += purse()
	_pay_contracts(candidate)
	# DECISIONS AB7, AB8: an Abyss leave carries the record and pays the bounties due, in the same write.
	var bounty_floors: Array[int] = []
	var bounty_gold := 0
	if is_abyss():
		AbyssState.record_descent(candidate, deepest(), selection.date_text)
		bounty_floors = AbyssState.bounties_due(candidate, deepest(), game.abyss)
		bounty_gold = AbyssState.pay_bounties(candidate, deepest(), game.abyss)
	_grant_scratch_xp(candidate, leave_xp)
	_commit_party(candidate, leave_xp)
	_commit_pet(candidate, leave_xp)
	var pushed := _commit_grateful(candidate)
	if not candidate.visited.has(dungeon_id):
		candidate.visited.append(dungeon_id)
	var error := save_sink.commit_run(candidate, stash_commit_records()) if save_sink != null else ""
	if not error.is_empty():
		outcome.error = error
		return outcome
	_leave_pending = false
	profile.gold = candidate.gold
	profile.guild = candidate.guild.duplicate(true)
	profile.abyss = candidate.abyss.duplicate(true)
	_bounty_floors = bounty_floors
	_bounty_gold = bounty_gold
	_grateful_pushed = pushed
	profile.grateful.clear()
	for waiting: CompanionRecord in candidate.grateful:
		profile.grateful.append(waiting.duplicate_deep())
	_leave_xp_granted = experience.grant(leave_xp) if experience != null and leave_xp > 0 else 0
	if not profile.visited.has(dungeon_id):
		profile.visited.append(dungeon_id)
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


## Abandons the run (the escape menu): nothing is saved, and for ironman it counts as a death, so the profile is
## deleted (DECISIONS S3, S5). Returns the summary (the existing one when the run already ended). **Changed**
## (DECISIONS CO20): in a bout it is [method yield_bout], which never deletes.
func abandon() -> RunResult:
	if ended:
		return _result
	if is_bout():
		return yield_bout()
	return end_run(Enums.RunEnd.ABANDONED)


## Addition (DECISIONS CO; ARCHITECTURE §22.4): true when this run is a Colosseum bout.
func is_bout() -> bool:
	return selection != null and selection.kind == Enums.DungeonKind.BOUT and selection.bout != null


## Addition (DECISIONS AB; ARCHITECTURE §24.4): true when this run is an Abyss descent (with the Abyss's rules in the
## content).
func is_abyss() -> bool:
	return selection != null and selection.kind == Enums.DungeonKind.ABYSS and game != null and game.abyss != null


## Addition (DECISIONS AB4): true when the dungeon has no last floor (the HUD reads "Floor 7", never "of n").
func is_endless() -> bool:
	return is_abyss()


## Addition (DECISIONS AB5): the rules of the Abyss's floor [param p_floor_number] (1-based), or null off the Abyss
## (FloorBuilder's question).
func abyss_depth(p_floor_number: int) -> AbyssDepth:
	return game.abyss.depth(p_floor_number) if is_abyss() else null


## Addition: the floor being played, 1-based.
func floor_number() -> int:
	return floor_index + 1


## Addition (DECISIONS AB8): the deepest floor the run reached (floors only go down, so the current one), 1-based.
func deepest() -> int:
	return floor_index + 1


## Addition (DECISIONS AB9): the total of the paydays owed so far.
func owed_total() -> int:
	var total := 0
	for day: Dictionary in paydays:
		total += int(day.get("total", 0))
	return total


## Addition (DECISIONS AB9, AB20, AB23): the payday going down now would charge (the descend prompt shows it), or {}
## when the next floor does not start a stretch, off the Abyss, after the run ended or without a roster: an
## AbyssOps.payday dictionary of the members still in the descent, plus "floor" (the next floor).
func next_payday() -> Dictionary:
	if not is_abyss() or ended or profile == null or profile.companions.is_empty():
		return {}
	var next := floor_number() + 1
	if not game.abyss.starts_stretch(next):
		return {}
	var day := AbyssOps.payday(profile, _living_uids(), game.guild)
	day["floor"] = next
	return day


## Addition (DECISIONS CO7): every hostile combatant still standing on the floor (summons included), in registration
## order; empty without a hero.
func living_enemies() -> Array[Entity]:
	var out: Array[Entity] = []
	if registry == null or player == null:
		return out
	for e: Entity in registry.live():
		if e != player and e.is_combatant() and player.is_hostile_to(e):
			out.append(e)
	return out


## Addition (DECISIONS CO8): true when a bout's round may end in a win: a bout, not over and not won yet, the hero
## alive and no hostile combatant left. TurnSystem asks it at the end of every round.
func bout_cleared() -> bool:
	return is_bout() and not ended and not bout_won and player != null and player.is_alive() \
			and living_enemies().is_empty()


## Addition (DECISIONS CO8, CO19): the bout is won (TurnSystem calls it after the round's round_resolved, when
## [method bout_cleared]): [member bout_won], the items left on the sand gathered into the bag, then the stash (what
## fits nowhere is lost and named in the summary), and bout_victory with the prize the win pays. Once.
func on_bout_cleared() -> void:
	if bout_won or not is_bout():
		return
	bout_won = true
	_gather_sand()
	var rules := game.colosseum
	var tier := selection.bout.tier
	var clean := tracker.is_clean(party) if tracker != null else true
	var bonus := rules.clean_bonus_for(selection.bout) if rules != null and clean else 0
	# Milestone 22 step 6 (DECISIONS LV24, LV25): the card's purse, grown with its difficulty (×3 for a boss bout).
	var prize := rules.prize_for(selection.bout, clean) if rules != null else 0
	bout_victory.emit({"tier": tier, "prize": prize, "clean": clean, "clean_bonus": bonus})


## Addition (DECISIONS CO8, S3): writes a won bout, like a first-visit leave: the hero's bag, gear and skills and the
## living members' gear into the working copy, then a candidate with the prize in its treasury and the bout marked won
## for its date (ColosseumOps.win), the falls (wounded, counted) and the ironman deaths (off the roster), committed
## through [member save_sink] in one write. Only after it succeeded does the working copy take the treasury and the
## record, and the run end as WON. A failed commit keeps the bout won and the run going, and returns the error, so the
## dialog can retry (or yield).
func claim_victory() -> LeaveResult:
	var outcome := LeaveResult.new()
	if ended:
		outcome.error = ENDED_REASON
		return outcome
	if not bout_won:
		outcome.error = NOT_WON_REASON
		return outcome
	PlayerBuilder.sync_to_profile(player, profile)
	party.sync_to_profile(profile)
	var card := selection.bout
	var candidate := profile.duplicate_deep()
	var clean := tracker.is_clean(party) if tracker != null else true
	ColosseumOps.win_card(candidate, card, clean, game.colosseum)
	_commit_bout_party(candidate)
	var error := save_sink.commit_run(candidate, stash_commit_records()) if save_sink != null else ""
	if not error.is_empty():
		outcome.error = error
		return outcome
	profile.gold = candidate.gold
	profile.colosseum = candidate.colosseum.duplicate(true)
	outcome.ok = true
	outcome.result = end_run(Enums.RunEnd.WON)
	return outcome


## Addition (DECISIONS CO9, CO20): yields the bout (the escape menu's Yield the bout, a failed win's Leave unsaved, the
## quit dialog): it ends as YIELDED, nothing of the bout is kept, the falls and the loss are written, and the profile
## is never deleted, ironman included. Returns the summary (the existing one when the run already ended).
func yield_bout() -> RunResult:
	if ended:
		return _result
	return end_run(Enums.RunEnd.YIELDED)


## Addition (DECISIONS CO8): [param actor] used up one [param def] (UseItemAction). In a bout it costs the clean bonus:
## the tracker keeps the line ("Sylla drank a Health Potion."), and the first such event of the bout logs
## [constant UNCLEAN_LINE]. Off a bout nothing is recorded.
func note_used_up(actor: Entity, def: ItemDef) -> void:
	if not is_bout() or tracker == null or def == null or actor == null:
		return
	var who := "You" if actor == player else actor.display_name()
	var item := ItemPiles.item_name(def)
	var article := "an" if not item.is_empty() and "AEIOUaeiou".contains(item[0]) else "a"
	tracker.record_use("%s %s %s %s." % [who, _used_verb(def), article, item])
	note_unclean()


## Addition (DECISIONS CO8): logs [constant UNCLEAN_LINE] the first time a bout stops being clean (an item used up, a
## member down: DeathService calls it for a fall). Off a bout, or once logged, nothing.
func note_unclean() -> void:
	if not is_bout() or _unclean_logged or recorder == null:
		return
	_unclean_logged = true
	recorder.emit(VisualEvent.log_line(UNCLEAN_LINE, VisualEvent.TONE_INFO))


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
	if stash != null:
		stash.dispose()
	if party != null:
		party.dispose()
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
	save_sink = null
	def_resolver = Callable()


## Performs the pending descend (§7.10): despawns every non-player entity, clears the registry except the player,
## builds floor f+1, places the player at its spawn, grants descend_xp, records the new floor's SPAWN events and marks
## the batch floor_changed. The turn system calls it after the player's DescendAction.
##
## In order: the stash closes; every other entity is despawned silently (the batch's floor_changed drops every view)
## and the registry keeps only the player and the living guild members (DECISIONS GU22: the whole living party goes
## down, however far away); the recorder marks the floor change; FloorBuilder builds the next floor (its SPAWN
## events); the player arrives on its spawn (SPAWN), then each member on the free cell nearest it (PartyPlacement,
## SPAWN), their orders back to Follow; "You go down to floor {f}: {biome}. (+15 XP)" with the
## XP actually granted; the field of view. HP and mana are not refilled (G6).
func descend() -> void:
	pending_descend = false
	if not can_descend() or player == null or current_floor == null or factory == null:
		return
	close_stash()
	# DECISIONS AB9, AB20: going down into a stretch's first floor charges a payday, read before the floor changes.
	var payday := next_payday()
	# DECISIONS AC4, AC14: leaving the floor is checked before it goes (Gentle, Thorough's tally), logged after the
	# descent's line.
	var feat_lines := feats.note_floor_left(self) if feats != null else PackedStringArray()
	var old_floor := current_floor
	var travellers: Array[Entity] = [player]
	travellers.append_array(party.living())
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
	_place_members(next_floor)
	if tracker != null:
		tracker.record_floor(floor_index)
	var line := VisualEvent.log_line("", VisualEvent.TONE_INFO)
	recorder.emit(line)
	var descend_xp := descent_xp_of(floor_index)
	var xp := experience.grant(descend_xp) if experience != null and descend_xp > 0 else 0
	line.text = "You go down to floor %d: %s." % [floor_index + 1, _biome_name(next_floor)]
	if xp > 0:
		line.text += " (+%d XP)" % xp
	if is_abyss():
		_arrive_in_abyss(payday)
	if feats != null:
		feat_lines.append_array(feats.note_depth(self))
	log_feats(feat_lines)
	update_fov()


## Addition (DECISIONS AC14; ARCHITECTURE §28.5): logs each of [param lines] (the feats' lines) in the progress tone.
func log_feats(lines: PackedStringArray) -> void:
	if recorder == null:
		return
	for text: String in lines:
		recorder.emit(VisualEvent.log_line(text, VisualEvent.TONE_PROGRESS))


## True when the run can descend: not ended and not on the final floor (DescendAction checks it).
func can_descend() -> bool:
	return not ended and (is_abyss() or floor_index < floor_count() - 1)


## Proposed: opens the stash (InteractAction on the stash chest): stash_open and stash_changed(true). Every bump
## emits, also while the session is already open: UI_DESIGN 4.12 opens the Character window on the Stash tab, or
## switches to it, on each bump, so a bump after the player closed the window shows the stash again instead of costing
## a turn for nothing (M5's review). Ignored once the run ended.
func open_stash() -> void:
	if ended:
		return
	stash_open = true
	stash_changed.emit(true)


## Proposed: recomputes the floor's visible cells from the player's cell and adds them to the explored memory
## (§7.11) through DungeonFloor.apply_view, which also marks the entities standing there as seen (§16); the turn
## system calls it at the end of every round and RunSession after every floor build. The radius is rules.fov_radius
## and [constant REVEAL_WALLS] applies. Changed (DECISIONS GU24, ARCHITECTURE §20.6): the view is the union of the
## hero's and every living member's (PartyVision.compute); a solo run computes exactly the hero's.
func update_fov() -> void:
	if current_floor == null or player == null:
		return
	if is_bout():
		# DECISIONS CO7: the arena is lit, every cell in view all bout (sight for targeting still needs a clear line).
		var lit := PackedByteArray()
		lit.resize(current_floor.width * current_floor.height)
		lit.fill(1)
		current_floor.apply_view(lit)
		return
	current_floor.apply_view(PartyVision.compute(self))
	# DECISIONS EN18: the first sight of the floor's encounter logs its discovery line.
	Encounters.note_seen(self, current_floor)
	# DECISIONS CH17: the first sight of the floor's champion door logs its line.
	Champions.note_seen(self, current_floor)
	# Milestone 22 step 3 (DECISIONS LV15): the boss's first sight logs its line, which the HUD shows as its banner.
	Bosses.note_seen(self, current_floor)
	# DECISIONS FR9: a sneaking party spots the hidden traps within reach and in sight.
	Traps.spot(self, current_floor)


## Proposed: ends the run as [param kind] (with [param cause_of_death] for a death): commits nothing itself,
## deletes an ironman profile on DIED or ABANDONED, sets [member ended] and [member end_kind], emits run_ended and
## returns the summary. The turn system calls it on a player death; leave and abandon use it. Idempotent: once the run
## ended it returns the existing summary and emits nothing. **Changed** (DECISIONS GY12): the ironman profile is buried
## (deleted with its stone, through [method SaveSink.bury_profile]) after the summary and its run-end feats are made.
func end_run(kind: Enums.RunEnd, cause_of_death: String = "") -> RunResult:
	if ended:
		return _result
	ended = true
	end_kind = kind
	_leave_pending = false
	pending_descend = false
	if turns != null:
		turns.phase = Enums.TurnPhase.ENDED
	close_stash()
	var deadly := kind == Enums.RunEnd.DIED or kind == Enums.RunEnd.ABANDONED
	var ironman_end := deadly and profile != null and profile.ironman
	_result = _make_result(kind, cause_of_death, ironman_end)
	# DECISIONS AC4, AC10: the run-end feats and the title, on the result the summary and the run-end write read.
	if feats != null:
		feats.finish(self, _result)
	# DECISIONS GY5, GY12: an ironman hero's death or abandon buries its profile, with the stone made from the result
	# (the title included); a failed burial ends the run as a failed deletion always did.
	var deleted := ironman_end and _bury_ironman_profile(_result)
	if ironman_end and not deleted:
		_result = _make_result(kind, cause_of_death, false)
		if feats != null:
			feats.finish(self, _result)
	if not deleted:
		_record_party(_result)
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


## Proposed addition: the number of floors of this dungeon (at least 1). **Changed** (DECISIONS WE3): a weekend daily's
## own count. **Changed** (step 2, DECISIONS LV12): a random run whose bands follow the party has one floor per
## LevelRules.random_bands entry (2, as before).
func floor_count() -> int:
	if weekend != null:
		return weekend.floor_count
	if FloorBands.follows_party(config, selection, game):
		return game.levels.random_bands.size()
	return maxi(1, config.floor_count) if config != null else 1


## Addition (step 2, DECISIONS LV7, LV12; ARCHITECTURE §41.4): the monster levels of floor [param index] (0-based; -1
## = the current floor): FloorBands.band_of; FloorBands.NONE without bands (no level rules, a bout, the Abyss).
func band(index: int = -1) -> Vector2i:
	return FloorBands.band_of(self, floor_index if index < 0 else index)


## Addition (step 2, LV12): the party level a random run's bands follow: the selection's (the hero's and the chosen
## members' highest, RunSelection.party_level_of when the menu left it unset), else the hero's.
func band_level() -> int:
	if selection != null and selection.party_level > 0:
		return selection.party_level
	return profile.level if profile != null else 1


## Addition (step 2, DECISIONS LV11; ARCHITECTURE §41.4): the party's highest level now: the hero's and the members'
## who came and still stand (MonsterLevels.party_level: the pet left out).
func party_level() -> int:
	return MonsterLevels.party_level(self)


## Addition (step 2, DECISIONS LV11; UI_DESIGN 34.3): what the descent dialog says about the next floor:
## [code]{floor: int (1-based), band: Vector2i, recommended: Vector2i, party: [{name, level, tone}], above: bool,
## top_tone: int}[/code]. The party is the hero first, then the members who came and still stand, in slot order (the
## pet left out), each level's tone that of the floor's top level against it (Enums.GapTone); [code]above[/code] is
## true when the floor's top level is above the party's highest (the dialog always opens), [code]top_tone[/code] the
## top level's tone against the hero. Empty on the last floor, or without a band (a bout, no level rules). Step 6: an Abyss
## descent's too, by the Abyss's ladder (FloorBands.abyss_band, its boss floors by Bosses.level_of).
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
	if party != null:
		for member: Entity in party.living():
			if member != null and not member.is_pet():
				people.append(_descent_person(member.display_name(), member.level, top, rules))
	var top_tone := Levels.tone(top.y - MonsterLevels.hero_level(self), rules) if rules != null \
			else Enums.GapTone.EVEN
	return {"floor": floor_index + 2, "band": next, "recommended": top, "party": people,
			"above": FloorBands.is_above(top, party_level()), "top_tone": top_tone, "boss": boss_level}


## Addition (step 2, DECISIONS LV13, GU14 as amended): the contracts' pay factor of a leave now: 1 grown by
## LevelRules.gold_growth a level from LevelRules.reward_level to the top of the deepest band reached
## (Levels.band_reward; floor 1's band pays the definitions' rewards, floor 6's about ×4.9); 1 without a band.
func contract_factor() -> float:
	var rules := MonsterLevels.rules_of(game)
	var reached := band(deepest() - 1)
	if rules == null or reached == FloorBands.NONE:
		return 1.0
	return Levels.band_reward(1.0, reached.y, rules.gold_growth, rules)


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


## Addition (DECISIONS WE2): true for a weekend daily.
func is_weekend() -> bool:
	return weekend != null


## Proposed addition: true when the living player stands on the exit door (DECISIONS S3: the only way out).
func is_on_exit() -> bool:
	if player == null or current_floor == null:
		return false
	var feature := current_floor.occupancy.feature_at(player.cell)
	return feature != null and feature.interact == Enums.InteractKind.EXIT


## Proposed addition: what the leave dialog says now (request_leave emits it): a first visit or a revisit, the
## ironman flag, the leave XP a successful commit would grant (Experience.added_for: 0 on a revisit or at the level
## cap, and only what counts below the cap, so the dialog never promises more than the summary reports), the run's XP
## multiplier and whether it is a daily (UI_DESIGN 4.17).
func leave_info() -> LeaveInfo:
	var info := LeaveInfo.new()
	info.first_visit = profile != null and not profile.has_visited(dungeon_id)
	info.ironman = profile != null and profile.ironman
	if info.first_visit and experience != null:
		info.xp_reward = experience.added_for(_leave_xp_base())
	info.multiplier = experience.multiplier if experience != null else 1.0
	info.daily = selection != null and selection.kind == Enums.DungeonKind.DAILY
	if weekend != null and info.first_visit and experience != null and deepest() < floor_count():
		# DECISIONS WE6: what the last floor would earn, below it.
		info.weekend_floor = floor_count()
		info.weekend_xp = experience.added_for(_leave_xp_from(floor_count()))
	if is_abyss() and profile != null:
		info.abyss = true
		info.floor_number = floor_number()
		info.purse = purse()
		info.paydays_owed = owed_total()
		if info.first_visit:
			for landing: int in AbyssState.bounties_due(profile, deepest(), game.abyss):
				info.bounty_floors.append(landing)
				info.bounty_gold += game.abyss.bounty_of(landing)
	return info


## Proposed addition: the stash records a commit writes: the live stash ([member stash]'s records) followed by the
## records [method start] could not place (unknown ids, no room), written back unchanged (DECISIONS S1).
func stash_commit_records() -> Array:
	var records: Array = []
	if stash != null:
		records.append_array(stash.to_records())
	records.append_array(_stash_left.duplicate(true))
	return records


## Proposed addition: the summary of the ended run (null while it goes on).
func result() -> RunResult:
	return _result


# --- private -------------------------------------------------------------------------------------------------------

func _build_stash() -> void:
	var slots := game.limits.stash_slots if game.limits != null else InventoryLimits.new().stash_slots
	if stash_slots > 0:
		slots = stash_slots
	stash = Inventory.new(slots)
	_stash_left = stash.from_records(_stash_records, resolve_def)


func _dungeon_name() -> String:
	if config == null:
		return "the dungeon"
	return config.display_name if not config.display_name.is_empty() else String(config.id)


static func _biome_name(dfloor: DungeonFloor) -> String:
	var biome: BiomeDef = dfloor.biomes[0] if not dfloor.biomes.is_empty() else null
	if biome == null:
		return "unknown depths"
	return biome.display_name if not biome.display_name.is_empty() else String(biome.id)


# The Abyss's part of an arrival (DECISIONS AB6, AB8, AB9, AB18, AB19), after the floor is built and the party placed:
# the stretch's payday (read at the stairs) owed, a landing's purse and rest, the record line, logged in that order.
# The record line shows once a descent, on the first floor past a record a descent set before.
func _arrive_in_abyss(payday: Dictionary) -> void:
	var rules := game.abyss
	var here := floor_number()
	if rules.is_landing(here):
		# Milestone 22 step 6 (DECISIONS LV5, AB6 as amended): the landing's purse grows with its band's levels.
		var gold := add_gold(AbyssOps.landing_purse(rules, here, game))
		_landings.append(here)
		_landing_gold += gold
		for e: Entity in party.everyone():
			if e.stats != null:
				e.stats.hp.refill()
				e.stats.mana.refill()
		recorder.emit(VisualEvent.log_line("Landing: floor %d. +%d gold in your purse. Health and mana restored." % [
				here, gold], VisualEvent.TONE_LOOT))
	if not payday.is_empty():
		paydays.append(payday)
		recorder.emit(VisualEvent.log_line("A new stretch: another payday, %d, is owed." % int(payday.get("total", 0)),
				VisualEvent.TONE_INFO))
	if record_before > 0 and here == record_before + 1:
		recorder.emit(VisualEvent.log_line("Floor %d: a new record." % here, VisualEvent.TONE_PROGRESS))


# The uids of the members still in the descent (alive), in slot order.
func _living_uids() -> PackedStringArray:
	var out := PackedStringArray()
	if party == null:
		return out
	for member: Entity in party.living():
		if not party.is_pet(member):
			out.append(member.member_uid)
	return out


# The Abyss's part of the run-end write's outcome (DECISIONS AB8, AB9, AB21): the deepest floor, the date for a new
# record and the paydays owed; {} off the Abyss.
func _abyss_outcome() -> Dictionary:
	if not is_abyss():
		return {}
	return {"deepest": deepest(), "date": selection.date_text, "paydays": paydays.duplicate(true)}


func _leave_xp_base() -> int:
	return _leave_xp_from(deepest())


# The leave XP base of a leave whose deepest floor is [param reached]: the progression's leave XP, plus a weekend
# daily's bonus for the floors past the dungeon type's count (DECISIONS WE6). **Changed** (step 2, DECISIONS LV13):
# with a band, LevelRules.leave_xp grown by the band's top level of the floor reached (Levels.band_reward), at least 1;
# the weekend's per-floor bonus retires into it (0 in the shipped rules).
func _leave_xp_from(reached: int) -> int:
	var base := game.progression.leave_xp if game != null and game.progression != null else 0
	base = FloorBands.leave_xp(band(maxi(0, reached - 1)), MonsterLevels.rules_of(game), base)
	if weekend != null and base > 0:
		base += weekend.leave_bonus(reached)
	return base


# One person of descent_info's party: [param who]'s name and level, its tone the floor's top level against it.
static func _descent_person(who: String, level: int, next: Vector2i, rules: LevelRules) -> Dictionary:
	var tone := Levels.tone(next.y - level, rules) if rules != null and level > 0 else Enums.GapTone.EVEN
	return {"name": who, "level": level, "tone": tone}


# Applies the leave XP to [param candidate] with the run's own XP rules (a scratch Experience over a bare session
# without recorder, tracker or player: no event, no tally, no signal anyone hears), so the committed profile holds it
# before the working copy is granted anything.
func _grant_scratch_xp(candidate: PlayerProfile, amount: int) -> void:
	if amount <= 0 or experience == null:
		return
	var scratch := RunSession.new()
	scratch.game = game
	scratch.profile = candidate
	var scratch_xp := Experience.new(scratch)
	scratch_xp.multiplier = experience.multiplier
	scratch_xp.grant(amount)


# Builds the members of selection.party (DECISIONS GU19, GU22): each known, not wounded record of the working copy, at
# most GuildConfig.max_party of them, on the free cells nearest the hero in slot order. The payday already checked the
# party (App.start_run); a member that cannot come here (unknown, wounded, no room) is skipped with a warning.
func _build_party() -> void:
	if selection == null or selection.party.is_empty() or game == null or game.guild == null or profile == null:
		return
	var records: Array[CompanionRecord] = []
	for uid: String in selection.party:
		var record := profile.companion(uid)
		if record == null or record.is_wounded():
			push_warning("RunSession: the member '%s' cannot come (unknown or wounded)" % uid)
			continue
		if records.size() >= maxi(0, game.guild.max_party):
			push_warning("RunSession: the party is full; '%s' stays home" % uid)
			continue
		records.append(record)
	var cells := PartyPlacement.arrival_cells(current_floor, player.cell, records.size())
	for i: int in records.size():
		if i >= cells.size():
			push_warning("RunSession: no room for '%s' next to the hero" % records[i].uid)
			break
		var member := MemberBuilder.build(self, records[i], cells[i])
		if member != null:
			party.add(member, records[i])
			_apply_default_behaviour(member, records[i])


# A member's run starts with its record's default stance and order (GU21's phase-3 note): the stance as saved, and a
# default Hold holding the cell it arrives on (Follow otherwise). Nothing before phase 3.
func _apply_default_behaviour(member: Entity, record: CompanionRecord) -> void:
	if game == null or game.guild == null or not game.guild.has_phase(3):
		return
	party.orders.set_stance(member.id, Enums.stance_from_key(StringName(str(record.behaviour.get("stance", "")))))
	if Enums.order_from_key(StringName(str(record.behaviour.get("order", "")))) == Enums.CompanionOrder.HOLD:
		party.orders.give(member.id, Enums.CompanionOrder.HOLD, 0, member.cell)


# Places the living members on [param dfloor] around the player after a descent (GU22), each recorded as a SPAWN; a
# member without room stays off the floor until the next one (never in practice: floors have room). Orders reset.
func _place_members(dfloor: DungeonFloor) -> void:
	var travellers := party.living()
	party.orders.reset_orders()
	if travellers.is_empty():
		return
	var cells := PartyPlacement.arrival_cells(dfloor, player.cell, travellers.size())
	for i: int in travellers.size():
		var member := travellers[i]
		if i >= cells.size():
			push_warning("RunSession.descend: no room for %s on floor %d" % [member.display_name(), floor_index + 1])
			continue
		dfloor.occupancy.move(member, cells[i])
		recorder.emit(VisualEvent.spawn(member.id, member.cell))
	party.mark_changed()


# The living members an order or a stance for [param member_id] reaches (0 = every living member).
func _order_takers(member_id: int) -> Array[Entity]:
	var out: Array[Entity] = []
	if party == null:
		return out
	for member: Entity in party.living():
		if member_id == 0 or member.id == member_id:
			out.append(member)
	return out


# The members' part of the leave commit (DECISIONS GU30): the members who died this run leave [param candidate]'s
# roster (their gear lies on the floor, or in the bag if the hero carried it), and every living member that is
# learning gains the leave XP there by the hero's curve and the run's multiplier, as the live grant after the commit
# will (Party.grant_xp), so the committed records match the run's.
func _commit_party(candidate: PlayerProfile, leave_xp: int) -> void:
	if party == null or party.is_empty():
		return
	for uid: String in party.dead:
		var record := candidate.companion(uid)
		if record != null:
			candidate.companions.erase(record)
		candidate.party_last.erase(uid)
	var gained := MemberProgress.gain_for(leave_xp, experience.multiplier if experience != null else 1.0)
	var curve := game.progression.level_curve if game != null and game.progression != null else null
	for member: Entity in party.living():
		var record := candidate.companion(member.member_uid)
		# DECISIONS AT17: the member's race bonus, as Party.grant_xp applies it.
		MemberProgress.add_xp(record, MemberProgress.race_gain(gained, record, game), curve, game.guild)


# Builds the pet of selection.pet (DECISIONS PE6, PE12, PE21): a known, not wounded pet of the working copy, on the
# free cell nearest the hero after the members, last in the party. Never in a bout (PE11) or without pet rules; a pet
# that cannot come here is skipped with a warning (the payday already checked it).
func _build_pet() -> void:
	if selection == null or selection.pet.is_empty() or is_bout() or Taming.rules_of(self) == null \
			or profile == null:
		return
	var record := profile.pet(selection.pet)
	if record == null or record.is_wounded():
		push_warning("RunSession: the pet '%s' cannot come (unknown or wounded)" % selection.pet)
		return
	var cells := PartyPlacement.arrival_cells(current_floor, player.cell, 1)
	if cells.is_empty():
		push_warning("RunSession: no room for the pet '%s' next to the hero" % record.name)
		return
	var built := PetBuilder.build(self, record, cells[0])
	if built != null:
		party.add_pet(built, record)


# The run's meal line (DECISIONS PE8, UI_DESIGN 24.6): "Nibbles eats a Stale Bread." or "The kitchen feeds Nibbles.";
# "" without a pet that came.
func _meal_line() -> String:
	if party == null or party.pet == null or party.tamed or selection == null:
		return ""
	if selection.meal == PetOps.MEAL_KITCHEN:
		return "The kitchen feeds %s." % party.pet_name()
	if selection.meal == PetOps.MEAL_BAG:
		var rules := Taming.rules_of(self)
		return "%s eats a %s." % [party.pet_name(), rules.food_name() if rules != null else "meal"]
	return ""


# The pet's part of the leave commit (DECISIONS PE5, PE9): the living run's pet gains its share of the members' leave
# XP on [param candidate]'s record, as the live grant after the commit will (Party.grant_xp); a pet tamed in this run
# that did not die joins [param candidate]'s pets with its level, XP and kills.
func _commit_pet(candidate: PlayerProfile, leave_xp: int) -> void:
	if party == null or not party.has_pet() or party.pet_record == null or party.pet_died:
		return
	var rules := Taming.rules_of(self)
	if rules == null:
		return
	var record := party.pet_record.duplicate_deep() if party.tamed else candidate.pet(party.pet_record.uid)
	if record == null:
		return
	if party.pet.is_alive():
		var gained := PetProgress.gain_for(MemberProgress.gain_for(leave_xp,
				experience.multiplier if experience != null else 1.0), rules)
		var curve := game.progression.level_curve if game != null and game.progression != null else null
		# Milestone 22 step 6 (DECISIONS LV28): up to its owner's level under level rules.
		PetProgress.add_xp(record, gained, curve, rules, PetProgress.owner_cap(game, candidate.level))
	if party.tamed and PetOps.can_keep(candidate, rules):
		candidate.pets.append(record)


# DECISIONS EN8, EN19: each prisoner freed this run joins [param candidate]'s grateful applicants, at the hero's
# level as the commit writes it (after the leave XP), the longest-waiting pushed out past grateful_max. Returns the
# names pushed out. A failed commit keeps the working copy as it was, so a retry adds them to a fresh candidate again.
func _commit_grateful(candidate: PlayerProfile) -> PackedStringArray:
	var names := PackedStringArray()
	var rules := EncounterRoll.rules_of(self)
	if rules == null or freed.is_empty() or game.guild == null:
		return names
	var run_seed := selection.run_seed if selection != null else 0
	var date_text := selection.date_text if selection != null else ""
	for encounter: Encounter in freed:
		var where := EncounterRecords.where_text(self, encounter.floor_index)
		var record := EncounterRecords.grateful_record(candidate, encounter, rules, candidate.level, run_seed,
				date_text, where, game)
		for pushed: CompanionRecord in EncounterRecords.add_grateful(candidate, record, rules):
			names.append(pushed.name)
	return names


# The contracts of a first-visit leave of a daily (DECISIONS GU14): the day's board (ContractBoard, the run's daily seed)
# measured on the run as it ends, the met ones' gold into [param candidate]'s treasury and the date into its
# guild.contracts_paid, once per date per profile (an earlier leave of that date, online or offline, paid them). A
# failed commit keeps the working copy as it was, so a retry measures and pays the same again.
func _pay_contracts(candidate: PlayerProfile) -> void:
	_contracts.clear()
	_contract_gold = 0
	_contracts_paid_earlier = false
	if selection == null or selection.kind != Enums.DungeonKind.DAILY or game == null or game.guild == null \
			or not game.guild.has_phase(2):
		return
	var day_key := str(selection.run_seed)
	if str(candidate.guild.get("contracts_paid", "")) == day_key:
		_contracts_paid_earlier = true
		return
	var lines := ContractBoard.payout(game.guild, selection.run_seed, _make_result(Enums.RunEnd.LEFT_SAVED, "", false),
			weekend, contract_factor())
	if lines.is_empty():
		return
	_contracts = lines
	_contract_gold = ContractBoard.gold_of(lines)
	candidate.gold += _contract_gold
	var day := candidate.guild.duplicate(true)
	day["contracts_paid"] = day_key
	candidate.guild = PlayerProfile.normalized_guild(day)


# Reports the run's party to the save (DECISIONS GU28) at any end but a deleted ironman profile: every member that
# came counts the run, the fallen are wounded, the dead leave the roster; and, for a run of a profile with a roster (it
# had a payroll), the ledger entry of [param summary] (GU18: Ledger.entry; the save adds the fees and keeps the last
# GuildConfig.ledger_keep). A failed write is a warning: the run is over.
func _record_party(summary: RunResult) -> void:
	if save_sink == null:
		return
	if is_bout():
		_record_bout_loss(summary)
		return
	var ledger := selection != null and not selection.payroll.is_empty() and game != null and game.guild != null \
			and game.guild.has_phase(2)
	# DECISIONS AB8, AB21: every descent writes its record and settles its paydays, with or without a party.
	var descent := _abyss_outcome()
	if (party == null or party.is_empty()) and not ledger and descent.is_empty():
		return
	var outcome := {"party": party.uids(), "fallen": party.fallen.duplicate(), "dead": party.dead.duplicate()}
	# DECISIONS PE10, PE23: the pet that came (or was tamed and committed) counts the run, its fall or its death.
	if party.has_pet() and party.pet_record != null:
		outcome["pet"] = {"uid": party.pet_record.uid, "fell": party.pet_fell, "died": party.pet_died}
	if not descent.is_empty():
		outcome["abyss"] = descent
	if ledger:
		outcome["ledger"] = Ledger.entry(summary, _roster_size, int(profile.record.get("runs", 0)) + 1,
				selection.date_text)
		outcome["keep"] = game.guild.ledger_keep
	var error := save_sink.record_party(stored_profile_name, outcome)
	if not error.is_empty():
		push_warning("RunSession: the party of '%s' could not be recorded: %s" % [stored_profile_name, error])


# A lost or yielded bout (DECISIONS CO9, CO18): the falls, the ironman deaths and the loss count through
# save_sink.record_bout; no run counted, no ledger entry. A won bout's commit already carried its falls. A failed
# write is a warning: the bout is over.
func _record_bout_loss(summary: RunResult) -> void:
	if summary.end == Enums.RunEnd.WON:
		return
	var outcome := {"tier": selection.bout.tier, "date": selection.bout.date_key,
		"fallen": party.fallen.duplicate() if party != null else PackedStringArray(),
		"dead": party.dead.duplicate() if party != null else PackedStringArray()}
	var error := save_sink.record_bout(stored_profile_name, outcome)
	if not error.is_empty():
		push_warning("RunSession: the bout of '%s' could not be recorded: %s" % [stored_profile_name, error])


# The members' part of a bout's win commit (DECISIONS CO8, GU28): the fallen are wounded and counted, the ironman dead
# leave [param candidate]'s roster and last party.
func _commit_bout_party(candidate: PlayerProfile) -> void:
	if party == null:
		return
	for uid: String in party.fallen:
		var member := candidate.companion(uid)
		if member != null:
			member.state = CompanionRecord.STATE_WOUNDED
			member.record["falls"] = int(member.record.get("falls", 0)) + 1
	for uid: String in party.dead:
		var record := candidate.companion(uid)
		if record != null:
			candidate.companions.erase(record)
		candidate.party_last.erase(uid)


# DECISIONS CO19: every pile left on the sand goes into the hero's bag, then the shared stash; the rest is lost (its
# names kept for the summary). The piles leave the floor silently: the bout is over.
func _gather_sand() -> void:
	_sand_lost.clear()
	if registry == null or player == null or factory == null:
		return
	for e: Entity in registry.live():
		if not e.is_pile():
			continue
		for stack: ItemStack in e.pile:
			if stack == null or stack.def == null or stack.def.is_currency:
				continue
			var left := player.inventory.add(stack.def, stack.count) if player.inventory != null else stack.count
			if left > 0 and stash != null:
				left = stash.add(stack.def, left)
			if left > 0:
				_sand_lost.append(ItemPiles.entry_text(stack.def, left))
		e.pile.clear()
		factory.despawn(e, true)


# The past-tense verb of a used-up item's line: drank, ate, read, else used.
static func _used_verb(def: ItemDef) -> String:
	match ItemUse.verb(def):
		"Drink":
			return "drank"
		"Eat":
			return "ate"
		"Read":
			return "read"
	return "used"


# DECISIONS S5, GY5: deletes the ironman profile and keeps its stone, made from [param summary] and the working
# profile (Graveyard.stone_of_result), in one write through the save sink; true when it was done.
func _bury_ironman_profile(summary: RunResult) -> bool:
	if save_sink == null:
		push_warning("RunSession: no save sink; the ironman profile '%s' was not deleted" % stored_profile_name)
		return false
	var error := save_sink.bury_profile(stored_profile_name, Graveyard.stone_of_result(summary, profile))
	if not error.is_empty():
		push_warning("RunSession: the ironman profile '%s' could not be deleted: %s" % [stored_profile_name, error])
		return false
	return true


func _make_result(kind: Enums.RunEnd, cause_of_death: String, deleted: bool) -> RunResult:
	var summary := RunResult.new()
	summary.end = kind
	summary.saved = kind == Enums.RunEnd.LEFT_SAVED
	summary.profile_name = stored_profile_name
	summary.dungeon_name = _dungeon_name()
	if selection != null:
		summary.kind = selection.kind
		summary.run_seed = selection.run_seed
		summary.date_text = selection.date_text
		summary.from_network = selection.from_network
	if tracker != null:
		tracker.fill_result(summary)
	if turns != null:
		summary.rounds = maxi(summary.rounds, turns.round_index)
	if kind != Enums.RunEnd.DIED:
		summary.cause_of_death = ""
	elif not cause_of_death.is_empty():
		summary.cause_of_death = cause_of_death
	summary.profile_deleted = deleted
	if codex != null:
		summary.codex = codex.record()
		summary.codex_news = codex.news()
	summary.floor_count = floor_count()
	summary.weekend = weekend != null
	summary.xp_multiplier = experience.multiplier if experience != null else 1.0
	summary.start_level = _start_level
	summary.end_level = profile.level if profile != null else _start_level
	summary.leave_xp = _leave_xp_granted
	summary.purse = purse()
	summary.treasury_before = _treasury_before
	summary.treasury_after = profile.gold if profile != null else _treasury_before
	if party != null:
		summary.members = party.summary()
		summary.pet = party.pet_summary(kind == Enums.RunEnd.LEFT_SAVED)
	if selection != null:
		summary.payroll = selection.payroll.duplicate()
	summary.health_fraction = CompanionBrain.fraction_of(player) if player != null and player.is_alive() else 0.0
	if kind == Enums.RunEnd.LEFT_SAVED:
		summary.contracts = _contracts.duplicate(true)
		summary.contract_gold = _contract_gold
		summary.contracts_paid_earlier = _contracts_paid_earlier
	summary.encounters = Encounters.result_lines(encounter_log, kind == Enums.RunEnd.LEFT_SAVED, _grateful_pushed)
	summary.champions = Champions.result_lines(champion_log)
	if is_bout():
		_fill_bout_result(summary, kind)
	if is_abyss():
		_fill_abyss_result(summary, deleted)
	return summary


# The descent's part of the summary (DECISIONS AB6-AB9, AB21; ARCHITECTURE §24.4): the floor reached against the
# record, the landings, the bounties a saved leave paid, the paydays owed and what the treasury will pay of them (the
# settlement previewed on a copy of the working profile, as the run-end write settles it on the stored one).
func _fill_abyss_result(summary: RunResult, deleted: bool) -> void:
	summary.floor_count = deepest()
	summary.abyss_deepest = deepest()
	summary.abyss_record_before = record_before
	summary.abyss_new_record = deepest() > record_before
	summary.abyss_landings.assign(_landings)
	summary.landing_gold = _landing_gold
	summary.bounty_floors.assign(_bounty_floors)
	summary.bounty_gold = _bounty_gold
	summary.paydays.assign(paydays.duplicate(true))
	summary.paydays_owed = owed_total()
	if deleted or profile == null or paydays.is_empty():
		return
	var settled := AbyssOps.settle(profile.duplicate_deep(), paydays)
	summary.paydays_paid = int(settled["paid"])
	summary.paydays_short = settled["short"]
	summary.treasury_after -= summary.paydays_paid


# The bout's part of the summary (ARCHITECTURE §22.4): tier, arena, date, roster, the clean check, the prize of a win,
# what entering paid and what the sand lost.
func _fill_bout_result(summary: RunResult, kind: Enums.RunEnd) -> void:
	var card := selection.bout
	var rules := game.colosseum if game != null else null
	summary.bout_tier = card.tier
	summary.bout_arena = card.arena.display_name if card.arena != null else ""
	summary.bout_date = card.date_key
	summary.bout_enemies = card.enemy_names()
	summary.clean = tracker.is_clean(party) if tracker != null else true
	summary.clean_note = tracker.clean_note(party) if tracker != null else ""
	if kind == Enums.RunEnd.WON and rules != null:
		summary.prize = rules.prize_for(card, summary.clean)
		summary.clean_bonus = rules.clean_bonus_for(card) if summary.clean else 0
	summary.bout_fee = int(selection.bout_paid.get("fee", 0))
	summary.bout_pay = int(selection.bout_paid.get("pay", 0))
	summary.sand_lost.assign(_sand_lost)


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


func _stash_reason() -> String:
	var reason := _bag_reason()
	if not reason.is_empty():
		return reason
	if not stash_open or stash == null:
		return STASH_CLOSED_REASON
	return ""


static func _has_slot(inventory: Inventory, slot: int) -> bool:
	return inventory != null and slot >= 0 and slot < inventory.slots.size()


# Moves [param count] items of [param source]'s [param from_slot] into [param target] ([param to_slot] -1 =
# anywhere) and appends what moved to [param moved] ({"def", "count"} entries) and, when only part of the request
# fit, what stayed in the source slot to [param left]; "" or the refusal.
func _transfer(source: Inventory, from_slot: int, count: int, target: Inventory, to_slot: int,
		moved: Array[Dictionary], left: Array[Dictionary] = []) -> String:
	if not _has_slot(source, from_slot) or (to_slot != -1 and not _has_slot(target, to_slot)):
		return NO_SLOT_REASON
	var stack := source.stack_at(from_slot)
	if stack == null:
		return EMPTY_SLOT_REASON
	if count < 1:
		return COUNT_REASON
	var def := stack.def
	var whole := count >= stack.count
	var wanted := mini(count, stack.count)
	var amount := source.transfer(from_slot, count, target, to_slot)
	if amount <= 0:
		if to_slot != -1:
			var dest := target.stack_at(to_slot)
			if dest != null and not Inventory.same_item(dest.def, def):
				return SWAP_REASON if not whole else _full_reason(target)
			if dest != null:
				return STACK_FULL_REASON
		return _full_reason(target)
	moved.append({ItemPiles.KEY_DEF: def, ItemPiles.KEY_COUNT: amount})
	if amount < wanted:
		left.append({ItemPiles.KEY_DEF: def, ItemPiles.KEY_COUNT: wanted - amount})
	return ""


# Logs (tone info) and keeps in last_transfer_note what a partial transfer left [param where] ("in your bag", "in the
# stash"): a drop on a [param to_slot] stack that filled up, else [param target] is full (stash_deposit_all's
# wording). Nothing when [param left] is empty.
func _note_left(left: Array[Dictionary], target: Inventory, to_slot: int, where: String) -> void:
	if left.is_empty():
		return
	var why := STACK_FULL_REASON.trim_suffix(".")
	if to_slot == -1:
		why = _full_reason(target).trim_suffix(".")
	var verb := "stays" if left.size() == 1 else "stay"
	last_transfer_note = "%s: %s %s %s." % [why, ItemPiles.list_text(left), verb, where]
	_log_free(last_transfer_note, VisualEvent.TONE_INFO)


# A withdrawal of a currency stack (DECISIONS GU2): [param count] coins (at most the stack) leave the stash for the
# purse, never the bag, so it always fits; logged as a withdrawal.
func _withdraw_gold(stash_slot: int, count: int) -> String:
	var stack := stash.stack_at(stash_slot)
	var def := stack.def
	var amount := mini(count, stack.count)
	var taken := stash.remove_from(stash_slot, amount)
	if taken == null:
		return EMPTY_SLOT_REASON
	add_gold(taken.count)
	var moved: Array[Dictionary] = [{ItemPiles.KEY_DEF: def, ItemPiles.KEY_COUNT: taken.count}]
	_log_free("You take from the stash: %s." % ItemPiles.list_text(moved), VisualEvent.TONE_LOOT)
	return ""


# "The stash is full (50/50)." for the stash, "Your bag is full." for the bag (UI_DESIGN 6.12).
func _full_reason(target: Inventory) -> String:
	if target == stash:
		return "The stash is full (%d/%d)." % [stash.used_slots(), stash.capacity]
	return BAG_FULL_REASON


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
