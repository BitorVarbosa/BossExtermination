class_name DollView
extends Control
## The paperdoll in UI controls (DECISIONS P4; UI_DESIGN 4.2, 4.4, 4.5, 4.9, 9.7): the same layers as the map's
## PaperDoll, drawn at an integer scale (2× on cards, 3× in the Bag tab, 4× in character creation), with the Bag tab's
## try-on (an equippable's layer at 60 % in place of the slot it would take). Used by the windows (M14) and the menus
## (M16); it knows no game rules. It draws itself (no child nodes), centred in its rect on whole pixels, and follows
## the hero's Equipment.changed while it shows a live entity.

## Proposed: The integer scale of the 32-px doll (never a fraction, UI_DESIGN 9.7).
@export var pixel_scale: int = 2:
	set(value):
		pixel_scale = maxi(1, value)
		_update_minimum()
		queue_redraw()

var _body: Texture2D = null
var _layers: Array[Texture2D] = []
# The slot of each entry of _layers (Enums.EquipSlot), or -1 when the layers came without slots (set_doll).
var _layer_slots: Array[int] = []
var _try_on: Texture2D = null
var _try_on_slot: int = -1
var _try_on_alpha: float = 0.6
var _entity: Entity = null


func _init() -> void:
	# Decorative by default: a doll inside a card or a slot never takes the card's clicks (a scene may override it).
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_minimum()


func _exit_tree() -> void:
	_unfollow()


## Proposed: Shows [param body_texture] with [param layers] above it, bottom first.
func set_doll(body_texture: Texture2D, layers: Array[Texture2D]) -> void:
	_unfollow()
	var slots: Array[int] = []
	for _layer: Texture2D in layers:
		slots.append(-1)
	_show(body_texture, layers, slots)


## Proposed: The live hero (Bag tab); follows its equipment until another doll is set.
func set_from_entity(entity: Entity) -> void:
	_unfollow()
	if entity == null:
		_show(null, [], [])
		return
	_entity = entity
	if entity.equipment != null and not entity.equipment.changed.is_connected(_on_equipment_changed):
		entity.equipment.changed.connect(_on_equipment_changed)
	_show_entity()


## Proposed: A saved character: its body and its saved equipment records ([param resolver]: DB.get_def). An unknown
## body id shows the game's first body.
func set_from_profile(profile: PlayerProfile, game: GameConfig, resolver: Callable) -> void:
	_unfollow()
	if profile == null:
		_show(null, [], [])
		return
	var body: BodyDef = null
	if resolver.is_valid():
		body = resolver.call(StringName(profile.body_id)) as BodyDef
	if body == null and game != null and not game.bodies.is_empty():
		body = game.bodies[0]
	var by_slot: Dictionary = {}
	for record: Dictionary in profile.equipment:
		var slot := Enums.slot_from_key(StringName(str(record.get("slot", ""))))
		if slot >= 0 and resolver.is_valid():
			var def := resolver.call(StringName(str(record.get("item", "")))) as ItemDef
			if def != null:
				by_slot[slot] = def
	_show_slots(PaperDoll.body_texture_of(body), by_slot)


## Addition (UI_DESIGN 13): a guild member: its body and its equipment records ([param resolver]: DB.get_def); an unknown
## body id shows the game's first body.
func set_from_member(member: CompanionRecord, game: GameConfig, resolver: Callable) -> void:
	_unfollow()
	if member == null:
		_show(null, [], [])
		return
	var body: BodyDef = null
	if resolver.is_valid():
		body = resolver.call(StringName(member.body_id)) as BodyDef
	if body == null and game != null and not game.bodies.is_empty():
		body = game.bodies[0]
	var by_slot: Dictionary = {}
	for record: Dictionary in member.equipment:
		var slot := Enums.slot_from_key(StringName(str(record.get("slot", ""))))
		if slot >= 0 and resolver.is_valid():
			var def := resolver.call(StringName(str(record.get("item", "")))) as ItemDef
			if def != null:
				by_slot[slot] = def
	_show_slots(PaperDoll.body_texture_of(body), by_slot)


## Addition: a body and a list of items, each in its first free legal slot (character creation's starting kit).
func set_from_items(body: BodyDef, items: Array[ItemDef]) -> void:
	_unfollow()
	var by_slot: Dictionary = {}
	for def: ItemDef in items:
		var facet := def.equippable() if def != null else null
		if facet == null:
			continue
		for slot: int in EquippableFacet.slots_for(facet.category):
			if not by_slot.has(slot):
				by_slot[slot] = def
				break
	_show_slots(PaperDoll.body_texture_of(body), by_slot)


## Proposed: Draws [param layer_texture] at [param alpha] in place of the layer of [param slot] (Enums.EquipSlot)
## while an equippable is hovered or dragged (4.9). A right-hand sprite tried on the left hand is mirrored.
func set_try_on(layer_texture: Texture2D, slot: int, alpha: float = 0.6) -> void:
	var shown := layer_texture
	if slot == Enums.EquipSlot.LEFT_HAND and layer_texture != null \
			and layer_texture.resource_path.contains(PaperDoll.RIGHT_HAND_FOLDER):
		shown = MirroredTexture.of(layer_texture)
	if shown == _try_on and slot == _try_on_slot and alpha == _try_on_alpha:
		return
	_try_on = shown
	_try_on_slot = slot
	_try_on_alpha = clampf(alpha, 0.0, 1.0)
	queue_redraw()


## Proposed: Removes the try-on layer.
func clear_try_on() -> void:
	if _try_on == null and _try_on_slot == -1:
		return
	_try_on = null
	_try_on_slot = -1
	queue_redraw()


## Addition: the body shown (tests).
func shown_body() -> Texture2D:
	return _body


## Addition: the layers shown, bottom first, without the try-on (tests).
func shown_layers() -> Array[Texture2D]:
	return _layers.duplicate()


## Addition: what is drawn, bottom first, with the try-on in place of its slot's layer, or at its slot's place in
## PaperDoll.SLOT_ORDER when nothing is worn there (tests).
func drawn_textures() -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	var faded: Array[bool] = []
	_draw_list(textures, faded)
	return textures


# The drawing order, bottom first, in [param textures], and whether each entry is the try-on in [param faded]: the
# layers in SLOT_ORDER with the try-on in its slot's place (replacing a worn layer or filling an empty slot), then
# split around the body by PaperDoll.draws_behind_body. Layers given without slots (set_doll) keep their order, and a
# try-on for a slot that has no place among them goes on top.
func _draw_list(textures: Array[Texture2D], faded: Array[bool]) -> void:
	var ordered: Array[Texture2D] = []
	var is_try: Array[bool] = []
	var try_on: Texture2D = _try_on
	var placed := try_on == null
	if not _layer_slots.has(-1):
		for slot: int in PaperDoll.SLOT_ORDER:
			if not placed and slot == _try_on_slot:
				ordered.append(try_on)
				is_try.append(true)
				placed = true
				continue
			var i := _layer_slots.find(slot)
			if i >= 0:
				ordered.append(_layers[i])
				is_try.append(false)
	else:
		for i in _layers.size():
			if not placed and _try_on_slot >= 0 and _layer_slots[i] == _try_on_slot:
				ordered.append(try_on)
				is_try.append(true)
				placed = true
			else:
				ordered.append(_layers[i])
				is_try.append(false)
	if not placed:
		ordered.append(try_on)
		is_try.append(true)
	for i in ordered.size():
		if PaperDoll.draws_behind_body(ordered[i]):
			textures.append(ordered[i])
			faded.append(is_try[i])
	if _body != null:
		textures.append(_body)
		faded.append(false)
	for i in ordered.size():
		if not PaperDoll.draws_behind_body(ordered[i]):
			textures.append(ordered[i])
			faded.append(is_try[i])


func _show_entity() -> void:
	if _entity == null:
		return
	var by_slot: Dictionary = {}
	if _entity.equipment != null:
		for slot: int in PaperDoll.SLOT_ORDER:
			var def := _entity.equipment.item_in(slot)
			if def != null:
				by_slot[slot] = def
	_show_slots(PaperDoll.body_texture_of(_entity.body), by_slot)


func _show_slots(body: Texture2D, by_slot: Dictionary) -> void:
	var layers: Array[Texture2D] = []
	var slots: Array[int] = []
	for slot: int in PaperDoll.SLOT_ORDER:
		var layer := PaperDoll.layer_for(by_slot.get(slot) as ItemDef, slot)
		if layer != null:
			layers.append(layer)
			slots.append(slot)
	_show(body, layers, slots)


func _show(body: Texture2D, layers: Array[Texture2D], slots: Array[int]) -> void:
	_body = body
	_layers = layers.duplicate()
	_layer_slots = slots.duplicate()
	queue_redraw()


func _unfollow() -> void:
	if _entity != null and _entity.equipment != null \
			and _entity.equipment.changed.is_connected(_on_equipment_changed):
		_entity.equipment.changed.disconnect(_on_equipment_changed)
	_entity = null


func _on_equipment_changed() -> void:
	_show_entity()


func _update_minimum() -> void:
	custom_minimum_size = Vector2(PaperDoll.SIZE * pixel_scale, PaperDoll.SIZE * pixel_scale)


func _draw() -> void:
	var side := float(PaperDoll.SIZE * pixel_scale)
	var origin := Vector2(floorf((size.x - side) / 2.0), floorf((size.y - side) / 2.0))
	var rect := Rect2(origin, Vector2(side, side))
	var faded_color := Color(1.0, 1.0, 1.0, _try_on_alpha)
	var textures: Array[Texture2D] = []
	var faded: Array[bool] = []
	_draw_list(textures, faded)
	for i in textures.size():
		draw_texture_rect(textures[i], rect, false, faded_color if faded[i] else Color.WHITE)
