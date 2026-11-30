class_name EnemyBehavior
extends Resource
## An enemy's strategy: it combines the [EnemyBrain] primitives (chase, flee, attack, cast, wander, ally lookup) into
## one decision per turn, so a new behaviour is a new resource with no brain edits (dungeon_ai spec §2.22). One
## resource is shared by every enemy using the strategy: perception (DECISIONS G26), the wander rotation and the
## cooldowns live in the brain and the entity, never here, so [method decide] must never write a member.
##
## The decision tables of the nine subclasses read top to bottom, the first matching rule wins (dungeon_ai spec
## §2.24, with the DECISIONS G27 fixes). "Melee" means [method EnemyBrain.can_melee] (adjacent and the basic attack
## validates, so a neighbour across a wall corner is chased round it, G13); "ranged" means a skill from
## [method EnemyBrain.pick_ready_ranged_skill], cast at the player.
##
## BE phase B3 (GDD §11.1, §11.5): a behaviour also tells the creature's disposition ([method disposition]; DD's
## monsters and every fight behaviour are Hostile) and whether it hunts on sight ([method hostile_on_sight]). BE's
## disposition layers (RoamIdle, PassiveBehavior, TimidBehavior, SkittishBehavior) wrap a fight behaviour.

## False: the enemy never takes a turn, though its conditions still tick (dungeon_ai spec Q-AI18).
@export var acts_each_turn: bool = true


## The action for this turn, built only from [param brain]'s read-only state and primitives; null means wait. The
## turn system replaces an action that fails validation with a wait (ARCHITECTURE §6.1). Base: a wait.
func decide(brain: EnemyBrain) -> Action:
	return brain.wait()


## Addition (DECISIONS CU9): true when an enemy of this behaviour spawns lurking, unseen until revealed
## ([member Entity.lurking]; LurkerBehavior). Base: false.
func lurks() -> bool:
	return false


## BE phase B3 (GDD §11.1): true when the creature notices the hero in its aggro range and attacks first (a Hostile).
## Base: true (every DD behaviour, every fight behaviour).
func hostile_on_sight() -> bool:
	return true


## BE phase B3 (GDD §11.1): the creature's disposition, an Enums.Disposition value (Dispositions.setup copies it onto
## [member Entity.disposition]). Base: HOSTILE.
func disposition() -> int:
	return Enums.Disposition.HOSTILE


## BE phase B3 (GDD §11): true for a disposition layer of BE's island (RoamIdle, PassiveBehavior, TimidBehavior,
## SkittishBehavior): a creature with such a behaviour is an island creature from its spawn on (EnemyBrain calls
## Dispositions.setup). Base: false (DD's behaviours and the fight behaviours a layer wraps).
func island() -> bool:
	return false


## BE phase B3 (GDD §11.8): the self-buff that enrages the creature (a Berserker's or a Brute's rage), or null: a
## champion of such a kind never draws Frenzied. Base: null.
func rage() -> SkillDef:
	return null


## Proposed: the range of step 0 of [param skill] (0 for a null skill): the reach a behaviour gives a lookup such as
## [method EnemyBrain.lowest_health_ally].
static func range_of(skill: SkillDef) -> int:
	return skill.all_steps()[0].max_range if skill != null else 0
