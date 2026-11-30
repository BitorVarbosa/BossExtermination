class_name RunFeats
extends RefCounted
## The run's view of the hero's feats (DECISIONS AC2, AC4, AC5, AC12 to AC17; ARCHITECTURE §28.4): the feats the hero
## had at the run's start plus the ones this run earns, checked at their moment. The damage service tells it of the
## hero's attacks, the death service of kills, the item piles of finds and the run of its floors (the stairs, the
## Abyss's arrivals); a feat earned in the dungeon returns its log line, and [method finish] decides the run-end feats
## (the escapes, the bouts, what the hero keeps) and hands them to the result. Draws nothing and changes nothing in the
## run: a view without rules (a dev run, a test, no feats in the content) checks nothing.

## The log line of a feat earned in the dungeon (AC14): the feat's name and its title.
const LINE := "Feat earned: %s. New title: %s."

var _rules: FeatRules = null
# The feats the hero had at the run's start (id -> true).
var _had: Dictionary = {}
# This run's new feats, in the order they were earned (AC17).
var _new: PackedStringArray = PackedStringArray()
# The current floor: has the hero attacked on it (AC2), and was its clearing kill already checked (AC13).
var _attacked_here: bool = false
var _cleared_here: bool = false
# The floors left so far and how many of them had no hostile left (Thorough, AC13).
var _floors_left: int = 0
var _floors_cleared: int = 0
# The hero's killing blows in the round [member _kill_round] (Storm, AC12).
var _kill_round: int = -1
var _round_kills: int = 0
var _finished: bool = false


## Starts from the hero's feats [param feats] (a profile's [code]feats[/code], copied) under [param rules]; clears the
## run's marks. Null rules: an inactive view that checks nothing.
func setup(feats: Dictionary, rules: FeatRules) -> void:
	_rules = rules
	_had.clear()
	for id: String in Feats.earned(feats):
		_had[id] = true
	_new = PackedStringArray()
	_attacked_here = false
	_cleared_here = false
	_floors_left = 0
	_floors_cleared = 0
	_kill_round = -1
	_round_kills = 0
	_finished = false


## True when the view checks feats (it has rules).
func is_active() -> bool:
	return _rules != null


## The rules this view checks by (null: inactive).
func feat_rules() -> FeatRules:
	return _rules


## True when the hero had [param feat_id] at the run's start or earned it in this run.
func has(feat_id: String) -> bool:
	return _had.has(feat_id) or _new.has(feat_id)


## This run's new feats, in the order they were earned.
func earned() -> PackedStringArray:
	return _new.duplicate()


## True when the hero has attacked on the current floor (AC2).
func attacked_here() -> bool:
	return _attacked_here


## Notes a hit of [param req] from [param source] on [param victim]: an attack of the hero marks the floor (AC2).
func note_hit(run: RunSession, req: DamageRequest, source: Entity, victim: Entity) -> void:
	if _rules != null and not _attacked_here and is_attack(run, req, source, victim):
		_attacked_here = true


## Notes the kill of [param victim] by [param killer] (the killing blow's attacker, or null): Storm, a KILL feat and the
## floor's clearing (Hands Off); returns the log lines of the feats it earned.
func note_kill(run: RunSession, victim: Entity, killer: Entity) -> PackedStringArray:
	var lines := PackedStringArray()
	if _rules == null or run == null or victim == null:
		return lines
	if killer != null and killer == run.player:
		var round_index := run.turns.round_index if run.turns != null else 0
		if round_index != _kill_round:
			_kill_round = round_index
			_round_kills = 0
		_round_kills += 1
	for def: FeatDef in _rules.feats:
		if def == null or has(String(def.id)):
			continue
		match def.kind:
			Enums.FeatKind.KILLS_IN_ROUND:
				if killer != null and killer == run.player and _round_kills >= def.amount:
					lines.append(_earn(def))
			Enums.FeatKind.KILL:
				if def.enemy != null and victim.template != null and victim.template.id == def.enemy.id:
					lines.append(_earn(def))
	if not _cleared_here and hostiles_left(run, victim) == 0:
		_cleared_here = true
		if not _attacked_here:
			lines.append_array(_earn_kind(Enums.FeatKind.CLEAR_FLOOR_UNARMED))
	return lines


## Notes that the hero leaves the current floor (its stairs, or an escape): Gentle when it has not attacked on it, and
## Thorough's tally (AC13); the floor's marks are reset. Returns the log lines of the feats it earned.
func note_floor_left(run: RunSession) -> PackedStringArray:
	var lines := PackedStringArray()
	if _rules == null or run == null:
		return lines
	if not _attacked_here:
		lines.append_array(_earn_kind(Enums.FeatKind.LEAVE_FLOOR_UNARMED))
	_floors_left += 1
	if hostiles_left(run, null) == 0:
		_floors_cleared += 1
	_attacked_here = false
	_cleared_here = false
	return lines


## Notes the find of [param def] (the run's finds, BC15): Fortunate (AC16). Returns the log lines.
func note_find(def: ItemDef) -> PackedStringArray:
	var lines := PackedStringArray()
	if _rules == null or def == null:
		return lines
	for feat: FeatDef in _rules.feats:
		if feat != null and feat.kind == Enums.FeatKind.FIND_RARITY and not has(String(feat.id)) \
				and int(def.rarity) >= feat.amount:
			lines.append(_earn(feat))
	return lines


## Notes the arrival on the run's current floor: in the Abyss, Deep and Abyssal (AC4). Returns the log lines.
func note_depth(run: RunSession) -> PackedStringArray:
	var lines := PackedStringArray()
	if _rules == null or run == null or not run.is_abyss():
		return lines
	var here := run.floor_number()
	for def: FeatDef in _rules.feats:
		if def != null and def.kind == Enums.FeatKind.ABYSS_DEPTH and not has(String(def.id)) and here >= def.amount:
			lines.append(_earn(def))
	return lines


## Decides the run-end feats of [param result] (AC4: the escapes, the bouts, the profile feats) and fills its
## [code]feats[/code] (this run's new feats, AC17) and [code]title_text[/code] (AC10). Once per run.
func finish(run: RunSession, result: RunResult) -> void:
	if result == null:
		return
	if _rules != null and not _finished and run != null:
		_finished = true
		var escape := is_escape(run, result.end)
		if escape:
			note_floor_left(run)
		for def: FeatDef in _rules.feats:
			if def != null and not def.is_live() and not has(String(def.id)) and _ends_with(def, run, result, escape):
				_earn(def)
	result.feats = _new.duplicate()
	var feats: Dictionary = run.profile.feats if run != null and run.profile != null else {}
	result.title_text = Feats.title_after(feats, _new, _rules)


## True when a run ending as [param end] is an escape (AC2): a leave by the exit door from the dungeon's last floor, or
## from the rules' Abyss floor or deeper.
func is_escape(run: RunSession, end: Enums.RunEnd) -> bool:
	if run == null or (end != Enums.RunEnd.LEFT_SAVED and end != Enums.RunEnd.LEFT_UNSAVED):
		return false
	if run.is_abyss():
		var deep_enough := _rules.abyss_escape_floor if _rules != null else 1
		return run.floor_number() >= deep_enough
	return run.floor_index >= run.floor_count() - 1


## True when [param req] from [param source] on [param victim] is an attack of the hero (AC2): its attacker is the
## hero, it is no tick (damage over time or a condition's) and no reaction (a passive's), and the victim is hostile.
static func is_attack(run: RunSession, req: DamageRequest, source: Entity, victim: Entity) -> bool:
	if run == null or req == null or source == null or victim == null or source != run.player:
		return false
	if req.is_dot or req.source_condition != null or req.source_passive != null:
		return false
	return victim.is_hostile_to(source)


## The hostiles left on the run's floor (AC13): living combatants hostile to the hero, no summons, no guild members,
## [param except] left out (a victim not yet marked dead).
static func hostiles_left(run: RunSession, except: Entity) -> int:
	if run == null or run.registry == null or run.player == null:
		return 0
	var total := 0
	for e: Entity in run.registry.live():
		if e == except or not e.is_alive() or not e.is_combatant() or e.is_summon or e.is_member():
			continue
		if e.is_hostile_to(run.player):
			total += 1
	return total


# Earns [param def] (not yet had) and returns its log line.
func _earn(def: FeatDef) -> String:
	_new.append(String(def.id))
	return LINE % [def.display_name, def.title]


# Earns every feat of [param kind] not yet had; returns their log lines.
func _earn_kind(kind: Enums.FeatKind) -> PackedStringArray:
	var lines := PackedStringArray()
	for def: FeatDef in _rules.feats:
		if def != null and def.kind == kind and not has(String(def.id)):
			lines.append(_earn(def))
	return lines


# True when the run-end feat [param def] is met by [param result] (AC4, AC15, AC16).
func _ends_with(def: FeatDef, run: RunSession, result: RunResult, escape: bool) -> bool:
	match def.kind:
		Enums.FeatKind.ESCAPE:
			return escape
		Enums.FeatKind.ESCAPE_AT_HP:
			if not escape or run.player == null or not run.player.is_alive() or run.player.stats == null:
				return false
			var hp := run.player.stats.hp.current
			return hp > 0.0 and hp <= float(def.amount)
		Enums.FeatKind.ESCAPE_UNHURT:
			return escape and run.tracker != null and run.tracker.damage_taken <= 0.0
		Enums.FeatKind.ESCAPE_WITHIN:
			return escape and result.rounds <= def.amount * maxi(1, result.floors_reached)
		Enums.FeatKind.ESCAPE_WITH_PURSE:
			return escape and result.purse >= def.amount
		Enums.FeatKind.ESCAPE_WITH_PARTY:
			return escape and _party_whole(result, def.amount)
		Enums.FeatKind.CLEAR_EVERY_FLOOR:
			return escape and _floors_cleared >= maxi(1, result.floors_reached) and _floors_cleared >= _floors_left
		Enums.FeatKind.BOUT_WON:
			return result.end == Enums.RunEnd.WON and result.bout_tier >= def.amount \
					and (not def.clean_only or result.clean)
		Enums.FeatKind.BOUTS_IN_A_DAY:
			return result.end == Enums.RunEnd.WON and run.profile != null \
					and ColosseumState.won_count(run.profile, result.bout_date) >= def.amount
		Enums.FeatKind.LEVEL:
			if def.ironman_only and (run.profile == null or not run.profile.ironman):
				return false
			var kept := result.end_level if result.saved else result.start_level
			return kept >= def.amount
		Enums.FeatKind.DAILIES:
			if run.profile == null:
				return false
			var done := int(run.profile.record.get("dailies_completed", 0))
			if result.saved and result.kind == Enums.DungeonKind.DAILY:
				done += 1
			return done >= def.amount
	return false


# True when at least [param needed] members came and none fell or died (Captain, AC4).
static func _party_whole(result: RunResult, needed: int) -> bool:
	if result.members.size() < needed:
		return false
	for card: Dictionary in result.members:
		if bool(card.get("fell", false)) or bool(card.get("died", false)):
			return false
	return true
