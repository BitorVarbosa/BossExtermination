class_name ReplayBeat
extends RefCounted
## One compiled beat of a batch (UI_DESIGN 8.1): its motion events, the impacts played at its anchor (the lunge's apex,
## the missile's arrival, the end of a walk), the feedback that starts with it, when it starts on the batch's unscaled
## clock and how long it blocks. Data only: BeatCompiler builds beats, ReplayPlayer plays them and the tests read them
## (Appendix B 7). Keeping the schedule as data is what lets the replay fix Unity's choppy movement by construction:
## every walker of a round shares one WAVE beat, and the player only scales the times (speed, fast-forward, floor).
##
## Play order of a beat: [member feedback] and [member motions] at its start, then [member impacts] from the anchor
## ([member impact_at] after the start) at their own [member impact_times]; it stops blocking at [member duration].

## Proposed: What a beat plays: WAVE every first move of the round together; MOVE a move outside the wave (a hit actor's
## own move, a push, a second move); LUNGE a melee attack; BUMP an interaction bump; CAST a cast pulse or self cast;
## PROJECTILE a missile; TELEPORT a blink; SPAWN, DESPAWN, OPEN and DEATH their events; FLOOR_CHANGE the fade, build and
## fade-in of a descent; TICK the hero's start-of-turn tick; FEEDBACK non-blocking events on their own.
enum Kind { WAVE, MOVE, LUNGE, BUMP, CAST, PROJECTILE, TELEPORT, SPAWN, DESPAWN, OPEN, DEATH, FLOOR_CHANGE, TICK, FEEDBACK }

## Proposed: What the beat plays.
var kind: Kind = Kind.FEEDBACK

## Proposed: The entity whose turn the beat belongs to (0 for none; a WAVE: the hero when it walks, else 0).
var actor_id: int = 0

## Proposed: The batch turn of the beat (VisualBatch.turn_of); -1 for none (the opening batch has no turns).
var turn: int = -1

## Proposed: The motion events, played at the start (a wave holds every walker's MOVE; SPAWN, DESPAWN and OPEN beats
## hold their structural events here).
var motions: Array[VisualEvent] = []

## Proposed: The events played from the anchor: the motions' nested impacts (depth-first), then the turn's later events
## that belong to this beat (its trailing feedback, a DEATH and what follows it, the new floor's SPAWNs).
var impacts: Array[VisualEvent] = []

## Proposed addition: The unscaled time of each of [member impacts] after the anchor, index-aligned (a death 0.10 s
## after its hit, the XP popup 0.15 s after the death, a condition popup 0.10 s after its number, pickups 0.12 s apart,
## the hero's tick numbers 0.10 s apart; UI_DESIGN 8.2).
var impact_times: PackedFloat64Array = PackedFloat64Array()

## Proposed: The non-blocking events that start with the beat, in recorded order (the tick feedback of the actors of a
## wave, an alert, the lead-in of a turn).
var feedback: Array[VisualEvent] = []

## Proposed: When the beat starts, in unscaled seconds from the batch's start: the end of the previous blocking beat
## plus [member delay].
var start: float = 0.0

## Proposed addition: The unscaled wait between the end of the previous blocking beat and this beat's start, usually 0:
## a beat waits until the texts that earlier beats play on its subjects have appeared, so a burn tick never shows
## before the hit and the "Burn ×2" that caused it (UI_DESIGN 8.1 rule 3: cause before effect).
var delay: float = 0.0

## Proposed: How long the beat blocks, unscaled (0 for a non-blocking beat).
var duration: float = 0.0

## Proposed addition: The unscaled time from the start to the anchor, where [member impacts] start: the lunge's apex,
## the bump's apex, the projectile's arrival, the end of a walk or a cast pulse, the self cast's aura time, the blink's
## jump, the floor change's black screen.
var impact_at: float = 0.0

## Proposed addition: The unscaled time from the anchor to the end of the blocking part (the next attacker's delay or
## the lunge's return, the bump's way back, the blink's fade-in, the floor's fade-in, a push's slide).
var tail: float = 0.0

## Proposed: Whether input waits for the beat.
var blocking: bool = true

## Proposed addition: The unscaled duration of one walked cell of the beat's MOVE motions (a wave's 0.12 s or chained
## 0.25 s; a push slides this long per cell).
var move_seconds: float = 0.0

## Proposed addition: Whether the walks use LINEAR easing (a chained wave: no stop at cell centres), else SINE in-out.
var linear: bool = false

## BE (GDD §18.3 "Unseen beats take no time"): every event of the beat is unseen (VisualEvent.seen false: none of its
## places lay in the hero's view before or after the round) and none is an ANNOUNCE: it takes 0 s, plays no cue, draws
## nothing and logs no line; the replay only applies its outcome to the views.
var unseen: bool = false


## Proposed: When the beat stops blocking, unscaled.
func end_time() -> float:
	return start + duration


## Proposed: Every event of the beat in play order (feedback, motions, impacts).
func events() -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	out.append_array(feedback)
	out.append_array(motions)
	out.append_array(impacts)
	return out


## Proposed addition: The ids of the entities the beat shows (every event's subject; 0 left out), for the field-of-view
## fades of UI_DESIGN 8.1 step 5.
func subject_ids() -> PackedInt32Array:
	var out := PackedInt32Array()
	for ev: VisualEvent in events():
		if ev.entity_id != 0 and not out.has(ev.entity_id):
			out.append(ev.entity_id)
	return out


## Proposed addition: The name of [member kind] (Kind key), for logs and test messages.
func kind_name() -> String:
	var names: Array = Kind.keys()
	if kind < 0 or kind >= names.size():
		return "KIND_%d" % kind
	var key: String = names[kind]
	return key


## A one-line description for debugging and test failure messages, e.g. "LUNGE t1 @0.120+0.110 [LUNGE #4 ...] +5".
func _to_string() -> String:
	var parts := PackedStringArray()
	for ev: VisualEvent in motions:
		parts.append(str(ev))
	return "%s t%d @%.3f+%.3f%s%s [%s] lead %d, impacts %d" % [kind_name(), turn, start, duration,
		"" if blocking else " (free)", " (waits %.3f)" % delay if delay > 0.0 else "", ", ".join(parts),
		feedback.size(), impacts.size()]
