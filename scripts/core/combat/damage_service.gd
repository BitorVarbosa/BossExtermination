class_name DamageService
extends RefCounted
## The damage pipeline (ARCHITECTURE §7.3, combat_stats spec §3.1): a FIFO queue drained only by the outermost
## apply and capped at rules.max_resolutions per drain, so reactions enqueue instead of recursing. Stages in fixed
## code order: crit roll (combat stream), will_deal hooks, the level gap (DECISIONS LV4), will_take hooks (cancel =
## popup), Armour (DECISIONS AT8), resistance, clamp, commit, visuals (NUMBER, SHAKE, FLASH, "Immune", a LOG line),
## the victim's alert (wave 5: an enemy the player hurt notices the player, EnemyBrain.alert_to), did_take
## observers, DeathService.on_lethal.
##
## Resistance and clamp are hard-coded stages, not hooks, so content cannot reorder them. The HP visual of a hit is
## not recorded here: the run records HP events from the victim's pool signal at the commit (ARCHITECTURE §6.2).
## Feedback fixes against Unity (README E3): a cancelled hit shows its canceller's popup ("Warded"), a fully resisted
## one "Immune", one the guard took to 0 "Blocked", and numbers appear only for damage actually committed. Hits of one
## cast on several targets share one log line (UI_DESIGN 8.5 rule 5).
##
## Draw order (determinism): one combat-stream draw per request whose victim is a living combatant, that can crit,
## is not true damage and has 0 < crit_chance < 1, in resolution order (the order of apply calls, then FIFO). The draw
## happens before the hooks, so a warded hit still consumes it (README E7).

## How many damage events on the hero RunTracker keeps (ARCHITECTURE §16: RunTracker.recent_hits); the same value as
## RunTracker.RECENT_HITS, which does the trimming.
const RECENT_HITS := RunTracker.RECENT_HITS
## Addition (DECISIONS AT9; ARCHITECTURE §36.2): the POPUP tag of a dodge ("Dodged" over the target, the "Blocked"
## style), recorded by EffectContext when a target's Evasion avoids a skill.
const DODGE_TAG := &"dodge"
## Addition (AT9): the dodge popup's word.
const DODGE_TEXT := "Dodged"

var _run: RunSession
var _queue: Array[DamageRequest] = []
var _draining: bool = false
# The multi-target log line being built: its key [round, attacker id, skill], its event, its head and its parts.
var _group_key: Array = []
var _group_event: VisualEvent = null
var _group_head: String = ""
var _group_parts: PackedStringArray = PackedStringArray()


## Proposed: creates the damage pipeline of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Enqueues [param req] and, when no drain is running, drains the queue (the outermost call only). A victim that is
## not a living combatant when its request comes up is a no-op; the queue is cleared even if a stage errors.
func apply(req: DamageRequest) -> void:
	if req == null:
		push_error("DamageService.apply: null request")
		return
	_queue.append(req)
	if _draining:
		return
	_draining = true
	_drain()
	# Reached even when a stage failed inside _drain (a GDScript runtime error returns from the failing call), so a
	# failure never leaves stale requests for the next unrelated apply (README E5).
	_queue.clear()
	_draining = false


## The (min, max) damage [param skill] cast by [param attacker] would deal to [param victim], the max including a
## crit when the skill can crit. Pure: no RNG, no hooks except the deterministic modifiers (Guarded); targeting
## previews use it. Sums every DealDamageEffect of the skill, each hit (hits) included; (0, 0) without a skill or a
## victim with stats. Addition (DECISIONS ST8): a sneak attack doubles the first hit only (it alerts the victim).
func preview(attacker: Entity, skill: SkillDef, victim: Entity) -> Vector2:
	if skill == null or victim == null or victim.stats == null:
		return Vector2.ZERO
	var chance := CombatFormulas.crit_chance(attacker, skill)
	var multiplier := CombatFormulas.crit_multiplier(attacker, skill)
	var reduction := guard_reduction(victim)
	var sneak := 1.0
	if _run != null and _run.stealth != null:
		sneak = _run.stealth.preview_factor(_run, attacker, victim)
	var armour := CombatFormulas.armour_cut(victim)
	var low := 0.0
	var high := 0.0
	for effect: SkillEffect in skill.effects:
		var deal := effect as DealDamageEffect
		if deal == null:
			continue
		var hits := maxi(1, deal.hits)
		# Milestone 22 step 5 (DECISIONS LV22, LV23): a technique's weapon strike, an area spell's share.
		var base := deal.hit_damage(attacker, skill)
		# DECISIONS CU19: a hit of a share of the victim's health (Agony) is that share of its HP now, unscaled.
		if deal.percent_of_health > 0.0 and victim.stats.hp != null:
			base = victim.stats.hp.current * deal.percent_of_health
		if _run != null and _run.codex != null:
			base *= _run.codex.damage_factor(attacker, victim)
		# DECISIONS CH8, CH9: a champion's damage factors (its own and Mighty's) apply to every hit it deals.
		base *= DamageFactorPassive.total_factor(attacker)
		# DECISIONS LV4: the level gap, after the attacker's factors (its level's among them).
		base *= level_gap(attacker, victim)
		var res := victim.stats.resistance(deal.element)
		# DECISIONS AT8: Armour cuts each physical hit (a share of health, Agony, is a hit too).
		var cut := armour if deal.element != null and deal.element.is_physical else 0.0
		var crits := deal.can_crit and chance > 0.0
		var sure := deal.can_crit and chance >= 1.0
		if sneak > 1.0:
			# The first hit of the cast is the sneak attack; the rest land on an alerted victim.
			var first_normal := _after_victim(base * sneak, reduction, res, cut)
			var first_critical := _after_victim(base * sneak * multiplier, reduction, res, cut) if crits \
					else first_normal
			low += first_critical if sure else first_normal
			high += first_critical
			hits -= 1
			sneak = 1.0
		var normal := _after_victim(base, reduction, res, cut)
		var critical := normal
		if crits:
			critical = _after_victim(base * multiplier, reduction, res, cut)
		low += (critical if sure else normal) * hits
		high += critical * hits
	return Vector2(low, high)


## Addition (DECISIONS LV4; ARCHITECTURE §41.4): the level gap's factor on a hit of [param attacker] on
## [param victim] (Levels.gap_factor with the run's LevelRules): 1 when either has no level, the run has no level
## rules or there is no attacker (a trap, true damage without a source).
func level_gap(attacker: Entity, victim: Entity) -> float:
	if attacker == null or victim == null or _run == null or _run.game == null:
		return 1.0
	return Levels.gap_factor(attacker.level, victim.level, _run.game.levels)


## Proposed: the damage the deterministic reductions on [param victim] remove from each hit: the sum of its
## DamageReductionConditionEffect reductions at their stacks (Guarded, DECISIONS G8) and, an addition (DECISIONS
## CU24), of its GuardPassive grants. Previews and threat estimates use it; the hook handlers apply the same formula
## during resolution.
static func guard_reduction(victim: Entity) -> float:
	if victim == null:
		return 0.0
	var total := 0.0
	if victim.passives != null:
		for def: PassiveDef in victim.passives.granted():
			var guard := def as GuardPassive
			if guard != null:
				total += guard.reduction()
	if victim.conditions == null:
		return total
	for inst: ConditionInstance in victim.conditions.instances():
		if inst.def == null:
			continue
		for effect: ConditionEffect in inst.def.effects:
			var reduce := effect as DamageReductionConditionEffect
			if reduce != null:
				total += reduce.reduction_for(inst.stacks)
	return total


## Addition (DECISIONS AT9; ARCHITECTURE §36.4): [param victim] dodged [param skill] cast by [param attacker]: the
## POPUP "Dodged" over it ([constant DODGE_TAG], muted), the log line "The Goblin's Bite misses Aria." (TONE_INFO), the
## feats' note of an attack (a dodged attack still counts, like a blocked one) and the victim's alert, as for a hit.
func note_dodge(victim: Entity, attacker: Entity, skill: SkillDef) -> void:
	if victim == null:
		return
	end_log_group()
	_emit(_popup(victim, DODGE_TEXT, CombatText.COLOR_MUTED, DODGE_TAG))
	var basic := skill != null and skill.is_basic
	_emit(VisualEvent.log_line(CombatText.dodge_line(attacker, victim, skill, basic, _run), VisualEvent.TONE_INFO))
	var req := DamageRequest.make(attacker.id if attacker != null else 0, victim.id, 0.0, null)
	req.source_skill = skill
	req.is_basic = basic
	if _run != null and _run.feats != null:
		_run.feats.note_hit(_run, req, attacker, victim)
	_alert_victim(victim, attacker, req)


## Proposed: ends the multi-target log line being built, so the next hit starts a new line. A new round does it
## implicitly; CastExecutor may call it at the end of a cast to keep two casts of one skill apart.
func end_log_group() -> void:
	_group_key = []
	_group_event = null
	_group_head = ""
	_group_parts = PackedStringArray()


## Proposed: true while a drain runs (a reaction applied now is queued, not resolved).
func is_draining() -> bool:
	return _draining


## Proposed: the number of requests waiting in the queue (0 outside a drain).
func pending() -> int:
	return _queue.size()


## Proposed: drops the run, the queue and the log line being built: the service and the run reference each other,
## so RunSession.dispose() calls it to break the cycle (ARCHITECTURE §1 rule 6).
func dispose() -> void:
	_queue.clear()
	end_log_group()
	_run = null


func _drain() -> void:
	var cap := _max_resolutions()
	var processed := 0
	while not _queue.is_empty():
		if processed >= cap:
			push_warning("DamageService: %d resolutions in one drain, dropping %d queued request(s)"
					% [cap, _queue.size()])
			_queue.clear()
			return
		processed += 1
		var req: DamageRequest = _queue.pop_front()
		_resolve(req)


func _resolve(req: DamageRequest) -> void:
	var victim := _entity(req.victim_id)
	if victim == null or not victim.is_combatant():
		return
	# The attacker for attribution: the registered entity, alive or a corpse (a tick's applier may be dead).
	var source := _entity(req.attacker_id)
	var ctx := DamageContext.new()
	ctx.request = req
	ctx.victim = victim
	ctx.attacker = source if source != null and source.is_alive() and not req.is_dot else null
	ctx.amount = req.amount
	ctx.run = _run
	# DECISIONS AC2: an attack of the hero marks its floor (Gentle, Hands Off), even when the hit is cancelled below.
	if _run != null and _run.feats != null:
		_run.feats.note_hit(_run, req, source, victim)
	# DECISIONS BC4: a mastered enemy takes 10 % more from the hero's side, before the crit, the hooks and the resistance.
	if _run != null and _run.codex != null:
		ctx.amount *= _run.codex.damage_factor(source, victim)
	# DECISIONS ST8: a sneak attack (an attack's hit on an enemy that has not noticed the party) is doubled beside the
	# mastery; the hit's alert below makes the next hit a plain one.
	if _run != null and _run.stealth != null and _run.stealth.is_sneak_attack(_run, req, source, victim):
		# DECISIONS AT12: the attacker's Sneak Damage adds to the factor.
		ctx.amount *= Stealth.sneak_factor(_run.stealth.rules(), source)
		ctx.sneak_attack = true
	_roll_crit(ctx)
	if ctx.attacker != null and ctx.attacker.hooks != null:
		ctx.attacker.hooks.dispatch(HookRegistry.WILL_DEAL_DAMAGE, ctx)
		if ctx.cancelled:
			_record_cancel(ctx)
			return
	# DECISIONS LV4 (as built, step 1): the level gap between the attributed attacker and the victim, after the
	# attacker's factors (the mastery, the sneak attack, the crit, its WILL_DEAL hooks: its level's and a champion's
	# damage factors) and before the victim's hooks, Armour and resistance; damage over time and reactions too.
	ctx.amount *= level_gap(source, victim)
	if victim.hooks != null:
		victim.hooks.dispatch(HookRegistry.WILL_TAKE_DAMAGE, ctx)
		if ctx.cancelled:
			_record_cancel(ctx)
			return
	if is_nan(ctx.amount) or ctx.amount < 0.0:
		ctx.amount = 0.0
	# DECISIONS AT8: Armour, after the victim's hooks and before the resistance, on a physical hit only (never on
	# damage over time, reactions or true damage); it never takes the hit's last point.
	if _armour_applies(req):
		var shaved := CombatFormulas.after_armour(ctx.amount, CombatFormulas.armour_cut(victim))
		ctx.armoured = ctx.amount - shaved
		ctx.amount = shaved
	var pre_resistance := ctx.amount
	if not req.true_damage:
		ctx.resistance = victim.stats.resistance(req.element)
		ctx.amount *= 1.0 - ctx.resistance
	if is_nan(ctx.amount) or ctx.amount < 0.0:
		ctx.amount = 0.0
	ctx.lost = victim.stats.hp.damage(ctx.amount)
	_record_outcome(ctx, source, pre_resistance)
	_feed_tracker(ctx, source)
	_alert_victim(victim, source, req)
	if victim.hooks != null:
		victim.hooks.dispatch(HookRegistry.DID_TAKE_DAMAGE, ctx)
	# SM7: the attacker's observers (Vampiric) after the victim's, before the lethal check; nothing without handlers.
	if ctx.attacker != null and ctx.attacker.hooks != null:
		ctx.attacker.hooks.dispatch(HookRegistry.DID_DEAL_DAMAGE, ctx)
	if victim.is_alive() and victim.stats != null and victim.stats.hp.is_depleted() and _run != null \
			and _run.deaths != null:
		_run.deaths.on_lethal(victim, req)


# Wave 5: an enemy the player hurt notices the player (EnemyBrain.alert_to, from the player's cell), so a blast aimed
# round a corner (G18) never hurts an idle enemy for free. A hit of any amount counts (immune and blocked included); a
# cancelled one never gets here. A damage-over-time tick alerts only an enemy that has not noticed the player (the hit
# that applied it already did), so a burn never tells it where the player stands now. A lethal hit alerts nobody.
# DECISIONS GU23: a hit by a living guild member alerts it the same way, from the member's cell; and an enemy's hit on
# the hero or a member is remembered by the party for its members' Defensive stance (Party.note_hit).
func _alert_victim(victim: Entity, source: Entity, req: DamageRequest) -> void:
	if _run != null and _run.party != null and not _run.party.is_empty():
		_run.party.note_hit(source, victim)
	if victim.brain == null or source == null or _run == null or not source.is_alive():
		return
	if source != _run.player and (_run.party == null or not _run.party.is_member(source)):
		return
	if not victim.is_alive() or victim.stats.hp.is_depleted():
		return
	if req.is_dot and victim.brain.noticed:
		return
	victim.brain.alert_to(source.cell, source if source != _run.player else null)


# The crit stage: one draw only when the hit can crit and 0 < chance < 1; a chance >= 1 always crits.
func _roll_crit(ctx: DamageContext) -> void:
	var req := ctx.request
	if not req.can_crit or req.true_damage or not (req.crit_chance > 0.0):
		return
	var rng: SeededRng = _run.combat_rng if _run != null else null
	var crit := req.crit_chance >= 1.0 or (rng != null and rng.chance(req.crit_chance))
	if crit:
		ctx.is_crit = true
		ctx.amount *= maxf(1.0, req.crit_multiplier)


# A cancelled hit: the canceller's popup (and caption) over the victim and its log line; nothing else happens.
func _record_cancel(ctx: DamageContext) -> void:
	end_log_group()
	var victim := ctx.victim
	if not ctx.cancel_text.is_empty():
		_emit(_popup(victim, ctx.cancel_text, ctx.cancel_color, CombatText.POPUP_WORD))
	if not ctx.cancel_detail.is_empty():
		_emit(_popup(victim, ctx.cancel_detail, ctx.cancel_color, CombatText.POPUP_TAG))
	var line := ctx.cancel_log if not ctx.cancel_log.is_empty() else CombatText.prevented_line(victim, _run)
	_emit(VisualEvent.log_line(line, VisualEvent.TONE_COMBAT))


# The visuals and the log line of a resolved hit. A tick's SHAKE has no direction: its applier is credited for the
# damage but does not strike from where it stands.
func _record_outcome(ctx: DamageContext, source: Entity, pre_resistance: float) -> void:
	var req := ctx.request
	var victim := ctx.victim
	var amount := ctx.amount
	var immune := not req.true_damage and ctx.resistance >= 1.0 and pre_resistance > 0.0
	var blocked := pre_resistance <= 0.0 and ctx.absorbed > 0.0
	var resisted := amount > 0.0 and ctx.resistance > 0.0 and ctx.resistance < 1.0
	if amount > 0.0:
		var element := req.element
		var color := element.number_color if element != null else Color.WHITE
		var element_id: StringName = element.id if element != null else &""
		if ctx.sneak_attack:
			# DECISIONS ST20: "Sneak attack" over the victim, just before the hit's number.
			_emit(_popup(victim, Stealth.SNEAK_TEXT, Stealth.SNEAK_COLOR, Stealth.SNEAK_TAG))
		_emit(VisualEvent.number(victim.id, victim.cell, amount, color, element_id, ctx.is_crit))
		if resisted:
			_emit(_popup(victim, "Resist", CombatText.COLOR_MUTED, CombatText.POPUP_TAG))
		if ctx.absorbed > 0.0:
			_emit(_popup(victim, "Guard -" + CombatText.number_text(ctx.absorbed), CombatText.COLOR_GUARD,
					CombatText.POPUP_TAG))
		var shake := _shake(victim, null if req.is_dot else source, ctx.is_crit)
		# DECISIONS JU5: the hit's sound follows the victim's body and the hit's element.
		shake.body = VisualFacts.body_of(victim)
		shake.element = VisualFacts.element_key(element)
		_emit(shake)
		var flash := VisualEvent.flash(victim.id, Color.WHITE)
		flash.body = shake.body
		_emit(flash)
	elif immune:
		_emit(_popup(victim, "Immune", CombatText.COLOR_MUTED, CombatText.POPUP_WORD))
	elif blocked:
		_emit(_popup(victim, "Blocked", CombatText.COLOR_GUARD, CombatText.POPUP_WORD))
	_log_outcome(ctx, source, immune, blocked, resisted)


# Writes the log line of a hit, merging the hits of one cast on several targets into one line.
func _log_outcome(ctx: DamageContext, source: Entity, immune: bool, blocked: bool, resisted: bool) -> void:
	var req := ctx.request
	var victim := ctx.victim
	var amount := ctx.amount
	var skill := req.source_skill
	var basic := req.is_basic or (skill != null and skill.is_basic)
	var victim_is_player := CombatText.is_player(victim, _run)
	var tone := VisualEvent.TONE_DANGER if victim_is_player else VisualEvent.TONE_COMBAT
	var line: String
	if immune:
		line = CombatText.immune_line(victim, req.element, _run)
	elif blocked:
		line = CombatText.blocked_line(victim, source, skill, req.source_condition if req.is_dot else null, _run,
				req.element)
	elif amount <= 0.0:
		line = CombatText.no_damage_line(null if req.is_dot else source, victim, skill, basic, _run)
	elif req.is_dot:
		line = CombatText.dot_line(victim, req.element, req.source_condition, amount, _run)
	elif req.source_passive is BrandPassive:
		# DECISIONS CU36: a weapon brand's extra hit names the weapon ("Your Flaming Long Sword burns the Goblin for 3.").
		line = CombatText.passive_brand_line(source, (req.source_passive as BrandPassive).label(), victim, req.element,
				amount, _run)
	elif req.source_passive != null:
		line = CombatText.passive_hit_line(req.source_passive, victim, amount, _run)
	elif req.source_condition != null:
		# DECISIONS CU36: a brand's extra hit (a condition's reaction that is not a damage over time).
		line = CombatText.brand_line(source, req.source_condition, victim, req.element, amount, _run)
	elif resisted and not victim_is_player and not ctx.is_crit:
		line = CombatText.resist_line(victim, amount, _run)
	elif source == null:
		line = CombatText.take_line(victim, req.element, amount, _run)
	else:
		line = CombatText.hit_line(source, victim, skill, basic, ctx.is_crit, amount, _run,
				Stealth.QUALIFIER if ctx.sneak_attack else "")
	if amount > 0.0 and ctx.absorbed > 0.0:
		line += CombatText.absorb_text(victim, ctx.absorbed, _run)
	# One line per cast: hits of the same attacker and skill in the same round extend the line being built.
	if req.is_dot or req.is_push or source == null or skill == null:
		end_log_group()
		var single := VisualEvent.log_line(line, tone)
		# A tick's line names its victim (G15): the log drops it, like an alert's line, when the player does not see
		# that enemy during the batch (ReplayPlayer.shows_alert_of), so a burn ticking in the fog stays unseen.
		if req.is_dot and not victim_is_player:
			single.entity_id = victim.id
		_emit(single)
		return
	var key: Array = [_round_index(), source.id, skill]
	# A merged target keeps what its own line would have said: "(critical, guard -3)".
	var qualifiers := PackedStringArray()
	if immune:
		qualifiers.append("immune")
	elif blocked:
		qualifiers.append("blocked")
	else:
		if ctx.sneak_attack:
			qualifiers.append(Stealth.QUALIFIER)
		if ctx.is_crit:
			qualifiers.append("critical")
		if resisted:
			qualifiers.append("resisted")
		if ctx.absorbed > 0.0:
			qualifiers.append("guard -" + CombatText.number_text(ctx.absorbed))
	var fragment := CombatText.hit_fragment(victim, amount, not immune and not blocked, ", ".join(qualifiers),
			_run)
	if _group_event != null and key == _group_key:
		_group_parts.append(fragment)
		_group_event.text = CombatText.merged_line(_group_head, _group_parts)
		return
	var ev := VisualEvent.log_line(line, tone)
	_emit(ev)
	_group_key = key
	_group_event = ev
	_group_head = CombatText.hit_head(source, skill, basic, false, _run)
	_group_parts = PackedStringArray([fragment])


# RunTracker: damage the player took (and the hero's recent hits, as death-recap entries) and dealt, by HP actually
# removed.
func _feed_tracker(ctx: DamageContext, source: Entity) -> void:
	if _run == null or _run.tracker == null or _run.player == null or not (ctx.lost > 0.0):
		return
	if ctx.victim == _run.player:
		_run.tracker.add_damage_taken(ctx.lost)
		_note_recent_hit(CombatText.recap_entry(ctx.request, source, ctx.amount, _run))
	elif source != null and source == _run.player:
		_run.tracker.add_damage_dealt(ctx.lost)
	if _run.party != null and not _run.party.is_empty():
		_run.party.note_damage(source, ctx.lost)


# ARCHITECTURE §16: RunTracker.recent_hits holds the last RECENT_HITS damage events on the hero, in the compact form of
# the death recap (UI_DESIGN 4.20: "Goblin's Claw 5"); RunTracker.record_hit keeps and trims them. (Wave 2 called it
# by name while M10's tracker was a stub; the integration review made it a typed call.)
func _note_recent_hit(entry: String) -> void:
	_run.tracker.record_hit(entry)


# A damage amount after one hit's guard cut, Armour ([param armour], its cut as a share, 0 for a hit it does not
# cut) and resistance, never below 0 (preview only).
static func _after_victim(amount: float, reduction: float, res: float, armour: float = 0.0) -> float:
	var after := maxf(0.0, amount)
	if after > 0.0 and reduction > 0.0:
		after = maxf(0.0, after - reduction)
	after = CombatFormulas.after_armour(after, armour)
	return maxf(0.0, after * (1.0 - res))


# DECISIONS AT8: true when Armour cuts [param req]: a hit of a physical element that is not damage over time, true
# damage or a reaction (a passive's or a brand's extra hit, Thorns).
static func _armour_applies(req: DamageRequest) -> bool:
	if req.true_damage or req.is_dot or req.source_passive != null or req.source_condition != null:
		return false
	return req.element != null and req.element.is_physical


func _entity(entity_id: int) -> Entity:
	if entity_id == 0 or _run == null or _run.registry == null:
		return null
	return _run.registry.get_entity(entity_id)


func _emit(ev: VisualEvent) -> void:
	if _run != null and _run.recorder != null:
		_run.recorder.emit(ev)


func _round_index() -> int:
	if _run != null and _run.turns != null:
		return _run.turns.round_index
	return 0


func _max_resolutions() -> int:
	if _run != null and _run.game != null and _run.game.rules != null:
		return maxi(1, _run.game.rules.max_resolutions)
	return 256


static func _popup(victim: Entity, text: String, color: Color, style: StringName) -> VisualEvent:
	var ev := VisualEvent.popup(victim.id, victim.cell, text, color)
	ev.tag = style
	return ev


# SHAKE with the hit's direction for the view: from = the attacker's cell (the victim's when there is none, or for a
# tick: no direction), to = the victim's cell, target_id = the attacker (0 for none), int_value = 1 for a crit (the
# bigger shake).
static func _shake(victim: Entity, source: Entity, crit: bool) -> VisualEvent:
	var ev := VisualEvent.shake(victim.id)
	ev.to = victim.cell
	ev.from = source.cell if source != null else victim.cell
	ev.target_id = source.id if source != null else 0
	ev.int_value = 1 if crit else 0
	return ev
