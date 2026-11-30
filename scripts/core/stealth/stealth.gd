class_name Stealth
extends RefCounted
## The run's stealth state (DECISIONS ST; ARCHITECTURE §29.3), RunSession.stealth, always set: whether the party
## sneaks, the noises the party made this round, and the rules' answers the perception (EnemyBrain) and the damage
## (DamageService) ask. Without rules ([method is_active] false) it stays out of the way: EnemyBrain keeps G26's
## position hearing, nothing is noted, the toggle is refused (ST21).
##
## Noise (ST3, ST4, ST17): each party member is heard within its **presence** (GameRules.hearing_radius while the party
## walks, StealthRules.noise_sneak while it sneaks) from its cell at the listener's decision, and within the noise of
## the action it took this round (an opened chest, an attack) from the cell it acted on. The round's noises are cleared
## by [method begin_round] (TurnSystem, at each round's start), so a presentation query between rounds still reads the
## last round's, the same ones the enemies heard. Nothing here draws a number (ST14).
##
## Slower (ST10, ST18): TurnSystem notes each party member's own steps ([method note_step]); while sneaking, a step
## right after its stepper's own step first spends a creeping round ([method stepped_last_round]).
##
## Sneak attacks (ST2, ST8, ST20): a hit of a party member's attack (a request naming its skill, no condition, no
## passive, no damage over time) on a living hostile whose brain has not noticed the party is multiplied by
## StealthRules.sneak_attack_factor plus the attacker's Sneak Damage ([method is_sneak_attack], [method sneak_factor],
## DECISIONS AT12); the previews use [method preview_factor].

## The refusal of the toggle without stealth rules (ST21).
const OFF_REASON := "You can't sneak here."
## The refusal of the toggle in a bout (ST12).
const BOUT_REASON := "There is nowhere to hide in the arena."
## The log line when the party starts sneaking (ST9).
const LINE_ON := "You start sneaking."
## The log line when the party stops sneaking (ST9).
const LINE_OFF := "You stop sneaking."
## The POPUP style tag of a sneak attack (ST20); the replay draws it as an alert in the sneak colour (UI_DESIGN 22.6).
const SNEAK_TAG := &"sneak"
## The popup over a sneak attack's victim (ST8, ST20).
const SNEAK_TEXT := "Sneak attack"
## The colour of the sneak attack's popup, UI_DESIGN 22.1 [code]sneak[/code] (#9AA8E6).
const SNEAK_COLOR := Color(0.6039216, 0.65882355, 0.9019608)
## The qualifier of a sneak attack's hit in the log: "You hit the Goblin for 14 (sneak attack)." (ST8).
const QUALIFIER := "sneak attack"

## True while the party sneaks (ST9). Set through [method set_sneaking]; RunSession.set_sneaking is the presentation's
## door.
var sneaking: bool = false

var _rules: StealthRules
# The round's action noises: member entity id -> [cell: Vector2i, radius: int] (the loudest of its round).
var _noises: Dictionary = {}
# The round index of each party member's last own step: entity id -> round index.
var _last_step: Dictionary = {}


## Sets the rules (null = inactive) and forgets every noise and step; the party walks.
func setup(stealth_rules: StealthRules) -> void:
	_rules = stealth_rules
	sneaking = false
	_noises.clear()
	_last_step.clear()


## True when stealth's rules are on.
func is_active() -> bool:
	return _rules != null


## The rules, or null when inactive.
func rules() -> StealthRules:
	return _rules


## "" when the party may start sneaking in [param run], else the refusal: [constant OFF_REASON] without rules,
## [constant BOUT_REASON] in a bout (ST12). Stopping is never refused.
func sneak_reason(run: RunSession) -> String:
	if _rules == null:
		return OFF_REASON
	if run != null and run.is_bout():
		return BOUT_REASON
	return ""


## Sets the mode with no check (RunSession.set_sneaking checks and logs). Without rules it stays off.
func set_sneaking(on: bool) -> void:
	sneaking = on and _rules != null


## Forgets the noises of the round before (TurnSystem, at each round's start).
func begin_round() -> void:
	_noises.clear()


## Notes the noise of [param action], about to be executed by the party member [param actor] (ST3, ST17): an opened
## chest or stash chest makes StealthRules.noise_open, an attack StealthRules.noise_attack, at the actor's cell now.
## Anything else makes no action noise. Inactive, or for anyone outside the party, it notes nothing.
func note_action(run: RunSession, actor: Entity, action: Action) -> void:
	if _rules == null or run == null or actor == null or action == null or not _is_party(run, actor):
		return
	var radius := 0
	# DECISIONS EN7, CH11: an encounter's act and a champion's door sound like opening a chest.
	if action is InteractAction or action is EncounterAction or action is ChampionDoorAction:
		radius = _rules.noise_open
	elif is_attack_action(run, actor, action):
		radius = _rules.noise_attack
	if radius <= 0:
		return
	var known: Array = _noises.get(actor.id, [])
	if known.is_empty() or int(known[1]) < radius:
		_noises[actor.id] = [actor.cell, radius]


## The noise of being there, in cells: GameRules.hearing_radius while the party walks, StealthRules.noise_sneak while
## it sneaks (ST3).
func presence(run: RunSession) -> int:
	if sneaking and _rules != null:
		return _rules.noise_sneak
	if run != null and run.game != null and run.game.rules != null:
		return run.game.rules.hearing_radius
	return GameRules.new().hearing_radius


## True when an enemy on [param listener] hears the party member [param member] now (ST3, ST4): within its
## [method presence] from its cell, or within the noise of its action this round from where it acted. A Hidden member
## (GU8) is never heard. Pure.
func hears(run: RunSession, listener: Vector2i, member: Entity) -> bool:
	if member == null or not member.is_alive():
		return false
	if run != null and run.party != null and run.party.is_hidden(member):
		return false
	var near := presence(run)
	if near > 0 and Dir8.chebyshev(listener, member.cell) <= near:
		return true
	var noise: Array = _noises.get(member.id, [])
	return not noise.is_empty() and Dir8.chebyshev(listener, noise[0] as Vector2i) <= int(noise[1])


## The action noise [param member] made this round, in cells (0 for none); for tests and the presentation.
func action_noise(member: Entity) -> int:
	if member == null:
		return 0
	var noise: Array = _noises.get(member.id, [])
	return 0 if noise.is_empty() else int(noise[1])


## Notes that the entity [param entity_id] made a step of its own (ST2: a move or a swap) in round
## [param round_index] (TurnSystem, after the action).
func note_step(entity_id: int, round_index: int) -> void:
	_last_step[entity_id] = round_index


## True when the entity [param entity_id]'s last own step was in the round before [param round_index] (ST10).
func stepped_last_round(entity_id: int, round_index: int) -> bool:
	return _last_step.has(entity_id) and int(_last_step[entity_id]) == round_index - 1


## True when [param action] is a step (ST2): a MoveAction or a SwapAction.
static func is_step(action: Action) -> bool:
	return action is MoveAction or action is SwapAction


## True when a party attack by [param attacker] on [param victim] now would be a sneak attack (ST8): the rules on, the
## attacker the hero or a living member, the victim a living combatant hostile to it with a brain that has not noticed
## the party (unaware or suspicious). Pure.
func can_sneak_attack(run: RunSession, attacker: Entity, victim: Entity) -> bool:
	if _rules == null or run == null or attacker == null or victim == null or not attacker.is_alive():
		return false
	if not _is_party(run, attacker) or not victim.is_alive() or not victim.is_combatant():
		return false
	return victim.brain != null and not victim.brain.noticed and victim.is_hostile_to(attacker)


## True when [param req], from [param source] on [param victim], is the hit of an attack that is a sneak attack (ST2,
## ST8): it names its skill, no condition or passive, is not damage over time, and [method can_sneak_attack] holds.
## Decided for each hit as it resolves, so the hit that alerts the victim is the last one. Pure.
func is_sneak_attack(run: RunSession, req: DamageRequest, source: Entity, victim: Entity) -> bool:
	if req == null or req.is_dot or req.source_skill == null or req.source_condition != null \
			or req.source_passive != null:
		return false
	return can_sneak_attack(run, source, victim)


## The damage factor of [param attacker]'s next hit on [param victim] for the previews: the sneak factor when it would
## be a sneak attack ([method can_sneak_attack]), else 1.
func preview_factor(run: RunSession, attacker: Entity, victim: Entity) -> float:
	return sneak_factor(_rules, attacker) if can_sneak_attack(run, attacker, victim) else 1.0


## Addition (DECISIONS AT12; ARCHITECTURE §36.4): the sneak attack's factor for [param attacker]:
## [member StealthRules.sneak_attack_factor] plus its Sneak Damage (stat.sneak), at least 1. Pure.
static func sneak_factor(stealth_rules: StealthRules, attacker: Entity) -> float:
	var factor := stealth_rules.sneak_attack_factor if stealth_rules != null else 2.0
	if attacker != null and attacker.stats != null and attacker.stats.game != null \
			and attacker.stats.game.stat_sneak != null:
		factor += attacker.stats.value(attacker.stats.game.stat_sneak)
	return maxf(1.0, factor)


## True when [param action] by [param actor] is an attack (ST2): a skill cast that can harm (SkillDef.is_offensive,
## the basic attack included), or the use of an item whose cast can harm. Pure.
static func is_attack_action(run: RunSession, actor: Entity, action: Action) -> bool:
	if action is UseSkillAction:
		var skill := (action as UseSkillAction).skill
		return skill != null and skill.is_offensive()
	if action is UseItemAction and actor != null and actor.inventory != null:
		var index := actor.inventory.find_uid((action as UseItemAction).stack_uid)
		if index < 0:
			return false
		var info := ItemUse.classify(run, actor, actor.inventory.stack_at(index))
		var skill: SkillDef = info["skill"]
		return ItemUse.is_cast_kind(int(info["kind"])) and skill != null and skill.is_offensive()
	return false


# True when [param e] is the hero or a living member of [param run]'s party.
static func _is_party(run: RunSession, e: Entity) -> bool:
	if e == run.player:
		return true
	return run.party != null and run.party.is_member(e)
