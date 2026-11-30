class_name GuildConfig
extends Resource
## The guild's content and numbers (DECISIONS GU; ARCHITECTURE §20.3), referenced by GameConfig.guild
## (data/guild/guild_config.tres). Every first-pass number of the proposal lives here for the balance pass.

## Every archetype, in applicant-board order (the board shuffles them from this order).
@export var archetypes: Array[CompanionArchetypeDef] = []
## Every trait, in draw order.
@export var traits: Array[TraitDef] = []
## Addition (DECISIONS EN10; ARCHITECTURE §32.3): traits never rolled for the day's board (a freed prisoner's
## Grateful); [method trait_def] finds them too, so a record carrying one reads it as any trait.
@export var extra_traits: Array[TraitDef] = []
## Applicant name tables by body.
@export var name_tables: Array[NameTableDef] = []
## The build phase of the milestone (GU1): archetypes of a later phase are not offered, and later-phase rules stay off.
@export var phase: int = 1
## Every contract definition, in draw order (GU14, phase 2; ContractBoard shuffles them from this order).
@export var contracts: Array[ContractDef] = []
## Contracts posted a day, each with a different goal (GU14).
@export var contracts_per_day: int = 3
## Ledger entries a profile keeps, the newest (GU18, phase 2).
@export var ledger_keep: int = 20
## The most members a roster holds (GU4).
@export var roster_cap: int = 6
## The hero level that opens each party slot, in slot order (GU19).
@export var slot_levels: PackedInt32Array = PackedInt32Array([1, 4, 8])
## The most members a run takes in this phase (2 in phase 1, 3 from phase 3).
@export var max_party: int = 2
## Applicants a day (GU15).
@export var applicants_per_day: int = 3
## The applicants' level offsets from the hero's level, one each in a seeded order (GU15).
@export var level_offsets: PackedInt32Array = PackedInt32Array([-1, 0, 2])
## The wage's linear factor: wage = linear × L + L² / square_divisor (GU11).
@export var wage_linear: int = 2
## The wage's square divisor.
@export var wage_square_divisor: int = 5
## Bench pay = ceil(wage / bench_divisor) (GU11).
@export var bench_divisor: int = 4
## Runs owed before a member leaves (GU13, phase 2).
@export var owed_limit: int = 3
## Recovery fee per level (GU17, phase 2).
@export var recovery_per_level: int = 5
## Retraining fee per level (GU17, phase 2).
@export var retrain_per_level: int = 10
## The condition Challenge applies (GU8, GU23): its victim targets the taunter.
@export var taunt_condition: ConditionDef
## Proposed addition (GU8, phase 3): the condition Vanish applies; no enemy perceives a member carrying it.
@export var hidden_condition: ConditionDef
## The PLAYER-faction template every member entity uses (kind "member", no enemy brain).
@export var member_template: EntityTemplate
## Belt slots per member (GU26).
@export var belt_slots: int = 3
## The HP fraction a member drinks a belt potion at (GU25).
@export var belt_threshold: float = 0.35
## The HP fraction a member without a potion retreats at (GU25).
@export var retreat_threshold: float = 0.25
## Follow keeps a member within this many cells of the hero (GU21).
@export var follow_radius: int = 2
## Under Follow a member never chases more than this many cells from the hero (GU25).
@export var leash: int = 6
## The runs a member must have come on before it can marry the hero (DECISIONS MA2).
@export var marriage_runs: int = 10
## The spouse's wage as a percent of its wage (MA4); its bench pay and bout pay follow.
@export var spouse_wage_percent: int = 50
## The first wedding's fee (MA3).
@export var wedding_fee: int = 100
## Each of the hero's divorces multiplies the next wedding's fee by this percent (MA3, MA11).
@export var wedding_growth_percent: int = 200
## Addition (DECISIONS AT20; amends GU7): the attribute points a member gets a level, spent by its focus
## (PointAllocator); a record whose points differ from (level − 1) × this at load is re-spread.
@export var points_per_level: int = 2


## The archetype whose id is [param archetype_id], or null.
func archetype(archetype_id: String) -> CompanionArchetypeDef:
	for def: CompanionArchetypeDef in archetypes:
		if def != null and String(def.id) == archetype_id:
			return def
	return null


## The trait whose id is [param trait_id], or null. Addition (DECISIONS EN10): [member extra_traits] after
## [member traits].
func trait_def(trait_id: String) -> TraitDef:
	for def: TraitDef in traits:
		if def != null and String(def.id) == trait_id:
			return def
	for def: TraitDef in extra_traits:
		if def != null and String(def.id) == trait_id:
			return def
	return null


## The archetypes the applicant board offers now: those of [member phase] or below, in [member archetypes] order.
func offered_archetypes() -> Array[CompanionArchetypeDef]:
	var out: Array[CompanionArchetypeDef] = []
	for def: CompanionArchetypeDef in archetypes:
		if def != null and def.phase <= phase:
			out.append(def)
	return out


## The names for [param body_id]: the first table that serves the body, else the first table, else none.
func names_for(body_id: String) -> PackedStringArray:
	for table: NameTableDef in name_tables:
		if table != null and table.body_ids.has(body_id) and not table.names.is_empty():
			return table.names
	for table: NameTableDef in name_tables:
		if table != null and not table.names.is_empty():
			return table.names
	return PackedStringArray()


## The party slots open to a hero of [param level] (GU19): one per reached slot level, at most [member max_party].
func slots_for_level(level: int) -> int:
	var count := 0
	for needed: int in slot_levels:
		if level >= needed:
			count += 1
	return mini(count, max_party)


## True when the rules of [param needed_phase] are on (GU1).
func has_phase(needed_phase: int) -> bool:
	return phase >= needed_phase
