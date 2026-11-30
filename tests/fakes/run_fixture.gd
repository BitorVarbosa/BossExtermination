class_name RunFixture
extends RefCounted
## A real run for the run and turn tests (M10): RunSession.create over the shipped content of DB.config, a stored
## profile holding the starting kit (StartingKit.grant, as SaveManager.create_profile does), a FakeSaveSink and
## DB.get_def as the def resolver, then RunSession.start. It records every signal the run emits, and can swap the
## generated floor for a small one drawn as text ([method arena]) so a test controls exactly who stands where while
## every service stays the real one. Call [method dispose] at the end of every test.

## The run seed of the default fixture (generation is pinned by M9's golden floors for it).
const SEED := 12345
## The stored profile's name.
const PROFILE_NAME := "Tester"

## The run under test.
var run: RunSession
## The save sink injected into the run.
var sink: FakeSaveSink
## The stored profile the run was created from (the run plays a deep copy of it).
var stored: PlayerProfile
## The batch start() returned (null when the fixture was made without starting).
var opening: VisualBatch
## Every batch round_resolved emitted, in order.
var batches: Array[VisualBatch] = []
## Every result run_ended emitted, in order.
var results: Array[RunResult] = []
## Every stash_changed(open) emitted, in order.
var stash_events: Array[bool] = []
## Every LeaveInfo leave_requested emitted, in order.
var leave_infos: Array[LeaveInfo] = []
## Every message_logged line, in order.
var messages: PackedStringArray = PackedStringArray()
## How many times profile_changed was emitted.
var profile_changes: int = 0


## Addition (milestone 17 step 4, DECISIONS AT26): a copy of the shipped content whose dungeon run builds the port's
## 28 x 28 floors with the tables' own counts (DungeonAiWorld.port_config), for the tests that need a bot's 200 rounds
## to reach floor 2 (the replay's): the shipped run's floors are twice the size. New resources, never the shared ones.
static func port_game() -> GameConfig:
	var game := DB.config.duplicate() as GameConfig
	var port := DungeonAiWorld.port_config()
	# Milestone 22 step 2 (DECISIONS LV7, LV12): its runs climb the shipped ladder (a random run follows the party: two
	# floors at the party's level), on the port's floors.
	port.floor_bands = DB.config.default_run.floor_bands.duplicate()
	port.bands_by_party = DB.config.default_run.bands_by_party
	game.default_run = port
	game.run_configs = [port] as Array[DungeonRunConfig]
	return game


## Addition (milestone 22 step 1, DECISIONS LV35): a copy of [param game] (default DB.config) without the level rules
## (GameConfig.levels null: the kinds' own health, damage, XP and gold, and no level gap). The long bot runs that check
## the engine's invariants over hundreds of rounds played it until step 2's floor bands (a kind spawned at its lowest
## level wherever the threat caps admitted it, a level-15 troll on floor 1). Since step 2 they play the shipped rules
## again; a test that wants the level-free rules (the old threat caps, no bands) still can. New resources, never the
## shared ones.
static func level_free(game: GameConfig = null) -> GameConfig:
	var copy := (game if game != null else DB.config).duplicate() as GameConfig
	copy.levels = null
	return copy


## A fresh stored profile named [constant PROFILE_NAME] holding the starting kit of the shipped loadout.
static func kit_profile(ironman: bool = false) -> PlayerProfile:
	var profile := PlayerProfile.create(PROFILE_NAME, "body.human_m", ironman, "2026-10-23")
	StartingKit.grant(profile, DB.config)
	return profile


## A run of the shipped default dungeon with [param run_seed], created from [param source] (default:
## [method kit_profile]) and the shared [param stash_records], as a [param kind] run ([param from_network] for a
## daily's date); started unless [param start] is false. [param game] replaces DB.config (a copy with a part switched
## off, such as the item properties' rules; never a changed shared resource).
static func make(run_seed: int = SEED, source: PlayerProfile = null, stash_records: Array = [],
		kind: Enums.DungeonKind = Enums.DungeonKind.RANDOM, from_network: bool = false,
		start: bool = true, game: GameConfig = null) -> RunFixture:
	var fx := RunFixture.new()
	var config := game if game != null else DB.config
	fx.stored = source if source != null else kit_profile()
	var date := "2026-10-23" if kind == Enums.DungeonKind.DAILY else ""
	var selection := RunSelection.make(fx.stored.name, config.default_run.id, run_seed, kind, from_network, date)
	fx.run = RunSession.create(config, selection, fx.stored, stash_records)
	fx.sink = FakeSaveSink.new()
	fx.run.save_sink = fx.sink
	fx.run.def_resolver = DB.get_def
	fx.run.round_resolved.connect(fx._on_round_resolved)
	fx.run.run_ended.connect(fx._on_run_ended)
	fx.run.stash_changed.connect(fx._on_stash_changed)
	fx.run.leave_requested.connect(fx._on_leave_requested)
	fx.run.message_logged.connect(fx._on_message_logged)
	fx.run.profile_changed.connect(fx._on_profile_changed)
	if start:
		fx.opening = fx.run.start()
	return fx


## Replaces the current floor by one drawn as text (DungeonFloor.from_text: "#" walls, any other character floor)
## with the player on [param hero_cell]: every other entity is despawned silently, the registry keeps only the
## player, the stash closes, the recorder starts empty and the field of view is recomputed. Spawn what the test needs
## with [method spawn] afterwards.
func arena(rows: Array[String], hero_cell: Vector2i) -> DungeonFloor:
	for e: Entity in run.registry.live():
		if e != run.player:
			run.factory.despawn(e, true)
	run.turns.scheduler.clear()
	run.registry.clear_except(run.player)
	run.current_floor.occupancy.remove(run.player)
	run.close_stash()
	var dfloor := DungeonFloor.from_text(rows)
	dfloor.spawn = hero_cell
	run.current_floor = dfloor
	dfloor.occupancy.move(run.player, hero_cell)
	run.recorder.take_batch()
	run.update_fov()
	return dfloor


## An open [param width] x [param height] arena (walls on the border only), the player on [param hero_cell].
func open_arena(width: int, height: int, hero_cell: Vector2i) -> DungeonFloor:
	var rows: Array[String] = []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else "."
		rows.append(row)
	return arena(rows, hero_cell)


## Spawns the DB template [param template_id] at [param cell] on the current floor (its SPAWN is recorded).
func spawn(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	var template := DB.get_def(template_id) as EntityTemplate
	return run.factory.spawn(template, cell, opts)


## Submits [param action] for the player.
func submit(action: Action) -> SubmitResult:
	return run.submit(action)


## Submits a WaitAction [param count] times (stops when the run ended); returns the accepted rounds.
func wait_rounds(count: int = 1) -> int:
	var accepted := 0
	for _i in count:
		if run.ended:
			break
		if run.submit(WaitAction.new()).accepted:
			accepted += 1
	return accepted


## The last batch round_resolved emitted, or null.
func last_batch() -> VisualBatch:
	return batches[batches.size() - 1] if not batches.is_empty() else null


## The bag stack of the player holding [param item_id], or null.
func bag_stack(item_id: StringName) -> ItemStack:
	for stack: ItemStack in run.player.inventory.stacks():
		if stack.def != null and stack.def.id == item_id:
			return stack
	return null


## The living entities of the current floor made from [param template_id], in registration order.
func of_template(template_id: StringName) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in run.registry.live():
		if e.template != null and e.template.id == template_id:
			out.append(e)
	return out


## The first living entity of the current floor whose interact kind is [param kind], or null.
func interactable(kind: Enums.InteractKind) -> Entity:
	for e: Entity in run.registry.live():
		if e.is_alive() and e.interact == kind:
			return e
	return null


## Puts the player on [param cell] of the current floor (Occupancy.move) and recomputes the field of view.
func teleport_player(cell: Vector2i) -> void:
	run.current_floor.occupancy.move(run.player, cell)
	run.update_fov()


## Every event of [param batch] (impacts included, depth-first) whose kind is [param kind].
static func events_of(batch: VisualBatch, kind: Enums.VisualKind) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	if batch == null:
		return out
	for ev: VisualEvent in batch.flattened():
		if ev.kind == kind:
			out.append(ev)
	return out


## The LOG lines of [param batch], in order.
static func log_lines(batch: VisualBatch) -> PackedStringArray:
	var out := PackedStringArray()
	for ev: VisualEvent in events_of(batch, Enums.VisualKind.LOG):
		out.append(ev.text)
	return out


## The state of [param session] that the golden simulation pins (tests/test_golden_sim.gd) and the integration test
## compares between replays, one line per fact: the round, the floor and how the run ended; the hero's cell, life, HP
## and mana (3 decimals), XP, level and points; its bag records and purse, its equipment records and its conditions;
## the tracker's kills, XP, levels and items found; then every registered entity's id, template, cell, life and HP.
## Process-wide counters (ItemStack, ConditionInstance and passive uids) never appear, so the text is the same in any
## process and after any earlier test.
static func state_text(session: RunSession) -> String:
	var hero := session.player
	var lines := PackedStringArray()
	lines.append("round=%d floor=%d ended=%s end=%d" % [session.turns.round_index, session.floor_index,
		session.ended, session.end_kind])
	lines.append("hero %s life=%d hp=%.3f/%.3f mana=%.3f/%.3f xp=%d level=%d points=%d" % [hero.cell, hero.life,
		hero.stats.hp.current, hero.stats.hp.maximum(), hero.stats.mana.current, hero.stats.mana.maximum(),
		session.profile.xp, session.profile.level, session.profile.skill_points])
	lines.append("bag %s purse=%d" % [str(hero.inventory.to_records()), hero.purse])
	lines.append("gear %s" % str(hero.equipment.to_records()))
	var conditions := PackedStringArray()
	for inst: ConditionInstance in hero.conditions.instances():
		conditions.append("%s x%d" % [inst.def.id, inst.stacks])
	lines.append("conditions %s" % ", ".join(conditions))
	lines.append("tracker kills=%d xp=%d levels=%d found=%s" % [session.tracker.kills, session.tracker.xp_gained,
		session.tracker.levels_gained, ", ".join(session.tracker.items_found)])
	for e: Entity in session.registry.live():
		var hp := "%.3f" % e.stats.hp.current if e.stats != null and e.is_alive() else "-"
		var template_id := String(e.template.id) if e.template != null else "?"
		lines.append("#%d %s %s life=%d hp=%s" % [e.id, template_id, e.cell, e.life, hp])
	return "\n".join(lines)


## One line per event of [param batch] (impacts included, depth-first) with every field the replay reads, after a
## header with the batch's round, floor, floor change and turn actors; the uids of ATTACH and DETACH (process-wide
## counters) are left out. The md5 of a run's batch texts pins its whole visual log.
static func batch_text(batch: VisualBatch) -> String:
	if batch == null:
		return ""
	var lines := PackedStringArray(["batch round=%d floor=%d changed=%s at=%d actors=%s" % [batch.round_index,
		batch.floor_index, batch.floor_changed, batch.floor_change_at, str(batch.turn_actors)]])
	for ev: VisualEvent in batch.flattened():
		var int_value := ev.int_value
		if ev.kind == Enums.VisualKind.ATTACH or ev.kind == Enums.VisualKind.DETACH:
			int_value = 0
		lines.append("%s #%d>%d %s>%s %.3f %d %s '%s'" % [ev.kind_name(), ev.entity_id, ev.target_id, ev.from, ev.to,
			ev.amount, int_value, ev.tag, ev.text])
	return "\n".join(lines)


## Breaks every reference cycle of the run (RunSession.dispose).
func dispose() -> void:
	if run == null:
		return
	for pair: Array in [[run.round_resolved, _on_round_resolved], [run.run_ended, _on_run_ended],
			[run.stash_changed, _on_stash_changed], [run.leave_requested, _on_leave_requested],
			[run.message_logged, _on_message_logged], [run.profile_changed, _on_profile_changed]]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	run.dispose()
	run = null


func _on_round_resolved(batch: VisualBatch) -> void:
	batches.append(batch)


func _on_run_ended(result: RunResult) -> void:
	results.append(result)


func _on_stash_changed(open: bool) -> void:
	stash_events.append(open)


func _on_leave_requested(info: LeaveInfo) -> void:
	leave_infos.append(info)


func _on_message_logged(line: String, _tone: StringName) -> void:
	messages.append(line)


func _on_profile_changed() -> void:
	profile_changes += 1
