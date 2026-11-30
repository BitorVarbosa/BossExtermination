class_name AoeShape
extends Resource
## The area a targeting step affects around its aim, shared by the cast, the AI and the targeting preview, so what
## the player sees is what resolves (skills spec §2.11, §3.5). A shape is a stateless shared resource and a new
## shape is a new subclass; a step without a shape affects its aim cell only. TargetResolver normalises whatever a
## shape returns (in bounds, sorted, each cell once), so a careless subclass cannot break the resolution order.


## The affected cells around [param aim] on [param dfloor]: in-bounds cells only (no bounds check without a floor),
## sorted by y then x (the deterministic resolution order, skills spec §3.4). Base: none.
func cells(_aim: Vector2i, _dfloor: DungeonFloor) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	return result


## Short area text for tooltips and the targeting prompt (e.g. "3×3 area"), or "" for a single cell.
func describe() -> String:
	return ""


## Addition (DECISIONS CU34; ARCHITECTURE §35.3): the affected cells when the caster stands on [param _caster_cell]
## (lines and cones start from it); the base ignores the caster: [method cells] at the aim. TargetResolver goes through
## it whenever the caster's cell is known, so the cast, the AI and the preview agree (G18).
func cells_from(_caster_cell: Vector2i, aim: Vector2i, dfloor: DungeonFloor) -> Array[Vector2i]:
	return cells(aim, dfloor)


## Addition (UI_DESIGN 28.4): the shape's own tooltip row ("Line · 6 cells", "Cone · radius 3"), or "" for the shapes
## the damage line already names (a blast's "3×3 area", a single cell).
func shape_line() -> String:
	return ""
