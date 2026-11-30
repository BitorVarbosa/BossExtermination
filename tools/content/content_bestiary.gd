extends RefCounted
## Phase 4 of the content generator: the nine AI behaviours and the 24 bestiary enemies (kind, stat block and
## template each; content spec §4.12, §4.14; prefabs_assets spec §4.4.3-4.4.4). Unity's EnemySpec plus prefab
## becomes one EntityTemplate per enemy.
##
## Decisions applied: the Giant Rat, the Deep Elf Mage and the Ogre regain their names and lore (README K1); the
## legacy Chaser, Caster and Blocker are not ported (K7); stat blocks keep Max Health and Max Mana but their Attack
## is 0, the Unity value moving to the display-only threat field (DECISIONS G7); the Necromancer's minion is the
## Crawling Corpse template, its rewards suppressed by code (G28); explicit sprites, the Necromancer's included
## (K2).

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## One-line constructors of effects, facets and entries.
const F := preload("res://tools/content/content_factory.gd")
## The skills phase (also builds Raise Dead for the bestiary).
const Skills := preload("res://tools/content/content_skills.gd")

## Bestiary ids in Unity's order: the Ruins spawn table follows it (content spec §4.19).
const BESTIARY_ORDER: Array[StringName] = [
	&"rat2", &"adder", &"goblin", &"gnoll", &"corpse", &"ghoul", &"ogre2", &"cyclops", &"kobold", &"wraith", &"bat",
	&"mushroom", &"ooze", &"oklob", &"mage2", &"conjurer", &"lich", &"firedrake", &"icedragon", &"cacodemon",
	&"necro", &"priest", &"imp", &"trollzerk",
]


## Builds and saves the behaviours and the bestiary into [param ctx].
static func build(ctx: Ctx) -> void:
	_behaviors(ctx)
	_enemies(ctx)


static func _behaviors(ctx: Ctx) -> void:
	ctx.save_extra(ChaserBehavior.new(), "behavior.chaser", "behaviors/behavior_chaser.tres")
	ctx.save_extra(SkirmisherBehavior.new(), "behavior.skirmisher", "behaviors/behavior_skirmisher.tres")
	ctx.save_extra(WandererBehavior.new(), "behavior.wanderer", "behaviors/behavior_wanderer.tres")
	ctx.save_extra(SentryBehavior.new(), "behavior.sentry", "behaviors/behavior_sentry.tres")
	ctx.save_extra(RangedCasterBehavior.new(), "behavior.ranged", "behaviors/behavior_ranged_caster.tres")
	var healer := HealerBehavior.new()
	healer.heal_skill = ctx.skill(&"skill.e.healally")
	ctx.save_extra(healer, "behavior.healer", "behaviors/behavior_healer.tres")
	var teleporter := TeleporterBehavior.new()
	teleporter.blink_skill = ctx.skill(&"skill.e.blink")
	ctx.save_extra(teleporter, "behavior.teleporter", "behaviors/behavior_teleporter.tres")
	var berserker := BerserkerBehavior.new()
	berserker.rage_skill = ctx.skill(&"skill.e.enrage")
	berserker.rage_below = 0.5
	ctx.save_extra(berserker, "behavior.berserker", "behaviors/behavior_berserker.tres")
	# The summoner needs Raise Dead, which needs the Crawling Corpse: built in _enemies.


static func _enemies(ctx: Ctx) -> void:
	var cold := ctx.element(&"element.cold")
	var fire := ctx.element(&"element.fire")
	var poison := ctx.element(&"element.poison")
	var shadow := ctx.element(&"element.shadow")
	var slashing := ctx.element(&"element.slashing")
	var chaser := ctx.extra("behavior.chaser") as EnemyBehavior
	var skirmisher := ctx.extra("behavior.skirmisher") as EnemyBehavior
	var wanderer := ctx.extra("behavior.wanderer") as EnemyBehavior
	var sentry := ctx.extra("behavior.sentry") as EnemyBehavior
	var ranged := ctx.extra("behavior.ranged") as EnemyBehavior
	var bite := ctx.skill(&"skill.e.bite")
	var claw := ctx.skill(&"skill.e.claw")
	var slam := ctx.skill(&"skill.e.slam")
	var acid_touch := ctx.skill(&"skill.e.acidtouch")
	var frostbolt := ctx.skill(&"skill.e.frostbolt")
	var shadow_bolt := ctx.skill(&"skill.e.shadowbolt")
	var fire_breath := ctx.skill(&"skill.e.firebreath")

	# 8 melee chasers.
	_foe(ctx, "Giant Rat", &"rat2", "monster/animals/rat.png", chaser, 10, 10, 3, bite, [], 5, 2, [],
		false, "A diseased rodent the size of a dog.", "They breed in the dark and grow fat on the dead.")
	_foe(ctx, "Adder", &"adder", "monster/animals/adder.png", chaser, 10, 9, 2, ctx.skill(&"skill.e.sting"), [], 7, 2,
		[], false, "A venomous snake that strikes and recoils.", "Its bite festers long after the fangs are gone.")
	_foe(ctx, "Goblin", &"goblin", "monster/goblin_new.png", chaser, 12, 14, 4, claw, [], 8, 4, [], false,
		"A scrappy raider, brave only in numbers.", "Where one goblin lurks, a dozen wait.")
	_foe(ctx, "Gnoll", &"gnoll", "monster/gnoll_new.png", chaser, 12, 18, 5, ctx.skill(&"skill.e.gore"), [], 11, 5,
		[], false, "A hyena-headed brute that hunts in packs.", "It gores first and snarls later.")
	var corpse := _foe(ctx, "Crawling Corpse", &"corpse", "monster/undead/crawling_corpse.png", chaser, 9, 16, 4,
		claw, [], 9, 3, [F.resistance(cold, 0.4), F.resistance(shadow, 0.5)], false,
		"A reanimated body dragging itself toward the living.", "Death was only an interruption.")
	_foe(ctx, "Ghoul", &"ghoul", "monster/undead/ghoul.png", chaser, 11, 22, 5, ctx.skill(&"skill.e.rend"), [], 14, 6,
		[F.resistance(cold, 0.4), F.resistance(shadow, 0.5)], false,
		"A famished undead whose claws sap your strength.", "It hungers, and the hunger spreads.")
	_foe(ctx, "Ogre", &"ogre2", "monster/ogre_new.png", chaser, 12, 36, 7, slam, [], 18, 10, [], false,
		"A hulking brute swinging a tree-trunk club.", "Slow, dim, and impossibly strong.")
	_foe(ctx, "Cyclops", &"cyclops", "monster/cyclops_new.png", chaser, 13, 48, 9, ctx.skill(&"skill.e.crush"), [],
		26, 16, [], true, "A one-eyed giant that blots out the corridor.", "It hurls boulders and worse.")

	# 2 skirmishers.
	_foe(ctx, "Kobold Slinger", &"kobold", "monster/big_kobold_new.png", skirmisher, 12, 12, 3, claw,
		[ctx.skill(&"skill.e.rock")], 9, 4, [], false, "A cowardly kobold that pelts you and retreats.",
		"Cornered, it bites; otherwise it runs.")
	_foe(ctx, "Freezing Wraith", &"wraith", "monster/undead/freezing_wraith.png", skirmisher, 12, 20, 4,
		ctx.skill(&"skill.e.chill"), [frostbolt], 16, 7, [F.resistance(cold, 0.8), F.resistance(shadow, 0.5)], false,
		"A drifting cold spirit that chills from afar.", "The air frosts where it has passed.")

	# 3 wanderers.
	_foe(ctx, "Giant Bat", &"bat", "monster/animals/bat.png", wanderer, 12, 7, 2, bite, [], 5, 1, [], false,
		"A leathery bat flitting on erratic wings.", "Impossible to predict, easy to crush.")
	_foe(ctx, "Wandering Mushroom", &"mushroom", "monster/fungi_plants/wandering_mushroom_new.png", wanderer, 12, 24,
		5, claw, [], 12, 4, [F.resistance(poison, 0.8)], false, "An ambulatory fungus that bumbles about.",
		"It does not think, but it does bite.")
	_foe(ctx, "Brown Ooze", &"ooze", "monster/brown_ooze.png", wanderer, 12, 28, 4, acid_touch, [], 13, 4,
		[F.resistance(poison, 0.8), F.resistance(slashing, 0.4)], false,
		"A creeping sludge that dissolves what it touches.", "Steel rots in its embrace.")

	# 1 sentry.
	_foe(ctx, "Oklob Plant", &"oklob", "monster/fungi_plants/oklob_plant.png", sentry, 8, 30, 0, acid_touch,
		[ctx.skill(&"skill.e.acidspit")], 15, 6, [F.resistance(poison, 0.9)], false,
		"A rooted plant that spits acid at anything in sight.", "It cannot give chase — but it never misses.")

	# 6 ranged casters.
	_foe(ctx, "Deep Elf Mage", &"mage2", "monster/deep_elf_mage.png", ranged, 14, 12, 2, claw, [frostbolt], 14, 8,
		[F.resistance(cold, 0.5)], false, "A frail elf hurling shards of ice.", "Glass-boned, but its bolts bite deep.")
	_foe(ctx, "Deep Elf Conjurer", &"conjurer", "monster/deep_elf_conjurer.png", ranged, 14, 14, 2, claw,
		[fire_breath], 20, 11, [F.resistance(fire, 0.5)], false, "A pyromancer who paints the hall in flame.",
		"It conjures fire to cover its retreat.")
	_foe(ctx, "Lich", &"lich", "monster/undead/lich.png", ranged, 16, 58, 6, claw,
		[shadow_bolt, ctx.skill(&"skill.e.darkblast")], 60, 40,
		[F.resistance(cold, 0.6), F.resistance(shadow, 0.8), F.resistance(poison, 0.6)], false,
		"An undead archmage wreathed in killing shadow.", "It bartered its flesh for an unliving eternity.")
	_foe(ctx, "Fire Drake", &"firedrake", "monster/fire_drake.png", ranged, 14, 40, 6, claw, [fire_breath], 28, 16,
		[F.resistance(fire, 0.8)], false, "A winged reptile that breathes a gout of flame.",
		"Hatchling of something far worse below.")
	_foe(ctx, "Ice Dragon", &"icedragon", "monster/dragons/ice_dragon_new.png", ranged, 16, 72, 8, slam,
		[ctx.skill(&"skill.e.frostbreath")], 70, 50, [F.resistance(cold, 0.9)], true,
		"An ancient wyrm exhaling killing cold.", "Its lair is a graveyard of frozen heroes.")
	_foe(ctx, "Cacodemon", &"cacodemon", "monster/demons/cacodemon.png", ranged, 15, 52, 6, claw, [shadow_bolt], 40,
		24, [F.resistance(fire, 0.6), F.resistance(shadow, 0.5)], false,
		"A floating horror of eyes and gnashing maws.", "It whispers your name in a voice not its own.")

	# 1 summoner: Raise Dead summons the Crawling Corpse built above (DECISIONS G28).
	var raise_dead := Skills.build_raise_dead(ctx, corpse)
	var summoner := SummonerBehavior.new()
	summoner.summon_skill = raise_dead
	ctx.save_extra(summoner, "behavior.summoner", "behaviors/behavior_summoner.tres")
	_foe(ctx, "Necromancer", &"necro", "monster/necromancer_new.png", summoner, 15, 38, 4, claw,
		[raise_dead, shadow_bolt], 50, 30,
		[F.resistance(cold, 0.5), F.resistance(shadow, 0.7), F.resistance(poison, 0.5)], false,
		"A robed deathpriest who raises the fallen to fight for it.",
		"Cut it down fast — every turn it stands, the dead rise.")

	# 1 healer, 1 teleporter, 1 berserker.
	_foe(ctx, "Deep Elf Priest", &"priest", "monster/deep_elf_priest.png",
		ctx.extra("behavior.healer") as EnemyBehavior, 14, 16, 2, claw,
		[ctx.skill(&"skill.e.healally"), frostbolt], 24, 14, [F.resistance(cold, 0.5)], false,
		"A robed elf that knits its wounded kin back together.", "Cut down the priest first, or its allies never fall.")
	_foe(ctx, "Imp", &"imp", "monster/demons/imp.png", ctx.extra("behavior.teleporter") as EnemyBehavior, 14, 14, 4,
		claw, [ctx.skill(&"skill.e.blink")], 16, 8, [F.resistance(fire, 0.6), F.resistance(shadow, 0.4)], false,
		"A cackling fiend that blinks across the room to claw you.", "You can never quite get your hands on it.")
	_foe(ctx, "Troll Berserker", &"trollzerk", "monster/deep_troll_berserker.png",
		ctx.extra("behavior.berserker") as EnemyBehavior, 12, 40, 6, slam, [ctx.skill(&"skill.e.enrage")], 32, 18,
		[], false, "A troll that grows deadlier the closer it is to death.", "Wound it and it only swings harder.")


# Unity's Foe(): one kind (kind.<id>), one stat block (statblock.<id>) and one template (enemy.<id>). The Unity
# attack value becomes the template's threat; the block's Attack is 0 (DECISIONS G7).
static func _foe(ctx: Ctx, name: String, short_id: StringName, sprite_rel: String, behavior: EnemyBehavior,
		aggro: int, hp: int, unity_attack: int, basic: SkillDef, innate: Array, xp: int, gold: int,
		resistances: Array, blocks_sight: bool, description: String, lore: String) -> EntityTemplate:
	var sprite := ctx.tex(sprite_rel)

	var kind := EntityKindDef.new()
	kind.id = StringName("kind.%s" % short_id)
	kind.display_name = name
	kind.kind_tag = &"enemy"
	kind.portrait = sprite
	kind.leaves_corpse = true
	kind.description = description
	kind.lore = lore
	ctx.save_def(kind, "entities")

	var block := StatBlockDef.new()
	block.id = StringName("statblock.%s" % short_id)
	block.display_name = name
	block.max_health_stat = ctx.stat(&"stat.maxhp")
	block.max_mana_stat = ctx.stat(&"stat.maxmana")
	block.stats.assign([F.stat_entry(ctx.stat(&"stat.maxhp"), float(hp)), F.stat_entry(ctx.stat(&"stat.maxmana"), 0.0),
		F.stat_entry(ctx.stat(&"stat.attack"), 0.0)])
	block.resistances.assign(resistances)
	ctx.save_def(block, "stats")

	var template := EntityTemplate.new()
	template.id = StringName("enemy.%s" % short_id)
	template.display_name = name
	template.description = description
	template.kind = kind
	template.texture = sprite
	template.faction = Enums.Faction.MONSTER
	template.blocks_movement = true
	template.blocks_sight = blocks_sight
	template.can_move = true
	template.pushable = true
	template.stat_block = block
	template.basic_skill = basic
	template.innate_skills.assign(innate)
	template.behavior = behavior
	template.aggro_range = aggro
	template.initiative = 0
	template.xp_reward = xp
	template.drop_item = ctx.item(&"item.gold")
	template.drop_count = gold
	template.threat = unity_attack
	ctx.save_def(template, "entities")
	return template
