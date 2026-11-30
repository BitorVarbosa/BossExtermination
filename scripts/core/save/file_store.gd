@abstract
class_name FileStore
extends RefCounted
## Abstract keyed text storage under SaveService (ARCHITECTURE §12; saving_menus spec §2.7): UserFileStore in the
## game, MemoryFileStore in tests. Subclasses implement the primitives; [method write_text_atomic] builds the
## DECISIONS S1 write on them (save.json.tmp, rotate the old file to .bak, rename the temp into place), so the
## recovery rules are written and tested once. Unity's store could leave no file at all (spec Q4).
##
## Every store can simulate failures (DECISIONS S1, S3: the failed-save paths must be testable): [member fail_writes]
## fails every change, [method fail_on] fails one operation on one key, and [member crash_after] lets a number of
## changes succeed and fails every later one, as if the process had died in the middle of a write sequence.
## Subclasses call [method _fault] at the start of each mutating primitive and [method _read_fails] in
## [method read_text].

## Proposed: suffix of the temp file [method write_text_atomic] writes first.
const TMP_SUFFIX := ".tmp"
## Proposed: suffix of the previous version [method write_text_atomic] keeps.
const BAK_SUFFIX := ".bak"

## Proposed: when true, every mutating primitive ([method write_text], [method rename], [method delete]) fails and
## changes nothing.
var fail_writes: bool = false
## Proposed: when 0 or more, the number of mutating operations that still succeed; every later one fails (a simulated
## process death: the cleanup steps of [method write_text_atomic] fail too). -1 = off.
var crash_after: int = -1
## Proposed: every mutating operation attempted, in call order, as [code]"<op>:<key>"[/code] (op: write, rename,
## delete; a rename logs its source key), for tests that assert a write sequence.
var op_log: PackedStringArray = PackedStringArray()

var _failing: Dictionary[String, bool] = {}


## True when [param key] exists.
@abstract func exists(key: String) -> bool


## The text stored under [param key] ("" when it is missing: check [method exists]).
@abstract func read_text(key: String) -> String


## Stores [param text] under [param key], replacing it; "" or the error.
@abstract func write_text(key: String, text: String) -> String


## Renames [param from_key] to [param to_key], replacing [param to_key]; "" or the error (a missing
## [param from_key] is an error).
@abstract func rename(from_key: String, to_key: String) -> String


## Deletes [param key]; true when it existed and was removed.
@abstract func delete(key: String) -> bool


## Every key of the store.
@abstract func list_keys() -> PackedStringArray


## Proposed: the atomic write of DECISIONS S1 on top of the primitives: [param text] to [code]key + ".tmp"[/code],
## the current [param key] rotated to [code]key + ".bak"[/code], then the temp renamed to [param key]; "" or the
## error. On a failure the current file is left in place (restored from the backup when the last rename failed) and
## the temp is removed, so a failed write never loses the last good save. A crash between the rotation and the last
## rename leaves the complete temp file, which SaveService recovers on the next load.
func write_text_atomic(key: String, text: String) -> String:
	var tmp_key := key + TMP_SUFFIX
	var bak_key := key + BAK_SUFFIX
	var error := write_text(tmp_key, text)
	if not error.is_empty():
		delete(tmp_key)
		return error
	var rotated := false
	if exists(key):
		error = rename(key, bak_key)
		if not error.is_empty():
			delete(tmp_key)
			return error
		rotated = true
	error = rename(tmp_key, key)
	if not error.is_empty():
		if rotated and not exists(key):
			rename(bak_key, key)
		delete(tmp_key)
		return error
	return ""


## Proposed: makes the next [param op] ([code]"write"[/code], [code]"rename"[/code], [code]"delete"[/code] or
## [code]"read"[/code]) on [param key] fail, until [method clear_faults]. A rename matches its source key; a failed
## read returns "" as if the file were empty.
func fail_on(op: String, key: String) -> void:
	_failing["%s:%s" % [op, key]] = true


## Proposed: removes every simulated failure ([member fail_writes], [method fail_on], [member crash_after]) and
## clears [member op_log].
func clear_faults() -> void:
	fail_writes = false
	crash_after = -1
	_failing.clear()
	op_log.clear()


## For subclasses: logs the mutating [param op] on [param key] and returns the simulated failure to report, or "".
func _fault(op: String, key: String) -> String:
	var entry := "%s:%s" % [op, key]
	op_log.append(entry)
	if fail_writes:
		return "Simulated write failure (%s)." % entry
	if _failing.has(entry):
		return "Simulated failure (%s)." % entry
	if crash_after == 0:
		return "Simulated crash before %s." % entry
	if crash_after > 0:
		crash_after -= 1
	return ""


## For subclasses: true when a read of [param key] must fail ([method fail_on] with [code]"read"[/code]).
func _read_fails(key: String) -> bool:
	return _failing.has("read:%s" % key)
