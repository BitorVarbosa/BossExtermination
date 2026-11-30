extends TestCase
## HookRegistry (foundation spec §2.24-2.25, §8.2 items 13-17; ARCHITECTURE §7.5): band order, the ordinal tie-break,
## cancellation, snapshot semantics, re-entrancy, tokens and sources, and the handler lifetime (a registration keeps
## its handler's object alive, as Unity's hooks did).

const KIND := &"will_take_damage"


# A cancellable context, like DamageContext.
class Ctx extends RefCounted:
	var cancelled: bool = false
	var trail: Array[String] = []


# A context without a `cancelled` property, like a pure observer payload.
class PlainCtx extends RefCounted:
	var trail: Array[String] = []


# A handler object that only the registry references, like a per-grant handler (Unity's IHookHandler instances).
class Handler extends RefCounted:
	var label: String = ""

	func _init(text: String = "") -> void:
		label = text

	func handle(ctx: Object) -> void:
		var trail: Array[String] = ctx.get(&"trail")
		trail.append(label)


# A per-run ordinal counter, like RunSession.next_ordinal.
class Ordinals extends RefCounted:
	var calls: int = 0
	var values: Array[int] = []

	func next_ordinal() -> int:
		calls += 1
		if values.is_empty():
			return calls
		return values.pop_front()


# A handler that records its name into the context's trail.
func _rec(label: String) -> Callable:
	return func(ctx: Object) -> void:
		var trail: Array[String] = ctx.get(&"trail")
		trail.append(label)


func _trail(registry: HookRegistry, ctx: Object = null) -> Array[String]:
	var context: Object = ctx if ctx != null else Ctx.new()
	registry.dispatch(KIND, context)
	return context.get(&"trail")


func _strings(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: String in items:
		out.append(item)
	return out


func test_bands_run_in_priority_order_whatever_the_add_order() -> void:
	var hooks := HookRegistry.new()
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("observe"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("modify"))
	hooks.add(KIND, HookRegistry.INTERCEPT, _rec("intercept"))
	hooks.add(KIND, HookRegistry.CLAMP, _rec("clamp"))
	hooks.add(KIND, HookRegistry.REPLACE, _rec("replace"))
	hooks.add(KIND, 250, _rec("between modify and clamp"))
	assert_eq(_trail(hooks), _strings(["intercept", "replace", "modify", "between modify and clamp", "clamp",
			"observe"]), "band order")
	assert_eq([HookRegistry.INTERCEPT, HookRegistry.REPLACE, HookRegistry.MODIFY, HookRegistry.CLAMP,
			HookRegistry.OBSERVE], [-1000, -500, 0, 500, 1000], "band values")


func test_equal_priorities_follow_the_ordinal_then_insertion() -> void:
	var ordinals := Ordinals.new()
	ordinals.values = [30, 10, 20, 10]
	var hooks := HookRegistry.new(ordinals.next_ordinal)
	hooks.add(KIND, HookRegistry.MODIFY, _rec("a30"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("b10"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("c20"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("d10"))
	assert_eq(ordinals.calls, 4, "one ordinal per add")
	assert_eq(_trail(hooks), _strings(["b10", "d10", "c20", "a30"]), "ordinal order, equal ordinals stable")


func test_local_ordinals_keep_registration_order() -> void:
	var hooks := HookRegistry.new()
	for i in 6:
		hooks.add(KIND, HookRegistry.OBSERVE, _rec("h%d" % i))
	assert_eq(_trail(hooks), _strings(["h0", "h1", "h2", "h3", "h4", "h5"]), "registration order")


func test_run_ordinals_order_across_sources() -> void:
	# Two registries sharing the run's counter interleave by registration time.
	var ordinals := Ordinals.new()
	var first := HookRegistry.new(ordinals.next_ordinal)
	var second := HookRegistry.new(ordinals.next_ordinal)
	second.add(KIND, HookRegistry.MODIFY, _rec("x"))
	first.add(KIND, HookRegistry.MODIFY, _rec("late"))
	first.add(KIND, HookRegistry.MODIFY, _rec("later"))
	assert_eq(_trail(first), _strings(["late", "later"]), "first registry")
	assert_eq(ordinals.calls, 3, "the shared counter was asked once per add")


func test_cancel_stops_later_handlers_but_finishes_its_own() -> void:
	var hooks := HookRegistry.new()
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("observe"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("modify"))
	hooks.add(KIND, HookRegistry.INTERCEPT, func(ctx: Object) -> void:
		var c := ctx as Ctx
		c.cancelled = true
		c.trail.append("intercept finished"))
	hooks.add(KIND, HookRegistry.INTERCEPT - 1, _rec("first"))
	assert_eq(_trail(hooks), _strings(["first", "intercept finished"]), "modify and observe skipped")


func test_pre_cancelled_context_runs_nothing() -> void:
	var hooks := HookRegistry.new()
	hooks.add(KIND, HookRegistry.INTERCEPT, _rec("intercept"))
	var ctx := Ctx.new()
	ctx.cancelled = true
	assert_eq(_trail(hooks, ctx), _strings([]), "nothing ran")


func test_context_without_cancel_runs_everything() -> void:
	var hooks := HookRegistry.new()
	hooks.add(KIND, HookRegistry.INTERCEPT, _rec("a"))
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("b"))
	assert_eq(_trail(hooks, PlainCtx.new()), _strings(["a", "b"]), "no cancelled property")
	var calls: Array[int] = [0]
	hooks.add(&"other", HookRegistry.MODIFY, func(ctx: Object) -> void:
		calls[0] += 1
		assert_null(ctx, "a null context is passed on"))
	hooks.dispatch(&"other", null)
	assert_eq(calls[0], 1, "a null context is never cancelled")


func test_snapshot_add_during_dispatch_runs_next_time() -> void:
	var hooks := HookRegistry.new()
	var added: Array[bool] = [false]
	hooks.add(KIND, HookRegistry.MODIFY, func(ctx: Object) -> void:
		(ctx as Ctx).trail.append("adder")
		if not added[0]:
			added[0] = true
			hooks.add(KIND, HookRegistry.OBSERVE, _rec("added")))
	assert_eq(_trail(hooks), _strings(["adder"]), "not in the pass that added it")
	assert_eq(_trail(hooks), _strings(["adder", "added"]), "in the next pass")
	hooks.dispose()  # the handler captures the registry: break the cycle


func test_snapshot_remove_during_dispatch_still_runs_this_time() -> void:
	var hooks := HookRegistry.new()
	var victim: Array[int] = [0]
	hooks.add(KIND, HookRegistry.MODIFY, func(ctx: Object) -> void:
		(ctx as Ctx).trail.append("remover")
		hooks.remove(victim[0]))
	victim[0] = hooks.add(KIND, HookRegistry.OBSERVE, _rec("victim"))
	assert_eq(_trail(hooks), _strings(["remover", "victim"]), "still runs in the pass that removed it")
	assert_eq(_trail(hooks), _strings(["remover"]), "gone in the next pass")
	hooks.dispose()  # the handler captures the registry: break the cycle


func test_reentrant_dispatch_completes_both_passes() -> void:
	var hooks := HookRegistry.new()
	var depth: Array[int] = [0]
	hooks.add(KIND, HookRegistry.MODIFY, func(ctx: Object) -> void:
		var c := ctx as Ctx
		c.trail.append("outer-a" if depth[0] == 0 else "inner-a")
		if depth[0] == 0:
			depth[0] = 1
			hooks.dispatch(KIND, c)
			depth[0] = 0)
	hooks.add(KIND, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		(ctx as Ctx).trail.append("b at depth %d" % depth[0]))
	assert_eq(_trail(hooks), _strings(["outer-a", "inner-a", "b at depth 1", "b at depth 0"]), "both passes")
	hooks.dispose()  # the handler captures the registry: break the cycle


func test_dispatch_of_an_unknown_kind_is_a_noop_and_kinds_are_separate() -> void:
	var hooks := HookRegistry.new()
	hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.MODIFY, _rec("deal"))
	var ctx := Ctx.new()
	hooks.dispatch(&"nothing", ctx)
	hooks.dispatch(HookRegistry.DID_TAKE_DAMAGE, ctx)
	assert_eq(ctx.trail, _strings([]), "no handler ran")
	hooks.dispatch(HookRegistry.WILL_DEAL_DAMAGE, ctx)
	assert_eq(ctx.trail, _strings(["deal"]), "its own kind")
	assert_eq(HookRegistry.new().handler_count(KIND), 0, "empty registry")


func test_tokens_remove_one_registration_each() -> void:
	var hooks := HookRegistry.new()
	var handler := _rec("twice")
	var t1 := hooks.add(KIND, HookRegistry.MODIFY, handler)
	var t2 := hooks.add(KIND, HookRegistry.MODIFY, handler)
	var t3 := hooks.add(&"other", HookRegistry.MODIFY, handler)
	assert_true(t1 > 0 and t2 > 0 and t3 > 0, "tokens are positive")
	assert_true(t1 != t2 and t2 != t3 and t1 != t3, "tokens are unique")
	assert_eq(_trail(hooks), _strings(["twice", "twice"]), "added twice, runs twice")
	hooks.remove(t1)
	assert_eq(_trail(hooks), _strings(["twice"]), "one registration left")
	hooks.remove(t1)
	hooks.remove(9999)
	hooks.remove(0)
	assert_eq(hooks.handler_count(KIND), 1, "unknown tokens are ignored")
	hooks.remove(t2)
	assert_eq(hooks.handler_count(KIND), 0, "kind emptied")
	assert_eq(hooks.handler_count(&"other"), 1, "the other kind is untouched")


func test_remove_source_removes_every_kind_of_that_source_only() -> void:
	var hooks := HookRegistry.new()
	var ward := RefCounted.new()
	var guard := RefCounted.new()
	hooks.add(KIND, HookRegistry.INTERCEPT, _rec("ward take"), ward)
	hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _rec("ward did"), ward)
	hooks.add(KIND, HookRegistry.MODIFY, _rec("guard"), guard)
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("sourceless"))
	hooks.remove_source(null)
	assert_eq(hooks.handler_count(KIND), 3, "a null source removes nothing")
	hooks.remove_source(RefCounted.new())
	assert_eq(hooks.handler_count(KIND), 3, "an unknown source removes nothing")
	hooks.remove_source(ward)
	assert_eq(_trail(hooks), _strings(["guard", "sourceless"]), "only the ward's handlers left")
	assert_eq(hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), 0, "the ward's other kind too")


func test_remove_source_tokens_stay_dead() -> void:
	var hooks := HookRegistry.new()
	var src := RefCounted.new()
	var token := hooks.add(KIND, HookRegistry.MODIFY, _rec("a"), src)
	hooks.remove_source(src)
	var fresh := hooks.add(KIND, HookRegistry.MODIFY, _rec("b"))
	hooks.remove(token)
	assert_ne(token, fresh, "tokens are not reused")
	assert_eq(_trail(hooks), _strings(["b"]), "the old token did not remove the new handler")


func test_clear_and_dispose() -> void:
	var ordinals := Ordinals.new()
	var hooks := HookRegistry.new(ordinals.next_ordinal)
	var old := hooks.add(KIND, HookRegistry.MODIFY, _rec("a"))
	hooks.add(&"other", HookRegistry.MODIFY, _rec("b"))
	hooks.clear()
	assert_eq(hooks.handler_count(KIND) + hooks.handler_count(&"other"), 0, "cleared")
	var fresh := hooks.add(KIND, HookRegistry.MODIFY, _rec("c"))
	assert_true(fresh > old, "tokens keep counting after clear")
	hooks.dispose()
	assert_eq(hooks.handler_count(KIND), 0, "disposed")
	var calls_before := ordinals.calls
	hooks.add(KIND, HookRegistry.MODIFY, _rec("d"))
	assert_eq(ordinals.calls, calls_before, "dispose released the ordinal source")


func test_invalid_handler_is_rejected() -> void:
	var hooks := HookRegistry.new()
	expect_errors(1)
	assert_eq(hooks.add(KIND, HookRegistry.MODIFY, Callable()), 0, "no token")
	assert_eq(hooks.handler_count(KIND), 0, "nothing added")


func test_a_registration_keeps_its_handler_object_alive() -> void:
	# A Callable stores only an object id: without the registry's reference this handler object would be freed at once
	# and silently skipped.
	var hooks := HookRegistry.new()
	hooks.add(KIND, HookRegistry.MODIFY, Handler.new("temporary").handle)
	assert_eq(_trail(hooks), _strings(["temporary"]), "a method of an otherwise unreferenced object still runs")
	var handler := Handler.new("kept")
	var probe: WeakRef = weakref(handler)
	var token := hooks.add(KIND, HookRegistry.OBSERVE, handler.handle)
	handler = null
	assert_not_null(probe.get_ref(), "alive while registered")
	hooks.remove(token)
	assert_null(probe.get_ref(), "remove releases it")


func test_every_removal_releases_the_handler_object() -> void:
	var hooks := HookRegistry.new()
	var src := RefCounted.new()
	var by_source := Handler.new("by source")
	var by_clear := Handler.new("by clear")
	var by_dispose := Handler.new("by dispose")
	var probes: Array[WeakRef] = [weakref(by_source), weakref(by_clear), weakref(by_dispose)]
	hooks.add(KIND, HookRegistry.MODIFY, by_source.handle, src)
	hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, by_source.handle, src)
	by_source = null
	hooks.remove_source(src)
	assert_null(probes[0].get_ref(), "remove_source releases it")
	hooks.add(KIND, HookRegistry.MODIFY, by_clear.handle)
	by_clear = null
	hooks.clear()
	assert_null(probes[1].get_ref(), "clear releases it")
	hooks.add(KIND, HookRegistry.MODIFY, by_dispose.handle)
	by_dispose = null
	hooks.dispose()
	assert_null(probes[2].get_ref(), "dispose releases it")


func test_a_handler_removed_mid_dispatch_stays_alive_for_the_pass() -> void:
	var hooks := HookRegistry.new()
	var victim: Array[int] = [0]
	hooks.add(KIND, HookRegistry.MODIFY, func(ctx: Object) -> void:
		(ctx as Ctx).trail.append("remover")
		hooks.remove(victim[0]))
	victim[0] = hooks.add(KIND, HookRegistry.OBSERVE, Handler.new("owned only by the registry").handle)
	assert_eq(_trail(hooks), _strings(["remover", "owned only by the registry"]), "the snapshot keeps it alive")
	assert_eq(_trail(hooks), _strings(["remover"]), "gone in the next pass")
	hooks.dispose()  # the handler captures the registry: break the cycle


func test_an_ordinal_source_must_return_an_int() -> void:
	var broken := func() -> Variant: return "not an int"
	var hooks := HookRegistry.new(broken)
	expect_errors(2)
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("observe"))
	hooks.add(KIND, HookRegistry.MODIFY, _rec("modify"))
	assert_eq(_trail(hooks), _strings(["modify", "observe"]), "the local counter takes over; bands still order")


func test_handler_of_a_freed_object_is_skipped() -> void:
	# A Node is not reference-counted, so the registry cannot keep it alive: freeing it leaves a dead handler.
	var hooks := HookRegistry.new()
	var node := Node.new()
	hooks.add(KIND, HookRegistry.MODIFY, node.queue_free)
	hooks.add(KIND, HookRegistry.OBSERVE, _rec("after"))
	node.free()
	assert_eq(_trail(hooks), _strings(["after"]), "the freed handler was skipped, the next one ran")
