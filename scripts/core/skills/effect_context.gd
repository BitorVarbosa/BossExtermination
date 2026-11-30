class_name EffectContext
extends RefCounted
## The one object every SkillEffect of a cast receives (ARCHITECTURE §7.6, skills spec §2.16): the run, the caster,
## the skill and its plan. Effects are shared stateless resources, so per-cast data lives here; targets are
## resolved when asked (living combatants of the right faction by default, predicates override, DECISIONS G16), so
## later effects see deaths caused by earlier ones. Crit is rolled per hit by DamageService from the stamped values.
## CastValidator builds one too, for the effects' checks, and never records anything through it.

## The run.
var run: RunSession
## Who casts.
var caster: Entity
## The skill being cast.
var skill: SkillDef
## The cast's targeting plan.
var plan: CastPlan
## Proposed: true for an item cast (no mana or cooldown spend, DECISIONS G11).
var from_item: bool = false
## Proposed: the cast's crit chance (CombatFormulas.crit_chance at cast start), stamped on every hit's request.
var crit_chance: float = 0.0
## Proposed: the cast's crit multiplier (the skill's, at least 1; CastExecutor adds the caster's Crit Damage,
## CombatFormulas.crit_multiplier), stamped on every hit's request.
var crit_multiplier: float = 2.0
## Addition (DECISIONS AT9): true while CastExecutor runs the cast; only then do targets dodge ([method dodged]), so the
## validator's context never draws.
var executing: bool = false

# AT9: entity id -> whether that target dodged this cast (decided once, the first time an effect reaches it).
var _dodges: Dictionary[int, bool] = {}


## Proposed: creates the context of one cast (CastExecutor does).
func _init(p_run: RunSession = null, p_caster: Entity = null, p_skill: SkillDef = null, p_plan: CastPlan = null,
		p_from_item: bool = false) -> void:
	run = p_run
	caster = p_caster
	skill = p_skill
	plan = p_plan
	from_item = p_from_item
	if p_skill != null:
		crit_multiplier = maxf(1.0, p_skill.crit_multiplier)


## The entities step [param step_index] affects, resolved now (TargetResolver.entities at the step's aim). Addition
## (DECISIONS AT9): while the cast executes, a target that dodges it ([method dodged]) is left out, for every effect.
func step_targets(step_index: int) -> Array[Entity]:
	var found := TargetResolver.entities(run, caster, skill, step_index, aim(step_index))
	if not executing:
		return found
	var kept: Array[Entity] = []
	for e: Entity in found:
		if not dodged(step_index, e):
			kept.append(e)
	return kept


## Addition (DECISIONS AT9; ARCHITECTURE §36.4): true when [param target] dodges this cast. Decided once per target,
## the first time an effect of the cast reaches it through step [param step_index], and only for a dodgeable step
## ([method can_dodge]): a target whose Evasion is between 0 and 1 draws once on the run's [code]dodge[/code] stream
## (one of 1 or more dodges without drawing; one of 0 draws nothing), so the combat stream never moves with Evasion. A
## dodge records the "Dodged" popup and its log line (DamageService.note_dodge). False outside an execution.
func dodged(step_index: int, target: Entity) -> bool:
	if target == null or not executing:
		return false
	if _dodges.has(target.id):
		return _dodges[target.id]
	if not can_dodge(step_index, target):
		return false
	var chance := CombatFormulas.evasion(target)
	var dodge := false
	if chance >= 1.0:
		dodge = true
	elif chance > 0.0:
		var rng: SeededRng = run.dodge_rng if run != null else null
		dodge = rng != null and rng.chance(chance)
	_dodges[target.id] = dodge
	if dodge and run != null and run.damage != null:
		run.damage.note_dodge(target, caster, skill)
	return dodge


## Addition (AT9): true when step [param step_index] of this cast can be dodged by [param target]: a hostile skill
## (SkillDef.is_offensive) whose step covers one cell (no area, or a single-cell one), on a combatant of another
## faction than the caster's (an ally's skills cannot be dodged).
func can_dodge(step_index: int, target: Entity) -> bool:
	if caster == null or target == null or not target.is_combatant() or target.faction == caster.faction:
		return false
	return dodgeable_step(skill, step_index)


## Addition (AT9; UI_DESIGN 29.3): true when step [param step_index] of [param cast_skill] can be dodged at all: a
## hostile skill whose step covers one cell (no area, or a single-cell one). The targeting preview asks it.
static func dodgeable_step(cast_skill: SkillDef, step_index: int) -> bool:
	if cast_skill == null or not cast_skill.is_offensive():
		return false
	var target_step := TargetResolver.step_of(cast_skill, step_index)
	return target_step != null and (target_step.aoe == null or target_step.aoe is SingleCellAoe)


## The aimed cell of step [param step_index]: the caster's current cell for a SELF step, else the plan's selection
## (Vector2i.ZERO when the plan has no such selection; a validated plan has one for every aimed step).
func aim(step_index: int) -> Vector2i:
	var target_step := TargetResolver.step_of(skill, step_index)
	if target_step != null and target_step.mode == Enums.TargetMode.SELF and caster != null:
		return caster.cell
	if plan == null or step_index < 0 or step_index >= plan.selections.size():
		return Vector2i.ZERO
	var selection := plan.selections[step_index]
	return selection.aim if selection != null else Vector2i.ZERO


## The cells step [param step_index] affects (TargetResolver.cells at the step's aim).
func aoe_cells(step_index: int) -> Array[Vector2i]:
	return TargetResolver.cells(skill, step_index, aim(step_index), dungeon_floor(),
		caster.cell if caster != null else TargetResolver.NO_CASTER)


## Proposed: one hit's DamageRequest from the caster to [param victim] for [param amount] (already scaled by
## CombatFormulas.outgoing) of [param element], carrying this cast's crit values when [param can_crit]; is_basic and
## source_skill come from the skill (DECISIONS G7).
func make_damage(victim: Entity, amount: float, element: ElementDef, can_crit: bool = true) -> DamageRequest:
	var req := DamageRequest.make(caster.id if caster != null else 0, victim.id if victim != null else 0, amount,
		element)
	req.can_crit = can_crit
	req.crit_chance = crit_chance if can_crit else 0.0
	req.crit_multiplier = crit_multiplier
	req.is_basic = skill != null and skill.is_basic
	req.source_skill = skill
	return req


## Proposed addition: submits [param req] to the run's DamageService, which resolves it before returning (its queue
## drains synchronously), so the next request already sees this one's death.
func apply_damage(req: DamageRequest) -> void:
	if run != null and run.damage != null and req != null:
		run.damage.apply(req)


## Proposed addition: the floor of the cast (the run's current floor).
func dungeon_floor() -> DungeonFloor:
	return run.current_floor if run != null else null


## Proposed addition: records [param ev] now through the run's recorder: into the impacts of the cast's motion when
## one is the carrier, else at the cast's level (ARCHITECTURE §6.2).
func record(ev: VisualEvent) -> void:
	if run != null and run.recorder != null:
		run.recorder.emit(ev)


## Proposed addition: records the motion [param ev] (a LUNGE or a PROJECTILE) at the cast's own level, never inside
## an earlier motion of the same cast, and makes it the carrier: the cast's later events nest into its impacts and
## replay at its climax (skills spec §3.9, S-49).
func record_motion(ev: VisualEvent) -> void:
	if run == null or run.recorder == null or ev == null:
		return
	run.recorder.set_carrier(null)
	run.recorder.emit(ev)
	run.recorder.set_carrier(ev)
