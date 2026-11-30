class_name Num
extends RefCounted
## Number helpers shared by the simulation and the UI: .NET's half-even rounding, which stats and the level curve rely
## on (foundation spec §9.3, Q-STAT-2; combat_stats spec §3.11), and the number formats of tooltips, sheets and popups
## (DECISIONS C4, P6), so every screen writes "10.4", "+12" and "40%" the same way. Never instantiated.
##
## Every formatter rounds with [method round_half_even] first and only then prints, so the text never depends on the
## platform's printf tie rule, and a negative value that rounds to zero prints "0", never "-0".

# Exact powers of ten for 0..15 digits (pow() could differ in the last bit between platforms).
const _POW10: Array[float] = [
	1.0, 10.0, 100.0, 1000.0, 10000.0, 100000.0, 1000000.0, 10000000.0, 100000000.0, 1000000000.0,
	10000000000.0, 100000000000.0, 1000000000000.0, 10000000000000.0, 100000000000000.0, 1000000000000000.0,
]
# Values at or beyond this magnitude are returned unchanged (.NET Math.Round's limit).
const _ROUND_LIMIT := 1e16
# The most decimals a formatter prints.
const _MAX_FORMAT_DECIMALS := 6


## [param x] rounded half to even at [param digits] decimals, like .NET Math.Round(double, int): 2.5 gives 2, 3.5
## gives 4, -2.5 gives -2, and 0.03125 at 4 digits gives 0.0312. [param digits] is clamped to 0..15; a value with
## |x| >= 1e16, NaN or an infinity is returned unchanged. As in .NET, the value is scaled by 10^digits before the
## integer rounding, so 1.005 at 2 digits gives 1.0 (1.005 * 100 is 100.49999999999999).
static func round_half_even(x: float, digits: int = 0) -> float:
	if is_nan(x) or absf(x) >= _ROUND_LIMIT:
		return x
	var scale := _POW10[clampi(digits, 0, _POW10.size() - 1)]
	var scaled := x * scale
	var whole := floorf(scaled)
	var rest := scaled - whole
	if rest > 0.5 or (rest == 0.5 and fmod(whole, 2.0) != 0.0):
		whole += 1.0
	return whole / scale


## Proposed: [param x] rounded half to even to an int (XP rewards and multipliers, combat_stats spec §3.11).
static func round_to_int(x: float) -> int:
	return int(round_half_even(x))


## Proposed: [param x] with at most [param max_decimals] decimals (clamped to 0..6), rounded half to even, and no
## trailing zeros ("10.4", "12"; Unity's "0.#"). NaN prints "nan" and the infinities "inf" / "-inf".
static func fmt(x: float, max_decimals: int = 1) -> String:
	var decimals := clampi(max_decimals, 0, _MAX_FORMAT_DECIMALS)
	var r := round_half_even(x, decimals)
	if r == 0.0:
		r = 0.0  # drops the sign of a negative zero
	var text := String.num(r, decimals)
	# String.num keeps one zero after the point ("12.0"): drop every trailing zero, then a bare point.
	if text.contains("."):
		text = text.rstrip("0").trim_suffix(".")
	return text


## Proposed: like [method fmt] with an explicit sign ("+12", "-1.5"); zero, and anything that rounds to zero, is "+0".
static func fmt_signed(x: float, max_decimals: int = 1) -> String:
	var text := fmt(x, max_decimals)
	if text.begins_with("-") or text == "nan":
		return text
	return "+" + text


## Proposed: a fraction as a percentage ("40%" for 0.4), with at most [param max_decimals] decimals.
static func fmt_pct(fraction: float, max_decimals: int = 0) -> String:
	return fmt(fraction * 100.0, max_decimals) + "%"


## Proposed: [param x] as a whole number, rounded half to even ("12" for 12.4, "14" for 13.5): damage, gold, counts.
static func fmt_int(x: float) -> String:
	return fmt(x, 0)


## Proposed: the compact float of tooltips and sheets: at most [param max_decimals] decimals (two by default) and no
## trailing zeros ("0.25", "1.5", "3").
static func fmt_float_short(x: float, max_decimals: int = 2) -> String:
	return fmt(x, max_decimals)
