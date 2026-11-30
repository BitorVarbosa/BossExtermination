class_name QuestDef
extends Definition
## A quest of the pool (GDD §13.3 "QuestDef", §13.4): its giver's look, the rings it may fill, the goal and target,
## the rewards and the texts. Definition.display_name is its title ("Thin the Owlbears"). Content:
## data/quests/quest_<id>.tres (id [code]quest.<id>[/code]). Created by BE phase B0 as data only; the POIs module (B5)
## owns it (additive changes only).

## The giver's look.
@export var giver: NpcDef
## The slot rings it may fill (min, max; 0 = the camp).
@export var rings: Vector2i = Vector2i(1, 2)
## The goal (an Enums.QuestGoal value).
@export var goal: Enums.QuestGoal = Enums.QuestGoal.KILL_KIND
## KILL_KIND: the kind to kill.
@export var target_kind: EntityTemplate
## KILL_FAMILY: the family key (EntityKindDef.family: &"vermin").
@export var target_family: StringName = &""
## COLLECT: the item to hold (Raw Meat, the Coin Sack, a quest item).
@export var target_item: ItemDef
## SCOUT: the landmark (a PoiDef of kind LANDMARK).
@export var target_landmark: PoiDef
## N.
@export var amount: int = 1
## COLLECT of a quest-only item: where it drops while the quest is active; null = none.
@export var quest_drop: QuestDrop
## SCOUT and SLAY_CHAMPION: where the site goes; null = none.
@export var site_rule: QuestSiteRule
## SLAY_CHAMPION: the champion; null = none.
@export var champion: QuestChampion
## True for a clue quest: +1 Lair Intel at turn-in.
@export var is_clue: bool = false
## Reward XP in kills at the giver's ring level (6).
@export var reward_xp_kills: float = 6.0
## Reward gold in kills at the giver's ring level (6).
@export var reward_gold_kills: float = 6.0
## The item reward (an Enums.QuestReward value).
@export var reward_item: Enums.QuestReward = Enums.QuestReward.RARE_PLUS
## Its target must be able to spawn in at least this many generated regions within its rings or one ring beyond (2).
@export var requires_regions: int = 2
## Its selection weight (1.0).
@export var weight: float = 1.0

@export_group("Texts")
## The offer story (tokens {giver}, {boss}, {exclusive}, {direction}, {region}, {relic}).
@export_multiline var offer: String = ""
## The task line ("Owlbears slain {n}/{N}").
@export var task: String = ""
## The hint ("Owlbears roam the woods south of the camp.").
@export var hint: String = ""
## The READY toast's line ("Quest complete: return to {giver}.").
@export var ready_line: String = ""
## The turn-in story.
@export_multiline var turn_in: String = ""
## The giver's line once it is done.
@export var done_line: String = ""
@export_group("")
