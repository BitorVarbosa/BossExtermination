class_name MemberSkills
extends RefCounted
## A guild member's skill book and the player's requests that it cast from it (DECISIONS MS1 to MS9; ARCHITECTURE
## §45.2). Pure rules, shared by the skill book (in a run and on the Guild's member sheet), RunSession.request_cast,
## the CompanionBrain's request step and the orders menu's Cast… pages, so no screen offers what the command refuses
## and the AI casts exactly what was asked. Never instantiated.
##
## The book: the archetype's skills by level (known once the member's level reaches the unlock's), then the non-basic
## skills it has from elsewhere (its gear's grants), in the order it gained them. A request names a skill the member
## can use now and can pay for now (a cooldown may still run: the member casts when it ends, MS4), and its target by
## the skill's kind: none for a self skill, a living party member other than the caster for a skill aimed at allies,
## a hostile the party sees for one aimed at enemies.

## The kind of a skill that is cast on the caster's own cell.
const KIND_SELF := &"self"
## The kind of a skill aimed at an ally (an AllyPredicate, or no predicate and nothing offensive).
const KIND_ALLY := &"ally"
## The kind of a skill aimed at an enemy (offensive), an area skill included (centred on the enemy).
const KIND_ENEMY := &"enemy"
## A skill that cannot be asked for: a basic attack, a skill of several steps, a ground skill that harms nobody.
const KIND_NONE := &""

## The refusal for a skill that cannot be asked for.
const CANNOT_ASK_REASON := "That skill cannot be asked for."
## The refusal for an enemy target the party does not see.
const NO_ENEMY_REASON := "Choose an enemy you can see."
## The refusal for a skill aimed at someone without a target.
const NO_TARGET_REASON := "Choose a target."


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


## The skill book's "On its own" line of [param skill] for a member of [param archetype] (DECISIONS MS3:
## CompanionBehavior.usage_line), with the mana reserve's note on the archetype's reserve skill (GU25); "" without a
## behaviour.
static func usage_line(archetype: CompanionArchetypeDef, skill: SkillDef) -> String:
	if archetype == null or archetype.behavior == null or skill == null:
		return ""
	var line := archetype.behavior.usage_line(skill, archetype)
	if archetype.reserve_skill == skill and skill.mana_cost > 0:
		line += " Its other spells always leave the mana for one cast."
	return line


## The level [param archetype] learns [param skill] at, 0 when it never does (a gear skill).
static func unlock_level(archetype: CompanionArchetypeDef, skill: SkillDef) -> int:
	if archetype == null or skill == null:
		return 0
	var best := 0
	for unlock: SkillUnlock in archetype.unlocks:
		if unlock != null and unlock.skill == skill and (best == 0 or unlock.level < best):
			best = maxi(1, unlock.level)
	return best


## The kind of [param skill] for a request: [constant KIND_SELF], [constant KIND_ALLY], [constant KIND_ENEMY] (an
## offensive skill, or one whose step takes hostiles: Blink), or [constant KIND_NONE] when it cannot be asked for (a
## skill of several steps, a ground skill that harms nobody). A skill marked basic may be asked for when it is one of
## the archetype's (the Rogue's Venom Sting); the member's own basic attack is the Attack order's ([method reason]).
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


## Why [param member] cannot be asked to cast [param skill] now, before any target: "" when it can. A guild member
## of [param run]'s party, alive, with [param skill] available and its mana now; a cooldown is no refusal (MS4).
static func reason(run: RunSession, member: Entity, skill: SkillDef) -> String:
	if run == null or run.party == null or member == null or not member.is_alive() or not run.party.is_member(member) \
			or run.party.is_pet(member):
		return RunSession.NO_MEMBER_REASON
	# A basic attack is the Attack order's, unless the archetype teaches it as a skill (the Rogue's Venom Sting).
	if kind_of(skill) == KIND_NONE or (skill.is_basic and unlock_level(run.party.archetype_of(member), skill) == 0):
		return CANNOT_ASK_REASON
	if member.skills == null or not member.skills.is_available(skill):
		return "%s cannot cast %s yet." % [member.member_name, SkillText.skill_name(skill)]
	if skill.mana_cost > 0:
		var have := member.stats.mana.current if member.stats != null and member.stats.mana != null else 0.0
		if have < float(skill.mana_cost):
			return "Not enough mana: %s needs %d, %s has %s." % [SkillText.skill_name(skill), skill.mana_cost,
					member.member_name, Num.fmt(floorf(have * 10.0) / 10.0)]
	return ""


## The targets [param member] may be asked to cast [param skill] on, in the order the orders menu numbers them: none
## for a self skill; for an ally skill the living party members (the hero included) other than [param member] that its
## step accepts, the most wounded first (ties: the hero, then slot order); for an enemy skill the hostiles the party
## sees, nearest [param member] first (ties by entity id).
static func targets(run: RunSession, member: Entity, skill: SkillDef) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.party == null or member == null:
		return out
	match kind_of(skill):
		KIND_ALLY:
			var first := TargetResolver.step_of(skill, 0)
			var order := run.party.everyone()
			for e: Entity in order:
				if e == member or not e.is_alive():
					continue
				var accepted := first.predicate.accepts_entity(e, member, run) if first.predicate != null \
						else e.is_combatant() and e.faction == member.faction
				if accepted:
					out.append(e)
			out.sort_custom(func(a: Entity, b: Entity) -> bool:
				var fa := CompanionBrain.fraction_of(a)
				var fb := CompanionBrain.fraction_of(b)
				if not is_equal_approx(fa, fb):
					return fa < fb
				return order.find(a) < order.find(b))
		KIND_ENEMY:
			if run.queries == null:
				return out
			for e: Entity in run.queries.visible_hostiles():
				if e != null and e.is_alive() and member.is_hostile_to(e):
					out.append(e)
			out.sort_custom(func(a: Entity, b: Entity) -> bool:
				var da := Dir8.chebyshev(a.cell, member.cell)
				var db := Dir8.chebyshev(b.cell, member.cell)
				return da < db or (da == db and a.id < b.id))
	return out


## Why [param target] is not a target [param member] may be asked to cast [param skill] on: "" when it is (any target
## for a self skill, which ignores it).
static func target_reason(run: RunSession, member: Entity, skill: SkillDef, target: Entity) -> String:
	var kind := kind_of(skill)
	if kind == KIND_SELF:
		return ""
	if target == null:
		return NO_TARGET_REASON
	if targets(run, member, skill).has(target):
		return ""
	return SkillText.NEEDS_ALLY if kind == KIND_ALLY else NO_ENEMY_REASON


## The whole check of a request (RunSession.request_cast, the menus' rows): [method reason], [method target_reason],
## then, when nothing but the core's own rules stands in the way now (no cooldown running, the target in range and in
## sight), the core's refusal from where [param member] stands, so a heal on a full-health ally is refused at once
## ("Already at full health.") instead of lapsing later. "" when the request may be given.
static func request_reason(run: RunSession, member: Entity, skill: SkillDef, target: Entity) -> String:
	var why := reason(run, member, skill)
	if not why.is_empty():
		return why
	why = target_reason(run, member, skill, target)
	if not why.is_empty():
		return why
	if member.skills.cooldown_left(skill, CastValidator.round_of(run)) > 0:
		return ""
	var aimed := target != null and skill.needs_aim()
	if aimed and not CastValidator.check_aim(run, member, skill, 0, target.cell).is_empty():
		return ""
	var plan := CastPlan.at_entity(skill, target) if aimed else CastPlan.single(skill, member.cell)
	return CastValidator.validate(run, member, plan, false)


## How the log names [param e] in a request's line: "you" for the hero, a member's name, else "the Goblin".
static func name_of(run: RunSession, e: Entity) -> String:
	if e == null:
		return "the target"
	if run != null and e == run.player:
		return "you"
	if not e.member_name.is_empty():
		return e.member_name
	return "the " + e.display_name()


## The log line of a request cancelled (MS8): "Sylla's request is cancelled."
static func cancelled_line(member: Entity) -> String:
	return "%s's request is cancelled." % (member.member_name if member != null else "The member")


## The log line of a request given (DECISIONS MS8): "Sylla will cast Mend Ally on you.", "Brannoc will cast Guard."
static func asked_line(run: RunSession, member: Entity, skill: SkillDef, target: Entity) -> String:
	if kind_of(skill) == KIND_SELF or target == null:
		return "%s will cast %s." % [member.member_name, SkillText.skill_name(skill)]
	return "%s will cast %s on %s." % [member.member_name, SkillText.skill_name(skill), name_of(run, target)]
