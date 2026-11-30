class_name BossBehavior
extends EnemyBehavior
## A boss's strategy (milestone 22 step 3, the user's change of 2026-11-09 to DECISIONS LV15: "the stronger enemies
## are, the more skills they may have: AoE attacks, summoning minions, teleporting, buffing itself, placing terrains
## that damage the player"; ARCHITECTURE §41.4). Bosses.make_boss sets it on the boss's brain in place of its kind's
## behaviour, so the boss uses its kind's skills and its kit (BossRules.skills) alike. Its skills are recognised by
## their effects, not their ids, so any kit works. The first matching rule wins:
## 1. out of aggro -> wait;
## 2. a ready self-buff (a SELF skill whose every effect lands on itself) that would still change something and
##    validates -> cast it;
## 3. a ready summon (a SELF skill with a SpawnMinionEffect) that validates, with a free neighbour, while fewer than
##    [member max_summons] of its summons stand -> summon;
## 4. a ready attack reaching the player (EnemyBrain.pick_ready_ranged_skill: its area attacks, its damaging ground,
##    its kind's breaths and bolts) -> cast it at the player;
## 5. not adjacent, the player perceived this turn, a ready blink (a BlinkEffect) with a free cell beside the player
##    that validates at the player -> blink next to them (TeleporterBehavior's rule);
## 6. melee -> basic attack;
## 7. [method EnemyBrain.hold_or_reposition] (it closes in while its skills cool down).

## The most summons of its own it keeps standing.
@export var max_summons: int = 4


## The action of the first matching rule, in the order of the class description.
func decide(brain: EnemyBrain) -> Action:
	if not brain.in_aggro():
		return brain.wait()
	var me := brain.self_entity
	if me == null or me.skills == null:
		return brain.wait()
	var skills := me.skills.available()
	for skill: SkillDef in skills:
		if is_self_buff(skill) and brain.is_ready(skill) and not brain.self_buffs_maxed(skill) \
				and brain.can_cast(skill):
			return brain.cast(skill)
	if _summons_of(brain) < max_summons:
		for skill: SkillDef in skills:
			if is_summon(skill) and brain.is_ready(skill) and brain.has_free_neighbour(me.cell) \
					and brain.can_cast(skill):
				return brain.cast(skill)
	var ranged := brain.pick_ready_ranged_skill()
	if ranged != null:
		return brain.cast(ranged)
	if brain.distance > 1 and brain.perceived and brain.player != null \
			and brain.has_free_neighbour(brain.player.cell):
		for skill: SkillDef in skills:
			if is_blink(skill) and brain.is_ready(skill) and brain.can_cast(skill):
				return brain.cast(skill)
	if brain.can_melee():
		return brain.basic_attack()
	return brain.hold_or_reposition()


## True for a self-buff: a SELF skill whose every effect is a condition applied to its caster.
static func is_self_buff(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic or skill.effects.is_empty() \
			or skill.all_steps()[0].mode != Enums.TargetMode.SELF:
		return false
	for effect: SkillEffect in skill.effects:
		var buff := effect as ApplyConditionEffect
		if buff == null or not buff.apply_to_caster:
			return false
	return true


## True for a summon: a SELF skill with a SpawnMinionEffect.
static func is_summon(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic or skill.all_steps()[0].mode != Enums.TargetMode.SELF:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is SpawnMinionEffect:
			return true
	return false


## True for a blink: a skill with a BlinkEffect (the caster lands beside its aim).
static func is_blink(skill: SkillDef) -> bool:
	if skill == null or skill.is_basic:
		return false
	for effect: SkillEffect in skill.effects:
		if effect is BlinkEffect:
			return true
	return false


# How many of the boss's summons stand now.
static func _summons_of(brain: EnemyBrain) -> int:
	var me := brain.self_entity
	if me == null or brain.run == null or brain.run.registry == null:
		return 0
	var count := 0
	for e: Entity in brain.run.registry.summons_of(me.id):
		if e != null and e.is_alive() and e.is_summon and e.summoner_id == me.id:
			count += 1
	return count
