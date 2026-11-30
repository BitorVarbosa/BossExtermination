class_name PaperDoll
extends Node2D
## The player as a paperdoll (DECISIONS P4; ARCHITECTURE §9): the DCSS base body with the doll_texture of each equipped
## item stacked in DCSS order, so gear is visible on the map. The static helpers build the same layer list from live
## Equipment, from a saved profile's equipment records or from a list of items, so DollView (the Bag tab, the menu
## cards, character creation) always matches the map.
##
## Layer rules (content status, forwarded by the run module): the order is DCSS's own doll order (cloak, body, boots,
## armour, gloves, weapon, shield, helmet); the cloak is drawn behind the body ([method draws_behind_body]); weapon
## layers come from DCSS player/hand_right, so an item held in the left hand that uses a right-hand sprite (the
## either-hand Fire Staff) is drawn mirrored (a MirroredTexture in the list). Rings and amulets draw nothing. The node
## draws the doll itself, centred on its origin, as ONE composited texture (the layers blended into an image when they
## change, cached per combination), so EntityView's flash_white material sees a single silhouette: the Reduce-flashing
## outline and the hover / aim outlines trace the hero's outer edge, not the edge of every layer (review 2026-10-26).
## When a layer's pixels cannot be read, the layers are drawn one by one.

## Proposed: The equipment layers in drawing order, bottom first (DCSS doll order: the cloak, then the body, boots,
## armour, gloves, the weapon hand, the shield hand, the helmet; rings draw nothing). The cloak is drawn behind the
## body ([constant BEHIND_BODY_SLOTS]).
const SLOT_ORDER: Array[int] = [Enums.EquipSlot.CAPE, Enums.EquipSlot.BOOTS, Enums.EquipSlot.CHEST,
	Enums.EquipSlot.GLOVES, Enums.EquipSlot.NECKLACE, Enums.EquipSlot.RIGHT_HAND, Enums.EquipSlot.LEFT_HAND,
	Enums.EquipSlot.HEAD]
## Addition: the slots whose layer goes behind the body (DCSS draws the cloak first).
const BEHIND_BODY_SLOTS: Array[int] = [Enums.EquipSlot.CAPE]
## Addition: the DCSS doll folder of cloaks: a layer from it is drawn behind the body wherever a layer list goes.
const BEHIND_BODY_FOLDER := "/player/cloak/"
## Addition: the DCSS doll folder of weapon sprites (drawn for the right hand; mirrored in the left hand).
const RIGHT_HAND_FOLDER := "/player/hand_right/"
## Addition: pixels per side of a doll (DCSS tiles).
const SIZE := 32
## Addition: at most this many composited dolls are cached (one per equipment combination seen).
const COMPOSITE_CACHE := 32

static var _composites: Dictionary = {}

var _body: Texture2D = null
var _layers: Array[Texture2D] = []
var _composite: Texture2D = null


## Proposed: Shows [param body_texture] with [param layers] above it, bottom first (a cloak layer goes behind the body).
func set_layers(body_texture: Texture2D, layers: Array[Texture2D]) -> void:
	if body_texture == _body and layers == _layers:
		return
	_body = body_texture
	_layers = layers.duplicate()
	_composite = composite_of(draw_order(_body, _layers))
	queue_redraw()


## Addition: the single texture the doll draws (its layers blended in drawing order), or null when it draws its layers
## one by one (no layer, or a layer whose pixels cannot be read).
func composite() -> Texture2D:
	return _composite


## Addition: [param textures] (bottom first; MirroredTexture layers flipped) blended into one texture at the top-left,
## the size of the largest; cached per combination. Null for an empty list or when a texture's image cannot be read.
static func composite_of(textures: Array[Texture2D]) -> Texture2D:
	if textures.is_empty():
		return null
	var key := ""
	for tex: Texture2D in textures:
		if tex == null:
			continue
		var plain := MirroredTexture.unwrap(tex)
		if plain == null:
			return null
		key += "%s%d;" % ["~" if plain != tex else "", plain.get_instance_id()]
	if _composites.has(key):
		return _composites[key]
	var images: Array[Image] = []
	var extent := Vector2i.ZERO
	for tex: Texture2D in textures:
		if tex == null:
			continue
		var plain := MirroredTexture.unwrap(tex)
		var source := plain.get_image()
		if source == null or source.is_empty():
			return null
		var image := source.duplicate() as Image
		if image.is_compressed() and image.decompress() != OK:
			return null
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		if plain != tex:
			image.flip_x()
		images.append(image)
		extent = Vector2i(maxi(extent.x, image.get_width()), maxi(extent.y, image.get_height()))
	if images.is_empty():
		return null
	var canvas := Image.create_empty(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	for image: Image in images:
		canvas.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	var texture := ImageTexture.create_from_image(canvas)
	if _composites.size() >= COMPOSITE_CACHE:
		_composites.clear()
	_composites[key] = texture
	return texture


## Proposed: The hero's body and current equipment (refreshed by EntityView.refresh_look and Equipment.changed).
func set_from_entity(entity: Entity) -> void:
	if entity == null:
		set_layers(null, [])
		return
	set_layers(body_texture_of(entity.body), layers_for_equipment(entity.equipment))


## Addition: the body texture shown.
func shown_body() -> Texture2D:
	return _body


## Addition: the layers shown, bottom first (tests).
func shown_layers() -> Array[Texture2D]:
	return _layers.duplicate()


## Proposed: The doll layers of live [param equipment], in SLOT_ORDER.
static func layers_for_equipment(equipment: Equipment) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if equipment == null:
		return out
	for slot: int in SLOT_ORDER:
		var layer := layer_for(equipment.item_in(slot), slot)
		if layer != null:
			out.append(layer)
	return out


## Proposed: The doll layers of a saved profile's equipment records ({slot, item}); [param resolver] resolves item ids
## (DB.get_def). Unknown ids and slots draw nothing.
static func layers_for_records(records: Array[Dictionary], resolver: Callable) -> Array[Texture2D]:
	var by_slot: Dictionary = {}
	for record: Dictionary in records:
		var slot := Enums.slot_from_key(StringName(str(record.get("slot", ""))))
		if slot < 0 or not resolver.is_valid():
			continue
		var def := resolver.call(StringName(str(record.get("item", "")))) as ItemDef
		if def != null:
			by_slot[slot] = def
	var out: Array[Texture2D] = []
	for slot: int in SLOT_ORDER:
		var layer := layer_for(by_slot.get(slot) as ItemDef, slot)
		if layer != null:
			out.append(layer)
	return out


## Proposed: The doll layers of [param items], each in its first legal slot that is still free (the starting kit in
## character creation: the sword in the right hand, then the either-hand staff in the left hand).
static func layers_for_items(items: Array[ItemDef]) -> Array[Texture2D]:
	var by_slot: Dictionary = {}
	for def: ItemDef in items:
		var facet := def.equippable() if def != null else null
		if facet == null:
			continue
		for slot: int in EquippableFacet.slots_for(facet.category):
			if not by_slot.has(slot):
				by_slot[slot] = def
				break
	var out: Array[Texture2D] = []
	for slot: int in SLOT_ORDER:
		var layer := layer_for(by_slot.get(slot) as ItemDef, slot)
		if layer != null:
			out.append(layer)
	return out


## Proposed: The base body texture of [param body] (null without a body).
static func body_texture_of(body: BodyDef) -> Texture2D:
	return body.texture if body != null else null


## Addition: the layer [param def] draws in [param slot]: its doll_texture, mirrored when a right-hand sprite is held in
## the left hand; null for no item or no layer.
static func layer_for(def: ItemDef, slot: int) -> Texture2D:
	if def == null or def.doll_texture == null:
		return null
	if slot == Enums.EquipSlot.LEFT_HAND and def.doll_texture.resource_path.contains(RIGHT_HAND_FOLDER):
		return MirroredTexture.of(def.doll_texture)
	return def.doll_texture


## Addition: whether [param layer] is drawn behind the body (a DCSS cloak).
static func draws_behind_body(layer: Texture2D) -> bool:
	var plain := MirroredTexture.unwrap(layer)
	return plain != null and plain.resource_path.contains(BEHIND_BODY_FOLDER)


## Addition: [param body] and [param layers] in drawing order, bottom first (cloaks, the body, the rest): the one
## ordering rule PaperDoll and DollView share.
static func draw_order(body: Texture2D, layers: Array[Texture2D]) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for layer: Texture2D in layers:
		if layer != null and draws_behind_body(layer):
			out.append(layer)
	if body != null:
		out.append(body)
	for layer: Texture2D in layers:
		if layer != null and not draws_behind_body(layer):
			out.append(layer)
	return out


func _draw() -> void:
	var origin := Vector2(-SIZE / 2.0, -SIZE / 2.0)
	if _composite != null:
		draw_texture(_composite, origin)
		return
	for layer: Texture2D in _layers:
		if layer != null and draws_behind_body(layer):
			draw_texture(layer, origin)
	if _body != null:
		draw_texture(_body, origin)
	for layer: Texture2D in _layers:
		if layer != null and not draws_behind_body(layer):
			draw_texture(layer, origin)
