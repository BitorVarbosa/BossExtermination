class_name ChampionPowerDef
extends Definition
## One of a champion's powers (DECISIONS CH9, CH22; ARCHITECTURE §33.3), data/champions/power_<name>.tres: its weight
## in the draw, what it grants at the champion's spawn (a passive, a condition) and its line in the door's window.
## Content: shared and never changed at run time; [method make_passive] gives a per-champion copy of the passive.

## Its weight in a champion's power draw (CH4, CH9).
@export var weight: float = 1.0
## The passive granted at the spawn (a template, never changed: [method make_passive] copies it): Vampiric's,
## Thorny's, Mighty's DamageFactorPassive, Venomous's OnHitConditionPassive, Frenzied's FrenzyPassive; null for none.
@export var passive: PassiveDef
## The passive's amount on the first floor (Vampiric's heal, Thorny's damage); 0 leaves the copy's own amount.
@export var amount: int = 0
## The amount's growth per floor index, up to ChampionRules.power_floor_cap (CH22).
@export var amount_per_floor: int = 0
## The condition applied at the spawn (Stoneskin's cond.stoneskin); null for none.
@export var condition: ConditionDef
## The condition's stacks.
@export var stacks: int = 1
## Its line in the door's window and the champion's tooltip, after "Name: "; "%d" is the amount when the line has one
## ("heals %d HP with each hit that draws blood."). Its 16×16 icon in the window and the tooltip is the Definition's
## [member Definition.icon].
@export var line: String = ""


## The passive's amount on floor index [param floor_index] (CH22): [member amount] + [member amount_per_floor] × the
## index, the index capped at [param rules]' power_floor_cap (4 without rules).
func amount_at(floor_index: int, rules: ChampionRules) -> int:
	var cap := rules.power_floor_cap if rules != null else 4
	return amount + amount_per_floor * clampi(floor_index, 0, maxi(0, cap))


## Its line on floor index [param floor_index], the amount filled in when the line has a "%d".
func line_at(floor_index: int, rules: ChampionRules) -> String:
	if line.contains("%d"):
		return line % amount_at(floor_index, rules)
	return line


## A copy of [member passive] for one champion of floor index [param floor_index], its amount set when the power has
## one; null without a passive. The content is never changed.
func make_passive(floor_index: int, rules: ChampionRules) -> PassiveDef:
	if passive == null:
		return null
	var copy := passive.duplicate() as PassiveDef
	if amount > 0 and "amount" in copy:
		copy.set("amount", amount_at(floor_index, rules))
	return copy
