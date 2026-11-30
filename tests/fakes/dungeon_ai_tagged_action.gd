class_name DungeonAiTaggedAction
extends Action
## Test fake of the dungeon_ai tests: the action a DungeonAiScriptedBrain primitive returns, named after the primitive
## (and carrying the skill and the aim of a cast), so a behaviour test reads exactly which rule fired.

## The primitive that built it: "wait", "basic", "chase", "flee", "wander", "cast", "hold".
var tag: String = ""
## The skill of a "cast".
var skill: SkillDef
## The aim of a "cast" (the player's cell for brain.cast, the given cell for brain.cast_at).
var aim: Vector2i = Vector2i.ZERO


## An action tagged [param p_tag], for [param p_skill] aimed at [param p_aim].
func _init(p_tag: String = "", p_skill: SkillDef = null, p_aim: Vector2i = Vector2i.ZERO) -> void:
	tag = p_tag
	skill = p_skill
	aim = p_aim
