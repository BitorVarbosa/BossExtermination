class_name BossState
extends RefCounted
## The runtime state of the hunt's boss (GDD §12.2): its definition and mode, its phase, whether it is awake, its lair
## and leash, and its kit of the current phase with the skills it actually casts (a skill whose BossKitEntry sets a
## phase cooldown is cast as a copy with that cooldown and the same id, so a running cooldown carries over the phase
## change). BossSpawn builds it and keeps it on the boss's entity, in Entity.passive_state under [constant KEY], where
## the boss's behaviour (HuntBossBehavior, a stateless shared resource) and PhasePassive find it. Run state, never
## saved; it goes with the entity. The bosses module (B6) owns it.

## The key of the boss's state in Entity.passive_state.
const KEY := &"boss.state"
## The first grant token of the BossDef's passives (one token each, apart: GDD §7.12 "boss powers from −16000").
const PASSIVE_TOKEN := -16100
## The first grant token of the Expert rule's passives (Undying).
const EXPERT_TOKEN := -16200
## The first grant token of the passives a later phase grants.
const PHASE_PASSIVE_TOKEN := -16300

## The boss's definition.
var def: BossDef
## The mode of the hunt (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## Its phase: 1, then 2 from the first commit that leaves it alive at ≤ 50 % HP; never reverts.
var phase: int = 1
## True once it woke (first sight, or a hit): before that it is dormant and waits (GDD §12.2 rule 1).
var awake: bool = false
## True once its first sight was announced (BossSpawn.note_view).
var announced: bool = false
## Its lair and leash.
var lair: Lair
## Its kit entries of the current phase, in AI order.
var entries: Array[BossKitEntry] = []

# Entry -> the SkillDef it casts in the current phase (the skill itself, or a copy with the phase's cooldown).
var _cast: Dictionary = {}
# "<skill id>:<cooldown>" -> the copy made for that cooldown, so a phase change reuses one copy per cooldown.
var _copies: Dictionary = {}
# The skills this state made available on the entity (SkillsComponent sources it added).
var _granted: Array[SkillDef] = []
# PassiveDef -> the grant token it holds on the boss (its BossDef passives, its Expert passives, its phase passives).
var _tokens: Dictionary = {}
# The source object of the phases' stat modifiers.
var _stat_source: RefCounted = RefCounted.new()


## The state of [param e] (Entity.passive_state[KEY]), or null for any entity that is not a taken-over boss.
static func of(e: Entity) -> BossState:
	if e == null:
		return null
	var value: Variant = e.passive_state.get(KEY)
	return value as BossState if value is BossState else null


## A state for [param boss_def] in [param hunt_mode] with [param boss_lair] (a lair without a leash when null).
static func make(boss_def: BossDef, hunt_mode: int, boss_lair: Lair) -> BossState:
	var state := BossState.new()
	state.def = boss_def
	state.mode = hunt_mode
	state.lair = boss_lair if boss_lair != null else Lair.new()
	return state


## Keeps this state on [param e] and gives it the kit of the current phase ([method apply_kit]).
func attach(e: Entity) -> void:
	if e == null:
		return
	e.passive_state[KEY] = self
	apply_kit(e)


## The skill [param entry] casts in the current phase (its skill, or the phase-cooldown copy); null for an entry of
## another phase.
func skill_of(entry: BossKitEntry) -> SkillDef:
	return _cast.get(entry) as SkillDef


## Rebuilds [member entries] for the current phase from the definition (BossDef.kit_for_phase) and makes their skills
## available on [param e]'s SkillsComponent, taking back the skills of entries that left (a copy replaces the
## original in place, keeping its id and so its cooldown).
func apply_kit(e: Entity) -> void:
	entries.clear()
	_cast.clear()
	if def == null:
		return
	entries = def.kit_for_phase(phase)
	var wanted: Array[SkillDef] = []
	for entry: BossKitEntry in entries:
		var skill := _skill_for(entry)
		_cast[entry] = skill
		if not wanted.has(skill):
			wanted.append(skill)
	if e == null or e.skills == null:
		return
	for skill: SkillDef in _granted.duplicate():
		if not wanted.has(skill):
			e.skills.remove_available(skill)
			_granted.erase(skill)
	for skill: SkillDef in wanted:
		if not _granted.has(skill):
			e.skills.add_available(skill)
			_granted.append(skill)


## Grants [param passive] on [param e] under [param token] and remembers the token for [method revoke_passive].
func grant_passive(e: Entity, passive: PassiveDef, token: int) -> void:
	if e == null or e.passives == null or passive == null or _tokens.has(passive):
		return
	_tokens[passive] = token
	e.passives.grant(passive, token)


## Revokes [param passive] from [param e] when this state granted it (a phase's remove_passives).
func revoke_passive(e: Entity, passive: PassiveDef) -> void:
	if e == null or e.passives == null or not _tokens.has(passive):
		return
	e.passives.revoke(int(_tokens[passive]))
	_tokens.erase(passive)


## True when this state granted [param passive] and it is still granted.
func has_passive(passive: PassiveDef) -> bool:
	return _tokens.has(passive)


## Enters phase [param phase_index] (GDD §12.2 "Phases"): the phase number, the kit of that phase (its added and
## removed entries, its cooldowns), the phase's stat changes and its passives. Its banner, log line and on-enter rule
## are PhasePassive's. Nothing for a phase at or before the current one (a phase never reverts).
func enter_phase(e: Entity, phase_index: int) -> void:
	if phase_index <= phase:
		return
	var entered := def.phase_def(phase_index) if def != null else null
	phase = phase_index
	apply_kit(e)
	if entered == null or e == null:
		return
	if e.stats != null:
		for grant: StatGrant in entered.stat_changes:
			if grant == null or grant.stat == null:
				continue
			var target := e.stats.stat(grant.stat)
			if target != null:
				target.add_modifier(StatModifier.new(grant.value, grant.mod_type, _stat_source))
	for passive: PassiveDef in entered.remove_passives:
		revoke_passive(e, passive)
	for passive: PassiveDef in entered.add_passives:
		grant_passive(e, passive, PHASE_PASSIVE_TOKEN - _tokens.size())


# The skill [param entry] casts in the current phase: its own, or a copy with the phase's cooldown (same id).
func _skill_for(entry: BossKitEntry) -> SkillDef:
	var skill := entry.skill
	var cooldown := entry.cooldown_for(phase)
	if cooldown == skill.cooldown_turns:
		return skill
	var key := "%s:%d" % [skill.id, cooldown]
	if not _copies.has(key):
		var copy := skill.duplicate() as SkillDef
		copy.cooldown_turns = cooldown
		_copies[key] = copy
	return _copies[key] as SkillDef
