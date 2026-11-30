class_name SkillPoints
extends RefCounted
## Spends and refunds the player's attribute points (combat_stats spec §2.39, §3.14). Allocation is free (DECISIONS
## G20): it adds points to the profile's five attributes (Strength, Dexterity, Intellect, Willpower, Vitality:
## DECISIONS AT3) and to the live stats' base values, which matter for damage and the derived stats (G7, AT2, AT4). A
## respec refunds them all and is refused with nothing to refund (G4). An allocation is all or nothing (the Stats tab
## applies its pending points in one call, README E19) and is checked first; reasons are short player-facing texts.
## Every change emits [signal changed] and RunSession.profile_changed.

## Emitted after an allocation or a respec changed the profile.
signal changed

## Proposed: the attribute keys of an allocation, in display order (changed by DECISIONS AT3: five attributes).
const ATTRIBUTES: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]

var _run: RunSession


## Proposed: creates the attribute-point service of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Proposed: unspent points of the working profile.
func available() -> int:
	return _profile().skill_points if _profile() != null else 0


## Proposed: "" when [param alloc] can be applied as a whole (known keys, counts >= 0, enough points), else a reason.
func check(alloc: Dictionary) -> String:
	var profile := _profile()
	if profile == null:
		return "There is no character to train."
	for key: Variant in alloc:
		if not (key is StringName or key is String) or not ATTRIBUTES.has(StringName(str(key))):
			return "Unknown attribute: %s." % str(key)
		var count: Variant = alloc[key]
		if not (count is int):
			return "Points come in whole numbers."
		if int(count) < 0:
			return "Points can't be taken back: drink a Respec Potion."
	var total := 0
	for attribute: StringName in ATTRIBUTES:
		total += _count_in(alloc, attribute)
	if total <= 0:
		return "Choose at least one point to spend."
	if total > profile.skill_points:
		return "Not enough points: %d needed, you have %d." % [total, profile.skill_points]
	return ""


## Proposed: applies [param alloc] ([code]{&"strength": n, &"dexterity": n, ...}[/code], the five keys, all or
## nothing) to the profile and the player's stats; "" or a reason. RunSession.allocate_points calls it.
func allocate(alloc: Dictionary) -> String:
	var reason := check(alloc)
	if not reason.is_empty():
		return reason
	var profile := _profile()
	var spent := 0
	for attribute: StringName in ATTRIBUTES:
		var count := _count_in(alloc, attribute)
		if count <= 0:
			continue
		_set_allocated(attribute, allocated(attribute) + count)
		var live := _stat_of(attribute)
		if live != null:
			live.base_value += count
		spent += count
	profile.skill_points -= spent
	_notify()
	return ""


## Proposed: points a respec would refund (the sum of the five allocations).
func refundable() -> int:
	var total := 0
	for attribute: StringName in ATTRIBUTES:
		total += allocated(attribute)
	return total


## Proposed: "" when a respec can run, else the refusal ("Nothing to refund.", UI_DESIGN 6.12); UseItemAction
## validates the Respec Potion with it (G4).
func check_respec() -> String:
	if refundable() <= 0:
		return "Nothing to refund."
	return ""


## Proposed: refunds every allocated point and returns the refund (0 = nothing to refund, nothing changes; the reason
## is [method check_respec]).
func respec() -> int:
	var refund := refundable()
	if refund <= 0:
		return 0
	for attribute: StringName in ATTRIBUTES:
		var amount := allocated(attribute)
		if amount <= 0:
			continue
		var live := _stat_of(attribute)
		if live != null:
			live.base_value -= amount
		_set_allocated(attribute, 0)
	_profile().skill_points += refund
	_notify()
	return refund


## Proposed: the points allocated to [param attribute] (one of [constant ATTRIBUTES]; 0 for anything else).
func allocated(attribute: StringName) -> int:
	var profile := _profile()
	if profile == null:
		return 0
	match attribute:
		&"strength":
			return profile.strength
		&"dexterity":
			return profile.dexterity
		&"intellect":
			return profile.intellect
		&"willpower":
			return profile.willpower
		&"vitality":
			return profile.vitality
	return 0


## Proposed: drops the run (the service and the run reference each other; RunSession.dispose() calls it).
func dispose() -> void:
	_run = null


## Proposed: the StatDef an attribute key feeds ([member GameConfig.stat_strength]...), or null.
func stat_def(attribute: StringName) -> StatDef:
	if _run == null or _run.game == null:
		return null
	match attribute:
		&"strength":
			return _run.game.stat_strength
		&"dexterity":
			return _run.game.stat_dexterity
		&"intellect":
			return _run.game.stat_intellect
		&"willpower":
			return _run.game.stat_willpower
		&"vitality":
			return _run.game.stat_vitality
	return null


func _set_allocated(attribute: StringName, amount: int) -> void:
	var profile := _profile()
	match attribute:
		&"strength":
			profile.strength = amount
		&"dexterity":
			profile.dexterity = amount
		&"intellect":
			profile.intellect = amount
		&"willpower":
			profile.willpower = amount
		&"vitality":
			profile.vitality = amount


# The player's live stat of [param attribute], or null (no player, no stats or no stat role).
func _stat_of(attribute: StringName) -> Stat:
	var def := stat_def(attribute)
	if def == null or _run.player == null or _run.player.stats == null:
		return null
	return _run.player.stats.stat(def)


# The count of [param attribute] in [param alloc], with String or StringName keys (check() validated them).
static func _count_in(alloc: Dictionary, attribute: StringName) -> int:
	if alloc.has(attribute):
		return int(alloc[attribute])
	var text := String(attribute)
	if alloc.has(text):
		return int(alloc[text])
	return 0


func _profile() -> PlayerProfile:
	return _run.profile if _run != null else null


func _notify() -> void:
	changed.emit()
	if _run != null:
		_run.profile_changed.emit()
