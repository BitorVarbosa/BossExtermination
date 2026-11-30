class_name SkillDef
extends Definition
## A skill: cost, cooldown, targeting and an ordered chain of SkillEffect resources (skills spec §2.5). Player casts,
## item uses and enemy AI share it, and a basic attack is just a skill with [member is_basic]. Mana cost and cooldown
## apply to direct casts only: item casts pay the item's cost instead (DECISIONS G3, G11).

## True for basic attacks (bump attacks; excluded from the hotbar auto-placement and the AI's ranged pick).
@export var is_basic: bool = false
## Mana spent by a direct cast (never by an item cast, DECISIONS G11).
@export var mana_cost: int = 0
## Rounds of waiting after a cast: cast on round r, usable again on round r + C + 1 (DECISIONS G3); 0 = none.
@export var cooldown_turns: int = 0
## How step 0 is aimed; null = a default profile (ENTITY, range 1, no line of sight).
@export var targeting: TargetingProfile
## Area shape of step 0; null = the aimed cell only.
@export var aoe: AoeShape
## Base crit chance (0..1); the attacker's Dexterity adds to it (DECISIONS G7).
@export var crit_chance: float = 0.0
## Damage multiplier of a critical hit.
@export var crit_multiplier: float = 2.0
## The ordered effect chain, run with one EffectContext per cast; null entries are skipped.
@export var effects: Array[SkillEffect] = []
## Steps 1..N after the synthesized step 0 (e.g. a swap's second entity).
@export var extra_steps: Array[TargetStep] = []
## Projectile sprite, rotated along its flight (DECISIONS C2); used when the projectile effect has no texture.
@export var projectile: Texture2D
## Tint of the cast's feedback.
@export var cast_color: Color = Color.WHITE
## Addition (DECISIONS CU19; ARCHITECTURE §35.3): the sprite drawn on each cell of the area the cast hit, for one beat
## at the impact (UI_DESIGN 28.3: clouds and blasts from effect/); null = none. UseSkillAction records IMPACT for it.
@export var impact: Texture2D
## Addition (UI_DESIGN 28.4): the spell school shown first in the tooltip's subline and the Skills tab's second line
## ("Fire", "Necromancy"); "" for the skills that have none (attacks, items, the port's spells).
@export var school: String = ""
## Addition (DECISIONS AT6; ARCHITECTURE §36.3): the attribute its damage and healing scale with (Enums.Scaling).
## AUTO, the default, resolves at the cast (CombatFormulas.resolve): a basic attack to its weapon's attribute, any
## other skill to Intellect for its damage and Willpower for its healing; the combat skills name theirs (Aimed Shot:
## DEXTERITY).
@export var scaling: int = Enums.Scaling.AUTO
## Addition (milestone 22 step 5, DECISIONS LV21, LV23; ARCHITECTURE §41.3): the spell's or technique's circle, 1 to
## 4, from its power band (minor 1, standard 2, major 3, grand 4; a utility spell its school's usual circle): the
## requirement learning it from a book or casting it from a wand needs (GameRules.circle_requirements) and its mana's
## band. 0 for what has no circle: basic attacks, a launcher's shot, an item's own cast and the enemies' skills (free,
## no requirement).
@export var circle: int = 0
## Addition (LV23): a technique, a physical skill: its requirement is in Strength or Dexterity
## ([method requirement_attribute]), it costs about half a spell of its circle, a manual teaches it, and its damage
## is the caster's weapon strike times [member technique_factor] (CombatFormulas.effect_damage).
@export var technique: bool = false
## Addition (LV23): a technique's multiple of the caster's weapon strike (base + Attack, the weapon's grades); unread
## for anything else.
@export var technique_factor: float = 1.0

# Derived from immutable content (CLAUDE.md rule 4), so it is built once and never invalidated.
var _steps_cache: Array[TargetStep] = []
var _steps_built: bool = false
# [method is_area], worked out on its first call from the same immutable content (-1 = not yet, 0 no, 1 yes): every
# hit and preview asks it.
var _area_state: int = -1


## Every aimed step, in order: step 0 synthesized from [member targeting] and [member aoe] (its prompt defaults to
## the display name), then the non-null [member extra_steps]. Built on the first call and cached, so finish
## configuring a skill before calling it; the returned array and its steps are shared: never modify them.
func all_steps() -> Array[TargetStep]:
	if _steps_built:
		return _steps_cache
	var first := TargetStep.new()
	if targeting != null:
		first.mode = targeting.mode
		first.max_range = targeting.max_range
		first.requires_los = targeting.requires_los
		first.predicate = targeting.predicate
		first.prompt = targeting.prompt
	first.aoe = aoe
	if first.prompt.is_empty():
		first.prompt = display_name if not display_name.is_empty() else String(id)
	var steps: Array[TargetStep] = [first]
	for extra: TargetStep in extra_steps:
		if extra != null:
			steps.append(extra)
	_steps_cache = steps
	_steps_built = true
	return _steps_cache


## True when any step needs an aim (a mode other than SELF), i.e. casting it starts targeting.
func needs_aim() -> bool:
	for target_step: TargetStep in all_steps():
		if target_step.mode != Enums.TargetMode.SELF:
			return true
	return false


## True when any effect is offensive (SkillEffect.is_offensive()); the AI's ranged pick uses it.
func is_offensive() -> bool:
	for effect: SkillEffect in effects:
		if effect != null and effect.is_offensive():
			return true
	return false


## Addition (milestone 22 step 5, DECISIONS LV21, LV23): the attribute its circle's requirement reads (Enums.Scaling):
## a technique's Dexterity when it scales with Dexterity, else its Strength; a spell's Willpower for the Holy school and
## for a healing spell (one that has a HealEffect), else its Intellect; NONE without a circle.
func requirement_attribute() -> int:
	if circle <= 0:
		return Enums.Scaling.NONE
	if technique:
		return Enums.Scaling.DEXTERITY if scaling == Enums.Scaling.DEXTERITY else Enums.Scaling.STRENGTH
	if school == "Holy" or heals():
		return Enums.Scaling.WILLPOWER
	return Enums.Scaling.INTELLECT


## Addition (LV21): true when any effect is a HealEffect (a healing spell's requirement reads Willpower).
func heals() -> bool:
	for effect: SkillEffect in effects:
		if effect is HealEffect:
			return true
	return false


## Addition (LV22): true for an area skill: step 0's shape names an area (a blast, a line, a cone), as the tooltips and
## the content's bands read it. An area spell deals GameRules.area_percent of its damage to each target.
func is_area() -> bool:
	if _area_state < 0:
		_area_state = 1 if aoe != null and not aoe.describe().is_empty() else 0
	return _area_state == 1


## Addition (LV22): true for a spell whose hits are an area's share: a circle, no technique, an area.
func is_area_spell() -> bool:
	return circle > 0 and not technique and is_area()
