class_name RestPlan
extends RefCounted
## BE phase D4 (GDD §4.6 "Rest rules", §15.3 feature chip): the Rest mode's numbers as the HUD shows them first: the
## estimate ("Rest until full: ≈ 24 turns"), the long-rest confirmation chip ("Rest ≈ 71 turns? Corruption 412 » 483 ·
## Shift+R again", setting Confirm long rests) and the resting chip ("Resting 12/71 · corruption +12 · any key stops").
## The fonts lack "≈": the chip writes "~71". Presentation only: the core still decides every rest round
## (RunQueries.rest_reason, rest_wanted, the resting wait's campfire heal); this file only forecasts. Never
## instantiated.
##
## The estimate is GDD §4.6's: for each pool that regenerates here and is below its maximum, (its deficit rounded up to
## whole points − its regeneration store) ÷ its gain per round, rounded up; the largest wins, capped at 100. Mana /
## Energy gains Mana Regen ÷ 10 a round; HP gains Health Regen ÷ 10, plus 2 % of Max HP within the Hunter's Camp
## campfire's rest radius (Pois.rest_heal_fraction), plus Nourished's heal spread over its turns left while it lasts.
##
## Beside the campfire the core counts the campfire's heal itself since gate D (RunQueries.hp_regenerates: a hero below
## its Max HP is never refused for a full pool, GDD §4.6); [method campfire_heals] stays as a forecast helper.

## GDD §4.6: a rest longer than this many turns asks first (setting Confirm long rests).
const LONG_REST := 30
## GDD §4.6: the second Shift+R must come within this many seconds of the chip.
const CONFIRM_SECONDS := 3.0
## GDD §4.6: a rest stops after 100 rounds (Travel.REST_LIMIT).
const CAP := 100
## The confirmation chip and the resting chip (GDD §4.6).
const CONFIRM_TEXT := "Rest ~%d turns? Corruption %d » %d · %s again"
const CONFIRM_TEXT_PLAIN := "Rest ~%d turns? · %s again"
const RESTING_TEXT := "Resting %d/%d · corruption +%d · any key stops"
const RESTING_TEXT_PLAIN := "Resting %d/%d · any key stops"
## GDD §4.6: the line logged when a rest ends.
const RESTED_LINE := "You rest for %s."

const _EPSILON := 0.000001


## The rounds a rest would take now in [param run] (see the class notes), 0 when nothing regenerates or every pool that
## regenerates is full, capped at [constant CAP].
static func estimate(run: RunSession) -> int:
	if run == null or run.player == null or not run.player.is_alive() or run.player.stats == null:
		return 0
	var hero := run.player
	var stats := hero.stats
	var rounds := 0
	var mana_gain := _regen_of(hero, false) / 10.0
	if stats.mana != null and mana_gain > 0.0 and stats.mana.current < stats.mana.maximum() - _EPSILON:
		var store := run.turns.regen_store(hero, false) if run.turns != null else 0.0
		var missing := ceilf(stats.mana.maximum() - stats.mana.current - _EPSILON) - store
		rounds = maxi(rounds, ceili(maxf(missing, 0.0) / mana_gain - _EPSILON))
	var hp := stats.hp
	if hp != null and hp.current < hp.maximum() - _EPSILON:
		var gain := _regen_of(hero, true) / 10.0 + campfire_share(run) * hp.maximum()
		var nourished := _nourished(hero)
		var pool := float(nourished.x)
		var turns := int(nourished.y)
		if gain > 0.0 or pool > 0.0:
			var store := run.turns.regen_store(hero, true) if run.turns != null else 0.0
			var missing := ceilf(hp.maximum() - hp.current - _EPSILON) - store
			var gathered := 0.0
			var needed := 0
			while gathered < missing - _EPSILON and needed < CAP:
				needed += 1
				gathered += gain
				if needed <= turns and turns > 0:
					gathered += pool / float(turns)
			if gathered >= missing - _EPSILON:
				rounds = maxi(rounds, needed)
			elif gain > 0.0:
				rounds = CAP
	return mini(rounds, CAP)


## Whether a rest of [param rounds] asks first (GDD §4.6: above 30 turns, setting Confirm long rests on).
static func needs_confirm(rounds: int) -> bool:
	return rounds > LONG_REST and bool(Settings.get_value(Settings.CONFIRM_LONG_RESTS))


## The share of Max HP a rest round heals on the hero's cell beside the Hunter's Camp campfire (0.02), else 0.
static func campfire_share(run: RunSession) -> float:
	var session := run as WorldSession
	if session == null or session.hunt == null or session.hunt.pois == null or session.player == null:
		return 0.0
	return session.hunt.pois.rest_heal_fraction(session.player.cell)


## Whether resting here heals HP through the campfire: its +2 % a round while HP is below its maximum (GDD §4.6,
## §13.9; the core's rest_wanted counts it too).
static func campfire_heals(run: RunSession) -> bool:
	if run == null or run.player == null or run.player.stats == null or campfire_share(run) <= 0.0:
		return false
	return run.player.stats.hp.current < run.player.stats.hp.maximum() - _EPSILON


## The long-rest chip for [param rounds] (GDD §4.6): "Rest ≈ 71 turns? Corruption 412 » 483 · Shift+R again" (no
## corruption part outside a hunt).
static func confirm_text(run: RunSession, rounds: int) -> String:
	var key := UiFormat.action_text(&"rest")
	key = key if not key.is_empty() else "Shift+R"
	var session := run as WorldSession
	if session == null or session.clock == null:
		return CONFIRM_TEXT_PLAIN % [rounds, key]
	var spent := session.turns_spent()
	return CONFIRM_TEXT % [rounds, spent, mini(spent + rounds, session.clock.max_turns), key]


## The resting chip (GDD §4.6): "Resting 12/71 · corruption +12 · any key stops" ([param done] rounds of [param total]).
static func resting_text(run: RunSession, done: int, total: int) -> String:
	if run is WorldSession:
		return RESTING_TEXT % [done, total, done]
	return RESTING_TEXT_PLAIN % [done, total]


## The line logged when a rest of [param rounds] ends (GDD §4.6: "You rest for 71 turns.").
static func rested_line(rounds: int) -> String:
	return RESTED_LINE % UiFormat.count_noun(rounds, "turn")


# [param e]'s Health Regen ([param health]) or Mana Regen, per 10 turns (0 without the stat).
static func _regen_of(e: Entity, health: bool) -> float:
	if e == null or e.stats == null or e.stats.game == null:
		return 0.0
	var def := e.stats.game.stat_hp_regen if health else e.stats.game.stat_mana_regen
	return maxf(0.0, e.stats.value(def)) if def != null else 0.0


# Nourished's heal left and its turns left on [param e] (Vector2(pool, stacks)); zero without it.
static func _nourished(e: Entity) -> Vector2:
	if e == null or e.conditions == null:
		return Vector2.ZERO
	for inst: ConditionInstance in e.conditions.instances():
		if inst != null and inst.pool > 0.0 and inst.stacks > 0:
			return Vector2(inst.pool, inst.stacks)
	return Vector2.ZERO
