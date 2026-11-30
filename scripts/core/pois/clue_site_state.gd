class_name ClueSiteState
extends PoiSite
## A clue site's run state (GDD §13.8, §18.6): inspected or not, and the XP its inspection pays (1 kill at its ring's
## low level, before the hunt XP rate). Inspected once; afterwards its window only shows the story. Run state, never
## saved. The POIs module (B5) owns it.

## True once inspected.
var inspected: bool = false
## The round it was inspected (-1: not yet).
var inspected_round: int = -1
## The base XP its inspection pays (PoiDef.xp_kills × the kill XP at its ring band's low level).
var xp: int = 0
