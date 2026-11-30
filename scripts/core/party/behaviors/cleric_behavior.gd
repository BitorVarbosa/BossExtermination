class_name ClericBehavior
extends CompanionBehavior
## The Cleric's rule table (DECISIONS GU8, GU25): Sanctuary when two or more party members within its reach are low;
## Mend Ally on the lowest other party member under [constant HEAL_AT] (the hero wins ties, then slot order); Purify
## on the first party member carrying a condition it removes; Bless on the party member with the most adjacent enemies
## who is not Guarded yet. Mend Ally is the archetype's mana reserve (CompanionArchetypeDef.reserve_skill). It fights
## with the brain's generic pick. Amended (2026-11-14, DECISIONS UL6, the user's word): out of a fight (no enemy known
## to the party) Mend Ally tops up the most wounded other party member below its Max Health ([constant TOP_UP_AT]), so
## the party heals to full while it walks or rests instead of the player asking for each cast.

## Proposed: the HP fraction under which a party member counts as low (Mend Ally, Sanctuary).
const HEAL_AT := 0.6
## Proposed: the low party members within Sanctuary's reach that make it worth casting.
const SANCTUARY_LOW := 2
## Addition (DECISIONS UL6): Mend Ally's mark out of a fight: anyone below full health (Mend Ally costs no mana).
const TOP_UP_AT := 1.0

@export var mend_ally: SkillDef
@export var bless: SkillDef
@export var purify: SkillDef
@export var sanctuary: SkillDef


## Addition (DECISIONS MS3): the Cleric's rules in words.
func own_usage(skill: SkillDef) -> String:
	var low := roundi(HEAL_AT * 100.0)
	if skill == sanctuary:
		return "when %d or more of the party within its reach are under %d %% HP." % [SANCTUARY_LOW, low]
	if skill == mend_ally:
		return "on the most wounded other party member under %d %% HP in a fight, below full health out of one " % low \
				+ "(you first among equals)."
	if skill == purify:
		return "on the first other party member carrying a condition it removes."
	if skill == bless:
		return "on the other party member with the most enemies beside it, if not blessed yet."
	return ""


func support(brain: CompanionBrain) -> Action:
	if sanctuary != null and _low_in_reach(brain) >= SANCTUARY_LOW and brain.can_use_self(sanctuary):
		return brain.cast_self(sanctuary)
	var wounded := _lowest_other(brain, heal_mark(brain))
	if mend_ally != null and wounded != null and brain.can_use_at(mend_ally, wounded.cell):
		return brain.cast_at(mend_ally, wounded.cell)
	if purify != null:
		for ally: Entity in brain.party_members():
			if ally != brain.self_entity and brain.can_use_at(purify, ally.cell):
				return brain.cast_at(purify, ally.cell)
	var pressed := _most_pressed(brain)
	if bless != null and pressed != null and brain.can_use_at(bless, pressed.cell):
		return brain.cast_at(bless, pressed.cell)
	return null


# The party members (the Cleric included) under HEAL_AT within Sanctuary's reach.
func _low_in_reach(brain: CompanionBrain) -> int:
	var reach := _sanctuary_reach()
	var count := 0
	for e: Entity in brain.party_members():
		if Dir8.chebyshev(e.cell, brain.self_entity.cell) <= reach and CompanionBrain.fraction_of(e) < HEAL_AT:
			count += 1
	return count


func _sanctuary_reach() -> int:
	for effect: SkillEffect in sanctuary.effects:
		var heal := effect as PartyHealEffect
		if heal != null:
			return heal.radius
	return 0


## Addition (DECISIONS UL6): Mend Ally's mark for [param brain]'s member now: [constant HEAL_AT] while the party knows
## an enemy, [constant TOP_UP_AT] out of a fight.
static func heal_mark(brain: CompanionBrain) -> float:
	return HEAL_AT if not brain.known_enemies().is_empty() else TOP_UP_AT


# The other party member with the lowest HP fraction under [param mark] (the hero first among equals), or null.
func _lowest_other(brain: CompanionBrain, mark: float = HEAL_AT) -> Entity:
	var best: Entity = null
	var lowest := mark
	for e: Entity in brain.party_members():
		if e == brain.self_entity:
			continue
		var fraction := CompanionBrain.fraction_of(e)
		if fraction < lowest:
			best = e
			lowest = fraction
	return best


# The other party member with the most known enemies adjacent who is not Guarded by Bless yet, or null.
func _most_pressed(brain: CompanionBrain) -> Entity:
	var best: Entity = null
	var most := 0
	for ally: Entity in brain.party_members():
		if ally == brain.self_entity or brain.has_condition_from(ally, bless):
			continue
		var count := 0
		for e: Entity in brain.known_enemies():
			if Dir8.chebyshev(e.cell, ally.cell) <= 1:
				count += 1
		if count > most:
			best = ally
			most = count
	return best
