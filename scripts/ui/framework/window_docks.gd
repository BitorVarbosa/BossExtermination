class_name WindowDocks
extends RefCounted
## The dock and free-rect arithmetic of UI_DESIGN 3.8, as pure functions for the window manager (M14), the camera
## framing (M11) and the toasts (M13): the RIGHT dock holds the Character window next to the sidebar, the LEFT dock
## Inspect or Messages; the free rect is the map area minus the open docked windows and their 8-px gutters; two docks
## coexist only while the free rect between them stays at least [constant MIN_FREE_WIDTH] px wide. Never instantiated.

## The gutter between the map area's edge and a docked window.
const SAFE_INSET := 8.0
## The narrowest free rect two docked windows may leave (2.5 cells).
const MIN_FREE_WIDTH := 80.0


## The free rect of a map area [param map_rect] with a LEFT window [param left_width] px wide and a RIGHT window
## [param right_width] px wide open (0 = that dock is empty): x from left_w + 16, to map_w - right_w - 16.
static func free_rect(map_rect: Rect2, left_width: float, right_width: float) -> Rect2:
	var fx0 := map_rect.position.x + (left_width + SAFE_INSET * 2.0 if left_width > 0.0 else 0.0)
	var fx1 := map_rect.end.x - (right_width + SAFE_INSET * 2.0 if right_width > 0.0 else 0.0)
	return Rect2(fx0, map_rect.position.y, maxf(0.0, fx1 - fx0), map_rect.size.y)


## Whether a LEFT window of [param left_width] and a RIGHT window of [param right_width] may both be docked in a map
## area [param map_width] px wide.
static func can_coexist(map_width: float, left_width: float, right_width: float) -> bool:
	return free_rect(Rect2(0, 0, map_width, 1), left_width, right_width).size.x >= MIN_FREE_WIDTH


## The docked top-left of a window of [param window_size] in [param map_rect]: RIGHT at (map_w - 8 - w, 8), LEFT at
## (8, 8); [param dock] is a [enum GameWindow.Dock]. A window wider than the area is pinned to the left edge.
static func dock_position(dock: int, map_rect: Rect2, window_size: Vector2) -> Vector2:
	var y := map_rect.position.y + SAFE_INSET
	match dock:
		GameWindow.Dock.RIGHT:
			return Vector2(maxf(map_rect.position.x, map_rect.end.x - SAFE_INSET - window_size.x), y).floor()
		GameWindow.Dock.LEFT:
			return Vector2(map_rect.position.x + SAFE_INSET, y).floor()
	var centre := map_rect.position + (map_rect.size - window_size) / 2.0
	return Vector2(maxf(map_rect.position.x, centre.x), maxf(map_rect.position.y, centre.y)).floor()


## [param top_left] moved so a window of [param window_size] lies entirely inside [param bounds] (a window larger
## than the bounds keeps its top-left corner inside).
static func clamp_position(top_left: Vector2, window_size: Vector2, bounds: Rect2) -> Vector2:
	var x := clampf(top_left.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - window_size.x))
	var y := clampf(top_left.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - window_size.y))
	return Vector2(x, y).floor()
