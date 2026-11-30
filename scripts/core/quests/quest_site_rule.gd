class_name QuestSiteRule
extends Resource
## Where a SCOUT landmark or a SLAY_CHAMPION site goes (GDD §13.3 `site_rule {ring offset, bearing window,
## distance}`, §13.4 "Quest sites"), reserved in the `sites` step when its quest is selected. Created by BE phase B0 as
## data only; the POIs module (B5) owns it (the world module, B4, places by it).

## The site's ring relative to the giver's (The Missing Scout: +1); ignored when [member fixed_ring] is set.
@export var ring_offset: int = 0
## A fixed ring instead (The Elder's Fear: R1); -1 = use [member ring_offset].
@export var fixed_ring: int = -1
## The bearing window around the boss bearing θ_b, ± degrees (30, 45); 0 = any bearing.
@export var bearing_window: float = 0.0
## The distance window (min, max cells; from the campfire or the giver per [member from_giver]); max 0 = no limit.
@export var distance: Vector2i = Vector2i.ZERO
## True when [member distance] counts from the giver (The Missing Scout: ≥ 15 from the giver).
@export var from_giver: bool = false
## A SLAY site: in a region beside the exclusive one, this far from its border (min, max: 4-12); zero = no rule.
@export var exclusive_border: Vector2i = Vector2i.ZERO
