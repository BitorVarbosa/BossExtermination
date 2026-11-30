extends RefCounted
## Phase 1 of the content generator: the leaf definitions everything else references, i.e. the six stats, the five
## elements, the five conditions and the two terrains (content spec §4.1-4.5, §4.15). Display names are human
## (DECISIONS C4), conditions get descriptions, colours and icons (C3), and Guard's "Guarded" reduces incoming
## damage instead of raising Attack (G8).
##
## Condition colours are UI_DESIGN 9.2's (Burn and Poisoned take their element's colour) and their icons are
## UI_DESIGN 9.8's, so the HUD chips, popups and log agree with the design. Descriptions are flavour only: the
## tooltips print every number and rule from the effects' describe() (UI_DESIGN 5.6), so a description never repeats
## or contradicts them, and none contains a digit.

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## One-line constructors of effects, facets and entries.
const F := preload("res://tools/content/content_factory.gd")

## Burn's colour (UI_DESIGN 9.2): the Fire element's.
const BURN_COLOR := Color(1.0, 0.5, 0.1)
## Poisoned's colour (UI_DESIGN 9.2): the Poison element's.
const POISONED_COLOR := Color(0.45, 0.85, 0.3)
## Weakened's colour (UI_DESIGN 9.2).
const WEAKENED_COLOR := Color(0.78, 0.66, 0.43)
## Guarded's colour (UI_DESIGN 9.2; Unity's shield aura hue), also Guard's cast colour.
const GUARDED_COLOR := Color(0.4, 0.7, 1.0)
## Enraged's colour (UI_DESIGN 9.2), also Enrage's cast colour.
const ENRAGED_COLOR := Color(1.0, 0.35, 0.29)


## Builds and saves the phase's definitions into [param ctx].
static func build(ctx: Ctx) -> void:
	_stats(ctx)
	_elements(ctx)
	_conditions(ctx)
	_terrain(ctx)


static func _stats(ctx: Ctx) -> void:
	_stat(ctx, &"stat.str", "Strength", "STR", 5.0, 0.0,
		"Raw might. Every point makes your physical (Slashing) damage hit harder.")
	_stat(ctx, &"stat.dex", "Dexterity", "DEX", 5.0, 0.0,
		"Speed and precision. Every point raises your chance to land a critical hit.")
	_stat(ctx, &"stat.int", "Intellect", "INT", 5.0, 0.0,
		"Arcane might. Every point makes your fire, cold, poison and shadow damage hit harder.")
	_stat(ctx, &"stat.maxhp", "Max Health", "HP", 30.0, 1.0,
		"The most health you can have. When your health runs out, you die.")
	_stat(ctx, &"stat.maxmana", "Max Mana", "MP", 20.0, 0.0,
		"The most mana you can hold. Spells spend mana, and it slowly flows back as you act.")
	_stat(ctx, &"stat.attack", "Attack", "ATK", 0.0, -1e9,
		"Bonus damage added to each of your basic attacks: weapon strikes, fists and claws.")


static func _stat(ctx: Ctx, id: StringName, name: String, short: String, default_base: float, min_value: float,
		description: String) -> void:
	var def := StatDef.new()
	def.id = id
	def.display_name = name
	def.short_name = short
	def.default_base = default_base
	def.min_value = min_value
	def.description = description
	ctx.save_def(def, "stats")


static func _elements(ctx: Ctx) -> void:
	_element(ctx, &"element.slashing", "Slashing", Color(0.9, 0.9, 0.9), true, "gui/skills/short_blades.png",
		"Physical harm from blades, claws, teeth and heavy blows. Strength makes yours hit harder.")
	_element(ctx, &"element.fire", "Fire", Color(1.0, 0.5, 0.1), false, "gui/skills/fire_magic.png",
		"Searing flame. Intellect makes yours burn hotter.")
	_element(ctx, &"element.cold", "Cold", Color(0.5, 0.8, 1.0), false, "gui/skills/ice_magic.png",
		"Biting frost. Intellect makes yours colder.")
	_element(ctx, &"element.poison", "Poison", Color(0.45, 0.85, 0.3), false, "gui/skills/poison_magic.png",
		"Venom and acid. Intellect makes yours more virulent.")
	_element(ctx, &"element.shadow", "Shadow", Color(0.55, 0.4, 0.8), false, "gui/skills/necromancy.png",
		"Dark, deathly energy. Intellect makes yours deadlier.")


static func _element(ctx: Ctx, id: StringName, name: String, color: Color, physical: bool, icon_rel: String,
		description: String) -> void:
	var def := ElementDef.new()
	def.id = id
	def.display_name = name
	def.number_color = color
	def.is_physical = physical
	def.icon = ctx.tex(icon_rel)
	def.description = description
	ctx.save_def(def, "stats")


static func _conditions(ctx: Ctx) -> void:
	var fire := ctx.element(&"element.fire")
	var poison := ctx.element(&"element.poison")
	var attack := ctx.stat(&"stat.attack")
	_condition(ctx, &"cond.burn", "Burn", 5, Enums.DecayMode.LOSE_PER_TURN, true, BURN_COLOR,
		"gui/spells/fire/sticky_flame_new.png", "Wreathed in clinging flames.", [F.tick_damage(fire, 2.0)])
	_condition(ctx, &"cond.poisoned", "Poisoned", 8, Enums.DecayMode.LOSE_PER_TURN, true, POISONED_COLOR,
		"gui/spells/poison/venom_bolt_new.png", "Venom courses through the blood.", [F.tick_damage(poison, 2.0)])
	_condition(ctx, &"cond.weakened", "Weakened", 5, Enums.DecayMode.LOSE_PER_TURN, true, WEAKENED_COLOR,
		"gui/spells/necromancy/agony_new.png", "Sapped of strength: every blow lands softer.",
		[F.stat_modifier(attack, -1.0)])
	# DECISIONS G8: Guarded reduces each hit taken; Unity's +Attack modifier is gone, the "shield" aura stays.
	_condition(ctx, &"cond.shield", "Guarded", 5, Enums.DecayMode.LOSE_PER_TURN, false, GUARDED_COLOR,
		"gui/spells/ice/condensation_shield_new.png", "Braced behind a raised guard.",
		[F.damage_reduction(1.0), F.aura(&"shield")])
	_condition(ctx, &"cond.enraged", "Enraged", 1, Enums.DecayMode.NONE, false, ENRAGED_COLOR,
		"gui/spells/enchantment/berserker_rage_new.png", "Lost in a blind, howling fury.",
		[F.stat_modifier(attack, 4.0)])


static func _condition(ctx: Ctx, id: StringName, name: String, max_stacks: int, decay: Enums.DecayMode,
		harmful: bool, color: Color, icon_rel: String, description: String, effects: Array) -> void:
	var def := ConditionDef.new()
	def.id = id
	def.display_name = name
	def.max_stacks = max_stacks
	def.decay = decay
	def.is_harmful = harmful
	def.color = color
	def.icon = ctx.tex(icon_rel)
	def.description = description
	def.effects.assign(effects)
	ctx.save_def(def, "conditions")


static func _terrain(ctx: Ctx) -> void:
	var wall := TerrainDef.new()
	wall.id = &"terrain.wall"
	wall.display_name = "Wall"
	wall.description = "Solid rock and masonry: it blocks movement and sight."
	wall.walkable = false
	wall.blocks_sight = true
	ctx.save_def(wall, "dungeon")
	var ground := TerrainDef.new()
	ground.id = &"terrain.floor"
	ground.display_name = "Floor"
	ground.description = "Open ground."
	ground.walkable = true
	ground.blocks_sight = false
	ctx.save_def(ground, "dungeon")
