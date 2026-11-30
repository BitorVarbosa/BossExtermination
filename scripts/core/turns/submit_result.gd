class_name SubmitResult
extends RefCounted
## The outcome of submitting a player action (ARCHITECTURE §6.1, §7.1): accepted (the whole round resolved) or
## rejected with a short reason the UI shows as a toast or a slot shake (DECISIONS G4). Replaces Unity's
## SubmitRejection enum, whose result every caller ignored (turns_run spec §2.2).

## True when the action was valid and the round resolved.
var accepted: bool = false
## Why the action was rejected ("" when accepted).
var reason: String = ""


## Proposed: an accepted result.
static func ok() -> SubmitResult:
	var result := SubmitResult.new()
	result.accepted = true
	return result


## Proposed: a rejection whose player-facing reason is [param why].
static func rejected(why: String) -> SubmitResult:
	var result := SubmitResult.new()
	result.reason = why
	return result
