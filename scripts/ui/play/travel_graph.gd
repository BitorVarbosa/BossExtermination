class_name TravelGraph
extends RefCounted
## BE phase C3 (GDD §4.5 "Path rule", §14.9 "Hover path"): click-to-travel's paths across the island on an AStarGrid2D
## (Godot's native A*), so a long walk across the 96 × 96 island costs a fraction of a millisecond instead of a scripted
## search. The graph is the explored cells only (unexplored is solid), with DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES (the
## corner rule) and the blockers the hero knows: every blocker on a visible cell and every remembered immovable one (a
## POI, a chest, a structure) on an explored cell; unseen creatures are unknown. A goal holding a blocker (a POI, a
## chest, a creature) stays open, so the path ends on it and travel stops beside it.
##
## Cost: every step is a turn, so the fewest steps win; among equal-step paths the shortest octile length (the fewest
## diagonals: straighter-looking). Two native solves give exactly that: Chebyshev costs find the fewest steps N, octile
## costs the shortest-looking path, which is taken when it also has N steps (in the open it always does), else the
## Chebyshev path. Presentation only: it never changes game state; the core still validates every step.

var _grid: AStarGrid2D = AStarGrid2D.new()
var _size: Vector2i = Vector2i.ZERO


## The travel path from [param run]'s hero to [param goal] (start excluded, goal included; empty when unreachable or
## when the goal is unexplored or not walkable terrain).
func path(run: RunSession, goal: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if run == null or run.player == null or not run.player.is_alive() or run.current_floor == null:
		return out
	var map := run.current_floor
	var start := run.player.cell
	if not map.in_bounds(goal) or goal == start or not map.is_explored(goal) or not map.is_walkable(goal):
		return out
	_build(run)
	_grid.set_point_solid(goal, false)
	_grid.set_point_solid(start, false)
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_CHEBYSHEV
	var fewest := _grid.get_id_path(start, goal)
	if fewest.is_empty():
		return out
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	var straight := _grid.get_id_path(start, goal)
	var chosen := straight if straight.size() == fewest.size() else fewest
	for i in range(1, chosen.size()):
		out.append(chosen[i])
	return out


# The grid of [param run]'s map: its size once, then every cell's solidity from the explored, walkable terrain and the
# blockers the hero knows (a full pass of the 96 × 96 cells' bytes: a few milliseconds, once per request).
func _build(run: RunSession) -> void:
	var map := run.current_floor
	var dims := Vector2i(map.width, map.height)
	if dims != _size:
		_size = dims
		_grid.region = Rect2i(Vector2i.ZERO, dims)
		_grid.cell_size = Vector2.ONE
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.jumping_enabled = false
		_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	var explored := map.explored
	var count := dims.x * dims.y
	var walkable_code := WorldMap.TERRAIN_FLOOR
	var plain: bool = map.get_script() == WorldMap and map.terrain.size() == count and explored.size() == count
	for y in dims.y:
		var row := y * dims.x
		for x in dims.x:
			var c := Vector2i(x, y)
			if plain:
				if explored[row + x] == 0 or map.terrain[row + x] != walkable_code:
					continue
			elif not map.is_explored(c) or not map.is_walkable(c):
				continue
			_grid.set_point_solid(c, false)
	var hero := run.player
	for e: Entity in map.occupancy.entities():
		if e == hero or not e.blocks_cell() or not map.in_bounds(e.cell):
			continue
		if map.is_visible(e.cell) or (e.seen and not e.can_move and map.is_explored(e.cell)):
			_grid.set_point_solid(e.cell, true)
