class_name Experience
extends RefCounted
## Grants XP to the run's working profile (ARCHITECTURE §7.3, §7.10; combat_stats spec §2.36, §3.12): base x the run
## multiplier (ProgressionConfig.random_multiplier) rounded half to even, then the LevelCurve's level-up
## loop with skill points per level. Every source (kills, chests, descending, leaving) goes through [method grant];
## each level gained records LEVEL_UP (the view draws "Level N!" from it, UI_DESIGN 4.22) and a progress log line, and
## a grant emits [signal changed] and RunSession.profile_changed.
##
## Fixes against Unity (README E18): XP no longer piles up at the level cap (it stays 0 there, so the bar can say MAX),
## and a level-up has feedback. Levels grant skill points and, since milestone 17, the class's growth (DECISIONS AT18:
## its Max Health and Max Mana of one level, healed as much, HeroRules.apply_level_growth); no skills. The hero's race
## multiplies its gains (AT17). The XP gained and the levels feed RunTracker.record_xp.
##
## BE phase B2 (GDD §6.5-6.7, §18.4): BE's mode, [method for_hero], grants to a HeroState instead of DD's profile. The
## same [method grant] order holds (GDD §6.6, binding): the source's base XP (its own factors applied by the caller or
## the ENTITY_DYING rules, HuntRewards), × [member multiplier] (WorldConfig.hunt_xp_rate, × 1.1 with the Hunter's
## Gamble: [method hunt_multiplier], set once by the session at creation), rounded half to even once; then the level-up
## loop on the state's curve up to its cap (LevelUp: growth, points, abilities), each level recording LEVEL_UP and its
## line ("You reach level 4. (Vitality +1, Strength +1) You learned Charge!"); XP past the cap is dropped. No race
## bonus in BE. DD's run keeps the profile mode unchanged.

## Emitted after a grant changed the profile's XP, level or points.
signal changed

## Proposed: the log tone of XP and level-up lines (UI_DESIGN 8.5 rule 7; ARCHITECTURE §16): VisualEvent's.
const TONE_PROGRESS := VisualEvent.TONE_PROGRESS
## BE phase B2 (GDD §6.6): the Hunter's Gamble's XP factor, applied after the hunt XP rate.
const GAMBLE_FACTOR := 1.1

## Proposed: XP multiplier of this run, set once at run creation.
var multiplier: float = 1.0
## BE phase B2: the hero's progression BE's mode grants to; null in DD's run (the profile mode).
var hero_state: HeroState
## BE phase B2: where BE's mode records LEVEL_UP and its log lines (the session's recorder); null records nothing.
var recorder: VisualRecorder
## BE phase B2: the run tracker BE's mode feeds (record_xp); may be null.
var tracker: RunTracker

var _run: RunSession


## Proposed: creates the XP service of [param run]. When the run already knows its content, the multiplier is
## taken from ProgressionConfig.random_multiplier at once; the run may still set it.
func _init(run: RunSession = null) -> void:
	_run = run
	if run != null and run.game != null and run.game.progression != null:
		multiplier = run.game.progression.random_multiplier


## BE phase B2: the XP service of BE's hunt, granting to [param state] with the run multiplier [param rate]
## ([method hunt_multiplier]) and recording on [param events]. The session creates it once and keeps it.
static func for_hero(state: HeroState, rate: float = 1.0, events: VisualRecorder = null) -> Experience:
	var service := Experience.new()
	service.hero_state = state
	service.multiplier = rate
	service.recorder = events
	return service


## BE phase B2 (GDD §6.6, §18.6): the run multiplier of a hunt on [param config]: its hunt XP rate (0.8 Standard, 0.7
## Expert), × [constant GAMBLE_FACTOR] on a Random hunt ([param gamble]); 1 without a config.
static func hunt_multiplier(config: WorldConfig, gamble: bool = false) -> float:
	var rate := config.hunt_xp_rate if config != null else 1.0
	return rate * (GAMBLE_FACTOR if gamble else 1.0)


## Proposed parameters: grants [param amount] base XP (x [member multiplier]) and returns the XP actually added (0
## when [param amount] <= 0, at the level cap, or without a profile and a level curve). XP beyond the cap is dropped.
## (BE phase A3 removed DD's share of every grant for the guild members, GU10.)
func grant(amount: int) -> int:
	if hero_state != null:
		return _grant_state(amount)
	return _grant_hero(amount)


# BE phase B2: [method grant] on the hero state: the gain, then the level-up loop (LevelUp.apply, a LEVEL_UP and its
# line per level), the cap's drop, the tracker and the signals.
func _grant_state(amount: int) -> int:
	var gained := gain_for(amount)
	if gained <= 0:
		return 0
	var state := hero_state
	state.xp += gained
	var levels := 0
	while state.level < state.level_cap and state.curve != null:
		var needed := state.curve.xp_for_next(state.level)
		if state.xp < needed:
			break
		state.xp -= maxi(0, needed)
		var result := LevelUp.apply(state, state.level + 1)
		levels += 1
		var hero_id := state.hero.id if state.hero != null else 0
		_emit(VisualEvent.level_up(state.level, hero_id))
		_emit(VisualEvent.log_line(LevelUp.line(result), TONE_PROGRESS))
	var added := gained
	if state.level >= state.level_cap and state.xp > 0:
		added -= state.xp
		state.xp = 0
	if tracker != null:
		tracker.record_xp(added, levels)
	state.notify()
	changed.emit()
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
	if hero_state != null:
		# BE phase B2 (GDD §6.6): × the hunt multiplier, rounded half to even once; nothing at the cap.
		if amount <= 0 or hero_state.is_max_level():
			return 0
		return maxi(0, Num.round_to_int(float(amount) * maxf(0.0, multiplier)))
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
	if hero_state != null:
		return _added_on_state(gained)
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
	if hero_state != null:
		return hero_state.xp_for_next()
	var curve := _curve()
	if curve == null or _run.profile == null:
		return 0
	return curve.xp_for_next(_run.profile.level)


## Proposed: true when the profile is at the level cap (the XP bar shows MAX LEVEL).
func is_max_level() -> bool:
	if hero_state != null:
		return hero_state.is_max_level()
	var curve := _curve()
	return curve != null and _run.profile != null and _run.profile.level >= curve.max_level


## Proposed: drops the run (the service and the run reference each other; RunSession.dispose() calls it).
func dispose() -> void:
	_run = null
	hero_state = null
	recorder = null
	tracker = null


# BE phase B2: [method added_for] on the hero state: [param gained] minus what the cap would drop.
func _added_on_state(gained: int) -> int:
	var state := hero_state
	var level := state.level
	var xp := state.xp + gained
	while level < state.level_cap and state.curve != null:
		var needed := state.curve.xp_for_next(level)
		if xp < needed:
			break
		xp -= maxi(0, needed)
		level += 1
	if level >= state.level_cap:
		return gained - maxi(0, xp)
	return gained


func _curve() -> LevelCurve:
	if _run == null or _run.game == null or _run.game.progression == null:
		return null
	return _run.game.progression.level_curve


func _emit(ev: VisualEvent) -> void:
	if hero_state != null:
		if recorder != null:
			recorder.emit(ev)
		return
	if _run.recorder != null:
		_run.recorder.emit(ev)
