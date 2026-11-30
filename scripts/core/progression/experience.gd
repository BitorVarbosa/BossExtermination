class_name Experience
extends RefCounted
## Grants XP to the run's working profile (ARCHITECTURE §7.3, §7.10; combat_stats spec §2.36, §3.12): base x the run
## multiplier (ProgressionConfig.multiplier_for, DECISIONS S6) rounded half to even, then the LevelCurve's level-up
## loop with skill points per level. Every source (kills, chests, descending, leaving) goes through [method grant];
## each level gained records LEVEL_UP (the view draws "Level N!" from it, UI_DESIGN 4.22) and a progress log line, and
## a grant emits [signal changed] and RunSession.profile_changed.
##
## Fixes against Unity (README E18): XP no longer piles up at the level cap (it stays 0 there, so the bar can say MAX),
## and a level-up has feedback. Levels grant skill points and, since milestone 17, the class's growth (DECISIONS AT18:
## its Max Health and Max Mana of one level, healed as much, HeroRules.apply_level_growth); no skills. The hero's race
## multiplies its gains (AT17). The XP gained and the levels feed RunTracker.record_xp.

## Emitted after a grant changed the profile's XP, level or points.
signal changed

## Proposed: the log tone of XP and level-up lines (UI_DESIGN 8.5 rule 7; ARCHITECTURE §16): VisualEvent's.
const TONE_PROGRESS := VisualEvent.TONE_PROGRESS

## Proposed: XP multiplier of this run (online daily x10, offline daily x1, random x1), set once at run creation.
var multiplier: float = 1.0

var _run: RunSession


## Proposed: creates the XP service of [param run]. When the run already knows its content and selection, the
## multiplier is taken from ProgressionConfig.multiplier_for(kind, from_network) at once; the run may still set it.
func _init(run: RunSession = null) -> void:
	_run = run
	if run != null and run.selection != null and run.game != null and run.game.progression != null:
		multiplier = run.game.progression.multiplier_for(run.selection.kind, run.selection.from_network)


## Proposed parameters: grants [param amount] base XP (x [member multiplier]) and returns the XP actually added (0
## when [param amount] <= 0, at the level cap, or without a profile and a level curve). XP beyond the cap is dropped.
## Proposed addition (DECISIONS GU10): every grant also goes to the run's living guild members (Party.grant_xp, by
## the same curve and multiplier, whatever the hero's level), after the hero's own level-ups.
func grant(amount: int) -> int:
	var added := _grant_hero(amount)
	if _run != null and _run.party != null and not _run.party.is_empty():
		_run.party.grant_xp(amount, multiplier)
	return added


# The hero's part of [method grant].
func _grant_hero(amount: int) -> int:
	var gained := gain_for(amount)
	if gained <= 0:
		return 0
	var profile := _run.profile
	var curve := _curve()
	var points_per_level := maxi(0, _run.game.progression.skill_points_per_level)
	profile.xp += gained
	var levels := 0
	while profile.level < curve.max_level:
		var needed := curve.xp_for_next(profile.level)
		if profile.xp < needed:
			break
		profile.xp -= maxi(0, needed)
		profile.level += 1
		profile.skill_points += points_per_level
		levels += 1
		# DECISIONS LV4: the hero's entity keeps its progression's level (the level gap reads it).
		if _run.player != null:
			_run.player.level = profile.level
		# DECISIONS AT18: the class's growth of one level, at once (PlayerBuilder recomputes it at the next build).
		HeroRules.apply_level_growth(_run.player, PlayerBuilder.class_of(_run.game, profile), _run.game)
		var player_id := _run.player.id if _run.player != null else 0
		_emit(VisualEvent.level_up(profile.level, player_id))
		_emit(VisualEvent.log_line(CombatText.level_line(profile.level, points_per_level), TONE_PROGRESS))
	var added := gained
	if profile.level >= curve.max_level and profile.xp > 0:
		added -= profile.xp
		profile.xp = 0
	if _run.tracker != null:
		_run.tracker.record_xp(added, levels)
	changed.emit()
	_run.profile_changed.emit()
	return added


## Proposed: the XP a [method grant] of [param amount] would add before the level cap trims it: amount x
## [member multiplier] rounded half to even (Unity's RoundToInt: 15 x 1.5 gives 22), then the hero's race bonus
## (DECISIONS AT17: x (1 + xp_bonus), rounded half to even, HeroRules.xp_after_race; a Human's 10 XP gives 11); 0 when
## [param amount] <= 0, at the level cap, or without a profile and a level curve. The kill line shows it ("(+80 XP)").
func gain_for(amount: int) -> int:
	if amount <= 0 or _run == null or _run.profile == null or _curve() == null:
		return 0
	if _run.profile.level >= _curve().max_level:
		return 0
	var gained := maxi(0, Num.round_to_int(float(amount) * maxf(0.0, multiplier)))
	return HeroRules.xp_after_race(gained, PlayerBuilder.race_of(_run.game, _run.profile))


## Proposed: the XP a [method grant] of [param amount] would add now: [method gain_for] minus what the level cap drops
## (only a grant that reaches the cap loses any). Pure. The kill line and its "+N XP" popup show it, so they never
## claim XP that does not count.
func added_for(amount: int) -> int:
	var gained := gain_for(amount)
	if gained <= 0:
		return 0
	var curve := _curve()
	var level := _run.profile.level
	var xp := _run.profile.xp + gained
	while level < curve.max_level:
		var needed := curve.xp_for_next(level)
		if xp < needed:
			break
		xp -= maxi(0, needed)
		level += 1
	if level >= curve.max_level:
		return gained - maxi(0, xp)
	return gained


## Proposed: XP the profile's current level needs in total (LevelCurve.xp_for_next of its level); the profile's xp
## counts toward it (the HUD's XP bar). 0 without a profile and a curve.
func xp_for_next() -> int:
	var curve := _curve()
	if curve == null or _run.profile == null:
		return 0
	return curve.xp_for_next(_run.profile.level)


## Proposed: true when the profile is at the level cap (the XP bar shows MAX LEVEL).
func is_max_level() -> bool:
	var curve := _curve()
	return curve != null and _run.profile != null and _run.profile.level >= curve.max_level


## Proposed: drops the run (the service and the run reference each other; RunSession.dispose() calls it).
func dispose() -> void:
	_run = null


func _curve() -> LevelCurve:
	if _run == null or _run.game == null or _run.game.progression == null:
		return null
	return _run.game.progression.level_curve


func _emit(ev: VisualEvent) -> void:
	if _run.recorder != null:
		_run.recorder.emit(ev)
