class_name UndeadRisingRule
extends DirectorRule
## Morvath's escalation (GDD §12.7 "Escalation: Undead Rising", §18.6): waves of undead rise out of sight, capped
## live, roaming in stages 1-3 and hunting the hero from stage 4 (at most [member hunt_cap] at once). Arrays are
## indexed by stage − 1 (6 entries). Expert periods are × 0.8, rounded down (WorldConfig.director_speed). Created by BE
## phase B0 as data only; the bosses module (B6) owns it.

## The wave period of each stage, in turns: 60, 50, 40, 35, 30, 25 (Expert × 0.8).
@export var periods: PackedInt32Array = PackedInt32Array([60, 50, 40, 35, 30, 25])
## The wave size of each stage before the standing structures' bonus: 2, 3, 4, 5, 6, 8.
@export var sizes: PackedInt32Array = PackedInt32Array([2, 3, 4, 5, 6, 8])
## Undead added to every wave per standing structure (+1).
@export var per_structure: int = 1
## The live cap at stage 1 (28).
@export var cap_base: int = 28
## The live cap's rise per stage (+8: 28, 36 ... 68).
@export var cap_per_stage: int = 8
## The level offset of each stage on the seed cell's spawn level: −1, 0, +1, +2, +3, +4.
@export var level_offsets: PackedInt32Array = PackedInt32Array([-1, 0, 1, 2, 3, 4])
## The highest level a wave member takes (14 Standard; Expert 19 is boss level − 1).
@export var level_cap: int = 14
## The wave mix's kinds: the Skeleton Spearman.
@export var skeleton: EntityTemplate
## The Zombie (every third member: counter % 3 == 2).
@export var zombie: EntityTemplate
## The Shadow Wraith (from [member wraith_from_stage], every fifth member: counter % 5 == 4; it spawns unhidden).
@export var wraith: EntityTemplate
## The stage the Shadow Wraith joins the mix (3).
@export var wraith_from_stage: int = 3
## The stage from which the undead hunt the hero (4).
@export var hunt_from_stage: int = 4
## The XP share a director undead pays (0.5).
@export var xp_percent: float = 0.5
## The gold share it drops (0.5; no gear, no entries).
@export var gold_percent: float = 0.5
## Director hunters at once (16).
@export var hunt_cap: int = 16
## Hunters are picked within this Chebyshev distance of the hero (30).
@export var hunt_radius: int = 30
## Turns between hunter re-picks (10).
@export var repick_every: int = 10
## A hunter farther than this from the hero takes the far-mover step, even inside the bubble (7).
@export var far_step_beyond: int = 7
## The seed cell's Chebyshev distance from the hero (min, max: 14-30).
@export var seed_distance: Vector2i = Vector2i(14, 30)
## Members take free cells within this Chebyshev distance of the seed (2).
@export var member_radius: int = 2
## Undead each standing structure raises when the boss enters phase 2 (3; they hunt at once).
@export var phase_two_raise: int = 3
## The level of those phase-2 undead (14; Expert 19).
@export var phase_two_level: int = 14


## B6: the runner that applies this rule in a hunt (an UndeadRising for [param director]).
func make_runner(director: WorldDirector) -> DirectorRunner:
	return UndeadRising.make(self, director)


## B6: the index of stage [param stage] (1-6) in the per-stage arrays, clamped to the arrays' range.
static func stage_index(stage: int, size: int) -> int:
	return clampi(stage - 1, 0, maxi(0, size - 1))


## B6 (GDD §12.5 "Expert"): the wave period at [param stage] for a director of [param speed] (1.0 Standard, 1.25
## Expert): the stage's period ÷ the speed, rounded down (60 → 48), at least 1.
func period_at(stage: int, speed: float = 1.0) -> int:
	if periods.is_empty():
		return 1
	var base := periods[stage_index(stage, periods.size())]
	return maxi(1, floori(float(base) / maxf(0.01, speed) + 0.000001))


## B6: the stage's wave size before the standing structures' bonus.
func size_at(stage: int) -> int:
	if sizes.is_empty():
		return 0
	return maxi(0, sizes[stage_index(stage, sizes.size())])


## B6: the live cap of director undead at [param stage] (28, 36 ... 68).
func cap_at(stage: int) -> int:
	return maxi(0, cap_base + cap_per_stage * (clampi(stage, 1, 6) - 1))


## B6: the level offset at [param stage] (−1 ... +4).
func level_offset_at(stage: int) -> int:
	if level_offsets.is_empty():
		return 0
	return level_offsets[stage_index(stage, level_offsets.size())]


## B6 (GDD §12.7 step 4): the kind of the member numbered [param counter] (the run-long count of undead raised) at
## [param stage]: from [member wraith_from_stage], counter % 5 == 4 is a Shadow Wraith; otherwise counter % 3 == 2 is a
## Zombie, else a Skeleton Spearman. Null when that template is missing.
func kind_for(counter: int, stage: int) -> EntityTemplate:
	if wraith != null and stage >= wraith_from_stage and counter % 5 == 4:
		return wraith
	if counter % 3 == 2:
		return zombie
	return skeleton


## B6: true from the stage the undead start hunting the hero (4).
func hunts_at(stage: int) -> bool:
	return stage >= hunt_from_stage
