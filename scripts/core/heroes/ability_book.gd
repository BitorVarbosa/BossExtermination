class_name AbilityBook
extends RefCounted
## A character's abilities by level (GDD §8.6-8.7; lifted from DD's MemberSkills.book and
## CompanionArchetypeDef.skills_at, GDD §18.4): which AbilityUnlocks a level knows, the Skills tab's rows (learned and
## locked), and learning them on an entity: an active is learned through SkillsComponent.learn, a passive granted
## through PassivesComponent.grant under its ability token ([method token_of]: −17000 − its index, GDD §8.6). The
## learned set is a pure function of the character and the level, never stored. Static and pure except
## [method learn_range], which changes the entity. Never instantiated.

## The grant token of the first ability's passive (GDD §8.6, §7.12: character abilities −17000 − index).
const TOKEN_BASE := -17000


## The grant token of the ability at [param index] of its character's list.
static func token_of(index: int) -> int:
	return TOKEN_BASE - index


## The abilities [param def] knows at [param level], in its list order (unlock level ≤ level).
static func learned_at(def: CharacterDef, level: int) -> Array[AbilityUnlock]:
	var out: Array[AbilityUnlock] = []
	if def == null:
		return out
	for unlock: AbilityUnlock in def.abilities:
		if unlock != null and unlock.is_valid() and unlock.level <= level:
			out.append(unlock)
	return out


## The abilities that unlock above [param from_level] and at most [param to_level], in list order (a level-up's).
static func unlocked_between(def: CharacterDef, from_level: int, to_level: int) -> Array[AbilityUnlock]:
	var out: Array[AbilityUnlock] = []
	if def == null:
		return out
	for unlock: AbilityUnlock in def.abilities:
		if unlock != null and unlock.is_valid() and unlock.level > from_level and unlock.level <= to_level:
			out.append(unlock)
	return out


## The active skills [param def] knows at [param level], in list order (DD's skills_at).
static func skills_at(def: CharacterDef, level: int) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	for unlock: AbilityUnlock in learned_at(def, level):
		if unlock.skill != null:
			out.append(unlock.skill)
	return out


## The Skills tab's rows of [param def] at [param level] (GDD §8.7), in unlock order:
## [code]{"ability": AbilityUnlock, "skill": SkillDef or null, "passive": PassiveDef or null, "level": int,
## "known": bool, "index": int, "levels_to_go": int}[/code] (levels_to_go 0 when known). Locked rows stay listed.
static func book(def: CharacterDef, level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	for i: int in def.abilities.size():
		var unlock := def.abilities[i]
		if unlock == null or not unlock.is_valid():
			continue
		var known := unlock.level <= level
		out.append({"ability": unlock, "skill": unlock.skill, "passive": unlock.passive, "level": maxi(1, unlock.level),
			"known": known, "index": i, "levels_to_go": 0 if known else unlock.level - level})
	return out


## The level [param def] learns [param skill] at, 0 when it never does.
static func unlock_level(def: CharacterDef, skill: SkillDef) -> int:
	if def == null or skill == null:
		return 0
	for unlock: AbilityUnlock in def.abilities:
		if unlock != null and unlock.skill == skill:
			return maxi(1, unlock.level)
	return 0


## The level [param def] gains [param passive] at, 0 when it never does.
static func passive_level(def: CharacterDef, passive: PassiveDef) -> int:
	if def == null or passive == null:
		return 0
	for unlock: AbilityUnlock in def.abilities:
		if unlock != null and unlock.passive == passive:
			return maxi(1, unlock.level)
	return 0


## Learns on [param hero] every ability of [param def] that unlocks above [param from_level] and at most
## [param to_level] (GDD §8.7: actives through SkillsComponent.learn, passives granted under [method token_of]); returns
## them in list order. Run start passes 0 and 1; a level-up passes the old and the new level.
static func learn_range(hero: Entity, def: CharacterDef, from_level: int, to_level: int) -> Array[AbilityUnlock]:
	var learned: Array[AbilityUnlock] = []
	if hero == null or def == null:
		return learned
	for i: int in def.abilities.size():
		var unlock := def.abilities[i]
		if unlock == null or not unlock.is_valid() or unlock.level <= from_level or unlock.level > to_level:
			continue
		if unlock.skill != null and hero.skills != null:
			hero.skills.learn(unlock.skill)
		elif unlock.passive != null and hero.passives != null:
			hero.passives.grant(unlock.passive, token_of(i))
		learned.append(unlock)
	return learned


## The display name of an ability ("Charge", "Second Wind").
static func name_of(unlock: AbilityUnlock) -> String:
	if unlock == null:
		return ""
	var def: Definition = unlock.passive
	if unlock.skill != null:
		def = unlock.skill
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
