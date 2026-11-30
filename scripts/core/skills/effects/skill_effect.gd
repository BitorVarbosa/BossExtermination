class_name SkillEffect
extends Resource
## One link of a skill's ordered effect chain ([member SkillDef.effects]). The same resource is shared by every
## skill, item use and enemy that references it (skills spec §2.17, §2.25), so it keeps no per-cast state: its
## behaviour is a pure function of the [EffectContext] and its exported fields (ARCHITECTURE §4). An effect mutates
## the simulation at once and records its visuals through the context; it never waits for the replay. It never
## records HP, MANA or CONDITIONS events: the run records those centrally from the components' changed signals.


## Runs the effect once for the cast described by [param _ctx] (run, caster, skill, plan, resolved step targets).
## CastExecutor calls every effect in list order inside one recorder cast scope, after mana and cooldown were
## spent (skills spec §2.19, S-57).
func apply(_ctx: EffectContext) -> void:
	pass


## Proposed addition: "" when the effect can do its job for the cast described by [param _ctx], else a short
## player-facing reason ("No room to land there."). CastValidator asks every effect after the targeting rules, so a
## validated cast never silently fails (DECISIONS G4). Pure: no state change, no RNG, nothing recorded. Base: "".
func check(_ctx: EffectContext) -> String:
	return ""


## True when the effect harms its targets. [method SkillDef.is_offensive] is true when any effect is; the AI only picks
## offensive skills as ranged attacks (skills spec S-10), and an offensive skill's default targets are the other
## factions (DECISIONS G16). Base: false.
func is_offensive() -> bool:
	return false


## One line for the skill tooltip with the content's base numbers (e.g. "8 Fire damage."), or "" when the effect has
## nothing to show.
func describe() -> String:
	return ""


## Proposed addition: [method describe] with live numbers for [param _skill] cast by [param _caster] (the attacker's
## scaling, DECISIONS G7; "you" for the player), for the skill tooltip (UI_DESIGN 5.6.2). Base: [method describe].
func describe_for(_skill: SkillDef, _caster: Entity) -> String:
	return describe()
