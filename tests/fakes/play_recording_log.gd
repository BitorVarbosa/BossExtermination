class_name PlayRecordingLog
extends MessageLog
## Test helper of the play module (M15): a MessageLog that also keeps every added line in order, whatever the model's
## merging does, so a test can ask whether a refusal or a stop reason was logged and in which tone.

## Every line added, in order: {"text": String, "tone": StringName}.
var lines: Array[Dictionary] = []


func add(line_text: String, tone: StringName, round_index: int) -> void:
	lines.append({"text": line_text, "tone": tone})
	super.add(line_text, tone, round_index)


## Whether a line equal to [param text] was added (with [param tone] unless it is empty).
func has_line(text: String, tone: StringName = &"") -> bool:
	for entry: Dictionary in lines:
		if entry["text"] == text and (tone == &"" or entry["tone"] == tone):
			return true
	return false


## Whether a line containing [param fragment] was added.
func has_fragment(fragment: String) -> bool:
	for entry: Dictionary in lines:
		if String(entry["text"]).contains(fragment):
			return true
	return false
