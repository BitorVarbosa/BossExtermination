class_name CorruptionClock
extends RefCounted
## BE phase B7a (GDD §3 "Corruption timer", "Stages", "Warnings"; §18.5 "CorruptionClock"): the hunt's timer. Every
## accepted action is one resolved round (TurnSystem.round_index, the turns spent); the clock reads that count at the
## close of each round (§18.3 step 8) and runs §3's end checks c-e: CORRUPTED once the count reaches the maximum, a
## stage change at each exact multiple of the stage length (k = 1-5), and the warnings at 75 % and 90 % of the maximum.
## Checks a (the boss slain) and b (the hero dead) are WorldSession's and come first.
##
## The clock records its own beats (ANNOUNCE, which play even when unseen, and their log lines) on the recorder it is
## given, and returns what changed; the gameplay effects of a stage change (the WorldDirector's stage, the traders'
## restock) are WorldSession's, which applies them from the result, so no rule hangs off a signal. The world tint and
## the music layers are view concerns: they read [member stage], [member warning_level] and [member corrupted]
## (GDD §3 "Stages": tint 5 % a stage above the first, 100 % on CORRUPTED; one music layer a stage). Run state, never
## saved.

## The ANNOUNCE id of the hunt's opening banner (GDD §3 "Opening moment"): text "THE HUNT BEGINS\n{boss}\n{max} turns
## before the world is lost"; int_value bit 1 = Expert, bit 2 = the Hunter's Gamble (the banner's chips).
const HUNT_BEGINS_ID := &"hunt_begins"
## The ANNOUNCE id of a stage change (GDD §3 "Stages" 1-2): text "STAGE 3 OF 6\n{stage line}\n800 turns left";
## int_value = the new stage. The toast reads [constant STAGE_TOAST].
const STAGE_ID := &"stage_changed"
## The ANNOUNCE id of a warning (GDD §3 "Warnings"): text "THE WORLD DARKENS\n300 turns left"; int_value = the
## warning's percent (75, 90).
const WARNING_ID := &"corruption_warning"
## The ANNOUNCE id of the CORRUPTED ending (GDD §3 "End sequences"): text "THE WORLD IS CORRUPTED\n{loss line}\n
## {TOO_LATE_LINE}".
const CORRUPTED_ID := &"corrupted"
## The banner bit of an Expert hunt ([constant HUNT_BEGINS_ID]'s int_value).
const FLAG_EXPERT := 1
## The banner bit of the Hunter's Gamble.
const FLAG_GAMBLE := 2
## The opening banner's title.
const HUNT_BEGINS_TITLE := "THE HUNT BEGINS"
## The stage change's toast, "Stage 3/6: the corruption spreads. Traders restocked." (GDD §3 effect 2).
const STAGE_TOAST := "Stage %d/%d: the corruption spreads. Traders restocked."
## The warnings' banner titles, in [member warnings] order.
const WARNING_TITLES: Array[String] = ["THE WORLD DARKENS", "THE END IS NEAR"]
## The CORRUPTED headline.
const CORRUPTED_TITLE := "THE WORLD IS CORRUPTED"
## DH's line that closes the CORRUPTED headline.
const TOO_LATE_LINE := "Too late! The world is already lost."
## The default number of stages.
const STAGES := 6

## The clock's maximum (Standard 1,200; Expert 2,400): BossDef.max_turns_for(mode).
var max_turns: int = 1200
## The turns a stage lasts (Standard 200; Expert 400).
var stage_length: int = 200
## The stage count (6).
var stages: int = STAGES
## The warnings as shares of [member max_turns] (0.75, 0.9: WorldConfig.warnings).
var warnings: PackedFloat32Array = PackedFloat32Array([0.75, 0.9])
## The boss whose lines the beats speak (its stage lines, its name, its loss line); null = generic lines.
var boss: BossDef
## The current stage, 1-[member stages] (the stage of the turns spent at the last close).
var stage: int = 1
## How many warnings have fired (0, 1 after 75 %, 2 after 90 %): the bar's pulse and the 90 % vignette.
var warning_level: int = 0
## True once the clock ran out (the CORRUPTED ending).
var corrupted: bool = false


## A clock of [param p_max_turns] turns in stages of [param p_stage_length], with [param p_warnings] (shares) and
## [param p_boss]'s lines. A stage length of 0 or less splits the maximum into [constant STAGES].
static func make(p_max_turns: int, p_stage_length: int = 0, p_warnings: PackedFloat32Array = PackedFloat32Array(),
		p_boss: BossDef = null, p_stages: int = STAGES) -> CorruptionClock:
	var clock := CorruptionClock.new()
	clock.stages = maxi(1, p_stages)
	clock.max_turns = maxi(1, p_max_turns)
	@warning_ignore("integer_division")
	var split := clock.max_turns / clock.stages
	clock.stage_length = p_stage_length if p_stage_length > 0 else maxi(1, split)
	clock.warnings = p_warnings if not p_warnings.is_empty() else PackedFloat32Array([0.75, 0.9])
	clock.boss = p_boss
	return clock


## The clock of a hunt of [param p_boss] in [param mode] on [param config] (GDD §3): the boss's maximum for the mode
## (the WorldConfig's without a boss), its stage count, the maximum split into equal stages, the config's warnings.
static func for_hunt(p_boss: BossDef, mode: int, config: WorldConfig) -> CorruptionClock:
	var total := config.max_turns if config != null else 1200
	var count := STAGES
	if p_boss != null:
		total = p_boss.max_turns_for(mode)
		count = maxi(1, p_boss.stages)
	var shares := config.warnings if config != null else PackedFloat32Array([0.75, 0.9])
	@warning_ignore("integer_division")
	var length := total / count
	return make(total, length, shares, p_boss, count)


## The stage of [param turns] turns spent: 1 + floor(turns / stage length), at most [member stages] (GDD §3).
func stage_at(turns: int) -> int:
	@warning_ignore("integer_division")
	var spent_stages := maxi(0, turns) / maxi(1, stage_length)
	return clampi(1 + spent_stages, 1, stages)


## The turns left after [param turns] turns spent (never below 0).
func turns_left(turns: int) -> int:
	return maxi(0, max_turns - turns)


## The turn count of warning [param index] (0: 75 % → 900; 1: 90 % → 1,080), rounded half up; -1 for none.
func warning_turn(index: int) -> int:
	if index < 0 or index >= warnings.size():
		return -1
	return int(floor(float(max_turns) * warnings[index] + 0.5))


## GDD §3's end checks c-e at the close of the round that brought the count to [param turns] (checks a and b came
## first: WorldSession). Records on [param recorder] (may be null): CORRUPTED's ANNOUNCE and log line; a stage change's
## ANNOUNCE and log line; a warning's ANNOUNCE and log line. Returns [code]{corrupted: bool, stage: int (the new
## stage, 0 when it did not change), warning: int (the percent of the warning that fired, 0 for none)}[/code]. A
## corrupted clock changes nothing more.
func close_round(turns: int, recorder: VisualRecorder = null) -> Dictionary:
	var out := {"corrupted": false, "stage": 0, "warning": 0}
	if corrupted:
		return out
	if turns >= max_turns:
		corrupted = true
		out["corrupted"] = true
		_emit(recorder, VisualEvent.announce(CORRUPTED_ID, corrupted_text()))
		_emit(recorder, VisualEvent.log_line(TOO_LATE_LINE, VisualEvent.TONE_DANGER))
		return out
	var next := stage_at(turns)
	if next != stage and turns > 0 and turns % stage_length == 0:
		stage = next
		out["stage"] = next
		var banner := VisualEvent.announce(STAGE_ID, stage_banner(next, turns))
		banner.int_value = next
		_emit(recorder, banner)
		_emit(recorder, VisualEvent.log_line(stage_log(next, turns), VisualEvent.TONE_DANGER))
	for i: int in warnings.size():
		if i < warning_level or turns != warning_turn(i):
			continue
		warning_level = i + 1
		var percent := int(round(warnings[i] * 100.0))
		out["warning"] = percent
		var warn := VisualEvent.announce(WARNING_ID, warning_banner(i, turns))
		warn.int_value = percent
		_emit(recorder, warn)
		_emit(recorder, VisualEvent.log_line(warning_log(turns), VisualEvent.TONE_DANGER))
	return out


## The opening banner's text (GDD §3): "THE HUNT BEGINS", the boss's full name, "1,200 turns before the world is lost".
func opening_banner() -> String:
	return "%s\n%s\n%s turns before the world is lost" % [HUNT_BEGINS_TITLE, boss_name(), count_text(max_turns)]


## The opening log line (GDD §3): "{arrival line} {max} turns remain." ("... 1,200 turns remain.").
func opening_log() -> String:
	var arrival := boss.arrival_line if boss != null else ""
	var tail := "%s turns remain." % count_text(max_turns)
	return tail if arrival.is_empty() else "%s %s" % [arrival, tail]


## A stage change's banner: "STAGE 3 OF 6", the boss's stage line k, "800 turns left".
func stage_banner(next: int, turns: int) -> String:
	return "STAGE %d OF %d\n%s\n%s turns left" % [next, stages, stage_line(next), count_text(turns_left(turns))]


## A stage change's log line: "{stage line} (stage 3/6): 800 turns left.".
func stage_log(next: int, turns: int) -> String:
	return "%s (stage %d/%d): %s turns left." % [stage_line(next), next, stages, count_text(turns_left(turns))]


## The boss's stage line [param k] (1-based: the change to stage k shows line k); a plain line without one.
func stage_line(k: int) -> String:
	if boss != null and k >= 1 and k <= boss.stage_lines.size():
		return boss.stage_lines[k - 1]
	return "The corruption spreads."


## Warning [param index]'s banner: its title and "300 turns left".
func warning_banner(index: int, turns: int) -> String:
	var title := WARNING_TITLES[mini(index, WARNING_TITLES.size() - 1)]
	return "%s\n%s turns left" % [title, count_text(turns_left(turns))]


## A warning's log line: "Only 300 turns remain before Morvath claims the world.".
func warning_log(turns: int) -> String:
	var who := boss.display_name if boss != null and not boss.display_name.is_empty() else "the corruption"
	return "Only %s turns remain before %s claims the world." % [count_text(turns_left(turns)), who]


## The CORRUPTED banner: "THE WORLD IS CORRUPTED", the boss's loss line, [constant TOO_LATE_LINE].
func corrupted_text() -> String:
	var loss := boss.loss_line if boss != null else ""
	return "%s\n%s\n%s" % [CORRUPTED_TITLE, loss, TOO_LATE_LINE]


## The boss's full name ("Morvath, the Lich King"), or "the boss" without one.
func boss_name() -> String:
	if boss == null:
		return "the boss"
	return boss.full_name()


## [param n] with thousands separators: 1200 → "1,200" (GDD §3's texts).
static func count_text(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out


static func _emit(recorder: VisualRecorder, ev: VisualEvent) -> void:
	if recorder != null:
		recorder.emit(ev)
