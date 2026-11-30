extends SceneTree
## The one-time generator of the Guild's content (roadmap milestone 1, slice 2; DECISIONS GU5-GU9, GU15, GU27;
## ARCHITECTURE §20.3), in the style of build_content.gd: it builds the new definitions in code and saves each one as a
## .tres named after its id. The existing data/ is read, never rewritten: the two edits to existing files (GameConfig's
## guild and the chest loot pools) are made by hand. Once written, the .tres files are the source of truth (see
## tools/content/README.md); the script refuses to run when data/guild/guild_config.tres exists.
##
## Usage (Git Bash, through the locking wrapper; run --import first so the class cache is current):
##   godot --headless --path <project> --script res://tools/content/build_guild_content.gd
## Prints "GUILD CONTENT OK <n> files" or "GUILD CONTENT FAILED <n> problems" (exit code 0 or 1; 2 when it already ran).
##
## Content decisions (docs/status/guild_core.md): the bows' Shoot is an aimed skill castable from the hotbar, not a
## basic attack, so the Long Bow's "Attack +2" (Attack only adds to basic attacks, G7) is folded into its Shoot
## (Slashing 8); Bulwark guards the Guardian and every adjacent ally (Guarded ×3); Challenge Taunts every hostile
## within 2 cells for 3 turns; the Rogue and the Cleric wait for phase 3. Each missile has its own sprite (C2).

const Ctx := preload("res://tools/content/content_context.gd")
const F := preload("res://tools/content/content_factory.gd")

## The file whose presence means the generator already ran.
const MARKER := "res://data/guild/guild_config.tres"
## Projectile tag of the arrows.
const TAG_ARROW := &"arrow"


func _initialize() -> void:
	if ResourceLoader.exists(MARKER):
		print("GUILD CONTENT already built (%s exists); edit the .tres files instead." % MARKER)
		quit(2)
		return
	var ctx := Ctx.new()
	_load_existing(ctx, Ctx.DATA_ROOT)
	_taunted(ctx)
	_skills(ctx)
	_bows(ctx)
	_stat_blocks(ctx)
	_focus_builds(ctx)
	_traits(ctx)
	_name_tables(ctx)
	_member_template(ctx)
	_archetypes(ctx)
	_guild_config(ctx)
	for problem: String in ctx.errors:
		printerr(problem)
	if ctx.errors.is_empty():
		print("GUILD CONTENT OK %d files" % ctx.written.size())
		quit(0)
	else:
		print("GUILD CONTENT FAILED %d problems" % ctx.errors.size())
		quit(1)


# Registers every definition already under data/ by id, so the new content can reference it (and never re-save it).
func _load_existing(ctx: Ctx, dir_path: String) -> void:
	for name: String in ResourceLoader.list_directory(dir_path):
		var path := dir_path.path_join(name)
		if name.ends_with("/"):
			_load_existing(ctx, path.trim_suffix("/"))
		elif name.ends_with(".tres"):
			var res := ResourceLoader.load(path)
			if res is Definition:
				ctx.defs[(res as Definition).id] = res


func _taunted(ctx: Ctx) -> void:
	var taunted := ConditionDef.new()
	taunted.id = &"cond.taunted"
	taunted.display_name = "Taunted"
	taunted.description = "Goaded into a fight: it goes after whoever challenged it."
	taunted.icon = ctx.tex("gui/invocations/ru_sacrifice_courage.png")
	taunted.max_stacks = 3
	taunted.decay = Enums.DecayMode.LOSE_PER_TURN
	taunted.color = Color(0.94, 0.45, 0.3)
	taunted.is_harmful = true
	taunted.effects.assign([TauntConditionEffect.new()])
	ctx.save_def(taunted, "conditions")


func _skills(ctx: Ctx) -> void:
	var slashing := ctx.element(&"element.slashing")
	_shot(ctx, &"skill.shoot", "Shoot", "item/weapon/ranged/shortbow_1.png", "effect/arrow_2.png",
		"Draw, aim and loose: an arrow for anything in sight.", 5.0, 5, 0.05)
	_shot(ctx, &"skill.shootlong", "Long Shot", "item/weapon/ranged/longbow_1.png", "effect/stone_arrow_2.png",
		"A heavy war arrow from a bow taller than its archer.", 8.0, 6, 0.05)
	_shot(ctx, &"skill.shootelven", "Elven Shot", "item/weapon/ranged/longbow_3.png", "effect/crossbow_bolt_2.png",
		"A whispering arrow that rarely misses its mark.", 6.0, 6, 0.05)

	var challenge := _new_skill(ctx, &"skill.challenge", "Challenge", "gui/skills/fighting.png",
		"A roar that dares every foe nearby to come and try.")
	challenge.mana_cost = 3
	challenge.cooldown_turns = 3
	challenge.targeting = F.targeting(Enums.TargetMode.SELF, 0, false)
	challenge.aoe = F.blast(2)
	challenge.cast_color = Color(0.94, 0.45, 0.3)
	challenge.effects.assign([F.apply_condition(ctx.condition(&"cond.taunted"), 3)])
	ctx.save_def(challenge, "skills")

	var bash := _new_skill(ctx, &"skill.shieldbash", "Shield Bash", "gui/skills/shields.png",
		"A shove with the shield's rim that sends the target reeling.")
	bash.mana_cost = 2
	bash.cooldown_turns = 2
	bash.targeting = F.targeting(Enums.TargetMode.ENTITY, 1, false)
	bash.aoe = F.single_cell()
	bash.crit_chance = 0.05
	var push := PushEffect.new()
	push.distance = 1
	push.element = slashing
	bash.effects.assign([F.lunge(), F.damage(6.0, slashing), push])
	ctx.save_def(bash, "skills")

	var bulwark := _new_skill(ctx, &"skill.bulwark", "Bulwark", "gui/skills/armor.png",
		"Shield raised, the Guardian covers everyone at its side.")
	bulwark.mana_cost = 4
	bulwark.cooldown_turns = 5
	bulwark.targeting = F.targeting(Enums.TargetMode.SELF, 0, false)
	bulwark.aoe = F.blast(1)
	var guarded := ctx.condition(&"cond.shield")
	bulwark.cast_color = guarded.color if guarded != null else Color.WHITE
	bulwark.effects.assign([F.apply_condition(guarded, 3, true), F.apply_condition(guarded, 3)])
	ctx.save_def(bulwark, "skills")

	var aimed := _new_skill(ctx, &"skill.aimedshot", "Aimed Shot", "gui/spells/conjuration/force_lance.png",
		"A held breath, a long aim, an arrow through the gap in the armour.")
	aimed.mana_cost = 2
	aimed.cooldown_turns = 2
	aimed.targeting = F.targeting(Enums.TargetMode.ENTITY, 8, true)
	aimed.aoe = F.single_cell()
	aimed.crit_chance = 0.3
	aimed.projectile = ctx.tex("effect/dart_2.png")
	aimed.effects.assign([F.projectile(TAG_ARROW), F.damage(7.0, slashing)])
	ctx.save_def(aimed, "skills")

	var poison_arrow := _new_skill(ctx, &"skill.poisonarrow", "Poison Arrow",
		"gui/spells/poison/poison_brand.png", "An arrowhead dipped in something green.")
	poison_arrow.mana_cost = 3
	poison_arrow.cooldown_turns = 3
	poison_arrow.targeting = F.targeting(Enums.TargetMode.ENTITY, 6, true)
	poison_arrow.aoe = F.single_cell()
	poison_arrow.crit_chance = 0.05
	poison_arrow.projectile = ctx.tex("effect/needle_2.png")
	var poisoned := ctx.condition(&"cond.poisoned")
	poison_arrow.cast_color = poisoned.color if poisoned != null else Color.WHITE
	poison_arrow.effects.assign([F.projectile(TAG_ARROW), F.damage(4.0, slashing), F.apply_condition(poisoned, 3)])
	ctx.save_def(poison_arrow, "skills")

	var volley := _new_skill(ctx, &"skill.volley", "Volley", "gui/skills/crossbows.png",
		"A fistful of arrows into the air; the sky does the rest.")
	volley.mana_cost = 4
	volley.cooldown_turns = 4
	volley.targeting = F.targeting(Enums.TargetMode.CELL, 6, true)
	volley.aoe = F.blast(1)
	volley.crit_chance = 0.05
	volley.projectile = ctx.tex("effect/iron_shot_2.png")
	volley.effects.assign([F.projectile(TAG_ARROW), F.damage(5.0, slashing)])
	ctx.save_def(volley, "skills")


func _bows(ctx: Ctx) -> void:
	_bow(ctx, &"item.shortbow", "Short Bow", Enums.Rarity.COMMON, "item/weapon/ranged/shortbow_1.png",
		"player/hand_right/bow.png", "A hunter's bow of yew and gut string.", &"skill.shoot", [])
	_bow(ctx, &"item.longbow", "Long Bow", Enums.Rarity.UNCOMMON, "item/weapon/ranged/longbow_1.png",
		"player/hand_right/great_bow.png", "A war bow as tall as a man, slow to draw and fearsome to meet.",
		&"skill.shootlong", [])
	_bow(ctx, &"item.elvenbow", "Elven Bow", Enums.Rarity.RARE, "item/weapon/ranged/longbow_3.png",
		"player/hand_right/bow_blue.png", "Pale wood that never warps, strung with a hair-fine silver line.",
		&"skill.shootelven", [F.percent(ctx.stat(&"stat.dex"), 0.15)])


func _stat_blocks(ctx: Ctx) -> void:
	_stat_block(ctx, &"statblock.guardian", "Guardian", 40.0, 10.0, 7.0, 5.0, 4.0)
	_stat_block(ctx, &"statblock.ranger", "Ranger", 28.0, 12.0, 6.0, 8.0, 4.0)
	_stat_block(ctx, &"statblock.arcanist", "Arcanist", 22.0, 30.0, 4.0, 5.0, 9.0)


func _focus_builds(ctx: Ctx) -> void:
	_focus(ctx, &"focus.bulwark", "Bulwark", "Stands firm: mostly Strength, some Dexterity.", 2, 1, 0)
	_focus(ctx, &"focus.avenger", "Avenger", "Hits back hard: Strength only.", 3, 0, 0)
	_focus(ctx, &"focus.sharpshooter", "Sharpshooter", "Aims for the gaps: mostly Dexterity, for crits.", 1, 3, 0)
	_focus(ctx, &"focus.hunter", "Hunter", "Steady damage: Strength and Dexterity alike.", 2, 2, 0)
	_focus(ctx, &"focus.pyromancer", "Pyromancer", "Burns everything: Intellect only.", 0, 0, 1)
	_focus(ctx, &"focus.battlemage", "Battlemage", "Spells first, reflexes second: Intellect and Dexterity.", 0, 1,
		2)


func _traits(ctx: Ctx) -> void:
	var brave := _trait(ctx, &"trait.brave", "Brave", "Holds the line until the very last moment.")
	brave.retreat_threshold = 0.15
	ctx.save_def(brave, "guild")
	var cautious := _trait(ctx, &"trait.cautious", "Cautious", "Reaches for a potion at the first scratch.")
	cautious.potion_threshold = 0.5
	ctx.save_def(cautious, "guild")
	var frugal := _trait(ctx, &"trait.frugal", "Frugal", "Lives on bread and water, and asks for less.")
	frugal.wage_percent = 80
	ctx.save_def(frugal, "guild")
	var greedy := _trait(ctx, &"trait.greedy", "Greedy", "Hits harder for a fatter purse.")
	greedy.wage_percent = 120
	greedy.attack_bonus = 1.0
	ctx.save_def(greedy, "guild")
	var keen := _trait(ctx, &"trait.keeneyed", "Keen-eyed", "Sees what lurks at the edge of the torchlight.")
	keen.vision_bonus = 2
	ctx.save_def(keen, "guild")
	var quick := _trait(ctx, &"trait.quicklearner", "Quick learner", "Picks up every trick in half the time.")
	quick.xp_percent = 110
	ctx.save_def(quick, "guild")
	var stout := _trait(ctx, &"trait.stout", "Stout", "Built like a barrel and twice as sturdy.")
	stout.max_hp_bonus = 5.0
	ctx.save_def(stout, "guild")
	var steady := _trait(ctx, &"trait.steady", "Steady", "Never takes the bait.")
	steady.taunt_immune = true
	ctx.save_def(steady, "guild")


func _name_tables(ctx: Ctx) -> void:
	_names(ctx, &"names.human_m", "Human names", ["body.human_m"],
		["Brannoc", "Aldric", "Hobb", "Garrick", "Edwin", "Tamsin", "Rowan", "Osric"])
	_names(ctx, &"names.human_f", "Human names", ["body.human_f"],
		["Maelis", "Ysolde", "Dagny", "Brenna", "Elsabet", "Wren", "Isolde", "Marta"])
	_names(ctx, &"names.elf_m", "Elf names", ["body.elf"],
		["Orrin", "Caelan", "Thaelis", "Aerendil", "Faelar", "Ilvaris", "Sorrel", "Venwe"])
	_names(ctx, &"names.elf_f", "Elf names", ["body.elf_f"],
		["Sylla", "Lirael", "Nimue", "Aelith", "Faewyn", "Ithiel", "Saelra", "Elowen"])
	_names(ctx, &"names.dwarf_m", "Dwarf names", ["body.dwarf_m"],
		["Grusk", "Borin", "Thrain", "Durik", "Balgar", "Korvin", "Hamund", "Orsk"])
	_names(ctx, &"names.dwarf_f", "Dwarf names", ["body.dwarf_f"],
		["Hilde", "Brunna", "Dagra", "Ketta", "Sigrun", "Ulla", "Grenda", "Tova"])
	_names(ctx, &"names.orc_m", "Orc names", ["body.orc_m"],
		["Gorm", "Urzag", "Krosh", "Mog", "Dregga", "Thruk", "Bolg", "Ragash"])
	_names(ctx, &"names.orc_f", "Orc names", ["body.orc_f"],
		["Shagra", "Ugla", "Murza", "Garna", "Ruzka", "Oshra", "Bagda", "Vruka"])
	_names(ctx, &"names.halfling_m", "Halfling names", ["body.halfling_m"],
		["Pip", "Merric", "Tobble", "Wilmot", "Fosco", "Bramble", "Cade", "Odo"])
	_names(ctx, &"names.halfling_f", "Halfling names", ["body.halfling_f"],
		["Posy", "Lavender", "Tilly", "Marigold", "Bree", "Nell", "Rosie", "Daisy"])


func _member_template(ctx: Ctx) -> void:
	var kind := EntityKindDef.new()
	kind.id = &"kind.member"
	kind.display_name = "Guild member"
	kind.description = "A member of your guild, paid to follow you down."
	kind.kind_tag = &"member"
	kind.portrait = ctx.tex("player/base/human_male.png")
	kind.leaves_corpse = true
	ctx.save_def(kind, "entities")
	var template := EntityTemplate.new()
	template.id = &"member.default"
	template.display_name = "Guild member"
	template.description = kind.description
	template.kind = kind
	template.texture = ctx.tex("player/base/human_male.png")
	template.faction = Enums.Faction.PLAYER
	template.stat_block = ctx.get_def(&"statblock.guardian") as StatBlockDef
	template.basic_skill = ctx.skill(&"skill.fists")
	ctx.save_def(template, "entities")


func _archetypes(ctx: Ctx) -> void:
	var potion := ctx.item(&"item.healthpotion")
	var guardian := _archetype(ctx, &"archetype.guardian", "Guardian", "gui/skills/shields.png",
		"A wall of steel that draws the blows meant for others.",
		"Takes the hits, so the rest of you don't.", &"statblock.guardian", 3.0, 0.0,
		[&"focus.bulwark", &"focus.avenger"],
		[[1, &"skill.guard"], [3, &"skill.challenge"], [6, &"skill.shieldbash"], [10, &"skill.bulwark"]],
		[&"it.mace", &"it.shield", &"it.leather"])
	guardian.belt_items.assign([potion])
	ctx.save_def(guardian, "guild")
	var ranger := _archetype(ctx, &"archetype.ranger", "Ranger", "gui/skills/bows.png",
		"An archer who keeps her distance and never wastes an arrow.",
		"Hits from range and keeps out of reach.", &"statblock.ranger", 2.0, 0.0,
		[&"focus.sharpshooter", &"focus.hunter"],
		[[3, &"skill.aimedshot"], [6, &"skill.poisonarrow"], [10, &"skill.volley"]],
		[&"item.shortbow", &"it.leather"])
	ranger.is_ranged = true
	ranger.belt_items.assign([potion])
	ctx.save_def(ranger, "guild")
	var arcanist := _archetype(ctx, &"archetype.arcanist", "Arcanist", "gui/skills/spellcasting.png",
		"A scholar of ice and fire who would rather not be hit at all.",
		"Burns and freezes from the back row.", &"statblock.arcanist", 1.0, 2.0,
		[&"focus.pyromancer", &"focus.battlemage"],
		[[1, &"skill.frostbolt"], [3, &"skill.fireball"], [6, &"skill.e.shadowbolt"], [10, &"skill.e.blink"]],
		[&"it.dagger", &"it.robe"])
	arcanist.reserve_skill = ctx.skill(&"skill.frostbolt")
	arcanist.belt_items.assign([potion])
	ctx.save_def(arcanist, "guild")


func _guild_config(ctx: Ctx) -> void:
	var guild := GuildConfig.new()
	var archetypes: Array[CompanionArchetypeDef] = []
	for id: StringName in [&"archetype.guardian", &"archetype.ranger", &"archetype.arcanist"]:
		archetypes.append(ctx.get_def(id) as CompanionArchetypeDef)
	guild.archetypes = archetypes
	var traits: Array[TraitDef] = []
	for id: StringName in [&"trait.brave", &"trait.cautious", &"trait.frugal", &"trait.greedy", &"trait.keeneyed",
			&"trait.quicklearner", &"trait.stout", &"trait.steady"]:
		traits.append(ctx.get_def(id) as TraitDef)
	guild.traits = traits
	var tables: Array[NameTableDef] = []
	for id: StringName in [&"names.human_m", &"names.human_f", &"names.elf_m", &"names.elf_f", &"names.dwarf_m",
			&"names.dwarf_f", &"names.orc_m", &"names.orc_f", &"names.halfling_m", &"names.halfling_f"]:
		tables.append(ctx.get_def(id) as NameTableDef)
	guild.name_tables = tables
	guild.taunt_condition = ctx.condition(&"cond.taunted")
	guild.member_template = ctx.template(&"member.default")
	ctx.save_extra(guild, "guild", "guild/guild_config.tres")


# --- helpers -------------------------------------------------------------------------------------------------------


func _new_skill(ctx: Ctx, id: StringName, name: String, icon_rel: String, description: String) -> SkillDef:
	var skill := SkillDef.new()
	skill.id = id
	skill.display_name = name
	skill.icon = ctx.tex(icon_rel)
	skill.description = description
	skill.crit_multiplier = 2.0
	return skill


# A bow's Shoot: an aimed single-target arrow (not a basic attack: it is cast from the hotbar or by the member AI).
func _shot(ctx: Ctx, id: StringName, name: String, icon_rel: String, projectile_rel: String, description: String,
		base: float, max_range: int, crit: float) -> void:
	var skill := _new_skill(ctx, id, name, icon_rel, description)
	skill.targeting = F.targeting(Enums.TargetMode.ENTITY, max_range, true)
	skill.aoe = F.single_cell()
	skill.crit_chance = crit
	skill.projectile = ctx.tex(projectile_rel)
	skill.effects.assign([F.projectile(TAG_ARROW), F.damage(base, ctx.element(&"element.slashing"))])
	ctx.save_def(skill, "skills")


func _bow(ctx: Ctx, id: StringName, name: String, rarity: Enums.Rarity, icon_rel: String, doll_rel: String,
		description: String, shoot_id: StringName, stats: Array) -> void:
	var bow := ItemDef.new()
	bow.id = id
	bow.display_name = name
	bow.description = description
	bow.type_name = "Bow"
	bow.rarity = rarity
	bow.icon = ctx.tex(icon_rel)
	bow.doll_texture = ctx.tex(doll_rel)
	bow.facets.assign([F.equippable(Enums.SlotCategory.TWO_HANDED, [ctx.skill(shoot_id)], stats)])
	ctx.save_def(bow, "items")


func _stat_block(ctx: Ctx, id: StringName, name: String, hp: float, mp: float, str_value: float, dex: float,
		int_value: float) -> void:
	var block := StatBlockDef.new()
	block.id = id
	block.display_name = name
	var max_hp := ctx.stat(&"stat.maxhp")
	var max_mana := ctx.stat(&"stat.maxmana")
	block.stats.assign([F.stat_entry(ctx.stat(&"stat.str"), str_value), F.stat_entry(ctx.stat(&"stat.dex"), dex),
		F.stat_entry(ctx.stat(&"stat.int"), int_value), F.stat_entry(max_hp, hp), F.stat_entry(max_mana, mp),
		F.stat_entry(ctx.stat(&"stat.attack"), 4.0)])
	block.max_health_stat = max_hp
	block.max_mana_stat = max_mana
	ctx.save_def(block, "stats")


func _focus(ctx: Ctx, id: StringName, name: String, description: String, str_share: int, dex_share: int,
		int_share: int) -> void:
	var focus := FocusBuildDef.new()
	focus.id = id
	focus.display_name = name
	focus.description = description
	focus.strength = str_share
	focus.dexterity = dex_share
	focus.intellect = int_share
	ctx.save_def(focus, "guild")


func _trait(_ctx: Ctx, id: StringName, name: String, description: String) -> TraitDef:
	var value := TraitDef.new()
	value.id = id
	value.display_name = name
	value.description = description
	return value


func _names(ctx: Ctx, id: StringName, name: String, bodies: Array, names: Array) -> void:
	var table := NameTableDef.new()
	table.id = id
	table.display_name = name
	table.body_ids = PackedStringArray(bodies)
	table.names = PackedStringArray(names)
	ctx.save_def(table, "guild")


func _archetype(ctx: Ctx, id: StringName, name: String, icon_rel: String, description: String, blurb: String,
		block_id: StringName, hp_per_level: float, mp_per_level: float, focus_ids: Array, unlocks: Array,
		kit: Array) -> CompanionArchetypeDef:
	var def := CompanionArchetypeDef.new()
	def.id = id
	def.display_name = name
	def.description = description
	def.icon = ctx.tex(icon_rel)
	def.blurb = blurb
	def.base_stats = ctx.get_def(block_id) as StatBlockDef
	def.hp_per_level = hp_per_level
	def.mp_per_level = mp_per_level
	var foci: Array[FocusBuildDef] = []
	for focus_id: StringName in focus_ids:
		foci.append(ctx.get_def(focus_id) as FocusBuildDef)
	def.focus_builds = foci
	var rows: Array[SkillUnlock] = []
	for row: Array in unlocks:
		var unlock := SkillUnlock.new()
		unlock.level = int(row[0])
		unlock.skill = ctx.skill(row[1])
		rows.append(unlock)
	def.unlocks = rows
	var items: Array[ItemDef] = []
	for item_id: StringName in kit:
		items.append(ctx.item(item_id))
	def.starting_items = items
	def.default_basic = ctx.skill(&"skill.fists")
	return def
