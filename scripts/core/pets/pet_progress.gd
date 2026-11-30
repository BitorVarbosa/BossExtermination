class_name PetProgress
extends RefCounted
## A pet's XP and levels on its record (DECISIONS PE9; ARCHITECTURE §31.3): half of a member's gain by the hero's level
## curve, up to PetRules.max_level. Pure over a record, so the leave commit's candidate and the live run reach the same
## levels; Party.grant_xp applies the same levels to the pet's entity (PetBuilder.apply_level).
##
## Amended (milestone 22 step 6, DECISIONS LV28, PE9 as amended; ARCHITECTURE §41.3): under level rules a pet levels up
## to its owner's level instead of PetRules.max_level (retired: read only without level rules), so a level-40 hero's pet
## reaches level 40; its health and damage then follow the minion budget at its level (PetBuilder).


## The XP a pet gains when a member gains [param member_gain] (MemberProgress.gain_for): the rules' percent of it,
## rounded half to even; 0 without rules or for nothing.
static func gain_for(member_gain: int, rules: PetRules) -> int:
	if member_gain <= 0 or rules == null:
		return 0
	return maxi(0, Num.round_to_int(float(member_gain) * float(clampi(rules.xp_percent, 0, 100)) / 100.0))


## Adds [param gained] XP to [param record] by [param curve] and returns the levels gained (0 without a record, a
## curve, rules or XP). The cap is the lower of the rules' and the curve's; at it the XP stays 0. Amended (step 6):
## with [param owner_level] above 0 (under level rules) the cap is the owner's level (and the curve's), not the rules'.
static func add_xp(record: PetRecord, gained: int, curve: LevelCurve, rules: PetRules, owner_level: int = 0) -> int:
	if record == null or gained <= 0 or curve == null or rules == null:
		return 0
	var cap := cap_of(curve, rules, owner_level)
	if record.level >= cap:
		record.xp = 0
		return 0
	record.xp += gained
	var levels := 0
	while record.level < cap:
		var needed := curve.xp_for_next(record.level)
		if record.xp < needed:
			break
		record.xp -= maxi(0, needed)
		record.level += 1
		levels += 1
	if record.level >= cap:
		record.xp = 0
	return levels


## Addition (step 6, LV28): the highest level a pet reaches: its owner's [param owner_level] (above 0, under level
## rules), else [member PetRules.max_level]; never above [param curve]'s cap; at least 1.
static func cap_of(curve: LevelCurve, rules: PetRules, owner_level: int = 0) -> int:
	var top := owner_level if owner_level > 0 else (rules.max_level if rules != null else 1)
	return maxi(1, mini(top, curve.max_level if curve != null else top))


## Addition (step 6, LV28): the owner's level a pet's cap reads in [param game] for a hero of [param hero_level]: the
## hero's level under level rules, 0 (the rules' max_level) without them.
static func owner_cap(game: GameConfig, hero_level: int) -> int:
	return maxi(1, hero_level) if game != null and game.levels != null else 0
