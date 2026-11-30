class_name CompanionArchetypeDef
extends Definition
## An archetype (DECISIONS GU5-GU8; ARCHITECTURE §20.3): its stat block, its growth per level, its focus builds and
## its skills by level.
##
## BE phase A3: kept as a lift for BE's characters (GDD §18.4: [method skills_at] becomes CharacterDef's abilities by
## level). DD's guild members, their behaviours, kits, belts, phases and applicant cards went with the guild, and so
## did the archetypes' content files.

## The stat block a level-1 bearer starts from (HP, MP, STR, DEX, INT, Attack; GU5).
@export var base_stats: StatBlockDef
## Max HP added per level after the first (GU6).
@export var hp_per_level: float = 0.0
## Max MP added per level after the first.
@export var mp_per_level: float = 0.0
## The focus builds to choose from (GU7); the first is the default.
@export var focus_builds: Array[FocusBuildDef] = []
## Skills learned by level (GU8), in level order.
@export var unlocks: Array[SkillUnlock] = []
## The basic attack with nothing in hand (Fists).
@export var default_basic: SkillDef


## The skills a bearer of this archetype knows at [param level], in unlock order.
func skills_at(level: int) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	for unlock: SkillUnlock in unlocks:
		if unlock != null and unlock.skill != null and unlock.level <= level:
			out.append(unlock.skill)
	return out


## The focus build whose id is [param focus_id], else the first one (the default), else null.
func focus(focus_id: String) -> FocusBuildDef:
	for build: FocusBuildDef in focus_builds:
		if build != null and String(build.id) == focus_id:
			return build
	return focus_builds[0] if not focus_builds.is_empty() else null
