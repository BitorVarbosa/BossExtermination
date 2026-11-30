extends RefCounted
## Phase 2 of the content generator: every skill except Raise Dead, which needs the Crawling Corpse template and is
## built by the bestiary phase (content spec §4.7-4.8, skills spec §4.3-4.4). Each skill is self-contained: its
## targeting profile, AoE shape and effects are sub-resources of its own file.
##
## Decisions applied: the legacy Ember, rat Bite and Smash skills are not ported (README K7); Bite is restored
## with its intended effects (K1); every enemy-only cooldown is one lower so the round-counter rule keeps Unity's
## cadence (G3); the player gains Frost Bolt, the Eat self heal and one basic attack per weapon type (C3); each
## skill has a description, a DCSS spell icon and, when it flies, its own projectile sprite that no other skill uses
## (C2, C3). Directional projectile sprites point east unrotated (frame _2 of DCSS's 8-way sets), so the view rotates
## them by the flight angle.
##
## Descriptions are flavour only: the skill tooltip prints the damage, area, conditions, cost, range and line of
## sight from the effects and the targeting (UI_DESIGN 5.6.2), so a description never repeats them and holds no
## digit. Icons follow UI_DESIGN 9.8 where it suggests one (Fireball, Frost Bolt, Heal, Guard), and no skill shares
## an icon with a condition (Guarded has the condensation shield, Poisoned the venom bolt).

## The generator's shared state (definitions by id, texture loader, saver).
const Ctx := preload("res://tools/content/content_context.gd")
## One-line constructors of effects, facets and entries.
const F := preload("res://tools/content/content_factory.gd")
## Phase 1, for the condition colours the matching skills' cast colours reuse.
const Base := preload("res://tools/content/content_base.gd")

## Projectile tag of the player's fire spell (Unity "fireball").
const TAG_FIREBALL := &"fireball"
## Projectile tag of every other missile (Unity "bolt").
const TAG_BOLT := &"bolt"


## Builds and saves the phase's skills into [param ctx].
static func build(ctx: Ctx) -> void:
	_player_skills(ctx)
	_weapon_basics(ctx)
	_bestiary_melee(ctx)
	_bestiary_ranged(ctx)
	_bestiary_special(ctx)


static func _player_skills(ctx: Ctx) -> void:
	var slashing := ctx.element(&"element.slashing")
	var fire := ctx.element(&"element.fire")
	var cold := ctx.element(&"element.cold")
	_melee(ctx, &"skill.fists", "Fists", "gui/skills/unarmed_combat.png",
		"Bare-knuckle blows: your attack whenever no weapon grants a better one.", 3.0, slashing, 0.0)

	var fireball := _skill(ctx, &"skill.fireball", "Fireball", "gui/spells/fire/fireball_new.png",
		"A roaring ball of flame that bursts on impact.")
	fireball.mana_cost = 5
	fireball.cooldown_turns = 2
	fireball.targeting = F.targeting(Enums.TargetMode.ENTITY, 6, true)
	fireball.aoe = F.blast(1)
	fireball.crit_chance = 0.1
	fireball.projectile = ctx.tex("effect/flame_0.png")
	fireball.cast_color = fire.number_color
	fireball.effects.assign([F.projectile(TAG_FIREBALL), F.damage(8.0, fire),
		F.apply_condition(ctx.condition(&"cond.burn"), 2)])
	ctx.save_def(fireball, "skills")

	# DECISIONS C3: the player's frost spell (the Scroll of Frost and the Tome of Frost use it).
	var frostbolt := _skill(ctx, &"skill.frostbolt", "Frost Bolt", "gui/spells/ice/bolt_of_cold_new.png",
		"A lance of ice that shatters on its target.")
	frostbolt.mana_cost = 4
	frostbolt.cooldown_turns = 1
	frostbolt.targeting = F.targeting(Enums.TargetMode.ENTITY, 6, true)
	frostbolt.aoe = F.single_cell()
	frostbolt.crit_chance = 0.05
	frostbolt.projectile = ctx.tex("effect/icicle_2.png")
	frostbolt.cast_color = cold.number_color
	frostbolt.effects.assign([F.projectile(TAG_BOLT), F.damage(7.0, cold)])
	ctx.save_def(frostbolt, "skills")

	var heal := _self_skill(ctx, &"skill.heal", "Heal", "gui/spells/necromancy/regeneration_new.png",
		"Speak a word of healing to close your wounds.", 4, 3)
	heal.cast_color = Color(0.4, 1.0, 0.4)
	heal.effects.assign([F.heal(15.0)])
	ctx.save_def(heal, "skills")

	# A flask of red draught: the cure-poison icon would promise a cure this heal does not give.
	var potion := _self_skill(ctx, &"skill.potionheal", "Potion Heal", "gui/invocations/gozag_potion_petition.png",
		"Drink a healing draught to restore health.", 0, 0)
	potion.cast_color = Color(0.4, 1.0, 0.4)
	potion.effects.assign([F.heal(15.0)])
	ctx.save_def(potion, "skills")

	# DECISIONS C3: Stale Bread is eaten for a small heal; "Eat" is the verb the item menu shows.
	var eat := _self_skill(ctx, &"skill.eat", "Eat", "item/food/bread_ration_new.png",
		"A hasty meal snatched between fights.", 0, 0)
	eat.cast_color = Color(0.4, 1.0, 0.4)
	eat.effects.assign([F.heal(5.0)])
	ctx.save_def(eat, "skills")

	# UI_DESIGN 9.8: Guard has the stoneskin icon; its condition, Guarded, the condensation shield.
	var guard := _self_skill(ctx, &"skill.guard", "Guard", "gui/spells/earth/stoneskin_new.png",
		"Raise your guard and brace for the blows to come.", 3, 4)
	guard.cast_color = Base.GUARDED_COLOR
	guard.effects.assign([F.apply_condition(ctx.condition(&"cond.shield"), 5, true)])
	ctx.save_def(guard, "skills")


# DECISIONS C3: one basic attack per weapon type (all Slashing, range 1, with a lunge).
static func _weapon_basics(ctx: Ctx) -> void:
	var slashing := ctx.element(&"element.slashing")
	_melee(ctx, &"skill.swordbasic", "Sword Strike", "gui/skills/long_blades.png",
		"A balanced, well-practised sword swing.", 6.0, slashing, 0.05)
	_melee(ctx, &"skill.daggerbasic", "Stab", "gui/skills/stabbing.png",
		"A quick dagger thrust that often finds a weak spot.", 5.0, slashing, 0.15)
	_melee(ctx, &"skill.macebasic", "Smash", "gui/skills/maces_flails.png",
		"A ponderous, crushing mace blow that lands hard.", 8.0, slashing, 0.0)
	_melee(ctx, &"skill.axebasic", "Chop", "gui/skills/axes.png",
		"A hacking axe blow that bites deep.", 7.0, slashing, 0.05)
	_melee(ctx, &"skill.spearbasic", "Thrust", "gui/skills/polearms.png",
		"A darting spear thrust that slips past a guard.", 6.0, slashing, 0.1)
	_melee(ctx, &"skill.whipbasic", "Lash", "gui/skills/slings.png",
		"A stinging crack of the whip that catches foes off guard.", 5.0, slashing, 0.1)


static func _bestiary_melee(ctx: Ctx) -> void:
	var slashing := ctx.element(&"element.slashing")
	var poison := ctx.element(&"element.poison")
	var cold := ctx.element(&"element.cold")
	var poisoned := ctx.condition(&"cond.poisoned")
	var weakened := ctx.condition(&"cond.weakened")
	# README K1: Unity's Bite asset was blank, so rats and bats dealt no damage; this is its intended content.
	_melee(ctx, &"skill.e.bite", "Bite", "gui/spells/necromancy/vampiric_draining_new.png",
		"Sharp teeth sink into flesh.", 3.0, slashing, 0.0)
	_melee(ctx, &"skill.e.claw", "Claw", "gui/spells/transmutation/blade_hands_new.png",
		"A raking swipe of claws or blades.", 5.0, slashing, 0.0)
	_melee(ctx, &"skill.e.gore", "Gore", "gui/spells/transmutation/beastly_appendage.png",
		"A brutal charge with horns and tusks.", 6.0, slashing, 0.0)
	_melee(ctx, &"skill.e.slam", "Slam", "gui/spells/earth/shatter_new.png",
		"A bone-jarring blow from a fist or a club.", 9.0, slashing, 0.0)
	_melee(ctx, &"skill.e.crush", "Crushing Blow", "gui/spells/earth/maxwells_silver_hammer.png",
		"A devastating overhead strike.", 10.0, slashing, 0.0)
	_melee(ctx, &"skill.e.sting", "Venom Sting", "gui/spells/poison/sting_new.png",
		"A lightning-fast strike of dripping fangs.", 3.0, poison, 0.0, [F.apply_condition(poisoned, 2)])
	_melee(ctx, &"skill.e.rend", "Sickening Rend", "gui/spells/necromancy/excruciating_wounds_new.png",
		"Filthy claws that tear and fester.", 5.0, slashing, 0.0, [F.apply_condition(weakened, 1)])
	_melee(ctx, &"skill.e.acidtouch", "Acid Touch", "gui/spells/poison/olgrebs_toxic_radiance_new.png",
		"A caustic touch that eats into flesh.", 4.0, poison, 0.0, [F.apply_condition(poisoned, 1)])
	_melee(ctx, &"skill.e.chill", "Chill Touch", "gui/spells/ice/freeze_new.png",
		"A freezing touch that numbs the limbs.", 4.0, cold, 0.0, [F.apply_condition(weakened, 1)])


# Unity's Ranged() template: not basic, no mana, line of sight, crit 0.05. Cooldown 2 becomes 1 (DECISIONS G3).
static func _bestiary_ranged(ctx: Ctx) -> void:
	var slashing := ctx.element(&"element.slashing")
	var fire := ctx.element(&"element.fire")
	var cold := ctx.element(&"element.cold")
	var poison := ctx.element(&"element.poison")
	var shadow := ctx.element(&"element.shadow")
	var poisoned := ctx.condition(&"cond.poisoned")
	# The crystal shard, not the player's icicle: every missile has its own sprite (DECISIONS C2).
	_ranged(ctx, &"skill.e.frostbolt", "Frostbolt", "gui/spells/ice/throw_frost_new.png",
		"effect/crystal_spear_2.png", "A shard of ice, hurled from afar.", 6.0, cold, 6, 0)
	_ranged(ctx, &"skill.e.shadowbolt", "Shadow Bolt", "gui/spells/necromancy/bolt_of_draining_new.png",
		"effect/magic_dart_0.png", "A bolt of killing shadow.", 7.0, shadow, 7, 0)
	_ranged(ctx, &"skill.e.rock", "Rock Throw", "gui/skills/throwing.png", "effect/rock_0_new.png",
		"A fist-sized rock, flung hard.", 5.0, slashing, 5, 0)
	# The venom bolt icon is Poisoned's (UI_DESIGN 9.8), so Acid Spit takes the poison arrow.
	_ranged(ctx, &"skill.e.acidspit", "Acid Spit", "gui/spells/poison/poison_arrow_new.png",
		"effect/poison_arrow_2.png", "A glob of stinging acid, spat from afar.", 6.0, poison, 5, 0,
		[F.apply_condition(poisoned, 2)])
	_ranged(ctx, &"skill.e.firebreath", "Fire Breath", "gui/spells/monster/fire_breath.png", "effect/cloud_fire_0.png",
		"A roaring gout of flame.", 8.0, fire, 5, 1)
	_ranged(ctx, &"skill.e.frostbreath", "Frost Breath", "gui/spells/monster/cold_breath.png",
		"effect/cloud_cold_0.png", "A blast of breath cold enough to crack stone.", 9.0, cold, 5, 1)
	_ranged(ctx, &"skill.e.darkblast", "Dark Blast", "gui/spells/necromancy/symbol_of_torment_new.png",
		"effect/cloud_neg_1.png", "A burst of shadow that swallows the light.", 9.0, shadow, 6, 1)


# Support skills of the exotic behaviours; cooldowns lowered by one (DECISIONS G3). Raise Dead: content_bestiary.
static func _bestiary_special(ctx: Ctx) -> void:
	var mend := _skill(ctx, &"skill.e.healally", "Mend Ally", "gui/invocations/elyvilon_heal_other.png",
		"Knits a wounded ally's flesh back together.")
	mend.cooldown_turns = 2
	mend.targeting = F.targeting(Enums.TargetMode.ENTITY, 5, false, AllyPredicate.new())
	mend.aoe = F.single_cell()
	mend.cast_color = Color(0.4, 1.0, 0.4)
	mend.effects.assign([F.heal(8.0, false)])
	ctx.save_def(mend, "skills")

	var blink := _skill(ctx, &"skill.e.blink", "Blink", "gui/spells/translocation/blink.png",
		"Vanishes and reappears right beside its target.")
	blink.cooldown_turns = 2
	blink.targeting = F.targeting(Enums.TargetMode.ENTITY, 10, false, HostilePredicate.new())
	blink.aoe = F.single_cell()
	blink.effects.assign([BlinkEffect.new()])
	ctx.save_def(blink, "skills")

	var enrage := _self_skill(ctx, &"skill.e.enrage", "Enrage", "gui/spells/enchantment/berserker_rage_old.png",
		"Flies into a berserk rage that ends only in death.", 0, 98)
	enrage.cast_color = Base.ENRAGED_COLOR
	enrage.effects.assign([F.apply_condition(ctx.condition(&"cond.enraged"), 1, true)])
	ctx.save_def(enrage, "skills")


## Builds Raise Dead once the Crawling Corpse exists (called by the bestiary phase): it summons a corpse with no
## rewards (DECISIONS G28; the reward suppression is code) and its cooldown drops from 5 to 4 (G3).
static func build_raise_dead(ctx: Ctx, minion: EntityTemplate) -> SkillDef:
	var raise := _self_skill(ctx, &"skill.e.summon", "Raise Dead", "gui/spells/necromancy/animate_dead_new.png",
		"Calls the restless dead up through the floor.", 0, 4)
	raise.cast_color = Color(0.55, 0.4, 0.8)
	raise.effects.assign([F.spawn_minion(minion, 1)])
	ctx.save_def(raise, "skills")
	return raise


static func _skill(ctx: Ctx, id: StringName, name: String, icon_rel: String, description: String) -> SkillDef:
	var skill := SkillDef.new()
	skill.id = id
	skill.display_name = name
	skill.icon = ctx.tex(icon_rel)
	skill.description = description
	skill.crit_multiplier = 2.0
	return skill


# A basic melee attack (Unity's Melee() and the weapon basics): bump range, no line of sight, a lunge first.
static func _melee(ctx: Ctx, id: StringName, name: String, icon_rel: String, description: String, base: float,
		element: ElementDef, crit: float, extra: Array = []) -> SkillDef:
	var skill := _skill(ctx, id, name, icon_rel, description)
	skill.is_basic = true
	skill.targeting = F.targeting(Enums.TargetMode.ENTITY, 1, false)
	skill.aoe = F.single_cell()
	skill.crit_chance = crit
	var effects: Array = [F.lunge(), F.damage(base, element)]
	effects.append_array(extra)
	skill.effects.assign(effects)
	ctx.save_def(skill, "skills")
	return skill


# A bestiary missile: blast_radius 0 hits the aimed cell only, otherwise a Chebyshev square.
static func _ranged(ctx: Ctx, id: StringName, name: String, icon_rel: String, projectile_rel: String,
		description: String, base: float, element: ElementDef, max_range: int, blast_radius: int,
		extra: Array = []) -> SkillDef:
	var skill := _skill(ctx, id, name, icon_rel, description)
	skill.cooldown_turns = 1
	skill.targeting = F.targeting(Enums.TargetMode.ENTITY, max_range, true)
	if blast_radius > 0:
		skill.aoe = F.blast(blast_radius)
	else:
		skill.aoe = F.single_cell()
	skill.crit_chance = 0.05
	skill.projectile = ctx.tex(projectile_rel)
	skill.cast_color = element.number_color if element != null else Color.WHITE
	var effects: Array = [F.projectile(TAG_BOLT), F.damage(base, element)]
	effects.append_array(extra)
	skill.effects.assign(effects)
	ctx.save_def(skill, "skills")
	return skill


# A self-targeted skill (no aim, no AoE); the caller sets its effects and saves it.
static func _self_skill(ctx: Ctx, id: StringName, name: String, icon_rel: String, description: String,
		mana: int, cooldown: int) -> SkillDef:
	var skill := _skill(ctx, id, name, icon_rel, description)
	skill.mana_cost = mana
	skill.cooldown_turns = cooldown
	skill.targeting = F.targeting(Enums.TargetMode.SELF, 0, false)
	return skill
