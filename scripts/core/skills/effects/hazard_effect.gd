class_name HazardEffect
extends SkillEffect
## Leaves damaging ground on the cast's area (milestone 22 step 3, the user's change of 2026-11-09 to DECISIONS LV15:
## bosses "placing terrains that damage the player"; ARCHITECTURE §41.4): each walkable cell of step 0's area gets a
## hazard (Hazards.place) that burns the caster's enemies starting a turn on it for [member rounds] rounds. Its damage
## is [member damage] × the caster's damage factors (DamageFactorPassive.total_factor: its level's, its powers'),
## taken when it is cast, so the ground burns as hard as the boss hits. Draws nothing.

## The prop each burning cell shows (a non-blocking NEUTRAL template).
@export var template: EntityTemplate
## How many rounds the ground burns.
@export var rounds: int = 4
## The damage a turn before the caster's factors.
@export var damage: float = 8.0
## Its element.
@export var element: ElementDef


## Places the hazards on the area's walkable cells (Hazards.place).
func apply(ctx: EffectContext) -> void:
	if ctx == null or ctx.run == null or template == null:
		return
	var amount := damage * DamageFactorPassive.total_factor(ctx.caster)
	Hazards.place(ctx.run, ctx.dungeon_floor(), ctx.aoe_cells(0), template, rounds, amount, element, ctx.caster,
			ctx.skill)


## It harms the caster's enemies, so the AI casts it as an attack (SkillDef.is_offensive).
func is_offensive() -> bool:
	return true


## "Leaves burning ground: 8 Fire a turn for 4 rounds."
func describe() -> String:
	var element_name := element.display_name if element != null else "damage"
	return "Leaves burning ground: %d %s a turn for %d rounds." % [roundi(damage), element_name, rounds]


## [method describe] with the caster's factors.
func describe_for(_skill: SkillDef, caster: Entity) -> String:
	var element_name := element.display_name if element != null else "damage"
	return "Leaves burning ground: %d %s a turn for %d rounds." % [
		roundi(damage * DamageFactorPassive.total_factor(caster)), element_name, rounds]
