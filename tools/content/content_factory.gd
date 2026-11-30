extends RefCounted
## One-line constructors for the content generator's phase scripts (tools/content/content_*.gd): targeting
## profiles, AoE shapes, skill effects, condition effects, item facets and stat lines. They keep the data tables
## readable, like the helpers of Unity's DefinitionFactory (content spec §2.4.5), but every value is explicit.
## Pure: each function returns a fresh, unsaved resource, so no two definitions share a sub-resource. Array
## parameters are plain Arrays copied into the typed fields with assign().


## The step-0 aim of a skill.
static func targeting(mode: Enums.TargetMode, max_range: int, los: bool,
		predicate: TargetPredicate = null) -> TargetingProfile:
	var profile := TargetingProfile.new()
	profile.mode = mode
	profile.max_range = max_range
	profile.requires_los = los
	profile.predicate = predicate
	return profile


## The aimed cell alone.
static func single_cell() -> SingleCellAoe:
	return SingleCellAoe.new()


## A Chebyshev square of side 2r+1 around the aim.
static func blast(radius_cells: int) -> RadiusAoe:
	var aoe := RadiusAoe.new()
	aoe.radius = radius_cells
	return aoe


## The melee bump of a basic attack.
static func lunge() -> LungeEffect:
	return LungeEffect.new()


## The missile of a ranged skill; its sprite is the skill's [member SkillDef.projectile].
static func projectile(tag: StringName) -> ProjectileTravelEffect:
	var effect := ProjectileTravelEffect.new()
	effect.projectile_tag = tag
	return effect


## One crit-capable hit of [param base] [param element] damage.
static func damage(base: float, element: ElementDef) -> DealDamageEffect:
	var effect := DealDamageEffect.new()
	effect.base_damage = base
	effect.element = element
	effect.can_crit = true
	effect.hits = 1
	return effect


## Adds [param stacks] of [param condition] to the targets, or to the caster only.
static func apply_condition(condition: ConditionDef, stacks: int, to_caster: bool = false) -> ApplyConditionEffect:
	var effect := ApplyConditionEffect.new()
	effect.condition = condition
	effect.stacks = stacks
	effect.apply_to_caster = to_caster
	return effect


## Restores [param amount] HP to the caster, or to each living target.
static func heal(amount: float, on_caster: bool = true) -> HealEffect:
	var effect := HealEffect.new()
	effect.amount = amount
	effect.heal_caster = on_caster
	effect.number_color = Color(0.4, 1.0, 0.4)
	return effect


## Summons up to [param count] copies of [param template] around the caster.
static func spawn_minion(template: EntityTemplate, count: int) -> SpawnMinionEffect:
	var effect := SpawnMinionEffect.new()
	effect.template = template
	effect.count = count
	return effect


## Damage over time: [param per_stack] [param element] damage per stack on each of the host's ticks.
static func tick_damage(element: ElementDef, per_stack: float) -> TickDamageConditionEffect:
	var effect := TickDamageConditionEffect.new()
	effect.element = element
	effect.flat_per_stack = per_stack
	effect.pct_max_hp_per_stack = 0.0
	return effect


## A FLAT modifier of [param per_stack] per stack on [param stat] while the condition lasts.
static func stat_modifier(stat: StatDef, per_stack: float) -> StatModifierConditionEffect:
	var effect := StatModifierConditionEffect.new()
	effect.stat = stat
	effect.value_per_stack = per_stack
	effect.mod_type = Enums.StatModType.FLAT
	return effect


## A persistent aura on the host while the condition lasts.
static func aura(attachment_id: StringName) -> SpawnVisualConditionEffect:
	var effect := SpawnVisualConditionEffect.new()
	effect.attachment_id = attachment_id
	return effect


## Every hit taken loses [param per_stack] per stack (DECISIONS G8).
static func damage_reduction(per_stack: float) -> DamageReductionConditionEffect:
	var effect := DamageReductionConditionEffect.new()
	effect.flat_per_stack = per_stack
	return effect


## A base-value line of a stat block.
static func stat_entry(stat: StatDef, value: float) -> StatEntry:
	var entry := StatEntry.new()
	entry.stat = stat
	entry.value = value
	return entry


## A resistance line of a stat block.
static func resistance(element: ElementDef, value: float) -> ResistanceEntry:
	var entry := ResistanceEntry.new()
	entry.element = element
	entry.value = value
	return entry


## A FLAT gear modifier ([code]+N[/code]).
static func flat(stat: StatDef, value: float) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = stat
	grant.value = value
	grant.mod_type = Enums.StatModType.FLAT
	return grant


## A PERCENT_ADD gear modifier ([param value] 0.2 = +20 %).
static func percent(stat: StatDef, value: float) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = stat
	grant.value = value
	grant.mod_type = Enums.StatModType.PERCENT_ADD
	return grant


## Lets copies share one bag slot.
static func stackable(max_stack: int) -> StackableFacet:
	var facet := StackableFacet.new()
	facet.max_stack = max_stack
	return facet


## Makes the item wearable in its [param category] slots with these grants.
static func equippable(category: Enums.SlotCategory, skills: Array = [], stats: Array = [],
		passives: Array = []) -> EquippableFacet:
	var facet := EquippableFacet.new()
	facet.category = category
	facet.granted_skills.assign(skills)
	facet.granted_stats.assign(stats)
	facet.granted_passives.assign(passives)
	return facet


## Makes the item cast [param skill] when used.
static func usable(skill: SkillDef, consume: bool = true) -> UsableFacet:
	var facet := UsableFacet.new()
	facet.use_skill = skill
	facet.consume_on_use = consume
	return facet


## The mana an item use costs (wands, DECISIONS G11).
static func mana_cost(cost: int) -> ManaCostFacet:
	var facet := ManaCostFacet.new()
	facet.cost = cost
	return facet


## A book or tome teaching [param skill].
static func teaches(skill: SkillDef) -> TeachesSkillFacet:
	var facet := TeachesSkillFacet.new()
	facet.skill = skill
	return facet


## The respec potion marker.
static func respec() -> RespecFacet:
	return RespecFacet.new()


## A weighted enemy of a spawn table.
static func spawn_entry(template: EntityTemplate, weight: float) -> SpawnEntry:
	var entry := SpawnEntry.new()
	entry.template = template
	entry.weight = weight
	return entry


## A weighted biome of a run config.
static func biome_entry(biome: BiomeDef, weight: float) -> BiomeEntry:
	var entry := BiomeEntry.new()
	entry.biome = biome
	entry.weight = weight
	return entry


## A weighted structure of a spawn table.
static func structure_entry(structure: StructureDef, weight: float) -> StructureEntry:
	var entry := StructureEntry.new()
	entry.structure = structure
	entry.weight = weight
	return entry


## One cell of a structure.
static func structure_cell(offset: Vector2i, template: EntityTemplate) -> StructureCell:
	var cell := StructureCell.new()
	cell.offset = offset
	cell.template = template
	return cell
