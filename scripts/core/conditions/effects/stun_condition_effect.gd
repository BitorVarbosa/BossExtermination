class_name StunConditionEffect
extends ConditionEffect
## A stun (DECISIONS CU22, CU35; ARCHITECTURE §35.3): Stunned and its looks (Frozen, Petrified, Asleep, Dazed). Its
## stacks are turns: a monster holding it at the start of its turn loses that turn (TurnSystem makes its decision a
## Wait; its awareness still updates), and the tick takes a stack. Hurting it does not end it. It holds monsters only:
## applied to an entity of the player's faction it is refused with [constant UNAFFECTED] (the immune popup's style)
## and nothing is applied, so no player turn is ever skipped (X12).

## The popup of a stun refused on the party.
const UNAFFECTED := "Unaffected"


## [constant UNAFFECTED] for a host of the player's faction. BE phase B2 (GDD §7.11 rule 8, §5.3): also for a hunt's
## boss (Entity.boss_def) and a boss structure, which are immune; DD's own bosses keep DD's rule.
func refusal(host: Entity, _run: RunSession) -> String:
	if host == null:
		return ""
	if host.faction == Enums.Faction.PLAYER or host.boss_def != null or host.is_structure():
		return UNAFFECTED
	return ""


## "Loses its turns (monsters only)".
func describe(_stacks: int) -> String:
	return "Loses its turns (monsters only)"


## "Frozen 2 turns (monsters only)" (UI_DESIGN 28.4: "Stunned 2 turns (monsters only)").
func applied_line(def: ConditionDef, stacks: int) -> String:
	var condition_name := CombatText.def_name(def) if def != null else "Stunned"
	return "%s %s (monsters only)" % [condition_name, SkillText.turns(maxi(stacks, 1))]


## True when [param e] holds a stun now (any condition with a StunConditionEffect and at least one stack).
static func holds(e: Entity) -> bool:
	if e == null or e.conditions == null or e.conditions.is_empty():
		return false
	for inst: ConditionInstance in e.conditions.instances():
		if inst.def == null or inst.stacks <= 0:
			continue
		for effect: ConditionEffect in inst.def.effects:
			if effect is StunConditionEffect:
				return true
	return false
