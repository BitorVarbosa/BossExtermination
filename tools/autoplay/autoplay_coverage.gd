class_name AutoplayCoverage
extends RefCounted
## What the quick gate must have played through each door of the presentation (M17 integration; UI_DESIGN 6.2 and
## Appendix B 11: "use every action of 6.2 once, first without the mouse, then without the keyboard"). Each row of 6.2
## names the tallies (AutoplayReport.count) that prove its keyboard path and its mouse path were played; the gate sums
## the tallies of every run and fails when a row has none for a door, or when a door hit a gap (a path it could not
## play) other than the two 6.2 leaves without a mouse path. Never instantiated.
##
## A row's tallies are alternatives (any one counts), except in [constant EVERY_WAY], where each way must be played:
## the three wait keys, the Wait slot, its menu and the own cell's menu, and every way to travel.

## The rows: [6.2 action, keyboard tallies, mouse tallies]; an empty list is a door 6.2 gives no path ("—"), not
## checked (Run and the danger map have no mouse path; Deposit all no key; the log scrolls only with the wheel).
const ROWS: Array = [
	["Move", ["keys:step"], ["mouse:step"]],
	["Walk continuously", ["keys:hold_walk"], ["mouse:travel_click", "mouse:minimap_travel", "mouse:map_travel"]],
	["Run", ["keys:run"], []],
	["Attack (melee)", ["keys:melee", "keys:look_attack"], ["mouse:melee", "mouse:travel_attack"]],
	["Interact", ["keys:interact"], ["mouse:interact"]],
	["Pick up", ["keys:pickup"], ["mouse:pickup"]],
	["Drink, read, apply", ["keys:verb_quaff", "keys:verb_read", "keys:verb_apply", "keys:verb_again"],
		["mouse:use", "mouse:use_at"]],
	["Use from the bag", ["keys:bag_enter"], ["mouse:bag_double_click"]],
	["Equip", ["keys:equip"], ["mouse:equip"]],
	["Unequip", ["keys:unequip"], ["mouse:unequip"]],
	["Drop", ["keys:drop"], ["mouse:drop"]],
	["Split", ["keys:bag_split"], ["mouse:bag_split"]],
	["Move, merge, swap", ["keys:bag_carry"], ["mouse:bag_drag"]],
	["Sort", ["keys:bag_sort"], ["mouse:bag_sort"]],
	["Stash transfer", ["keys:stash_deposit", "keys:stash_withdraw"], ["mouse:stash_deposit", "mouse:stash_withdraw"]],
	["Deposit all", [], ["mouse:deposit_all"]],
	["Cast from the hotbar", ["keys:digit"], ["mouse:hotbar"]],
	["Cast from the Skills tab", ["keys:skills_enter"], ["mouse:skills_row"]],
	["Put on or remove from the hotbar", ["keys:hotbar_binding"], ["mouse:hotbar_binding"]],
	["Wait", ["keys:wait"], ["mouse:wait_slot", "mouse:slot_menu_wait", "mouse:menu_wait"]],
	["Rest", ["keys:rest"], ["mouse:rest"]],
	["Go down", ["keys:descend", "keys:descend_far"], ["mouse:descend", "mouse:descend_far"]],
	["Leave", ["keys:leave", "keys:leave_far"], ["mouse:leave", "mouse:leave_far"]],
	["Aim", ["keys:aim_key"], ["mouse:aim_click"]],
	["Cycle the targets", ["keys:tab_target"], ["mouse:wheel_cycle"]],
	["Confirm the wheel's aim", [], ["mouse:wheel_click_confirm", "mouse:wheel_quick_cast"]],
	["Quick cast", ["keys:quick_cast"], ["mouse:quick_cast", "mouse:wheel_quick_cast"]],
	["Look", ["keys:look"], ["mouse:hover"]],
	["Look at the nearest enemy", ["keys:tab_look"], ["mouse:row_look"]],
	["Inspect", ["keys:inspect"], ["mouse:inspect"]],
	["Travel", ["keys:look_travel", "keys:map_travel"], ["mouse:travel_click", "mouse:minimap_travel",
		"mouse:map_travel"]],
	["Danger map", ["keys:danger"], []],
	["Allocate attributes", ["keys:allocate"], ["mouse:allocate"]],
	["Bag / Stats / Skills", ["keys:window_bag", "keys:window_stats", "keys:window_skills"],
		["mouse:window_bag", "mouse:window_stats", "mouse:window_skills"]],
	["Map", ["keys:map"], ["mouse:map"]],
	["Messages", ["keys:messages"], ["mouse:messages"]],
	["Help", ["keys:help"], ["mouse:help"]],
	["Menu", ["keys:escape_menu"], ["mouse:escape_menu"]],
	["Abandon (the escape menu)", ["keys:abandon"], ["mouse:abandon"]],
	["Scroll the log", [], ["mouse:log_wheel"]],
]
## The rows whose every listed tally must be non-zero (each way of the action played), not just one.
const EVERY_WAY: Array[String] = ["Wait", "Travel", "Bag / Stats / Skills"]
## The keyboard's wait keys, each counted as "keys:wait_key_<n>" (n: the key's index among the "wait" action's
## events), all required once the "wait" action has more than one key.
const WAIT_KEY_TALLY := "keys:wait_key_%d"
## The gaps 6.2 itself makes: no mouse path for Run and the danger map (played by the api door instead).
const DESIGN_GAPS: Array[String] = ["mouse: run", "mouse: danger_map"]


## The rows of [constant ROWS] that [param totals] (tally kind -> count, every run summed) does not cover, as
## "<action> (<door>: <tallies>)" lines; empty when every row is covered by both doors.
static func missing(totals: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Array in ROWS:
		var action: String = row[0]
		for door in 2:
			var kinds: Array = row[1 + door]
			if kinds.is_empty():
				continue
			var every := EVERY_WAY.has(action)
			var played := PackedStringArray()
			var unplayed := PackedStringArray()
			for kind: String in kinds:
				if int(totals.get(StringName(kind), 0)) > 0:
					played.append(kind)
				else:
					unplayed.append(kind)
			if played.is_empty() or (every and not unplayed.is_empty()):
				out.append("%s (%s: %s)" % [action, "keys" if door == 0 else "mouse",
					", ".join(unplayed if every else PackedStringArray(kinds))])
	var keys := wait_key_count()
	if keys > 1:
		var unpressed := PackedStringArray()
		for i in keys:
			if int(totals.get(StringName(WAIT_KEY_TALLY % i), 0)) <= 0:
				unpressed.append(WAIT_KEY_TALLY % i)
		if not unpressed.is_empty():
			out.append("Wait (keys: %s)" % ", ".join(unpressed))
	return out


## The gaps of [param gaps] (AutoplayReport.gaps keys, every run merged) that 6.2 does not make: a keyboard or mouse
## path the gate could not play.
static func unexpected_gaps(gaps: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var keys: Array = gaps.keys()
	keys.sort()
	for key: String in keys:
		if not DESIGN_GAPS.has(key):
			out.append(key)
	return out


## How many keys the InputMap's "wait" action has (6.2: `.`, Numpad 5, Space).
static func wait_key_count() -> int:
	return AutoplayKeys.key_events(&"wait").size()
