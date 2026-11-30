class_name CompanionArchetypeDef
extends Definition
## A member archetype (DECISIONS GU5-GU8; ARCHITECTURE §20.3): its stat block, its growth per level, its two focus
## builds, its skills by level, its starting kit and belt. Members store the archetype by id. Phase 1 ships the
## Guardian, the Ranger and the Arcanist; the Rogue and the Cleric come with phase 3 ([member phase]).

## The stat block a level-1 member starts from (HP, MP, STR, DEX, INT, Attack; GU5).
@export var base_stats: StatBlockDef
## Max HP added per level after the first (GU6: member-only toughness).
@export var hp_per_level: float = 0.0
## Max MP added per level after the first.
@export var mp_per_level: float = 0.0
## The two focus builds the player can choose from (GU7); the first is the default.
@export var focus_builds: Array[FocusBuildDef] = []
## Skills learned by level (GU8), in level order.
@export var unlocks: Array[SkillUnlock] = []
## Equippable items placed in the member's slots when it is created (StartingKit.slots_for's rules).
@export var starting_items: Array[ItemDef] = []
## Consumables placed in the member's belt when it is created, one per entry (GU26).
@export var belt_items: Array[ItemDef] = []
## The member AI's rule table (GU25; added by slice 4): it orders and fills the Support and Fight steps; null = the
## brain's generic fight.
@export var behavior: CompanionBehavior
## The basic attack with nothing in hand (Fists).
@export var default_basic: SkillDef
## True for an archetype that fights from range (the Ranger): it keeps 3 to 5 cells away (GU25).
@export var is_ranged: bool = false
## The skill whose mana a caster keeps in reserve (GU25: one Frost Bolt for the Arcanist); null = none.
@export var reserve_skill: SkillDef
## The build phase that ships it (GU1); the applicant board only offers archetypes of GuildConfig.phase or below.
@export var phase: int = 1
## The applicant card's one-line read ("Hits from range and keeps out of reach.").
@export var blurb: String = ""


## The skills a member of this archetype knows at [param level], in unlock order.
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
