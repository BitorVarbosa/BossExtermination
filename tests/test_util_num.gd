extends TestCase
## Num: .NET Math.Round half-even rounding (foundation spec §9.3, Q-STAT-2) and the shared tooltip number formats
## (DECISIONS C4, P6).


func test_round_half_even_integers() -> void:
	var cases: Array = [[2.5, 2.0], [3.5, 4.0], [-2.5, -2.0], [-3.5, -4.0], [0.5, 0.0], [1.5, 2.0], [2.4, 2.0],
			[2.6, 3.0], [-2.6, -3.0], [7.0, 7.0], [0.0, 0.0]]
	for c: Array in cases:
		assert_eq(Num.round_half_even(c[0]), c[1], "round(%s)" % c[0])


func test_round_half_even_digits() -> void:
	assert_eq(Num.round_half_even(0.03125, 4), 0.0312, "binary midpoint at 4 digits")
	assert_eq(Num.round_half_even(0.03135, 4), 0.0314, "not a midpoint in binary")
	assert_eq(Num.round_half_even(12.3456, 2), 12.35, "2 digits")
	assert_eq(Num.round_half_even(1.0 / 3.0, 4), 0.3333, "1/3")
	assert_eq(Num.round_half_even(-0.125, 2), -0.12, "negative midpoint")
	# Like .NET, the value is scaled first: 1.005 * 100 is 100.49999999999999, and 2.675 * 100 rounds to exactly
	# 267.5, which then goes to the even 268.
	assert_eq(Num.round_half_even(1.005, 2), 1.0, "scaled first, below the midpoint")
	assert_eq(Num.round_half_even(2.675, 2), 2.68, "scaled first, onto the midpoint")


func test_round_half_even_limits() -> void:
	assert_eq(Num.round_half_even(1.23456789, 20), 1.23456789, "digits clamp to 15")
	assert_eq(Num.round_half_even(2.5, -3), 2.0, "negative digits clamp to 0")
	assert_eq(Num.round_half_even(1e17 + 0.5, 2), 1e17 + 0.5, "|x| >= 1e16 is unchanged")
	assert_true(is_nan(Num.round_half_even(NAN, 2)), "NaN stays NaN")
	assert_eq(Num.round_half_even(INF, 2), INF, "inf stays inf")
	assert_eq(Num.round_half_even(-INF), -INF, "-inf stays -inf")


func test_round_to_int() -> void:
	assert_eq(Num.round_to_int(2.5), 2, "2.5")
	assert_eq(Num.round_to_int(3.5), 4, "3.5")
	assert_eq(Num.round_to_int(-2.5), -2, "-2.5")
	assert_eq(Num.round_to_int(7.4), 7, "7.4")
	assert_eq(Num.round_to_int(115.0), 115, "whole")


func test_fmt() -> void:
	assert_eq(Num.fmt(10.4), "10.4", "one decimal")
	assert_eq(Num.fmt(12.0), "12", "no trailing zeros")
	assert_eq(Num.fmt(10.45), "10.4", "10.45 * 10 is the midpoint 104.5: half to even")
	assert_eq(Num.fmt(0.25), "0.2", "an exact midpoint rounds half to even")
	assert_eq(Num.fmt(0.75), "0.8", "an exact midpoint rounds half to even")
	assert_eq(Num.fmt(1234.5678, 2), "1234.57", "2 decimals")
	assert_eq(Num.fmt(-1.5), "-1.5", "negative")
	assert_eq(Num.fmt(-0.04), "0", "rounds to zero without a sign")
	assert_eq(Num.fmt(-0.0), "0", "negative zero")
	assert_eq(Num.fmt(3.0, 3), "3", "whole with decimals allowed")
	assert_eq(Num.fmt(2.5, 0), "2", "0 decimals, half to even")
	assert_eq(Num.fmt(3.5, 0), "4", "0 decimals, half to even")
	assert_eq(Num.fmt(1.23456789, 10), "1.234568", "at most 6 decimals")
	assert_eq(Num.fmt(1.5, -1), "2", "negative decimals clamp to 0")
	assert_eq(Num.fmt(100000.0), "100000", "large whole")


func test_fmt_signed() -> void:
	assert_eq(Num.fmt_signed(12.0, 0), "+12", "positive")
	assert_eq(Num.fmt_signed(-1.5), "-1.5", "negative")
	assert_eq(Num.fmt_signed(0.0), "+0", "zero")
	assert_eq(Num.fmt_signed(-0.04), "+0", "rounds to zero")
	assert_eq(Num.fmt_signed(0.06), "+0.1", "rounds up")
	assert_eq(Num.fmt_signed(3.0), "+3", "whole")


func test_fmt_pct() -> void:
	assert_eq(Num.fmt_pct(0.4), "40%", "40 %")
	assert_eq(Num.fmt_pct(0.125, 1), "12.5%", "one decimal")
	assert_eq(Num.fmt_pct(0.07), "7%", "0.07 * 100 is 7.000000000000001")
	assert_eq(Num.fmt_pct(1.0), "100%", "100 %")
	assert_eq(Num.fmt_pct(-0.25), "-25%", "negative")
	assert_eq(Num.fmt_pct(0.0), "0%", "zero")


func test_fmt_int_and_fmt_float_short() -> void:
	assert_eq(Num.fmt_int(12.4), "12", "12.4")
	assert_eq(Num.fmt_int(12.5), "12", "half to even")
	assert_eq(Num.fmt_int(13.5), "14", "half to even")
	assert_eq(Num.fmt_int(-2.5), "-2", "negative")
	assert_eq(Num.fmt_int(7), "7", "an int argument")
	assert_eq(Num.fmt_float_short(0.25), "0.25", "two decimals")
	assert_eq(Num.fmt_float_short(1.5), "1.5", "one decimal")
	assert_eq(Num.fmt_float_short(3.0), "3", "whole")
	assert_eq(Num.fmt_float_short(1.006), "1.01", "rounded to two decimals")
	assert_eq(Num.fmt_float_short(2.0 / 3.0, 3), "0.667", "custom decimals")
