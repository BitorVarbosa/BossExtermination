class_name FountainState
extends PoiSite
## A fountain's run state (GDD §13.7, §18.6): the round it flows again after a drink and whether a boss scorched it
## for good. A drink at round r cools it until round r + PoiDef.cooldown (150). Pyraxis's scorching (M3b) sets
## [member scorched] through Pois.scorch. Run state, never saved. The POIs module (B5) owns it.

## The first round it can be drunk from again (0: ready from the start).
var ready_round: int = 0
## True once a boss boiled it dry (permanent).
var scorched: bool = false
## The display name of the boss that scorched it ("Pyraxis"), for its refusal line.
var scorched_by: String = ""
## True for the Hunter's Camp's spring (scorched last).
var is_camp: bool = false


## Its state on round [param round_index] (an Enums.FountainState value).
func state_at(round_index: int) -> int:
	if scorched:
		return Enums.FountainState.SCORCHED
	if round_index < ready_round:
		return Enums.FountainState.COOLING
	return Enums.FountainState.READY


## The turns left before it flows again on round [param round_index] (0 when ready or scorched).
func turns_left(round_index: int) -> int:
	if scorched:
		return 0
	return maxi(0, ready_round - round_index)
