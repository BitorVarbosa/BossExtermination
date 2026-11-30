class_name SkillsWorld
extends RefCounted
## A hand-built run for the skill tests (tests/test_skills_*.gd): a RunSession whose floor is drawn from text rows
## ("#" wall, anything else floor), with the real EntityRegistry, VisualRecorder, SkillsComponent and line of sight,
## and the skills_* fakes for the wave-2 neighbours the skill system calls (stats and pools, conditions, the damage
## pipeline, the entity factory). Entities are built by hand, so no test depends on EntityFactory's component rules.
## Also holds the small builders of skills, effects, shapes and conditions the tests share. Call [method dispose].

## A 9 x 9 open room inside walls (interior cells 1..7).
const OPEN_ROOM: Array[String] = [
	"#########",
	"#.......#",
	"#.......#",
	"#.......#",
	"#.......#",
	"#.......#",
	"#.......#",
	"#.......#",
	"#########",
]

## The run under test.
var run: RunSession
## The fake damage pipeline (run.damage).
var damage: SkillsFakeDamage
## The fake factory (run.factory).
var factory: SkillsFakeFactory
## The floor (run.current_floor).
var dfloor: DungeonFloor
## A magic element ("Fire").
var fire: ElementDef
## The physical element ("Slashing", also GameConfig.element_physical).
var slashing: ElementDef
## The CAST markers [method take] set aside last time, in order.
var last_casts: Array[VisualEvent] = []


## A world on [param rows] whose combat stream is seeded with [param run_seed].
static func create(rows: Array[String] = OPEN_ROOM, run_seed: int = 12345) -> SkillsWorld:
	var world := SkillsWorld.new()
	world.fire = element("Fire", false)
	world.slashing = element("Slashing", true)
	var session := RunSession.new()
	session.game = GameConfig.new()
	session.game.rules = GameRules.new()
	session.game.element_physical = world.slashing
	session.registry = EntityRegistry.new()
	session.recorder = VisualRecorder.new()
	session.turns = TurnSystem.new()
	session.combat_rng = SeededRng.new(run_seed)
	session.current_floor = build_floor(rows)
	world.run = session
	world.dfloor = session.current_floor
	world.damage = SkillsFakeDamage.make(session)
	world.factory = SkillsFakeFactory.make(session)
	session.damage = world.damage
	session.factory = world.factory
	return world


## A floor drawn from [param rows]: "#" is a wall, every other character floor (row 0 at the top, DECISIONS T2).
static func build_floor(rows: Array[String]) -> DungeonFloor:
	var w := 0
	for row: String in rows:
		w = maxi(w, row.length())
	var made := DungeonFloor.new(0, w, rows.size())
	var terrain := PackedByteArray()
	terrain.resize(w * rows.size())
	terrain.fill(DungeonFloor.TERRAIN_WALL)
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			if row[x] != "#":
				terrain[y * w + x] = DungeonFloor.TERRAIN_FLOOR
	made.terrain = terrain
	return made


## The player (faction PLAYER, the run's player) on [param cell] with [param max_hp] HP and [param max_mana] mana.
func add_player(cell: Vector2i, max_hp: float = 30.0, max_mana: float = 20.0) -> Entity:
	var e := add_combatant("Adventurer", Enums.Faction.PLAYER, cell, max_hp, max_mana)
	e.kind.kind_tag = &"player"
	run.player = e
	return e


## A monster called [param label] on [param cell] with [param max_hp] HP.
func add_monster(label: String, cell: Vector2i, max_hp: float = 10.0) -> Entity:
	return add_combatant(label, Enums.Faction.MONSTER, cell, max_hp, 0.0)


## A living combatant (fake stats, fake conditions, a SkillsComponent) of [param faction], registered and placed.
func add_combatant(label: String, faction: Enums.Faction, cell: Vector2i, max_hp: float,
		max_mana: float) -> Entity:
	var e := _bare(label, faction, cell)
	e.blocks_movement = true
	e.can_move = true
	e.pushable = true
	e.stats = SkillsFakeStats.make(max_hp, max_mana)
	e.conditions = SkillsFakeConditions.make(e, run.recorder)
	e.skills = SkillsComponent.new()
	_place(e)
	return e


## A neutral prop (no stats) on [param cell]: a chest or pillar when [param blocks], a pile or feature otherwise.
func add_prop(label: String, cell: Vector2i, blocks: bool = true, sight: bool = false) -> Entity:
	var e := _bare(label, Enums.Faction.NEUTRAL, cell)
	e.blocks_movement = blocks
	e.blocks_sight = sight
	_place(e)
	return e


## A corpse of a monster called [param label] on [param cell] (life CORPSE: not blocking, not a combatant).
func add_corpse(label: String, cell: Vector2i) -> Entity:
	var e := add_monster(label, cell)
	e.life = Enums.LifeState.CORPSE
	return e


## Sets the turn system's round index (cooldowns compare against it).
func set_round(round_index: int) -> void:
	run.turns.round_index = round_index


## Validates the one-step cast of [param skill] by [param caster] at [param aim] and, when valid, executes it.
## Returns the validator's reason ("" = cast).
func cast(caster: Entity, skill: SkillDef, aim: Vector2i, from_item: bool = false) -> String:
	return cast_plan(caster, CastPlan.single(skill, aim), from_item)


## Validates [param plan] for [param caster] and executes it when valid; returns the reason ("" = cast).
func cast_plan(caster: Entity, plan: CastPlan, from_item: bool = false) -> String:
	var reason := CastValidator.validate(run, caster, plan, from_item)
	if reason.is_empty():
		CastExecutor.execute(run, caster, plan, from_item)
	return reason


## The events recorded since the last take, as a batch (the recorder starts empty again). The CAST marker that opens
## every non-basic cast (CastExecutor; integration review addition) is set aside, so the effect tests see exactly what
## the effects recorded; [member last_casts] keeps the markers of this take.
func take() -> VisualBatch:
	var batch := run.recorder.take_batch()
	last_casts = without_casts(batch)
	return batch


## Removes the top-level CAST events of [param batch] (CastExecutor records them in the enclosing scope, before the
## cast's cost and motion) and returns them, in order.
static func without_casts(batch: VisualBatch) -> Array[VisualEvent]:
	var casts: Array[VisualEvent] = []
	var kept: Array[VisualEvent] = []
	for ev: VisualEvent in batch.events:
		if ev.kind == Enums.VisualKind.CAST:
			casts.append(ev)
		else:
			kept.append(ev)
	batch.events = kept
	return casts


## The top-level events recorded since the last take.
func events() -> Array[VisualEvent]:
	return take().events


## Breaks the run's references (the entities are disposed with the registry).
func dispose() -> void:
	if run == null:
		return
	run.registry.dispose()
	run.player = null
	run.damage = null
	run.factory = null
	run.recorder = null
	run.turns = null
	run.current_floor = null
	run.registry = null
	run = null


# --- builders shared by the tests ----------------------------------------------------------------------------

## An element called [param label], physical or not.
static func element(label: String, physical: bool) -> ElementDef:
	var e := ElementDef.new()
	e.id = StringName("element.test." + label.to_lower())
	e.display_name = label
	e.is_physical = physical
	return e


## A skill called [param label] aimed in [param mode] up to [param max_range], with line of sight when [param los],
## the area [param aoe] and the [param effects] chain.
static func make_skill(label: String, mode: Enums.TargetMode, max_range: int, los: bool, aoe: AoeShape,
		effects: Array[SkillEffect], mana_cost: int = 0, cooldown: int = 0) -> SkillDef:
	var skill := SkillDef.new()
	skill.id = StringName("skill.test." + label.to_snake_case())
	skill.display_name = label
	var profile := TargetingProfile.new()
	profile.mode = mode
	profile.max_range = max_range
	profile.requires_los = los
	skill.targeting = profile
	skill.aoe = aoe
	skill.effects = effects
	skill.mana_cost = mana_cost
	skill.cooldown_turns = cooldown
	return skill


## A SELF skill with [param effects].
static func self_skill(label: String, effects: Array[SkillEffect], mana_cost: int = 0, cooldown: int = 0) -> SkillDef:
	return make_skill(label, Enums.TargetMode.SELF, 0, false, null, effects, mana_cost, cooldown)


## A melee basic attack: lunge, then [param base] damage of [param elem] (range 1, single cell, is_basic).
static func melee(label: String, base: float, elem: ElementDef) -> SkillDef:
	var skill := make_skill(label, Enums.TargetMode.ENTITY, 1, false, SingleCellAoe.new(),
		chain([lunge(), hit(base, elem)]))
	skill.is_basic = true
	return skill


## A single-target bolt: projectile, then [param base] damage (ENTITY, line of sight).
static func bolt(label: String, base: float, elem: ElementDef, max_range: int = 6) -> SkillDef:
	return make_skill(label, Enums.TargetMode.ENTITY, max_range, true, SingleCellAoe.new(),
		chain([projectile(&"bolt"), hit(base, elem)]))


## A blast: projectile, then [param base] damage in a Chebyshev square of [param r] (ENTITY with an area, sight).
static func blast(label: String, base: float, elem: ElementDef, r: int = 1, max_range: int = 6) -> SkillDef:
	return make_skill(label, Enums.TargetMode.ENTITY, max_range, true, radius(r),
		chain([projectile(&"blast"), hit(base, elem)]))


## [param items] (SkillEffects) as a typed effect chain.
static func chain(items: Array) -> Array[SkillEffect]:
	var out: Array[SkillEffect] = []
	for item: Variant in items:
		out.append(item as SkillEffect)
	return out


## A DealDamageEffect.
static func hit(base: float, elem: ElementDef = null, hits: int = 1, can_crit: bool = true) -> DealDamageEffect:
	var effect := DealDamageEffect.new()
	effect.base_damage = base
	effect.element = elem
	effect.hits = hits
	effect.can_crit = can_crit
	return effect


## A LungeEffect.
static func lunge() -> LungeEffect:
	return LungeEffect.new()


## A ProjectileTravelEffect tagged [param tag] flying [param sprite] (null = the skill's projectile).
static func projectile(tag: StringName = &"bolt", sprite: Texture2D = null) -> ProjectileTravelEffect:
	var effect := ProjectileTravelEffect.new()
	effect.projectile_tag = tag
	effect.texture = sprite
	return effect


## A HealEffect of [param amount] on the caster or on the targets.
static func heal(amount: float, on_caster: bool = true) -> HealEffect:
	var effect := HealEffect.new()
	effect.amount = amount
	effect.heal_caster = on_caster
	return effect


## An ApplyConditionEffect of [param def] x [param stacks] on the targets or on the caster.
static func apply_condition(def: ConditionDef, stacks: int = 1, on_caster: bool = false) -> ApplyConditionEffect:
	var effect := ApplyConditionEffect.new()
	effect.condition = def
	effect.stacks = stacks
	effect.apply_to_caster = on_caster
	return effect


## A condition called [param label] (harmful unless [param harmful] is false) with [param max_stacks].
static func condition(label: String, max_stacks: int = 5, harmful: bool = true) -> ConditionDef:
	var def := ConditionDef.new()
	def.id = StringName("cond.test." + label.to_lower())
	def.display_name = label
	def.max_stacks = max_stacks
	def.is_harmful = harmful
	return def


## A RadiusAoe of [param r].
static func radius(r: int) -> RadiusAoe:
	var shape := RadiusAoe.new()
	shape.radius = r
	return shape


## The events of [param list] of [param kind], in order.
static func of_kind(list: Array[VisualEvent], kind: Enums.VisualKind) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in list:
		if ev.kind == kind:
			out.append(ev)
	return out


## The kinds of [param list], in order (for compact assertions).
static func kinds(list: Array[VisualEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: VisualEvent in list:
		out.append(int(ev.kind))
	return out


func _bare(label: String, faction: Enums.Faction, cell: Vector2i) -> Entity:
	var e := Entity.new()
	var template := EntityTemplate.new()
	template.id = StringName("test." + label.to_snake_case())
	template.display_name = label
	template.faction = faction
	var kind := EntityKindDef.new()
	kind.id = StringName("kind.test." + label.to_snake_case())
	kind.display_name = label
	template.kind = kind
	e.template = template
	e.kind = kind
	e.faction = faction
	e.cell = cell
	return e


func _place(e: Entity) -> void:
	run.registry.register(e)
	dfloor.occupancy.add(e)
