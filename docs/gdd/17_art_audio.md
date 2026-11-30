## §17 Art & Audio Direction

The look of Boss Extermination comes from the 30 sprites that already exist: chunky, front-facing 128 × 128 pixel-art "cards" that fill their cell, with selective outlines and no baked shadow. Everything new that can stand on a cell follows that spec, the island is built from 128-px tiles in the same light, and DD supplies the UI skin, fonts, particles and retro sound engine.
This section sets the art rules and the readability rules, catalogs the existing art, lists the new drawings (about 143) with suggested PixelLab tools, and sets the direction for terrain, UI, VFX, animation and audio. Juice timings and values live in §16.

### 17.1 The cell: art specs

| Rule | Value | Evidence or reason |
|---|---|---|
| Canvas | **128 × 128 px RGBA PNG** for everything that can occupy a cell [USER]: characters, creatures, bosses, NPCs, POI props, structures, chests, terrain tiles and ground effects. Items count too, because they lie on cells as piles | All 30 existing files are 128 × 128 |
| Native resolution | Drawn at 128 px. Never upscaled from smaller art, never rescaled after generation. A PixelLab result of another size is re-framed (crop or pad), not resized | Only 5-52 % of the opaque 2 × 2 blocks in the existing art are uniform, so it is native 128-px art (DD research) |
| On screen | World camera zoom 0.5 (§4): 1 texel = 1 physical px at 1080p and 1440p, and 2 × 2 px at 4K. Windows at UI factor ×1 minify 2:1 through mipmaps | §4.11 |
| View | **Front three-quarter**: the camera slightly above, the subject facing the viewer (bosses, most creatures) or the viewer's right (characters, §5.7). Never top-down, never side-on | Most existing sprites face the viewer; the Zombie and the two miners turn three-quarter |
| Fill | The subject fills its cell like a card, whatever its real size: a pack of rats and an ogre both span about 100-124 px. Full-size kinds use a content box ≥ 80 px wide; Minion kinds may use about 85-90 px. **Rank is never shown by size** (§17.3) | Existing boxes are 83-123 px wide and 99-126 px tall (chests 100 × 75, potions 85 × 93) |
| Margin | ≥ 2 px of transparent border on every side; glows may touch the edge | Existing minimum is 0-4 px |
| Baseline | Standing subjects put their lowest opaque row at y = 118-124 (the feet). Props and items rest on y = 104-124. Floaters keep ≥ 6 px of air under them | Existing bottoms: y = 113-126 for creatures and bosses, 102-106 for chests and potions |
| Light | Key light from the **top-left**. Soft cel shading: 3-5 shades per material plus 1 highlight. Hue-shifted ramps (shadows lean blue-violet, lights lean yellow) | Matches the existing art and §5.7 |
| Outline | 1-px **selective outline**: the darkest shade of the neighboring material's ramp. Near-black #1A1418 is used only on dark materials. **Exception:** the three characters keep a full near-black outline (§5.7), so the hero pops against every monster | In 22 of the 30 existing sprites, < 40 % of the silhouette pixels are near-black. Only dark kinds read as black-outlined (Shadow Wraith 84 %, Morvath 85 %, Fire Imp 69 %) |
| Shadow | None is baked into creatures, characters, NPCs, items or props: the engine draws one (§17.3). Terrain obstacles bake a soft contact shadow, because they never move | No existing sprite has a cast shadow |
| Colors | ≤ 96 per creature, NPC, character, prop or structure; ≤ 48 per ground tile; ≤ 24 per 26-px ability symbol; ≤ 8 per 12-px map icon. A baked 64-texel icon uses only its sprite's own palette. Glow-heavy art (Illuminated, magic) is exempt | Existing art uses 19-319 colors; the 5 Illuminated variants use 846-1,543 (soft glows) |
| Alpha | Binary (0 or 255), except glass, glows and magic | 15 of 30 files have no semi-transparent pixel; glass and glows do (potions 666 px, Illuminated up to 3,190) |
| Frames | One static frame (§17.8) | |
| Files | `assets/sprites/<category>/<name>.png`, where the name is the content id's tail (`enemy.wild_boar` → `creatures/wild_boar.png`). The 30 originals stay untouched in `docs/sprites` and are copied under their id names | DD rule: files are named after ids |

**128-px art in the UI.** The UI canvas is DD's 960 × 540 (§4), so 128-px art is shown only at texel-exact sizes (§15.1):
- **64 canvas px**, exact at 1080p: tooltips, Inspect, the trader's detail well.
- **128 canvas px**, 2 × 2 at 1080p: Boss Selection and Character Selection cards.
- **32 canvas px**: slots, hotbar, list rows, reward wells, flights and drag ghosts keep DD's 32-px size. They show a baked **64-texel icon** (`bake_icons`, §18): the 128-px art reduced 2:1 (a 2 × 2 box average snapped to the sprite's own palette, with the selective outline re-applied; hand touch-up is allowed). Like the world sprites, it is pixel-exact at 1080p (1 texel = 1 physical px), 2 × 2 px at 4K and mipmapped 2:1 at UI factor ×1 (§15.1). This is the answer to §20 Q32 (Open question 5).
- Creature rows use a 64 × 64 head crop instead, cut from the 128-px sprite at 1:1 (the template's `icon_crop`), so it is a 64-texel icon too. It reads better than the whole body at 2:1.
- **Boss chips** (tracker, Quest Log): the same 64-texel head crop, shown at 32 canvas px (§15.1, §15.2).
- Ability icons are not bakes: they are DD's 32 × 32 School Plates (§17.6), UI art at the skin's texel density.

### 17.2 The existing sprites (30 files in `docs/sprites`)

Box = opaque bounding box in px. Ids follow §11.

| File | What it shows | BE use · id | Notes |
|---|---|---|---|
| Monster_1 | Hunched green goblin with huge ears and yellow eyes, hugging a purple coin sack; coins at its feet | Coin Goblin · `enemy.coin_goblin` (Timid) | 115 × 118, 40 colors |
| Monster_2 | Skeleton half-risen from a dirt mound, holding a spear; blue eye-glow | Skeleton Spearman · `enemy.skeleton_spearman`; Morvath's waves and Raise Skeletons | The mound suits "rising" spawns |
| Monster_3 | Massive green ogre, tusks, purple loincloth, head-on | Ogre Brute · `enemy.ogre_brute` (Strong) | 112 × 113 |
| Monster_4 | Empty bronze full plate with a plume | Living Armor · `enemy.living_armor` (shrine guardian) | Narrowest kind, 83 × 117 |
| Monster_5 | Brown owlbear rearing, claws out | Owlbear · `enemy.owlbear` (Passive, Standard) | 121 × 100; amber single-rim plate (§17.3) |
| Monster_6 | Crimson winged imp crouching, glowing orange eyes, barbed tail | Fire Imp · `enemy.fire_imp` | 319 colors, soft glow |
| Monster_7 | A knot of black rats joined at the tails | Rat King · `enemy.rat_king` | Its Giant Rats must read apart (§17.5) |
| Monster_8 | Pale pink troglodyte, hunched, pickaxe over the shoulder | Troglodyte Miner · `enemy.troglodyte_miner` | |
| Monster_9 | Green zombie with an exposed brain, shambling to the right | Zombie · `enemy.zombie` | Asymmetric: facing flip matters (§17.8) |
| Monster_10 | Spider whose body is a skull, magenta legs, red fangs | Skull Spider · `enemy.skull_spider` | 121 × 107 |
| Monster_11 | Bearded wizard, red robe, wide purple hat, raising a cyan orb | Red Wizard · `enemy.red_wizard` | Touches the top edge (y = 1) |
| Monster_12 | Huge pale mole-like brute with a pickaxe | Miner Brute · `enemy.miner_brute` (Strong) | |
| Monster_13 | Black hooded wraith, visible ribs, raised claws, trailing rags | Shadow Wraith · `enemy.shadow_wraith` | 19 colors, almost black |
| Monster_14 | Porcelain doll with blue swirls and blond hair, hanging from strings | Porcelain Marionette · `enemy.porcelain_marionette` | Very light: needs the dark-ground rule (§17.3) |
| Monster_15 | Round flask of pink liquid with a pixie inside and four tiny pixies around it | Pixie Flask · `enemy.pixie_flask` (Skittish) | 752 semi-transparent px (glass) |
| Monster_16 | Chest with a fanged lid, one eye, purple body, tongue and legs | Mimic · `enemy.mimic` (revealed) | Disguised, it uses Monster_19 |
| Monster_17 | Round-bottom flask of red liquid, cork | Health Potion · `item.healthpotion`; base of the 8 potion recolors | 85 × 93 |
| Monster_18 | The same flask with rose-magenta liquid and a faint rune | Mana / Energy Tonic | Its liquid's hue sits about 10° from the Health Potion's red: see the fix below |
| Monster_19 | Wooden chest with iron bands and a dark lock plate; coins around it | Chest; a disguised mimic | 100 × 75 |
| Monster_20 | Monster_19 with a lighter, emblazoned lock plate | Big chest, Dragon's Hoard | Differs from Monster_19 by only 61 pixels |
| Monster_21 | Gray-violet owlbear with dark rosettes and a white face, Monster_5's pose | Frost Owlbear · `enemy.frost_owlbear` (Passive, Strong) | Same box as Monster_5 |
| Monster_22 | Monster_7 with a radiant gold-white core in the knot | Illuminated Rat King · `enemy.rat_king_illuminated` | 1,322 colors |
| Monster_23 | Monster_8 whose face is a blazing gold sun-mask | Illuminated Troglodyte Miner · `enemy.troglodyte_miner_illuminated` | |
| Monster_24 | Monster_9, grayer, its head a white-gold flame | Illuminated Zombie · `enemy.zombie_illuminated` | 3,190 semi-transparent px |
| Monster_25 | The wizard in a brown robe with a violet eye-sigil, gold orb, hat gone | Illuminated Red Wizard · `enemy.red_wizard_illuminated` | |
| Monster_26 | Monster_12 with a radiant gold sun face | Illuminated Miner Brute · `enemy.miner_brute_illuminated` | |
| boss_1 | Red dragon crouched head-on, wings spread, orange membranes, bone horns | **Pyraxis, the Hoard Tyrant** | 118 × 120, 36 colors |
| boss_2 | Squat lizard head-on, back armored in teal-mint crystal scales, glowing orange maw | **Glacius, the Rimeback** | 119 × 122 |
| boss_3 | Crowned blue lich on a throne formed by two huge hooded shadows, gold-headed staff | **Morvath, the Lich King** | Darkest sprite (mean luminance 48 of 255) |
| boss_4 | Indigo mass crowned by a blazing white-gold eye-sun, a skirt of violet and teal tentacles with eyes, floating motes | **The Gleaming One** | 123 × 125: fills the whole cell |

**Fixes to existing art** (derived files; the originals stay untouched):
1. **Big chest trim.** Monster_20 reads as Monster_19 at a glance. Its iron bands are recolored to brass and its lock plate to gold.
2. **Tonic hue.** At slot size (32 canvas px), Monster_18's rose liquid reads as a Health Potion. Its liquid is recolored to cobalt (#3F6FE0); the rune stays (Open question 1, §20 Q34).

### 17.3 Readability: the board at a glance

**The engine draws a shadow under every grid occupant and a plate under every creature, the hero and each boss structure** (view only; DH drew every board element on a category frame, DD draws neither). Both sit on the cell's foot line, under the sprite, and tilt with DH's hover spring (§16).

| Part | Spec (cell px, 128-px space) |
|---|---|
| Shadow | Dithered ellipse in #000000 at 50 % ordered-dither density (no alpha blending). Size S 56 × 14 (Minion kinds, small props), M 84 × 18, L 112 × 22 (Strong kinds, bosses, big props). Centered at (64, 118). Floaters get size S at 30 % density, centered at (64, 122) |
| Plate | An ellipse rim, 4 px thick and solid, centered at (64, 114): Minion 80 × 24, Standard and Strong 104 × 30, Boss 124 × 36. It is drawn under the sprite, so it shows around the feet and between the legs |
| Hidden | No plate on a lurking creature or a disguised mimic (they look like terrain or a chest), on POIs or on piles |

**Plate color = disposition** (the answer to "will it attack me?"):

| Plate | Color | Who |
|---|---|---|
| Red | `gap_deadly` #E25544 | Hostile creatures, noticed or not; Passive creatures while provoked |
| Amber | `gap_even` #E8DC3C | Passive creatures not provoked (they fight back) |
| Green | `gap_easy` #7BD66A | Timid and Skittish creatures (they flee) |
| Bone white | #F4ECD8 | The hero |
| Boss color (dashed, 12-px segments) | the boss's color, §12.1's `BossDef.color` (reserved colors below) | Boss structures and Radiant Tendrils, pulsing on the World Map's 1.2-s rhythm (§14) |

These are DD's level-gap tones, so red means danger everywhere.

**Plate style = rank** (DH's per-rank card frames, redrawn as rings):

| Rank | Plate | Extra |
|---|---|---|
| Minion | Small, dotted (alternating 6-px segments) | — |
| Standard | Single rim | — |
| Strong | Double rim (an inner ring 6 px inside) | — |
| Boss | Boss-size rim in the boss color | DD ki aura and rim glow in the boss color (§16) |

**Champions** are a layer on the kind's rank (§6.10), not a rank, so they have no plate style of their own: a champion keeps its kind's plate (a Standard kind's single rim, a Strong kind's double rim) in its disposition color. The layer shows on the sprite instead: DD's champion tint with a gold rim and a slow gold aura, and its name while in view (§11.8).

**Other cues.** Quest givers carry their !, … or ? glyph above the head (§14's icon, drawn at 48 cell px, bobbing 4 px). Item piles keep DD's rarity glow and beams. Illuminated kinds without their own art get the gold status tint and badge (§11). A creature's level is shown only in its HP bar and tooltip (§15): never as an always-on corner badge (§1).

**Value and contrast.**
- Ground tiles stay at 25-60 % brightness (HSV value) with saturation ≤ 45 %, so sprites (35-90 %) stand out.
- Snow is never white in-world: Frozen Wastes ground is a blue-gray ≤ 75 % value, because the Porcelain Marionette, the Frost Owlbear and Glacius are light.
- Lava and glowing fissures are the only bright terrain, and nothing stands on them.

**Silhouette tests.** Every new creature, NPC or character must pass all four before it ships:
1. It reads at 64 px (factor-1 windows, the intro zoom).
2. Its 64-texel icon bake, drawn at 32 canvas px, is still recognizable.
3. It cannot be mistaken for an existing kind: Huntmaster ≠ Ranger (older, bulkier, no hood); Old Miner ≠ Troglodyte (human skin, ochre clothes, lamp helmet); Priestess ≠ Illuminated (no gold glow); Giant Rat ≠ the Rat King's black rats (gray-brown, red eyes); Wild Boar ≠ Owlbear; Warden ≠ Living Armor (§5.7).
4. Its main masses avoid the reserved colors below.

**Reserved colors.** Large areas of new art avoid these unless they carry the meaning. The boss colors are §12.1's: each boss's `BossDef.color`, plus The Gleaming One's `accent_color`.

| Meaning | Colors | Used by |
|---|---|---|
| **Morvath** | necrotic teal-blue #3BA7B5 | Plates, ki aura, Hunt markers, corruption tint and bar, stage banners, clue-site accents (§12, §14, §16) |
| **Glacius** | frost cyan #8FE6FF | the same |
| **Pyraxis** | ember orange #FF7A1F | the same |
| **The Gleaming One** | radiant gold #F7D25C · violet accent #9A6BFF | the same, in gold; the violet draws its map pulse rings (§14). The gold also marks Illuminated creatures |
| Rarity | #B3B3B3 · #4DCC4D · #4D8CF2 · #B359E6 · #FF991A (§9) | Item frames, titles, beams |
| Dispositions | #E25544 · #E8DC3C · #7BD66A | Plates, chips (§15) |
| Elements (DD flash colors) | fire #FF8A3D · cold #8FD3FF · poison #8BE36B · holy #F0CF7C | Hit flashes and blasts (§16) |

Pyraxis's orange sits near Legendary orange and the fire flash, Glacius's cyan near the cold flash, and The Gleaming One's violet accent near Epic purple. The element pairs share their meaning (fire, frost); the others share one screen only rarely, and icon shapes keep them apart.

### 17.4 Terrain and tilesets

**Layers and draw order** (bottom → top; z per category as in DD, no y-sort, because nothing overflows its cell):

| z | Layer | Content |
|---|---|---|
| 0 | Ground | Opaque 128-px tiles: 2 variants per biome by cell hash (main on 50 % of cells), with `flip_h` by hash for more variety; never rotated (the light comes from the top-left) |
| 0 | Ground blend | Region borders: the neighbor biome's ground through a 2-cell Bayer 4 × 4 dither mask (§10) |
| 0 | Water | Water tiles composited over the ground through the shared **shore masks**: 16 corner-Wang 1-bit masks, chosen by the cell's 4 corner flags, plus a 4-px bank line in the biome's shore color (sea: plus 2 px of foam). One mask set serves every water look and the coast |
| 0 | Marks | Optional decals on 5 % of ground cells (flowers, pebbles, bones). Polish pass, not in v1 |
| 1 | Obstacles | TREE, ROCK and BUSH looks: transparent 128-px tiles with a baked contact shadow (≤ 20 cell px tall), base on y 110-124, top ≥ 4 px below the cell's top |
| 1 | Decals | Remains (§11), scorch, frost-rimed and burning ground |
| 2-6 | Entities | Shadow and plate, piles, props, creatures (4), hero (5), lunging (6) as DD |

**Tile rules.**
- Ground tiles are seamless on all four edges and against their own variant.
- No feature larger than 24 px, no straight lines, no directional highlights: the ground is a quiet backdrop.
- The sea is one seamless deep-water tile, drawn beyond the grid too (the camera never clamps, §4), with a slow brightness wave in its shader.
- Lair walls use the biome's ROCK look. The camp's tent and crates are camp-only ROCK and BUSH looks.

**Looks and World Map colors** (looks from §10.4; §14 draws explored cells in these colors, at 75 % brightness when out of view). Unexplored land is #24202A and unexplored sea #0C0B10 (§14).

| Biome | GROUND (×2) | TREE | ROCK | BUSH | WATER |
|---|---|---|---|---|---|
| Heartland Meadow | grass and wildflowers · map #6F8A3E | lone oak · #3E5A2B | mossy stone · #7E7B69 | hedge · #58783A | fresh water (shared) · #4F86B8 |
| Whispering Woods | moss and leaf litter · #4E6634 | beech-and-pine grove · #2B4325 | mossy boulder · #6A695A | ferns · #46683C | fresh water · #3F7396 |
| Stonebarrow Highlands | heather and scree · #857762 | wind-bent pine · #3F5634 | boulder field · #9C978A | heather tuft · #7A5B72 | fresh water · #456E8C |
| Necropolis | ash and cracked flagstones · #57535F | dead tree · #3A3138 | mausoleum wall · #7A7684 | headstone row · #9893A0 | black bog · #24272D |
| Frozen Wastes | snow and blue ice (≤ 75 % value) · #9AAEBD | frosted pine · #4D6E73 | snow-capped rock · #8EA2AE | ice block · #A3D7E8 | icy pool · #6AA8CC |
| Ember Peaks | black ash and cinders · #423838 | charred trunk · #2C2323 | basalt crag · #5C4B49 | ash heap · #6E625C | lava · #E8692A |
| The Gleaming Rift | glassy violet ground · #4B3F6E | — (no trees) | violet crystals · #8F6EDB | crystal shards · #B8A0EE | glowing fissure · #F4D47C |
| Sea and coast | — | — | — | — | sea · #20406A; coast line on the map 1 px #A89A78 |

The three shared biomes share one fresh-water tile; their biome tints (§10) tell them apart.

### 17.5 New asset list

"Derived" = made from another asset by an edit or a palette swap (`tools/art`, §18). "Hand" = hand-pixeled with PixelLab's free `pixelart_workbench`. Batch 1 = needed for the screen mockups (next milestone). §20 sets the order for the rest.

| Category | Asset | Count | Size | Notes | Suggested PixelLab tool |
|---|---|---|---|---|---|
| Characters | Warden, Ranger, Pyromancer | 3 | 128 | §5.7 briefs; full near-black outline; batch 1 | `create_character` (keep the south-east view) |
| Creatures | Wild Boar | 1 | 128 | Passive; dark bristly brown, curved tusks, head low; no fur mane (≠ Owlbear) | `create_character` (quadruped) |
| Creatures | Stag | 1 | 128 | Skittish; red-brown, wide antlers (may reach y = 4), alert head-up pose, white rump | `create_character` (quadruped) |
| Creatures | Giant Rat | 1 | 128 | Hostile Minion; mangy gray-brown, red eyes, about 88 × 64 box; lighter than the Rat King's black rats | `create_character` or `create_image_pro` |
| NPCs | Elder Maren | 1 | 128 | Hunter's cloak, walking staff, lantern; batch 1 | `create_character` |
| NPCs | Huntmaster | 1 | 128 | Older and bulkier than the Ranger, no hood; pelts, tooth necklace, unstrung bow on the back | `create_character` |
| NPCs | Old Miner | 1 | 128 | Human, lamp helmet, pick on the shoulder, soot, ochre clothes | `create_character` |
| NPCs | Priestess | 1 | 128 | White robes with pale-blue and brass trim, censer, sun pendant; no gold glow | `create_character` |
| NPCs | Trader | 1 | 128 | Merchant under a tall pack frame hung with pots and blades, coin purse; one look for every trader; batch 1 | `create_character` |
| POI props | Fountain, ready | 1 | 128 | Carved stone basin, clear sparkling water; batch 1 | `create_map_object` |
| POI props | Fountain, cooling and scorched | 2 | 128 | Derived: still dark water; cracked, charred, dry basin. Same silhouette | `edit_image` |
| POI props | Campfire | 1 | 128 | Stone ring and crossed logs; the flame is static, the embers and light are VFX; batch 1 | `create_map_object` |
| POI props | Chest open, big chest open | 2 | 128 | Derived from Monster_19 and Monster_20: lid thrown back, empty | `inpaint_image` |
| POI props | Big chest trim, Tonic hue | 2 | 128 | Derived fixes (§17.2) | palette swap |
| POI props | Mimic tell | 1 | 128 | Derived: Monster_19 with the lid lifted 6 px and a glint of teeth (§11) | `edit_image` |
| POI props | Loot sack | 1 | 128 | Mixed pile: burlap sack, a hilt and a flask poking out, about 70 × 60 | `create_map_object` |
| POI props | Coin piles S / M / L | 3 | 128 | 1-24 / 25-99 / 100+ gold (§9). L is generated; S and M are cut from it | `create_map_object` + `edit_image` |
| POI props | SCOUT landmarks | 2 | 128 | Old Watchstone (tall carved standing stone); Tamsin's Camp (cold firepit, bedroll, satchel) (§13) | `create_map_object` |
| Clue sites | Morvath: Desecrated Shrine, Open Grave, Bone Cairn | 3 | 128 | Boss-color accent on ≤ 15 % of the pixels; the "inspected" look is a shader dim | `create_map_object` |
| Clue sites | Glacius: Frozen Caravan, Shattered Ice Totem, Frost-bitten Corpse | 3 | 128 | Same rule | `create_map_object` |
| Clue sites | Pyraxis: Scorched Wagon, Melted Coins, Burnt Watchtower | 3 | 128 | The watchtower is a burnt stump of one, fitting the cell | `create_map_object` |
| Clue sites | The Gleaming One: Glowing Fissure, Fallen Star, Mind-touched Hermit | 3 | 128 | The Hermit is a seated figure with gilded eyes | `create_map_object`; `create_character` for the Hermit |
| Clue sites | Expert 4th: Shattered Phylactery, Shed Rime Scale, Charred Knight, Gilded Idol | 4 | 128 | Expert Hunts only | `create_map_object` |
| Boss structures | Cursed Graveyard | 1 | 128 | Iron-fenced cluster of crooked stones around an open crypt mouth leaking teal mist; larger and brighter than the Necropolis headstone rows | `create_map_object` |
| Boss structures | Frost Obelisk | 1 | 128 | Jagged ice obelisk with runes, inner cyan glow, frosted base | `create_map_object` |
| Boss structures | Anchor Eye | 1 | 128 | Violet flesh stalk ending in a huge gold eye, rooted in crystal | `create_map_object` |
| Boss structures | Radiant Tendril | 1 | 128 | Gold-violet tentacle rising from a glowing crack; slimmer than the Eye | `create_map_object` |
| Boss structures | Rubble | 1 | 128 | Broken heap; 3 more boss tints are derived | `create_map_object` + palette swap |
| Terrain | Ground, 2 per biome | 14 | 128 | Seamless and quiet (§17.4) | `create_tiles_pro` |
| Terrain | TREE looks | 6 | 128 | Oak, grove, wind-bent pine, dead tree, frosted pine, charred trunk | `create_map_object` |
| Terrain | ROCK looks | 7 | 128 | Mossy stone, mossy boulder, boulder field, mausoleum wall, snow-capped rock, basalt crag, violet crystals | `create_map_object` |
| Terrain | BUSH looks | 7 | 128 | Hedge, ferns, heather tuft, headstone row, ice block, ash heap, crystal shards | `create_map_object` |
| Terrain | WATER looks and sea | 6 | 128 | Fresh water, black bog, icy pool, lava, glowing fissure, sea | `create_tiles_pro` |
| Terrain | Camp looks | 2 | 128 | Tent (ROCK), crates (BUSH); batch 1 | `create_map_object` |
| Terrain | Shore masks | 16 | 128, 1-bit | Hand; one corner-Wang set shared by all water and the coast | `pixelart_workbench` (`create_topdown_tileset` if it reaches 128 px) |
| Gear | 21 base types | 21 | 128 | One drawing per type, lying in the 3/4 view, box ≤ 96 × 96; the 4 ring gems are palette swaps of 1 drawing (3 derived). Batch 1: the 9 kit types | `create_map_object` |
| Gear | 6 Legendaries | 6 | 128 | Own drawings, one signature color each, a little brighter than base gear | `create_map_object` |
| Consumables | 8 potion recolors | 8 | 128 | Derived from Monster_17: a liquid hue plus a rune per potion | palette swap |
| Consumables | Scroll of Recall, Scroll of Magic Mapping | 2 | 128 | Rolled parchment; the ribbon color tells them apart | `create_map_object` |
| Food | Apple, Bread, Cheese, Raw Meat, Honeycomb, Meat Ration | 6 | 128 | Warm, saturated, box ≤ 80 × 80; batch 1: Bread, Raw Meat | `create_map_object` |
| Loot | Coin Sack, Radiant Shard | 2 | 128 | Sack tied with a coin seal; gold-violet crystal | `create_map_object` |
| Quest items | Iron Ore, Grave Dust, Rime Shard, Scorched Scale, Gleaming Mote | 5 | 128 | Each relic carries its boss's accent (§13) | `create_map_object` |
| Ability icons | 18 symbols (5 + 6 + 7) | 18 | 26, on a 32 plate | DD "School Plate": only the 26 × 26 symbol is drawn; DD's `skill_icons.gd` sets it on a code-drawn plate tinted by school (square for actives, a new round plate for passives; symbols and tints in §5.7); batch 1 | `create_ui_asset` (symbol only) |
| Map icons | The §14.3 set: 19 markers, the quest-giver glyphs !, … and ?, the 3 fountain states and the inspected check (circles, outlines and dots are drawn in code) | 26 | 12 (boss 14) | Hand; 1-px dark outline, ≤ 8 colors; batch 1 | `pixelart_workbench` |
| UI glyphs | Chilled, Nourished and Illuminated badges; Energy and Energy Regen stat icons; 3 disposition chips (one per `disp_*` token, §17.6); Lair Intel eye pip; rumor note; Gamble die | 11 | 32 / 14 / 12 | Hand; match DD's sets; batch 1 | `pixelart_workbench` |
| UI | Random card back | 1 | 96 × 128 | Face-down boss card (§2); batch 1 | `create_ui_asset` |
| VFX | Burning ground | 1 | 128, 3 frames | Flame Wall and Hellfire Ground; loops at 6 fps | `vfx_workbench` |
| VFX | Frost-rimed ground | 1 | 128 | Aura cells (Cold Presence, Frost Obelisks), a 40 % overlay | `vfx_workbench` |
| VFX | Remains decals | 4 | 128 | Blood pool, bone pile, porcelain-and-metal shards, ember ash (§11) | `create_map_object` |
| VFX | Projectiles | 5 | 64 | Hand: arrow, bolt, orb, boulder, net, facing east. Recolors (6 derived) make the poison arrow, fire bolt, necrotic bolt, frost shard, fireball and radiant orb | `pixelart_workbench` |

**Totals.**

| Kind | Count |
|---|---|
| Generated drawings, Standard v1 | **143**: 11 figures, 6 props, 12 clue sites, 5 structures, 42 terrain tiles, 27 gear, 15 consumables and loot, 18 ability icons, 1 card back, 6 ground effects |
| Generated, Expert extras | 4 clue sites |
| Derived variants | 29 |
| Hand-pixeled small images | 58: 16 shore masks, 26 map icons, 11 glyphs, 5 projectiles |
| Logo | **Not a PixelLab asset [USER].** Until one is supplied, the Main Menu sets the title in Doto 900 (the theme's title face, §17.6) with DD's logo shine (§17.6) |

The sheet estimated about 130 new assets. This list is larger mainly because §10's looks need 42 terrain tiles (the sheet counted about 35 plus a border), §11 adds 4 remains decals, §13 adds 2 SCOUT landmarks, and piles need a sack and coin art. Potion recolors, map icons and small glyphs are counted apart, as derived or hand-made.

### 17.6 UI theme (Kelp & Coral), fonts and icons

**UI theme: Kelp & Coral [USER, 2026-11-28].** Chosen from 19 theme tests (`mockups/themes/index.html`, theme R). It replaces DD's Torchlit Stone skin and DD's three fonts. DD's UI framework, layouts, sizes, icons and shaders stay. The construction is Abyss Tide's: green deep-water panels, thin rounded frames, a faint inner glow, and coral-red highlights. There are no ornaments, and frames carry little detail, as you asked.

| Part | Rule |
|---|---|
| Panels | A 64 × 64 speckled deep-water texture (code-made: ±2 brightness noise, 70 faint specks, 8 bright ones), tiled at UI scale over `panel`. Insets (slots, wells, fields) are flat `inset` |
| Frames | 1-px `line` hairline, 4-px rounded corners (2 px on chips, slots, tabs and bars), a 1-px pixel bevel (`bevel_hi` top-left, `bevel_lo` bottom-right) and a 16-px inner glow. No corner pieces, rivets or trims |
| Screen background | The same texture, darker (`stage`), with a soft dark vignette |
| Buttons | The panel texture with the bevel; the primary button is filled `accent` with `on_accent` text |
| Bars | `track` trough, 1-px `line_2` edge, fills with a 1-px light top line and dark bottom line |

**Palette tokens** (they replace DD's `UiPalette` values; names are the theme's):

| Token | Color | Used for |
|---|---|---|
| `stage` · `panel` · `inset` · `track` | #040C08 · #08160F · #040D08 · #020A05 | backgrounds, from darkest to panel |
| `line` · `line_2` | #1F5236 · #12321F | frames · inner rules, slot and bar edges |
| `bevel_hi` · `bevel_lo` · glow | rgba(130, 240, 160, .16) · #020604 · rgba(130, 240, 160, .07) | the pixel bevel and the inner glow |
| `text` · `text_dim` · `title` | #D3EADB · #6F9880 · #E6F6EA | body · secondary · headings |
| `accent` (coral) · `on_accent` | #FF6E66 · #1A0405 | focus, selection, section heads, level chips, the hovered slot, primary buttons, quest items |
| `accent_2` (mint) | #8EF0A8 | display titles and the active tab |
| `hp` · `energy` · `mana` · `xp` · `warn` | #E0606A · #E9C46A · #4A86E8 (as DD) · #8FA6FF · #F0C46A | vitals and warnings |

Every meaning color stays as defined elsewhere: rarity (§9), disposition (§17.3), boss colors (`hunt`, §12.1), `chilled`, `nourished` and `illuminated` (below).
**Color guard:** the coral accent sits near the danger and hostile red (#E25544). Danger and hostile keep #E25544 and always come with a word, stripe or shape (§15.8: color is never the only signal). The coral never marks a threat. M3a checks that the two read apart, and tunes the coral if they don't.

**Fonts** (OFL, Google Fonts; none is DD's, and none is common in AI-made games):
- **Doto, weight 900** (a dot-matrix pixel face) for display, titles and headings: title 30, heading 13, roster tile names 11, cooldown digits 16 (canvas px).
- **Handjet** (a pixel-construct face) for body text at 10.5 and micro text at weight 600, 8.5, uppercase.
- Both are vector fonts with a pixel look. The game renders them at the screen's physical resolution with oversampling, not rasterized at 1× and enlarged as DD's fonts were. Check legibility at the 800 × 450 minimum in M3a.

**Reference implementation:** `mockups/themes/theme-dark.css` (the shared base) with `theme-dark3.css` (`.theme-abyssgr`), the textures `mockups/themes/tex/abyssg_panel.png` and `abyssg_stage.png`, and the screenshots `mockups/themes/shots/v5_abyssgr_*.png` (Boss Selection, Character Selection and the HUD with the bag open).

**Reused from DD:**
- **Icons**: 27 stat icons at 14 px (minus `sneak` and `scrap`); affix icons at 18 px for the 36 kept affixes; 17 cursors at 16 px; the UI glyph atlas; DD's 32-px skill icons for monster skills in tooltips.
- **The theme pipeline**: `DD: tools/build_theme.gd` and its recipe tables build `ui/theme/game_theme.tres`. BE's recipes paint Kelp & Coral instead of the stone, so scripts still read only theme variations and tokens (DD U8).

**Changed or added:**

| Item | Rule |
|---|---|
| Theme variations | About 47 dropped-feature variations removed (party, market, colosseum, badges). Added: BossCard (4 boss-color frames), CharacterCard, CorruptionBar (boss-color fill, 6 ticks), IntelPip (0-3), HuntLabel, DispositionChip, QuestGlyph, TradeRow |
| Palette tokens | `boss_morvath` #3BA7B5, `boss_glacius` #8FE6FF, `boss_pyraxis` #FF7A1F, `boss_gleaming` #F7D25C and `boss_gleaming_accent` #9A6BFF (§12.1's `color` and `accent_color`, §17.3); §15.1's `hunt` is the current boss's `color`; `disp_hostile`, `disp_passive`, `disp_flee`; `energy` #E8B03A (the Energy bar; Mana keeps `mana`); `chilled` #8FD3FF; `nourished` #8BD66A; `illuminated` #F7D25C (The Gleaming One's gold) |
| Ability icons | 32 × 32 School Plates built by DD's `tools/content/skill_icons.gd`: a 26-px symbol at (3, 3) on a plate with a stepped glow in the school tint (fire #FF801A, martial #C8C2B8, arcane #D27DFF, as DD). BE adds a round plate for passives (§5.7) |
| Title | Until a logo is supplied (never a PixelLab asset [USER]), "BOSS EXTERMINATION" set in Doto 900 at display size (the theme's title face) with DD's logo shine (`rarity_glint.gdshader`, 8-s period) |
| Main Menu backdrop | No new art: a night diorama of the Hunter's Camp built from game tiles and the campfire, with the last hunted boss as a dim silhouette on the horizon (DD `menu_hall` pattern) |

### 17.7 VFX

Every effect is presentation-only and replays from VisualEvents (§18). §16 owns the timings and values; this table lists techniques and art.

| Effect | Technique | New art |
|---|---|---|
| Hit flashes, element tints, outlines, status tints | DD `flash_white.gdshader`, extended with sharp-bilinear sampling for rotated and scaled sprites (the springs) | — |
| Deaths | Kill flash → `dither_dissolve.gdshader` with a family burst; a remains decal (§11) that dithers away after 20 turns, or once 40 exist (§16.4) | 4 decals |
| Particles | DD `PixelBurst` with its 51 BurstDefs, rescaled for 128-px cells (2-4-px squares). New BurstDefs: biome weather for juice tier 3 (§16: snowfall in the Frozen Wastes, ash and embers in the Ember Peaks, falling leaves in the Woods, crystal motes in the Rift), radiant motes (conversions), frost motes (auras), Greed coins, wing dust | — |
| Projectiles and blasts | DD `ProjectileFx` (sprites face east and turn with sharp-bilinear sampling); area blasts are code-drawn cells in the element color | 5 + 6 derived |
| Ground hazards | Burning ground, 3-frame loop; frost-rimed aura cells | 2 |
| Boss presence | DD `BossKi` aura in the boss color. DD `BossStorm` per boss: Morvath, lightning with a teal sheet; Glacius, snow squalls; Pyraxis, ash fall and the raid's passing shadow (boss_1's silhouette at 35 %, scaled ×3: a shadow, so scaling is fine); The Gleaming One, an aurora shimmer. `cosmos_backdrop.gdshader` fills the void around the Gleaming Rift | — |
| Corruption | World tint, stage banner and the boss-color edge vignette (`vignette.gdshader`) (§3, §16) | — |
| Loot | DD loot aura, beams and rarity glint, rescaled | — |
| Light | Outdoor daylight, ambient 1.0, no torchlight model in v1. Fire and holy casts light their area with a short additive glow. DD's `WorldLight` returns only if night or caves are added | — |

### 17.8 Animation

All grid art is **one static frame**. Life comes from tweens and springs on the replay clock, so the hit-stop and Interface Motion Off still them (§16).

| Motion | Rule |
|---|---|
| Moves, lunges, recoils, squash | DD tweens and DH springs (§16) |
| Facing | Creatures and characters flip horizontally toward their last horizontal move or attack (dx ≠ 0); dx = 0 keeps the facing. Props, structures, NPCs and bosses never flip |
| Idle bob (template `idle`) | `BREATHE`: 2-px rise, sine, 1.6-2.4 s period with a random phase (creatures, NPCs). `FLOAT`: 6 px over 2.0 s with a detached shadow (Pixie Flask, Fire Imp, Shadow Wraith). `BOSS`: 4 px over 3.0 s plus the ki aura. `NONE`: props and structures, which pulse their glow instead. Off-screen views do not exist, so idle costs nothing there |
| State swaps | Chest open, fountain states, mimic tell, rubble: texture swaps with DD's pop and dissolve |
| Looping effects | Burning ground (3 frames), campfire embers and fountain sparkle (particles) |
| Later, not in v1 | 2-4-frame idle loops for the bosses (`animate_character`) once the static set is final |

### 17.9 Audio

#### Pipeline

- DD's `Audio` autoload, `SoundCue` resources and buses carry over: Master (limiter −0.3 dB), Effects (limiter −1 dB), Interface, Music, Ambience, plus 8 pan buses.
- DD's rules carry over too: ±4 % pitch jitter, at most 4 voices per cue, −6 dB music ducking under jingles, ambience paused under modals, mute when the window loses focus, and only the loudest cue at Instant speed.
- Sources: DD's 81 synthesized retro sounds (`DD: tools/audio/retro_sfx.gd`) and its CC0 packs. New cues are new `retro_sfx.gd` recipes, so the set stays one consistent chip palette. PixelLab's `create_sound_effect` and `create_music` are a fallback (Open question 3).
- Files: SFX as Ogg Vorbis q5 at −1 dBFS peak; music mono Ogg q1.5 and ambience q1, leveled to a −20 dBFS mean (DD). Budget ≤ 40 MB of audio.

#### Sound effects

| Group | Reuse (DD cue ids) | New cues |
|---|---|---|
| Interface | all 26 interface cues (`ui_*`, `target_move`, `target_confirm`, `toast`) | `card_flip` (the Random reveal, §16.11) |
| Movement | `step_stone`, `step_soft` | `step_snow`, `step_ash` |
| Combat | swings, bow and bolt cues, hits by body, `hit_crit`, `block`, deaths by family, `boss_death`, `hurt_hero`, the 7 elements' cast and impact cues, `heal`, `buff`, `debuff`, `shield`, ticks (`tick_burn`, `tick_poison`, `tick_bleed`), blinks, `alert`, `query`, `heartbeat` | `dash` (Charge), `leap` (Disengage), `second_wind`, `tick_chill` (Chilled), `ward_hit` (a hit cancelled by a ward: "WARDED", §16.4) |
| Loot and items | `chest_open`, `pickup*`, `loot_rare/epic/legendary`, `drink`, `read_scroll`, equips | `eat`, `coin_sack_open` |
| POIs and quests | `encounter_chime` → a dialog opens (quest offered); `jingle_record` → quest complete | `quest_accept`, `quest_ready` (a quest turns READY), `fountain_drink`, `fountain_scorch`, `trade_open`, `quest_progress`, `clue_inspect`, `rumor_buy`, `region_discovered` |
| Creatures | — | `mimic_creak`, `mimic_reveal`, `pixie_flit`, `goblin_cackle` |
| Corruption | `toll` → warnings (75 % at −10 dB, 90 % at −4 dB) and CORRUPTED | `stage_gong` |
| Progression | `jingle_level_up` | `ability_learned`, `intel_gain` (Lair Intel +1: a short motif on D and A, the open fifth every bed holds) |
| Victory and defeat | `fanfare_bout` → boss slain; `jingle_victory`; `jingle_death`; `jingle_floor_clear` → lair found | — |

The ids `hit_armour`, `equip_armour` and `pickup_armour` become `hit_armor`, `equip_armor` and `pickup_armor`. Dropped: traps, crowd, party, stash, stairs and exit cues.

#### Music: biome beds plus boss stage layers

- **One grid for every in-run stem:** 84 BPM, 4/4, 32-bar loops (91.4 s), tonal center D. This is DD's `halls` grid, so `retro_music.gd` already writes it. Every stem has the same sample length, so all stems stay beat-locked.
- **The bed is the biome**, crossfaded over 2 s at region changes (§10). Beds keep their sustained harmony on D and A (open fifths) with short melodic figures, so any boss mode can sit on top.
- **Layers are the boss.** Each corruption stage adds one boss layer (§3: 1 layer at stage 1, 6 at stage 6). A new layer fades in over 4 s, starting on the next bar line.

| Stage | Playing | Morvath (D Phrygian) | Glacius (D Lydian) | Pyraxis (D Phrygian dominant) | The Gleaming One (D whole-tone) |
|---|---|---|---|---|---|
| 1 | The biome bed | — | — | — | — |
| 2 | + L2 drone | Tolling bell over a low organ | Glass drone in sine fifths | Low rumble | Radiant pad |
| 3 | + L3 pulse | Bass ostinato on D | Muted triangle pulse | War-drum ostinato | Sub heartbeat |
| 4 | + L4 percussion | Bone-rattle noise clicks | Ice-crack noise | Brass stabs | Chime percussion |
| 5 | The bed's melody drops out; + L5 motif | Descending 4-note motif on a hollow square lead | Rising 3-note bell motif | 5-note saw-lead motif | 3-note chime motif |
| 6 | + L6 tension | Detuned choir pad, tremolo | Shimmering arpeggios | Timpani roll, risers | Detuned sine choir, glissandi |
| Boss engaged | Bed drone + L2-L6 + L7 battle drums | 2-s crossfade in; back 20 turns after the boss loses the hero | | | |
| Victory / CORRUPTED | `fanfare_bout`, then DD's `summary` track / `toll`, layers decay into the drone, silence | | | | |

| Bed | Mode and feel |
|---|---|
| Heartland Meadow | D Mixolydian, pastoral flute-like square |
| Whispering Woods | D Dorian, plucked triangle |
| Stonebarrow Highlands | D Aeolian, open-fifth drones |
| Each exclusive biome | Its boss's motif bed, in the boss's mode |

**Gains.** Bed −6 dB (DD's track level); L2-L4 −9 dB; L5 −7 dB; L6 −10 dB.

**Counts.** 7 beds, 20 boss layers and 4 battle-drum stems: 31 new stems of about 0.6 MB each. Menus reuse DD's `menu` track; the Run Summary reuses DD's `summary`.

**Implementation.** One `AudioStreamSynchronized` (Godot 4.3+) per run holds the 4 beds, the 5 layers and the battle stem; layer and bed changes are volume ramps inside it. The fallback is DD's decks started on the same frame (§18).

#### Ambience

| Where | Loop | Source |
|---|---|---|
| Heartland Meadow | birdsong, wind in grass | NEW `meadow` |
| Whispering Woods | rustling leaves, owls | DD `forest` |
| Stonebarrow Highlands | high wind, falling scree | DD `wind` |
| Necropolis | low drone, plus a distant bell every 20-40 s | DD `crypt` + NEW bell one-shot |
| Frozen Wastes | howling wind, cracking ice | NEW `blizzard` |
| Ember Peaks | rumble, bubbling lava | DD `lava` |
| The Gleaming Rift | crystal hum and chimes | DD `void` + NEW chime one-shots |
| Spot emitters (a second ambience deck) | campfire crackle, fountain trickle (ready fountains only), coast surf, lava bubbling, Glacius's Cold Presence hum | NEW `campfire`, `fountain`, `surf`, `cold_presence`; DD `lava` |

The spot deck follows the nearest emitter within 6 cells: −6 dB at ≤ 2 cells, fading to −30 dB at 6. The biome loop crossfades with the bed (2 s).

#### Boss cues

| Moment | Morvath | Glacius | Pyraxis | The Gleaming One |
|---|---|---|---|---|
| First sight (with the banner; also the Random reveal): `boss_roar_<boss>` | `boss_roar_morvath`: bell and choir sting from the motif, 2.5 s | `boss_roar_glacius`: glass chord and crack | `boss_roar_pyraxis`: roar and brass hit | `boss_roar_gleaming`: chime and reversed swell |
| Wake or entrance | Bone rattle, low choir | Ice groan, roar | `champion_roar` 5 semitones down, plus `thunder` | `boss_manifest`: rift tear and choir swell (the ABSENT_UNTIL entrance, §16.9) |
| World events | Undead wave in view: earth burst and rattle | Obelisk shatter: `structure_shatter` + ice burst | Raid warning: `boss_roar_pyraxis` far off, panned from the lair's side; `wing_beat` (wingbeats over a low rumble) each of the 5 warning turns; landing slam; fountain scorch hiss (`fountain_scorch`) | Tendril sprout crackle; `conversion`: chime as a creature turns Illuminated |
| Gates and objectives | Graveyard collapse: `structure_shatter` + stone crumble and wail | `ward_break` (glass shatter and choir stab) when the last obelisk falls | Hoard chest: coin cascade and growl (Greed) | Anchor Eye: `structure_shatter` + eye burst; the last one: `boss_manifest` |
| Death | `boss_death` + bone collapse | `boss_death` + ice avalanche | `boss_death` + dying roar | `boss_death` + imploding chord |

`boss_roar_<boss>` is one cue per boss (`<boss>` = `morvath`, `glacius`, `pyraxis`, `gleaming`, as in the palette tokens, §17.6). A "+" layers the boss's own accent over a shared cue (`structure_shatter`, `boss_death`); those accents and the cells without an id are the boss's recipes, named in its `BossDef.cues` (§18.6).

Every boss cue ducks the music −9 dB for its length. The fanfare and `jingle_victory` follow the death hold (§16).

### Built from

- **DD art and presentation:** `DD: scripts/view/terrain_view.gd` (hash variants), `entity_view.gd`, `fx/pixel_burst.gd` and `data/fx/bursts/*` (51 BurstDefs), `fx/loot_aura.gd`, `fx/boss_ki.gd`, `fx/boss_storm.gd`, `fx/boss_backdrop.gd`, the shaders `flash_white`, `dither_dissolve`, `rarity_glint`, `vignette`, `cosmos_backdrop`; `ui/theme/ui_palette.gd`, `tools/build_theme.gd` and `tools/theme/*`, `tools/content/skill_icons.gd` (School Plates from 26-px symbols), `assets/fonts/*`, `assets/icons/{stats, props, skills}`, `scripts/ui/framework/slot_view.gd` (32-px slots), `scripts/ui/menu/menu_hall.gd`.
- **DD audio:** `DD: scripts/game/audio.gd` and `audio/{sound_cue, music_track, ambience_loop}.gd`, `data/audio/**` (123 cues, 6 tracks, 9 loops), `tools/audio/{retro_sfx, retro_music}.gd`, `encode_music.sh`, `prepare_sounds.sh`.
- **DH:** the per-rank card frames under every board element (`DH: Assets/Prefabs/MapElements/MapElement.prefab`), which became the plates.
- **Measured:** the 30 files in `docs/sprites` (sizes, boxes, colors, outlines, alpha).

### Decisions made here

1. Selective outlines for all new art except the three characters, who keep §5.7's full near-black outline.
2. Engine-drawn shadow plus a **plate under every creature**: its color shows the disposition (red / amber / green), its style the rank (dotted Minion, single Standard, double Strong, boss). Champions are a layer on the kind's rank (§6.10), so they keep their kind's plate and show the layer through DD's champion tint, gold rim and aura (§11.8); there is no champion plate style. Hidden on lurkers, disguised mimics, POIs and piles.
3. Boss colors mirror §12.1 for art reservation, UI tokens and tints: Morvath #3BA7B5, Glacius #8FE6FF, Pyraxis #FF7A1F, The Gleaming One gold #F7D25C with its violet accent #9A6BFF. The `illuminated` token uses The Gleaming One's gold.
4. 128-px art shows in the UI at 128 or 64 canvas px, or at 32 canvas px as a baked 64-texel icon (2:1 from the 128-px art; pixel-exact at 1080p like the world sprites): the answer to §20 Q32. Creature rows and boss chips (tracker, Quest Log) use 64 × 64 head crops at 1:1 (§15.1). Ability icons stay DD's 32 × 32 School Plates.
5. Bosses occupy one cell at 1:1; their size comes from the boss plate, ki aura, music and camera, never from scaling.
6. Terrain: ground, blend, water and obstacle layers; one shared 16-mask shore set for every water and the coast; the three shared biomes share one fresh-water tile; ground marks deferred to polish.
7. World Map terrain colors (§17.4 table).
8. Fixes to existing art as derived files: a brass-trimmed big chest; a cobalt Tonic.
9. Outdoor daylight with no torchlight model in v1.
10. Static frames with idle bobs (BREATHE / FLOAT / BOSS / NONE) and horizontal facing flips for creatures and characters.
11. Music: one 84-BPM D grid; biome beds plus 5 boss layers by stage; the bed's melody drops at stage 5; a battle mix while the boss is engaged; `AudioStreamSynchronized`.
12. Audio comes from DD's retro synth: about 48 new cue recipes (26 general; 22 boss recipes: the 4 `boss_roar_<boss>`, `structure_shatter`, `wing_beat`, `boss_manifest`, `conversion`, `ward_break` and 13 per-boss accents and moments); every cue §16.13 hooks has an id in §17.9; 5 of DD's 9 ambience loops are kept and 6 new loops made.

### Open questions

1. **Tonic color (§20 Q34).** Monster_18's rose liquid is hard to tell from the Health Potion at slot size. Recolor it cobalt (proposed), or keep your pink?
2. **Plates under creatures (§20 Q33).** Always on (proposed, with a Settings switch: On / Threats only / Off), or only on hover?
3. **Music source (§20 Q38).** DD's chip synth (`retro_music.gd`) for every stem (consistent and deterministic, proposed), or PixelLab `create_music` for the biome beds if chip music feels too thin on an open world?
4. **Boss motifs (§20 Q39).** Are the proposed modes (Morvath Phrygian, Glacius Lydian, Pyraxis Phrygian dominant, The Gleaming One whole-tone) the moods you want?
5. **Texel densities (§20 Q32).** The draft bakes content icons at 64 texels from the 128-px art and draws them at 32 canvas px, pixel-exact at 1080p like the world sprites, next to the skin's 2-px texels. Keep that mix, or draw UI icons at 32 texels (a 4:1 bake) to match the skin?
