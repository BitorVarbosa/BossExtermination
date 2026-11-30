class_name MirroredTexture
extends Texture2D
## A texture drawn mirrored left to right (DECISIONS P4; content status: the doll layers of weapons come from DCSS
## player/hand_right, so an either-hand item held in the left hand, the starting Fire Staff, is drawn mirrored). It
## wraps the imported texture instead of copying its pixels, so it costs nothing, works headless and draws through
## every 2D path (CanvasItem.draw_texture*, Sprite2D, TextureRect): a negative-width rect is the renderer's own
## horizontal flip. One instance per source ([method of]), so layer lists compare equal and nothing is allocated twice.

## The wrapped texture.
var source: Texture2D = null

static var _cache: Dictionary = {}


## The mirrored version of [param texture] (cached), or null for null.
static func of(texture: Texture2D) -> MirroredTexture:
	if texture == null:
		return null
	if _cache.has(texture):
		return _cache[texture]
	var mirrored := MirroredTexture.new()
	mirrored.source = texture
	_cache[texture] = mirrored
	return mirrored


## The unmirrored texture behind [param texture] (itself when it is not a MirroredTexture).
static func unwrap(texture: Texture2D) -> Texture2D:
	var mirrored := texture as MirroredTexture
	return mirrored.source if mirrored != null else texture


func _get_width() -> int:
	return source.get_width() if source != null else 0


func _get_height() -> int:
	return source.get_height() if source != null else 0


func _has_alpha() -> bool:
	return source.has_alpha() if source != null else true


func _draw(to_canvas_item: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	if source == null:
		return
	var w := float(source.get_width())
	var h := float(source.get_height())
	RenderingServer.canvas_item_add_texture_rect(to_canvas_item, Rect2(pos, Vector2(-w, h)), source.get_rid(),
			false, modulate, transpose)


func _draw_rect(to_canvas_item: RID, rect: Rect2, tile: bool, modulate: Color, transpose: bool) -> void:
	if source == null:
		return
	RenderingServer.canvas_item_add_texture_rect(to_canvas_item, Rect2(rect.position, Vector2(-rect.size.x,
			rect.size.y)), source.get_rid(), tile, modulate, transpose)


func _draw_rect_region(to_canvas_item: RID, rect: Rect2, src_rect: Rect2, modulate: Color, transpose: bool,
		clip_uv: bool) -> void:
	if source == null:
		return
	RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, Rect2(rect.position,
			Vector2(-rect.size.x, rect.size.y)), source.get_rid(), src_rect, modulate, transpose, clip_uv)
