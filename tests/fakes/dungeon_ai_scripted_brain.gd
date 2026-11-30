class_name DungeonAiScriptedBrain
extends EnemyBrain
## Test fake of the dungeon_ai tests: an EnemyBrain whose state questions answer what the test scripts and whose
## primitives return DungeonAiTaggedActions instead of real actions, so each behaviour's decision table is checked
## rule by rule, apart from the perception, path and skill code the real brain tests cover.

## What [method in_aggro] answers.
var script_in_aggro: bool = false
## What [method adjacent] answers.
var script_adjacent: bool = false
## What [method can_melee] answers.
var script_can_melee: bool = false
## What [method health_fraction] answers.
var script_health: float = 1.0
## True: [method flee_step] returns a "flee" action; false: null (cornered).
var script_can_flee: bool = false
## What [method pick_ready_ranged_skill] returns.
var script_ranged: SkillDef
## The skills [method is_ready] accepts.
var script_ready: Array[SkillDef] = []
## The skills [method can_cast] and [method can_cast_at] accept.
var script_castable: Array[SkillDef] = []
## What [method lowest_health_ally] returns.
var script_ally: Entity
## What [method has_free_neighbour] answers.
var script_free_neighbour: bool = true
## What [method self_buffs_maxed] answers.
var script_buffs_maxed: bool = false
## The range [method lowest_health_ally] was last asked with (-1 = never asked).
var asked_ally_range: int = -1


## [member script_in_aggro].
func in_aggro() -> bool:
	return script_in_aggro


## [member script_adjacent].
func adjacent() -> bool:
	return script_adjacent


## [member script_can_melee].
func can_melee() -> bool:
	return script_can_melee


## [member script_health].
func health_fraction() -> float:
	return script_health


## A "wait" action.
func wait() -> Action:
	return DungeonAiTaggedAction.new("wait")


## A "basic" action.
func basic_attack() -> Action:
	return DungeonAiTaggedAction.new("basic")


## A "chase" action.
func chase_step() -> Action:
	return DungeonAiTaggedAction.new("chase")


## A "flee" action when [member script_can_flee], else null.
func flee_step() -> Action:
	return DungeonAiTaggedAction.new("flee") if script_can_flee else null


## A "wander" action.
func wander() -> Action:
	return DungeonAiTaggedAction.new("wander")


## A "cast" of [param skill] aimed at the player's cell.
func cast(skill: SkillDef) -> Action:
	return DungeonAiTaggedAction.new("cast", skill, player.cell if player != null else Vector2i.ZERO)


## A "cast" of [param skill] aimed at [param aim].
func cast_at(skill: SkillDef, aim: Vector2i) -> Action:
	return DungeonAiTaggedAction.new("cast", skill, aim)


## [member script_ranged].
func pick_ready_ranged_skill() -> SkillDef:
	return script_ranged


## True for the skills of [member script_ready].
func is_ready(skill: SkillDef) -> bool:
	return script_ready.has(skill)


## True for the skills of [member script_castable].
func can_cast(skill: SkillDef) -> bool:
	return script_castable.has(skill)


## True for the skills of [member script_castable], wherever they are aimed.
func can_cast_at(skill: SkillDef, _aim: Vector2i) -> bool:
	return script_castable.has(skill)


## [member script_ally]; records [param max_range] in [member asked_ally_range].
func lowest_health_ally(max_range: int) -> Entity:
	asked_ally_range = max_range
	return script_ally


## A "hold" action.
func hold_or_reposition() -> Action:
	return DungeonAiTaggedAction.new("hold")


## [member script_free_neighbour].
func has_free_neighbour(_cell: Vector2i) -> bool:
	return script_free_neighbour


## [member script_buffs_maxed].
func self_buffs_maxed(_skill: SkillDef) -> bool:
	return script_buffs_maxed
