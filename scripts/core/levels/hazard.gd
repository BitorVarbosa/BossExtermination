class_name Hazard
extends RefCounted
## One cell of damaging ground (milestone 22 step 3, the user's change of 2026-11-09 to DECISIONS LV15; ARCHITECTURE
## §41.4, M42): a boss's skill (HazardEffect) leaves it on the floor, and it burns the caster's enemies who start a
## turn on it until its rounds run out (Hazards). Its prop (a non-blocking NEUTRAL entity, Entity.hazard) shows it.
## Why a record: the prop's template is shared content (never changed), so the rounds left, the damage and who cast it
## live here. Run state only: nothing of it is saved.

## Rounds it still lasts; it is gone at the end of the round that brings it to 0 (Hazards.end_round).
var rounds_left: int = 0
## The damage it deals each turn start, the caster's factors taken when it was cast (the boss's level and powers).
var damage: float = 0.0
## Its element (fire for Hellfire).
var element: ElementDef = null
## The caster's entity id: the damage's attacker (the level gap applies; its kill pays as the caster's).
var source_id: int = 0
## The caster's faction: only entities hostile to it are burnt (the party, by a boss).
var faction: int = Enums.Faction.MONSTER
## The skill that left it (the damage request's source, the tooltip's name).
var skill: SkillDef = null
