class_name QuestRewardEntry
extends Resource
## One reward row of QuestRules (GDD §13.3 "Rewards"): a giver ring's level, which prices the XP (6 × kill XP) and the
## gold (6 × kill gold), and the reward item's level cap (min(cap, hero level + 2)). Created by BE phase B0 as data
## only; the POIs module (B5) owns it.

## The giver's ring (0 = the camp).
@export var ring: int = 0
## The ring level on Standard (camp and R1 3, R2 7, R3 11).
@export var ring_level: int = 3
## The ring level on Expert (3, 7, 12, 17).
@export var expert_ring_level: int = 3
## The reward item level's cap on Standard (5, 9, 13).
@export var item_level_cap: int = 5
## The cap on Expert (5, 10, 15, 19).
@export var expert_item_level_cap: int = 5
