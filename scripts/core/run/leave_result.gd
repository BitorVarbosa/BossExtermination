class_name LeaveResult
extends RefCounted
## The outcome of RunSession.confirm_leave (ARCHITECTURE §7.1, DECISIONS S3): either the run ended (with its summary)
## or the commit failed and the dialog stays open with the error, the run going on and the leave XP not granted
## (Unity granted it again on every retry, turns_run spec Q7).

## True when the run ended (saved, or a revisit that keeps nothing).
var ok: bool = false
## The save error when the commit failed ("" otherwise).
var error: String = ""
## The run's summary when [member ok]; null otherwise.
var result: RunResult
