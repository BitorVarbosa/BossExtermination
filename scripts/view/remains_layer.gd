class_name RemainsLayer
extends Node2D
## The remains the dead leave on the ground (GDD §11.12, §16.4, §17.7: "a remains decal by family, no corpse entity,
## dithered away after 20 turns, or once 40 exist"): a 128-px decal on the cell where a creature died in view (blood
## for flesh, bones for the undead, shards for armour and porcelain, ash and embers for fire), drawn in the world layer
## between the terrain and the entities, under the fog. A decal older than [constant MAX_TURNS] rounds, or the oldest
## when a 41st lands, dithers away through the dissolve's Bayer order. Presentation only: what the core never records.

## The decals by remains kind.
const BLOOD := &"blood"
const BONES := &"bones"
const SHARDS := &"shards"
const EMBERS := &"embers"
const TEXTURES := {
	BLOOD: preload("res://assets/sprites/decals/remains_blood.png"),
	BONES: preload("res://assets/sprites/decals/remains_bones.png"),
	SHARDS: preload("res://assets/sprites/decals/remains_shards.png"),
	EMBERS: preload("res://assets/sprites/decals/remains_embers.png"),
}
## A decal dithers away after this many rounds (GDD §16.4).
const MAX_TURNS := 20
## At most this many decals at once; the oldest goes first.
const MAX_DECALS := 40
## The dissolve's length when a decal goes.
const FADE := 0.3

const _DISSOLVE_SHADER := preload("res://scripts/view/fx/dither_dissolve.gdshader")

# Each decal: {sprite: Sprite2D, cell: Vector2i, round: int, kind: StringName, going: bool}.
var _decals: Array[Dictionary] = []


## The remains kind of a death: [param template]'s own remains texture decides when set; else by [param body] (the
## VisualFacts body family) and [param element] (a fire creature leaves embers): bones for BODY_BONE, shards for
## BODY_ARMOR, blood for the rest.
static func kind_for(body: StringName, element: StringName = &"", template: EntityTemplate = null) -> StringName:
	if template != null and template.remains != null:
		for kind: StringName in TEXTURES:
			if TEXTURES[kind] == template.remains:
				return kind
	if element == &"fire":
		return EMBERS
	match body:
		VisualFacts.BODY_BONE:
			return BONES
		VisualFacts.BODY_ARMOR:
			return SHARDS
	return BLOOD


## Lays a decal of [param kind] on [param cell] at round [param round_index] (the oldest dithers away beyond
## MAX_DECALS); [param texture] replaces the kind's drawing when given. Returns the sprite.
func add(cell: Vector2i, kind: StringName, round_index: int, texture: Texture2D = null) -> Sprite2D:
	var drawing: Texture2D = texture if texture != null else TEXTURES.get(kind, TEXTURES[BLOOD])
	var sprite := Sprite2D.new()
	sprite.texture = drawing
	sprite.position = Grid.cell_center(cell)
	add_child(sprite)
	_decals.append({"sprite": sprite, "cell": cell, "round": round_index, "kind": kind, "going": false})
	var alive := 0
	for decal: Dictionary in _decals:
		if not bool(decal["going"]):
			alive += 1
	var i := 0
	while alive > MAX_DECALS and i < _decals.size():
		if not bool(_decals[i]["going"]):
			_fade(_decals[i])
			alive -= 1
		i += 1
	return sprite


## Dithers away every decal older than MAX_TURNS at round [param round_index] (WorldView calls it at each
## reconciliation).
func expire(round_index: int) -> void:
	for decal: Dictionary in _decals.duplicate():
		if not bool(decal["going"]) and round_index - int(decal["round"]) >= MAX_TURNS:
			_fade(decal)


## The decals lying (not going), oldest first: [{cell, kind, round}] (tests).
func decals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for decal: Dictionary in _decals:
		if not bool(decal["going"]):
			out.append({"cell": decal["cell"], "kind": decal["kind"], "round": decal["round"]})
	return out


## Removes every decal at once (a rebuild).
func clear() -> void:
	for decal: Dictionary in _decals:
		var sprite: Sprite2D = decal["sprite"]
		if is_instance_valid(sprite):
			sprite.queue_free()
	_decals.clear()


func _fade(decal: Dictionary) -> void:
	decal["going"] = true
	var sprite: Sprite2D = decal["sprite"]
	if not is_instance_valid(sprite):
		_decals.erase(decal)
		return
	if not is_inside_tree():
		_drop(decal)
		return
	var mat := ShaderMaterial.new()
	mat.shader = _DISSOLVE_SHADER
	mat.set_shader_parameter(&"edge_color", UiPalette.VOID)
	sprite.material = mat
	var tween := sprite.create_tween()
	tween.tween_method(func(value: float) -> void: mat.set_shader_parameter(&"progress", value), 0.0, 1.0, FADE) \
			.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_drop.bind(decal))


func _drop(decal: Dictionary) -> void:
	var sprite: Sprite2D = decal["sprite"]
	if is_instance_valid(sprite):
		sprite.queue_free()
	_decals.erase(decal)
