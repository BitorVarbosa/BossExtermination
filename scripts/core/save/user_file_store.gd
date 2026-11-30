class_name UserFileStore
extends FileStore
## The real FileStore: keys are file names under a user:// folder (ARCHITECTURE §12, DECISIONS S1), written with
## FileAccess (flushed) and renamed with DirAccess. The save path's only file-system code, so SaveService stays
## testable over MemoryFileStore; SaveManager creates it over [code]user://saves[/code]. It supports the fault
## injection of FileStore, so the failure paths can also be exercised on a real disk.
##
## Reads never log engine errors: a file that is not valid UTF-8 (bit rot, a foreign editor) is decoded leniently
## with U+FFFD replacement characters, and a leading byte-order mark is dropped, so the JSON layer decides whether
## the content is usable.

## Proposed: the folder the keys are relative to.
var root: String = "user://"


## Proposed: creates a store over [param root_dir] (created on the first write).
func _init(root_dir: String = "user://") -> void:
	root = root_dir


## Proposed: the path of [param key] under [member root].
func path_for(key: String) -> String:
	return root.path_join(key)


## True when the file of [param key] exists.
func exists(key: String) -> bool:
	return FileAccess.file_exists(path_for(key))


## The file's text ("" when it is missing, unreadable or a read failure is simulated).
func read_text(key: String) -> String:
	if _read_fails(key):
		return ""
	var path := path_for(key)
	if not FileAccess.file_exists(path):
		return ""
	return decode_utf8(FileAccess.get_file_as_bytes(path))


## Writes the file of [param key] (creating [member root] when needed) and flushes it; "" or the error.
func write_text(key: String, text: String) -> String:
	var fault := _fault("write", key)
	if not fault.is_empty():
		return fault
	var dir_error := DirAccess.make_dir_recursive_absolute(root)
	if dir_error != OK:
		return "Could not create the folder %s (%s)." % [root, error_string(dir_error)]
	var path := path_for(key)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "Could not open %s for writing (%s)." % [path, error_string(FileAccess.get_open_error())]
	var stored := file.store_string(text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not stored or (write_error != OK and write_error != ERR_FILE_EOF):
		return "Could not write %s (%s)." % [path, error_string(write_error)]
	return ""


## Renames a file, replacing the destination; "" or the error.
func rename(from_key: String, to_key: String) -> String:
	var fault := _fault("rename", from_key)
	if not fault.is_empty():
		return fault
	var from_path := path_for(from_key)
	var to_path := path_for(to_key)
	if not FileAccess.file_exists(from_path):
		return "Missing file: %s" % from_path
	var error := DirAccess.rename_absolute(from_path, to_path)
	if error != OK and FileAccess.file_exists(to_path):
		# Some platforms refuse to replace the destination: remove it and try once more.
		DirAccess.remove_absolute(to_path)
		error = DirAccess.rename_absolute(from_path, to_path)
	if error != OK:
		return "Could not rename %s to %s (%s)." % [from_path, to_path, error_string(error)]
	return ""


## Deletes the file of [param key]; true when it existed and was removed.
func delete(key: String) -> bool:
	if not _fault("delete", key).is_empty():
		return false
	var path := path_for(key)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


## The file names directly under [member root] (empty when the folder does not exist yet).
func list_keys() -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(root):
		return PackedStringArray()
	var dir := DirAccess.open(root)
	if dir == null:
		return PackedStringArray()
	return dir.get_files()


## Proposed: [param bytes] as text: UTF-8 without the engine's error log for invalid sequences (each invalid byte
## becomes U+FFFD), and without a leading byte-order mark.
static func decode_utf8(bytes: PackedByteArray) -> String:
	var start := 0
	if bytes.size() >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF:
		start = 3
	if _is_valid_utf8(bytes, start):
		return bytes.slice(start).get_string_from_utf8()
	return _decode_lenient(bytes, start)


## Byte length of the UTF-8 sequence that starts at [param index], or 0 when it is invalid (overlong forms,
## surrogates and code points above U+10FFFF included).
static func _sequence_length(bytes: PackedByteArray, index: int) -> int:
	var lead := bytes[index]
	var length := 0
	var minimum := 0
	if lead < 0x80:
		return 1
	elif lead >= 0xC2 and lead <= 0xDF:
		length = 2
		minimum = 0x80
	elif lead >= 0xE0 and lead <= 0xEF:
		length = 3
		minimum = 0x800
	elif lead >= 0xF0 and lead <= 0xF4:
		length = 4
		minimum = 0x10000
	else:
		return 0
	if index + length > bytes.size():
		return 0
	var code := lead & (0xFF >> (length + 1))
	for offset: int in range(1, length):
		var next := bytes[index + offset]
		if next & 0xC0 != 0x80:
			return 0
		code = (code << 6) | (next & 0x3F)
	if code < minimum or code > 0x10FFFF or (code >= 0xD800 and code <= 0xDFFF):
		return 0
	return length


## ASCII bytes (nearly all of a save) are skipped inline: a function call per byte doubled the load time of a large
## save.
static func _is_valid_utf8(bytes: PackedByteArray, start: int) -> bool:
	var index := start
	var size := bytes.size()
	while index < size:
		if bytes[index] < 0x80:
			index += 1
			continue
		var length := _sequence_length(bytes, index)
		if length == 0:
			return false
		index += length
	return true


static func _decode_lenient(bytes: PackedByteArray, start: int) -> String:
	var parts := PackedStringArray()
	var index := start
	while index < bytes.size():
		var length := _sequence_length(bytes, index)
		if length == 0:
			parts.append(String.chr(0xFFFD))
			index += 1
		else:
			parts.append(bytes.slice(index, index + length).get_string_from_utf8())
			index += length
	return "".join(parts)
