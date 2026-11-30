extends RefCounted
## Writes a resource as Godot's text resource format (format=3) with stable ids, for the content tables' generator
## (tools/content/build_tables.gd). ResourceSaver gives every external and sub-resource a random id, so the same row
## saved twice would differ; this writer numbers them in a fixed walk instead, so a row that did not change writes the
## same bytes, the generator rewrites a file only when its row changed, and the check mode compares texts
## (DECISIONS CU29). A resource is referenced by path when it is a script, a texture, a definition the generator
## builds in this run ([member generated]) or any resource loaded from its own file; everything else is a
## sub-resource. Properties equal to their script's default are left out, as Godot does.

## Resources built in this run by the generator, by the path their file will have (Resource -> "res://...").
var generated: Dictionary = {}

var _ext_order: Array[String] = []
var _ext_types: Dictionary = {}
var _ext_ids: Dictionary = {}
var _sub_order: Array[Resource] = []
var _sub_ids: Dictionary = {}
var _defaults: Dictionary = {}


## The whole file text of [param res] (a script-based resource) with [param comment] as a `;` line under the header.
func text_of(res: Resource, comment: String) -> String:
	_ext_order.clear()
	_ext_types.clear()
	_ext_ids.clear()
	_sub_order.clear()
	_sub_ids.clear()
	for prop: String in _stored(res):
		_collect(res.get(prop))
	_ext(res.get_script() as Script)
	var lines := PackedStringArray()
	var script := res.get_script() as Script
	var class_attr := ""
	if script != null and not String(script.get_global_name()).is_empty():
		class_attr = ' script_class="%s"' % script.get_global_name()
	lines.append('[gd_resource type="Resource"%s format=3]' % class_attr)
	if not comment.is_empty():
		lines.append("; " + comment)
	lines.append("")
	for path: String in _ext_order:
		lines.append('[ext_resource type="%s" path="%s" id="%s"]' % [_ext_types[path], path, _ext_ids[path]])
	if not _ext_order.is_empty():
		lines.append("")
	for sub: Resource in _sub_order:
		lines.append('[sub_resource type="%s" id="%s"]' % [_type_of(sub), _sub_ids[sub]])
		lines.append_array(_body(sub))
		lines.append("")
	lines.append("[resource]")
	lines.append_array(_body(res))
	return "\n".join(lines) + "\n"


# The property lines of [param res]: its script first, then every stored property that differs from its default.
func _body(res: Resource) -> PackedStringArray:
	var out := PackedStringArray()
	var script := res.get_script() as Script
	if script != null:
		out.append('script = ExtResource("%s")' % _ext_ids[script.resource_path])
	for prop: String in _stored(res):
		out.append("%s = %s" % [prop, _render(res.get(prop))])
	return out


# Stored properties of [param res] whose value differs from a fresh instance's, in property-list order.
func _stored(res: Resource) -> PackedStringArray:
	var out := PackedStringArray()
	var fresh := _fresh(res)
	for info: Dictionary in res.get_property_list():
		if (int(info["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var prop := String(info["name"])
		if prop in ["script", "resource_path", "resource_scene_unique_id"]:
			continue
		var value: Variant = res.get(prop)
		if fresh != null and _same(value, fresh.get(prop)):
			continue
		out.append(prop)
	return out


func _fresh(res: Resource) -> Object:
	var script := res.get_script() as Script
	var key: Variant = res.get_class()
	if script != null:
		key = script
	if not _defaults.has(key):
		_defaults[key] = script.new() if script != null else ClassDB.instantiate(res.get_class())
	return _defaults[key]


static func _same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Array:
		var left: Array = a
		var right: Array = b
		if left.size() != right.size():
			return false
		for i in left.size():
			if not _same(left[i], right[i]):
				return false
		return true
	return a == b


func _is_external(res: Resource) -> bool:
	if res is Script or generated.has(res):
		return true
	return not res.resource_path.is_empty() and not res.resource_path.contains("::")


func _path_of(res: Resource) -> String:
	return String(generated[res]) if generated.has(res) else res.resource_path


func _type_of(res: Resource) -> String:
	if res is Script:
		return "Script"
	if res is Texture2D:
		return "Texture2D"
	if res.get_script() != null:
		return "Resource"
	return res.get_class()


func _ext(res: Resource) -> void:
	if res == null:
		return
	var path := _path_of(res)
	if _ext_ids.has(path):
		return
	_ext_order.append(path)
	_ext_types[path] = _type_of(res)
	_ext_ids[path] = "%d" % _ext_order.size()


# Walks a value: external resources get an id in first-seen order, sub-resources are listed after their children.
func _collect(value: Variant) -> void:
	if value is Resource:
		var res := value as Resource
		if _is_external(res):
			_ext(res)
			return
		if _sub_ids.has(res):
			return
		_ext(res.get_script() as Script)
		for prop: String in _stored(res):
			_collect(res.get(prop))
		_sub_order.append(res)
		_sub_ids[res] = "Resource_%d" % _sub_order.size()
	elif value is Array:
		var arr: Array = value
		if arr.is_typed() and arr.get_typed_script() != null:
			_ext(arr.get_typed_script() as Script)
		for item: Variant in arr:
			_collect(item)
	elif value is Dictionary:
		var dict: Dictionary = value
		for key: Variant in dict:
			_collect(key)
			_collect(dict[key])


func _render(value: Variant) -> String:
	if value is Resource:
		var res := value as Resource
		if _is_external(res):
			return 'ExtResource("%s")' % _ext_ids[_path_of(res)]
		return 'SubResource("%s")' % _sub_ids[res]
	if value is Array:
		var arr: Array = value
		var items := PackedStringArray()
		for item: Variant in arr:
			items.append(_render(item))
		var inner := "[%s]" % ", ".join(items)
		if not arr.is_typed():
			return inner
		var type_text := type_string(arr.get_typed_builtin())
		if arr.get_typed_builtin() == TYPE_OBJECT:
			var script := arr.get_typed_script() as Script
			if script != null:
				type_text = 'ExtResource("%s")' % _ext_ids[script.resource_path]
			else:
				type_text = String(arr.get_typed_class_name())
		return "Array[%s](%s)" % [type_text, inner]
	if value is Dictionary and _holds_resource(value):
		var dict: Dictionary = value
		var pairs := PackedStringArray()
		for key: Variant in dict:
			pairs.append("%s: %s" % [_render(key), _render(dict[key])])
		return "{\n%s\n}" % ",\n".join(pairs)
	return var_to_str(value)


static func _holds_resource(dict: Dictionary) -> bool:
	for key: Variant in dict:
		if key is Resource or dict[key] is Resource:
			return true
	return false
