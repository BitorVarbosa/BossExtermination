class_name TargetSelection
extends RefCounted
## The player's (or the AI's) choice for one targeting step of a cast (ARCHITECTURE §7.2): the aimed cell and the
## entities seen there when it was chosen. Effects re-resolve their targets at execution (EffectContext.step_targets),
## so the ids are the chooser's view: CastValidator uses them on single-target steps to refuse a cast whose picked
## target has left the aimed cell or died since it was chosen (DECISIONS G18; skills spec §2.6).

## The aimed cell.
var aim: Vector2i = Vector2i.ZERO
## Ids of the entities chosen with the aim (the picked target of an ENTITY step); may be empty.
var entity_ids: PackedInt32Array = PackedInt32Array()


## Proposed: a selection aimed at [param at] with the chosen [param ids].
static func make(at: Vector2i, ids: PackedInt32Array = PackedInt32Array()) -> TargetSelection:
	var selection := TargetSelection.new()
	selection.aim = at
	selection.entity_ids = ids
	return selection
