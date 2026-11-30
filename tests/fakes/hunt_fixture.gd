class_name HuntFixture
extends RefCounted
## A real hunt for B7a's tests: WorldSession.create over DB's content and DB.config (seed 12345, Morvath, the Warden,
## Standard: App.dev_selection's hunt), started on the WorldBuilder's island, recording every signal the session emits.
## Helpers put the hero anywhere, find free cells, spawn creatures, clear the creatures around the hero, run rounds and
## play a deterministic bot (RunBot's rules). Call [method dispose] at the end of every test.

## The default seed (App.DEV_SEED).
const SEED := 12345

## The hunt under test.
var session: WorldSession
## The batch start() returned (null when made without starting).
var opening: VisualBatch
## Every batch round_resolved emitted, in order.
var batches: Array[VisualBatch] = []
## Every result run_ended emitted, in order.
var results: Array[RunResult] = []
## Every message_logged line, in order.
var messages: PackedStringArray = PackedStringArray()
## Every ANNOUNCE a free command sent (WorldSession.announced).
var announcements: Array[VisualEvent] = []


## The selection of a Morvath hunt with the Warden on Standard and [param run_seed].
static func selection(run_seed: int = SEED) -> RunSelection:
	return RunSelection.hunt(&"boss.morvath", &"character.warden", Enums.Mode.STANDARD, run_seed)


## A hunt of [param picked] (default [method selection] of [param run_seed]), started unless [param start] is false.
static func make(run_seed: int = SEED, start: bool = true, picked: RunSelection = null) -> HuntFixture:
	var fx := HuntFixture.new()
	fx.session = WorldSession.create(picked if picked != null else selection(run_seed), DB.get_def, DB.config)
	fx.session.round_resolved.connect(fx._on_round_resolved)
	fx.session.run_ended.connect(fx._on_run_ended)
	fx.session.message_logged.connect(fx._on_message_logged)
	fx.session.announced.connect(fx._on_announced)
	if start:
		fx.opening = fx.session.start()
	return fx


## The hero.
func hero() -> Entity:
	return session.player


## The island.
func map() -> WorldMap:
	return session.current_floor


## Submits [param action] for the hero.
func submit(action: Action) -> SubmitResult:
	return session.submit(action)


## Submits [param count] waits (stops at the end of the hunt).
func wait_rounds(count: int) -> void:
	for _i: int in count:
		if session.ended:
			return
		session.submit(WaitAction.new())


## The last batch round_resolved emitted (null before any).
func last_batch() -> VisualBatch:
	return batches[batches.size() - 1] if not batches.is_empty() else null


## Moves the hero to [param cell] (Occupancy) and recomputes its view (as at a round's close, without the round).
func put_hero(cell: Vector2i) -> void:
	map().occupancy.move(hero(), cell)
	session.update_fov()


## A free walkable cell within Chebyshev [param radius] of [param center] (rings outward, Dir8 then row-major order),
## not [param avoid]; (-1, -1) when none.
func free_cell_near(center: Vector2i, radius: int = 6, avoid: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	for r: int in range(1, radius + 1):
		for y: int in range(center.y - r, center.y + r + 1):
			for x: int in range(center.x - r, center.x + r + 1):
				var c := Vector2i(x, y)
				if maxi(absi(x - center.x), absi(y - center.y)) != r or c == avoid:
					continue
				if map().in_bounds(c) and map().is_walkable(c) and map().is_free(c):
					return c
	return Vector2i(-1, -1)


## Despawns (silently) every living creature with a brain within Chebyshev [param radius] of the hero, except
## [param keep], the boss and the structures; returns how many went.
func clear_creatures(radius: int = 30, keep: Array[Entity] = []) -> int:
	var gone := 0
	for e: Entity in session.registry.live():
		if e == hero() or e.brain == null or keep.has(e) or e.boss_def != null or e.is_structure():
			continue
		if Dir8.chebyshev(e.cell, hero().cell) <= radius:
			session.factory.despawn(e, true)
			gone += 1
	return gone


## Spawns the template [param template_id] on [param cell] (scheduled, like any spawn during the hunt).
func spawn(template_id: StringName, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	return session.factory.spawn(DB.get_def(template_id) as EntityTemplate, cell, opts)


## The first living entity of the registry whose template id is [param template_id], or null.
func first_of(template_id: StringName) -> Entity:
	for e: Entity in session.registry.live():
		if e.template != null and e.template.id == template_id:
			return e
	return null


## A turn action that runs [param body] ([code]func(run: RunSession, actor: Entity) -> void[/code]) as the hero's act.
static func scripted(body: Callable) -> RunFakeAction:
	var action := RunFakeAction.new()
	action.on_execute = body
	return action


## A true-damage hit of [param amount] by [param attacker] (null: none) on [param victim] through the run's damage
## pipeline.
func hit(attacker: Entity, victim: Entity, amount: float) -> void:
	var req := DamageRequest.make(attacker.id if attacker != null else 0, victim.id, amount, null)
	req.true_damage = true
	session.damage.apply(req)


## Plays [param count] rounds of RunBot's rules (heal, attack what is adjacent, walk to a visible hostile, open
## chests, explore the frontier); stops at the end of the hunt.
func play_bot(count: int) -> void:
	for _i: int in count:
		if session.ended:
			return
		var action := RunBot.next_action(session)
		if not session.submit(action).accepted:
			session.submit(WaitAction.new())


## A digest of the hunt's state: the round, every living entity (id, template, cell, HP, alive) in registry order, the
## hero's level, XP, purse and bag, the clock, Lair Intel and the explored cells.
func state_digest() -> String:
	var parts := PackedStringArray()
	parts.append("round %d stage %d" % [session.turns.round_index, session.stage()])
	for e: Entity in session.registry.live():
		var hp := e.stats.hp.current if e.stats != null else -1.0
		var template_id := e.template.id if e.template != null else &""
		parts.append("%d %s %s %.3f %s" % [e.id, template_id, e.cell, hp, e.is_alive()])
	parts.append("hero L%d xp %d purse %d" % [session.hero_state.level, session.hero_state.xp, hero().purse])
	for stack: ItemStack in hero().inventory.stacks():
		parts.append("bag %s x%d" % [stack.def.id, stack.count])
	parts.append("intel %d explored %s" % [session.hunt.intel.level, map().explored.hex_encode().md5_text()])
	return "\n".join(parts).md5_text()


## The visual log of every batch so far: each event's kind, entity, cells and text, in order.
func visual_log() -> String:
	var parts := PackedStringArray()
	for batch: VisualBatch in batches:
		for ev: VisualEvent in batch.flattened():
			parts.append("%s %d %s %s %s %s" % [ev.kind_name(), ev.entity_id, ev.from, ev.to, ev.text, ev.seen])
	return "\n".join(parts)


## The log lines of [param batch].
static func log_lines(batch: VisualBatch) -> PackedStringArray:
	var out := PackedStringArray()
	if batch == null:
		return out
	for ev: VisualEvent in batch.flattened():
		if ev.kind == Enums.VisualKind.LOG:
			out.append(ev.text)
	return out


## The ANNOUNCE events of [param batch] with id [param id] (any id when empty).
static func announces(batch: VisualBatch, id: StringName = &"") -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	if batch == null:
		return out
	for ev: VisualEvent in batch.flattened():
		if ev.kind == Enums.VisualKind.ANNOUNCE and (id == &"" or ev.tag == id):
			out.append(ev)
	return out


## Breaks the reference cycles: disposes the hunt.
func dispose() -> void:
	if session != null:
		session.dispose()
	session = null
	opening = null
	batches.clear()
	results.clear()
	announcements.clear()


func _on_round_resolved(batch: VisualBatch) -> void:
	batches.append(batch)


func _on_run_ended(result: RunResult) -> void:
	results.append(result)


func _on_message_logged(line: String, _tone: StringName) -> void:
	messages.append(line)


func _on_announced(ev: VisualEvent) -> void:
	announcements.append(ev)
