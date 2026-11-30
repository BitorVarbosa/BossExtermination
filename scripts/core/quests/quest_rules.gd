class_name QuestRules
extends Definition
## How a map picks and pays its quests (GDD §13.3 "Rewards", §13.4): the slots per mode, the clue quests, the reward
## rows per ring and M3a's fixed slots. Content: data/quests/quest_rules.tres (id [code]quest.rules[/code]). Created by
## BE phase B0 as data only; the POIs module (B5) owns it.

## The Standard slots' rings: camp (0), R1, R1, R2, R2, R3.
@export var slots: PackedInt32Array = PackedInt32Array([0, 1, 1, 2, 2, 3])
## The Expert slots' rings: camp, R1, R1, R2, R2, R3, R3, R4, R4.
@export var expert_slots: PackedInt32Array = PackedInt32Array([0, 1, 1, 2, 2, 3, 3, 4, 4])
## Clue quests per map (2).
@export var clue_quests: int = 2
## Redraws before a quest selection fails the build (10).
@export var redraws: int = 10
## M3a's fixed quests, one per slot in [member slots] order (GDD §20.3: Meat for the Camp; Goblin Purses, The Rat
## King's Court; Thin the Owlbears, The Missing Scout; Proof of the Shadow). Empty = the weighted draw of §13.4 (M3b).
@export var fixed_quests: Array[QuestDef] = []
## The reward rows per giver ring (camp and R1 share one).
@export var rewards: Array[QuestRewardEntry] = []
## RARE_PLUS's rarity weights (ELITE: 0 / 0 / 70 / 25 / 5), by Enums.Rarity.
@export var rare_plus_weights: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 70.0, 25.0, 5.0])
## CHOICE_OF_THREE's rarity weights (CHOICE: 0 / 0 / 85 / 15 / 0).
@export var choice_weights: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 85.0, 15.0, 0.0])
