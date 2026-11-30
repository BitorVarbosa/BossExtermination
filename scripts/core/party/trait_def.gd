class_name TraitDef
extends Definition
## A member's trait (DECISIONS GU9): one per applicant, rolled from the day's board. Every effect arrives with phase 3
## ([member GuildConfig.phase]); before it the trait is rolled and stored but changes nothing, so the daily board never
## changes when traits land.

## The wage and bench pay factor in percent (80 Frugal, 120 Greedy; GU11).
@export var wage_percent: int = 100
## Attack added to the member (Greedy +1).
@export var attack_bonus: float = 0.0
## Max HP added to the member (Stout +5).
@export var max_hp_bonus: float = 0.0
## Vision radius added (Keen-eyed +2).
@export var vision_bonus: int = 0
## XP factor in percent (Quick learner 110).
@export var xp_percent: int = 100
## The HP fraction it retreats below; -1 = GuildConfig.retreat_threshold (Brave 0.15).
@export var retreat_threshold: float = -1.0
## The HP fraction it drinks potions at; -1 = the member's own threshold (Cautious 0.5).
@export var potion_threshold: float = -1.0
## True when it is never Taunted (Steady).
@export var taunt_immune: bool = false
