extends UiTestCase
## The UI gallery (tools/ui_gallery.tscn, UI_DESIGN 11.5) builds every page without an engine error, nothing on a
## page overlaps or leaves the 960×508 canvas of a maximised 1920×1009 window, and the Overlay scene has the five
## layers of UI_DESIGN 2.4 with mouse-transparent roots.

const GALLERY := "res://tools/ui_gallery.tscn"
## The smallest canvas the gallery is reviewed on (UI_DESIGN 2.1: maximised 1920×1009 at ×2 gives 960×504).
const REVIEW_CANVAS := Rect2(0, 0, 960, 508)


func test_every_gallery_page_builds() -> void:
	var gallery := (load(GALLERY) as PackedScene).instantiate()
	stage.add_child(gallery)
	await wait_frames(2)
	var pages: int = gallery.call(&"page_count")
	assert_eq(pages, 7, "six of DD's pages and BE's parts (phase C1)")
	for page in pages:
		gallery.call(&"show_page", page)
		await wait_frames(2)
	gallery.queue_free()
	await wait_frames(1)


func test_nothing_on_a_page_overlaps_or_leaves_the_canvas() -> void:
	var gallery := (load(GALLERY) as PackedScene).instantiate() as Control
	stage.add_child(gallery)
	await wait_frames(2)
	for index: int in gallery.call(&"page_count"):
		gallery.call(&"show_page", index)
		await wait_frames(3)
		var page: Control = null
		for child: Node in gallery.get_children():
			if child is Control and (child as Control).visible and not (child is TabBar) and not (child is Label):
				page = child as Control
		assert_not_null(page, "page %d" % (index + 1))
		var rects: Array[Rect2] = []
		var names: Array[String] = []
		for child: Node in page.get_children():
			if child is ContextMenu:
				for panel: PanelContainer in (child as ContextMenu).panels():
					rects.append(panel.get_global_rect())
					names.append("menu panel")
			elif child is Control and (child as Control).visible:
				rects.append((child as Control).get_global_rect())
				names.append(child.get_class() + " " + child.name)
		for i in rects.size():
			assert_true(REVIEW_CANVAS.encloses(rects[i]), "page %d: %s %s leaves the canvas" % [index + 1, names[i],
					rects[i]])
			for j in range(i + 1, rects.size()):
				assert_false(rects[i].intersects(rects[j]), "page %d: %s %s overlaps %s %s" % [index + 1, names[i],
						rects[i], names[j], rects[j]])
	gallery.queue_free()
	await wait_frames(1)


func test_the_overlay_has_its_layers() -> void:
	var expected := {"Tooltips": 30, "ContextMenus": 40, "Modal": 50, "Toasts": 60, "Cursor": 70}
	for layer_name: String in expected:
		var layer := overlay.get_node(layer_name) as CanvasLayer
		assert_not_null(layer, layer_name)
		assert_eq(layer.layer, expected[layer_name], "%s layer" % layer_name)
		var root := layer.get_child(0) as Control
		assert_eq(root.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s root ignores the mouse" % layer_name)
	assert_eq(overlay.process_mode, Node.PROCESS_MODE_ALWAYS, "the Overlay works while the tree is paused")
