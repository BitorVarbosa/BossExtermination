class_name TargetingInfo
extends RefCounted
## What the targeting overlay shows for one step (ARCHITECTURE §7.12, DECISIONS U5, UI_DESIGN 7.3): the reachable range,
## which of those cells the step may be aimed at now (the others are drawn "out of range") and the valid targets, all
## computed by the core so the preview matches what CastValidator accepts (G18, Appendix B.6). Nothing in it reveals an
## unexplored cell.

## Every explored walkable cell within the step's range of the caster, row-major (the caster's own cell for a SELF
## step): what the range overlay draws at all (unexplored cells and walls get nothing).
var range_cells: Array[Vector2i] = []
## The cells of [member range_cells] the step may be aimed at now: in the field of view and accepted by
## CastValidator.check_aim (range, line of sight when the step needs it, walkable terrain, the melee corner rule).
var visible_cells: Array[Vector2i] = []
## Ids of the entities the step may target now.
var valid_target_ids: PackedInt32Array = PackedInt32Array()
