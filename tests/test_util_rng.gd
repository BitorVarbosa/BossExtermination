extends TestCase
## SeededRng, SeedService and Weighted (foundation spec §3.3, §3.4, §8.2 items 1-7; DECISIONS G29, T4). The golden
## values are algorithm-level (exact uint32 math), so they hold for the port although it keeps no bit parity with
## Unity; they were checked against an independent re-implementation. Pick goldens come from the same reference.

const SEED_FIRST_U32_IS_1 := 4071982377  # its first next_u32() is 1, so its first next_float() is exactly 0.0
const SEED_FIRST_U32_IS_MAX := 1584200935  # its first next_u32() is 0xFFFFFFFF: the largest next_float()


# A simple weighted entry for Weighted.weights_of / pick_entry.
class Entry extends Resource:
	var weight: float = 1.0
	var label: String = ""

	func _init(w: float = 1.0, text: String = "") -> void:
		weight = w
		label = text


func _u32s(rng: SeededRng, count: int) -> Array[int]:
	var out: Array[int] = []
	for _i in count:
		out.append(rng.next_u32())
	return out


func _ints(rng: SeededRng, lo: int, hi: int, count: int) -> Array[int]:
	var out: Array[int] = []
	for _i in count:
		out.append(rng.next_int(lo, hi))
	return out


func _picks(rng: SeededRng, weights: PackedFloat64Array, count: int) -> Array[int]:
	var out: Array[int] = []
	for _i in count:
		out.append(rng.pick_weighted(weights))
	return out


func _assert_ints(actual: Array[int], expected: Array[int], message: String) -> void:
	assert_eq(actual.size(), expected.size(), message + " (size)")
	for i in mini(actual.size(), expected.size()):
		assert_eq(actual[i], expected[i], "%s [%d]" % [message, i])


# --- xorshift32 ---------------------------------------------------------------------------------------------------

func test_golden_sequence_seed_12345() -> void:
	_assert_ints(_u32s(SeededRng.new(12345), 10), [3336926330, 1697253807, 2816511904, 1955480042, 718842323,
			3283620450, 4285686168, 3680911160, 2359762552, 2188185676], "seed 12345")


func test_golden_sequence_seed_0_uses_the_substitute_state() -> void:
	var rng := SeededRng.new(0)
	assert_eq(rng.get_state(), SeededRng.ZERO_SEED_STATE, "zero seed state")
	_assert_ints(_u32s(rng, 5), [1359758873, 3761132862, 2075758394, 25405621, 3862129951], "seed 0")
	# Only the low 32 bits count: 2^32 is a zero seed too.
	assert_eq(SeededRng.new(1 << 32).get_state(), SeededRng.ZERO_SEED_STATE, "2^32 is a zero seed")


func test_golden_sequence_seed_1() -> void:
	_assert_ints(_u32s(SeededRng.new(1), 5), [270369, 67634689, 2647435461, 307599695, 2398689233], "seed 1")


func test_negative_seed_uses_its_two_complement_bits() -> void:
	assert_eq(SeededRng.new(-1).get_state(), 0xFFFFFFFF, "state of -1")
	_assert_ints(_u32s(SeededRng.new(-1), 3), [253983, 4228382207, 1958451267], "seed -1")


func test_same_seed_produces_same_sequence() -> void:
	var a := SeededRng.new(12345)
	var b := SeededRng.new(12345)
	for i in 64:
		assert_eq(a.next_u32(), b.next_u32(), "draw %d" % i)


func test_outputs_stay_uint32_and_never_reach_zero_state() -> void:
	var rng := SeededRng.new(987654321)
	for i in 2000:
		var u := rng.next_u32()
		assert_true(u > 0 and u <= SeededRng.MASK32, "draw %d out of uint32: %d" % [i, u])


# --- next_float ---------------------------------------------------------------------------------------------------

func test_next_float_golden_values() -> void:
	var rng := SeedService.new(999).stream(SeedService.GENERATION)
	assert_eq(rng.next_float(), 0.07373398542404175, "float 1")
	assert_eq(rng.next_float(), 0.6434288024902344, "float 2")
	assert_eq(rng.next_float(), 0.7870405316352844, "float 3")


func test_next_float_is_the_top_24_bits() -> void:
	var a := SeededRng.new(4242)
	var b := SeededRng.new(4242)
	for i in 10000:
		var f := a.next_float()
		var expected := float(b.next_u32() >> 8) / 16777216.0
		if f != expected or f < 0.0 or f >= 1.0:
			fail("draw %d: %s, expected %s in [0, 1)" % [i, f, expected])
			return


func test_next_float_extremes() -> void:
	assert_eq(SeededRng.new(SEED_FIRST_U32_IS_1).next_float(), 0.0, "u32 1 gives 0.0")
	assert_eq(SeededRng.new(SEED_FIRST_U32_IS_MAX).next_float(), 1.0 - 1.0 / 16777216.0, "u32 max gives 1 - 2^-24")


# --- next_int ---------------------------------------------------------------------------------------------------

func test_next_int_golden_values() -> void:
	_assert_ints(_ints(SeedService.new(999).stream("generation"), 0, 10, 8), [4, 6, 5, 1, 0, 2, 8, 0], "0..10")
	_assert_ints(_ints(SeedService.new(20261022).stream("combat"), 1, 7, 8), [6, 4, 2, 3, 4, 6, 1, 5], "1..7")


func test_next_int_negative_and_full_int32_ranges() -> void:
	_assert_ints(_ints(SeededRng.new(12345), -5, 5, 8), [-5, 2, -1, -3, -2, -5, 3, -5], "-5..5")
	var full := _ints(SeededRng.new(12345), -2147483648, 2147483647, 4)
	_assert_ints(full, [1189442682, -450229841, 669028256, -192003606], "full int32 range")


func test_next_int_empty_range_draws_nothing() -> void:
	var rng := SeededRng.new(12345)
	var before := rng.get_state()
	assert_eq(rng.next_int(5, 5), 5, "empty range returns min")
	assert_eq(rng.next_int(7, 3), 7, "reversed range returns min")
	assert_eq(rng.get_state(), before, "no draw consumed")
	assert_eq(rng.next_u32(), 3336926330, "the next draw is still the first one")


# --- chance -----------------------------------------------------------------------------------------------------

func test_chance_certain_outcomes_draw_nothing() -> void:
	var rng := SeededRng.new(12345)
	var before := rng.get_state()
	assert_false(rng.chance(0.0), "chance(0)")
	assert_false(rng.chance(-0.5), "chance(-0.5)")
	assert_true(rng.chance(1.0), "chance(1)")
	assert_true(rng.chance(3.0), "chance(3)")
	assert_eq(rng.get_state(), before, "no draw consumed")


func test_chance_compares_next_float() -> void:
	var rng := SeededRng.new(12345)
	var results: Array[bool] = []
	for _i in 8:
		results.append(rng.chance(0.5))
	var expected: Array[bool] = [false, true, false, true, true, false, false, false]
	assert_eq(results, expected, "chance(0.5) goldens")
	var a := SeededRng.new(777)
	var b := SeededRng.new(777)
	for i in 500:
		var p := float(i % 10) / 10.0 + 0.05
		assert_eq(a.chance(p), b.next_float() < p, "draw %d" % i)


func test_chance_nan_draws_once_and_fails() -> void:
	var rng := SeededRng.new(12345)
	assert_false(rng.chance(NAN), "NaN is false")
	assert_eq(rng.next_u32(), 1697253807, "NaN consumed exactly one draw")


# --- SeedService ------------------------------------------------------------------------------------------------

func test_stream_hash_golden_table() -> void:
	var cases: Array = [
		[999, "generation", 1906857768], [999, "combat", 3148962602], [42, "generation", 1011215983],
		[0, "", 84696351], [-1, "loot", 2491680392], [12345, "spawn", 1892196107],
		[20261022, "generation:0", 281337705], [20261022, "generation:1", 264560086],
		[20261022, "spawn:0", 3939431334], [20261022, "biome", 856636351], [20261022, "combat", 1198996021],
		[20261022, "biome.f0.r1", 3526964976], [20261022, "loot:0", 1938581105],
		[20261022, "biome.f1.r3", 3729140971],
	]
	for c: Array in cases:
		assert_eq(SeedService.stream_hash(c[0], c[1]), c[2], "hash(%d, \"%s\")" % [c[0], c[1]])


func test_stream_hash_uses_utf16_code_units() -> void:
	assert_eq(SeedService.stream_hash(7, String.chr(0xE9)), 3362744605, "a BMP character is one unit")
	assert_eq(SeedService.stream_hash(7, String.chr(0x1F600)), 1345546579, "an emoji is two surrogate units")


func test_streams_are_fresh_reproducible_and_independent() -> void:
	var s1 := SeedService.new(999)
	var s2 := SeedService.new(999)
	var g1 := s1.stream(SeedService.GENERATION).next_u32()
	assert_eq(g1, s2.stream(SeedService.GENERATION).next_u32(), "same seed and stream reproduce")
	assert_eq(g1, 316685134, "golden first generation draw")
	assert_ne(g1, s1.stream(SeedService.COMBAT).next_u32(), "combat differs from generation")
	assert_eq(s1.stream(SeedService.GENERATION).next_u32(), g1, "every call starts a fresh stream")
	_assert_ints(_u32s(s1.stream("generation"), 3), [316685134, 2763505866, 3380313405], "generation draws")


func test_floor_and_room_stream_names() -> void:
	assert_eq(SeedService.floor_stream_name(SeedService.GENERATION, 0), "generation:0", "generation name")
	assert_eq(SeedService.floor_stream_name(SeedService.SPAWN, 3), "spawn:3", "spawn name")
	assert_eq(SeedService.floor_stream_name(SeedService.LOOT, 1), "loot:1", "loot name")
	assert_eq(SeedService.room_biome_name(0, 1), "biome.f0.r1", "room biome name")
	assert_eq(SeedService.room_biome_name(2, 14), "biome.f2.r14", "room biome name, two digits")
	assert_eq([SeedService.GENERATION, SeedService.SPAWN, SeedService.BIOME, SeedService.COMBAT, SeedService.LOOT],
			["generation", "spawn", "biome", "combat", "loot"], "stream ids")


func test_floor_streams_hash_their_full_names() -> void:
	var seeds := SeedService.new(20261022)
	assert_eq(seeds.run_seed, 20261022, "run seed kept")
	assert_eq(seeds.floor_stream(SeedService.GENERATION, 0).get_state(), 281337705, "generation:0")
	assert_eq(seeds.floor_stream(SeedService.GENERATION, 1).get_state(), 264560086, "generation:1")
	assert_eq(seeds.floor_stream(SeedService.SPAWN, 0).get_state(), 3939431334, "spawn:0")
	assert_eq(seeds.floor_stream(SeedService.LOOT, 0).get_state(), 1938581105, "loot:0")
	assert_eq(seeds.room_biome_stream(0, 1).get_state(), 3526964976, "biome.f0.r1")
	assert_eq(seeds.stream(SeedService.BIOME).get_state(), 856636351, "biome")
	assert_eq(seeds.stream(SeedService.COMBAT).get_state(), 1198996021, "combat")


# --- pick_weighted and Weighted ---------------------------------------------------------------------------------

func test_pick_weighted_golden_values() -> void:
	_assert_ints(_picks(SeededRng.new(12345), PackedFloat64Array([1.0, 0.0, 3.0]), 10),
			[2, 2, 2, 2, 0, 2, 2, 2, 2, 2], "1, 0, 3")
	_assert_ints(_picks(SeededRng.new(999), PackedFloat64Array([2.0, 5.0, 1.0, 0.5]), 10),
			[0, 1, 1, 1, 2, 0, 1, 2, 1, 2], "2, 5, 1, 0.5")
	_assert_ints(_picks(SeededRng.new(42), PackedFloat64Array([-1.0, 1.0, NAN, 2.0]), 10),
			[1, 3, 1, 3, 3, 3, 3, 3, 3, 1], "negative and NaN weights count as 0")


func test_pick_weighted_zero_total_is_uniform_with_one_draw() -> void:
	_assert_ints(_picks(SeededRng.new(12345), PackedFloat64Array([0.0, 0.0, 0.0]), 10),
			[2, 0, 1, 2, 2, 0, 0, 2, 1, 1], "all zero")
	var a := SeededRng.new(777)
	var b := SeededRng.new(777)
	for i in 50:
		assert_eq(a.pick_weighted(PackedFloat64Array([0.0, -2.0, 0.0, 0.0])), b.next_int(0, 4), "pick %d" % i)


func test_pick_weighted_strict_comparison_skips_zero_weights() -> void:
	# Roll exactly 0: Unity's `roll -= w; if roll <= 0` returned the zero-weight first entry (README H4).
	assert_eq(SeededRng.new(SEED_FIRST_U32_IS_1).pick_weighted(PackedFloat64Array([0.0, 1.0])), 1, "roll 0")
	# The largest roll still lands on the last positive weight.
	assert_eq(SeededRng.new(SEED_FIRST_U32_IS_MAX).pick_weighted(PackedFloat64Array([1.0, 0.0])), 0, "max roll")
	assert_eq(SeededRng.new(SEED_FIRST_U32_IS_MAX).pick_weighted(PackedFloat64Array([1.0, 1.0, 0.0])), 1,
			"max roll, trailing zero")
	var rng := SeededRng.new(31337)
	var weights := PackedFloat64Array([0.0, 1.0, 0.0, 2.0, 0.0])
	var counts: Array[int] = [0, 0, 0, 0, 0]
	for _i in 3000:
		counts[rng.pick_weighted(weights)] += 1
	assert_eq(counts[0] + counts[2] + counts[4], 0, "zero weights never win")
	assert_true(counts[3] > counts[1], "the heavier entry wins more often: %s" % [counts])


func test_pick_weighted_draws_once_and_empty_draws_nothing() -> void:
	var rng := SeededRng.new(55)
	var twin := SeededRng.new(55)
	assert_eq(rng.pick_weighted(PackedFloat64Array()), -1, "empty")
	assert_eq(rng.get_state(), twin.get_state(), "empty draws nothing")
	rng.pick_weighted(PackedFloat64Array([1.0, 2.0, 3.0]))
	twin.next_u32()
	assert_eq(rng.get_state(), twin.get_state(), "one draw per pick")
	rng.pick_weighted(PackedFloat64Array([5.0]))
	twin.next_u32()
	assert_eq(rng.get_state(), twin.get_state(), "a single entry still draws once")


func test_weighted_pick_delegates_to_the_stream() -> void:
	var a := SeededRng.new(2024)
	var b := SeededRng.new(2024)
	var weights := PackedFloat64Array([3.0, 0.0, 1.0, 6.0])
	for i in 100:
		assert_eq(Weighted.pick(a, weights), b.pick_weighted(weights), "pick %d" % i)
	assert_eq(Weighted.pick(a, PackedFloat64Array()), -1, "empty")
	expect_errors(1)
	assert_eq(Weighted.pick(null, weights), -1, "no stream")


func test_weights_of_and_pick_entry() -> void:
	var heavy := Entry.new(6.0, "heavy")
	var light := Entry.new(2.0, "light")
	var entries: Array = [light, null, Entry.new(0.0, "never"), heavy]
	var weights := Weighted.weights_of(entries)
	assert_eq(weights, PackedFloat64Array([2.0, 0.0, 0.0, 6.0]), "weights in order, null = 0")
	var a := SeededRng.new(9)
	var b := SeededRng.new(9)
	for i in 200:
		var picked := Weighted.pick_entry(a, entries)
		assert_true(picked == entries[b.pick_weighted(weights)], "entry %d" % i)
		assert_true(picked == heavy or picked == light, "entry %d is weighted" % i)
	var before := a.get_state()
	assert_null(Weighted.pick_entry(a, []), "empty list")
	assert_eq(a.get_state(), before, "empty list draws nothing")
	expect_errors(1)
	assert_null(Weighted.pick_entry(null, entries), "no stream: a programmer error")


func test_weights_of_reads_the_real_entry_types() -> void:
	var spawn := SpawnEntry.new()
	spawn.weight = 2.5
	var biome := BiomeEntry.new()
	biome.weight = 0.5
	var structure := StructureEntry.new()
	structure.weight = 3.0
	assert_eq(Weighted.weights_of([spawn, biome, structure]), PackedFloat64Array([2.5, 0.5, 3.0]), "weights")


func test_weights_of_rejects_an_entry_without_weight() -> void:
	expect_errors(1)
	assert_eq(Weighted.weights_of([RefCounted.new(), Entry.new(4.0)]), PackedFloat64Array([0.0, 4.0]), "weights")
