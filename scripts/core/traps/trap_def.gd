class_name TrapDef
extends Definition
## One of the five trap kinds (DECISIONS FR11; ARCHITECTURE §37.2), data/traps/trap_<name>.tres: its hidden prop, its
## weight in a floor's draw, its effect and the effect's numbers. Content: shared and never changed at run time; a
## floor's trap lives in its Trap (scripts/core/traps/trap.gd).

## What a trap does to its victim (FR11).
enum Effect {
	## Damage of [member health_share] of the victim's Max Health, rounded up, no resistance, never dodged.
	BLADE,
	## [member condition] (Entangled) for [member stacks] rounds.
	NET,
	## [member condition] (Poisoned), [member stacks] stacks.
	DART,
	## The victim is moved to the trap's paired cell (drawn with the floor, at least [member pair_steps] away).
	TELEPORT,
	## A noise of [member noise] cells at the trap: every enemy that hears it notices the party.
	ALARM,
}

## Its prop (FR7): a NEUTRAL entity that blocks nothing, never moves, is never a target, its kind tagged
## [constant Traps.KIND_TAG]; its drawing is the found trap's.
@export var template: EntityTemplate
## Its weight in a floor's kind draw (FR11).
@export var weight: float = 1.0
## Its effect.
@export var effect: Effect = Effect.BLADE
## BLADE: the share of the victim's Max Health it cuts (FR11: a quarter).
@export var health_share: float = 0.25
## NET and DART: the condition it applies (cond.entangled, cond.poisoned).
@export var condition: ConditionDef
## NET and DART: how many stacks of [member condition] (2 rounds, 3 stacks).
@export var stacks: int = 0
## ALARM: the noise's reach in cells (Chebyshev, through walls, as every noise: DECISIONS ST3).
@export var noise: int = 12
## TELEPORT: the fewest steps between the trap and its paired cell (FR11).
@export var pair_steps: int = 15
## Its effect in one line, for the hover and the Inspect window (UI_DESIGN 30.2: "Cuts for a quarter of its victim's
## health.").
@export var summary: String = ""
