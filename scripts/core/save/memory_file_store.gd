class_name MemoryFileStore
extends FileStore
## An in-memory FileStore for headless tests (ARCHITECTURE §12, §13), with the fault injection of FileStore: unlike
## Unity's InMemoryFileStore, which could never fail (saving_menus spec §2.9), it can refuse any write, rename or
## delete, or "crash" in the middle of a write sequence, so the failed-commit and recovery paths (DECISIONS S1, S3)
## are tested too.

## Proposed: the stored texts by key (tests may read or plant files here directly).
var files: Dictionary[String, String] = {}


## True when [param key] is stored.
func exists(key: String) -> bool:
	return files.has(key)


## The stored text ("" when missing or when a read failure is simulated).
func read_text(key: String) -> String:
	if _read_fails(key) or not files.has(key):
		return ""
	return files[key]


## Stores [param text] under [param key]; "" or the simulated failure.
func write_text(key: String, text: String) -> String:
	var fault := _fault("write", key)
	if not fault.is_empty():
		return fault
	files[key] = text
	return ""


## Moves [param from_key] to [param to_key], replacing it; fails when a failure is simulated or when
## [param from_key] is missing.
func rename(from_key: String, to_key: String) -> String:
	var fault := _fault("rename", from_key)
	if not fault.is_empty():
		return fault
	if not files.has(from_key):
		return "Missing file: %s" % from_key
	var text: String = files[from_key]
	files.erase(from_key)
	files[to_key] = text
	return ""


## Removes [param key]; true when it existed (false when a failure is simulated).
func delete(key: String) -> bool:
	if not _fault("delete", key).is_empty():
		return false
	return files.erase(key)


## Every stored key, in insertion order.
func list_keys() -> PackedStringArray:
	return PackedStringArray(files.keys())
