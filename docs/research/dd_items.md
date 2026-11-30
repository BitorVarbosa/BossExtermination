# DD items, inventory, equipment, affixes, rarity, consumables and loot

Research note for the Boss Extermination (BE) GDD. Source: DailyDungeonGodot ("DD", Godot 4.7, GDScript) at
`C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`. Every path below is relative to that project root unless it
starts with `DH:` (DyingHero, `C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`). Code and `.tres`/`.tsv` data were
read directly; `docs/DECISIONS.md` (rule ids such as G20, SM3, LV19, UL1), `docs/UI_DESIGN.md` and `docs/status/*.md` were
used for intent. Where docs and code/data disagree, the numbers here are the code's and the data's.

> **Most important correction to the brief:** DD's bag is **not** a Diablo/Tetris footprint grid. It is a fixed list of
> **25 slots** (drawn 5×5), **every item occupies exactly one slot**, stackables share a slot up to their max stack. No
> item has a width or height anywhere in the code (`grep footprint|item_size` finds nothing in items). The "Diablo-like"
> part of DD is the loot itself: 5 rarity colours, rolled prefix/suffix affixes in tiers, 10 quality levels, fixed-power
> Legendaries (uniques), loot beams on the floor, a 10-slot paperdoll, compare tooltips.

---

## 1. How it works in play (player-facing rules)

### 1.1 The bag (inventory)

- **25 fixed slots** with stable positions (`InventoryLimits.bag_slots = 25`, `scripts/core/defs/inventory_limits.gd`;
  `data/config/limits.tres` keeps the defaults). UI: a 5×5 grid, slots lettered `a`…`y` (keyboard), header
  "BAG 6/25" (danger colour when full) and "Gold 37" (`scripts/ui/windows/bag_tab.gd`, UI_DESIGN 4.9).
- **One stack per slot.** Same item (same base id *and* same affixes/quality, `ItemMods.same_item`) stacks up to
  `ItemDef.max_stack()` (StackableFacet; gear never stacks: max 1). Items stay where the player put them; gaps allowed.
- **Pickup fill rule** (`Inventory.add`): top up existing stacks of that item in slot order, then fill the first empty
  slots; whatever does not fit stays on the floor ("Your bag is full: Plate Armour stays on the floor.").
- **Free bag management** (no turn, DECISIONS G20): move into an empty slot, merge onto the same item with room (the
  rest stays), swap with another item, Shift-drag split (quantity picker, default half), **Sort** (button or Shift+S).
- **Sort order** (`Inventory.sort`): merge partial stacks first, then by group WEAPON → ARMOUR → JEWELLERY →
  CONSUMABLE → BOOK → VALUABLE, then rarity (highest first), display name (case-insensitive), id, bigger count,
  previous slot. Empty slots last. Total order → deterministic.
- **Never destroy items** (G21): every operation is transactional (completes or changes nothing). Unequipping into a
  full bag is refused ("Your bag is full: make room before taking it off."). Equipping refuses when the displaced item
  would not fit ("Your bag is full: make room for the Sword first.").
- **Drop** (`DropAction`, 1 turn): part or all of a stack onto the hero's cell pile (drag to the map; Shift = quantity
  picker; optional confirm for Rare+).
- **New-item dot**: items picked up since the window was last closed show a 4×4 accent dot until hovered.
- **Gold is not a bag item for the hero**: picked-up gold goes straight to the purse (`Entity.purse`, DECISIONS GU2).

### 1.2 Floor item piles and pickup

- Everything on the floor is an **item pile entity**: one pile per cell holding every stack lying there, one stack per
  item (floor counts may exceed max stack) (`scripts/core/entity/item_piles.gd`, G21/G22).
- **Piles never block movement.** A drop onto a cell that already has a pile merges into one pile.
- Drops that would land on a **feature** (stairs, exit door) roll by breadth-first search to the nearest free walkable
  non-feature cell (`ItemPiles.landing_cell`), so loot never hides under a feature.
- **Auto-pickup**: stepping onto a pile picks up everything that fits as part of the move (no extra turn,
  `MoveAction`). `PickupAction` (1 turn, key G or click) takes what a full bag left behind. Taken stacks fly to the bag
  (PICKUP visual "+3 Gold" / "Name ×N" in rarity colour) and log "You pick up: Scroll of Frost, Gold ×3.".
- A pile's map sprite: its single item's world sprite, a generic pile sprite for mixed piles, or a coin pile that grows
  with the amount for gold (`scripts/view/entity_view.gd` `pile_texture`).
- Items the player dropped are tracked (`pile_own`) so re-picking them is not counted as "found".

### 1.3 Equipment (paperdoll)

- **10 slots** (`Enums.EquipSlot`, G23): Right hand, Left hand, Head, Chest, Cape, Necklace, Left ring, Right ring,
  Gloves, Boots. Paperdoll UI: left column Head, Cape, Right hand, Gloves, Right ring; right column Necklace, Chest, Left
  hand, Boots, Left ring; a 3× layered doll between them with a 60 % "try-on" ghost of the hovered item.
- **Slot categories** (`Enums.SlotCategory`): MAIN_HAND → right hand only; OFF_HAND (shields, rods) → left hand only;
  EITHER_HAND (magic staves, the Fire Staff) → either hand; TWO_HANDED → held in the right hand, **blocks** the left;
  RING → either ring (left first); HEAD/CHEST/CAPE/NECKLACE/GLOVES/BOOTS → own slot. **No dual-wielding of one-handed
  weapons** (they only fit the right hand); only either-hand items can sit in the left hand.
- **Two-handers**: dropping one on either hand takes both hands; equipping it displaces both hands (right first);
  equipping anything into a hand displaces a held two-hander. A blocked left hand shows the two-hander's icon at 35 %.
- **Default slot** (double-click/Enter = "Equip"): first free legal slot, else the first legal one. **Illegal drops are
  refused, never redirected**: "A ring goes in a ring slot.", "A shield goes in the left hand.", "A weapon goes in the
  right hand.", "That goes in a hand.", "That needs both hands.", "That doesn't go there.", "That can't be equipped.".
- **Turn costs**: equip 1, unequip 1, move a worn item to the other hand/ring (swap) 1. Displaced items go back into the
  bag (the first one takes the freed bag slot, so the bag does not reshuffle).
- **Requirements** (LV17): an item needs its quality's **level** and (most gear) an **attribute** amount, read on the
  wearer's **base** attributes (level, race, class, spent points; never gear or buffs, so an item can't unlock itself).
  Unmet → can be carried/sold, never equipped: "Requires level 20.", "Requires Strength 27.". A worn item whose need
  stops being met (after a respec) stays worn and keeps working.
- **Grants are exact** (F17): each worn item's stat modifiers, skills and passives are recorded per slot and revoked
  exactly on removal. **Swap rule G10**: a swap is applied in one batch per stat, so swapping armour never "heals" more
  than the net max-HP difference (Leather → Ring Mail at 20/36 HP gives 26/42, not 32/42).
- **Equip preview** (IF EQUIPPED in tooltips and the stat strip "HP 24/30 » 34/40"): every stat that would change,
  including what attributes derive (STR/VIT → Max Health, INT → Max Mana), skills/passives gained and lost, and the
  basic attack before/after (`Equipment.preview`).

### 1.4 Weapons and the basic attack

- The **basic attack** (bump/click a hostile) is the right-hand item's `is_basic` skill, else the default **Fists**
  (base 3, `data/skills/skill_fists.tres`). Basic attacks are melee (range 1; `TargetStep.max_range` default 1).
- Each weapon family has its own basic (DECISIONS C3): Sword Strike, Stab, Chop, Smash, Thrust, Lash (table 2.9).
- **Launchers are not basic attacks.** Bows, crossbows, slings and blowguns **grant an aimed "shot" skill** (Shoot,
  Long Shot, Bolt Shot, Sling Shot, Needle Shot: no mana, no cooldown, range 4–6, needs line of sight) cast from the
  skill bar like any skill; a bump with a bow in hand still uses Fists. Since milestone 22 step 5 a shot counts as a
  "weapon strike" (adds Attack and the bow's grades).
- **Magic staves** (either hand) have no strike of their own (the holder punches with Fists) and grant a spell plus
  Intellect/Max Mana/Spell Power. **Rods** (off hand) grant a spell plus Max Mana/Mana Regen.
- **Wands/curios** are not weapons: reusable bag items that cast a spell for the wand's own mana, no cooldown.
- **Thrown weapons** are consumable stacks (darts, stones, tomahawks, net): an aimed item cast, one copy used per throw.
- Weapon damage (CombatFormulas, `scripts/core/combat/combat_formulas.gd`): **(skill base + Attack) × (1 + Σ attribute ×
  its letter grade %)**; crit chance = skill crit + DEX × 1 % + Crit Chance; crit multiplier = skill's (2.0) + Crit Damage.

### 1.5 Rarity, quality, affixes, legendaries

- **Rarity** (5 tiers, Common → Legendary) is a property of the *base item* (an Executioner's Axe is always Epic). It
  sets: colour (frame, title, beam), how many affixes and their tier, a base-stat multiplier, the damage-factor cap,
  extra attribute requirement and, for Epic/Legendary, a one-letter-better main weapon grade (LV19).
- **Quality** (10 tiers, Basic → Divine, 10 levels apart) is rolled **when the item drops**, from the source's level
  band. It sets the item's Attack / Max Health / Spell Power, +1 attribute per two qualities, the requirement and value.
  Shown as the first word of the name ("Superior Battleaxe"; never "Basic") and a numeral pip on the slot/tooltip.
- **Affixes** ("properties", DECISIONS SM2/CU24): rolled prefixes and suffixes, 54 of them, each with 5 tier values.
  Common: none (1 in 4 has one at T1); Uncommon: 1 (T2); Rare: 2 (T3, a prefix + a suffix); Epic: 3 (T4); Legendary: 3
  (T5) plus its own fixed powers. The name keeps the first prefix and first suffix: "Mythic Sharp Axe of Woe of
  Slaying"; a third affix shows only in the tooltip's PROPERTIES block.
- **Legendaries** = DD's uniques: 113 fixed bases with strong own powers (damage factor, element brand, resistances,
  guard, regeneration, frenzy, vampiric, thorns, sometimes a granted spell) that also roll 3 tier-5 affixes. Only from
  hoards (rare) in DD.
- **No item sets, no durability, no identification, no charges, no sockets.** Affix values are fixed per tier (no random
  range inside a tier).

### 1.6 Using items (consumables)

`ItemUse.classify` (`scripts/core/items/item_use.gd`) decides the default action of a bag item, precedence:
**equip > learn (book) > respec > open (box) > cast** (potion/scroll/food/throw/wand). Every use costs **1 turn**
(G20), is refused before any turn is spent when it would be wasted (G4), and consumes from the exact stack used (G25).

| Kind | Verb (tooltip/log) | Rule |
|---|---|---|
| Potion that only heals | Drink | refused at full HP ("Already at full health.", G12) |
| Other potions (buffs, mana) | Drink | self cast of the potion's drink skill |
| Food | Eat | pure flat self heal; refused at full HP |
| Scroll | Read | casts a hero spell; **no mana, no cooldown**, used up; casts at the reader's Intellect; anyone can read it |
| Throwing stack | Throw | aimed cast at a target, one copy used |
| Wand / curio | Apply | reusable; pays only the wand's mana (ManaCostFacet); never the skill's mana or cooldown (G11) |
| Book / manual | Read | learns the skill permanently, consumed; refused if known ("You already know Heal.") |
| Respec potion | Drink | refunds every allocated attribute point; refused with "Nothing to refund." |
| Box | Open | becomes N items rolled from the local chest pool at the box's rarity or better; needs free slots |
| Gold, valuables | — | no use ("The Gemstone can't be used."); valuables only sell |

- Item heals never scale with Willpower (GameRules comment: "item uses (potions, food) do not scale").
- **Hotbar**: 9 slots (keys 1–9, `InventoryLimits.hotbar_slots`, `scripts/ui/hud/hotbar_model.gd`) holding skills
  *or* usable items; an item binds by id and uses the stack in the lowest bag slot; a new hero's bar is seeded with its
  non-basic skills and the first healing potion in slot 9; Ctrl+1–9 binds from the bag; edits are free.

### 1.7 Gold

- Monsters drop **only gold** in DD (all 533 enemy templates have `drop_item = item_gold`; DECISIONS CU9 "Enemies still
  drop gold only"). Gold per kill grows with monster level and rank (formula 2.6). Summons drop nothing (G28).
- Gold lands as a pile; picking it up adds `amount × (1 + Gold Find)` to the purse (AT13).
- Gold is spent at the Market/smith/merchant encounter (all between-run or dropped features except the merchant).

### 1.8 Where loot comes from

| Source | What it gives | Notes |
|---|---|---|
| Loose chest `prop.chest` | **1 item**, rarity 45/35/17/3/0, + **10 XP** | 2 per 40×40 floor (1 × `spawn_scale` 2); blocks movement; bump to open (1 turn) |
| Hoard chest `prop.hoard` | **2 items**, Uncommon+ pool, weights 45/35/17/3/**1**, + **20 XP** | one on the last floor's farthest room (G30) |
| Monster death | gold pile only | `DeathService._drop_loot` |
| Champion hoard (dropped feature) | rarity 0/0/70/25/5, gold 8 × a standard kill | quality from the champion's level |
| Floor boss hoard (weekend floor 9) | 2 rolls at 0/0/0/70/30, **Mythic** quality, gold 16 × a standard kill | `data/levels/levels_bosses.tres` |
| Merchant encounter | 3 wares to buy at 125 % of value | 25 % of floors roll one encounter of 4 kinds |
| Altar encounter | 1 Rare/Epic gear (17/3) for 30 %/50 % of max HP | |
| Jewelled Box | 1 item of Uncommon+ from the floor's chest pool | opened in the bag |

- **Opening a chest** (UL1): the chest despawns, its gold goes to the purse at once, its items fall as a pile on the
  chest's cell so the rarity beam shows and the player chooses to take them; log "You open the chest: Long Sword, Gold
  ×3. (+10 XP)"; the opening sparkles in the best item's rarity colour (gold if only gold).
- **Loot beams** (MJ4/UL18, `scripts/view/fx/loot_aura.gd`): every pile holding Uncommon+ gets a dithered light column
  in its rarity colour, bigger by tier; Rare+ flares with a ring of motes and a chime when first seen and lights the
  floor around; Legendary is the tallest. Common and gold: no beam.

### 1.9 Tooltips (items)

`scripts/ui/tooltips/item_tooltips.gd` (UI_DESIGN 5.6.1, 19.2, 34.7, UL3): icon + name in rarity colour (+ " ×N"),
subtitle "UNCOMMON SWORD · RIGHT HAND" / "COMMON POTION · STACK 2/3", quality numeral pip; requirement lines (met/unmet,
"(you have 12)"); "Scaling: STR A · DEX D"; effect lines (stat grants, "Basic attack: Sword Strike" + "6 Slashing ·
crit 5%", "Grants: Fireball" + live summary, "Passive: …"; use lines "Drink: heals 30% HP"); PROPERTIES ("Name:
effect", damage factor "(cap 40%)"); LEGENDARY powers; IF EQUIPPED deltas or "CAN'T EQUIP: Requires level 20";
description; footer with the default action and its turn cost; Shift shows the worn item's tooltip side by side. Each
line takes its stat's/element's colour and a 14×14 stat icon (UL3, `assets/icons/stats/`).

### 1.10 DyingHero contrast (what BE replaces)

DH has no bag and no equipment slots: an entity holds a list of **artifacts** (`DH:Assets/Scripts/Map/MapElementEquipment.cs`,
`_maxArtifacts: 99` in `DH:Assets/Prefabs/MapElements/MapElementEntity.prefab`), each a MonoBehaviour with
Equip/Unequip behaviour (18 behaviours in `DH:Assets/Scripts/Artifacts/ArtifactBehaviour/`: DeathProtection, KillHeal,
KillsRaisesMaxHealth, ArmorPerRound, StatusAreaOnWalk, PiercingDamage…). A DH chest offers a **choice of 3 random
artifacts not already owned** (`DH:Assets/Scripts/Map/Actions/ChestOpenAction.cs` → `ArtifactDatabase.GetRandomArtifacts(3,
false, exclude)`); kills grant fixed XP/gold/artifacts straight to the killer (`DH:Assets/Scripts/Map/MapElementDrops.cs`);
gold is a wallet int (`MapElementWallet.cs`); no shop exists. DH's artifact behaviours are good candidates for BE
Legendary powers (coordinate with the DH reader).

---

## 2. Data & numbers

### 2.1 Capacities, stacks, counts

| Thing | Value | Source |
|---|---|---|
| Bag slots | 25 (UI 5×5, slot 36×36 px, 2 px gap at DD's 32-px art) | `scripts/core/defs/inventory_limits.gd`, `bag_tab.gd` |
| Shared stash (dropped) | 50 (+20 with the hall's vault) | same |
| Hotbar | 9 | same, `hotbar_model.gd` |
| Equipment slots | 10 | `scripts/core/items/equipment.gd` `SLOT_COUNT` |
| Gold stack | 999 (but the hero's gold goes to the purse) | `data/items/item_gold.tres` |
| Potion stack | 5 (port Health Potion and Respec 3) | `tools/content/tables/slots.tsv`, `data/items/item_healthpotion.tres` |
| Scroll / food / dart, stone, tomahawk / net / valuable / box | 5 / 9 / 10 / 5 / 99 / 10 | `slots.tsv` `stack` |
| Gear | 1 (no StackableFacet) | `ItemDef.max_stack()` |
| Item definitions | 743 (+ `gear_rules.tres`) in `data/items/`: 698 generated `it_*` from `items.tsv`, 33 hand-owned `it_*` (Unity port catalog), 12 `item_*` (kit/demo items) | `data/items/` |
| Item types | 77 rows in `slots.tsv` | |
| Affixes | 54 (28 prefixes, 26 suffixes) | `data/smith/props/prop_*.tres` |
| Chest pool / hoard pool / Market goods pool | 621 / 577 / ≈526 entries (531 item refs in the Market file minus its 5 supply rows) | `data/entities/prop_chest.tres`, `prop_hoard.tres`, `data/market/market_rules.tres` |

### 2.2 Equipment slots and categories

| `EquipSlot` (save key) | Display | Accepts (`SlotCategory`) |
|---|---|---|
| RIGHT_HAND (`right_hand`) | Right hand | MAIN_HAND, EITHER_HAND, TWO_HANDED |
| LEFT_HAND (`left_hand`) | Left hand | OFF_HAND, EITHER_HAND, (TWO_HANDED drop, held in the right) |
| HEAD / CHEST / CAPE / NECKLACE / GLOVES / BOOTS | own names | same-named category |
| LEFT_RING, RIGHT_RING | Left/Right ring | RING (left first) |

Source: `scripts/core/enums.gd` (EquipSlot, SlotCategory, `_SLOT_KEYS`, `_SLOT_NAMES`),
`scripts/core/items/facets/equippable_facet.gd` `slots_for`, `category_rule`.

### 2.3 Turn costs (DECISIONS G20; all `Action`s cost a turn, `scripts/core/turns/action.gd`)

| 1 turn | Free |
|---|---|
| use/read/drink/eat/throw/apply/open an item, equip, unequip, move worn item to the other hand/ring, drop, explicit pickup, open a chest (bump) | bag move/merge/swap/split/sort, hotbar edits, attribute allocation, opening windows; auto-pickup is part of the move |

### 2.4 Rarity table

| Rarity (`Enums.Rarity`) | Colour (RarityPalette) | Chest weight | Hoard weight | Affixes (SmithRules data) | Affix tier | Base-stat factor | Dmg-factor cap | Extra attribute need | Main grade | Value band (gold) |
|---|---|---|---|---|---|---|---|---|---|---|
| 0 Common | (0.70,0.70,0.70) ≈ #B3B3B3 grey | 45 | 45 (falls up to Uncommon: pool has no Common) | 0, +25 % chance of 1 | T1 | ×1.00 | +10 % | +0 | family's | 14–24 |
| 1 Uncommon | (0.30,0.80,0.30) ≈ #4DCC4D green | 35 | 35 | 1 | T2 | ×1.05 | +15 % | +2 | family's | 42–70 |
| 2 Rare | (0.30,0.55,0.95) ≈ #4D8CF2 blue | 17 | 17 | 2 (prefix + suffix) | T3 | ×1.10 | +20 % | +4 | family's | 100–130 |
| 3 Epic | (0.70,0.35,0.90) ≈ #B359E6 purple | 3 | 3 | 3 | T4 | ×1.15 | +30 % | +7 | one letter better | 240–250 |
| 4 Legendary | (1.00,0.60,0.10) ≈ #FF991A orange | **0** | **1** | 3 + own powers | T5 | ×1.25 | +40 % | +10 | one letter better | 480–520 |

Sources: `scripts/core/defs/rarity_palette.gd`; `data/config/combat_rules.tres` `rarity_weights = (45,35,17,3,0)`;
`data/entities/prop_hoard.tres` `loot_weights = (45,35,17,3,1)`; `data/smith/smith_rules.tres` `rarity_counts =
(0,1,2,3,3)`, `rarity_extra = (0.25,0,0,0,0)`, tiers default `(1,2,3,4,5)` (`scripts/core/smith/smith_rules.gd`);
`data/items/gear_rules.tres` `rarity_factors`, `rarity_caps`, `rarity_extra = (0,2,4,7,10)`, `rarity_grade_step =
(0,0,0,1,1)`; value bands `tools/content/tables/bands.tsv`. Effective hoard odds ≈ Uncommon 79 %, Rare 17 %, Epic 3 %,
Legendary 1 % per roll (RarityPick fallback). Other weights: champion hoard `(0,0,70,25,5)`
(`data/champions/champions_rules.tres`), floor-boss hoard `(0,0,0,70,30)` (`data/levels/levels_bosses.tres`), altar
`(0,0,17,3,0)` (`data/encounters/encounters_rules.tres`), Market goods = chest weights.

**Rarity pick** (`scripts/core/items/rarity_pick.gd`): one `pick_weighted` over the 5 weights; if the pool has no item
of that rarity, the nearest rarity **below** with candidates, else the nearest **above**; then one uniform `next_int`
among that rarity's candidates in pool order; a `skip` set avoids duplicates (merchant/Market shelves).

### 2.5 Quality table (`data/items/gear_rules.tres`, `scripts/core/items/item_quality.gd`, DECISIONS LV16–LV20)

| q | Name | Level (= level requirement) | Medium Common weapon Attack | Attribute need (+ rarity extra) | +attribute on attribute grants | Armour Max HP growth ×((5+L)/6) | Value factor 1.045^(L−1) | Drop band that gives it |
|---|---|---|---|---|---|---|---|---|
| 0 | Basic | 1 | 3 | 5 ("none") | +0 | ×1.00 | ×1.00 | band low < 10 |
| 1 | Fine | 10 | 12 | 13 | +0 | ×2.50 | ×1.49 | 10–19 |
| 2 | Superior | 20 | 22 | 20 | +1 | ×4.17 | ×2.31 | 20–29 |
| 3 | Masterwork | 30 | 32 | 28 | +1 | ×5.83 | ×3.58 | 30–39 |
| 4 | Exalted | 40 | 42 | 35 | +2 | ×7.50 | ×5.57 | 40–49 |
| 5 | Mythic | 50 | 52 | 43 | +2 | ×9.17 | ×8.64 | 50–59 (and every floor-boss hoard) |
| 6 | Ancient | 60 | 62 | 50 | +3 | ×10.83 | ×13.42 | 60–69 |
| 7 | Primal | 70 | 72 | 58 | +3 | ×12.50 | ×20.84 | 70–79 |
| 8 | Celestial | 80 | 82 | 65 | +4 | ×14.17 | ×32.37 | 80–89 |
| 9 | Divine | 90 | 92 | 73 | +4 | ×15.83 | ×50.27 | 90+ |

**Drop quality roll** (`ItemQuality.roll`): base q = floor(band's lowest level / 10) clamped 0–9; one `next_float` r on
the `quality:<f>` stream: r < 1/6 → q−1; r < 1/6 + 1/20 → q+1; else q (clamped). No band → Basic, no draw.

### 2.6 Formulas (all integer roundings are "half up" = `floor(x + 0.5)` unless noted)

| What | Formula | Source |
|---|---|---|
| Weapon Attack (striking weapon or launcher, first Attack grant) | round((2 + qLevel) × weight × rarityFactor) + the make/row's flat extra at Basic; weight light 0.8 / medium 1.0 / heavy 1.2 | `ItemQuality.attack_for`, `ItemForge._bases` |
| Armour Max Health (first Max HP grant) | round(typeBasis × rarityFactor × (5 + qLevel)/6) + extra | `ItemQuality.health_for` |
| Magic staff Spell Power | the quality's medium Attack (3 at Basic) + the row's extra | `ItemForge.spell_power_at` |
| Attribute grants (STR/DEX/INT/WIL/VIT, base and affixes) | + floor(q / 2) | `ItemQuality.attribute_bonus` |
| Requirement | level = qLevel (Basic 1); attribute = round(5 + 0.75 × q × 10) + rarityExtra, shown only if > 5; attribute = type's `requires` (weapon: first grade's) | `ItemQuality.requirement`, `scripts/core/items/requirements.gd` |
| Flat-share affix (Sharp, Sturdy, Vigour, Mighty/Keen Attack, Stalwart/Titan Max HP, Vampiric, Thorns, element brands) | max(1, round(share_T × basis)), share T1–T5 = 10/15/20/25/30 %; basis = item's own Attack (weapons, brands, Vampiric) or Max HP (armour, Thorns), else the quality's unit (Attack 2 + qLevel; Max HP 4 × (5+L)/6) | `ItemForge._prop_amounts` |
| Legendary own powers | brand / vampiric = max(own, round(0.40 × Attack basis)); guard = max(own, round(0.40 × 0.25 × Max HP basis)); factors, resists, frenzy, regen = base's own | `ItemForge._legendary_power`, `GUARD_SHARE` |
| Damage factors on one item | add up (not multiply), capped at the rarity cap; factors of *different* worn items multiply | `ItemForge._capped_factors` |
| Weapon grade bonus | Σ (attacker's final attribute × grade %): S 6, A 5, B 4, C 3, D 2, E 1 % per point; Epic/Legendary main grade one letter better | `scripts/core/items/grades.gd`, `gear_rules.tres` |
| Weapon strike damage | (skill base + Attack × 1.0) × (1 + grade bonus); non-graded skills use GameRules % (STR/DEX 4 %, INT 5 %, WIL heal 5 % a point) | `combat_formulas.gd`, `data/config/combat_rules.tres` |
| Armour stat | each point stops 5 % of a physical hit, cap 50 % | `GameRules.armour_pct/armour_cap` |
| Item value (rolled) | max(1, round(base × (100 + 15 × Σtiers + 10 × smithLevel)/100 × 1.045^(qLevel−1))); plain item = base value | `ItemForge.value_for`, `SmithRules` |
| Base value placement (content tool) | value = bandLow + (bandHigh − bandLow) × clamp((power − powerLow)/(powerHigh − powerLow)); power = Σ flat grants of the band's stats × weights (Armour counts 2 Max HP), × 0.8 for two-handers | `tools/content/tables_items.gd` `value_of`, `bands.tsv` |
| Merchant buy price | max(1, round(value × 125 / 100)) | `scripts/core/encounters/encounter_roll.gd` `price_of` |
| Market buy price (dropped) | max(1, round(value × (100 + news%) × jitter% / 10000)), jitter 90–110 | `scripts/core/market/price_book.gd` |
| Market sell price (dropped, reusable) | max(1, floor(value × 40 × (100 + news%) / 10000)); valuables sell for full value | `PriceBook.sell_price`, `MarketRules.sell_percent = 40` |
| Gold per kill | max(1, round(7.5 × 1.045^(level−1) × rankReward)); rankReward minion 0.3, standard 1, strong 2, elite 5, boss 20 | `scripts/core/levels/levels.gd` `gold_for`, `data/levels/levels_rules.tres` |
| Found gold | round_half_even(amount × (1 + Gold Find)) | `RunSession.found_gold` (`scripts/core/run/run_session.gd`) |
| Boss hoard gold | round(7.5 × 1.045^(L−1) × 16) (champion: × 8) | `BossRules.gold_at`, `ChampionRules.hoard_gold_kills` |
| Chest XP | flat 10 (chest), 20 (hoard); not level-scaled | `data/entities/prop_chest.tres`, `prop_hoard.tres`, `InteractAction` |

Worked numbers: gold per standard kill L1 = 8, L10 = 11, L20 = 17, L30 = 27; a level-50 boss kill ≈ 1297, its hoard
≈ 1037. A Rare base worth 115 with two T3 affixes (Σtiers 6) is worth 219 at Basic, 325 at Fine.

### 2.7 Item types (`tools/content/tables/slots.tsv`, 77 rows)

**Weapons** (category weapon; Attack at Basic: light Common 2, medium 3, heavy 4; Legendary medium 4, heavy 5):

| Type | Word | Hands | Weight | Basic / shot | Scales (grades) | Type extras by rarity C/U/R/E/L |
|---|---|---|---|---|---|---|
| dagger | Dagger | main | light | Stab | DEX A | Crit 2/3/4/5/6 % |
| rapier | Sword | main | medium | Stab | DEX B | — |
| sword | Sword | main | medium | Sword Strike | STR B | — |
| heavy_sword | Sword | main | heavy | Sword Strike | STR B | — |
| great_sword | Sword | two | heavy | Sword Strike | STR A | STR 1/1/2/2/3 |
| light_axe / axe / heavy_axe | Axe | main | light/medium/heavy | Chop | STR B | Crit Damage 10/15/20/25/30 % |
| great_axe | Axe | two | heavy | Chop | STR A | STR 1/1/2/2/3, Crit Damage 10–30 % |
| club / mace / heavy_mace | Club/Mace | main | light/medium/heavy | Smash | STR B | — |
| flail / heavy_flail | Flail | main | medium/heavy | Smash | STR B | — |
| hammer | Hammer | main | medium | Smash | STR B | — |
| great_flail / great_hammer / great_club | | two | heavy | Smash | STR A | STR 1/1/2/2/3 |
| spear | Spear | main | medium | Thrust | STR C · DEX C | — |
| polearm | Polearm | two | heavy | Thrust | STR C · DEX C | STR 1/1/2/2/3 |
| bladed_polearm, scythe | Polearm/Scythe | two | heavy | Chop | STR C · DEX C | STR 1/1/2/2/3 |
| whip | Whip | main | light | Lash | DEX B | — |
| quarterstaff | Quarterstaff | two | heavy | Smash | STR C · INT D | INT 1/1/2/2/3 |
| short_bow / long_bow | Bow | two | medium | Shoot / Long Shot | DEX A | DEX 1–5, STR from Epic |
| crossbow / hand_crossbow | Crossbow | two / main | heavy | Bolt Shot | DEX D | same |
| sling / greatsling | Sling | main / two | light / medium | Sling Shot | DEX C · STR D | same |
| blowgun | Blowgun | main | light | Needle Shot | DEX B | same |
| magic_staff | Staff | either | — (Spell Power = quality Attack) | none (Fists) + a spell | INT requirement | INT 1–5, Max Mana 2–8, Spell Power |

**Armour** (category armour; Max HP basis at Basic Common; requirement attribute):

| Type | Slot | HP basis | Needs | Armour pts C/U/R/E/L | Other |
|---|---|---|---|---|---|
| robe | chest | 5 | INT | 0 | INT 1–5, Max Mana 3–12, Spell Power 0/1/2/3/4, Mana Regen 0.5–2 |
| light_armour | chest | 8 | DEX | 1/1/2/2/3 | Evasion 2–6 % |
| mail | chest | 8 | DEX | 2/2/3/3/4 | — |
| heavy_armour | chest | 8 | STR | 3/3/4/4/5 | Evasion −3 % |
| dragon_armour | chest | 6 | DEX | 2/2/3/3/4 | per-base resistance passives |
| cap | head | 4 | DEX | — | DEX 1/1/2/2/3 |
| wizard_hat | head | — | INT | — | INT 1–5, Max Mana 2–8, Spell Power 0/1/2/2/3 |
| helmet | head | 4 | STR | 1 | — |
| buckler | off | 2 | STR | 1 | Evasion 2–6 % |
| shield | off | 4 | STR | 1/1/1/2/2 | Attack 0/1/1/2/3 |
| tower_shield | off | 4 | STR | 2 | Evasion −3 %, Attack 0/0/1/1/2 |
| cloak | cape | 4 | DEX | — | Evasion 2–6 % |
| gloves / gauntlets | gloves | 4 | DEX / STR | — | DEX 1/1/2/2/3 / Attack 1/1/2/2/3 |
| boots / greaves | boots | 4 | DEX / STR | — / 1 | Evasion 2–6 % / STR 0/0/1/1/2 |

**Jewellery** (category jewellery; no attribute requirement, level only): rings and amulets of might (STR 1–5, Attack
from Rare), agility (DEX, Attack from Rare), mind (INT, Max Mana from Rare), vitality (VIT, STR from Rare), power (Max
Mana 3–14, INT from Rare), fury (Attack 1–5, STR from Rare), ward (Max HP 2/3/4/5/8 + the base's resist/guard/regen
passive), ring of wizardry (INT + Max Mana).

**Arcana / use types**: tome, manual (book), wand, curio (wand use), rod (off hand, Max Mana 3–14, Mana Regen 0.5–2, INT
from Rare, grants a spell). **Supplies**: potion, scroll, food, dart, stone, tomahawk, net; **valuable**; **box**.

Makes (`makes.tsv`, DECISIONS CU13): orcish +1 Attack −1 DEX; elven +1 DEX; dwarven +2 Max HP. Base names also carry
make-grade words plain / Steel / Fine / Masterwork (78 bases start with "Fine"/"Masterwork", which collides with the
quality names: a Fine-quality "Fine Dagger" is named "Fine Fine Dagger").

### 2.8 Generated base counts by slot × rarity (`tools/content/tables/items.tsv`, 698 rows)

| Slot | Total | C | U | R | E | L |
|---|---|---|---|---|---|---|
| main hand weapons | 173 | 40 | 43 | 27 | 23 | 40 |
| two-handed | 85 | 14 | 19 | 20 | 15 | 17 |
| either (staves) | 13 | 1 | 3 | 2 | 3 | 4 |
| off hand (33 shields + 11 rods) | 44 | 7 | 14 | 14 | 5 | 4 |
| chest | 73 | 10 | 14 | 20 | 16 | 13 |
| head | 35 | 2 | 8 | 12 | 5 | 8 |
| cape | 8 | 1 | 1 | 1 | 0 | 5 |
| gloves | 12 | 3 | 3 | 3 | 1 | 2 |
| boots | 7 | 2 | 2 | 2 | 0 | 1 |
| ring | 45 | 6 | 8 | 16 | 10 | 5 |
| necklace | 34 | 4 | 7 | 12 | 4 | 7 |
| book (40 tomes incl. 7 legendary manuals, 10 technique manuals) | 50 | 14 | 19 | 10 | 0 | 7 |
| wand (13 wands, 17 curios) | 30 | 5 | 13 | 10 | 2 | 0 |
| potion / scroll / food / throw | 19 / 7 / 25 / 10 | | | | | |
| valuable / box | 27 / 1 | | | | | |
| **All** | **698** | 149 | 190 | 162 | 84 | 113 |

Chances per loose-chest roll (generated pool, 45/35/17/3/0, uniform inside a rarity): weapon 35 %, armour 20 %,
consumable 15 %, book/wand 14 %, jewellery 9 %, valuable 5 %, rod 2 %.

### 2.9 Basic attacks and launcher shots (`data/skills/skill_*.tres`, `tools/content/tables/spells.tsv`)

| Skill (id) | Used by | Base dmg | Crit | Range | Notes |
|---|---|---|---|---|---|
| Fists (`skill.fists`) | nothing in hand, staves, launchers' melee | 3 | 0 % | 1 | default basic (`loadout_default.tres`) |
| Sword Strike (`skill.swordbasic`) | swords, heavy and great swords | 6 | 5 % | 1 | |
| Stab (`skill.daggerbasic`) | daggers, rapiers | 5 | 15 % | 1 | |
| Chop (`skill.axebasic`) | axes, bladed polearms, scythes | 7 | 5 % | 1 | |
| Smash (`skill.macebasic`) | clubs, maces, flails, hammers, quarterstaff | 8 | 0 % | 1 | |
| Thrust (`skill.spearbasic`) | spears, polearms | 6 | 10 % | 1 | |
| Lash (`skill.whipbasic`) | whips | 5 | 10 % | 1 | |
| Shoot (`skill.shoot`) | short bows | 5 | 5 % | 5, LOS | aimed skill, DEX |
| Long Shot (`skill.shootlong`) | long bows | 8 | 5 % | 6, LOS | |
| Bolt Shot | crossbows | 7 | 10 % | 6, LOS | |
| Sling Shot | slings | 5 | 5 % | 5, LOS | |
| Needle Shot | blowguns | 3 + Poisoned 1 | 5 % | 4, LOS | |

All shots: 0 mana, 0 cooldown. Crit multiplier default 2.0 (`SkillDef.crit_multiplier`).

### 2.10 The 54 affixes, grouped by what they do

Roll rules (`ItemForge.roll`, `SmithRules.allowed`): only **gear** rolls affixes (EquippableFacet + category weapon,
armour or jewellery; rods are "arcana" and never roll). Allowed set = affixes whose `rolls_on` includes the item's
category **and** whose `min_rarity` ≤ the item's rarity. 1 affix → one weighted pick over all allowed; 2 → one pick
among allowed prefixes + one among allowed suffixes; 3 → plus one pick over all allowed not yet taken. **No affix twice
on one item; no exclusivity groups** (e.g. Fireproof + of Fire Resistance can stack). Tier = rarity (no draw). Weights:
stats 10, resistances 6, Vampiric/Thorns 6, brands and specials 4. Values T1/T2/T3/T4/T5; "share" = 10/15/20/25/30 % of
the basis (2.6) replaces the tier number. Data: `data/smith/props/prop_*.tres`, `tools/content/tables/properties.tsv`.

| Effect | Prefixes (rolls on; tiers) | Suffixes (rolls on; tiers) |
|---|---|---|
| Attack | Sharp (W; 1–5, share); Mighty (W; Attack share + STR 1/1/2/2/3); Keen (W; Attack share + DEX 1/1/2/2/3) | — |
| Strength | (Mighty, Stalwart) | of the Bear (W,A,J; 1–5); of the Tiger (W,J; STR 1/1/2/2/3 + DEX 1/1/2/2/3); of the Titan (A,J; STR 1/1/2/2/3 + Max HP share) |
| Dexterity | Swift (W,A,J; 1–5) | of the Fox (W,A,J; 1–5) |
| Intellect | Sage (W,J; INT 1/1/2/2/3 + Max Mana 1/2/3/5/6) | of the Owl (W,A,J; 1–5); of the Magi (W,J; INT 1/1/2/2/3 + Max Mana 1/2/3/5/6) |
| Willpower | Devout (W,A,J; 1–5) | of Faith (W,A,J; 1–5) |
| Vitality | Hale (A,J; 1–5) | of the Ox (A,J; 1–5) |
| Max Health | Sturdy (A; 3/5/8/12/16, share); Stalwart (A; Max HP share + STR 1/1/2/2/3) | of Vigour (W; 3/5/8/12/16, share) |
| Max Mana | Arcane (W,A,J; 2/4/6/9/12) | of Wisdom (A,J; 2/4/6/9/12) |
| Spell Power | Mystic (W,J; 1/1/2/3/4) | — |
| Armour | Guarding (A; 1/1/2/2/3; w4) | of Protection (J; 1/1/2/2/3; w4) |
| Evasion | Elusive (A,J; 2/3/4/5/6 %) | — |
| Crit Chance | — | of Precision (W,J; 2/3/4/5/6 %) |
| Crit Damage | Deadly (W; 10/15/20/25/30 %) | — |
| Health Regen | Regenerating (A,J; 2/2/2.5/2.5/3.33 per 10 turns; **Rare+**; w4) | — |
| Mana Regen | — | of Clarity (A,J; 0.5/1/1/1.5/2 per 10 turns) |
| Resist one element | Fireproof, Frostproof, Insulated (lightning), Antivenom (poison), Warded (shadow), Blessed (holy) (A,J; 10/15/20/30/40 %; w6) | of Fire / Cold / Lightning / Poison / Shadow Resistance (A,J; same; w6) — no holy suffix |
| Resist all | — | of Resistance (J; 4/6/8/10/12 %; **Rare+**; w6) |
| Element brand (extra hit on each basic hit) | Flaming, Freezing, Shocking, Venomous (poison), Draining (shadow), Holy (W; 1–5, share; **Rare+**; w4) | — |
| Condition brand (stacks per basic hit) | — | of Burning (burn), of Frost (weakened), of Venom (poisoned) (W; 1/1/2/2/3 stacks; **Rare+**; w4) |
| Damage factor (all hits) | — | of Slaying (W,J; +5/10/15/20/25 %; **Rare+**; w4) |
| Lifesteal | Vampiric (W; heals 1/1/2/2/3 per basic hit that lands, share; **Rare+**; w6) | — |
| Reflect | — | of Thorns (A; 1–5 damage to an adjacent melee attacker, share; w6) |
| Sneak damage (stealth, dropped) | — | of the Cat (W,A,J; 10–30 %) |
| Gold Find | — | of Greed (J; 10–30 %) |

(W = weapons, A = armour incl. shields, J = jewellery.) The passive affixes use passive templates in
`scripts/core/combat/passives/` (BrandPassive, VampiricPassive, ThornsPassive, ResistPassive, DamageFactorPassive,
GuardPassive, RegenPassive) copied per item with the tier's numbers (`PassiveDef.tiered`).

### 2.11 Legendaries (`items.tsv` rarity `legendary`, DECISIONS CU15, LV19)

113 bases (61 weapons, 33 armour pieces, 12 jewels, 7 manuals), values 480–520, one per DCSS artefact drawing. Own
powers by count: resistances 49, damage factor (110–125 %) 31, element brands 28, guards 12, condition brands 4, frenzy
4 (Enraged once at half HP), vampiric 3, thorns 1; 12 are stat-only; **20 grant or teach a spell** (13 worn + 7
manuals). Examples: Axe of Woe (great axe, factor 125), Sword of Power (factor 120), Vampire's Tooth (dagger, DEX 2,
vampiric 2), Sceptre of Asmodeus (heavy mace, fire brand 4, resist fire 20 %, grants Fire Storm), Arga (axe, Max HP 8,
DEX 1, guard 1). They appear only in the hoard (weight 1), champions' hoards (5) and boss hoards (30); never in loose
chests or the Market.

### 2.12 Consumables (full list) and other non-gear

**Potions** (stack 5; drink = self cast, no cooldown; buffs are stacked conditions that lose 1 stack a turn, so they fade):

| Potion | Rarity | Value | Effect (`spells.tsv`, `conditions.tsv`) |
|---|---|---|---|
| Health Potion (`item.healthpotion`, stack 3) / Potion of Healing (`it.heal`) | C | 12 | heal 30 % Max HP (`skill.potionheal` percent 30) |
| Potion of Heal Wounds | U | 20 | heal 35 % |
| Potion of Greater Healing | R | 35 | heal 50 % |
| Potion of Mana / of Magic | C / U | 14 / 28 | restore 30 % / 50 % Max Mana |
| Potion of Restoration | U | 25 | 25 % HP + 25 % mana |
| Potion of Regeneration | U | 22 | Regenerating ×6 (heal 1 per stack per turn, fading) |
| Potion of Might / Agility / Brilliance | U | 20 each | Might / Agility / Brilliance ×5: +1 Attack / DEX / INT per stack, fading |
| Potion of Heroism | R | 32 | Might ×3 + Agility ×3 |
| Potion of Resist Fire / Cold / Insulation / Resist Poison / Resist Shadow | C | 15 each | ×8 stacks, +5 % resist per stack, fading (40 % → 0) |
| Potion of Curing | C | 16 | cleanse harmful conditions |
| Potion of Invisibility | R | 30 | Hidden ×3 (enemies lose track; stealth feature) |
| Potion of Protection | U | 22 | Guarded ×4 (each hit taken reduced) |
| Potion of Statue Form | R | 30 | ×6: +2 Max HP and guard 0.5 per stack |
| Respec Potion (`item.respec`) / Potion of Respec (`it.respec2`) | U | 60 | refund all allocated attribute points |

**Scrolls** (stack 5; cast a hero spell for free, used up): port Scroll of Fireball, Scroll of Fire, Scroll of Frost
(18 each); Scroll of Lightning (Lightning Bolt, U, 24), of Poison (Poisonous Cloud, U, 22), of Teleportation (Phase
Shift, C, 18), of Blinking (Controlled Blink, U, 20), of Magic Mapping (U, 25), of Remove Curse (C, 15), of Immolation
(Ring of Flames, U, 26).

**Food** (stack 9; Eat = flat self heal, values 2–8): Apple 4 HP, Apricot 3, Banana 4, Beef Jerky 6, Marrow Bone 3,
Wedge of Cheese 6, Choko 4, Raw Meat 8, Rotten Meat 3, Mixed Fruit 5, Grapes 3, Honeycomb 10 (U), Lemon 3, Royal Jelly
15 (U), Lychee 4, Meat Ration 12 (U), Orange 4, Pear 4, Piece of Ambrosia 15 (U), Slice of Pizza 10 (U), Rambutan 4,
Sausage 8, Snozzcumber 6, Strawberry 3, Sultanas 3; port Stale Bread 5 HP (value 3).

**Throwing stacks** (stack 10, net 5; aimed, used one at a time, DEX scaling except Large Rock STR): Elven Darts (6,
r6, crit 10 %), Orcish Darts (4 + Poisoned 1, r5), Large Rock (7, r3), Throwing Stone (4, r5), Lead Shot (5, r5),
Tomahawk (6, r4), Bronze Tomahawk (7), Steel Tomahawk (8), Silver Tomahawk (8 holy), Throwing Net (Stunned 2, r4).

**Valuables** (stack 99; sell at full value, no use): 27 runes/gems/orbs from 18 (Cracked Stone) to 120 (Diamond, Rune
of Zot) + port Gemstone 40. **Jewelled Box** (U, stack 10, value 55): opens into 1 Uncommon+ item.

**Arcana** (BE v1 drops them): 40 tomes + 10 manuals (+ port Book of Heal, Tome of Healing, Tome of Frost at 70), 13
wands (cost their spell's mana) + 17 curios (cost 4–8 mana), both never used up (port Wand of Fireball / Wand of Fire
130), 13 magic staves + the port Fire Staff, 11 rods.

### 2.13 Starting kits (`data/heroes/class_*.tres`, granted once at profile creation)

| Class | Kit |
|---|---|
| Warrior | Sword, Round Shield, Scale Mail, Health Potion ×2, Stale Bread, Respec Potion, Gold |
| Archer | Hunting Bow, Animal Skin, Leather Cloak, Health Potion ×2, Stale Bread, Respec Potion, Gold |
| Rogue | Knife, Orcish Leather Armour, Leather Cloak, Orcish Darts ×10, Health Potion ×2, Respec Potion, Gold |
| Mage | Fire Staff, Cloth Robe, Pointed Hat, Health Potion, Respec Potion, Gold |
| Cleric | Iron Mace, Round Shield, Acolyte's Robe, Health Potion, Respec Potion, Gold |
| Warlock | Quarterstaff, Cloth Robe, Potion of Mana ×2, Health Potion, Respec Potion, Gold |
| Adventurer (legacy) | Sword, Fire Staff, Health Potion, Gold, Scroll of Fireball, Wand of Fireball, Book of Heal, Ironweave Vest, Respec Potion |

Kits and Market goods are always plain (no affixes, SM4); merchant wares and chest/hoard loot roll affixes and quality.

### 2.14 Port hand-owned values (DECISIONS MK2)

Weapons: Iron Dagger 15, Sword 20, Short Sword 22, Short Bow 24, War Spear 46, Long Sword 48, Great Mace 50, Long Bow
52, Battle Axe 105, Assassin's Whip 110, Elven Bow 115, Fire Staff 120, Runed Sword 240. Armour: Leather Boots 14, Iron
Helmet 18, Leather Armour 20, Wizard Hat 42, Steel Gauntlets 44, Ring Mail 45, Tower Shield 50, Cloak of Shadows 100,
Boots of Striding 100, Robe of Power 110, Ironweave Vest 115, Plate Armour 120. Jewellery: Ring of Protection 50, Ring of
Strength 55, Ring of Wizardry 115, Amulet of Vigour 125, Amulet of the Magi 250. (Some port items use PERCENT stat
grants, e.g. Ironweave Vest STR +20 %, DEX +10 %.)

### 2.15 Other constants

- Stats an item can touch (`data/stats/`, 17): `stat.attack`, `stat.str`, `stat.dex`, `stat.int`, `stat.wil`,
  `stat.vit`, `stat.maxhp`, `stat.maxmana`, `stat.spell_power`, `stat.armour`, `stat.evasion` (cap 0.5), `stat.crit`,
  `stat.crit_damage`, `stat.mana_regen`, `stat.hp_regen` (both per 10 turns), `stat.sneak`, `stat.gold_find`. Elements
  (7): slashing (physical), fire, cold, lightning, poison, shadow, holy.
- Derivations (`data/config/combat_rules.tres`): STR +1 Max HP/pt, VIT +3 Max HP/pt, INT +1 Max Mana/pt, WIL +0.25 Mana
  Regen/pt. Attribute points per level: 2 (`skill_points_per_level` in `data/config/progression.tres`; the respec potion
  refunds these through `SkillPoints`).
- StatGrant mod types: FLAT (+4), PERCENT_ADD (0.2 = +20 %), PERCENT_MULT (0.5 = ×1.5) (`scripts/core/defs/stat_grant.gd`).
- Seeded streams (`scripts/core/util/seed_service.gd`): `loot:<f>` (which items), `props:<f>` (affixes), `quality:<f>`,
  `box`, `encounter`; one stream per floor so a change in one never shifts another.
- Loot beam sizes (DD 32-px cells): half-width × height Uncommon 3×28, Rare 4×40, Epic 5×52, Legendary 6×64 px
  (`loot_aura.gd` `BEAM_HALF_WIDTHS`, `BEAM_HEIGHTS`); Rare+ light 1.5–2.5 cells, at most 4 lights.

---

## 3. Code map

### 3.1 Core simulation (`scripts/core/**`, pure RefCounted/Resource, deterministic)

| File (lines) | Role | Depends on |
|---|---|---|
| `scripts/core/defs/item_def.gd` (79) | `ItemDef extends Definition`: rarity, type_name, is_currency, world_texture, doll_texture, value, category (Market), facets[]; runtime `base_item` + `mods` for rolled items; `facet()`, `max_stack()`, `equippable()`, `quality()`, `plus()` | Definition, facets |
| `scripts/core/items/facets/item_facet.gd` (12) + `stackable_facet.gd` (7), `equippable_facet.gd` (268), `usable_facet.gd` (55), `mana_cost_facet.gd` (19), `teaches_skill_facet.gd` (21), `respec_facet.gd` (13), `box_facet.gd` (68) | capabilities by composition (no item subclasses); `describe()` tooltip lines; EquippableFacet holds category, granted_skills/stats/passives, attribute, grade_attributes/grades, requirement_attribute, weight_class, health_basis, spell_power_main | SkillDef, StatGrant, PassiveDef, ItemUse |
| `scripts/core/items/item_stack.gd` (24) | def + count + run-unique uid (process counter) | — |
| `scripts/core/items/inventory.gd` (529) | fixed slots; add/add_stack/remove_from/remove_def/move/split/sort/transfer/place/clone; room_for, count_of; records | ItemForge (records), ItemMods.same_item |
| `scripts/core/items/equipment.gd` (692) | 10 slots, legality, two-hander, equip/unequip/move, exact grants, Stat.batch swaps, basic-attack override, preview, records | Entity (stats, skills, passives), StatModifier, Stat, GameRules.derivations |
| `scripts/core/items/item_use.gd` (322) | classify/kind/verb/refusals, heal helpers, describe_item | EquipAction, SkillCircles, SkillPoints (run.points), BoxFacet, CastValidator (via action) |
| `scripts/core/items/item_mods.gd` (180) | a rolled item's affixes + tiers, smith `plus`, `quality`, unknown records; key(), same_item(), records `props`/`plus`/`q` | PropertyDef, PlayerProfile.clean_value |
| `scripts/core/items/item_forge.gd` (561) | builds the per-item ItemDef (name, value, forged EquippableFacet), rolls affixes, property/legendary tooltip lines, level bonus | SmithRules, GearRules, ItemQuality, PropertyDef, passives, CombatText, Num |
| `scripts/core/items/gear_rules.gd` (104) + `data/items/gear_rules.tres` | all quality/rarity/grade/requirement numbers (id `gear.rules`) | — |
| `scripts/core/items/item_quality.gd` (185) | quality names/levels, attack_for, health_for, attribute_bonus, attribute_need, requirement, value_factor, roll, roll_stacks | GearRules, FloorBands, SmithRules.is_gear |
| `scripts/core/items/grades.gd` (58) | weapon letter grades and their damage bonus, "STR A · DEX D" text | GearRules, CombatFormulas |
| `scripts/core/items/requirements.gd` (122) | requirement refusals and tooltip lines; base attributes of an entity / hero profile / guild member | ItemQuality, PlayerProfile, PlayerBuilder, HeroRules, CompanionRecord, GuildConfig |
| `scripts/core/items/rarity_pick.gd` (56) | rarity-then-item weighted pick with fallback and skip | SeededRng |
| `scripts/core/items/hero_gear_ops.gd` (292) | between-runs gear/stash commands on the profile (**dropped feature**) | Inventory, Equipment, Requirements, PlayerProfile |
| `scripts/core/smith/property_def.gd` (170) | `PropertyDef` = one affix (prefix/suffix, categories, effect STAT/VAMPIRIC/THORNS/PASSIVE, stat, stat_2, 5 values, values_2, weight, min_rarity, share_percent, passive template) | StatDef, PassiveDef, EquippableFacet text helpers |
| `scripts/core/smith/smith_rules.gd` (150) + `data/smith/smith_rules.tres` | **the affix pool and rarity counts/tiers live here**, mixed with the smith's upgrade/salvage numbers; `is_gear`, `allowed`, `count_for`, `extra_for`, `tier_for` | PropertyDef, GearRules |
| `scripts/core/defs/inventory_limits.gd` (11), `rarity_palette.gd` (23), `stat_grant.gd` (11), `spawn_table.gd` (20), `spawn_entry.gd` (9), `entity_template.gd` (87: `drop_item`, `drop_count`, `loot_pool`, `loot_rolls`, `loot_weights`, `interact_xp`, `open_texture`), `game_rules.gd` (71: `rarity_weights`) | small defs | — |
| `scripts/core/entity/item_piles.gd` (319) | piles: landing cell, drop/merge, pick_up/take_into_bag, texts, PICKUP events | RunSession (factory, recorder, add_gold/add_found_gold, tracker, codex, feats), DungeonFloor occupancy, Dir8 |
| `scripts/core/turns/actions/use_item_action.gd` (143), `equip_action.gd` (243), `unequip_action.gd` (62), `drop_action.gd` (57), `pickup_action.gd` (42), `interact_action.gd` (145, chest opening), `move_action.gd` (84, auto-pickup) | the item actions | CastExecutor/CastValidator/CastPlan, SkillPoints, party (EquipAction.wearer_id) |
| `scripts/core/dungeon/spawner.gd` (518) | `roll_loot`, `loot_weights`, `chest_weights`, `smith_rules`, `roll_quality`, `quality_stream`, `spawn_on` (chest loot rolled at spawn), chest placement | SeedService streams, FloorBands, RarityPick, ItemForge, ItemQuality |
| `scripts/core/combat/death_service.gd` (206) `_drop_loot` + `scripts/core/levels/monster_levels.gd` `gold_of` + `scripts/core/levels/levels.gd` `gold_for` | monster gold drop | LevelRules |
| `scripts/core/levels/bosses.gd` `roll_hoard` + `boss_rules.gd` | boss hoard (2 rolls, 70/30, Mythic, gold × 16) | |
| `scripts/core/encounters/encounter_roll.gd` (222) `_roll_wares`, `price_of`; `encounters.gd` (264) purchase checks; `encounter_rules.gd` (45) | the wandering merchant (3 wares at 125 %) and the altar | MarketRules.goods_pool, RarityPick, ItemForge, Spawner.roll_quality |
| `scripts/core/market/price_book.gd` (40), `supply_def.gd` (20), `market_good.gd` (20), `market_rules.gd` (84) | prices (buy/sell/fee), fixed-price supply rows | MarketStock (news) |
| `scripts/core/combat/combat_formulas.gd` | weapon strike, grades, Attack to basic attacks | Grades, GearRules |
| `scripts/core/combat/passives/*.gd` (brand 87, damage_factor 68, regen 63, guard 55, resist 50, frenzy 50, vampiric 49, thorns 47, gold_ward 57, passive_def 53) | affix and legendary powers | HookRegistry, DamageService |

### 3.2 Presentation

| File (lines) | Role |
|---|---|
| `scripts/ui/windows/bag_tab.gd` (942) | Bag tab: paperdoll columns + 3× doll + try-on, 5×5 bag, caption, stat strip with equip preview, drags, context menus, 7×5 keyboard cursor, Sort |
| `scripts/ui/windows/item_commands.gd` (647) | turns UI intents into actions/commands (equip, use, drop, split…) |
| `scripts/ui/windows/stash_tab.gd` (466) | stash (**dropped**) |
| `scripts/ui/framework/item_grid.gd` (254), `slot_view.gd` (959), `slot_payload.gd` (65), `drag_ghost.gd` (113), `drop_zone.gd` (89), `quantity_picker.gd` (260), `context_menu.gd` (489), `tooltip_*.gd`, `ui_spring.gd` (421) | reusable slot/grid/drag/tooltip framework |
| `scripts/ui/tooltips/item_tooltips.gd` (729), `item_text.gd` (256), `gear_preview_text.gd` (116) | item tooltips, summaries, rarity colour, preview strip |
| `scripts/ui/hud/hotbar_model.gd` (303), `hotbar.gd` (640) | the 9-slot bar |
| `scripts/view/fx/loot_aura.gd` (540) + shader | loot beams, flare, light |
| `scripts/view/entity_view.gd` `pile_texture`, `scripts/view/replay_player.gd` chest sparkles | pile sprite, open sparkles |

### 3.3 Content pipeline and data

- `tools/content/tables/items.tsv` (742 lines, 698 bases), `slots.tsv` (77 types), `bands.tsv` (value + 11 power bands),
  `makes.tsv` (3), `properties.tsv` (45 rows; the 9 originals are hand-owned `.tres`), `spells.tsv` (item casts:
  `skill.drink_*`, `skill.eat_*`, `skill.throw_*`, shots), `conditions.tsv` (potion buffs); README:
  `tools/content/tables/README.md` (column syntax, pools).
- Generators: `tools/content/tables_items.gd` (713: item_of, value_of, band_power, pools), `tables_properties.gd` (170),
  run by `tools/content/build_tables.gd`.
- Data: `data/items/` (743 items + gear_rules), `data/smith/props/` (54), `data/smith/smith_rules.tres`,
  `data/passives/passive_it_*` and `passive_<affix>` templates, `data/entities/prop_chest.tres`, `prop_hoard.tres`,
  `data/config/{combat_rules,limits,rarity,loadout_default}.tres`, `data/heroes/class_*.tres` (kits),
  `data/encounters/encounters_rules.tres`, `data/levels/{levels_rules,levels_bosses}.tres`.
- Tests worth porting: `tests/test_items_inventory.gd`, `test_items_equipment.gd`, `test_items_use.gd`,
  `test_items_facets.gd`, `test_items_props.gd`, `test_gear_quality.gd`, `test_market_loot.gd` (rarity frequencies over
  6000 rolls), `test_loot_aura.gd`, `test_tooltips_items.gd`, `test_windows_bag.gd`.

### 3.4 What a port copies (in order)

1. Defs/facets: `item_def.gd`, `item_stack.gd`, facets (Stackable, Equippable, Usable, Respec, Box), `stat_grant.gd`,
   `inventory_limits.gd`, `rarity_palette.gd`, the `Rarity`/`EquipSlot`/`SlotCategory`/`ItemUseKind`/`ItemCategory`/
   `Grade`/`Quality` enums from `enums.gd`.
2. `inventory.gd`, `equipment.gd` (needs Entity stats/skills/passives components with `Stat.batch`, `add_available`,
   `set_basic_override`, token-scoped passive grants).
3. `item_use.gd` + the five item actions + chest part of `interact_action.gd` + auto-pickup in `move_action.gd`.
4. Affixes: `property_def.gd`, a slimmed `smith_rules.gd` (→ affix rules), `item_mods.gd`, `item_forge.gd`, the 54 props,
   `gear_rules.gd`, `item_quality.gd`, `grades.gd`, `requirements.gd` (entity part), the passive classes.
5. Loot: `rarity_pick.gd`, `Spawner.roll_loot`/`chest_weights`, `item_piles.gd`, gold formula.
6. UI: bag tab + slot framework + item tooltips + hotbar + loot aura (rescaled).
7. Content tool + tables, re-pointed at BE art.

---

## 4. Coupling to dropped features (and how to cut it)

| Coupling | Where | Cut |
|---|---|---|
| **Affix pool lives in the smith** (dropped): `PropertyDef` under `scripts/core/smith/`, pool and rarity counts in `SmithRules` (`GameConfig.smith`); `ItemForge` takes a `SmithRules`; smith level `plus` in `ItemMods`, names " +N", value +10 %/level, `level_bonus`, `main_of`, `gold_for`, `chance_for`, `salvage_for` | `smith_rules.gd`, `item_forge.gd`, `item_mods.gd`, `spawner.gd` `smith_rules()` | Move `PropertyDef` to `items/affixes/`; replace `SmithRules` with an `AffixRules` resource holding only `properties`, `rarity_counts`, `rarity_extra`, `rarity_tiers`, `tier_value_percent`, `gear`; delete `plus` everywhere (or keep inert) |
| **Market**: `ItemDef.value`/`category` are documented as "the Market's"; merchant wares draw from `MarketRules.goods_pool`; `GearRules.market_weights`; news/jitter/reservations/estate sale/level bands; `SupplyDef` weekdays | `item_def.gd`, `encounter_roll.gd`, `price_book.gd`, `market_*` | Keep `value` + `category`; give traders their own pool/stock resource; keep `PriceBook.sell_price` logic without news; drop the rest |
| **Shared stash / profiles / meta save**: `InventoryLimits.stash_slots`, `InteractKind.STASH`, stash session in RunSession, `HeroGearOps`, StashTab, tooltip contexts STASH/BAG_IN_STASH, `Requirements.hero_attributes` (PlayerProfile, PlayerBuilder), `ItemMods.to_record_keys` (`PlayerProfile.clean_value`), `HotbarModel` persisting to profile prefs via SaveManager | many | Drop stash and HeroGearOps; keep `to_records`/`from_records` only if BE wants mid-run saves; hotbar persists in the run |
| **Guild / party members**: `EquipAction.wearer_id`, `member_beside`, `check_on`, `perform_on`, `member_need`; `Requirements.member_attributes` (CompanionRecord, GuildConfig); member belt logs in UseItemAction; GU2 treasury vs purse | `equip_action.gd`, `requirements.gd`, `use_item_action.gd` | Delete member paths; the purse is the only gold store |
| **Library codex, feats, run tracker**: `ItemPiles.take_into_bag` → `run.tracker.record_item`, `run.codex.note_find`, `run.feats.note_find`; `RunSession.note_used_up` | `item_piles.gd`, actions | Remove codex/feats; keep a tracker only if BE shows a run summary |
| **Multiple dungeon floors**: per-floor streams `loot:<f>`/`props:<f>`/`quality:<f>`; `FloorBands` band per floor → `ItemQuality.for_band`; chests placed per floor; hoard on the last floor; `landing_cell` avoids stairs/exit; `BoxFacet.roll` uses the floor's default biome chest; `ItemUse.open_reason` "Open it in a dungeon." | `spawner.gd`, `item_quality.gd`, `item_piles.gd`, `box_facet.gd`, `item_use.gd` | One world: streams keyed by world seed + source id (chest uid, monster uid); item level from the source/region; features = fountains, traders, structures |
| **Daily seeded dungeons / golden pins**: draw-count discipline (always 5-weight draw, separate streams) | everywhere in loot | Keep seeded determinism (cheap), drop pin tests |
| **Champions, Abyss, Colosseum, weekend dailies**: champion hoard weights, weekend `extra_rolls`, bouts drop nothing, Abyss quality | `spawner.gd`, `champions/*`, `death_service.gd` | Remove; reuse the "hoard" idea for BE elites/structure guardians |
| **Stealth**: `stat.sneak` (of the Cat, Cloak of Shadows, Assassin's Whip), `cond.hidden` (Potion of Invisibility) | props, items, conditions | Drop of the Cat or repurpose sneak damage as "damage vs unaware/fleeing"; Invisibility = monsters lose track |
| **Learning spells from items** (BE v1: items grant no skills): `TeachesSkillFacet` (tomes, manuals, `SkillCircles` requirement), `ManaCostFacet` + reusable `UsableFacet` (wands, curios), `EquippableFacet.granted_skills` on 33 worn bases (13 magic staves, 11 rods, 9 other Legendaries) and every launcher's shot (27 bases) | facets, `items.tsv` `skill` column, `slots.tsv` `skills` | Drop LEARN kind, wands/curios; strip non-basic granted skills; convert launcher shots into ranged basic attacks (section 5) |
| **Encounters** (merchant, altar, fountain, prisoner) placed 25 % per floor | `scripts/core/encounters/*` | Merchant → BE trader; fountain → BE fountain (cursed variant optional); drop prisoner/altar or reuse altar as a shrine |
| **Paperdoll doll layers** (`ItemDef.doll_texture`, try-on) | `item_def.gd`, `bag_tab.gd`, world view | If BE characters are single pre-drawn 128×128 sprites: drop the layers (keep the paperdoll *slots*) |
| **Gold Fire Ward** (port Fire Staff passive spends purse gold) and its currency text in `ItemUse.describe_item`/`_unusable_reason` | `item_use.gd`, `gold_ward_passive.gd` | Drop text and passive |
| **Respec potion** → `SkillPoints.respec()` (attribute allocation) | `item_use.gd`, `use_item_action.gd` | Keep only if BE keeps manual allocation (it does, as an option) |
| **Smith salvage** is the only way to destroy items | DECISIONS SM10 | With no salvage, BE needs drop/sell to free space (fine) |

---

## 5. Recommendations for Boss Extermination

**Reuse as-is (port with renames only)**

1. **Slot bag** (`Inventory` + `ItemStack`): 1 item = 1 slot, stacks, transactional ops, free management, sort,
   "never destroy" rule. It is tested, deterministic and already UI-backed. A Tetris footprint grid would be a new
   system (item w×h, placement search, rotation) with little value for a turn-based game; keep 1×1 for v1. Consider 25–30
   slots (an open world without a stash needs a little more room; quest items also take space).
2. **Equipment** (10 slots, categories, two-hander rules, exact grants, G10 batched swaps, equip preview, refusal texts,
   1-turn equip/unequip). Same slots for every character, as the brief asks.
3. **Rarity**: 5 tiers, palette colours, rarity-then-item pick with fallback (`RarityPick`), per-source weight tables.
4. **Affix engine**: `PropertyDef` + `ItemMods` + `ItemForge` (roll, forged per-item definition, naming "Prefix Base
   Suffix", value formula, tooltip lines) with counts 0(+25 %)/1/2/3/3 and tiers 1–5. Curate the 54 affixes to ~35–40
   (drop of the Cat; keep of Greed only if Gold Find stays; consider one exclusivity group per resistance element).
5. **Item piles + auto-pickup + chest-opens-to-pile (UL1) + loot beams** (`ItemPiles`, `InteractAction._open_chest`,
   `LootAura` scaled ×4 for 128-px cells): this is the core of the "juicy" Diablo feeling and fits an open map.
6. **Consumables pipeline** (`UsableFacet` casting a skill through the normal cast pipeline, refusals before any turn is
   spent, per-stack consumption, hotbar binding by id).
7. **Tooltips** (title in rarity colour, type/slot subtitle, requirement and scaling rows, PROPERTIES, LEGENDARY,
   IF EQUIPPED deltas, Shift compare) and the **hotbar model**.

**Adapt**

8. **Item level instead of floor bands.** DD's quality is "floor band → 10 named qualities 10 levels apart". BE has one
   map and probably a short level range per run (≈1–20/30): drive `ItemQuality`'s continuous formulas (`2 + level`,
   `(5 + level)/6`, `1.045^(level−1)`, `5 + 0.75 × level`) directly with an **item level** = the source's level (monster
   level, or the region's level by distance from the centre/biome), keep the 1/6-down / 1/20-up jitter, and either drop
   the quality names or show them as cosmetic bands every N levels. Avoid DD's "Fine Fine Dagger" collision (base names
   with Fine/Masterwork vs quality names).
9. **Requirements**: DD's attribute requirements read *base* attributes. With auto-distributed points by default, an
   attribute gate can lock a character out of its own drops; recommend **level-only requirements** (or none) in v1, or
   make the auto-distributor aware of worn/needed gear.
10. **Ranged weapons without granted skills**: turn each launcher's shot into its **ranged basic attack** (bump/click an
    enemy within range 4–6 with line of sight), keep Fists for adjacent targets or let the shot fire point-blank; staves
    become stat sticks (INT, Spell Power, Max Mana) with a melee basic; rods stay off-hand stat items; strip every other
    `granted_skills` entry (13 magic staves of which 4 Legendary, 11 rods, 9 other Legendaries; 33 worn bases in all).
11. **Loot sources for an open world** (new `DropTable` resource; DD has none): monster kills = gold by level × rank
    (DD formula) **plus** per-kind drop tables (guaranteed food for some creatures; % chance of a rarity-weighted roll
    from a pool for others; bosses/elites use hoard-like tables with Legendary weight); chests = DD chest (1 roll, 10 XP)
    and a gilded chest (2–3 rolls, Legendary weight 1, 20 XP) using BE sprites 19/20, scaled XP; side-quest rewards =
    fixed item or a roll at a better rarity table; traders. Note DD's `drop_item`/`drop_count` path assumes gold (a
    leveled monster's count is computed by the gold formula), so it cannot be reused for food as-is.
12. **Traders** from the merchant encounter + PriceBook: stock = N gear wares (rarity-weighted, no duplicates, affixes and
    quality rolled at the region's level) + fixed supply rows (healing/mana potions, food, a few scrolls) with limited
    stock; buy at 125 % of value; **sell to traders at 40 % (valuables 100 %)**; restock rule to decide. The merchant's
    refusals ("Not enough gold: you need N more.", "Make room in your bag first.") carry over. Gold has no other sink in
    BE (no smith/market/wages), so prices and gold-per-kill need a fresh economy pass.
13. **Consumables for v1**: keep healing potions (30/35/50 %), mana potions (30/50 %; add an energy variant if a
    character uses energy), Restoration, buff potions, Curing, food (flat heals; "creatures drop food" makes food the
    common heal), scrolls of Teleportation / Blinking / Magic Mapping (very useful on an open map; Magic Mapping should
    reveal a radius, not the whole world), throwing stacks; keep Respec only if manual allocation matters. Drop tomes,
    manuals, wands, curios (no item skills in v1). Consider whether potions need a cooldown (DD has none; only the turn).
14. **Legendaries**: keep the concept (fixed base + 3 T5 affixes + own power, cap 40 %) but rebuild a small BE list;
    DH's artifact behaviours (DeathProtection, KillHeal, KillsRaisesMaxHealth, StatusAreaOnWalk…) are natural BE
    Legendary powers.
15. **Content size vs art**: DD's 743 items ride on free 32-px DCSS art (one drawing per base). BE needs 128×128 art for
    anything on a cell (piles) plus inventory icons. Recommend a curated v1 of roughly 60–120 bases built from DD's type
    rows (`slots.tsv`: one row per type × rarity, makes) with affixes providing variety; a single-item pile shows the
    item's world sprite, a mixed pile a generic sack, gold a coin pile by amount (DD's `pile_texture` rule). The content
    generator (`tables_items.gd` + `.tsv`) is worth porting so balance stays in tables.
16. **Mimic and treasure creatures**: BE's mimic chest (monster 16), goblin with a sack of coins (monster 1) and potion
    flask creature (monster 15) need new behaviours (DD has none); the Jewelled Box mechanic (`BoxFacet`: an item that
    opens into rolled items) fits a "goblin's sack" drop.
17. **Quest items**: add an item flag/facet (quest id; not sellable; auto-removed on turn-in; maybe not droppable) and a
    "bring item back" check (`Inventory.count_of`/`remove_def` already exist).

**Drop**

18. Smith (upgrades, salvage, scrap), Market (news, jitter, reservations, estate sale, level bands), shared stash and
    `HeroGearOps`, members' gear/belts, Library/codex counters, feats, champion/Abyss/weekend/colosseum loot hooks,
    paperdoll doll layers, Gold Fire Ward, stealth-only stats, item-taught or item-granted skills.

---

## 6. Open design questions

1. Inventory: keep DD's 1-slot-per-item bag (recommended) or build a true Diablo footprint grid? How many slots (25)?
2. Gold: a purse number (DD) or a bag item? Keep the Gold Find stat and the of Greed affix?
3. Item level: what sets it in the open world (monster level, region ring around the centre, biome, turns elapsed /
   corruption)? Keep the 10 named qualities, rename them, or show only an item level?
4. Requirements: level only, level + attribute (DD), or none — given auto-distributed attribute points?
5. Affix counts and tiers per rarity: keep 0(+25 %)/1/2/3/3 and T1–T5? Which of the 54 affixes stay? Exclusivity groups?
6. Rarity weights per source: chests, gilded chests, normal kills, elites, structure guardians, side-quest rewards,
   trader stock. Do Legendaries exist in v1 and where do they drop (DD: only hoards)?
7. Ranged weapons: does a bow make the basic attack ranged (recommended) or stay a skill (contradicts "no item skills")?
   Can a ranged character still melee adjacent enemies? Do thrown consumables stay?
8. Casters' weapons: with spells coming from character abilities, what do staves/rods/wizard hats give (Spell Power,
   INT, Max Mana)? Is there an "energy" resource that needs its own stat, affixes and potions?
9. Which consumables exist in v1 (potions, food, scrolls, throwing, boxes, respec)? Do potions get a cooldown or a
   per-fight limit? Should food interact with the corruption timer (e.g. a hunger clock) or stay a plain heal?
10. Monster drops: which kinds "almost always drop food", which have varied pools, and how often does a normal kill
    drop an item (DD: never, gold only)?
11. Chests: how many per biome/region, how many rolls, XP per chest (DD flat 10/20), locked/trapped chests, mimics?
12. Traders: stock size, refresh (never / every N turns / per visit), buy price (DD 125 %), can players sell (DD 40 %)
    and at what rate, buyback? Do traders sell gear, consumables, or both?
13. Side-quest rewards: fixed items, rolled items, gold, XP? How do quest items behave (stack, drop, sell, slot use)?
14. Item piles in the open world: do they persist all run, despawn after N turns, or get picked up by monsters?
15. Does auto-pickup stay on every step (DD) or need a toggle/filter (e.g. never auto-pick Common gear)?
16. Boss loot: the boss kill ends the run (win), so does the boss drop anything? Do pre-boss structures/guardians drop
    hoards that power the player up for the fight?
17. Art budget: how many item bases in v1, one icon per base or per type with rarity tint, and what is drawn on a
    128×128 cell for a pile?
18. Item-swap turn cost: keep 1 turn per equip/unequip (DD) or make gear swaps free outside combat?
19. Should equipped gear be lost/kept between runs? (No meta in BE: presumably every run starts from the character's kit;
    define each character's starting kit as DD's classes do.)
20. Two DD naming collisions to avoid: base "grade" words (Fine/Masterwork) vs quality names, and "grades" meaning both
    make tiers (CU13) and weapon letter grades (LV18).
