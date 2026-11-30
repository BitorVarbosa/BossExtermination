extends TestCase
## The content tables and their generator (roadmap milestone 16, DECISIONS CU29, ARCHITECTURE §35.7 and §35.9): the
## check mode finds no drift between the tables and the files under data/, every row resolves to a loaded definition
## of its type, the ids each step added are still there (an id is never renamed or removed), the writer is
## deterministic and its files load, the reader's syntax holds, a bad row is refused with its line, hand-owned files
## are never written, and the spells keep the power bands of the proposal's §10.3 (CU25).

## The run itself (the same code build_tables.gd runs).
const TablesBuild := preload("res://tools/content/tables_build.gd")
## The shared state of a run.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The deterministic writer.
const Writer := preload("res://tools/content/tables_writer.gd")
## spells.tsv's builder.
const Spells := preload("res://tools/content/tables_spells.gd")
## conditions.tsv's builder.
const Conditions := preload("res://tools/content/tables_conditions.gd")
## Scratch files of the writer test (user:// is isolated by the test wrapper).
const SCRATCH := "user://test_content_tables_scratch.tres"
## The ids each step of milestone 16 added, by step: a later step may add rows, never drop one of these.
const STEP_IDS := {
	1: [
		&"element.lightning", &"element.holy", &"cond.might", &"cond.stunned", &"cond.frozen", &"cond.petrified",
		&"cond.asleep", &"cond.dazed", &"cond.regenerating", &"cond.resist_fire", &"cond.resist_cold",
		&"cond.resist_poison", &"cond.resist_shadow", &"cond.insulated", &"cond.vulnerable", &"cond.agility",
		&"cond.brilliance", &"cond.slowed", &"cond.fire_brand", &"cond.frost_brand", &"cond.venom_brand",
		&"cond.draining_brand", &"cond.statue_form", &"cond.ozocubus_armor", &"cond.corroded", &"cond.shrouded",
		&"cond.divine_shield", &"cond.blade_hands", &"skill.throw_flame", &"skill.flame_tongue",
		&"skill.sticky_flame", &"skill.bolt_of_fire", &"skill.bolt_of_magma", &"skill.ring_of_flames",
		&"skill.conjure_flame", &"skill.inner_flame", &"skill.fire_brand", &"skill.fire_storm",
		&"skill.throw_frost", &"skill.throw_icicle", &"skill.freeze", &"skill.freezing_cloud",
		&"skill.ozocubus_refrigeration", &"skill.ice_storm", &"skill.ozocubus_armor",
		&"skill.ensorcelled_hibernation", &"skill.freezing_aura", &"skill.metabolic_englaciation", &"skill.shock",
		&"skill.lightning_bolt", &"skill.chain_lightning", &"skill.static_discharge", &"skill.airstrike",
		&"skill.conjure_ball_lightning", &"skill.tornado", &"skill.swiftness", &"skill.insulation",
		&"skill.sandblast", &"skill.stone_arrow", &"skill.iron_shot", &"skill.lehudibs_crystal_spear",
		&"skill.shatter", &"skill.petrify", &"skill.statue_form", &"skill.lees_rapid_deconstruction",
		&"skill.ledas_liquefaction", &"skill.sting", &"skill.venom_bolt", &"skill.mephitic_cloud",
		&"skill.poisonous_cloud", &"skill.olgrebs_toxic_radiance", &"skill.alistairs_intoxication",
		&"skill.cure_poison", &"skill.resist_poison", &"skill.poison_brand", &"skill.pain", &"skill.agony",
		&"skill.bolt_of_draining", &"skill.vampiric_draining", &"skill.corpse_rot", &"skill.bone_shards",
		&"skill.sublimation_of_blood", &"skill.excruciating_wounds", &"skill.symbol_of_torment",
		&"skill.cigotuvis_degeneration", &"skill.dispel_undead", &"skill.regeneration", &"skill.magic_dart",
		&"skill.searing_ray", &"skill.dazzling_spray", &"skill.iskenderuns_mystic_blast",
		&"skill.orb_of_destruction", &"skill.fulminant_prism", &"skill.sure_blade", &"skill.corona",
		&"skill.confusing_touch", &"skill.slow", &"skill.invisibility", &"skill.phase_shift",
		&"skill.controlled_blink", &"skill.teleport_other", &"skill.dispersal", &"skill.gravitas",
		&"skill.shroud_of_golubria", &"skill.magic_mapping", &"skill.blade_hands", &"skill.irradiate",
		&"skill.cleansing_flame", &"skill.lesser_healing", &"skill.greater_healing", &"skill.divine_shield",
		&"skill.smite", &"skill.holy_word", &"skill.remove_curse",
	],
	2: [
		&"prop.mighty", &"prop.keen", &"prop.sage", &"prop.stalwart", &"prop.fireproof", &"prop.frostproof",
		&"prop.insulated", &"prop.antivenom", &"prop.warded", &"prop.blessed", &"prop.flaming", &"prop.freezing",
		&"prop.shocking", &"prop.venomous", &"prop.draining", &"prop.holy", &"prop.guarding", &"prop.regenerating",
		&"prop.fox", &"prop.tiger", &"prop.magi", &"prop.titan", &"prop.wisdom", &"prop.fire_resistance",
		&"prop.cold_resistance", &"prop.lightning_resistance", &"prop.poison_resistance", &"prop.shadow_resistance",
		&"prop.resistance", &"prop.burning", &"prop.frost", &"prop.venom", &"prop.slaying", &"prop.protection",
	],
	3: [
		&"skill.bolt_shot", &"skill.sling_shot", &"skill.needle_shot",
		&"it.knife", &"it.steel_dagger", &"it.fine_dagger", &"it.masterwork_dagger", &"it.orcish_dagger",
		&"it.elven_dagger", &"it.quick_blade", &"it.steel_short_sword", &"it.fine_short_sword",
		&"it.masterwork_short_sword", &"it.bronze_short_sword", &"it.dwarven_short_sword", &"it.orcish_short_sword",
		&"it.elven_short_sword", &"it.rapier", &"it.steel_rapier", &"it.fine_rapier", &"it.cutlass",
		&"it.steel_cutlass", &"it.fine_cutlass", &"it.masterwork_cutlass", &"it.orcish_cutlass", &"it.elven_cutlass",
		&"it.dwarven_cutlass", &"it.bronze_cutlass", &"it.sabre", &"it.silver_sabre", &"it.falchion",
		&"it.steel_falchion", &"it.fine_falchion", &"it.masterwork_falchion", &"it.orcish_falchion",
		&"it.elven_falchion", &"it.dwarven_falchion", &"it.bronze_long_sword", &"it.fine_long_sword",
		&"it.masterwork_long_sword", &"it.dwarven_long_sword", &"it.orcish_long_sword", &"it.elven_broadsword",
		&"it.scimitar", &"it.steel_scimitar", &"it.fine_scimitar", &"it.katana", &"it.fine_katana",
		&"it.masterwork_katana", &"it.tsurugi", &"it.double_sword", &"it.fine_double_sword",
		&"it.masterwork_double_sword", &"it.golden_sword", &"it.blessed_blade", &"it.demon_blade", &"it.greatsword",
		&"it.steel_greatsword", &"it.fine_greatsword", &"it.masterwork_greatsword", &"it.bronze_greatsword",
		&"it.orcish_greatsword", &"it.claymore", &"it.fine_claymore", &"it.masterwork_claymore",
		&"it.blessed_claymore", &"it.triple_sword", &"it.fine_triple_sword", &"it.masterwork_triple_sword",
		&"it.hand_axe", &"it.steel_hand_axe", &"it.fine_hand_axe", &"it.hatchet", &"it.war_axe", &"it.steel_war_axe",
		&"it.fine_war_axe", &"it.masterwork_war_axe", &"it.orcish_war_axe", &"it.dwarven_war_axe", &"it.broad_axe",
		&"it.steel_broad_axe", &"it.fine_broad_axe", &"it.masterwork_broad_axe", &"it.orcish_broad_axe",
		&"it.elven_broad_axe", &"it.dwarven_broad_axe", &"it.bronze_battle_axe", &"it.steel_battle_axe",
		&"it.fine_battle_axe", &"it.masterwork_battle_axe", &"it.orcish_battle_axe", &"it.dwarven_battle_axe",
		&"it.executioners_axe", &"it.steel_executioners_axe", &"it.fine_executioners_axe",
		&"it.masterwork_executioners_axe", &"it.orcish_executioners_axe", &"it.dwarven_executioners_axe",
		&"it.gilded_executioners_axe", &"it.club", &"it.heavy_club", &"it.iron_mace", &"it.steel_mace",
		&"it.fine_mace", &"it.masterwork_mace", &"it.ankus", &"it.fine_great_mace", &"it.masterwork_great_mace",
		&"it.morningstar", &"it.steel_morningstar", &"it.fine_morningstar", &"it.masterwork_morningstar",
		&"it.orcish_morningstar", &"it.elven_morningstar", &"it.dwarven_morningstar", &"it.eveningstar",
		&"it.steel_eveningstar", &"it.fine_eveningstar", &"it.masterwork_eveningstar", &"it.orcish_eveningstar",
		&"it.elven_eveningstar", &"it.dwarven_eveningstar", &"it.flail", &"it.steel_flail", &"it.fine_flail",
		&"it.masterwork_flail", &"it.orcish_flail", &"it.spiked_flail", &"it.steel_spiked_flail",
		&"it.fine_spiked_flail", &"it.dire_flail", &"it.steel_dire_flail", &"it.fine_dire_flail", &"it.great_flail",
		&"it.masterwork_great_flail", &"it.hammer", &"it.steel_hammer", &"it.fine_hammer", &"it.war_hammer",
		&"it.lucern_hammer", &"it.giant_club", &"it.heavy_giant_club", &"it.ancient_giant_club",
		&"it.giant_spiked_club", &"it.heavy_giant_spiked_club", &"it.ancient_giant_spiked_club", &"it.hunting_spear",
		&"it.steel_spear", &"it.fine_spear", &"it.masterwork_spear", &"it.orcish_spear", &"it.dwarven_spear",
		&"it.bronze_spear", &"it.elven_spear", &"it.trident", &"it.steel_trident", &"it.demon_trident",
		&"it.trishula", &"it.halberd", &"it.steel_halberd", &"it.fine_halberd", &"it.masterwork_halberd",
		&"it.lajatang", &"it.masterwork_lajatang", &"it.orcish_glaive", &"it.glaive", &"it.fine_glaive",
		&"it.bardiche", &"it.steel_bardiche", &"it.fine_bardiche", &"it.masterwork_bardiche", &"it.scythe",
		&"it.steel_scythe", &"it.fine_scythe", &"it.bullwhip", &"it.fine_bullwhip", &"it.demon_whip",
		&"it.holy_scourge", &"it.quarterstaff", &"it.iron_shod_quarterstaff", &"it.fine_quarterstaff",
		&"it.golden_crook", &"it.hunting_bow", &"it.recurve_bow", &"it.horn_short_bow", &"it.fine_short_bow",
		&"it.fine_long_bow", &"it.masterwork_long_bow", &"it.crossbow", &"it.steel_crossbow", &"it.fine_crossbow",
		&"it.masterwork_crossbow", &"it.arbalest", &"it.fine_arbalest", &"it.masterwork_arbalest",
		&"it.hand_crossbow", &"it.steel_hand_crossbow", &"it.fine_hand_crossbow", &"it.sling", &"it.braided_sling",
		&"it.greatsling", &"it.fine_greatsling", &"it.blowgun", &"it.fine_blowgun",
		&"it.acolytes_robe", &"it.cloth_robe", &"it.novices_robe", &"it.silk_robe",
		&"it.mages_robe", &"it.embroidered_robe", &"it.arcane_robe", &"it.starry_robe", &"it.animal_skin",
		&"it.wolf_pelt", &"it.bear_pelt", &"it.orcish_leather_armor", &"it.boiled_leather_armor",
		&"it.elven_leather_armor", &"it.studded_leather_armor", &"it.masterwork_leather_armor", &"it.troll_hide",
		&"it.troll_leather_armor", &"it.orcish_ring_mail", &"it.bronze_ring_mail", &"it.dwarven_ring_mail",
		&"it.elven_ring_mail", &"it.fine_ring_mail", &"it.scale_mail", &"it.steel_scale_mail", &"it.elven_scale_mail",
		&"it.fine_scale_mail", &"it.orcish_chain_mail", &"it.steel_chain_mail", &"it.fine_chain_mail",
		&"it.bronze_plate_armor", &"it.banded_mail", &"it.splint_mail", &"it.orcish_plate_armor",
		&"it.fine_banded_mail", &"it.orcish_war_plate", &"it.masterwork_splint_mail", &"it.masterwork_plate_armor",
		&"it.crystal_plate_armor", &"it.blue_dragon_scales", &"it.blue_dragon_scale_mail", &"it.gold_dragon_hide",
		&"it.gold_dragon_armor", &"it.green_dragon_scales", &"it.green_dragon_scale_mail", &"it.ice_dragon_hide",
		&"it.ice_dragon_armor", &"it.mottled_dragon_hide", &"it.mottled_dragon_armor", &"it.pearl_dragon_hide",
		&"it.pearl_dragon_armor", &"it.quicksilver_dragon_scales", &"it.quicksilver_dragon_scale_mail",
		&"it.shadow_dragon_scales", &"it.shadow_dragon_scale_mail", &"it.shimmering_dragon_scales",
		&"it.silver_dragon_scales", &"it.silver_dragon_scale_mail", &"it.swamp_dragon_hide", &"it.swamp_dragon_armor",
		&"it.leather_cap", &"it.red_hood", &"it.elven_leather_helm", &"it.jesters_cap", &"it.tribal_mask",
		&"it.pointed_hat", &"it.blue_wizard_hat", &"it.fine_wizard_hat", &"it.starry_hat", &"it.cornuthaum",
		&"it.steel_helmet", &"it.etched_helm", &"it.plumed_helmet", &"it.visored_helmet", &"it.dwarven_horned_helm",
		&"it.winged_helmet", &"it.spiked_helm", &"it.black_helm", &"it.crested_helmet", &"it.raven_helm",
		&"it.gold_visored_helm", &"it.elven_helm", &"it.crimson_helm", &"it.golden_helm", &"it.jewelled_helm",
		&"it.grim_helm", &"it.centurions_helmet", &"it.buckler", &"it.wooden_buckler", &"it.studded_buckler",
		&"it.red_buckler", &"it.dwarven_buckler", &"it.elven_buckler", &"it.fine_buckler", &"it.dwarven_iron_buckler",
		&"it.elven_leaf_buckler", &"it.gilded_buckler", &"it.iron_shield", &"it.round_shield", &"it.heater_shield",
		&"it.kite_shield", &"it.elven_shield", &"it.spiked_shield", &"it.quartered_shield", &"it.dragon_shield",
		&"it.fine_shield", &"it.deaths_head_shield", &"it.demon_face_shield", &"it.mirror_shield",
		&"it.old_tower_shield", &"it.iron_tower_shield", &"it.steel_tower_shield", &"it.great_oval_shield",
		&"it.gilded_kite_shield", &"it.masterwork_tower_shield", &"it.dark_knights_shield", &"it.leather_cloak",
		&"it.travelling_cloak", &"it.velvet_cloak", &"it.leather_gloves", &"it.wool_mittens", &"it.padded_mitts",
		&"it.riding_gloves", &"it.duelling_gloves", &"it.archers_gloves", &"it.studded_gauntlets",
		&"it.black_gauntlets", &"it.enchanters_gauntlets", &"it.masterwork_gauntlets", &"it.shoes", &"it.worn_boots",
		&"it.elven_boots", &"it.gilded_boots", &"it.jackboots", &"it.iron_greaves",
		&"it.iron_ring_of_strength", &"it.bronze_ring_of_strength", &"it.gilded_ring_of_strength",
		&"it.tigers_eye_ring_of_strength", &"it.wooden_ring_of_dexterity", &"it.copper_ring_of_dexterity",
		&"it.gilded_ring_of_dexterity", &"it.jade_ring_of_dexterity", &"it.glass_ring_of_intellect",
		&"it.brass_ring_of_intellect", &"it.gilded_ring_of_intellect", &"it.diamond_ring_of_intellect",
		&"it.clay_ring_of_vitality", &"it.red_ring_of_vitality", &"it.coral_ring_of_vitality",
		&"it.amethyst_ring_of_vitality", &"it.blue_ring_of_magical_power", &"it.violet_ring_of_magical_power",
		&"it.moonstone_ring_of_magical_power", &"it.opal_ring_of_magical_power", &"it.granite_ring_of_fury",
		&"it.steel_ring_of_fury", &"it.black_ring_of_fury", &"it.sunstone_ring_of_fury",
		&"it.ruby_ring_of_fire_warding", &"it.aquamarine_ring_of_frost_warding", &"it.emerald_ring_of_venom_warding",
		&"it.topaz_ring_of_storm_warding", &"it.onyx_ring_of_shadow_warding", &"it.pearl_ring_of_holy_warding",
		&"it.tourmaline_ring_of_warding", &"it.ring_of_the_elements", &"it.ivory_ring_of_shielding",
		&"it.silver_ring_of_shielding", &"it.shining_ring_of_shielding", &"it.yellow_ring_of_mending",
		&"it.twisted_ring_of_mending", &"it.ring_of_renewal", &"it.agate_ring_of_wizardry",
		&"it.gold_ring_of_wizardry", &"it.red_amulet_of_strength", &"it.garnet_amulet_of_strength",
		&"it.orange_cameo_of_strength", &"it.green_amulet_of_dexterity", &"it.jade_amulet_of_dexterity",
		&"it.celtic_amulet_of_dexterity", &"it.cyan_amulet_of_intellect", &"it.sapphire_amulet_of_intellect",
		&"it.celtic_amulet_of_intellect", &"it.starstone_amulet_of_intellect", &"it.bone_amulet_of_vitality",
		&"it.malachite_amulet_of_vitality", &"it.emerald_amulet_of_vitality", &"it.aquamarine_amulet_of_magical_power",
		&"it.eye_amulet_of_magical_power", &"it.rose_amulet_of_fury", &"it.blood_crystal_amulet_of_rage",
		&"it.golden_mask_of_rage", &"it.iron_amulet_of_shielding", &"it.stone_face_of_shielding",
		&"it.crystal_amulet_of_mending", &"it.pentacle_of_mending", &"it.clear_crystal_of_warding",
		&"it.eye_of_the_elements", &"it.pentacle_of_fire_warding", &"it.amethyst_amulet_of_shadow_warding",
		&"it.green_eye_of_venom_warding",
	],
	4: [
		&"skill.curio_gale", &"skill.curio_lamp_fire", &"skill.curio_horn", &"it.tome_of_throw_flame",
		&"it.tome_of_flame_tongue", &"it.tome_of_bolt_of_fire", &"it.tome_of_inner_flame", &"it.tome_of_freeze",
		&"it.tome_of_refrigeration", &"it.tome_of_englaciation", &"it.tome_of_lightning_bolt",
		&"it.tome_of_airstrike", &"it.tome_of_ball_lightning", &"it.tome_of_swiftness", &"it.tome_of_insulation",
		&"it.tome_of_sandblast", &"it.tome_of_deconstruction", &"it.tome_of_liquefaction",
		&"it.tome_of_mephitic_cloud", &"it.tome_of_poisonous_cloud", &"it.tome_of_intoxication",
		&"it.tome_of_cure_poison", &"it.tome_of_resist_poison", &"it.tome_of_pain", &"it.tome_of_vampiric_draining",
		&"it.tome_of_corpse_rot", &"it.tome_of_bone_shards", &"it.tome_of_sublimation", &"it.tome_of_searing_ray",
		&"it.tome_of_corona", &"it.tome_of_dispersal", &"it.tome_of_irradiate", &"it.tome_of_cleansing_flame",
		&"it.tome_of_lesser_healing", &"it.tome_of_greater_healing", &"it.tome_of_smite", &"it.wand_of_magic_darts",
		&"it.wand_of_frost", &"it.wand_of_sparks", &"it.wand_of_stings", &"it.wand_of_sticky_flame",
		&"it.wand_of_stone_arrows", &"it.wand_of_degeneration", &"it.wand_of_slowing", &"it.wand_of_sleeping",
		&"it.wand_of_magma", &"it.wand_of_dispelling", &"it.wand_of_petrification", &"it.wand_of_the_crystal_spear",
		&"it.staff_of_cold", &"it.staff_of_air", &"it.staff_of_earth", &"it.staff_of_poison", &"it.staff_of_death",
		&"it.staff_of_conjuration", &"it.staff_of_enchantment", &"it.staff_of_translocation", &"it.staff_of_the_sun",
		&"it.rod_of_flame", &"it.rod_of_frost", &"it.rod_of_venom", &"it.rod_of_pain", &"it.rod_of_ice_armor",
		&"it.rod_of_stone", &"it.rod_of_renewal", &"it.rod_of_the_sure_blade", &"it.rod_of_shrouds",
		&"it.rod_of_blades", &"it.rod_of_sanctuary", &"it.fan_of_gales", &"it.lamp_of_fire",
		&"it.crystal_ball_of_seeing", &"it.lantern_of_shadows", &"it.disc_of_storms", &"it.stone_of_tremors",
		&"it.horn_of_geryon", &"it.phial_of_floods", &"it.djinnis_lamp", &"it.mirror_of_dazzling",
		&"it.phantom_mirror", &"it.bottled_efreet", &"it.quad_stone", &"it.deck_of_escape", &"it.deck_of_destruction",
		&"it.deck_of_wonders", &"it.phial_of_holy_water",
		&"skill.drink_heal_wounds", &"skill.drink_greater_healing", &"skill.drink_mana", &"skill.drink_magic",
		&"skill.drink_restoration", &"skill.drink_regeneration", &"skill.drink_might", &"skill.drink_agility",
		&"skill.drink_brilliance", &"skill.drink_resist_fire", &"skill.drink_resist_cold", &"skill.drink_insulation",
		&"skill.drink_resist_poison", &"skill.drink_resist_shadow", &"skill.drink_curing",
		&"skill.drink_invisibility", &"skill.drink_protection", &"skill.drink_statue_form", &"skill.drink_heroism",
		&"skill.eat_apple", &"skill.eat_apricot", &"skill.eat_banana", &"skill.eat_beef_jerky", &"skill.eat_bone",
		&"skill.eat_cheese", &"skill.eat_choko", &"skill.eat_chunk", &"skill.eat_chunk_rotten", &"skill.eat_fruit",
		&"skill.eat_grape", &"skill.eat_honeycomb", &"skill.eat_lemon", &"skill.eat_royal_jelly", &"skill.eat_lychee",
		&"skill.eat_meat_ration", &"skill.eat_orange", &"skill.eat_pear", &"skill.eat_ambrosia", &"skill.eat_pizza",
		&"skill.eat_rambutan", &"skill.eat_sausage", &"skill.eat_snozzcumber", &"skill.eat_strawberry",
		&"skill.eat_sultana", &"skill.throw_elven_dart", &"skill.throw_orcish_dart", &"skill.throw_rock",
		&"skill.throw_stone", &"skill.throw_lead_shot", &"skill.throw_tomahawk", &"skill.throw_bronze_tomahawk",
		&"skill.throw_steel_tomahawk", &"skill.throw_silver_tomahawk", &"skill.throw_net",
		&"it.potion_of_heal_wounds", &"it.potion_of_greater_healing", &"it.potion_of_mana", &"it.potion_of_magic",
		&"it.potion_of_restoration", &"it.potion_of_regeneration", &"it.potion_of_might", &"it.potion_of_agility",
		&"it.potion_of_brilliance", &"it.potion_of_resist_fire", &"it.potion_of_resist_cold",
		&"it.potion_of_insulation", &"it.potion_of_resist_poison", &"it.potion_of_resist_shadow",
		&"it.potion_of_curing", &"it.potion_of_invisibility", &"it.potion_of_protection", &"it.potion_of_statue_form",
		&"it.potion_of_heroism", &"it.scroll_of_lightning", &"it.scroll_of_poison", &"it.scroll_of_teleportation",
		&"it.scroll_of_blinking", &"it.scroll_of_magic_mapping", &"it.scroll_of_remove_curse",
		&"it.scroll_of_immolation", &"it.apple", &"it.apricot", &"it.banana", &"it.beef_jerky", &"it.marrow_bone",
		&"it.cheese", &"it.choko", &"it.raw_meat", &"it.rotten_meat", &"it.mixed_fruit", &"it.grapes",
		&"it.honeycomb", &"it.lemon", &"it.royal_jelly", &"it.lychee", &"it.meat_ration", &"it.orange", &"it.pear",
		&"it.ambrosia", &"it.pizza", &"it.rambutan", &"it.sausage", &"it.snozzcumber", &"it.strawberry",
		&"it.sultanas", &"it.elven_darts", &"it.orcish_darts", &"it.large_rock", &"it.throwing_stone",
		&"it.lead_shot", &"it.tomahawk", &"it.bronze_tomahawk", &"it.steel_tomahawk", &"it.silver_tomahawk",
		&"it.throwing_net", &"it.rune_stone", &"it.smoky_quartz", &"it.decaying_rune", &"it.torn_fan",
		&"it.tarnished_lamp", &"it.cracked_stone", &"it.slimy_rune", &"it.barnacled_rune", &"it.glass_orb",
		&"it.gossamer_rune", &"it.elven_rune", &"it.bone_rune", &"it.iron_rune", &"it.topaz", &"it.jewelled_box",
		&"it.obsidian_rune", &"it.emerald", &"it.icy_rune", &"it.ruby", &"it.silver_rune", &"it.dark_orb",
		&"it.magical_orb", &"it.fiery_rune", &"it.glowing_rune", &"it.abyssal_rune", &"it.golden_rune",
		&"it.rune_of_zot", &"it.diamond",
		&"it.glaive_of_prune", &"it.mace_of_variability", &"it.majin_bo", &"it.sceptre_of_asmodeus",
		&"it.sceptre_of_the_pit", &"it.sceptre_of_brimstone", &"it.sceptre_of_torment", &"it.sceptre_of_agony",
		&"it.sceptre_of_anguish", &"it.scythe_of_curses", &"it.singing_sword", &"it.staff_of_dispater",
		&"it.staff_of_the_iron_city", &"it.staff_of_olgreb", &"it.sword_of_cerebov", &"it.sword_of_power",
		&"it.sword_of_zonguldrok", &"it.sword_of_the_dead", &"it.vampires_tooth", &"it.wrath_of_trog",
		&"it.fury_of_trog", &"it.staff_of_wucad_mu", &"it.arc_blade", &"it.arga", &"it.axe_of_woe", &"it.bloodbane",
		&"it.blowgun_of_the_assassin", &"it.spear_of_the_botono", &"it.mace_of_brilliance",
		&"it.glaive_of_chilly_death", &"it.crystal_spear", &"it.captains_cutlass", &"it.doom_knight",
		&"it.elemental_staff", &"it.eos", &"it.finisher", &"it.firestarter", &"it.flaming_death",
		&"it.glaive_of_the_guard", &"it.gyre_and_gimble", &"it.hellfire", &"it.holy_avenger", &"it.ronin_katana",
		&"it.knife_of_accuracy", &"it.krishna", &"it.leech", &"it.morg", &"it.trident_of_the_octopus_king",
		&"it.lajatang_of_order", &"it.piercer", &"it.plutonium_sword", &"it.punk", &"it.serpent_scourge",
		&"it.shillelagh", &"it.skullcrusher", &"it.snakebite", &"it.sniper", &"it.spriggans_knife", &"it.storm_bow",
		&"it.undead_hunter", &"it.wyrmbane", &"it.hat_of_the_alchemist", &"it.bearskin_cap", &"it.mask_of_the_dragon",
		&"it.crown_of_dyrovepreva", &"it.crown_of_eternal_torment", &"it.etheric_cage", &"it.hat_of_the_high_council",
		&"it.hat_of_pondering", &"it.boots_of_the_assassin", &"it.robe_of_augmentation", &"it.robe_of_clouds",
		&"it.dragon_kings_armor", &"it.faerie_dragon_scales", &"it.robe_of_folly", &"it.lears_hauberk",
		&"it.lightning_scales", &"it.maxwells_patent_armor", &"it.robe_of_misfortune", &"it.robe_of_night",
		&"it.orange_crystal_plate", &"it.salamander_hide", &"it.skin_of_zhor", &"it.bullseye", &"it.gong",
		&"it.shield_of_ignorance", &"it.shield_of_resistance", &"it.dragonskin_cloak", &"it.cloak_of_the_flash",
		&"it.ratskin_cloak", &"it.cloak_of_starlight", &"it.cloak_of_the_thief", &"it.fencers_gloves",
		&"it.gauntlets_of_war", &"it.amulet_of_the_air", &"it.amulet_of_bloodlust", &"it.brooch_of_shielding",
		&"it.amulet_of_cekugob", &"it.finger_necklace", &"it.amulet_of_the_four_winds", &"it.amulet_of_vitality",
		&"it.ring_of_the_mage", &"it.octoring", &"it.ring_of_robustness", &"it.ring_of_shadows",
		&"it.ring_of_shaolin", &"it.codex_of_fire_storm", &"it.codex_of_ice_storm", &"it.codex_of_tornado",
		&"it.olgrebs_notebook", &"it.codex_of_agony", &"it.codex_of_torment", &"it.codex_of_gravitas",
	],
	5: [
		&"skill.e.nip", &"skill.e.peck", &"skill.e.scratch", &"skill.e.strike", &"skill.e.snap",
		&"skill.e.venom_fang", &"skill.e.cold_grasp", &"skill.e.maul", &"skill.e.slash", &"skill.e.thrust",
		&"skill.e.venom_bite", &"skill.e.frost_touch", &"skill.e.burning_touch", &"skill.e.draining_touch",
		&"skill.e.pincers", &"skill.e.shocking_touch", &"skill.e.cleave", &"skill.e.savage_bite",
		&"skill.e.trample", &"skill.e.lash", &"skill.e.toxic_bite", &"skill.e.searing_touch",
		&"skill.e.grave_touch", &"skill.e.freezing_touch", &"skill.e.stomp", &"skill.e.jaws",
		&"skill.e.radiant_blow", &"skill.e.ember", &"skill.e.spark", &"skill.e.venom_spit", &"skill.e.throw_stone",
		&"skill.e.frost_spit", &"skill.e.pain", &"skill.e.dart", &"skill.e.flame_bolt", &"skill.e.ice_shard",
		&"skill.e.shock_bolt", &"skill.e.poison_dart", &"skill.e.shadow_dart", &"skill.e.throw_axe",
		&"skill.e.arrow", &"skill.e.throw_spear", &"skill.e.acid_splash", &"skill.e.enfeeble", &"skill.e.slow",
		&"skill.e.corrode", &"skill.e.expose", &"skill.e.fire_bolt", &"skill.e.cold_bolt",
		&"skill.e.lightning_lash", &"skill.e.venom_bolt", &"skill.e.drain_life", &"skill.e.dark_bolt",
		&"skill.e.smite", &"skill.e.hurl_boulder", &"skill.e.sand_spray", &"skill.e.swamp_breath",
		&"skill.e.steam_breath", &"skill.e.acid_spray", &"skill.e.force_blast", &"skill.e.harpoon",
		&"skill.e.throw_net", &"skill.e.blink_other", &"skill.e.gust", &"skill.e.poison_cloud", &"skill.e.rally",
		&"skill.e.haste_other", &"skill.e.ward", &"skill.e.bless", &"skill.e.greater_mend",
		&"skill.e.summon_vermin", &"skill.e.summon_bats", &"skill.e.summon_mushrooms", &"skill.e.call_imp",
		&"skill.e.longshot", &"skill.e.heavy_bolt", &"skill.e.thorn_volley",
		&"skill.e.summon_ants", &"skill.e.summon_bees", &"skill.e.summon_spores", &"skill.e.call_lemure",
		&"skill.e.summon_snakes", &"skill.e.summon_eyeballs", &"skill.e.summon_ufetubus", &"skill.e.summon_undead",
		&"skill.e.summon_ice_beast", &"skill.e.summon_ball_lightning", &"enemy.grey_rat", &"enemy.green_rat",
		&"enemy.orange_rat", &"enemy.quokka", &"enemy.cave_bat", &"enemy.fire_bat", &"enemy.microbat",
		&"enemy.megabat", &"enemy.phase_bat", &"enemy.giant_newt", &"enemy.giant_gecko", &"enemy.iguana",
		&"enemy.giant_lizard", &"enemy.giant_worm", &"enemy.giant_leech", &"enemy.spiny_worm", &"enemy.brain_worm",
		&"enemy.rock_worm", &"enemy.giant_slug", &"enemy.giant_snail", &"enemy.elephant_slug",
		&"enemy.giant_cockroach", &"enemy.giant_mite", &"enemy.giant_mosquito", &"enemy.giant_blowfly",
		&"enemy.giant_firefly", &"enemy.giant_centipede", &"enemy.boring_beetle", &"enemy.giant_beetle",
		&"enemy.boulder_beetle", &"enemy.butterfly", &"enemy.giant_frog", &"enemy.giant_toad", &"enemy.spiny_frog",
		&"enemy.blink_frog", &"enemy.raven", &"enemy.caustic_shrike", &"enemy.sheep", &"enemy.black_sheep",
		&"enemy.jackal", &"enemy.hound", &"enemy.war_dog", &"enemy.wolf", &"enemy.warg", &"enemy.small_snake",
		&"enemy.grass_snake", &"enemy.grey_snake", &"enemy.yellow_snake", &"enemy.ball_python", &"enemy.viper",
		&"enemy.water_moccasin", &"enemy.black_mamba", &"enemy.sea_snake", &"enemy.mana_viper",
		&"enemy.shock_serpent", &"enemy.anaconda", &"enemy.gila_monster", &"enemy.basilisk", &"enemy.komodo_dragon",
		&"enemy.cave_spider", &"enemy.jumping_spider", &"enemy.wolf_spider", &"enemy.redback",
		&"enemy.trapdoor_spider", &"enemy.orb_spider", &"enemy.tarantella", &"enemy.scorpion",
		&"enemy.giant_scorpion", &"enemy.worker_ant", &"enemy.giant_ant", &"enemy.soldier_ant", &"enemy.queen_ant",
		&"enemy.bumblebee", &"enemy.bee_larva", &"enemy.killer_bee", &"enemy.yellow_wasp", &"enemy.red_wasp",
		&"enemy.queen_bee", &"enemy.moth_of_wrath", &"enemy.hog", &"enemy.black_bear", &"enemy.brown_bear",
		&"enemy.grizzly_bear", &"enemy.yak", &"enemy.elephant", &"enemy.turtle", &"enemy.snapping_turtle",
		&"enemy.alligator_snapping_turtle", &"enemy.crocodile", &"enemy.alligator", &"enemy.baby_alligator",
		&"enemy.ice_beast", &"enemy.hippogriff", &"enemy.griffon", &"enemy.raiju", &"enemy.fire_crab",
		&"enemy.holy_swine", &"enemy.kobold_brute", &"enemy.kobold_demonologist", &"enemy.hobgoblin",
		&"enemy.gnoll_sergeant", &"enemy.gnoll_shaman", &"enemy.boggart", &"enemy.gnome", &"enemy.orc",
		&"enemy.orc_warrior", &"enemy.orc_priest", &"enemy.orc_wizard", &"enemy.orc_knight", &"enemy.orc_sorcerer",
		&"enemy.orc_high_priest", &"enemy.deformed_orc", &"enemy.brigand", &"enemy.bandit", &"enemy.wizard",
		&"enemy.enchantress", &"enemy.escaped_thrall", &"enemy.deformed_human", &"enemy.vault_guard",
		&"enemy.elf_scout", &"enemy.deep_elf_fighter", &"enemy.deep_elf_soldier", &"enemy.deep_elf_knight",
		&"enemy.deep_elf_summoner", &"enemy.deformed_elf", &"enemy.deep_dwarf", &"enemy.dwarf",
		&"enemy.deep_dwarf_berserker", &"enemy.deep_dwarf_artificer", &"enemy.two_headed_ogre", &"enemy.ogre_mage",
		&"enemy.troll", &"enemy.deep_troll", &"enemy.naga", &"enemy.naga_warrior", &"enemy.naga_mage",
		&"enemy.naga_ritualist", &"enemy.naga_sharpshooter", &"enemy.merfolk", &"enemy.merfolk_fighter",
		&"enemy.merfolk_impaler", &"enemy.merfolk_javelineer", &"enemy.merfolk_aquamancer", &"enemy.mermaid",
		&"enemy.siren", &"enemy.water_nymph", &"enemy.salamander", &"enemy.salamander_firebrand",
		&"enemy.salamander_mystic", &"enemy.salamander_stormcaller", &"enemy.tengu", &"enemy.tengu_warrior",
		&"enemy.tengu_conjurer", &"enemy.kenku", &"enemy.centaur", &"enemy.yaktaur", &"enemy.spriggan",
		&"enemy.spriggan_rider", &"enemy.spriggan_berserker", &"enemy.spriggan_defender", &"enemy.spriggan_druid",
		&"enemy.spriggan_air_mage", &"enemy.spriggan_enchanter", &"enemy.formicid", &"enemy.formicid_venom_mage",
		&"enemy.faun", &"enemy.satyr", &"enemy.dryad", &"enemy.harpy", &"enemy.zombie_rat", &"enemy.small_zombie",
		&"enemy.small_skeleton", &"enemy.skeletal_bat", &"enemy.lost_soul", &"enemy.curse_toe",
		&"enemy.flying_skull", &"enemy.manes", &"enemy.zombie_hound", &"enemy.zombie_lizard", &"enemy.zombie_toad",
		&"enemy.zombie_crab", &"enemy.skeletal_snake", &"enemy.skeleton", &"enemy.phantom", &"enemy.shadow",
		&"enemy.hungry_ghost", &"enemy.drowned_soul", &"enemy.bog_body", &"enemy.mummy", &"enemy.death_cob",
		&"enemy.skeletal_warrior", &"enemy.jiangshi", &"enemy.wight", &"enemy.necrophage", &"enemy.flayed_ghost",
		&"enemy.ghost", &"enemy.hooded_wraith", &"enemy.phantasmal_warrior", &"enemy.zombie_ogre",
		&"enemy.large_skeleton", &"enemy.unborn", &"enemy.rotting_hulk", &"enemy.macabre_mass",
		&"enemy.zombie_turtle", &"enemy.skeletal_hound", &"enemy.spectral_warrior", &"enemy.deathcap",
		&"enemy.giant_spore", &"enemy.strangleweed", &"enemy.briar_patch", &"enemy.thorn_hunter",
		&"enemy.thorn_lotus", &"enemy.vine_stalker", &"enemy.crypt_bloom", &"enemy.ballistomycete",
		&"enemy.acid_blob", &"enemy.jelly", &"enemy.grey_ooze", &"enemy.azure_jelly", &"enemy.giant_amoeba",
		&"enemy.pulsating_lump", &"enemy.shapeshifter", &"enemy.wood_golem", &"enemy.clay_golem",
		&"enemy.stone_golem", &"enemy.flesh_golem", &"enemy.toenail_golem", &"enemy.guardian_golem",
		&"enemy.gargoyle", &"enemy.ball_lightning", &"enemy.wisp", &"enemy.vapour", &"enemy.dancing_blade",
		&"enemy.dancing_axe", &"enemy.ushabti", &"enemy.firespitter_statue", &"enemy.chilling_statue",
		&"enemy.lemure", &"enemy.ufetubus", &"enemy.midge", &"enemy.white_imp", &"enemy.iron_imp",
		&"enemy.shadow_imp", &"enemy.quasit", &"enemy.hairy_devil", &"enemy.red_devil", &"enemy.rust_devil",
		&"enemy.rotting_devil", &"enemy.orange_demon", &"enemy.ynoxinul", &"enemy.demonic_crawler",
		&"enemy.ugly_thing", &"enemy.small_abomination", &"enemy.swamp_drake", &"enemy.forest_drake",
		&"enemy.wyvern", &"enemy.giant_eyeball", &"enemy.golden_eye", &"enemy.cherub", &"enemy.apis",
	],
	# Step 6 slice 1 (DECISIONS CU65): the skills and kinds of tiers 4 to 6, the water beasts.
	6: [
		&"skill.e.horn_charge", &"skill.e.tearing_claws", &"skill.e.pummel", &"skill.e.impale",
		&"skill.e.serpent_fangs", &"skill.e.venom_sting", &"skill.e.flame_claw", &"skill.e.frost_bite",
		&"skill.e.storm_strike", &"skill.e.vampiric_bite", &"skill.e.holy_strike", &"skill.e.corroding_touch",
		&"skill.e.smash", &"skill.e.rake", &"skill.e.bone_crush", &"skill.e.hellfire_claw", &"skill.e.glacial_grip",
		&"skill.e.thunder_fist", &"skill.e.soul_rend", &"skill.e.blessed_blade", &"skill.e.deadly_sting",
		&"skill.e.dissolve", &"skill.e.maw", &"skill.e.devour", &"skill.e.titan_blow", &"skill.e.infernal_claw",
		&"skill.e.abyssal_touch", &"skill.e.lightning_strike", &"skill.e.judgement", &"skill.e.frozen_maw",
		&"skill.e.crushing_coils", &"skill.e.reap", &"skill.e.sticky_flame", &"skill.e.javelin",
		&"skill.e.flame_burst", &"skill.e.crystal_spear", &"skill.e.stony_gaze", &"skill.e.brain_feed",
		&"skill.e.magma_bolt", &"skill.e.frost_lance", &"skill.e.thunderbolt", &"skill.e.necrotic_bolt",
		&"skill.e.holy_flame", &"skill.e.venom_lance", &"skill.e.inferno", &"skill.e.blizzard",
		&"skill.e.arc_lightning", &"skill.e.doom", &"skill.e.master_shot", &"skill.e.great_boulder",
		&"skill.e.hellfire", &"skill.e.annihilating_orb", &"skill.e.glaciate", &"skill.e.lightning_storm",
		&"skill.e.torment", &"skill.e.holy_wrath", &"skill.e.titan_rock", &"skill.e.devastation",
		&"skill.e.tail_spikes", &"skill.e.flame_breath", &"skill.e.frost_breath", &"skill.e.lightning_breath",
		&"skill.e.foul_breath", &"skill.e.acid_breath", &"skill.e.sticky_breath", &"skill.e.dispelling_breath",
		&"skill.e.shadow_breath", &"skill.e.golden_breath", &"skill.e.iron_shards", &"skill.e.quicksilver_breath",
		&"skill.e.holy_breath", &"skill.e.battle_cry", &"skill.e.stone_skin", &"skill.e.divine_heal",
		&"skill.e.summon_drakes", &"skill.e.summon_hell_beast", &"skill.e.summon_demon",
		&"skill.e.summon_greater_demon", &"skill.e.summon_wraiths", &"skill.e.raise_skeletons",
		&"skill.e.call_drowned", &"skill.e.call_fire_elemental", &"skill.e.call_water_elemental",
		&"skill.e.call_air_elemental", &"skill.e.call_earth_elemental", &"skill.e.summon_ugly_thing",
		&"skill.e.summon_shadows", &"skill.e.forge_servitor", &"skill.e.conjure_battlesphere",
		&"skill.e.demonic_horde", &"skill.e.summon_golem", &"enemy.hell_hound", &"enemy.guardian_serpent",
		&"enemy.lava_snake", &"enemy.emperor_scorpion", &"enemy.ghost_moth", &"enemy.moth_of_suppression",
		&"enemy.entropy_weaver", &"enemy.polar_bear", &"enemy.death_yak", &"enemy.hell_hog", &"enemy.lava_worm",
		&"enemy.gigabat", &"enemy.catoblepas", &"enemy.manticore", &"enemy.dire_elephant", &"enemy.demonic_elephant",
		&"enemy.sphinx", &"enemy.orc_warlord", &"enemy.vault_sentinel", &"enemy.hell_knight",
		&"enemy.ironheart_preserver", &"enemy.ironbrand_convoker", &"enemy.vault_warden", &"enemy.hell_wizard",
		&"enemy.death_knight", &"enemy.hellbinder", &"enemy.deep_elf_blademaster", &"enemy.deep_elf_high_priest",
		&"enemy.deep_elf_demonologist", &"enemy.deep_elf_master_archer", &"enemy.deep_elf_death_mage",
		&"enemy.deep_elf_sorcerer", &"enemy.deep_elf_annihilator", &"enemy.hill_giant",
		&"enemy.deep_dwarf_death_knight", &"enemy.ettin", &"enemy.stone_giant", &"enemy.fire_giant",
		&"enemy.frost_giant", &"enemy.juggernaut", &"enemy.titan", &"enemy.rock_troll", &"enemy.deep_troll_shaman",
		&"enemy.deep_troll_earth_mage", &"enemy.iron_troll", &"enemy.moon_troll", &"enemy.guardian_naga",
		&"enemy.greater_naga", &"enemy.merfolk_avatar", &"enemy.tengu_reaver", &"enemy.centaur_warrior",
		&"enemy.yaktaur_captain", &"enemy.minotaur", &"enemy.guardian_mummy", &"enemy.simulacrum_large",
		&"enemy.simulacrum_beast", &"enemy.simulacrum_centaur", &"enemy.simulacrum_naga", &"enemy.spectral_drake",
		&"enemy.spectral_large", &"enemy.spectral_beast", &"enemy.spectral_centaur", &"enemy.spectral_naga",
		&"enemy.spectral_thing", &"enemy.skeleton_centaur", &"enemy.beast_skeleton", &"enemy.skeleton_ugly_thing",
		&"enemy.skeleton_naga", &"enemy.zombie_drake", &"enemy.zombie_octopode", &"enemy.zombie_ugly_thing",
		&"enemy.monk_ghost", &"enemy.rock_troll_ghost", &"enemy.draconian_ghost", &"enemy.demonspawn_ghost",
		&"enemy.shadow_wraith", &"enemy.anubis_guard", &"enemy.vampire", &"enemy.iron_troll_ghost",
		&"enemy.wight_king", &"enemy.curse_skull", &"enemy.revenant", &"enemy.spectral_hydra",
		&"enemy.simulacrum_hydra", &"enemy.silent_spectre", &"enemy.eidolon", &"enemy.zombie_kraken",
		&"enemy.spectral_kraken", &"enemy.simulacrum_kraken", &"enemy.mummy_priest", &"enemy.vampire_mage",
		&"enemy.hydra_skeleton", &"enemy.simulacrum_dragon", &"enemy.vampire_knight", &"enemy.spectral_dragon",
		&"enemy.dragon_skeleton", &"enemy.greater_mummy", &"enemy.profane_servitor", &"enemy.bone_dragon",
		&"enemy.dread_lich", &"enemy.ancient_lich", &"enemy.demonic_plant", &"enemy.treant", &"enemy.death_ooze",
		&"enemy.spectral_whip", &"enemy.spectral_long_blade", &"enemy.spectral_spear", &"enemy.spectral_staff",
		&"enemy.spectral_mace", &"enemy.orb_of_electricity", &"enemy.fire_vortex", &"enemy.spatial_vortex",
		&"enemy.battlesphere", &"enemy.wellspring", &"enemy.air_elemental", &"enemy.fire_elemental",
		&"enemy.water_elemental", &"enemy.earth_elemental", &"enemy.metal_gargoyle", &"enemy.molten_gargoyle",
		&"enemy.orb_of_fire", &"enemy.orb_of_ice", &"enemy.crystal_golem", &"enemy.spellforged_servitor",
		&"enemy.iron_elemental", &"enemy.crystal_guardian", &"enemy.electric_golem", &"enemy.iron_golem",
		&"enemy.orb_guardian", &"enemy.chaos_spawn", &"enemy.neqoxec", &"enemy.very_ugly_thing", &"enemy.hell_beast",
		&"enemy.blue_devil", &"enemy.hellwing", &"enemy.smoke_demon", &"enemy.sixfirhy", &"enemy.iron_devil",
		&"enemy.large_abomination", &"enemy.ice_devil", &"enemy.hellion", &"enemy.dimme", &"enemy.efreet",
		&"enemy.lorocyproca", &"enemy.rakshasa", &"enemy.shadow_demon", &"enemy.green_death", &"enemy.sun_demon",
		&"enemy.tormentor", &"enemy.blue_death", &"enemy.soul_eater", &"enemy.blizzard_demon", &"enemy.hell_sentinel",
		&"enemy.reaper", &"enemy.tentacled_monstrosity", &"enemy.executioner", &"enemy.shadow_fiend", &"enemy.fiend",
		&"enemy.ice_fiend", &"enemy.balrug", &"enemy.pit_fiend", &"enemy.demonspawn", &"enemy.putrid_demonspawn",
		&"enemy.gelid_demonspawn", &"enemy.infernal_demonspawn", &"enemy.torturous_demonspawn",
		&"enemy.monstrous_demonspawn", &"enemy.blood_saint", &"enemy.corrupter", &"enemy.black_sun",
		&"enemy.chaos_champion", &"enemy.warmonger", &"enemy.brown_draconian", &"enemy.young_hydra",
		&"enemy.green_draconian", &"enemy.yellow_draconian", &"enemy.pale_draconian", &"enemy.steam_dragon",
		&"enemy.black_draconian", &"enemy.red_draconian", &"enemy.white_draconian", &"enemy.mottled_draconian",
		&"enemy.death_drake", &"enemy.purple_draconian", &"enemy.two_headed_hydra", &"enemy.swamp_dragon",
		&"enemy.lindwurm", &"enemy.three_headed_hydra", &"enemy.four_headed_hydra", &"enemy.hydrataur",
		&"enemy.mottled_dragon", &"enemy.five_headed_hydra", &"enemy.fire_dragon", &"enemy.storm_dragon",
		&"enemy.shadow_dragon", &"enemy.quicksilver_dragon", &"enemy.iron_dragon", &"enemy.golden_dragon",
		&"enemy.paladin", &"enemy.shedu", &"enemy.centaur_paladin", &"enemy.warrior_angel", &"enemy.angel",
		&"enemy.phoenix", &"enemy.ophan", &"enemy.grand_avatar", &"enemy.daeva", &"enemy.celestial_dragon",
		&"enemy.holy_dragon", &"enemy.eye_of_draining", &"enemy.shining_eye", &"enemy.great_orb_of_eyes",
		&"enemy.eye_of_devastation", &"enemy.glowing_shapeshifter", &"enemy.giant_orange_brain", &"enemy.killer_klown",
		&"enemy.mutant_beast", &"enemy.unseen_horror", &"enemy.ancient_zyme", &"enemy.cigotuvis_monster",
		&"enemy.starcursed_mass", &"enemy.lurking_horror", &"enemy.wretched_star", &"enemy.apocalypse_crab",
		&"enemy.silver_star", &"enemy.tentacled_starspawn", &"enemy.worldbinder", &"enemy.giant_goldfish",
		&"enemy.jellyfish", &"enemy.big_fish", &"enemy.lava_fish", &"enemy.electric_eel", &"enemy.swamp_worm",
		&"enemy.shark", &"enemy.kraken",
		# Step 6 slice 2 (DECISIONS CU66): the named forms (BE phase A3 removed the pet species with the pets).
		&"named.gastronok", &"named.prince_ribbit", &"named.natasha", &"named.nellie", &"named.jormungandr",
		&"named.leshy", &"named.psyche", &"named.ijyb", &"named.robin", &"named.grum", &"named.crazy_yiuf",
		&"named.sonja", &"named.blork", &"named.urug", &"named.nergalle", &"named.saint_roka", &"named.agnes",
		&"named.enchantress", &"named.terence", &"named.jessica", &"named.edmund", &"named.sigmund", &"named.duane",
		&"named.joseph", &"named.eustachio", &"named.erica", &"named.maurice", &"named.harold", &"named.josephine",
		&"named.rupert", &"named.norbert", &"named.norris", &"named.louise", &"named.frances", &"named.francis",
		&"named.frederick", &"named.kirke", &"named.donald", &"named.margery", &"named.maud", &"named.michael",
		&"named.jozef", &"named.ignacio", &"named.fannar", &"named.wiglaf", &"named.jorgrun", &"named.erolcha",
		&"named.polyphemus", &"named.chuck", &"named.antaeus", &"named.iron_giant", &"named.purgy", &"named.snorg",
		&"named.aizul", &"named.vashnia", &"named.lamia", &"named.ilsuiw", &"named.sojobo", &"named.nessos",
		&"named.murray", &"named.jory", &"named.menkaure", &"named.boris", &"named.dissolution", &"named.royal_jelly",
		&"named.roxanne", &"named.mennas", &"named.grinder", &"named.azrael", &"named.giaggostuono", &"named.mara",
		&"named.geryon", &"named.serpent_of_hell", &"named.dispater", &"named.asmodeus", &"named.ereshkigal",
		&"named.mnoleg", &"named.lom_lobon", &"named.cerebov", &"named.gloorx_vloq", &"named.lernaean_hydra",
		&"named.xtahua", &"named.tiamat", &"named.tiamat_black", &"named.tiamat_green", &"named.tiamat_grey",
		&"named.tiamat_mottled", &"named.tiamat_pale", &"named.tiamat_red", &"named.tiamat_white",
		&"named.tiamat_yellow",
	],
	7: [
		&"biome.lair", &"biome.orc", &"biome.elf", &"biome.snake", &"biome.spider", &"biome.hive", &"biome.swamp",
		&"biome.ice", &"biome.volcano", &"biome.crypt", &"biome.tomb", &"biome.vaults", &"biome.temple", &"biome.slime",
		&"biome.shoals", &"biome.depths", &"biome.labyrinth", &"biome.ossuary", &"biome.grove", &"biome.gehenna",
		&"biome.dis", &"biome.cocytus", &"biome.tartarus", &"biome.pandemonium", &"biome.zot", &"biome.abyss",
		&"deco.crumbled_column_1", &"deco.crumbled_column_2", &"deco.crumbled_column_3", &"deco.crumbled_column_4",
		&"deco.crumbled_column_5", &"deco.crumbled_column_6", &"deco.granite_statue", &"deco.statue_ancient_hero",
		&"deco.statue_archer", &"deco.statue_dwarf", &"deco.statue_twins", &"deco.statue_sigmund", &"deco.pedestal",
		&"deco.boulder", &"deco.sarcophagus_open", &"deco.sarcophagus_sealed", &"deco.sarcophagus_pedestal_left",
		&"deco.sarcophagus_pedestal_right", &"deco.statue_wraith", &"deco.statue_ancient_evil", &"deco.spooky_statue",
		&"deco.brick_dark_skeleton", &"deco.brick_dark_eyes", &"deco.mangrove_1", &"deco.mangrove_2", &"deco.mangrove_3",
		&"deco.bush_2", &"deco.bush_3", &"deco.bush_4", &"deco.mold_large_1", &"deco.mold_large_2", &"deco.mold_large_3",
		&"deco.mold_large_4", &"deco.statue_snail", &"deco.snail_statue", &"deco.tree_1_red", &"deco.tree_1_lightred",
		&"deco.tree_1_yellow", &"deco.tree_2_red", &"deco.tree_2_lightred", &"deco.tree_2_yellow",
		&"deco.light_vine_statue", &"deco.dark_vine_statue", &"deco.statue_elephant", &"deco.elephant_statue",
		&"deco.statue_elephant_jade", &"deco.statue_cat", &"deco.statue_centaur", &"deco.statue_tengu",
		&"deco.orcish_idol", &"deco.statue_iron", &"deco.statue_naga", &"deco.statue_mermaid", &"deco.statue_hydra",
		&"deco.statue_dragon", &"deco.statue_princess", &"deco.statue_angel", &"deco.statue_imp",
		&"deco.statue_demonic_bust", &"deco.statue_cerebov", &"deco.statue_orb", &"deco.statue_orb_guardian",
		&"deco.statue_triangle", &"deco.statue_bases", &"deco.statue_base", &"deco.zot_pillar", &"deco.zot_statue",
		&"deco.orange_crystal_statue", &"deco.silver_statue", &"deco.ice_statue", &"deco.block_of_ice",
		&"deco.block_of_ice_2", &"deco.pillar_of_salt", &"deco.obelisk", &"deco.wucad_mu_statue", &"deco.training_dummy",
		&"deco.fire_elementalist_statue", &"deco.ice_elementalist_statue", &"deco.air_elementalist_statue",
		&"deco.earth_elementalist_statue", &"deco.guardian_flame_1", &"deco.guardian_flame_2", &"deco.guardian_flame_3",
		&"deco.guardian_flame_4", &"deco.guardian_asleep_1", &"deco.guardian_asleep_2", &"deco.guardian_asleep_3",
		&"deco.guardian_asleep_4", &"deco.golden_statue", &"deco.machine", &"deco.teleporter_vaults",
		&"deco.teleporter_ice", &"deco.grate", &"deco.dimension_edge", &"deco.disco_ball", &"deco.blue_fountain",
		&"deco.blue_fountain_2", &"deco.sparkling_fountain", &"deco.sparkling_fountain_2", &"deco.blood_fountain",
		&"deco.altar_new", &"deco.misc_altar", &"deco.altar_unknown", &"deco.altar_shining_one", &"deco.shining_one",
		&"deco.altar_zin", &"deco.zin", &"deco.altar_elyvilon", &"deco.altar_okawaru", &"deco.altar_trog",
		&"deco.altar_beogh", &"deco.altar_sif_muna", &"deco.sif_muna", &"deco.altar_vehumet", &"deco.altar_kikubaaqudgha",
		&"deco.altar_yredelemnul", &"deco.yredelemnul", &"deco.altar_fedhas", &"deco.fedhas", &"deco.altar_cheibriados",
		&"deco.cheibriados", &"deco.altar_ashenzari", &"deco.ashenzari", &"deco.altar_lugonu", &"deco.lugonu",
		&"deco.altar_nemelex", &"deco.dithmenos", &"deco.ru",


	],
}
## The tables and the type each row becomes.
const TABLE_TYPES := {
	"elements.tsv": &"ElementDef", "conditions.tsv": &"ConditionDef", "spells.tsv": &"SkillDef",
	"properties.tsv": &"PropertyDef", "items.tsv": &"ItemDef", "enemies.tsv": &"EntityTemplate",
	"named.tsv": &"ChampionNameDef", "biomes.tsv": &"BiomeDef",
	"decorations.tsv": &"EntityTemplate",
}
## items.tsv's builder.
const Items := preload("res://tools/content/tables_items.gd")
## The proposal's §10.3 bands by power: mana, cooldown, single-target damage, area damage (each [min, max]).
## Milestone 22 step 5 (DECISIONS LV22): the mana follows the circle (3-4, 5-6, 7-9, 11-13), and an area spell's base is
## a single-target spell's of its circle (the cast deals GameRules.area_percent of it to each target), so the area
## band is the single one.
const POWER_BANDS := {
	"minor": {"mana": [3, 4], "cooldown": [0, 1], "single": [5.0, 7.0], "area": [5.0, 7.0]},
	"standard": {"mana": [5, 6], "cooldown": [1, 2], "single": [7.0, 10.0], "area": [7.0, 10.0]},
	"major": {"mana": [7, 9], "cooldown": [2, 4], "single": [10.0, 14.0], "area": [10.0, 14.0]},
	"grand": {"mana": [11, 13], "cooldown": [4, 6], "single": [14.0, 18.0], "area": [14.0, 18.0]},
}


func after_each() -> void:
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(SCRATCH)
	super.after_each()


func test_the_check_finds_no_drift() -> void:
	var result := TablesBuild.run(true)
	var errors: PackedStringArray = result["errors"]
	var drifts: PackedStringArray = result["drifts"]
	assert_eq(errors.size(), 0, "problems: %s" % "; ".join(errors))
	assert_eq(drifts.size(), 0, "run build_tables.gd: %s" % "; ".join(drifts))
	assert_true(int(result["rows"]) >= 2, "the tables have rows")


func test_every_row_is_a_loaded_definition_of_its_type() -> void:
	for table: String in TABLE_TYPES:
		var problems := PackedStringArray()
		var rows := Reader.read(table, problems)
		assert_eq(problems.size(), 0, "%s reads cleanly: %s" % [table, "; ".join(problems)])
		for row: Dictionary in rows:
			var id := StringName(Reader.cell(row, "id"))
			var def := DB.get_def(id)
			assert_not_null(def, "%s: %s is in the DB" % [Reader.where(row), id])
			if def == null:
				continue
			assert_eq((def.get_script() as Script).get_global_name(), TABLE_TYPES[table], "%s's type" % id)
			assert_eq(def.display_name, Reader.cell(row, "name"), "%s's name" % id)
			var lines := FileAccess.get_file_as_string(def.resource_path).split("\n")
			assert_true(lines.size() > 1 and lines[1].begins_with("; " + TablesContext.MARK),
				"%s says it is generated" % def.resource_path)


func test_the_ids_of_every_step_stay() -> void:
	var listed := {}
	for table: String in TABLE_TYPES:
		for row: Dictionary in Reader.read(table, PackedStringArray()):
			listed[StringName(Reader.cell(row, "id"))] = true
	for step: int in STEP_IDS:
		for id: StringName in STEP_IDS[step]:
			assert_true(listed.has(id), "step %d's %s is still a table row" % [step, id])
			assert_not_null(DB.get_def(id), "step %d's %s is still content" % [step, id])


func test_the_reader_splits_compound_cells() -> void:
	var parts := Reader.parts("proj:fireball; dmg:8:fire:hits=2 ;cond:cond.burn:2:self;;lunge")
	assert_eq(parts.size(), 4)
	assert_eq(parts[0]["name"], "proj")
	assert_eq(parts[0]["args"], PackedStringArray(["fireball"]))
	assert_eq(parts[1]["args"], PackedStringArray(["8", "fire"]))
	assert_eq(parts[1]["named"], {"hits": "2"})
	assert_eq(parts[2]["args"], PackedStringArray(["cond.burn", "2", "self"]))
	assert_eq(parts[3]["name"], "lunge")
	assert_eq((parts[3]["args"] as PackedStringArray).size(), 0)


func test_the_reader_skips_comments_and_reads_dashes_as_empty() -> void:
	var problems := PackedStringArray()
	var rows := Reader.read("spells.tsv", problems)
	assert_eq(problems.size(), 0)
	var first: Dictionary = rows[0]
	assert_true(int(first["_line"]) > 1, "the comment line is skipped and the header read")
	assert_eq(first["_table"], "spells.tsv")
	var missing := Reader.read("no_such_table.tsv", problems)
	assert_eq(missing.size(), 0)
	assert_eq(problems.size(), 1, "a missing table is a problem")


func test_the_writer_is_deterministic_and_its_files_load() -> void:
	var ctx := TablesContext.new()
	ctx.load_data()
	var row := _spell_row({"id": "skill.test_scratch", "area": "blast:1",
		"effects": "proj:fireball; dmg:8:fire:hits=2; cond:cond.burn:2"})
	var skill := Spells.skill_of(ctx, row)
	assert_eq(ctx.errors.size(), 0, "; ".join(ctx.errors))
	var writer := Writer.new()
	var first := writer.text_of(skill, "a comment")
	var second := Writer.new().text_of(skill, "a comment")
	assert_eq(first, second, "the same resource writes the same text")
	assert_true(first.contains('id="Resource_1"'), "sub-resources are numbered")
	assert_false(first.contains("can_crit"), "a default value is left out")
	assert_true(first.split("\n")[1] == "; a comment", "the comment is the second line")
	var file := FileAccess.open(SCRATCH, FileAccess.WRITE)
	file.store_string(first)
	file.close()
	var loaded := ResourceLoader.load(SCRATCH, "", ResourceLoader.CACHE_MODE_IGNORE) as SkillDef
	assert_not_null(loaded, "the written file loads")
	if loaded == null:
		return
	assert_eq(loaded.id, &"skill.test_scratch")
	assert_eq(loaded.mana_cost, 3)
	assert_eq((loaded.aoe as RadiusAoe).radius, 1)
	assert_eq(loaded.effects.size(), 3)
	var hit := loaded.effects[1] as DealDamageEffect
	assert_eq(hit.base_damage, 8.0)
	assert_eq(hit.hits, 2)
	assert_eq(hit.element, DB.get_def(&"element.fire"), "a definition is referenced by path, not embedded")
	assert_eq((loaded.effects[2] as ApplyConditionEffect).condition, DB.get_def(&"cond.burn"))
	assert_eq(loaded.projectile.resource_path, "res://assets/dcss/effect/flame_1.png")
	assert_eq(Writer.new().text_of(loaded, "a comment"), first, "a loaded file writes back the same text")


func test_a_bad_row_is_refused_with_its_line() -> void:
	var ctx := TablesContext.new()
	ctx.load_data()
	Spells.skill_of(ctx, _spell_row({"effects": "dmg:8:fire; zap:3", "aim": "entity"}))
	assert_true(_mentions(ctx.errors, "unknown effect 'zap'"), "; ".join(ctx.errors))
	assert_true(_mentions(ctx.errors, "spells.tsv:99"), "the problem names its line")
	ctx.errors.clear()
	Spells.skill_of(ctx, _spell_row({"icon": "gui/spells/no_such_icon.png", "effects": "dmg:8:frost"}))
	assert_true(_mentions(ctx.errors, "missing texture"), "; ".join(ctx.errors))
	assert_true(_mentions(ctx.errors, "unknown id element.frost"), "; ".join(ctx.errors))
	ctx.errors.clear()
	Spells.skill_of(ctx, _spell_row({"aim": "sideways"}))
	assert_true(_mentions(ctx.errors, "unknown aim"), "; ".join(ctx.errors))
	ctx.errors.clear()
	Conditions.condition_of(ctx, {"_table": "conditions.tsv", "_line": 7, "id": "cond.test_scratch", "name": "X",
		"icon": "gui/spells/components/hand_1.png", "color": "1, 0.5", "stacks": "two", "decay": "turn",
		"effects": "stat:luck:1"})
	assert_true(_mentions(ctx.errors, "bad colour"), "; ".join(ctx.errors))
	assert_true(_mentions(ctx.errors, "not a whole number"), "; ".join(ctx.errors))
	assert_true(_mentions(ctx.errors, "unknown id stat.luck"), "; ".join(ctx.errors))


func test_hand_owned_files_and_shared_icons_are_refused() -> void:
	var ctx := TablesContext.new()
	ctx.load_data()
	var fireball := Spells.skill_of(ctx, _spell_row({"id": "skill.fireball"}))
	ctx.add(fireball, "skills", "spells.tsv", "spells.tsv:99")
	assert_true(_mentions(ctx.errors, "hand-owned"), "; ".join(ctx.errors))
	ctx.errors.clear()
	# A full res:// path names art outside DCSS: the hero skills' School Plate icons (DECISIONS SI4).
	var copy := Spells.skill_of(ctx, _spell_row({"id": "skill.test_scratch",
		"icon": "res://assets/icons/skills/skill_fireball.png"}))
	ctx.add(copy, "skills", "spells.tsv", "spells.tsv:99")
	assert_true(_mentions(ctx.errors, "is already skill.fireball's"), "; ".join(ctx.errors))
	ctx.errors.clear()
	var twice := Spells.skill_of(ctx, _spell_row({"id": "skill.test_twice"}))
	ctx.add(twice, "skills", "spells.tsv", "spells.tsv:99")
	ctx.add(twice, "skills", "spells.tsv", "spells.tsv:100")
	assert_true(_mentions(ctx.errors, "duplicate id skill.test_twice"), "; ".join(ctx.errors))


func test_spells_keep_their_power_bands() -> void:
	for row: Dictionary in Reader.read("spells.tsv", PackedStringArray()):
		var power := Reader.cell(row, "power")
		if power.is_empty():
			continue
		assert_true(POWER_BANDS.has(power), "%s: unknown power %s" % [Reader.where(row), power])
		if not POWER_BANDS.has(power):
			continue
		var band: Dictionary = POWER_BANDS[power]
		var skill := DB.skill(StringName(Reader.cell(row, "id")))
		if skill == null:
			continue
		_assert_within(skill.mana_cost, band["mana"], "%s's mana" % skill.id)
		_assert_within(skill.cooldown_turns, band["cooldown"], "%s's cooldown" % skill.id)
		for effect: SkillEffect in skill.effects:
			if effect is DealDamageEffect and (effect as DealDamageEffect).percent_of_health <= 0.0:
				var area := skill.aoe != null and not skill.aoe.describe().is_empty()
				_assert_within((effect as DealDamageEffect).base_damage, band["area" if area else "single"],
					"%s's damage" % skill.id)
				break


func test_conditions_have_icons_badges_and_colours() -> void:
	for row: Dictionary in Reader.read("conditions.tsv", PackedStringArray()):
		var condition := DB.get_def(StringName(Reader.cell(row, "id"))) as ConditionDef
		assert_not_null(condition)
		if condition == null:
			continue
		assert_not_null(condition.icon, "%s's icon" % condition.id)
		# BE phase B2: BE's conditions wear BE's badge art (GDD §17), drawn by the world view (C2), not a DCSS tile.
		if BeContent.is_be(condition):
			continue
		assert_not_null(condition.badge, "%s's world badge (ARCHITECTURE §35.9)" % condition.id)
		assert_ne(condition.color, Color.WHITE, "%s's colour" % condition.id)


## ARCHITECTURE §35.9: every property row has five tier values, a known category and its own glyph; a passive
## property's template is a file of its own (never embedded), generated from the same row, with amount 0.
func test_properties_have_tiers_categories_glyphs_and_templates() -> void:
	var glyphs := {}
	for row: Dictionary in Reader.read("properties.tsv", PackedStringArray()):
		var prop := DB.get_def(StringName(Reader.cell(row, "id"))) as PropertyDef
		assert_not_null(prop)
		if prop == null:
			continue
		assert_eq(prop.values.size(), PropertyDef.TIERS, "%s's tiers" % prop.id)
		assert_false(prop.categories.is_empty(), "%s rolls on something" % prop.id)
		assert_not_null(prop.icon, "%s's glyph" % prop.id)
		if prop.icon != null:
			assert_false(glyphs.has(prop.icon.resource_path), "%s's glyph is its own" % prop.id)
			glyphs[prop.icon.resource_path] = true
		if prop.effect != PropertyDef.Effect.PASSIVE:
			continue
		assert_not_null(prop.passive, "%s's template" % prop.id)
		if prop.passive == null:
			continue
		var expected := "res://data/passives/passive_%s.tres" % String(prop.id).trim_prefix("prop.")
		assert_eq(prop.passive.resource_path, expected, "%s's template file" % prop.id)
		assert_eq(DB.get_def(prop.passive.id), prop.passive, "the template is content of its own")


## CU13, CU16, CU25: every type's stats lie in its power band at each rarity (slots.tsv against bands.tsv); every
## base takes its type's word, slot, Market category and skills, grants its type's stats at its rarity plus its make's
## twist and its own, and has a value in its rarity's band, placed by its power when its row leaves it empty.
func test_item_bases_follow_their_types_makes_and_bands() -> void:
	var ctx := TablesContext.new()
	ctx.load_data()
	var setup := Items.read_setup(ctx)
	assert_eq(ctx.errors.size(), 0, "; ".join(ctx.errors))
	var bands: Dictionary = setup["bands"]
	var types: Dictionary = setup["types"]
	for key: String in types:
		var band_key := String(types[key]["band"])
		if not bands.has(band_key) or bands[band_key]["stat"] == null:
			continue
		# Milestone 17 step 2 (AT16): a band weighs its stats (the chest and armor bands count a point of Armor as 2
		# Max Health), so a piece that gained Armor lost Max Health and stays in its band.
		var weights: Array = bands[band_key]["weights"]
		for rarity: int in 5:
			var span: Vector2 = (bands[band_key]["ranges"] as Array)[rarity]
			var measured := 0.0
			for part: Dictionary in (types[key]["stats"] as Array)[rarity]:
				for pair: Array in weights:
					measured += float(part["value"]) * float(pair[1]) if part["stat"] == pair[0] else 0.0
			assert_true(measured >= span.x and measured <= span.y, "%s's %s at rarity %d: %s outside %s" % [key,
				band_key, rarity, measured, span])
	var values: Array = bands["value"]["ranges"]
	var rows := Reader.read("items.tsv", PackedStringArray())
	assert_true(rows.size() >= 201, "step 3's weapons at least")
	for row: Dictionary in rows:
		var item := DB.item(StringName(Reader.cell(row, "id")))
		assert_not_null(item, Reader.where(row))
		if item == null:
			continue
		var type: Dictionary = types[Reader.cell(row, "type")]
		var equip := item.equippable()
		assert_eq(item.type_name, type["word"], "%s's type word" % item.id)
		assert_eq(int(item.category), int(type["category"]), "%s's Market category" % item.id)
		if not String(type["use"]).is_empty():
			# CU57: an item that is not worn; its use is checked by its slice's test, its value here.
			assert_null(equip, "%s is not worn" % item.id)
			if item.category != Enums.ItemCategory.SUPPLY:
				_assert_value_placed(item, row, type, bands)
			continue
		assert_eq(int(equip.category), int(type["slot"]), "%s's slot" % item.id)
		for skill: SkillDef in type["skills"]:
			assert_true(equip.granted_skills.any(func(s: SkillDef) -> bool: return s.id == skill.id),
				"%s grants %s" % [item.id, skill.id])
		var expected := {}
		var parts: Array[Dictionary] = []
		parts.append_array((type["stats"] as Array)[int(item.rarity)])
		if not Reader.cell(row, "make").is_empty():
			parts.append_array(setup["makes"][Reader.cell(row, "make")])
		parts.append_array(Items.stats_of(ctx, Reader.cell(row, "stats"), Reader.where(row)))
		# Milestone 22 step 4 (DECISIONS LV16, LV19): a striking weapon's Attack and an armor piece's Max Health are
		# their Basic numbers (ItemQuality at Basic: the weight's and the rarity's factors), the make's and the row's on
		# top; the value is still placed by the type's rarity cells.
		var cells := parts.duplicate()
		parts = Items.basic_parts(parts, type, int(item.rarity), setup["gear"])
		for part: Dictionary in parts:
			if int(part["mode"]) != Enums.StatModType.FLAT:
				continue
			var stat_id := (part["stat"] as StatDef).id
			expected[stat_id] = float(expected.get(stat_id, 0.0)) + float(part["value"])
		for stat_id: StringName in expected:
			assert_eq(_flat(item, stat_id), float(expected[stat_id]), "%s's %s" % [item.id, stat_id])
		var probe := ItemDef.new()
		probe.rarity = item.rarity
		var probe_facet := EquippableFacet.new()
		probe_facet.category = equip.category
		probe_facet.granted_stats = Items._grants(cells)
		probe.facets.assign([probe_facet])
		_assert_value_placed(item, row, type, bands, probe)
	assert_true(values.size() == 5, "a value band per rarity")


## CU57: the arcana. A tome teaches one hero spell, its rarity by the spell's power (Minor Common, Standard Uncommon,
## Major Rare, Grand Epic); a wand casts its spell for the spell's own mana and is never used up; a curio casts for
## four to eight; a staff is an either-hand weapon granting its spell and Intellect; a rod an off-hand focus granting
## its spell and Max Mana. No two tomes teach the same spell.
func test_arcana_teach_cast_and_grant_their_spells() -> void:
	var rarity_of_power := {"minor": Enums.Rarity.COMMON, "standard": Enums.Rarity.UNCOMMON,
		"major": Enums.Rarity.RARE, "grand": Enums.Rarity.EPIC}
	var powers := {}
	for row: Dictionary in Reader.read("spells.tsv", PackedStringArray()):
		powers[StringName(Reader.cell(row, "id"))] = Reader.cell(row, "power")
	var counts := {"tome": 0, "wand": 0, "curio": 0, "magic_staff": 0, "rod": 0}
	var taught := {}
	for row: Dictionary in Reader.read("items.tsv", PackedStringArray()):
		var type := Reader.cell(row, "type")
		if not counts.has(type) or Reader.cell(row, "rarity") == "legendary":
			continue
		counts[type] = int(counts[type]) + 1
		var item := DB.item(StringName(Reader.cell(row, "id")))
		var spell := DB.skill(StringName(Reader.cell(row, "skill")))
		assert_not_null(spell, "%s's spell" % item.id)
		match type:
			"tome":
				var teaches := item.facet(TeachesSkillFacet) as TeachesSkillFacet
				assert_eq(teaches.skill, spell, "%s teaches its spell" % item.id)
				assert_false(taught.has(spell.id), "%s: %s is taught twice" % [item.id, spell.id])
				taught[spell.id] = true
				assert_eq(ItemUse.kind_of(item), Enums.ItemUseKind.LEARN, "%s is read to learn" % item.id)
				var power := String(powers.get(spell.id, ""))
				if not power.is_empty():
					assert_eq(int(item.rarity), int(rarity_of_power[power]), "%s's rarity follows %s" % [item.id,
						power])
			"wand", "curio":
				var usable := item.facet(UsableFacet) as UsableFacet
				assert_eq(usable.use_skill, spell, "%s casts its spell" % item.id)
				assert_false(usable.consume_on_use, "%s is never used up" % item.id)
				assert_eq(ItemUse.verb(item), "Apply", "%s is applied" % item.id)
				var cost := ItemUse.mana_cost_of(item)
				if type == "wand":
					assert_eq(cost, spell.mana_cost, "%s costs its spell's mana" % item.id)
				else:
					_assert_within(cost, [4, 8], "%s's mana" % item.id)
			"magic_staff":
				var staff := item.equippable()
				assert_eq(staff.category, Enums.SlotCategory.EITHER_HAND, "%s goes in either hand" % item.id)
				assert_eq(item.category, Enums.ItemCategory.WEAPON, "%s is a weapon, as the Fire Staff" % item.id)
				assert_true(staff.granted_skills.has(spell), "%s grants its spell" % item.id)
				assert_true(_flat(item, &"stat.int") >= 1.0, "%s grants Intellect" % item.id)
			"rod":
				var rod := item.equippable()
				assert_eq(rod.category, Enums.SlotCategory.OFF_HAND, "%s is an off-hand focus" % item.id)
				assert_eq(item.category, Enums.ItemCategory.ARCANA, "%s is arcana" % item.id)
				assert_true(rod.granted_skills.has(spell), "%s grants its spell" % item.id)
				assert_true(_flat(item, &"stat.maxmana") >= 3.0, "%s grants Max Mana" % item.id)
				assert_true(item.doll_texture.resource_path.contains("/hand_left/misc/"), "%s's layer" % item.id)
	assert_eq(counts, {"tome": 33, "wand": 13, "curio": 17, "magic_staff": 9, "rod": 11}, "the arcana by kind")


## Reading a new tome teaches its spell and uses it up; applying a curio casts its spell for the curio's mana, not the
## spell's, and keeps it; wearing a rod grants its spell until it is taken off.
func test_a_tome_a_curio_and_a_rod_work_in_a_run() -> void:
	var fx := RunFixture.make()
	var hero := fx.run.player
	# Milestone 22 step 5 (DECISIONS LV21): the tome needs circle 1's Intellect 8 and the crystal ball, a curio cast as a
	# wand is, Magic Mapping's circle 2 (Intellect 15): the kit hero gets them as points.
	hero.stats.stat(DB.config.stat_intellect).base_value = 15.0
	var tome := DB.item(&"it.tome_of_freeze")
	var freeze := DB.skill(&"skill.freeze")
	hero.inventory.add(tome, 1)
	var used := fx.submit(UseItemAction.new(fx.bag_stack(tome.id).uid))
	assert_true(used.accepted, "the tome is read: %s" % used.reason)
	assert_true(hero.skills.knows(freeze), "Freeze is learned")
	assert_eq(hero.inventory.count_of(tome), 0, "the tome is used up")
	var orb := DB.item(&"it.crystal_ball_of_seeing")
	hero.inventory.add(orb, 1)
	hero.stats.mana.set_current(18.0)  # under the kit hero's 19 (Intellect gives 1 a point since milestone 17 step 4)
	used = fx.submit(UseItemAction.new(fx.bag_stack(orb.id).uid))
	assert_true(used.accepted, "the crystal ball is applied: %s" % used.reason)
	# Its own 6 mana, not Magic Mapping's (a round's regeneration may add one back).
	assert_true(hero.stats.mana.current >= 12.0 and hero.stats.mana.current <= 13.0, str(hero.stats.mana.current))
	assert_eq(hero.inventory.count_of(orb), 1, "a curio is never used up")
	var rod := DB.item(&"it.rod_of_flame")
	var brand := DB.skill(&"skill.fire_brand")
	hero.equipment.equip(rod)
	assert_true(hero.skills.is_available(brand), "the rod grants Fire Brand while worn")
	hero.equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	assert_false(hero.skills.is_available(brand), "and no longer once taken off")
	hero = null
	fx.dispose()


## CU59: the consumables and valuables. Supplies stay cheap whatever their rarity (potions 10 to 40, scrolls 15 to
## 30, food 2 to 8, throwing stacks 2 to 12) and stack; a potion is drunk, a scroll read (a hero spell), food eaten (a
## pure heal of 3 to 15), a throwing stack thrown at a target with its own missile; a valuable only sells.
func test_consumables_and_valuables_are_used_as_their_kind() -> void:
	var supply_values := {"potion": [10, 40], "scroll": [15, 30], "food": [2, 8], "throw": [2, 12]}
	var verbs := {"potion": "Drink", "scroll": "Read", "food": "Eat", "throw": "Throw"}
	var stacks := {"potion": 5, "scroll": 5, "food": 9, "throw": 10, "valuable": 99}
	var setup := Items.read_setup(TablesContext.new())
	var counts := {"potion": 0, "scroll": 0, "food": 0, "throw": 0, "valuable": 0}
	for row: Dictionary in Reader.read("items.tsv", PackedStringArray()):
		var type: Dictionary = setup["types"].get(Reader.cell(row, "type"), {})
		var use := String(type.get("use", ""))
		if not counts.has(use):
			continue
		counts[use] = int(counts[use]) + 1
		var item := DB.item(StringName(Reader.cell(row, "id")))
		var stack := item.facet(StackableFacet) as StackableFacet
		assert_not_null(stack, "%s stacks" % item.id)
		if use == "throw":
			assert_true(stack.max_stack >= 5, "%s stacks" % item.id)
		else:
			assert_eq(stack.max_stack, int(stacks[use]), "%s's stack" % item.id)
		if use == "valuable":
			assert_eq(item.category, Enums.ItemCategory.VALUABLE, "%s is a valuable" % item.id)
			assert_eq(ItemUse.kind_of(item), Enums.ItemUseKind.NONE, "%s is never used" % item.id)
			continue
		assert_eq(item.category, Enums.ItemCategory.SUPPLY, "%s is a supply" % item.id)
		_assert_within(item.value, supply_values[use], "%s's value" % item.id)
		assert_eq(ItemUse.verb(item), verbs[use], "%s's verb" % item.id)
		var spell := ItemUse.use_skill_of(item)
		assert_true((item.facet(UsableFacet) as UsableFacet).consume_on_use, "%s is used up" % item.id)
		match use:
			"food":
				assert_true(ItemUse.is_food(item), "%s is food" % item.id)
				_assert_within(ItemUse.heal_amount(spell), [3, 15], "%s's heal" % item.id)
			"scroll":
				assert_false(spell.school.is_empty(), "%s casts a hero spell" % item.id)
			"throw":
				assert_eq(ItemUse.kind_of(item), Enums.ItemUseKind.CAST_AIMED, "%s is aimed" % item.id)
				assert_eq(spell.projectile, item.icon, "%s flies as itself" % item.id)
				assert_true(ProjectileFx.faces_north_east(spell.projectile), "turned (CU54)")
			"potion":
				assert_eq(ItemUse.kind_of(item), Enums.ItemUseKind.CAST_SELF, "%s is drunk" % item.id)
	# DECISIONS UL20 (2026-11-14): the Jewelled Box became a box (a "box" type of its own), so 27 valuables.
	assert_eq(counts, {"potion": 19, "scroll": 7, "food": 25, "throw": 10, "valuable": 27}, "the supplies by kind")
	assert_true(" · ".join(ItemUse.describe_item(DB.item(&"it.tomahawk"))).contains("uses up the tomahawk"),
		str(ItemUse.describe_item(DB.item(&"it.tomahawk"))))


## A Potion of Might is drunk (Might, used up, "You drink"), a tomahawk thrown at a monster hurts it and leaves one
## fewer, an apple eaten heals.
func test_a_potion_a_tomahawk_and_an_apple_work_in_a_run() -> void:
	var fx := RunFixture.make()
	fx.arena(["#########", "#.......#", "#.......#", "#########"] as Array[String], Vector2i(1, 1))
	var hero := fx.run.player
	var might := DB.get_def(&"cond.might") as ConditionDef
	var potion := DB.item(&"it.potion_of_might")
	hero.inventory.add(potion, 2)
	var used := fx.submit(UseItemAction.new(fx.bag_stack(potion.id).uid))
	assert_true(used.accepted, used.reason)
	assert_true(hero.conditions.stacks_of(might) > 0, "Might is on")
	assert_eq(hero.inventory.count_of(potion), 1, "one potion drunk")
	assert_true(Array(RunFixture.log_lines(fx.last_batch())).has("You drink the Potion of Might."),
		str(RunFixture.log_lines(fx.last_batch())))
	var ogre := fx.spawn(&"enemy.ogre2", Vector2i(4, 1))
	var tomahawk := DB.item(&"it.tomahawk")
	hero.inventory.add(tomahawk, 3)
	var before := ogre.stats.hp.current
	var plan := CastPlan.new()
	plan.skill = DB.skill(&"skill.throw_tomahawk")
	plan.selections.append(TargetSelection.make(ogre.cell, PackedInt32Array([ogre.id])))
	used = fx.submit(UseItemAction.new(fx.bag_stack(tomahawk.id).uid, plan))
	assert_true(used.accepted, used.reason)
	assert_true(ogre.stats.hp.current < before, "the tomahawk hits")
	assert_eq(hero.inventory.count_of(tomahawk), 2, "one thrown")
	var apple := DB.item(&"it.apple")
	hero.inventory.add(apple, 1)
	hero.stats.hp.set_current(hero.stats.hp.maximum() - 10.0)
	var hp := hero.stats.hp.current
	used = fx.submit(UseItemAction.new(fx.bag_stack(apple.id).uid))
	assert_true(used.accepted, used.reason)
	assert_true(hero.stats.hp.current >= hp + 4.0 - 0.001, "the apple heals 4")
	hero = null
	ogre = null
	fx.dispose()


## CU15, CU60: every artefact drawing is a Legendary base (61 weapons, 33 armor pieces, 12 jewels, 7 manuals) with a
## special of its own (a passive, a stat no level gives since milestone 17, or the spell it grants or teaches) and a
## value about 500; a manual teaches a spell no other tome teaches. With them, every hero spell can be learned or cast
## from an item that is not used up (CU14).
func test_legendaries_and_every_hero_spell_has_an_item() -> void:
	var kinds := {Enums.ItemCategory.WEAPON: 0, Enums.ItemCategory.ARMOR: 0, Enums.ItemCategory.JEWELLERY: 0,
		Enums.ItemCategory.ARCANA: 0}
	var reached := {}
	for row: Dictionary in Reader.read("items.tsv", PackedStringArray()):
		var item := DB.item(StringName(Reader.cell(row, "id")))
		var spell := ItemUse.use_skill_of(item)
		var teaches := item.facet(TeachesSkillFacet) as TeachesSkillFacet
		if teaches != null:
			spell = teaches.skill
		if spell != null and (teaches != null or not ItemUse.consumes(item)):
			reached[spell.id] = true
		if item.equippable() != null:
			for granted: SkillDef in item.equippable().granted_skills:
				reached[granted.id] = true
		if item.rarity != Enums.Rarity.LEGENDARY:
			continue
		kinds[item.category] = int(kinds[item.category]) + 1
		assert_true(item.icon.resource_path.contains("/artefact/"), "%s wears an artefact drawing" % item.id)
		_assert_within(item.value, [480, 520], "%s's value" % item.id)
		var special := teaches != null or not Reader.cell(row, "skill").is_empty()
		if item.equippable() != null:
			special = special or not item.equippable().granted_passives.is_empty()
			# Milestone 17 step 2 (AT16): a regen passive became Health Regen, a stat no level gives (AT5).
			for grant: StatGrant in item.equippable().stat_grants():
				special = special or (EquippableFacet.NAME_FIRST_STATS.has(grant.stat.id)
					and not grant.stat.id in [&"stat.wil", &"stat.vit"])
		assert_true(special, "%s has a special" % item.id)
	assert_eq(kinds, {Enums.ItemCategory.WEAPON: 61, Enums.ItemCategory.ARMOR: 33, Enums.ItemCategory.JEWELLERY: 12,
		Enums.ItemCategory.ARCANA: 7}, "the legendaries by category")
	for row: Dictionary in Reader.read("spells.tsv", PackedStringArray()):
		if Reader.cell(row, "school").is_empty():
			continue
		assert_true(reached.has(StringName(Reader.cell(row, "id"))), "%s has an item" % Reader.cell(row, "id"))


## CU60: a chest's own loot weights replace the run's (and only when the run has weights); a champion's hoard draws
## from the floor's gear and then the hoard chest's Legendary gear.
func test_a_chest_may_roll_its_own_weights_and_a_champion_the_hoards_legendaries() -> void:
	var fx := RunFixture.make()
	var run := fx.run
	var plain := EntityTemplate.new()
	var own := EntityTemplate.new()
	own.loot_weights = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 1.0])
	assert_eq(Spawner.chest_weights(run, plain), run.game.rules.rarity_weights, "the run's by default")
	assert_eq(Spawner.chest_weights(run, own), own.loot_weights, "the chest's own")
	assert_eq(Spawner.chest_weights(null, own), PackedFloat64Array(), "no run, no weights: the uniform roll")
	var dfloor := run.current_floor
	# BE phase A3: the floor's chest gear (DD's altar pool, EncounterRoll.altar_pool) moved to ChampionRoll.chest_gear.
	var chest_gear := ChampionRoll.chest_gear(dfloor)
	assert_true(chest_gear.size() > 10, "the chest pool's gear")
	for def: ItemDef in chest_gear:
		assert_true(SmithRules.is_gear(def), "%s is gear" % def.id)
	var pool := ChampionRoll.reward_pool(run, dfloor)
	assert_eq(pool.slice(0, chest_gear.size()), chest_gear, "the floor's gear first")
	var legends := pool.slice(chest_gear.size())
	assert_false(legends.is_empty(), "then the hoard's legendaries (slice 4's pools)")
	for def: ItemDef in legends:
		assert_true(def.rarity == Enums.Rarity.LEGENDARY and SmithRules.is_gear(def), "%s: Legendary gear" % def.id)
	assert_false(legends.has(DB.item(&"it.codex_of_agony")), "a manual is not gear")
	var config := run.config.duplicate() as DungeonRunConfig
	var hoard := EntityTemplate.new()
	var legend := DB.item(&"it.singing_sword")
	var pools: Array[ItemDef] = [DB.item(&"it.knife"), legend, DB.item(&"it.codex_of_agony")]
	hoard.loot_pool = pools
	config.hoard_template = hoard
	run.config = config
	var after := ChampionRoll.reward_pool(run, dfloor)
	assert_eq(after.size(), chest_gear.size() + 1, "only the Legendary gear joins, not the manual nor the knife")
	assert_eq(after[after.size() - 1], legend, "after the floor's gear")
	fx.dispose()


## CU17, CU61: every base of the tables joins its pools after the port's entries, in table order: the loose chest
## every base but the legendaries, the hoard every Uncommon and better one (the legendaries too), the Market's goods the
## weapons, armor, jewels and arcana but the legendaries. The values check: every generated entry of the three pools
## lies in its band (a supply in its kind's, anything else in its rarity's), so the Market's prices stay in MK2's.
func test_the_pools_hold_every_base_by_its_rarity_and_their_values_lie_in_their_bands() -> void:
	var chest := (DB.get_def(&"prop.chest") as EntityTemplate).loot_pool
	var hoard := (DB.get_def(&"prop.hoard") as EntityTemplate).loot_pool
	var goods := DB.config.market.goods_pool
	var rarity_bands := [[14, 24], [42, 70], [100, 130], [240, 250], [480, 520]]
	var supply_bands := {"Potion": [10, 40], "Scroll": [15, 30], "Food": [2, 8]}
	var rows: Array[ItemDef] = []
	for row: Dictionary in Reader.read("items.tsv", PackedStringArray()):
		rows.append(DB.item(StringName(Reader.cell(row, "id"))))
	for pool: Array[ItemDef] in [chest, hoard, goods]:
		var at := -1
		for item: ItemDef in rows:
			var index := pool.find(item)
			if index < 0:
				continue
			assert_true(index > at, "%s keeps table order" % item.id)
			at = index
	for item: ItemDef in rows:
		var legendary := item.rarity == Enums.Rarity.LEGENDARY
		assert_eq(chest.has(item), not legendary, "%s in the chest" % item.id)
		assert_eq(hoard.has(item), item.rarity >= Enums.Rarity.UNCOMMON, "%s in the hoard" % item.id)
		var good := not legendary and item.category in [Enums.ItemCategory.WEAPON, Enums.ItemCategory.ARMOR,
			Enums.ItemCategory.JEWELLERY, Enums.ItemCategory.ARCANA]
		assert_eq(goods.has(item), good, "%s on the Market" % item.id)
		var band: Array = rarity_bands[int(item.rarity)]
		if item.category == Enums.ItemCategory.SUPPLY:
			band = supply_bands.get(item.type_name, [2, 12])
		_assert_within(item.value, band, "%s's value" % item.id)
	assert_eq(chest.slice(0, 36).filter(func(d: ItemDef) -> bool: return rows.has(d)).size(), 0,
		"the port's 36 entries come first")


func _assert_value_placed(item: ItemDef, row: Dictionary, type: Dictionary, bands: Dictionary,
		measured: ItemDef = null) -> void:
	var span: Vector2 = (bands["value"]["ranges"] as Array)[int(item.rarity)]
	assert_true(item.value >= span.x and item.value <= span.y, "%s's value %d outside %s" % [item.id, item.value,
		span])
	if Reader.cell(row, "value").is_empty():
		var by := measured if measured != null else item
		assert_eq(item.value, Items.value_of(by, type, bands), "%s's value is placed by its power" % item.id)


## CU13: the makes' twists (orcish +1 Attack -1 Dexterity, elven +1 Dexterity, dwarven +2 Max Health) and a two-handed
## type's Strength, on whole bases.
func test_makes_and_two_handers_add_their_twist() -> void:
	# Milestone 22 step 4 (DECISIONS LV16, LV19): the Attack is the Basic number by weight and rarity (light Common 2,
	# Uncommon 3; medium 3; heavy and two-handed 4), the orcish make's +1 on top.
	_assert_flats(&"it.orcish_dagger", {&"stat.attack": 3.0, &"stat.dex": -1.0})
	_assert_flats(&"it.elven_dagger", {&"stat.attack": 3.0, &"stat.dex": 1.0})
	_assert_flats(&"it.dwarven_short_sword", {&"stat.attack": 3.0, &"stat.maxhp": 2.0})
	_assert_flats(&"it.quick_blade", {&"stat.attack": 3.0, &"stat.dex": 2.0})
	_assert_flats(&"it.greatsword", {&"stat.attack": 4.0, &"stat.str": 1.0})
	_assert_flats(&"it.masterwork_greatsword", {&"stat.attack": 4.0, &"stat.str": 2.0})
	assert_eq(DB.item(&"it.greatsword").equippable().category, Enums.SlotCategory.TWO_HANDED)
	assert_eq(DB.item(&"it.steel_battle_axe").equippable().category, Enums.SlotCategory.MAIN_HAND,
		"the battle axes stay one-handed, as the port's Battle Axe (CU53)")
	var orcish := DB.item(&"it.orcish_dagger")
	assert_eq(orcish.value, 19, "Common, power 2 of the band 1 to 3: halfway from 14 to 24")
	assert_eq(DB.item(&"it.greatsword").value, 21, "two-handed: power 3 x 0.8 = 2.4, so 70% of the way")


## CU13, CU54: launchers shoot their kind's shot (no bump attack: the basic stays Fists); each shot is a free, aimed
## missile of its own sprite.
func test_launchers_shoot_their_kind_of_shot() -> void:
	var shots := {
		&"it.hunting_bow": &"skill.shoot", &"it.fine_long_bow": &"skill.shootlong", &"it.crossbow": &"skill.bolt_shot",
		&"it.hand_crossbow": &"skill.bolt_shot", &"it.sling": &"skill.sling_shot", &"it.greatsling": &"skill.sling_shot",
		&"it.blowgun": &"skill.needle_shot",
	}
	for id: StringName in shots:
		var equip := DB.item(id).equippable()
		assert_null(equip.basic_skill(), "%s grants no bump attack" % id)
		var active := equip.active_skills()
		assert_eq(active.size(), 1, "%s grants one shot" % id)
		if active.size() == 1:
			assert_eq(active[0].id, shots[id], "%s's shot" % id)
	for shot_id: StringName in [&"skill.bolt_shot", &"skill.sling_shot", &"skill.needle_shot"]:
		var shot := DB.skill(shot_id)
		assert_false(shot.is_basic, "%s is not a bump attack" % shot_id)
		assert_eq(shot.mana_cost, 0, "%s is free" % shot_id)
		assert_eq(shot.cooldown_turns, 0, "%s has no cooldown" % shot_id)
		assert_true(shot.effects[0] is ProjectileTravelEffect, "%s flies" % shot_id)
		assert_not_null(shot.projectile, "%s's missile" % shot_id)
	assert_eq(DB.item(&"it.hand_crossbow").equippable().category, Enums.SlotCategory.MAIN_HAND)
	assert_eq(DB.item(&"it.crossbow").equippable().category, Enums.SlotCategory.TWO_HANDED)
	assert_true(ProjectileFx.faces_north_east(DB.skill(&"skill.needle_shot").projectile),
		"the needle is an item drawing, turned by ProjectileFx")


## A base's own passive is a definition of its own (never embedded), named and described after its item.
func test_branded_bases_carry_their_passive_as_a_file() -> void:
	var blade := DB.item(&"it.blessed_blade")
	var passives := blade.equippable().passives()
	assert_eq(passives.size(), 1)
	if passives.is_empty():
		return
	var brand := passives[0] as BrandPassive
	assert_not_null(brand)
	if brand == null:
		return
	assert_eq(brand.resource_path, "res://data/passives/passive_it_blessed_blade.tres")
	assert_eq(brand.element, DB.get_def(&"element.holy"))
	assert_eq(brand.amount, 2)
	assert_eq(brand.display_name, "Blessed Blade")
	assert_eq(brand.line(), "Hits %s +2 Holy" % CombatText.brand_verb(brand.element))


## CU55: armor by slot (the left hand, the head, the chest, the cape, the hands, the feet), robes and wizard hats
## measured by Intellect, and a worn dragon armor resisting its dragon's elements until it is taken off.
func test_armor_bases_fill_every_slot_and_dragon_armor_resists() -> void:
	var slots := {
		&"it.buckler": Enums.SlotCategory.OFF_HAND, &"it.dark_knights_shield": Enums.SlotCategory.OFF_HAND,
		&"it.cornuthaum": Enums.SlotCategory.HEAD, &"it.golden_helm": Enums.SlotCategory.HEAD,
		&"it.silk_robe": Enums.SlotCategory.CHEST, &"it.gold_dragon_armor": Enums.SlotCategory.CHEST,
		&"it.velvet_cloak": Enums.SlotCategory.CAPE, &"it.masterwork_gauntlets": Enums.SlotCategory.GLOVES,
		&"it.iron_greaves": Enums.SlotCategory.BOOTS,
	}
	for id: StringName in slots:
		assert_eq(DB.item(id).equippable().category, slots[id], "%s's slot" % id)
		assert_eq(DB.item(id).category, Enums.ItemCategory.ARMOR, "%s is armor to the Market" % id)
	_assert_flats(&"it.silk_robe", {&"stat.maxhp": 5.0, &"stat.int": 2.0, &"stat.maxmana": 5.0})
	# Milestone 17 step 2 (AT16): Armor by weight paid for in Max Health, Evasion instead of the Dexterity point (a
	# penalty on heavy armor), Health Regen instead of the regen passives.
	_assert_flats(&"it.orcish_plate_armor", {&"stat.maxhp": 8.0, &"stat.armor": 3.0, &"stat.evasion": -0.03,
		&"stat.dex": -1.0, &"stat.attack": 1.0})
	_assert_flats(&"it.dwarven_buckler", {&"stat.maxhp": 4.0, &"stat.armor": 1.0, &"stat.evasion": 0.03,
		&"stat.dex": 0.0})
	_assert_flats(&"it.silk_robe", {&"stat.spell_power": 1.0, &"stat.mana_regen": 1.0, &"stat.armor": 0.0})
	assert_true(DB.item(&"it.troll_hide").equippable().passives().is_empty(), "no regen passive any more")
	_assert_flats(&"it.troll_hide", {&"stat.hp_regen": 1.25, &"stat.armor": 1.0})
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	var fire := DB.get_def(&"element.fire") as ElementDef
	var cold := DB.get_def(&"element.cold") as ElementDef
	var holy := DB.get_def(&"element.holy") as ElementDef
	var mail := DB.item(&"it.silver_dragon_scale_mail")
	assert_eq(mail.equippable().passives().size(), 2, "fire and cold, each a file of its own")
	hero.equipment.equip(mail)
	assert_near(hero.stats.resistance(fire), 0.2, 0.0001)
	assert_near(hero.stats.resistance(cold), 0.2, 0.0001)
	assert_near(hero.stats.resistance(holy), 0.0, 0.0001, "only its dragon's elements")
	hero.equipment.unequip(Enums.EquipSlot.CHEST)
	assert_near(hero.stats.resistance(fire), 0.0, 0.0001, "taken off, revoked")
	hero = null
	fx.dispose()


## CU56: jewels sit in the ring slots or the necklace, wear no doll layer, grant one stat from Common and two from
## Rare; no jewel's name repeats a property's suffix (SM16); a worn rage amulet enrages the hero once, at half health.
func test_jewels_grant_their_stats_and_a_rage_amulet_enrages_the_hero() -> void:
	var rings := 0
	var amulets := 0
	var suffixes := PackedStringArray()
	for prop: PropertyDef in DB.config.smith.properties:
		if prop.affix == PropertyDef.Affix.SUFFIX:
			suffixes.append(prop.display_name)
	for row: Dictionary in Reader.read("items.tsv", PackedStringArray()):
		var item := DB.item(StringName(Reader.cell(row, "id")))
		if item == null or item.category != Enums.ItemCategory.JEWELLERY:
			continue
		var slot := item.equippable().category
		var step_3 := item.rarity != Enums.Rarity.LEGENDARY
		rings += int(step_3 and slot == Enums.SlotCategory.RING)
		amulets += int(step_3 and slot == Enums.SlotCategory.NECKLACE)
		assert_null(item.doll_texture, "%s wears no layer" % item.id)
		for suffix: String in suffixes:
			assert_false(item.display_name.ends_with(suffix), "%s ends with the suffix %s" % [item.id, suffix])
	assert_eq(rings, 40, "the rings")
	assert_eq(amulets, 27, "the amulets")
	_assert_flats(&"it.iron_ring_of_strength", {&"stat.str": 1.0, &"stat.attack": 0.0})
	_assert_flats(&"it.gilded_ring_of_strength", {&"stat.str": 3.0, &"stat.attack": 1.0})
	_assert_flats(&"it.opal_ring_of_magical_power", {&"stat.maxmana": 10.0, &"stat.int": 2.0})
	_assert_flats(&"it.ruby_ring_of_fire_warding", {&"stat.maxhp": 4.0})
	assert_eq(DB.item(&"it.ruby_ring_of_fire_warding").value, 100, "a passive-only jewel takes its band's low value")
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var ogre := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Ogre")
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(DB.item(&"it.golden_mask_of_rage"))
	var enraged := DB.get_def(&"cond.enraged") as ConditionDef
	fx.run.recorder.take_batch()
	fx.run.damage.apply(CombatFixture.hit(ogre, hero, 1.0))
	assert_eq(hero.conditions.stacks_of(enraged), 0, "above half health")
	hero.stats.hp.set_current(hero.stats.hp.maximum() * 0.5 + 1.0)
	fx.run.damage.apply(CombatFixture.hit(ogre, hero, 2.0))
	assert_eq(hero.conditions.stacks_of(enraged), 1, "at half health or below")
	var lines := Array(RunFixture.log_lines(fx.run.recorder.take_batch()))
	assert_true(lines.has("You fly into a frenzy!"), str(lines))
	hero = null
	ogre = null
	fx.dispose()


func _flat(item: ItemDef, stat_id: StringName) -> float:
	var total := 0.0
	for grant: StatGrant in item.equippable().granted_stats:
		if grant.stat.id == stat_id and grant.mod_type == Enums.StatModType.FLAT:
			total += grant.value
	return total


func _assert_flats(item_id: StringName, flats: Dictionary) -> void:
	var item := DB.item(item_id)
	assert_not_null(item, item_id)
	if item == null:
		return
	for stat_id: StringName in flats:
		assert_eq(_flat(item, stat_id), float(flats[stat_id]), "%s's %s" % [item_id, stat_id])


func _assert_within(value: float, bounds: Array, what: String) -> void:
	assert_true(value >= float(bounds[0]) and value <= float(bounds[1]),
		"%s %s outside %s to %s" % [what, value, bounds[0], bounds[1]])


static func _spell_row(overrides: Dictionary) -> Dictionary:
	var row := {
		"_table": "spells.tsv", "_line": 99, "id": "skill.test_scratch", "name": "Scratch", "power": "",
		"icon": "gui/spells/fire/flame_tongue_new.png", "projectile": "effect/flame_1.png", "aim": "entity",
		"range": "6", "los": "yes", "area": "", "mana": "3", "cooldown": "0", "crit": "0.05", "color": "",
		"predicate": "", "flags": "", "effects": "proj; dmg:6:fire", "description": "A test.",
	}
	row.merge(overrides, true)
	return row


static func _mentions(lines: PackedStringArray, text: String) -> bool:
	for line: String in lines:
		if line.contains(text):
			return true
	return false
