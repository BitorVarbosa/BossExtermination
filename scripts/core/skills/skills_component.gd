class_name SkillsComponent
extends RefCounted
## What an entity can cast (skills spec §2.20-2.23, §3.10-3.11; ARCHITECTURE §5.3): the available skills, refcounted so
## the default basic, innate skills, gear grants and learned skills may overlap; the learned skills (the only ones
## saved); the basic attack (a weapon's override, else the default); and cooldowns stored as ready rounds: a cast with
## cooldown C on round r is ready again on round r + C + 1, with no tick involved (DECISIONS G3; ARCHITECTURE §6.1).
##
## Cooldowns are keyed by skill id, so every source of a skill (a staff, a learned book) shares one, and they outlive
## the grant: an unequipped weapon's skill keeps cooling down (skills spec S-37). They are not saved (G3). The signals
## are notify-only (the HUD, the hotbar and the skill book listen); nothing in the simulation reacts to them.

## Emitted when a skill becomes available or stops being available (a refcount 0 <-> 1 transition).
signal available_changed
## Emitted when [method basic_attack] changes.
signal basic_changed
## Emitted when a cooldown starts.
signal cooldowns_changed
## Emitted when a skill is learned ([method learned] changed: the skill book and the profile sync read it).
signal learned_changed

## Proposed: the fallback basic attack (the template's basic_skill; the player's Fists). It is one source of its own
## availability, so it leads [method available] when the constructor sets it; replacing it moves that source to the
## new skill (and emits [signal basic_changed] when the basic attack changes).
var default_basic: SkillDef:
	set(value):
		if value == default_basic:
			return
		var before := basic_attack()
		var old := default_basic
		default_basic = value
		if old != null:
			remove_available(old)
		if value != null:
			add_available(value)
		if basic_attack() != before:
			basic_changed.emit()

# The available skills in first-acquisition order.
var _available: Array[SkillDef] = []
# The number of sources of each available skill (by instance).
var _sources: Dictionary[SkillDef, int] = {}
# The learned skills in learn order.
var _learned: Array[SkillDef] = []
# The weapon's basic attack (null = none).
var _basic_override: SkillDef
# Cooldown key (the skill id, or an instance key for a skill without one) -> the first round it is ready again.
var _ready_rounds: Dictionary[StringName, int] = {}


## Proposed: the skills of an entity whose fallback basic attack is [param basic] (made available first, so it leads
## [method available]).
func _init(basic: SkillDef = null) -> void:
	default_basic = basic


## The available skills in first-acquisition order (a skill removed and re-added goes last); a new array.
func available() -> Array[SkillDef]:
	return _available.duplicate()


## Adds one source of [param skill] (null is ignored); emits [signal available_changed] when it becomes available.
func add_available(skill: SkillDef) -> void:
	if skill == null:
		return
	var sources: int = _sources.get(skill, 0)
	_sources[skill] = sources + 1
	if sources == 0:
		_available.append(skill)
		available_changed.emit()


## Removes one source of [param skill]; emits [signal available_changed] when its last source goes. A skill without
## sources is ignored, so a revoke can never take a skill another source still grants (README F17).
func remove_available(skill: SkillDef) -> void:
	if skill == null or not _sources.has(skill):
		return
	var sources: int = _sources[skill]
	if sources > 1:
		_sources[skill] = sources - 1
		return
	_sources.erase(skill)
	_available.erase(skill)
	available_changed.emit()


## The basic attack: the override set by Equipment (the weapon's basic skill), else [member default_basic].
func basic_attack() -> SkillDef:
	return _basic_override if _basic_override != null else default_basic


## Sets the weapon's basic attack (null = back to [member default_basic]); emits [signal basic_changed] when
## [method basic_attack] changes. It does not touch [method available]: Equipment adds the weapon's skills itself.
func set_basic_override(skill: SkillDef) -> void:
	var before := basic_attack()
	_basic_override = skill
	if basic_attack() != before:
		basic_changed.emit()


## The learned skills in learn order (saved as the profile's known skills); a new array.
func learned() -> Array[SkillDef]:
	return _learned.duplicate()


## Learns [param skill] (a book, the starting loadout, a saved profile) and makes it available; false when it is null
## or already learned. Emits [signal learned_changed] on success.
func learn(skill: SkillDef) -> bool:
	if skill == null or knows(skill):
		return false
	_learned.append(skill)
	add_available(skill)
	learned_changed.emit()
	return true


## True when [param skill] has been learned (the same definition, or one with the same non-empty id). Gear grants do
## not count: a book of a skill the Fire Staff grants still teaches it for good.
func knows(skill: SkillDef) -> bool:
	if skill == null:
		return false
	for known: SkillDef in _learned:
		if known == skill or (not skill.id.is_empty() and known.id == skill.id):
			return true
	return false


## Rounds left before [param skill] is ready at [param round_index] (0 = ready). Cooldowns are keyed by skill id, so
## every source of a skill shares one.
func cooldown_left(skill: SkillDef, round_index: int) -> int:
	if skill == null:
		return 0
	var ready_at: int = _ready_rounds.get(_cooldown_key(skill), round_index)
	return maxi(ready_at - round_index, 0)


## Starts [param skill]'s cooldown for a cast on [param round_index]: ready again on round_index + cooldown_turns + 1
## (a no-op for cooldown 0, which never clears a running cooldown: skills spec S-36); emits [signal cooldowns_changed].
## Item casts never call it (DECISIONS G11).
func start_cooldown(skill: SkillDef, round_index: int) -> void:
	if skill == null or skill.cooldown_turns <= 0:
		return
	_ready_rounds[_cooldown_key(skill)] = round_index + skill.cooldown_turns + 1
	cooldowns_changed.emit()


## Proposed addition: the first round on which [param skill] is ready again after its last cast (0 when it never
## started a cooldown). The HUD's cooldown sweep is [code](ready_round - round_index) / cooldown_turns[/code].
func ready_round(skill: SkillDef) -> int:
	if skill == null:
		return 0
	return _ready_rounds.get(_cooldown_key(skill), 0)


## Proposed: true when [param skill] is available or is the current basic attack (CastValidator's availability rule,
## skills spec §3.11).
func is_available(skill: SkillDef) -> bool:
	return skill != null and (_sources.has(skill) or skill == basic_attack())


## Drops every skill and cooldown (Entity.dispose()) without emitting; [member default_basic] stays (a content
## reference, never part of a cycle).
func dispose() -> void:
	_available.clear()
	_sources.clear()
	_learned.clear()
	_basic_override = null
	_ready_rounds.clear()


# The cooldown key of [param skill]: its id, or a per-instance key for a skill without one (tests, hand-made skills;
# shipped skills always have ids, DECISIONS T5).
static func _cooldown_key(skill: SkillDef) -> StringName:
	if not skill.id.is_empty():
		return skill.id
	return StringName("#instance:%d" % skill.get_instance_id())
