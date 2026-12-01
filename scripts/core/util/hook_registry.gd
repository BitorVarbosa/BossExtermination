class_name HookRegistry
extends RefCounted
## A combatant's prioritised, cancellable hooks: passives and conditions extend the damage pipeline by adding
## handlers here instead of editing it (ARCHITECTURE §7.5; foundation spec §2.21-2.25). Godot signals have no
## priority bands and no cancellation, so hooks are a list ordered by (priority, per-run ordinal) and dispatched over
## a snapshot that stops once the context is cancelled. The ordinals come from RunSession.next_ordinal(), so the order
## is deterministic and stable (foundation spec Q-HOOK-1, Q-HOOK-4).
##
## Each kind keeps its handlers sorted at insertion (upper bound on (priority, ordinal)), so equal keys keep their
## registration order and dispatch never sorts. Semantics kept from Unity (Q-HOOK-2, Q-HOOK-5): a handler added during
## a dispatch first runs in the next one, a handler removed during a dispatch still runs in that pass, a context
## cancelled before the dispatch runs nothing, and the handler that cancels finishes its own body. A dispatch from
## inside a handler (re-entrant) takes its own snapshot and does not disturb the outer pass.
##
## A registration owns its handler, as Unity's Hook<T> held its handler objects: a Godot Callable stores only an
## object id, so the registry keeps the handler's object alive (when it is a RefCounted) until the handler is removed.
## Without that, a handler bound to a method of an object nobody else references (a per-grant handler object) would
## vanish silently.

## Band: cancel or redirect before anything else (the gold ward).
const INTERCEPT := -1000
## Band: replace the payload.
const REPLACE := -500
## Band: adjust numbers (Guarded's damage reduction, DECISIONS G8).
const MODIFY := 0
## Band: finalise or clamp.
const CLAMP := 500
## Band: pure observers (a reaction enqueues new damage, it never applies it).
const OBSERVE := 1000

## Kind dispatched on a living attacker before its outgoing damage resolves.
const WILL_DEAL_DAMAGE := &"will_deal_damage"
## Kind dispatched on the victim before resistance: the single interception point (a cancel stops the hit).
const WILL_TAKE_DAMAGE := &"will_take_damage"
## Kind dispatched on the victim after the damage was committed (observers only).
const DID_TAKE_DAMAGE := &"did_take_damage"
## Addition (DECISIONS SM7): kind dispatched on a living attacker after its damage was committed, right after the
## victim's did_take observers (observers only: Vampiric heals its wearer here; damage still goes through the queue).
const DID_DEAL_DAMAGE := &"did_deal_damage"
## Addition (DECISIONS CU24): kind dispatched on a living combatant at its start-of-turn tick, after its conditions
## ticked (TurnSystem), with the RunSession as the context (observers only: RegenPassive heals here).
const TURN_STARTED := &"turn_started"
## BE phase B0 (GDD §7.2 stage 9, §7.12): kind dispatched on the victim when a hit's final amount (after Armor and
## resistance) would empty its HP, just before the commit, with the DamageContext. A handler that saves it sets
## DamageContext.survive_hp (DeathWardPassive: 1; Morvath's Undying: 50 % of Max HP); it must not change HP itself.
## Bands: MODIFY for wards; the first ward that sets survive_hp wins (later ones see it set and stand down).
const WILL_TAKE_LETHAL := &"will_take_lethal"
## BE phase B0 (GDD §7.13; §18.4 "DeathService: drops, quest and on-kill hooks"): kind dispatched on the killer (the
## lethal request's attacker, when it is alive and not the victim) after the victim's rewards, with the DeathContext
## (observers only: OnKillPassive's Bloodlust and Trophies).
const DID_KILL := &"did_kill"
## BE phase B0 (GDD §7.13): run-wide kind (RunSession.hooks) dispatched when a combatant dies, before its rewards, with
## the DeathContext. MODIFY handlers set what the death pays (DeathContext.xp, pays_reward, dd_drop): the XP rules
## of summons (×0.5), director spawns (×0.5) and Illuminated creatures (×1.5).
const ENTITY_DYING := &"entity_dying"
## BE phase B0 (GDD §7.13, §12.2, §13.3): run-wide kind dispatched after a death's rewards (XP, DD's drop), before the
## body leaves, with the DeathContext; the victim is still registered on its cell. OBSERVE handlers: drops (B2's
## DropTable roll), quest kill credit (B5), the boss win and its crumbling summons (B6; DeathContext.run_end), the
## structure count and Lair Intel (B6).
const ENTITY_DIED := &"entity_died"
## BE phase B0 (GDD §7.2 stage 11, §11.1; §18.5 "DamageService._alert_victim → alert_to"): run-wide kind dispatched
## after the hero's hit or dodged cast alerted its victim (a cancelled hit alerts nobody), with an AlertContext.
## OBSERVE handlers: group alerts and provocation (B3), structure guardians answering a hit on their structure (B6).
## The victim may have no brain (a structure).
const VICTIM_ALERTED := &"victim_alerted"


# One registered handler.
class _Entry extends RefCounted:
	var token: int = 0
	var priority: int = 0
	var ordinal: int = 0
	var handler: Callable
	var source: Object = null
	# The handler's object when it is a RefCounted, kept alive while registered (the Callable alone only stores its id).
	var holder: RefCounted = null


# Kind (StringName) -> Array[_Entry] sorted by (priority, ordinal), stable. Kinds without handlers are erased.
var _by_kind: Dictionary = {}
# Token -> the kind it was registered under, for remove().
var _token_kinds: Dictionary[int, StringName] = {}
# The last token handed out (tokens start at 1).
var _last_token: int = 0
# Returns the next per-run ordinal; empty: the registry-local counter below is used.
var _ordinal_source: Callable
var _local_ordinal: int = 0


## Proposed: [param ordinal_source] returns the next per-run ordinal ([code]run.next_ordinal[/code]); when it is
## empty, a registry-local counter is used (tests).
func _init(ordinal_source: Callable = Callable()) -> void:
	_ordinal_source = ordinal_source


## Adds [param handler] ([code]func(ctx: Object) -> void[/code]) for [param kind] at [param priority] (a band constant
## or any int between bands), tagged with [param source] for [method remove_source]. Returns a token (> 0, unique in
## this registry) for [method remove]. A handler added during a dispatch first runs in the next dispatch. The same
## handler may be added several times (one token each). The handler's object, when it is a RefCounted, is kept alive
## until the handler is removed ([method remove], [method remove_source], [method clear], [method dispose]). An
## invalid handler is a programmer error: nothing is added and the token is 0.
func add(kind: StringName, priority: int, handler: Callable, source: Object = null) -> int:
	if not handler.is_valid():
		push_error("HookRegistry.add: invalid handler for %s" % kind)
		return 0
	_last_token += 1
	var entry := _Entry.new()
	entry.token = _last_token
	entry.priority = priority
	entry.ordinal = _next_ordinal()
	entry.handler = handler
	entry.source = source
	entry.holder = handler.get_object() as RefCounted
	var entries := _entries_for(kind)
	entries.insert(_upper_bound(entries, entry.priority, entry.ordinal), entry)
	_token_kinds[entry.token] = kind
	return entry.token


## Removes the handler registered under [param token]; an unknown token is ignored. A handler removed during a
## dispatch still runs in that pass (snapshot).
func remove(token: int) -> void:
	if not _token_kinds.has(token):
		return
	var kind: StringName = _token_kinds[token]
	_token_kinds.erase(token)
	var entries := _entries_for(kind)
	for i in entries.size():
		if entries[i].token == token:
			entries.remove_at(i)
			break
	if entries.is_empty():
		_by_kind.erase(kind)


## Removes every handler tagged with [param source] (compared by identity), in every kind; a null source removes
## nothing.
func remove_source(source: Object) -> void:
	if source == null:
		return
	for kind: StringName in _by_kind.keys():
		var entries := _entries_for(kind)
		for i in range(entries.size() - 1, -1, -1):
			if is_same(entries[i].source, source):
				_token_kinds.erase(entries[i].token)
				entries.remove_at(i)
		if entries.is_empty():
			_by_kind.erase(kind)


## Calls the [param kind] handlers in (priority, ordinal) order over a snapshot, stopping before the next handler once
## [code]ctx.cancelled[/code] is true (a context cancelled beforehand runs nothing). No handlers: a no-op. A context
## without a [code]cancelled[/code] property is never cancelled. Handlers run synchronously (one that awaits only runs
## up to its first await). A handler whose object was freed anyway (a Node, which the registry cannot keep alive) is
## skipped with a warning.
func dispatch(kind: StringName, ctx: Object) -> void:
	var found: Variant = _by_kind.get(kind)
	if found == null:
		return
	var entries: Array[_Entry] = found
	# BE phase B7b (GDD §18.8): a lone handler (every island creature's TURN_STARTED) runs without the snapshot copy;
	# the order and the cancellation rule are the same. D1: inline (one lookup, no helper calls), as _run_entry.
	if entries.size() == 1:
		if _is_cancelled(ctx):
			return
		var lone := entries[0]
		if lone.handler.is_valid():
			lone.handler.call(ctx)
		else:
			push_warning("HookRegistry.dispatch: skipped a freed %s handler" % kind)
		return
	var snapshot: Array[_Entry] = entries.duplicate()
	for entry in snapshot:
		if not _run_entry(kind, entry, ctx):
			return


# BE phase B7b: runs [param entry] (a [param kind] handler) unless [param ctx] is cancelled; false when it was (the
# dispatch stops there).
func _run_entry(kind: StringName, entry: _Entry, ctx: Object) -> bool:
	if _is_cancelled(ctx):
		return false
	if entry.handler.is_valid():
		entry.handler.call(ctx)
	else:
		push_warning("HookRegistry.dispatch: skipped a freed %s handler" % kind)
	return true


## Proposed: the number of handlers registered for [param kind] (tests, previews).
func handler_count(kind: StringName) -> int:
	if not _by_kind.has(kind):
		return 0
	return _entries_for(kind).size()


## Proposed: removes every handler (DeathService clears a dying combatant's hooks, ARCHITECTURE §7.3). Tokens keep
## counting, so an old token never removes a new handler.
func clear() -> void:
	_by_kind.clear()
	_token_kinds.clear()


## Proposed: releases the handlers and the objects they keep alive, which may hold the host entity (a reference
## cycle). Entity.dispose() calls it.
func dispose() -> void:
	clear()
	_ordinal_source = Callable()


# The sorted handler list of [param kind], created on demand (the caller erases it again when it ends up empty).
func _entries_for(kind: StringName) -> Array[_Entry]:
	if not _by_kind.has(kind):
		var fresh: Array[_Entry] = []
		_by_kind[kind] = fresh
	return _by_kind[kind]


# The next ordinal: from the owner's per-run counter when there is one, else from the local counter.
func _next_ordinal() -> int:
	if _ordinal_source.is_valid():
		var next: Variant = _ordinal_source.call()
		if next is int:
			return next
		push_error("HookRegistry: the ordinal source must return an int")
	_local_ordinal += 1
	return _local_ordinal


# The index after every entry ordered before or equal to (priority, ordinal): an upper bound, so insertion is stable.
static func _upper_bound(entries: Array[_Entry], priority: int, ordinal: int) -> int:
	var lo := 0
	var hi := entries.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		var e := entries[mid]
		if e.priority < priority or (e.priority == priority and e.ordinal <= ordinal):
			lo = mid + 1
		else:
			hi = mid
	return lo


# True when [param ctx] has a `cancelled` property that is true.
static func _is_cancelled(ctx: Object) -> bool:
	if ctx == null:
		return false
	var flag: Variant = ctx.get(&"cancelled")
	return flag is bool and flag
