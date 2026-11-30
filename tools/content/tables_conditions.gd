extends RefCounted
## Builds the conditions of `conditions.tsv` (DECISIONS CU22, ARCHITECTURE §35.7): one row a ConditionDef, saved as
## data/conditions/<id>.tres. Conditions are built before spells, so a spell row can apply a condition row. The columns
## and the effect syntax are documented in tools/content/tables/README.md.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader (cells and compound cells).
const Reader := preload("res://tools/content/tables_reader.gd")
## BE phase B2: the spells builder's texture loader, which also takes BE's own art (be_tex).
const Spells := preload("res://tools/content/tables_spells.gd")
## The table this builder reads.
const TABLE := "conditions.tsv"
## Words of the `decay` column.
const DECAYS := {"turn": Enums.DecayMode.LOSE_PER_TURN, "none": Enums.DecayMode.NONE}
## Words of a stat modifier's optional kind argument.
const MOD_TYPES := {
	"flat": Enums.StatModType.FLAT, "pct": Enums.StatModType.PERCENT_ADD, "mult": Enums.StatModType.PERCENT_MULT,
}


## Builds every row of the table into [param ctx].
static func build(ctx: TablesContext) -> void:
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var condition := condition_of(ctx, row)
		if condition != null:
			ctx.add(condition, "conditions", TABLE, Reader.where(row))


## The condition of one [param row] (a Dictionary as the reader returns it), or null when the row is unusable; its
## problems go to the context.
static func condition_of(ctx: TablesContext, row: Dictionary) -> ConditionDef:
	var where := Reader.where(row)
	var condition := ConditionDef.new()
	condition.id = StringName(Reader.cell(row, "id"))
	condition.display_name = Reader.cell(row, "name")
	condition.description = Reader.cell(row, "description")
	# Addition (2026-11-14): the log's word when the name's rule would not read (CombatText.condition_state).
	condition.state = Reader.cell(row, "state")
	condition.icon = Spells.be_tex(ctx, Reader.cell(row, "icon"), where)
	if condition.icon == null:
		ctx.errors.append("%s: %s needs an icon" % [where, condition.id])
	condition.badge = ctx.tex(Reader.cell(row, "badge"), where)
	condition.color = ctx.color(Reader.cell(row, "color"), where)
	condition.max_stacks = ctx.whole(row, "stacks", 1)
	var decay := Reader.cell(row, "decay")
	if not DECAYS.has(decay):
		ctx.errors.append("%s: unknown decay '%s'" % [where, decay])
		return null
	condition.decay = DECAYS[decay]
	condition.is_harmful = ctx.yes(row, "harmful")
	condition.skip_first_decay = ctx.yes(row, "skip_first")
	var effects: Array[ConditionEffect] = []
	for part: Dictionary in Reader.parts(Reader.cell(row, "effects")):
		var effect := _effect(ctx, part, where)
		if effect != null:
			effects.append(effect)
	if effects.is_empty():
		ctx.errors.append("%s: %s has no effects" % [where, condition.id])
	condition.effects = effects
	return condition


static func _effect(ctx: TablesContext, part: Dictionary, where: String) -> ConditionEffect:
	var args: PackedStringArray = part["args"]
	var named: Dictionary = part["named"]
	match String(part["name"]):
		"stat":
			if args.size() < 2:
				ctx.errors.append("%s: stat needs a stat and a value (stat:attack:2)" % where)
				return null
			var mod := StatModifierConditionEffect.new()
			mod.stat = ctx.stat(args[0], where)
			mod.value_per_stack = ctx.num(args[1], where)
			var kind := args[2] if args.size() > 2 else "flat"
			if not MOD_TYPES.has(kind):
				ctx.errors.append("%s: unknown stat modifier kind '%s'" % [where, kind])
				return null
			mod.mod_type = MOD_TYPES[kind]
			return mod
		"guard":
			var guard := DamageReductionConditionEffect.new()
			guard.flat_per_stack = ctx.num(args[0] if args.size() > 0 else "", where)
			return guard
		"tick":
			if args.size() < 2:
				ctx.errors.append("%s: tick needs an element and an amount (tick:fire:2)" % where)
				return null
			var tick := TickDamageConditionEffect.new()
			tick.element = ctx.element(args[0], where)
			tick.flat_per_stack = ctx.num(args[1], where)
			if named.has("pct"):
				tick.pct_max_hp_per_stack = ctx.num(String(named["pct"]), where)
			return tick
		"resist":
			if args.size() < 2:
				ctx.errors.append("%s: resist needs an element and a fraction (resist:fire:0.05)" % where)
				return null
			var resist := ResistConditionEffect.new()
			resist.element = ctx.element(args[0], where)
			resist.fraction_per_stack = ctx.num(args[1], where)
			return resist
		"stun":
			return StunConditionEffect.new()
		"regen":
			var regen := TickHealConditionEffect.new()
			regen.flat_per_stack = ctx.num(args[0] if args.size() > 0 else "", where)
			return regen
		"brand":
			var brand := BrandConditionEffect.new()
			if args.size() > 0:
				brand.element = ctx.element(args[0], where)
				brand.amount_per_stack = ctx.num(args[1] if args.size() > 1 else "", where)
			if named.has("cond"):
				brand.condition = ctx.def(StringName(String(named["cond"])), &"ConditionDef", where) as ConditionDef
			return brand
		"healpool":
			# BE phase B2 (GDD §7.11): Nourished's heal pool, spread over the stacks left.
			return HealPoolConditionEffect.new()
		"aura":
			var aura := SpawnVisualConditionEffect.new()
			aura.attachment_id = StringName(args[0] if args.size() > 0 else "")
			return aura
	ctx.errors.append("%s: unknown condition effect '%s'" % [where, part["name"]])
	return null
