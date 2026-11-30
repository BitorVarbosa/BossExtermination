class_name PayrollQuote
extends RefCounted
## What a run's payroll costs (DECISIONS GU11, GU12; ARCHITECTURE §20.5): the wages of the members that come, the
## bench pay of everyone else, the treasury and the shortfall, with one line per roster member. Payroll.quote makes
## one; Payroll.pay makes one and applies it.

## The wages of the members that come.
var wages: int = 0
## The bench pay of everyone else on the roster (wounded members included).
var bench: int = 0
## [member wages] + [member bench].
var total: int = 0
## The treasury the quote was made against.
var treasury: int = 0
## How much the treasury lacks for [member total] (0 when it fits).
var short: int = 0
## What the payday actually pays: [member total] for a payable party; for a solo run short of gold, the bench pay it
## could pay in full (GU12).
var paid: int = 0
## One per roster member, in roster order: [code]{"uid": String, "name": String, "level": int, "comes": bool,
## "amount": int (wage or bench pay), "paid": int, "owed": bool, "wounded": bool}[/code].
var lines: Array[Dictionary] = []
## "" when the payday can go ahead, else the player-facing reason (nothing is paid).
var reason: String = ""
## The uids of the party, in slot order.
var party: PackedStringArray = PackedStringArray()
## The uids of the members that leave at this payday, owed for the limit (GU13, phase 2): they are not in [member lines]
## and draw no bench pay; the payday lets them go first.
var leaving: PackedStringArray = PackedStringArray()


## True when the payday can go ahead.
func is_payable() -> bool:
	return reason.is_empty()


## The members that come, as "Brannoc 40, Maelis 34" (roster order); "" for a solo run.
func wage_names() -> String:
	return _names(true)


## The members on bench pay, as "Pip 5, Grusk 5"; "" when nobody stays home.
func bench_names() -> String:
	return _names(false)


func _names(coming: bool) -> String:
	var parts := PackedStringArray()
	for line: Dictionary in lines:
		if bool(line["comes"]) == coming:
			parts.append("%s %d" % [line["name"], int(line["amount"])])
	return ", ".join(parts)
