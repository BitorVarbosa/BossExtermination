class_name CompanionBehavior
extends Resource
## An archetype's rule table for the member AI (DECISIONS GU25; ARCHITECTURE §20.6): it only orders and fills the
## priority list's Support and Fight steps; CompanionBrain walks the list (survive, the order, support, fight, position,
## wait) and owns every primitive. Stateless and shared through the archetype's resource, as EnemyBehavior is: a new
## archetype needs a new behaviour, never a brain edit. This base class supports nobody and fights with the brain's
## generic pick (the nearest enemy, the first ready attack).


## Addition (CU38): the HP fraction under which an extra heal goes to a party member (the Cleric's mark, GU25).
const EXTRA_HEAL_AT := 0.6
## Addition (CU38): how close an enemy must be for a self buff to be worth casting.
const EXTRA_BUFF_REACH := 2

## Addition (DECISIONS CU20, CU38; ARCHITECTURE §35.3): the hero spells the archetype learns at levels 13, 16 and 20
## (its unlocks grant them); the member uses the ones it knows where its rules use their own spells, the strongest
## ready one first ([method extra_support], [method extra_fight]).
@export var extra_spells: Array[SkillDef] = []


## The Support step's action, or null to fall through to Fight.
func support(_brain: CompanionBrain) -> Action:
	return null


## The Fight step's action against [param targets] (the enemies the stance and the leash allow, by entity id), or null
## to let the brain fight the nearest of them its generic way.
func fight(_brain: CompanionBrain, _targets: Array[Entity]) -> Action:
	return null


## True when the member fights from range: it keeps 3 to 5 cells away, steps back from an adjacent enemy and prefers
## cells far from known enemies (GU25). The archetype's flag by default.
func keeps_range(brain: CompanionBrain) -> bool:
	return brain.archetype != null and brain.archetype.is_ranged


## The member's preferred attacks against [param target], best first (the brain tries each, then any other ready
## attack, then the basic attack). None by default.
func preferred_attacks(_brain: CompanionBrain, _target: Entity) -> Array[SkillDef]:
	return []


## Addition (CU38): the extra spells the member knows and may cast, strongest first: by the damage of their hits, then
## by their mana cost (a higher power band), then in the list's order.
func known_extras(brain: CompanionBrain) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	var me := brain.self_entity
	if me == null or me.skills == null:
		return out
	for skill: SkillDef in extra_spells:
		if skill != null and me.skills.knows(skill) and me.skills.is_available(skill):
			out.append(skill)
	var order := {}
	for i in out.size():
		order[out[i]] = i
	out.sort_custom(func(a: SkillDef, b: SkillDef) -> bool:
		var sa := strength(a)
		var sb := strength(b)
		if sa != sb:
			return sa > sb
		if a.mana_cost != b.mana_cost:
			return a.mana_cost > b.mana_cost
		return int(order[a]) < int(order[b]))
	return out


## Addition (DECISIONS MS3; ARCHITECTURE §45.2): when the member casts [param skill] by itself, in one sentence for its
## skill book's tooltip: the archetype's own rule ([method own_usage]), else CU38's for an extra spell, else the
## brain's generic use (a member fighting from range shoots any other ready single-target attack, GU25), else that it
## never does. [param archetype] is the member's. Amended (2026-11-14, DECISIONS UL9): a skill its gear grants (none of
## the archetype's unlocks) says the gear rule ([method gear_usage]).
func usage_line(skill: SkillDef, archetype: CompanionArchetypeDef) -> String:
	if skill == null:
		return ""
	var own := own_usage(skill)
	if not own.is_empty():
		return own
	if extra_spells.has(skill):
		return _extra_usage(skill)
	if archetype != null and not _unlocks(archetype, skill):
		return gear_usage(skill)
	var first := TargetResolver.step_of(skill, 0)
	var single := first != null and (first.aoe == null or first.aoe.describe().is_empty())
	if fights_from_range(archetype) and skill.is_offensive() and skill.needs_aim() and single:
		return "at the enemy it fights, when nothing it prefers is ready."
	return "never. Ask for it."


## Addition (DECISIONS UL9): the rule a member casts a skill its gear grants by (CompanionBrain's gear steps), in one
## sentence: a single-target attack at the enemy it fights, an ally heal on the most wounded other under
## [constant EXTRA_HEAL_AT], a self heal under it, a self buff when an enemy is near, each keeping
## CompanionBrain.GEAR_MANA_KEEP of its mana; anything else never.
static func gear_usage(skill: SkillDef) -> String:
	var keep := " Its gear's spells keep %d %% of its mana." % roundi(CompanionBrain.GEAR_MANA_KEEP * 100.0)
	var first := TargetResolver.step_of(skill, 0)
	if first == null:
		return "never. Ask for it."
	var on_self := first.mode == Enums.TargetMode.SELF
	if skill.is_offensive():
		if skill.needs_aim():
			return "at the enemy it fights, when nothing it prefers is ready (an area only where it spares the party)." 					+ keep
		return "never. Ask for it."
	if skill.heals():
		if on_self:
			return "heals itself under %d %% HP." % roundi(EXTRA_HEAL_AT * 100.0) + keep
		return "heals the most wounded other party member under %d %% HP." % roundi(EXTRA_HEAL_AT * 100.0) + keep
	if on_self and _buffs_self(skill):
		return "raises it when an enemy comes within %d cells and it is not up yet." % EXTRA_BUFF_REACH + keep
	return "never. Ask for it."


## Addition (DECISIONS UL9): the public forms of the extra spells' helpers, for the brain's gear steps.
static func buffs_self(skill: SkillDef) -> bool:
	return _buffs_self(skill)


static func enemy_near(brain: CompanionBrain) -> bool:
	return _enemy_near(brain)


static func most_wounded_other(brain: CompanionBrain) -> Entity:
	return _most_wounded_other(brain)


# DECISIONS UL9: whether [param archetype]'s unlocks (its own kit, the extra spells among them) list [param skill].
static func _unlocks(archetype: CompanionArchetypeDef, skill: SkillDef) -> bool:
	for unlock: SkillUnlock in archetype.unlocks:
		if unlock != null and unlock.skill == skill:
			return true
	return false


## Addition (MS3): the archetype's own rule for [param _skill] in one sentence, "" when its rules do not name it. None
## by default.
func own_usage(_skill: SkillDef) -> String:
	return ""


## Addition (MS3): true when the archetype fights from range (it keeps 3 to 5 cells away), without a brain: the
## archetype's flag by default, as [method keeps_range].
func fights_from_range(archetype: CompanionArchetypeDef) -> bool:
	return archetype != null and archetype.is_ranged


# CU38's rule for an extra spell, as extra_support and extra_fight apply it.
func _extra_usage(skill: SkillDef) -> String:
	var on_self := skill.all_steps()[0].mode == Enums.TargetMode.SELF
	if not skill.is_offensive():
		if _heals(skill):
			if on_self:
				return "heals itself under %d %% HP." % roundi(EXTRA_HEAL_AT * 100.0)
			return "heals the most wounded other party member under %d %% HP." % roundi(EXTRA_HEAL_AT * 100.0)
		if on_self and _buffs_self(skill):
			return "raises it when an enemy comes within %d cells and it is not up yet." % EXTRA_BUFF_REACH
		return "never. Ask for it."
	if on_self:
		return "its strongest ready spell, when it would catch two or more enemies."
	if _spreads(skill.all_steps()[0]):
		return "its strongest ready spell, when it catches two or more enemies and no ally."
	return "its strongest ready spell, at the enemy with the lowest health in reach."


## Addition (CU38): the base damage of [param skill]'s hits (0 for a spell that deals none).
static func strength(skill: SkillDef) -> float:
	var total := 0.0
	for effect: SkillEffect in skill.effects:
		var hit := effect as DealDamageEffect
		if hit != null:
			total += hit.base_damage * float(maxi(hit.hits, 1))
	return total


## Addition (CU38): the Support step with the extra spells, after the archetype's own rules found nothing: a heal on the
## other party member furthest under [constant EXTRA_HEAL_AT] (an ally heal) or on the member itself (a self heal),
## else a self buff whose condition is down while a known enemy is within [constant EXTRA_BUFF_REACH] cells. Null when
## none applies.
func extra_support(brain: CompanionBrain) -> Action:
	var me := brain.self_entity
	for skill: SkillDef in known_extras(brain):
		if skill.is_offensive():
			continue
		var on_self := skill.all_steps()[0].mode == Enums.TargetMode.SELF
		if _heals(skill):
			if on_self:
				if CompanionBrain.fraction_of(me) < EXTRA_HEAL_AT and brain.can_use_self(skill):
					return brain.cast_self(skill)
				continue
			var wounded := _most_wounded_other(brain)
			if wounded != null and brain.can_use_at(skill, wounded.cell):
				return brain.cast_at(skill, wounded.cell)
			continue
		if on_self and _buffs_self(skill) and _enemy_near(brain) and not brain.has_condition_from(me, skill) \
				and brain.can_use_self(skill):
			return brain.cast_self(skill)
	return null


## Addition (CU38): the Fight step with the extra spells against [param targets], before the archetype's own rules: a
## spreading spell (a blast, a cone, an area around the member) where it catches two or more known enemies (GU25), else
## a bolt or a beam on the target with the lowest health it reaches. Null when none applies.
func extra_fight(brain: CompanionBrain, targets: Array[Entity]) -> Action:
	var me := brain.self_entity
	var weakest := targets.duplicate()
	weakest.sort_custom(func(a: Entity, b: Entity) -> bool:
		return CompanionBrain.fraction_of(a) < CompanionBrain.fraction_of(b))
	for skill: SkillDef in known_extras(brain):
		if not skill.is_offensive():
			continue
		var first := skill.all_steps()[0]
		if first.mode == Enums.TargetMode.SELF:
			if _enemies_caught(brain, skill, me.cell) >= 2 and brain.can_use_self(skill):
				return brain.cast_self(skill)
			continue
		if _spreads(first):
			for e: Entity in targets:
				if brain.can_use_at(skill, e.cell) and brain.area_catches(skill, e.cell) >= 2:
					return brain.cast_at(skill, e.cell)
			continue
		for e: Entity in weakest:
			if brain.can_use_at(skill, e.cell):
				return brain.cast_at(skill, e.cell)
	return null


# True for an area that spreads around its aim (a blast or a cone); a line is a beam aimed at one foe.
static func _spreads(first: TargetStep) -> bool:
	if first.aoe is ConeAoe:
		return true
	var blast := first.aoe as RadiusAoe
	return blast != null and blast.radius > 0


static func _heals(skill: SkillDef) -> bool:
	for effect: SkillEffect in skill.effects:
		if effect is HealEffect:
			return true
	return false


static func _buffs_self(skill: SkillDef) -> bool:
	for effect: SkillEffect in skill.effects:
		var apply := effect as ApplyConditionEffect
		if apply != null and apply.apply_to_caster and apply.condition != null and not apply.condition.is_harmful:
			return true
	return false


static func _enemy_near(brain: CompanionBrain) -> bool:
	for e: Entity in brain.known_enemies():
		if Dir8.chebyshev(e.cell, brain.self_entity.cell) <= EXTRA_BUFF_REACH:
			return true
	return false


# The other party member with the lowest HP fraction under EXTRA_HEAL_AT (the hero first among equals), or null.
static func _most_wounded_other(brain: CompanionBrain) -> Entity:
	var best: Entity = null
	var lowest := EXTRA_HEAL_AT
	for e: Entity in brain.party_members():
		if e == brain.self_entity:
			continue
		var fraction := CompanionBrain.fraction_of(e)
		if fraction < lowest:
			best = e
			lowest = fraction
	return best


# The known enemies a SELF area of [param skill] around [param center] would catch (the member's own cell aside; its
# allies are spared by the faction rule, G16).
static func _enemies_caught(brain: CompanionBrain, skill: SkillDef, center: Vector2i) -> int:
	var cells := TargetResolver.cells(skill, 0, center, brain.current_floor, center)
	var count := 0
	for e: Entity in brain.known_enemies():
		if cells.has(e.cell):
			count += 1
	return count
