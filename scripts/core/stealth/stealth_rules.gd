class_name StealthRules
extends Definition
## The numbers of stealth (DECISIONS ST3, ST5, ST6, ST8; ARCHITECTURE §29.2), data/stealth/stealth_rules.tres,
## referenced by GameConfig.stealth: how far an unaware enemy sees a sneaking party member, how many glimpses in a row
## it takes to notice one, the noises of a sneaking presence, an opened chest and an attack, and the sneak attack's
## factor. Content: shared and never changed at run time; the run's state lives in Stealth.

## The rules' stable id.
const ID := &"stealth.rules"

## The share of its aggro range at which an unaware enemy glimpses a sneaking member (ST5: half, rounded up).
@export var sneak_sight_factor: float = 0.5
## Glimpses at consecutive decisions after which an unaware enemy notices (ST6).
@export var notice_turns: int = 2
## The noise of being there while the party sneaks, in cells (ST3; walking, it is GameRules.hearing_radius).
@export var noise_sneak: int = 0
## The noise of opening a chest or the stash chest, in cells (ST3).
@export var noise_open: int = 3
## The noise of an attack, in cells (ST3).
@export var noise_attack: int = 4
## The damage factor of a sneak attack (ST8).
@export var sneak_attack_factor: float = 2.0


## How far, in cells, an unaware enemy with [param aggro] cells of sight glimpses a sneaking member: ceil(aggro ×
## [member sneak_sight_factor]), at least 1.
func sneak_range(aggro: int) -> int:
	return maxi(1, ceili(float(aggro) * sneak_sight_factor))
