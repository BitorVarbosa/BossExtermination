class_name WindowsFakeRouter
extends InputRouter
## An InputRouter for the windows tests (M14): only the keyboard owner (UI_DESIGN 6.1), which it shows on the windows
## (GameWindow.set_keyboard_focused) as the real router does. It is never added to the tree, so it routes nothing.

var _owner_window: DungeonWindow = null
## Every owner given, in order (null = the world).
var owners: Array[DungeonWindow] = []


func keyboard_owner() -> DungeonWindow:
	return _owner_window if _owner_window != null and is_instance_valid(_owner_window) else null


func set_keyboard_owner(window: DungeonWindow) -> void:
	var previous := keyboard_owner()
	if window == previous:
		return
	if previous != null:
		previous.set_keyboard_focused(false)
	_owner_window = window
	owners.append(window)
	if window != null:
		window.set_keyboard_focused(true)
