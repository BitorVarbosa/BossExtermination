class_name SkillPoints
extends RefCounted
## Spends and refunds the player's attribute points (combat_stats spec §2.39, §3.14). Allocation is free (DECISIONS
## G20): it adds points to the profile's five attributes (Strength, Dexterity, Intellect, Willpower, Vitality:
## DECISIONS AT3) and to the live stats' base values, which matter for damage and the derived stats (G7, AT2, AT4). A
## respec refunds them all and is refused with nothing to refund (G4). An allocation is all or nothing (the Stats tab
## applies its pending points in one call, README E19) and is checked first; reasons are short player-facing texts.
## Every change emits [signal changed] and RunSession.profile_changed.
##
## BE phase B2 (GDD §6.8, §18.4 "SkillPoints on HeroState"): BE's mode, [method for_hero], keeps the points on a
## HeroState (its unspent and allocated points) and the hero's stats instead of DD's profile, and adds the auto-assign
## switch ([method set_auto]: turning it on spends every unspent point at once by the focus, catch-up included) and
## BE's respec (the Respec Potion, GDD §6.8: refused with "Nothing to refund." or, while auto-assign is on and the
## points already follow the focus, "Your points already follow your focus."; with auto on the refund is re-spent at
## once by the focus, with auto off it is banked). DD's run keeps the profile mode unchanged.

## Emitted after an allocation or a respec changed the profile.
signal changed

## Proposed: the attribute keys of an allocation, in display order (changed by DECISIONS AT3: five attributes).
const ATTRIBUTES: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]
## BE phase B2 (GDD §6.8): the respec refusal while auto-assign is on and the points already follow the focus.
const FOLLOWS_FOCUS_REASON := "Your points already follow your focus."
## The respec refusal with nothing allocated.
const NOTHING_REASON := "Nothing to refund."

## BE phase B2: the hero state BE's mode keeps the points on; null in DD's run (the profile mode).
var hero_state: HeroState

var _run: RunSession


## Proposed: creates the attribute-point service of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## BE phase B2: the attribute-point service of BE's hunt over [param state] (its hero's stats get the points).
static func for_hero(state: HeroState) -> SkillPoints:
	var service := SkillPoints.new()
	service.hero_state = state
	return service


## Proposed: unspent points of the working profile.
func available() -> int:
	if hero_state != null:
		return hero_state.unspent
	return _profile().skill_points if _profile() != null else 0


## Proposed: "" when [param alloc] can be applied as a whole (known keys, counts >= 0, enough points), else a reason.
func check(alloc: Dictionary) -> String:
	if hero_state == null and _profile() == null:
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
	if total > available():
		return "Not enough points: %d needed, you have %d." % [total, available()]
	return ""


## Proposed: applies [param alloc] ([code]{&"strength": n, &"dexterity": n, ...}[/code], the five keys, all or
## nothing) to the profile and the player's stats; "" or a reason. RunSession.allocate_points calls it.
func allocate(alloc: Dictionary) -> String:
	var reason := check(alloc)
	if not reason.is_empty():
		return reason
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
	if hero_state != null:
		hero_state.unspent -= spent
	else:
		_profile().skill_points -= spent
	_notify()
	return ""


## Proposed: points a respec would refund (the sum of the five allocations).
func refundable() -> int:
	var total := 0
	for attribute: StringName in ATTRIBUTES:
		total += allocated(attribute)
	return total


## Proposed: "" when a respec can run, else the refusal ("Nothing to refund.", UI_DESIGN 6.12); UseItemAction
## validates the Respec Potion with it (G4). BE phase B2 (GDD §6.8): also "Your points already follow your focus."
## while auto-assign is on and a re-spend would give back the same points.
func check_respec() -> String:
	if refundable() <= 0:
		return NOTHING_REASON
	if hero_state != null and hero_state.auto_allocate:
		var rebuilt := {}
		PointAllocator.spend(rebuilt, hero_state.focus, refundable())
		var same := true
		for attribute: StringName in ATTRIBUTES:
			if int(rebuilt.get(attribute, 0)) != allocated(attribute):
				same = false
				break
		if same:
			return FOLLOWS_FOCUS_REASON
	return ""


## Proposed: refunds every allocated point and returns the refund (0 = nothing to refund, nothing changes; the reason
## is [method check_respec]). BE phase B2: with auto-assign on, the refund is spent again at once by the focus.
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
	if hero_state != null:
		hero_state.unspent += refund
		if hero_state.auto_allocate:
			LevelUp.spend_unspent(hero_state)
	else:
		_profile().skill_points += refund
	_notify()
	return refund


## BE phase B2 (GDD §6.8): turns auto-assign on or off (free). Turning it on spends every unspent point at once by the
## focus (catch-up: the starved attributes first); returns the attributes spent, in order (empty when nothing was
## banked, when it was already on, or in DD's run).
func set_auto(on: bool) -> Array[StringName]:
	var spent: Array[StringName] = []
	if hero_state == null or hero_state.auto_allocate == on:
		return spent
	hero_state.auto_allocate = on
	if on:
		spent = LevelUp.spend_unspent(hero_state)
	_notify()
	return spent


## Proposed: the points allocated to [param attribute] (one of [constant ATTRIBUTES]; 0 for anything else).
func allocated(attribute: StringName) -> int:
	if hero_state != null:
		return hero_state.allocated_of(attribute)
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
	hero_state = null


## Proposed: the StatDef an attribute key feeds ([member GameConfig.stat_strength]...), or null.
func stat_def(attribute: StringName) -> StatDef:
	if hero_state != null:
		return HeroBuilder.attribute_stat(hero_state.game, attribute)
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
	if hero_state != null:
		hero_state.allocated[attribute] = amount
		return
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
	var hero: Entity = null
	if hero_state != null:
		hero = hero_state.hero
	elif _run != null:
		hero = _run.player
	if def == null or hero == null or hero.stats == null:
		return null
	return hero.stats.stat(def)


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
	if hero_state != null:
		hero_state.notify()
	if _run != null:
		_run.profile_changed.emit()
