extends TestCase
## Stat and StatModifier: the Kryzarel model (foundation spec §3.1 golden table, §3.2, §8.2 items 8-12), Unity's
## CharacterStatTests, and the port's fixes (README J1, E8: an observable base value, guards, a batch that always
## ends, a clamping round_digits).

const FLAT := Enums.StatModType.FLAT
const PERCENT_ADD := Enums.StatModType.PERCENT_ADD
const PERCENT_MULT := Enums.StatModType.PERCENT_MULT


# Counts a stat's change notifications.
class Counter extends RefCounted:
	var count: int = 0

	func on_changed() -> void:
		count += 1


func _watch(stat: Stat) -> Counter:
	var counter := Counter.new()
	stat.changed.connect(counter.on_changed)
	return counter


func _mod(amount: float, mod_type: Enums.StatModType, order: int = -1, src: Object = null) -> StatModifier:
	var m := StatModifier.new(amount, mod_type, src)
	if order >= 0:
		m.order = order
	return m


func _stat(base: float, mods: Array[StatModifier]) -> Stat:
	var stat := Stat.new(base)
	for m in mods:
		stat.add_modifier(m)
	return stat


# --- Unity's CharacterStatTests ---------------------------------------------------------------------------------

func test_ordering_flat_then_percent_add_summed_then_percent_mult() -> void:
	var stat := Stat.new(100.0)
	stat.add_modifier(StatModifier.new(10.0, FLAT))  # 110
	stat.add_modifier(StatModifier.new(0.1, PERCENT_ADD))  # +0.1
	stat.add_modifier(StatModifier.new(0.1, PERCENT_ADD))  # summed 0.2: 110 * 1.2 = 132
	stat.add_modifier(StatModifier.new(0.5, PERCENT_MULT))  # 132 * 1.5 = 198
	assert_near(stat.value, 198.0, 0.001)
	assert_eq(stat.value, 198.0, "exactly 198 after rounding")


func test_batch_fires_change_once() -> void:
	var stat := Stat.new(10.0)
	var counter := _watch(stat)
	stat.batch(func() -> void:
		stat.add_modifier(StatModifier.new(1.0, FLAT))
		stat.add_modifier(StatModifier.new(2.0, FLAT))
		stat.add_modifier(StatModifier.new(3.0, FLAT)))
	assert_eq(counter.count, 1, "one notification")
	assert_near(stat.value, 16.0, 0.001)


func test_remove_all_from_source_removes_only_that_source() -> void:
	var stat := Stat.new(0.0)
	var source := RefCounted.new()
	stat.add_modifier(StatModifier.new(5.0, FLAT, source))
	stat.add_modifier(StatModifier.new(7.0, FLAT))  # no source
	assert_near(stat.value, 12.0, 0.001)
	assert_true(stat.remove_all_from_source(source), "removed")
	assert_near(stat.value, 7.0, 0.001)


# --- the golden table of foundation spec §3.1 -------------------------------------------------------------------

func test_golden_percent_mult_compounds() -> void:
	var stat := _stat(10.0, [_mod(0.15, PERCENT_ADD), _mod(0.1, PERCENT_MULT), _mod(0.1, PERCENT_MULT)])
	assert_eq(stat.value, 13.915, "10 x 1.15 x 1.1 x 1.1")


func test_golden_custom_order_folds_left_to_right() -> void:
	assert_eq(_stat(10.0, [_mod(0.5, PERCENT_ADD, 200), _mod(5.0, FLAT, 250)]).value, 20.0, "flat after percent")
	assert_eq(_stat(10.0, [_mod(0.5, PERCENT_ADD), _mod(5.0, FLAT)]).value, 22.5, "default orders")


func test_golden_percent_add_groups_are_adjacent_runs() -> void:
	var split := _stat(100.0, [_mod(0.1, PERCENT_ADD, 200), _mod(0.5, PERCENT_MULT, 200), _mod(0.1, PERCENT_ADD, 200)])
	assert_eq(split.value, 181.5, "a mult between two adds splits the group")
	var grouped := _stat(100.0, [_mod(0.1, PERCENT_ADD), _mod(0.5, PERCENT_MULT), _mod(0.1, PERCENT_ADD)])
	assert_eq(grouped.value, 180.0, "default orders keep the adds together")


func test_golden_rounding_rows() -> void:
	assert_eq(Stat.new(1.0 / 3.0).value, 0.3333, "1/3")
	assert_eq(Stat.new(0.03125).value, 0.0312, "a midpoint rounds half to even")
	var three := _stat(12.0, [_mod(0.1, PERCENT_ADD), _mod(0.1, PERCENT_ADD), _mod(0.1, PERCENT_ADD)])
	assert_eq(three.value, 15.6, "12 x 1.3")
	assert_eq(_stat(1.0, [_mod(-1.0, PERCENT_MULT)]).value, 0.0, "x 0")
	assert_eq(_stat(5.0, [_mod(-0.5, PERCENT_ADD), _mod(-0.6, PERCENT_ADD)]).value, -0.5, "no clamp")


func test_golden_round_digits_zero_is_half_even() -> void:
	var bases: Array[float] = [2.5, 3.5, -2.5, 0.5, 1.5]
	var expected: Array[float] = [2.0, 4.0, -2.0, 0.0, 2.0]
	for i in bases.size():
		assert_eq(Stat.new(bases[i], 0).value, expected[i], "base %s" % bases[i])


# --- ordering ---------------------------------------------------------------------------------------------------

func test_equal_orders_keep_insertion_order() -> void:
	var first := _mod(0.1, PERCENT_ADD, 200)
	var second := _mod(0.5, PERCENT_MULT, 200)
	var third := _mod(0.1, PERCENT_ADD, 200)
	var stat := _stat(100.0, [first, second, third])
	var order: Array[StatModifier] = [first, second, third]
	assert_eq(stat.modifiers(), order, "insertion order within an order")
	var late := _mod(1.0, FLAT)
	stat.add_modifier(late)
	assert_true(stat.modifiers()[0] == late, "a lower order sorts first")


func test_modifiers_returns_a_copy() -> void:
	var stat := _stat(1.0, [_mod(1.0, FLAT)])
	var copy := stat.modifiers()
	copy.clear()
	assert_eq(stat.modifiers().size(), 1, "the stat keeps its modifiers")
	assert_eq(stat.value, 2.0, "value unchanged")


func test_modifier_defaults() -> void:
	var src := RefCounted.new()
	var m := StatModifier.new(0.25, PERCENT_MULT, src)
	assert_eq(m.value, 0.25, "value")
	assert_eq(m.type, PERCENT_MULT, "type")
	assert_eq(m.order, 300, "the order is the type's value")
	assert_true(m.source == src, "source")
	var plain := StatModifier.new()
	assert_eq(plain.type, FLAT, "default type")
	assert_eq(plain.order, 100, "default order")
	assert_null(plain.source, "no source")


func test_order_follows_the_type_until_set() -> void:
	# ARCHITECTURE §5.3: order = type unless set, also when the type is set after construction.
	var m := StatModifier.new()
	m.type = PERCENT_MULT
	assert_eq(m.order, 300, "a type set after construction moves the order with it")
	m.order = 150
	m.type = PERCENT_ADD
	assert_eq(m.order, 150, "an explicit order sticks")
	# A multiplier configured after construction still folds after the flats: (10 + 5) x 1.5, not 10 x 1.5 + 5.
	var late := StatModifier.new(0.5)
	late.type = PERCENT_MULT
	assert_eq(_stat(10.0, [late, _mod(5.0, FLAT)]).value, 22.5, "fold order")


# --- notifications --------------------------------------------------------------------------------------------

func test_add_notifies_even_without_a_value_change() -> void:
	var stat := Stat.new(3.0)
	var counter := _watch(stat)
	stat.add_modifier(_mod(0.0, FLAT))
	assert_eq(counter.count, 1, "flat 0 still notifies")
	assert_eq(stat.value, 3.0, "value")


func test_remove_notifies_only_when_something_was_removed() -> void:
	var stat := Stat.new(10.0)
	var kept := _mod(5.0, FLAT)
	var twin := _mod(5.0, FLAT)
	stat.add_modifier(kept)
	stat.add_modifier(twin)
	var counter := _watch(stat)
	assert_false(stat.remove_modifier(_mod(5.0, FLAT)), "an equal but distinct modifier is not present")
	assert_eq(counter.count, 0, "no notification for an absent modifier")
	assert_true(stat.remove_modifier(twin), "removed by identity")
	assert_eq(counter.count, 1, "one notification")
	assert_eq(stat.value, 15.0, "the other copy stays")
	assert_true(stat.modifiers()[0] == kept, "kept modifier")
	assert_false(stat.remove_modifier(twin), "already removed")
	assert_eq(counter.count, 1, "still one notification")


func test_remove_by_source_compares_identity_and_notifies_once() -> void:
	var stat := Stat.new(0.0)
	var a := RefCounted.new()
	var b := RefCounted.new()
	stat.add_modifier(_mod(1.0, FLAT, -1, a))
	stat.add_modifier(_mod(2.0, FLAT, -1, b))
	stat.add_modifier(_mod(0.5, PERCENT_ADD, -1, a))
	var counter := _watch(stat)
	assert_true(stat.remove_all_from_source(a), "removed")
	assert_eq(counter.count, 1, "one notification for two removals")
	assert_eq(stat.value, 2.0, "only b's modifier is left")
	assert_false(stat.remove_all_from_source(a), "nothing left from a")
	assert_false(stat.remove_all_from_source(RefCounted.new()), "an unknown source")
	assert_eq(counter.count, 1, "no notification without a removal")


func test_remove_by_null_source_removes_nothing() -> void:
	var stat := _stat(1.0, [_mod(4.0, FLAT)])
	var counter := _watch(stat)
	assert_false(stat.remove_all_from_source(null), "null source")
	assert_eq(stat.value, 5.0, "the source-less modifier stays")
	assert_eq(counter.count, 0, "no notification")


func test_null_modifier_is_ignored() -> void:
	var stat := Stat.new(2.0)
	var counter := _watch(stat)
	stat.add_modifier(null)
	assert_false(stat.remove_modifier(null), "remove null")
	assert_eq(counter.count, 0, "no notification")
	assert_eq(stat.value, 2.0, "value")
	assert_eq(stat.modifiers().size(), 0, "nothing added")


func test_base_value_setter_notifies_and_refreshes() -> void:
	var stat := _stat(10.0, [_mod(5.0, FLAT)])
	assert_eq(stat.value, 15.0, "initial value (cached)")
	var counter := _watch(stat)
	stat.base_value = 20.0
	assert_eq(counter.count, 1, "a base write notifies")
	assert_eq(stat.value, 25.0, "the value follows the base")
	stat.base_value = 20.0
	assert_eq(counter.count, 1, "writing the same base does not notify")
	stat.base_value += 1.0
	assert_eq(counter.count, 2, "compound assignment notifies")
	assert_eq(stat.value, 26.0, "value")


func test_value_reads_inside_a_batch_are_current() -> void:
	var stat := Stat.new(1.0)
	var counter := _watch(stat)
	var seen: Array[float] = []
	stat.batch(func() -> void:
		stat.add_modifier(_mod(1.0, FLAT))
		seen.append(stat.value)
		stat.base_value = 10.0
		seen.append(stat.value))
	var expected: Array[float] = [2.0, 11.0]
	assert_eq(seen, expected, "reads see every change at once")
	assert_eq(counter.count, 1, "the base write was deferred too")


func test_nested_batches_notify_once_at_the_outermost_end() -> void:
	var stat := Stat.new(0.0)
	var counter := _watch(stat)
	var inner_end_count: Array[int] = []
	stat.batch(func() -> void:
		stat.add_modifier(_mod(1.0, FLAT))
		stat.batch(func() -> void:
			stat.add_modifier(_mod(2.0, FLAT)))
		inner_end_count.append(counter.count)
		stat.add_modifier(_mod(3.0, FLAT)))
	var no_notification_yet: Array[int] = [0]
	assert_eq(inner_end_count, no_notification_yet, "the inner end does not notify")
	assert_eq(counter.count, 1, "one notification")
	assert_eq(stat.value, 6.0, "value")


func test_batch_without_changes_does_not_notify() -> void:
	var stat := Stat.new(4.0)
	var counter := _watch(stat)
	stat.batch(func() -> void:
		assert_eq(stat.value, 4.0, "read only"))
	assert_eq(counter.count, 0, "nothing changed")
	stat.add_modifier(_mod(1.0, FLAT))
	assert_eq(counter.count, 1, "notifications are immediate again")


func test_batch_restack_keeps_one_notification() -> void:
	# A condition restack (remove + add) on a max stat must not notify the intermediate, lower value (Q-STAT-8).
	var stat := Stat.new(20.0)
	var source := RefCounted.new()
	stat.add_modifier(_mod(5.0, FLAT, -1, source))
	var values: Array[float] = []
	var record := func() -> void: values.append(stat.value)
	stat.changed.connect(record)
	stat.batch(func() -> void:
		stat.remove_all_from_source(source)
		stat.add_modifier(_mod(10.0, FLAT, -1, source)))
	var expected: Array[float] = [30.0]
	assert_eq(values, expected, "a single notification with the final value")
	stat.changed.disconnect(record)  # the listener captures the stat: break the cycle


func test_batch_with_an_invalid_callable_still_ends() -> void:
	var stat := Stat.new(1.0)
	var counter := _watch(stat)
	expect_errors(1)
	stat.batch(Callable())
	assert_eq(counter.count, 0, "nothing changed")
	stat.add_modifier(_mod(1.0, FLAT))
	assert_eq(counter.count, 1, "the batch ended: notifications are immediate")


func test_batch_ends_when_the_callable_fails() -> void:
	var stat := Stat.new(1.0)
	var counter := _watch(stat)
	var missing: Array[int] = []
	expect_errors(1)
	stat.batch(func() -> void:
		stat.add_modifier(_mod(1.0, FLAT))
		var _broken := missing[3]  # a runtime error aborts the callable
		stat.add_modifier(_mod(100.0, FLAT)))
	assert_eq(counter.count, 1, "the change made before the failure was notified at the end of the batch")
	assert_eq(stat.value, 2.0, "the statement after the failure did not run")
	stat.add_modifier(_mod(1.0, FLAT))
	assert_eq(counter.count, 2, "the batch ended: notifications are immediate")


func test_round_digits_clamps_and_refreshes() -> void:
	var stat := Stat.new(1.0 / 3.0)
	assert_eq(stat.value, 0.3333, "4 digits")
	var counter := _watch(stat)
	stat.round_digits = 2
	assert_eq(counter.count, 1, "a new rounding notifies")
	assert_eq(stat.value, 0.33, "2 digits")
	stat.round_digits = 99
	assert_eq(stat.round_digits, 15, "clamped high")
	stat.round_digits = -3
	assert_eq(stat.round_digits, 0, "clamped low")
	assert_eq(stat.value, 0.0, "0 digits")
	assert_eq(Stat.new(2.5, 40).round_digits, 15, "the constructor clamps too")


func test_value_is_read_only() -> void:
	var stat := Stat.new(7.0)
	expect_errors(1)
	stat.value = 99.0
	assert_eq(stat.value, 7.0, "unchanged")
