class_name OverlayRef
extends RefCounted
## Finds the Overlay autoload (overlay.gd) for framework code that must compile before the autoload is registered in
## project.godot: naming an unregistered autoload is a parse error (docs/FILE_MANIFEST.md, "Not scaffolded yet"). Code
## of other modules uses the [code]Overlay[/code] autoload name directly once it is registered. Tests that run before
## the registration add the Overlay scene under the root themselves ([method ensure]). Never instantiated.

## The Overlay script, used as the type of the autoload node.
const OverlayScript := preload("res://scripts/ui/framework/overlay.gd")
## The Overlay scene (the autoload).
const SCENE_PATH := "res://scenes/ui/overlay/overlay.tscn"


## The Overlay autoload node, or null when there is none (a --script run, or not registered yet).
static func get_overlay() -> OverlayScript:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"Overlay") as OverlayScript


## The Overlay, instantiating the scene under the root (named "Overlay") when the autoload is missing.
static func ensure() -> OverlayScript:
	var existing := get_overlay()
	if existing != null:
		return existing
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var scene := load(SCENE_PATH) as PackedScene
	var node := scene.instantiate()
	node.name = "Overlay"
	tree.root.add_child(node)
	return node as OverlayScript
