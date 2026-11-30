class_name MemberSkills
extends RefCounted
## An archetype bearer's skill book (DECISIONS MS1 to MS9; ARCHITECTURE §45.2): the skills it knows and will know by
## level, and what kind of aim a skill takes. Pure rules. Never instantiated.
##
## The book: the archetype's skills by level (known once the bearer's level reaches the unlock's), then the non-basic
## skills it has from elsewhere (its gear's grants), in the order it gained them.
##
## BE phase A3: kept as a lift for BE's characters (GDD §18.4: [method book] becomes AbilityBook, the Skills tab's
## locked abilities). DD's requests that a guild member cast from its book went with the party.

## The kind of a skill that is cast on the caster's own cell.
const KIND_SELF := &"self"
## The kind of a skill aimed at an ally (an AllyPredicate, or no predicate and nothing offensive).
const KIND_ALLY := &"ally"
## The kind of a skill aimed at an enemy (offensive), an area skill included (centred on the enemy).
const KIND_ENEMY := &"enemy"
## A skill with no single aim: a skill of several steps, a ground skill that harms nobody.
const KIND_NONE := &""


## The book of [param member] (an entity of [param archetype], at [param level]), in order:
## [code]{"skill": SkillDef, "level": int, "known": bool, "gear": bool}[/code], the archetype's unlocks by level (a
## later row of the same skill is skipped), then its other non-basic available skills ([code]gear[/code] true,
## [code]level[/code] 0). [param member] may be null (the archetype's rows only, none known above [param level]).
static func book(archetype: CompanionArchetypeDef, member: Entity, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var listed: Array[SkillDef] = []
	if archetype != null:
		var unlocks := archetype.unlocks.duplicate()
		unlocks = unlocks.filter(func(u: SkillUnlock) -> bool: return u != null and u.skill != null)
		unlocks.sort_custom(func(a: SkillUnlock, b: SkillUnlock) -> bool: return a.level < b.level)
		for unlock: SkillUnlock in unlocks:
			if listed.has(unlock.skill):
				continue
			listed.append(unlock.skill)
			out.append({"skill": unlock.skill, "level": maxi(1, unlock.level), "known": unlock.level <= level,
					"gear": false})
	if member != null and member.skills != null:
		for skill: SkillDef in member.skills.available():
			if skill == null or skill.is_basic or listed.has(skill):
				continue
			listed.append(skill)
			out.append({"skill": skill, "level": 0, "known": true, "gear": true})
	return out


## The level [param archetype] learns [param skill] at, 0 when it never does (a gear skill).
static func unlock_level(archetype: CompanionArchetypeDef, skill: SkillDef) -> int:
	if archetype == null or skill == null:
		return 0
	var best := 0
	for unlock: SkillUnlock in archetype.unlocks:
		if unlock != null and unlock.skill == skill and (best == 0 or unlock.level < best):
			best = maxi(1, unlock.level)
	return best


## The kind of [param skill]'s aim: [constant KIND_SELF], [constant KIND_ALLY], [constant KIND_ENEMY] (an offensive
## skill, or one whose step takes hostiles: Blink), or [constant KIND_NONE] (a skill of several steps, a ground skill
## that harms nobody).
static func kind_of(skill: SkillDef) -> StringName:
	if skill == null or skill.all_steps().size() != 1:
		return KIND_NONE
	var first := TargetResolver.step_of(skill, 0)
	if first == null or first.mode == Enums.TargetMode.SELF:
		return KIND_SELF
	if first.predicate is AllyPredicate or (first.predicate == null and not skill.is_offensive()):
		return KIND_ALLY
	if first.predicate is HostilePredicate or skill.is_offensive():
		return KIND_ENEMY
	return KIND_NONE
