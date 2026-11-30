class_name AutoplayReport
extends RefCounted
## What one autoplay run did and found (M17 integration): its spec, how it ended, the numbers of the end, the coverage
## tally (what the bot chose and which door of the presentation each action went through), the gaps of the keyboard
## and mouse paths (UI_DESIGN Appendix B 11: an action the binding docs give a key or a click that the run could not
## play that way), the problems (failed checks, engine messages, soft-locks) and the checksum of every round, so a
## second play of the same seed and mode can be compared.

## The run's spec.
var spec: AutoplaySpec = null
## How the run ended: an Enums.RunEnd name ("DIED", "LEFT_SAVED", "ABANDONED"...), or "NONE" when it never ended.
var outcome: String = "NONE"
## The rounds played.
var rounds: int = 0
## The floors reached (1-based count).
var floors: int = 0
## The kills, XP gained and levels gained the result reported.
var kills: int = 0
var xp_gained: int = 0
var levels_gained: int = 0
## The real seconds the run took.
var seconds: float = 0.0
## The checksum of every batch and of the end state.
var checksum: String = ""
## The problems found (each one fails the run).
var problems: PackedStringArray = PackedStringArray()
## Problems beyond the checker's cap.
var dropped: int = 0
## What the bot and the driver did, by kind ("melee", "keys:step", "mouse:travel"...).
var tally: Dictionary[StringName, int] = {}
## The keyboard and mouse gaps: "keys: <action>" -> the first detail seen.
var gaps: Dictionary[String, String] = {}
## How often each gap was hit.
var gap_counts: Dictionary[String, int] = {}
## Node, object and orphan counts after the run was freed.
var nodes_after: int = 0
var objects_after: int = 0
var orphans_after: int = 0


## Counts [param kind] in the tally.
func count(kind: StringName, amount: int = 1) -> void:
	tally[kind] = tally.get(kind, 0) + amount


## Records the gap [param key] ("keys: equip_move") with its first [param detail].
func gap(key: String, detail: String) -> void:
	if not gaps.has(key):
		gaps[key] = detail
	gap_counts[key] = gap_counts.get(key, 0) + 1


## Whether the run passed (no problem).
func passed() -> bool:
	return problems.is_empty() and dropped == 0


## The tally as one sorted "kind=n" list.
func tally_text() -> String:
	var keys: Array = tally.keys()
	keys.sort()
	var parts := PackedStringArray()
	for kind: StringName in keys:
		parts.append("%s=%d" % [kind, tally[kind]])
	return " ".join(parts)


## The run's report line: its index, seed, mode, kind, rounds, floors, outcome and tally.
func line() -> String:
	var head := "RUN %d %s seed=%d mode=%s kind=%s style=%s speed=%s" % [spec.index, "PASS" if passed() else "FAIL",
		spec.run_seed, spec.mode, spec.kind_text(), spec.style, spec.speed]
	var numbers := "rounds=%d floors=%d outcome=%s kills=%d xp=%d levels=%d time=%.1fs" % [rounds, floors, outcome,
		kills, xp_gained, levels_gained, seconds]
	return "%s %s problems=%d gaps=%d tally={%s}" % [head, numbers, problems.size() + dropped, gaps.size(),
		tally_text()]
