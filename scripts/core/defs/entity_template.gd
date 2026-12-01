class_name EntityTemplate
extends Definition
## The recipe of one entity type (an enemy, a chest, the stairs, a pile, the player). EntityFactory builds the core
## Entity and its capability components from it (ARCHITECTURE §5.1, §7.9), replacing Unity's prefabs: composition by
## data instead of an entity class hierarchy (DECISIONS T6). A null reference means the capability is absent.

## Presentation and corpse rule; null = no inspectable kind.
@export var kind: EntityKindDef
## World sprite (the player is drawn as a paperdoll from its BodyDef instead, DECISIONS P4).
@export var texture: Texture2D
## Who it fights for (DECISIONS G16).
@export var faction: Enums.Faction = Enums.Faction.MONSTER
## True when it blocks its cell while alive (DECISIONS G17: combatants, chests, pillars).
@export var blocks_movement: bool = true
## True when it blocks line of sight while alive (pillars, the Cyclops, the Ice Dragon).
@export var blocks_sight: bool = false
## False for entities that never change cell by themselves (props).
@export var can_move: bool = true
## True when push effects can displace it (DECISIONS G19).
@export var pushable: bool = true
## Base stats and resistances; null = not a combatant (no HP, cannot be damaged).
@export var stat_block: StatBlockDef
## Its basic attack (bump attacks, the AI's melee).
@export var basic_skill: SkillDef
## Its other skills, in the AI's preference order (content spec §3.12).
@export var innate_skills: Array[SkillDef] = []
## Enemy AI; null = it never acts.
@export var behavior: EnemyBehavior
## Perception range in cells (DECISIONS G26).
@export var aggro_range: int = 12
## Turn order: higher acts first, ties by spawn order (DECISIONS G2).
@export var initiative: int = 0
## Base XP granted when it dies (never for summons, DECISIONS G28).
@export var xp_reward: int = 0
## Item dropped on death (Gold for the bestiary); null = none.
@export var drop_item: ItemDef
## How many of [member drop_item] drop.
@export var drop_count: int = 0
## What interacting with it does.
@export var interact: Enums.InteractKind = Enums.InteractKind.NONE
## Chest loot candidates, rolled at spawn from the [code]loot:<f>[/code] stream (DECISIONS G30).
@export var loot_pool: Array[ItemDef] = []
## How many loot items a chest rolls (the hoard chest rolls two).
@export var loot_rolls: int = 1
## Base XP granted when the player interacts with it (opening a chest).
## BE gate D: on a hunt's island a chest with [member chest_xp_units] above 0 grants by its ring instead; this flat
## value is the fallback elsewhere (InteractAction.chest_base_xp).
@export var interact_xp: int = 0
## BE gate D (GDD §6.6 "Chest: round(1.5 × K(low))", "Big chest: 3 × the chest"): the chest units opening it grants on
## a hunt's island, each round(1.5 × K(low)) with low the lowest level of its region's ring band (the Hunter's Camp
## counts as R1): 1 a chest, 3 a big chest; 0 grants [member interact_xp] (DD's chests, a map without rings).
@export var chest_xp_units: int = 0
## Danger rating for display only, never applied (DECISIONS G7 moved the enemies' Attack values here).
@export var threat: int = 0
## Proposed: the sprite of the entity once opened (a looted chest), for the replay's OPEN beat (ARCHITECTURE §6.2);
## null = keep [member texture].
@export var open_texture: Texture2D
## Addition (DECISIONS CU15, CU60): a chest's own rarity weights (by Enums.Rarity) for its loot rolls, in place of the
## run's GameRules.rarity_weights: the hoard's give Legendary a weight. Empty = the run's. A run without weights (no
## rules) keeps its uniform roll either way.
@export var loot_weights: PackedFloat64Array = PackedFloat64Array()
## Addition (DECISIONS CU9; ARCHITECTURE §35.3): passives it is born with (regeneration, thorns, vampirism, venom, a
## guard, a damage factor), granted at spawn by EntityFactory under [constant EntityFactory.TEMPLATE_TOKEN] and never
## revoked (death clears every passive). Shared content: the factory grants these very resources, never a copy, and
## a passive is stateless (ARCHITECTURE §4).
@export var passives: Array[PassiveDef] = []
## Addition (DECISIONS LV1, LV3; ARCHITECTURE §41.3): the lowest level of the kind's range (five levels wide), written
## by the tables' generator from `enemies.tsv`'s `level` column (placed by its tier and XP, or by hand) and set by hand
## on the port's kinds; 0 = no level (props, features, the party's templates).
@export var level_min: int = 0
## Addition (LV1, LV3): the highest level of the kind's range; 0 = no level.
@export var level_max: int = 0
## Addition (LV1, LV3): the kind's rank (an Enums.Rank value; the generator reads `enemies.tsv`'s `rank` column).
@export var rank: int = Enums.Rank.STANDARD
## Addition (roadmap milestone 23; DECISIONS TM1, TB1; ARCHITECTURE §42): a tall kind's map drawing in two 32×32
## halves: the upper drawn over the cell above, the lower on its own cell. Both null for a one-cell kind; the
## generator fills them from `enemies.tsv`'s `tall` column. [member texture] stays the one-cell drawing every window,
## row and codex page shows (TM5).
@export var tall_top: Texture2D
## Addition (TM1): the lower half of the tall drawing, on the kind's own cell; null for a one-cell kind.
@export var tall_bottom: Texture2D
## Addition (roadmap milestone 24; DECISIONS TB1, TB2; ARCHITECTURE §43): a unique boss of the Abyss: it joins no spawn
## table, Colosseum pool or champion pool (the generator's `bossonly` flag) and is drawn only as an Abyss boss floor's
## boss (BossRules.abyss_kinds). Its name is its own: the log gives it no article.
@export var boss_only: bool = false
## Addition (milestone 24; DECISIONS TB4; UI_DESIGN 36.2): the backdrop its boss floor shows (&"giygas", &"cosmos"),
## or &"" for none (the generator's `backdrop=<key>` flag). Presentation only: BossBackdrop reads it.
@export var backdrop: StringName = &""

# --- BE phase B0 (GDD §18.6 "EntityTemplate additions"; §11, §14, §17). Every default leaves DD's run as it was:
# nothing in DD reads these. The creatures module (B3) owns this file from here on.

@export_group("BE AI")
## BE (GDD §11.3): how far from home it roams (Chebyshev); 0 = it never roams (Living Armor, mimics, lurkers).
@export var roam_radius: int = 6
## BE (GDD §11.3): the pause between roam walks, in turns (min, max).
@export var roam_pause: Vector2i = Vector2i(2, 6)
## BE (GDD §11.3): the engaged distance from home beyond which it evades; -1 = no leash (Timid, Skittish).
@export var leash: int = 14
## BE (GDD §4.10, §11.2): how close it notices the hero through cover (Chebyshev, no line of sight).
@export var hearing: int = 2

@export_group("BE loot")
## BE (GDD §9.13, §11.6 C): what it drops at death; null = DD's [member drop_item] and [member drop_count].
@export var drop_table: DropTable

@export_group("BE map")
## BE (GDD §14.3): its 12 × 12 World Map and minimap icon; null = none (creatures draw dots).
@export var map_icon: Texture2D
## BE (GDD §14.9): how long the maps remember it (an Enums.MapMemory value).
@export var map_memory: Enums.MapMemory = Enums.MapMemory.NONE
## BE (GDD §14.2): its legend category on the World Map (an Enums.MapCategory value).
@export var map_category: Enums.MapCategory = Enums.MapCategory.NONE
## BE (GDD §14.4): the ids of the bosses whose Hunt it belongs to (a structure, a clue site); empty = none.
@export var hunt_for: Array[StringName] = []

@export_group("BE conversion")
## BE (GDD §11.9, §12.6): its Illuminated variant (Radiant Tendril conversion); null = it keeps this template and gains
## cond.illuminated instead.
@export var illuminated: EntityTemplate

@export_group("BE look")
## BE (GDD §17.3): the shadow the view draws under it (an Enums.ShadowSize value).
@export var shadow: Enums.ShadowSize = Enums.ShadowSize.NONE
## BE (GDD §17.3): true when the view draws a disposition-and-rank plate under it (creatures, the hero, structures).
@export var plate: bool = false
## BE (GDD §17): its idle animation (an Enums.IdleAnim value).
@export var idle: Enums.IdleAnim = Enums.IdleAnim.NONE
## BE (GDD §17): true when its sprite flips to face its last horizontal step.
@export var flips: bool = false
## BE (GDD §17.1): the 64 × 64 head crop of its 128-px sprite for creature rows and icons; an empty rect = none.
@export var icon_crop: Rect2i = Rect2i()
## BE (GDD §16, §18.6 `body`): its hit and death sound family (VisualFacts: &"flesh", &"bone", &"armor"...); &"" = the
## kind's. Named body_family because Entity.body is the hero's BodyDef.
@export var body_family: StringName = &""
## BE (GDD §11, §16.4): the remains decal the view leaves where it died; null = none.
@export var remains: Texture2D
@export_group("")


## Addition (TM1): the kind's tall drawing, or null when it is drawn on one cell.
func tall_look() -> TallLook:
	return TallLook.make(tall_top, tall_bottom)
