class_name SummonerBehavior
extends EnemyBehavior
## Necromancer (dungeon_ai spec §2.24):
## 1. out of aggro -> wait;
## 2. [member summon_skill] ready, validated by CastValidator and with a free neighbour to summon onto -> summon
##    (DECISIONS G27, fixing README F11: Unity cast it on readiness alone, so a summon it could not cast or place
##    wasted its turns); summons give no rewards (G28);
## 3. a ready ranged skill -> cast it at the player;
## 4. melee -> basic attack;
## 5. [method EnemyBrain.hold_or_reposition]: while its bolt cools down it holds position when the player is in range
##    and not adjacent instead of walking into melee (DECISIONS G27, README I4; wave 5: Unity's table ended in a
##    chase step, which G27 replaces for every ranged caster), else it chases.
##
## BE phase B3 (GDD §11.5 "Summoner + max_summons"): rule 2 also needs fewer than [member max_summons] of its own
## summons alive (the Rat King: 4); 0 keeps DD's rule (no cap).

## The summoning skill (Raise Dead); it must also be one of the entity's innate skills.
@export var summon_skill: SkillDef
## BE phase B3 (GDD §11.5): it summons only while fewer than this many of its own summons live; 0 = no cap (DD).
@export var max_summons: int = 0


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	if summon_skill != null and brain.is_ready(summon_skill) and brain.can_cast(summon_skill) \
			and brain.has_free_neighbour(brain.self_entity.cell) \
			and (max_summons <= 0 or brain.summons_alive() < max_summons):
		return brain.cast(summon_skill)
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	if brain.can_melee():
		return brain.basic_attack()
	return brain.hold_or_reposition()
