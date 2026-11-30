class_name WindowsFakeContext
extends DungeonContext
## A DungeonContext for the windows tests (M14): the real run and the real window manager, with the toasts and
## rejections recorded instead of shown, so a test can check every refusal text and every report.

## Every toast, as "tone: text", in order.
var toasts: PackedStringArray = PackedStringArray()
## Every rejection reason, in order.
var rejections: PackedStringArray = PackedStringArray()
## The controls the rejections named (null entries included), in order.
var rejection_sources: Array[Control] = []


func toast(message: String, tone: StringName = &"info") -> void:
	toasts.append("%s: %s" % [tone, message])


func reject(reason: String, source: Control = null, _movement: bool = false) -> void:
	rejections.append(reason)
	rejection_sources.append(source)


## The last rejection, or "".
func last_rejection() -> String:
	return rejections[rejections.size() - 1] if not rejections.is_empty() else ""


## The last toast's text (without its tone), or "".
func last_toast() -> String:
	if toasts.is_empty():
		return ""
	var line := toasts[toasts.size() - 1]
	return line.substr(line.find(": ") + 2)
