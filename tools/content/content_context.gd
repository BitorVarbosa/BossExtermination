extends RefCounted
## The shared state of one run of the content generator (tools/content/build_content.gd): the definitions created
## so far by id, the DCSS texture loader and the saver that names every file after its id (ARCHITECTURE §4.8).
## It plays the role of Unity's BuildContext, minus its two traps (content spec §3.3, Q1, Q4): a file can never be
## written twice, and a texture path that does not exist is an error instead of a silent fuzzy fallback.

## Root of the generated content.
const DATA_ROOT := "res://data"
## Root of the DCSS art; every texture path of the tables is relative to it.
const DCSS_ROOT := "res://assets/dcss/"
## Resources that must live in their own file: ResourceSaver embeds anything without a path as a sub-resource, so
## saving a referrer before one of these would duplicate it (the checks in [method _check_value]).
const EXTERNAL_TYPES: Array[String] = [
	"Definition", "EnemyBehavior", "SpawnTable", "BiomeTiles", "GeneratorConfig", "LevelCurve",
	"ProgressionConfig", "GameRules", "InventoryLimits", "RarityPalette",
]

## Every definition saved so far, by id.
var defs: Dictionary = {}
## Non-definition resources saved so far (behaviours, spawn tables...), by a short key such as "behavior.chaser".
var extras: Dictionary = {}
## The 33 catalog items in Unity's catalog order (content spec §4.10.2): the chest loot pool.
var catalog: Array[ItemDef] = []
## Every file written, in save order.
var written: PackedStringArray = []
## Problems found while generating; the generator exits with an error code when this is not empty.
var errors: PackedStringArray = []


## The id's file name without extension: dots become underscores ([code]skill.e.bite[/code] ->
## [code]skill_e_bite[/code]).
static func file_stem(id: StringName) -> String:
	return String(id).replace(".", "_")


## The DCSS texture at [param rel] (relative to [constant DCSS_ROOT]). Records an error and returns null when the
## file does not exist, is not a texture or is not a 32x32 tile. Amended (DECISIONS SI4): a full `res://` path names
## art outside DCSS, such as the hero's skill icons under `res://assets/icons/skills/`.
func tex(rel: String) -> Texture2D:
	var path := rel if rel.begins_with("res://") else DCSS_ROOT + rel
	if not ResourceLoader.exists(path):
		errors.append("missing texture %s" % path)
		return null
	var texture := ResourceLoader.load(path) as Texture2D
	if texture == null:
		errors.append("not a texture: %s" % path)
		return null
	if texture.get_width() != 32 or texture.get_height() != 32:
		errors.append("not a 32x32 tile: %s (%dx%d)" % [path, texture.get_width(), texture.get_height()])
	return texture


## Saves [param def] as [code]data/<folder>/<file_stem(id)>.tres[/code] and registers it by id.
func save_def(def: Definition, folder: String) -> void:
	if def.id.is_empty():
		errors.append("a %s in %s has no id" % [_type_name(def), folder])
		return
	if defs.has(def.id):
		errors.append("duplicate id %s" % def.id)
		return
	if _save(def, "%s/%s/%s.tres" % [DATA_ROOT, folder, file_stem(def.id)]):
		defs[def.id] = def


## Saves [param res], a resource without an id, at [param rel_path] under the data root and registers it as
## [param key] in [member extras].
func save_extra(res: Resource, key: String, rel_path: String) -> void:
	if extras.has(key):
		errors.append("duplicate extra %s" % key)
		return
	if _save(res, DATA_ROOT.path_join(rel_path)):
		extras[key] = res


## The definition saved under [param id]; records an error (a build-order or typing mistake) when it is missing.
func get_def(id: StringName) -> Definition:
	if not defs.has(id):
		errors.append("unknown id %s (not built yet?)" % id)
		return null
	return defs[id] as Definition


## The element [param id].
func element(id: StringName) -> ElementDef:
	var value := get_def(id) as ElementDef
	_expect_type(id, value)
	return value


## The stat [param id].
func stat(id: StringName) -> StatDef:
	var value := get_def(id) as StatDef
	_expect_type(id, value)
	return value


## The condition [param id].
func condition(id: StringName) -> ConditionDef:
	var value := get_def(id) as ConditionDef
	_expect_type(id, value)
	return value


## The skill [param id].
func skill(id: StringName) -> SkillDef:
	var value := get_def(id) as SkillDef
	_expect_type(id, value)
	return value


## The item [param id].
func item(id: StringName) -> ItemDef:
	var value := get_def(id) as ItemDef
	_expect_type(id, value)
	return value


## The entity template [param id].
func template(id: StringName) -> EntityTemplate:
	var value := get_def(id) as EntityTemplate
	_expect_type(id, value)
	return value


## The non-definition resource saved as [param key].
func extra(key: String) -> Resource:
	if not extras.has(key):
		errors.append("unknown extra %s (not built yet?)" % key)
		return null
	return extras[key] as Resource


## Deletes everything under the data root (the generator's --force mode).
func clear_data() -> void:
	if DirAccess.dir_exists_absolute(DATA_ROOT):
		_remove_tree(DATA_ROOT)


func _expect_type(id: StringName, value: Resource) -> void:
	if value == null and defs.has(id):
		errors.append("%s has an unexpected type (%s)" % [id, _type_name(defs[id] as Resource)])


func _save(res: Resource, path: String) -> bool:
	_check_refs(res, res, path)
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		errors.append("cannot create %s (error %d)" % [path.get_base_dir(), err])
		return false
	err = ResourceSaver.save(res, path)
	if err != OK:
		errors.append("cannot save %s (error %d)" % [path, err])
		return false
	# Later referrers must see the file path, so they write an ext_resource instead of embedding a copy.
	res.take_over_path(path)
	written.append(path)
	return true


# Every resource [param res] stores must already have its own file when it is a definition, a texture or another
# external type; anything else is a sub-resource and is checked recursively.
func _check_refs(res: Resource, root: Resource, path: String) -> void:
	for prop: Dictionary in res.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var value: Variant = res.get(String(prop["name"]))
		if value is Array:
			for element_value: Variant in value:
				_check_value(element_value, root, path)
		else:
			_check_value(value, root, path)


func _check_value(value: Variant, root: Resource, path: String) -> void:
	if not value is Resource or value is Script:
		return
	var child := value as Resource
	if child == root:
		return
	if child is Texture2D or _is_external(child):
		if child.resource_path.is_empty() or child.resource_path.contains("::"):
			errors.append("%s references an unsaved %s" % [path, _type_name(child)])
		return
	if child.resource_path.is_empty():
		_check_refs(child, root, path)


func _is_external(res: Resource) -> bool:
	var script := res.get_script() as Script
	while script != null:
		if EXTERNAL_TYPES.has(String(script.get_global_name())):
			return true
		script = script.get_base_script()
	return false


func _type_name(res: Resource) -> String:
	if res == null:
		return "null"
	var script := res.get_script() as Script
	if script != null and not String(script.get_global_name()).is_empty():
		return String(script.get_global_name())
	return res.get_class()


func _remove_tree(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = true
	for sub: String in dir.get_directories():
		_remove_tree(dir_path.path_join(sub))
	for file: String in dir.get_files():
		DirAccess.remove_absolute(dir_path.path_join(file))
	DirAccess.remove_absolute(dir_path)
