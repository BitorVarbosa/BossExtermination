class_name WorldSession
extends RunSession
## BE phase B7a (GDD §18.3 "WorldSession: the run's composition root"): one hunt, from the build to its single ending,
## and the presentation's only door into it. It builds the island (WorldBuilder), adopts it, builds the hero, wires
## every module's hooks and per-round calls (CONTRACTS.md §13.4), runs the hunt's round with TurnSystem (GDD §4.1:
## the bubble, the world phase, the close with the corruption clock and the end checks) and fills the Run Summary.
##
## It extends RunSession, the base every run shares (the services, the bag and point commands, the central feedback,
## the ending), so the services and the modules typed against the run (DamageService, DeathService, EntityFactory,
## TurnSystem, EnemyBrain, Dispositions, BossSpawn, PoiWorld...) take it as they are. BE phase B7b retired DD's dungeon
## run (its floors, descend, leave and encounters); the world scene runs this class, the game's only run. The base's
## members a hunt never uses (DD's profile and dungeon type) stay empty.
##
## Lifecycle: [method create] (the selection, the content resolver and the game root) builds the services;
## [method start] builds and adopts the island and returns the opening batch; every accepted [method submit] resolves
## a round and emits round_resolved; the hunt ends exactly once ([method end_run]: BOSS_SLAIN, DIED, CORRUPTED from the
## round's end checks, ABANDONED from [method abandon]) and emits run_ended with the RunResult; [method dispose] breaks
## the object graph. Free commands (no round): the bag (inherited), the hotbar, the attribute points and Auto-assign,
## and the trades of an open trade session; each returns "" or the refusal, and the lines a command records reach the
## log through message_logged (an ANNOUNCE through [signal announced]).
##
## What it owns (GDD §18.3): the WorldMap ([member current_floor]) and the EntityRegistry from the WorldBuilder
## ([member world]), the EntityFactory, the TurnSystem with its Scheduler and the [member bubble], the run's hooks,
## DamageService, DeathService, Hazards (static, on the map's hazard entities), [member hero_state], [member clock],
## [member director], [member boss_spawn], [member structures] and [member gate], the POIs module [member hunt]
## (Pois, QuestBook, LairIntel, MapMarkers, the trade session), the RunTracker, the VisualRecorder and the seed
## streams. Run state, never saved.

## Emitted when a free command (between rounds) recorded a world announcement (a rumor's Lair Intel toast): the HUD
## plays it at once. Notify-only.
signal announced(event: VisualEvent)

## The refusal of a free command before the hunt started.
const NOT_STARTED_REASON := "The hunt has not started."
## The refusal of a hotbar edit on a slot that does not exist or a bad binding.
const HOTBAR_REASON := "That can't go on the hotbar."
## The refusal of a trade command without a trade session.
const NO_TRADE_REASON := "Open a trader's stall first."
## GDD §9.9: the Scroll of Recall's refusal while a creature hunting the hero is in view (RecallEffect asks).
const RECALL_WATCHED_REASON := "You can't focus with enemies watching."
## The ANNOUNCE id of a region discovered (GDD §10.2 "Discovery"): text "Discovered: {name}\n{biome} · Ring {r} ·
## Levels {a}-{b}"; for the exclusive region "{name} — {boss}'s domain" with int_value 1 (the boss-coloured banner).
const REGION_ID := &"region_discovered"
## The headline of a death (GDD §3 "End sequences").
const DIED_TITLE := "YOU DIED"
## BE phase E2 (GDD §2 S11a, §3 "Run Summary"): a hunt's cause line, "Slain by {CombatText.cause_of_death} on turn
## {n}." ("Slain by the Rat King's Venom Bite on turn 50."): the death screen, the summary's subline and its recap
## show it as a sentence (it read "poison from the Rat King." before).
const SLAIN_LINE := "Slain by %s on turn %s."
## The headline of an abandon.
const ABANDONED_TITLE := "HUNT ABANDONED"
## The Run Summary's boss line when the lair was never found.
const LAIR_NEVER_FOUND := "Lair never found"
## The Run Summary's boss line when the boss was never met.
const NEVER_MET := "Never met"
## The id of the BE pile template (B4's loot pile).
const PILE_ID := &"pile.loot"
## The id of the chests' supply pool (GDD §9.12).
const SUPPLIES_ID := &"pool.supplies"
## GDD §3 "Hunter's Gamble": ×1.10 on found gold (chests; kills and Coin Sacks through B2's drops; quests).
const GAMBLE_FACTOR := 1.1

## The hunt's character.
var character: CharacterDef
## The hunt's boss (after [method start]: the drawn one of a Random hunt).
var boss_def: BossDef
## The mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The island's numbers (WorldConfig of the mode).
var world_config: WorldConfig
## The WorldBuilder's output (null before [method start]).
var world: BuiltWorld
## The hero's progression (level, XP, points, hotbar).
var hero_state: HeroState
## The corruption timer.
var clock: CorruptionClock
## The activity bubble (GDD §4.10).
var bubble: ActivityBubble
## The boss at run time.
var boss_spawn: BossSpawn
## The boss's structures.
var structures: Structures
## The boss's gate (open for Morvath).
var gate: BossGate
## The boss's escalation (Undead Rising).
var director: WorldDirector
## The POIs module: POIs, quests, Lair Intel, map markers, the trade session.
var hunt: PoiWorld
## The affix rules (B2's rolls and drops).
var affix_rules: AffixRules
## The seed the island was built from (the requested one, or the one that passed after a re-seed, GDD §10.12).
var run_seed: int = 0

var _pile: EntityTemplate
var _supplies: LootPool
var _start_gold: int = 0
var _last_intel: int = 0
var _last_level: int = 1
var _ward_spent: int = 0
var _risen: Dictionary[int, bool] = {}


## A hunt of [param run_selection] (boss or Random, character, mode, seed, Auto-assign, Hunter's Gamble) over the
## content [param resolver] resolves (DB.get_def) and the game root [param game_config] (DB.config): its services
## only; [method start] builds the island. The hunt plays a run-local copy of the root whose level rules are BE's
## ([code]levels.rules_be[/code]; the engine's bare arena runs keep the shared root's DD rules). Null without a
## selection or a root (push_error).
static func create(run_selection: RunSelection, resolver: Callable, game_config: GameConfig = null) -> WorldSession:
	if run_selection == null or game_config == null:
		push_error("WorldSession.create: a RunSelection and a GameConfig are required")
		return null
	var session := WorldSession.new()
	session.selection = run_selection
	session.def_resolver = resolver
	session.game = hunt_game(game_config, resolver)
	session.mode = run_selection.mode
	session.character = session.resolve_def(run_selection.character_id) as CharacterDef
	if session.character == null and not game_config.characters.is_empty():
		session.character = game_config.characters[0]
	if not run_selection.is_random_boss():
		session.boss_def = session.resolve_def(run_selection.boss_id) as BossDef
	session.affix_rules = session.resolve_def(AffixRules.ID) as AffixRules
	session._pile = session.resolve_def(PILE_ID) as EntityTemplate
	session._supplies = session.resolve_def(SUPPLIES_ID) as LootPool
	session.run_seed = run_selection.seed_u32()
	session._make_services()
	return session


## A run-local copy of [param base] (never the shared root, CLAUDE.md rule 4) with BE's level rules when
## [param resolver] knows them.
static func hunt_game(base: GameConfig, resolver: Callable) -> GameConfig:
	var copy := base.duplicate() as GameConfig
	if resolver.is_valid():
		var rules: Variant = resolver.call(LevelRules.ID_BE)
		if rules is LevelRules:
			copy.levels = rules
	return copy


## Builds the island (WorldBuilder: the boss drawn first on a Random hunt, the chests rolled by B2's rules), adopts
## it, builds the hero and the modules (CONTRACTS.md §13.4) and returns the opening batch: the hero's SPAWN, the
## opening banner ([constant CorruptionClock.HUNT_BEGINS_ID]) and its log line, the first field of view. Called once.
func start() -> VisualBatch:
	if _started:
		push_error("WorldSession.start: the hunt has already started")
		return VisualBatch.new()
	_started = true
	if character == null:
		push_error("WorldSession.start: no character")
		return VisualBatch.new()
	recorder.begin_round()
	var request := WorldBuildRequest.standard(def_resolver, game, boss_def, mode, run_seed, self)
	request.boss_pool.clear()
	for pool_boss: BossDef in game.hunt_bosses:
		if pool_boss != null and pool_boss.selectable:
			request.boss_pool.append(pool_boss)
	request.loot_roller = roll_chest
	if game.champions != null:
		request.champion_maker = ChampionMaker.new(game.champions).make
	var built := WorldBuilder.build(request)
	if built == null:
		push_error("WorldSession.start: the island could not be built")
		return recorder.take_batch()
	return adopt(built)


## Adopts [param built] (the WorldBuilder's output; tests may hand a world built for them) and builds the hunt on it:
## the seed streams of its seed, the map and the registry with their turn takers scheduled, the hero, the creatures'
## rules, the boss, its structures and director, the POIs, the clock and the tracker; then the opening batch. Called
## once, by [method start] (or a test instead of it).
func adopt(built: BuiltWorld) -> VisualBatch:
	_started = true
	world = built
	boss_def = built.boss
	world_config = built.config
	run_seed = built.run_seed & 0xFFFFFFFF
	seeds = SeedService.new(run_seed)
	combat_rng = seeds.stream(SeedService.COMBAT)
	dodge_rng = seeds.stream(SeedService.DODGE)
	box_rng = seeds.stream(SeedService.BOX)
	# 2. Adopt: the map and the registry; every turn taker scheduled in registry order; the feedback followed.
	current_floor = built.map
	registry = built.registry
	for e: Entity in registry.live():
		if e.brain != null:
			turns.scheduler.add(e)
		_watch(e)
	# 3. The hero (B2).
	# The set-up's pool and condition changes (the hero's build, the boss's and the structures' take-over) record
	# nothing: the view builds every entity from its state at the opening.
	_feedback_muted += 1
	var cap := world_config.hero_level_cap if world_config != null else HeroState.DEFAULT_LEVEL_CAP
	hero_state = HeroState.create(character, game, cap)
	hero_state.auto_allocate = selection.auto_assign
	player = HeroBuilder.build(hero_state, factory, built.hero_start)
	_start_gold = player.purse if player != null else 0
	_last_level = hero_state.level
	experience = Experience.for_hero(hero_state, Experience.hunt_multiplier(world_config, selection.gamble), recorder)
	experience.tracker = tracker
	points = SkillPoints.for_hero(hero_state)
	HuntRewards.install(hooks)
	CreatureDrops.install(hooks, affix_rules, game.gold_item)
	# 4. The creatures (B3).
	Dispositions.install(self)
	bubble = ActivityBubble.new(world_config.bubble_radius if world_config != null else ActivityBubble.RADIUS)
	# 5. The boss (B6): it looks its entities up in the adopted registry and schedules the boss and the structures.
	boss_spawn = BossSpawn.from_world(self, built)
	structures = Structures.from_world(self, built)
	gate = BossGate.make(boss_def, structures, built.boss_id)
	structures.gate = gate
	gate.apply(self)
	director = WorldDirector.create(self, built, boss_spawn, structures)
	boss_spawn.install()
	structures.install()
	director.install()
	# 6. The POIs (B5), once the hero exists.
	var setup := PoiSetup.from_game(game, character)
	setup.gear_roller = roll_ware
	setup.hotbar_key_of = hotbar_key_of
	setup.gold_multiplier = GAMBLE_FACTOR if selection.gamble else 1.0
	hunt = PoiWorld.build(built, setup)
	hunt.install(self)
	# The session's own wiring: the clock, the tracker, a structure's Lair Intel, the markers of what despawns.
	clock = CorruptionClock.for_hunt(boss_def, mode, world_config)
	tracker.install(self)
	if boss_spawn.boss() != null:
		tracker.watch_boss(boss_spawn.boss())
	hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_entity_died, self)
	factory.entity_despawned.connect(_on_despawned_for_markers)
	_last_intel = hunt.intel.level if hunt != null and hunt.intel != null else 0
	_feedback_muted -= 1
	# The opening batch (GDD §3 "Opening moment").
	recorder.begin_round()
	var banner := VisualEvent.announce(CorruptionClock.HUNT_BEGINS_ID, clock.opening_banner())
	banner.int_value = (CorruptionClock.FLAG_EXPERT if mode == Enums.Mode.EXPERT else 0) \
			| (CorruptionClock.FLAG_GAMBLE if selection.gamble else 0)
	recorder.emit(banner)
	recorder.emit(VisualEvent.log_line(clock.opening_log(), VisualEvent.TONE_INFO))
	var view := SeenStamp.capture(current_floor, registry, player)
	close_view()
	recorder.stamp_seen(view)
	var batch := recorder.take_batch()
	batch.round_index = turns.round_index
	return batch


## True: TurnSystem resolves the hunt's round (GDD §4.1).
func is_hunt() -> bool:
	return true


## Submits a turn action (TurnSystem.submit_player_action). Counts an accepted fountain drink for the Run Summary.
func submit(action: Action) -> SubmitResult:
	var answer := super.submit(action)
	if answer.accepted and action is PoiAction and (action as PoiAction).act == PoiAction.Act.DRINK:
		tracker.record_fountain()
	return answer


## Adds gold to the purse (the one way in, RunSession.add_gold) and counts it as earned for the Run Summary.
func add_gold(amount: int) -> int:
	var added := super.add_gold(amount)
	if added > 0 and tracker != null:
		tracker.gold_earned += added
	return added


## BE's loot pile (B4's [code]pile.loot[/code]).
func pile_template() -> EntityTemplate:
	return _pile


# --- the round (TurnSystem's hunt steps) ---------------------------------------------------------------------------


## Step 3 (GDD §4.10): the round's actors, the activity bubble's members around the hero in Scheduler order
## (ActivityBubble.snapshot, which settles the engaged creatures that left); the director learns the bubble's center.
func round_order(scheduler: Scheduler) -> Array[Entity]:
	var hero_cell := player.cell if player != null else Vector2i.ZERO
	if director != null:
		director.set_bubble(hero_cell, bubble.radius if bubble != null else -1)
	if bubble == null:
		return scheduler.ordered()
	return bubble.snapshot(current_floor, scheduler, hero_cell)


## Step 6 (GDD §12.5): the world phase, the director's rules on its stream (waves, re-picks, the far movers outside
## the bubble).
func world_phase(round_index: int) -> void:
	if director != null:
		director.step(round_index)


## Step 7 (GDD §4.6, §13.9): the Health Regen (per 10 turns) a resting [param action] adds to the hero's tick: 2 % of
## Max HP a round within the campfire's rest radius (Pois.rest_heal_fraction), × 10; 0 otherwise.
func rest_heal_rate(action: Action) -> float:
	var wait := action as WaitAction
	if wait == null or not wait.resting or hunt == null or player == null or player.stats == null:
		return 0.0
	var share := hunt.pois.rest_heal_fraction(player.cell)
	return share * player.stats.hp.maximum() * 10.0 if share > 0.0 else 0.0


## Step 8's view (GDD §4.9, §18.3): the hero's field of view in its box (WorldMap.update_view), the boss's first sight
## (BossSpawn.note_view), the region the hero stands in discovered (GDD §10.2: banner, log line, 1 kill's XP), the
## POIs module's close (map markers, discovery lines, Lair Intel, SCOUT quests, the trade session's end when the hero
## left its trader, the fountains), and the Run Summary's per-round notes. Also the opening's view.
func close_view() -> void:
	if current_floor == null or player == null:
		return
	var spent := turns.round_index + 1
	var first_seen := _view(spent)
	_discover_region()
	if hunt != null:
		hunt.close_round(self, first_seen)
	_note_round(spent)


## Step 8's end checks (GDD §3 "Order within one round") after the count reached [param spent]: a the boss slain →
## BOSS_SLAIN; b the hero dead → DIED; c-e the clock (CORRUPTED; the stage change, which sets the director's stage and
## restocks the traders; the warnings). Returns the ending (Enums.RunEnd) or NONE; the turn system ends the run after
## the round's batch.
func end_checks(spent: int) -> int:
	if deaths != null and deaths.requested_end() == Enums.RunEnd.BOSS_SLAIN:
		return Enums.RunEnd.BOSS_SLAIN
	if player == null or not player.is_alive():
		return Enums.RunEnd.DIED
	var tick := clock.close_round(spent, recorder)
	if bool(tick["corrupted"]):
		return Enums.RunEnd.CORRUPTED
	var new_stage: int = tick["stage"]
	if new_stage > 0:
		if director != null:
			director.set_stage(new_stage)
		if hunt != null:
			hunt.on_stage_changed(self, new_stage)
	return Enums.RunEnd.NONE


## Recomputes the field of view and notes the boss's first sight (DD's entry point, used by tests that move the hero
## between rounds; the hunt's round calls [method close_view]). The map markers learn the first sightings at the next
## round's close (the entities stay marked seen).
func update_fov() -> void:
	if current_floor != null and player != null:
		_view(turns.round_index + 1)


# The field of view from the hero's cell (WorldMap.update_view) and the boss's first sight (BossSpawn.note_view: its
# banner, it wakes; the Run Summary's marker at [param spent] turns). Returns the entities seen for the first time.
func _view(spent: int) -> Array[Entity]:
	var first_seen := current_floor.update_view(player.cell, WorldMap.VIEW_RADIUS, REVEAL_WALLS)
	if boss_spawn != null and boss_spawn.note_view(first_seen):
		tracker.boss_seen_round = spent
		tracker.mark(spent, &"boss_seen", "%s seen" % (boss_def.display_name if boss_def != null else "Boss"))
	return first_seen


# --- free commands (no round) --------------------------------------------------------------------------------------


## Free (GDD §6.8): turns Auto-assign on or off (SkillPoints.set_auto: turning it on spends the unspent points by the
## focus build). "" or a reason.
func set_auto_assign(on: bool) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if points == null or hero_state == null:
		return NOT_STARTED_REASON
	points.set_auto(on)
	return ""


## Free (GDD §8.8): binds [param id] of [param kind] (HeroState.KIND_SKILL or KIND_ITEM) to hotbar slot
## [param slot] (0-8; a binding elsewhere swaps). "" or a reason.
func hotbar_bind(slot: int, kind: StringName, id: StringName) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if hero_state == null:
		return NOT_STARTED_REASON
	return "" if hero_state.bind(slot, kind, id) else HOTBAR_REASON


## Free: empties hotbar slot [param slot] ("" also when it was empty).
func hotbar_unbind(slot: int) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if hero_state == null:
		return NOT_STARTED_REASON
	if slot < 0 or slot >= HeroState.HOTBAR_SLOTS:
		return HOTBAR_REASON
	hero_state.unbind(slot)
	return ""


## What a bump, [E] or a click on the POI prop [param prop_id] does (PoiWorld.interact): [code]{window, free, action,
## reason, kind}[/code]; empty for anything that is no POI. Pure.
func poi_interaction(prop_id: int) -> Dictionary:
	if hunt == null or registry == null:
		return {}
	var prop := registry.get_entity(prop_id)
	return hunt.interact(self, prop) if prop != null else {}


## Free (GDD §4.2, §13.6): buys the trader's ware in slot [param slot]. "" or the refusal.
func trade_buy_ware(slot: int) -> String:
	return _trade(func() -> String: return hunt.trade.buy_ware(self, slot))


## Free: buys one of supply row [param row].
func trade_buy_supply(row: int) -> String:
	return _trade(func() -> String: return hunt.trade.buy_supply(self, row))


## Free: sells [param count] of bag slot [param bag_slot] (0: the whole stack).
func trade_sell(bag_slot: int, count: int = 1) -> String:
	return _trade(func() -> String: return hunt.trade.sell(self, bag_slot, count))


## Free: buys back the sale [param index] of this visit.
func trade_buy_back(index: int) -> String:
	return _trade(func() -> String: return hunt.trade.buy_back(self, index))


## Free: buys the trader's rumor (Lair Intel; its toast reaches [signal announced]).
func trade_buy_rumor() -> String:
	return _trade(func() -> String: return hunt.trade.buy_rumor(self))


## Free (GDD §4.2): reopens the trade window while the session lasts and the hero stands beside the trader.
func trade_reopen() -> String:
	return _trade(func() -> String: return hunt.trade.reopen(self))


## Free: Esc closes the trade window, not the session.
func trade_close_window() -> void:
	if hunt != null:
		hunt.trade.close_window()


# --- recall (B2's RecallEffect reads these by duck typing) ---------------------------------------------------------


## The Scroll of Recall's destinations (GDD §9.9): the Hunter's Camp and every discovered fountain that is not
## scorched (Pois.recall_destinations).
func recall_destinations() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if hunt == null:
		return out
	for entry: Dictionary in hunt.pois.recall_destinations(turns.round_index if turns != null else 0):
		var cell: Vector2i = entry["cell"]
		out.append(cell)
	return out


## The Scroll of Recall's refusal: [constant RECALL_WATCHED_REASON] while a creature hunting the hero stands in view
## (Dispositions.is_threat on a visible cell), else "".
func recall_refusal() -> String:
	if current_floor == null or player == null or registry == null:
		return ""
	for e: Entity in registry.live():
		if e == player or e.brain == null or not e.is_alive() or e.lurking:
			continue
		if current_floor.is_visible(e.cell) and Dispositions.is_threat(e):
			return RECALL_WATCHED_REASON
	return ""


# --- the injected rolls (CONTRACTS.md §13.5) -----------------------------------------------------------------------


## WorldBuildRequest.loot_roller (GDD §9.12): a chest's contents at [param item_level]: its gear (CHEST 1 on the
## CHEST weights, BIG_CHEST 2 on BIG, SHRINE 1 on GUARDED; rarity and base on [param loot_rng], affixes on
## [param props_rng]), its supply roll (35 %, always, 50 %: [code]pool.supplies[/code] on [param loot_rng]) and its gold
## (1, 3, 2 × a Standard kill's gold at its item level; × 1.1 with the Hunter's Gamble).
func roll_chest(_template: EntityTemplate, site_kind: int, item_level: int, loot_rng: SeededRng,
		props_rng: SeededRng) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var set_name := &"chest"
	var gear := 1
	var supply_chance := 0.35
	var gold_factor := 1.0
	match site_kind:
		Enums.SiteKind.BIG_CHEST:
			set_name = &"big"
			gear = 2
			supply_chance = 1.0
			gold_factor = 3.0
		Enums.SiteKind.SHRINE:
			set_name = &"guarded"
			supply_chance = 0.5
			gold_factor = 2.0
	for _i: int in gear:
		var def := ItemRolls.roll_gear(loot_rng, affix_rules, set_name, item_level, props_rng)
		if def != null:
			out.append(ItemStack.new(def, 1))
	if _supplies != null and (supply_chance >= 1.0 or loot_rng.chance(supply_chance)):
		var supply := ItemRolls.roll_pool(loot_rng, _supplies)
		if supply != null:
			out.append(supply)
	if selection != null and selection.gamble:
		gold_factor *= GAMBLE_FACTOR
	var gold := CreatureDrops.gold_for(item_level, gold_factor)
	if gold > 0 and game.gold_item != null:
		out.append(ItemStack.new(game.gold_item, gold))
	return out


## PoiSetup.gear_roller (CONTRACTS.md §13.5): the Common [param base] at [param rarity] (its rarity base,
## [code]gear.<type>_uncommon[/code], [code]_rare[/code], [code]_epic[/code]; a Legendary falls back to Epic in M3a) at
## [param item_level], its affixes rolled on [param rng].
func roll_ware(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef:
	if base == null:
		return null
	return ItemRolls.at_level(rarity_base(base, rarity), item_level, rng, affix_rules)


## The rarity base of Common [param base] at [param rarity] among AffixRules.gear_bases ([param base] itself for Common
## or when none matches).
func rarity_base(base: ItemDef, rarity: int) -> ItemDef:
	var suffixes: Array[String] = ["", "_uncommon", "_rare", "_epic"]
	var r := clampi(rarity, Enums.Rarity.COMMON, Enums.Rarity.EPIC)
	if r == Enums.Rarity.COMMON or affix_rules == null:
		return base
	var wanted := StringName(String(base.id) + suffixes[r])
	for def: ItemDef in affix_rules.gear_bases:
		if def != null and def.id == wanted:
			return def
	return base


## PoiSetup.hotbar_key_of: the hotbar key (1-9) [param def] is bound to, -1 for none.
func hotbar_key_of(def: ItemDef) -> int:
	if def == null or hero_state == null:
		return -1
	var slot := hero_state.slot_of(HeroState.KIND_ITEM, def.id)
	return slot + 1 if slot >= 0 else -1


# --- queries -------------------------------------------------------------------------------------------------------


## The corruption stage (1-6).
func stage() -> int:
	return clock.stage if clock != null else 1


## The turns spent (TurnSystem.round_index).
func turns_spent() -> int:
	return turns.round_index if turns != null else 0


## The turns left on the clock.
func turns_left() -> int:
	return clock.turns_left(turns_spent()) if clock != null else 0


# --- the ending ----------------------------------------------------------------------------------------------------


## Ends the hunt as [param kind] (with [param cause_of_death] for DIED) exactly once: sets [member ended] and
## [member end_kind], ends the turn system, fills the RunResult and emits run_ended. Idempotent.
func end_run(kind: Enums.RunEnd, cause_of_death: String = "") -> RunResult:
	if ended:
		return _result
	ended = true
	end_kind = kind
	if turns != null:
		turns.phase = Enums.TurnPhase.ENDED
	if tracker != null:
		tracker.mark(turns_spent(), &"ending", _ending_title(kind))
	_result = _hunt_result(kind, cause_of_death)
	run_ended.emit(_result)
	return _result


## Disposes the modules (the director, the structures, the boss, the POIs' hooks, the tracker's hooks), then the run
## (RunSession.dispose). Idempotent.
func dispose() -> void:
	if factory != null and factory.entity_despawned.is_connected(_on_despawned_for_markers):
		factory.entity_despawned.disconnect(_on_despawned_for_markers)
	if hooks != null:
		hooks.remove_source(self)
	if director != null:
		director.dispose()
	if structures != null:
		structures.dispose()
	if boss_spawn != null:
		boss_spawn.dispose()
	if hunt != null:
		hunt.uninstall(self)
	if tracker != null:
		tracker.uninstall()
	if bubble != null:
		bubble.clear()
	if hero_state != null:
		hero_state.hero = null
	director = null
	structures = null
	boss_spawn = null
	gate = null
	super.dispose()


# --- private -------------------------------------------------------------------------------------------------------


# The services every run has (RunSession.create_arena's, without DD's profile), on the requested seed;
# start() re-derives the streams from the seed the island was built with.
func _make_services() -> void:
	seeds = SeedService.new(run_seed)
	combat_rng = seeds.stream(SeedService.COMBAT)
	dodge_rng = seeds.stream(SeedService.DODGE)
	box_rng = seeds.stream(SeedService.BOX)
	registry = EntityRegistry.new()
	recorder = VisualRecorder.new()
	tracker = RunTracker.new()
	turns = TurnSystem.new(self)
	factory = EntityFactory.new(self)
	damage = DamageService.new(self)
	deaths = DeathService.new(self)
	queries = RunQueries.new(self)
	factory.entity_spawned.connect(_on_entity_spawned)
	factory.entity_despawned.connect(_on_entity_despawned)


# GDD §10.2 "Discovery": the region under the hero, discovered the first time the hero ends a round on it: the banner
# (REGION_ID), a log line and 1 kill's XP at its ring band's low level (R0 is discovered from the start).
func _discover_region() -> void:
	var region := current_floor.region_of(player.cell)
	if region == null or region.discovered:
		return
	region.discovered = true
	var text := ""
	var banner := VisualEvent.announce(REGION_ID, "")
	if region.exclusive:
		var boss_name := boss_def.display_name if boss_def != null else "the boss"
		text = "%s — %s's domain" % [region.display_name, boss_name]
		banner.int_value = 1
	else:
		var biome_name := region.biome.display_name if region.biome != null else ""
		text = "Discovered: %s\n%s · Ring %d · Levels %d-%d" % [region.display_name, biome_name, region.ring,
				region.level_band.x, region.level_band.y]
	banner.text = text
	recorder.emit(banner)
	var line := VisualEvent.log_line("", VisualEvent.TONE_PROGRESS)
	recorder.emit(line)
	var xp := 0
	if experience != null and region.level_band.x > 0:
		xp = experience.grant(QuestRewards.kill_xp(region.level_band.x, game.levels))
	line.text = "You discover %s." % region.display_name
	if xp > 0:
		line.text += " (+%d XP)" % xp


# The Run Summary's per-round notes at the close (turns = [param spent]): every 5th level, each Lair Intel gain and
# the lair's marking, Second Wind's saves, the boss's rounds fought, the undead risen.
func _note_round(spent: int) -> void:
	if hero_state != null:
		while _last_level < hero_state.level:
			_last_level += 1
			if _last_level % 5 == 0:
				tracker.mark(spent, &"level", "Level %d" % _last_level)
	if hunt != null and hunt.intel != null:
		while _last_intel < hunt.intel.level:
			_last_intel += 1
			tracker.mark(spent, &"intel", "Lair Intel %d" % _last_intel)
		if hunt.intel.lair_marked and tracker.lair_found_round < 0:
			tracker.lair_found_round = spent
	if player != null and player.is_alive():
		var spent_wards := DeathWardPassive.spent_count(player)
		if spent_wards > _ward_spent:
			tracker.second_wind_saves += spent_wards - _ward_spent
		_ward_spent = spent_wards
	if boss_spawn != null and boss_spawn.is_engaged():
		tracker.boss_rounds += 1
	if director != null:
		for id: int in director.spawned_ids():
			_risen[id] = true


# ENTITY_DIED (OBSERVE): a boss structure's death gives its Lair Intel and turns its marker to rubble
# (PoiWorld.on_structure_destroyed), and marks the Run Summary's clock.
func _on_entity_died(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or not ctx.victim.is_structure():
		return
	var amount := ctx.victim.structure_def.intel if ctx.victim.structure_def != null else 1
	if hunt != null:
		hunt.on_structure_destroyed(self, ctx.victim.id, amount)
	if tracker != null and structures != null:
		tracker.mark(turns_spent() + 1, &"structure", Structures.banner_text(ctx.victim.structure_def,
				structures.destroyed_count(), structures.total()))


# EntityFactory.entity_despawned (notify-only): a pile or chest marker leaves (map memory, no rule).
func _on_despawned_for_markers(e: Entity) -> void:
	if hunt != null:
		hunt.note_despawned(self, e)


# A free trade command: the gate, the session, the command, then its recorded lines to the log.
func _trade(command: Callable) -> String:
	var reason := _command_reason()
	if not reason.is_empty():
		return reason
	if hunt == null or not hunt.trade.is_active():
		return NO_TRADE_REASON
	var answer := String(command.call())
	_flush_free()
	return answer


# Sends what a free command recorded (between rounds) to the log and the HUD at once: LOG lines through
# message_logged, ANNOUNCEs through [signal announced]; the rest is dropped (no round replays it).
func _flush_free() -> void:
	if recorder == null or recorder.event_count() == 0:
		return
	for ev: VisualEvent in recorder.take_batch().flattened():
		match ev.kind:
			Enums.VisualKind.LOG:
				message_logged.emit(ev.text, ev.tag)
			Enums.VisualKind.ANNOUNCE:
				announced.emit(ev)


func _ending_title(kind: int) -> String:
	match kind:
		Enums.RunEnd.BOSS_SLAIN:
			return boss_def.victory_banner if boss_def != null else "VICTORY"
		Enums.RunEnd.DIED:
			return DIED_TITLE
		Enums.RunEnd.CORRUPTED:
			return CorruptionClock.CORRUPTED_TITLE
	return ABANDONED_TITLE


# The Run Summary (GDD §3) of the ending [param kind].
func _hunt_result(kind: int, cause_of_death: String) -> RunResult:
	var out := RunResult.new()
	out.hunt = true
	out.end = kind as Enums.RunEnd
	out.run_seed = run_seed
	out.seed_text = RunSelection.seed_text(run_seed)
	if tracker != null:
		tracker.fill_result(out)
	out.rounds = turns_spent()
	out.cause_of_death = ""
	if kind == Enums.RunEnd.DIED:
		out.cause_of_death = SLAIN_LINE % [cause_of_death if not cause_of_death.is_empty() else "your wounds",
				CorruptionClock.count_text(turns_spent())]
	# Headline.
	out.headline = _ending_title(kind)
	match kind:
		Enums.RunEnd.BOSS_SLAIN:
			out.subline = boss_def.victory_line if boss_def != null else ""
			out.turns_to_spare = clock.turns_left(turns_spent()) if clock != null else 0
		Enums.RunEnd.DIED:
			out.subline = out.cause_of_death
		Enums.RunEnd.CORRUPTED:
			out.subline = boss_def.loss_line if boss_def != null else ""
			out.closing_line = CorruptionClock.TOO_LATE_LINE
	# Hunt card.
	if boss_def != null:
		out.boss_id = boss_def.id
		out.boss_name = boss_def.full_name()
	out.mode = mode
	out.random_boss = selection.is_random_boss() if selection != null else false
	out.gamble = selection.gamble if selection != null else false
	if character != null:
		out.character_id = character.id
		out.character_name = character.display_name
	# Clock.
	out.turns_spent = turns_spent()
	out.max_turns = clock.max_turns if clock != null else 0
	out.stage_reached = stage()
	# Hero.
	out.xp_multiplier = experience.multiplier if experience != null else 1.0
	out.start_level = 1
	if hero_state != null:
		out.end_level = hero_state.level
		out.auto_assign = hero_state.auto_allocate
		for unlock: AbilityUnlock in hero_state.learned_abilities():
			out.abilities_learned.append(_ability_id(unlock))
		for unlock: AbilityUnlock in character.abilities:
			out.abilities_total.append(_ability_id(unlock))
	if player != null and player.stats != null:
		for attribute: StringName in HeroState.ATTRIBUTES:
			var stat := HeroBuilder.attribute_stat(game, attribute)
			if stat != null:
				out.attributes[attribute] = player.stats.value(stat)
	out.purse = purse()
	out.gold_earned = tracker.gold_earned if tracker != null else 0
	out.gold_spent = maxi(0, _start_gold + out.gold_earned - out.purse)
	out.health_fraction = player.stats.hp.fraction() if player != null and player.is_alive() and player.stats != null \
			else 0.0
	# Combat.
	if tracker != null:
		out.kills_by_rank = tracker.kills_by_rank.duplicate()
		out.champions_slain = tracker.champions_slain.duplicate()
		out.damage_dealt = tracker.damage_dealt
		out.potions_used = tracker.potions_used
		out.food_used = tracker.food_used
		out.second_wind_saves = tracker.second_wind_saves
		out.chests_opened = tracker.chests_opened
		out.fountains_used = tracker.fountains_used
		out.lair_found_round = tracker.lair_found_round
		out.undead_slain = tracker.undead_slain
		out.boss_rounds = tracker.boss_rounds
		out.boss_damage = tracker.boss_damage
		out.clock_marks.assign(tracker.marks)
	# World.
	if current_floor != null:
		out.map = current_floor
		out.regions_total = current_floor.regions.size()
		for region: WorldRegion in current_floor.regions:
			if region.discovered:
				out.regions_discovered += 1
		out.explored_share = _explored_share()
	if player != null:
		out.final_cell = player.cell
	if world != null:
		out.lair_cell = world.lair_cell
	if hunt != null:
		out.quests_completed = hunt.quests.in_state(Enums.QuestState.DONE).size()
		out.lair_intel = hunt.intel.level
	# Boss.
	if structures != null:
		out.structures_destroyed = structures.destroyed_count()
		out.structures_total = structures.total()
	out.undead_risen = _risen.size()
	var boss := boss_spawn.boss() if boss_spawn != null else null
	if boss != null and boss.stats != null:
		out.boss_hp_max = boss.stats.hp.maximum()
		out.boss_hp_left = boss.stats.hp.current if boss.is_alive() else 0.0
	if kind != Enums.RunEnd.BOSS_SLAIN and tracker != null and tracker.boss_seen_round < 0:
		out.boss_line = NEVER_MET if out.lair_intel >= 3 or out.lair_found_round >= 0 else LAIR_NEVER_FOUND
	return out


# The share of the island's land cells explored (0..1).
func _explored_share() -> float:
	var land := 0
	var seen := 0
	var map := current_floor
	for i: int in map.width * map.height:
		if map.region_index[i] == WorldMap.NO_REGION:
			continue
		land += 1
		if map.explored[i] != 0:
			seen += 1
	return float(seen) / float(land) if land > 0 else 0.0


static func _ability_id(unlock: AbilityUnlock) -> StringName:
	if unlock == null:
		return &""
	if unlock.skill != null:
		return unlock.skill.id
	return unlock.passive.id if unlock.passive != null else &""
