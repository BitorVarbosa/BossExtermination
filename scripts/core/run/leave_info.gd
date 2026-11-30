class_name LeaveInfo
extends RefCounted
## What the leave dialog must say before the player confirms (ARCHITECTURE §7.1, DECISIONS S3): whether this is a
## first visit (progress is saved) or a revisit (nothing is kept), the ironman note, and the leave XP a successful
## commit would grant. Emitted with RunSession.leave_requested (RunSession.leave_info builds it).

## True when the profile has not committed this dungeon yet: leaving saves the run.
var first_visit: bool = false
## True for an ironman profile (the dialog adds a note).
var ironman: bool = false
## XP the leave grants after a successful commit (leave_xp x the run multiplier); 0 on a revisit.
var xp_reward: int = 0
## Proposed addition: the run's XP multiplier ("Leaving earns +500 XP (online daily ×10).", UI_DESIGN 4.17).
var multiplier: float = 1.0
## Proposed addition: true for a daily ("Today's daily will be marked completed.").
var daily: bool = false
## Addition (DECISIONS AB; ARCHITECTURE §24.4): true for an Abyss descent (the dialog's own title and lines).
var abyss: bool = false
## Addition (AB10): the floor the descent leaves from, 1-based.
var floor_number: int = 0
## Addition (AB10): the purse the leave banks.
var purse: int = 0
## Addition (AB7): the landings whose bounty this leave would pay, and their total.
var bounty_floors: Array[int] = []
## See [member bounty_floors].
var bounty_gold: int = 0
## Addition (AB9): the paydays owed so far, paid from the treasury when the descent ends.
var paydays_owed: int = 0
## Addition (DECISIONS WE6; ARCHITECTURE §30.4): a weekend daily's last floor, when a first visit stands below it (the
## dialog's "From floor 4: +1,000 XP."); 0 otherwise.
var weekend_floor: int = 0
## Addition (WE6): the XP a first-visit leave from [member weekend_floor] would add; 0 when there is none.
var weekend_xp: int = 0
