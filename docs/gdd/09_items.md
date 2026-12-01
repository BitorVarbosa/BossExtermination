## §9 Items, Inventory & Loot

BE keeps DailyDungeon's item engine nearly whole: a 30-slot bag (one item or stack per slot), 10 equipment slots, five rarities with tiered affixes, six Legendaries with fixed powers, and loot that falls as glowing piles. Five things change. A numeric item level replaces DD's ten named qualities, requirements are level-only, bow shots become ranged basic attacks and no item grants a skill. Open-world sources are added: creature DropTables, chests by ring, traders and quest rewards.

### 9.1 The bag

- **30 fixed slots, drawn 6 × 5** [USER size, DD rules]. Each slot holds one item or one stack, with no footprints. Positions are stable and gaps are allowed. The header reads "BAG 23/30" (danger color when full).
- **Stacking:** the same item (same base, item level and affixes; DD `ItemMods.same_item`) stacks up to its stack size. Gear never stacks.
- **Pickup fill:** existing stacks are topped up in slot order, then the first empty slots fill. What does not fit stays on the floor: "Your bag is full: Plate Armor stays on the floor."
- **Transactional** [DD G21]: every operation completes or changes nothing, and items are never destroyed. Space is freed by dropping, selling or using items.
- **New-item dot** on items picked up since the window was last closed, until hovered [DD].

| Item kind | Stack |
|---|---|
| Gear (weapons, armor, jewelry) | 1 |
| Potions (all 10, Respec included) | 5 |
| Scrolls | 5 |
| Food | 9 |
| Coin Sack | 10 |
| Radiant Shard | 99 |
| Quest items | 10 |
| Gold | never in the bag: it goes to the purse (§9.3) |

**Sort** (free; Sort button or Shift+S) [DD `Inventory.sort`]: partial stacks merge first. Then items order by group (Weapons, Armor, Jewelry, Potions, Scrolls, Food, Valuables, Quest items), then rarity (highest first), name, item level (highest first), bigger stack and previous slot. Empty slots go last. The order is total, so sorting is deterministic.

| Free (no turn) | 1 turn [DD G20] |
|---|---|
| Move to an empty slot, merge, swap two bag slots, split (Shift-drag, quantity picker, default half), Sort | Use an item: Drink, Eat, Read, Open (§9.9-9.11) |
| Hotbar binding (§8.8) | Equip, unequip, move worn gear to another slot |
| Tooltips, Shift-compare, the Character window | Drop part or all of a stack on your cell (drag to the map, Shift picks the amount, Rare+ asks to confirm) |
| Auto-pickup, which is part of the step onto the pile | Pick up what a full bag left (G, or click your own cell) |
| Buy, sell and buy back while a trader's panel is open (opening it costs 1 turn; reopening it while still adjacent is free, §13) | Open a chest or big chest (bump, E or click, §9.14) |

A refused command costs nothing [DD G4]. Each refusal line is given next to its rule.

### 9.2 Equipment

| Slot | Accepts |
|---|---|
| Right hand | a one-handed weapon (Sword, Axe, Mace, Dagger, Spear) or a two-hander (Short Bow, Long Bow, Magic Staff). Its item sets the basic attack; an empty hand uses Fists |
| Left hand | a shield (Round Shield, Buckler). Blocked while a two-hander is held; the two-hander's icon shows there at 35 % |
| Head · Chest · Cape | Helmet, Wizard Hat · Robe, Leather Armor, Scale Mail, Plate Armor · Cloak |
| Necklace · Gloves · Boots | Amulet · Gloves · Boots |
| Left ring, Right ring | Ring, in either slot; Equip fills the left first |

- **Same 10 slots for every character** [USER]. Any character may wear anything.
- **No dual-wielding** [DD]: one-handed weapons fit only the right hand, and only shields fit the left.
- **Two-handers** (both bows and the Magic Staff) sit in the right hand and block the left. Equipping one displaces both hands. Equipping anything into either hand displaces a held two-hander [DD].
- **Default slot** (double-click, Enter or W): the first free legal slot, else the first legal one. Illegal drops are refused, never redirected [DD]: "A ring goes in a ring slot.", "A shield goes in the left hand.", "A weapon goes in the right hand.", "That needs both hands.", "That can't be equipped."
- **Displaced items** return to the bag; the first one takes the freed slot. Equipping is refused when they would not fit: "Your bag is full: make room for the Long Bow first." Unequipping into a full bag is refused: "Your bag is full: make room before taking it off." [DD]
- **Turn costs** (§4): equip 1, unequip 1, moving a worn ring to the other ring slot 1.
- **Exact grants, batched swaps** [DD F17, G10]: each slot's grants are revoked exactly on removal. A swap is applied in one batch per stat, so it never heals. At 40/60 HP, trading Leather Armor (Max HP 8) for Scale Mail (Max HP 14) gives 46/66.
- **Equip preview:** tooltips and the stat strip show every stat the item would change (derived Max HP and pool included) and the basic attack before and after (DD `Equipment.preview`; layout §15).
- **Requirements: level only** [sheet; §6.9]. An item of item level IL needs hero level ≥ max(1, IL − 2), so items of item level 3 or less show no requirement. An unmet item can be carried and sold, not worn: "Requires level 9: you are level 7." There are no attribute requirements.

### 9.3 Gold and the purse

- Gold is a number in the purse (DD `Entity.purse`), shown in the sidebar header. It never takes a bag slot, is never dropped and has no cap.
- On the floor gold is a coin pile (§9.14). Stepping on it moves it to the purse.
- **Found gold** (piles, chest gold, opened Coin Sacks) = round_half_even(amount × (1 + Gold Find) × run gold multiplier) [DD AT13, BE multiplier]. Gold Find comes only from the "of Greed" affix (jewelry, +10 to 30 %).
- **Quest gold** = §13's reward × run gold multiplier. Gold Find does not apply, since a payment is not a find.
- **Run gold multiplier:** 1.00. The Hunter's Gamble makes it ×1.10 (§3) and a Pyraxis hunt ×1.25 on found gold (§12); a Random hunt that draws Pyraxis gets ×1.375 on found gold. Trader sales are never multiplied.
- **Starting purse:** 0 gold; the kits carry none (§5).
- **Sinks:** traders only (§13): gear wares, supply rows and rumors.

*Example.* A level-7 Standard kill leaves a 10-gold pile. A Ranger wearing an Amulet of Greed (T3, +20 %) on a Random hunt that drew Pyraxis gains round_half_even(10 × 1.20 × 1.375) = round_half_even(16.5) = **16** gold.

### 9.4 Rarity

| Rarity | Color | Affixes | Tier | Base-stat factor | Damage-factor cap | Main weapon grade | Base value | Loot beam |
|---|---|---|---|---|---|---|---|---|
| Common | gray #B3B3B3 | 0 (one draw: 25 % chance of 1) | T1 | × 1.00 | +10 % | the type's | 20 | none |
| Uncommon | green #4DCC4D | 1 | T2 | × 1.05 | +15 % | the type's | 55 | small |
| Rare | blue #4D8CF2 | 2: one prefix, one suffix | T3 | × 1.10 | +20 % | the type's | 115 | medium; flare and chime when first seen |
| Epic | purple #B359E6 | 3 | T4 | × 1.15 | +30 % | one letter better | 245 | large; flare and chime |
| Legendary | orange #FF991A | 3 + its own powers | T5 | × 1.25 | +40 % | one letter better | 500 | tallest; flare and Legendary sting |

- Colors, affix counts, tiers, factors, caps and grade steps are DD's (`DD: scripts/core/defs/rarity_palette.gd`, `DD: data/smith/smith_rules.tres`, `DD: data/items/gear_rules.tres`). The base value is roughly the middle of each DD value band (14-24, 42-70, 100-130, 240-250, 480-520), one value per rarity for every type.
- The base-stat factor multiplies a weapon's Attack, the Magic Staff's Spell Power and an armor piece's Max HP. Damage factors on one item (of Slaying, Sunpiercer's own) add up and stop at the rarity's cap. Factors from different items multiply [DD].
- A **base** is a type × rarity row, as in DD: 21 types × Common/Uncommon/Rare/Epic = 84 bases, plus the 6 Legendaries. A roll picks the rarity by the source's weight set (§9.12), then a type uniformly among that rarity's bases [DD `RarityPick`]; a ring then draws its gem.
- **Names:** first prefix + base + first suffix ("Sharp Sword of the Bear"). An Epic's third affix appears only under PROPERTIES [DD]. Legendary names are never decorated. The tooltip subtitle carries the rarity ("RARE SWORD · RIGHT HAND"). DD's quality names and pips are not used.

### 9.5 Item level and item formulas

The **item level** (IL) replaces DD's quality: one integer drives every number on a gear item. Tooltips read "Item level 9 · Requires level 7".

| Source | Item level |
|---|---|
| Kit items | 1 |
| Chest, big chest, shrine chest | its cell's level by §10's depth rule (interpolated across the ring band, one −1/0/+1 jitter, clamped), drawn on `loot` |
| Creature drop (champions and mimics included), boss structure | the creature's or structure's level |
| Dragon's Hoard chest | the boss region's band top: 13 (Expert 19) |
| Quest reward | min(the giver's band top, hero level + 2) at turn-in (§13) |
| Trader ware | a maximum rolled inside the trader's ring band (camp trader: R1, 1-5). Offered at min(maximum, hero level + 2), re-evaluated each time the panel opens; a bought item keeps its level (§13) |

| What | Formula (round = half up) | DD source |
|---|---|---|
| Weapon Attack (melee weapons and bows) | round((2 + IL) × weight × rarity factor); weight 0.8 for the Dagger (light), 1.0 for every other weapon (medium) | `ItemQuality.attack_for` |
| Magic Staff Spell Power | round((2 + IL) × rarity factor), at every rarity | `ItemForge.spell_power_at` |
| Armor Max HP | round(basis × rarity factor × (5 + IL) / 6) | `ItemQuality.health_for` |
| Other type stats (Armor, Evasion, attributes, Max Mana…) | fixed per rarity (§9.7) | `tools/content/tables/slots.tsv` |
| Attribute grants (type rows and affixes) | + floor(IL / 20), so +1 only at item level 20 | `ItemQuality.attribute_bonus` (+1 per two qualities) |
| Share values (affixes, brands, Vampiric, Thorns) | max(1, round(share × basis)). The basis is the item's own Attack or Max HP; without one, the unit: Attack 2 + IL, Max HP 4 × (5 + IL) / 6 | `ItemForge._prop_amounts`, `_bases` |
| Legendary brand and Vampiric | max(own, round(0.40 × the item's Attack)) | `ItemForge._legendary_power` |
| Requirement | hero level ≥ max(1, IL − 2) | BE |
| Value | max(1, round(base value × (100 + 15 × Σ affix tiers) / 100 × 1.045^(IL − 1))) | `ItemForge.value_for`, smith term removed |

| Item level | 1 | 5 | 9 | 13 | 19 |
|---|---|---|---|---|---|
| Medium weapon Attack, Common / Rare / Epic | 3 / 3 / 3 | 7 / 8 / 8 | 11 / 12 / 13 | 15 / 17 / 17 | 21 / 23 / 24 |
| Basis-8 chest Max HP, Common / Rare / Epic | 8 / 9 / 9 | 13 / 15 / 15 | 19 / 21 / 21 | 24 / 26 / 28 | 32 / 35 / 37 |
| Value factor 1.045^(IL − 1) | 1.00 | 1.19 | 1.42 | 1.70 | 2.21 |
| Requires hero level | — | 3 | 7 | 11 | 17 |

**Worked example: a Rare Sword at item level 9 rolling Sharp and of the Bear (both T3).**
- Attack = round(11 × 1.0 × 1.10) = 12. Sharp T3 adds max(1, round(0.20 × 12)) = 2, so Attack is 14.
- of the Bear T3 adds STR +3 (+ floor(9 / 20) = 0).
- Basic attack: Sword Strike, base 6, crit 5 %, STR B.
- It requires level 7 and is named "Sharp Sword of the Bear", in blue.
- Value = round(115 × 1.90 × 1.4221) = 311. A trader sells it for 350-428 g and buys it for 124 g (§9.15).

### 9.6 Affixes: 36 of DD's 54

**Roll rules** [DD `ItemForge.roll`, `SmithRules.allowed`]
- Only gear rolls affixes. Categories: W = weapons (bows and the staff included), A = armor (shields included), J = jewelry.
- The allowed affixes are those that roll on the item's category, with a min rarity at or below the item's.
  - One affix: one weighted pick over all allowed.
  - Two: one prefix and one suffix.
  - Three: those two, plus one more over everything allowed that is not yet taken.
  - Never the same affix twice.
- Tier = rarity (T1 Common … T5 Legendary), with no draw. Values are fixed per tier. T1 and T2 values of a Rare+ affix are never used.
- **Strike affixes (s)** only work through basic attacks, so the Magic Staff never rolls them [BE].
- Weights [DD CU24]: stats 10; resistances, Vampiric and of Thorns 6; Armor, Regenerating, brands and of Slaying 4.

**Prefixes (19)**

| Prefix | On | Effect | T1 / T2 / T3 / T4 / T5 | Min | Weight |
|---|---|---|---|---|---|
| Sharp (s) | W | + Attack: a share of the item's Attack | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| Mighty (s) | W | the Attack share as Sharp, + STR | share · STR 1 / 1 / 2 / 2 / 3 | — | 10 |
| Keen (s) | W | the Attack share as Sharp, + DEX | share · DEX 1 / 1 / 2 / 2 / 3 | — | 10 |
| Deadly (s) | W | Crit Damage | +0.10 / 0.15 / 0.20 / 0.25 / 0.30 | — | 10 |
| Arcane | W A J | Max Mana (the pool) | 2 / 4 / 6 / 9 / 12 | — | 10 |
| Mystic | W J | Spell Power | 1 / 1 / 2 / 3 / 4 | — | 10 |
| Sturdy | A | + Max HP: a share of the item's Max HP | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| Elusive | A J | Evasion | 2 / 3 / 4 / 5 / 6 % | — | 10 |
| Guarding | A | Armor | 1 / 1 / 2 / 2 / 3 | — | 4 |
| Regenerating | A J | Health Regen per 10 turns | 2 / 2 / 2.5 / 2.5 / 3.33 | Rare | 4 |
| Fireproof · Frostproof · Antivenom · Warded · Blessed | A J | Fire · Cold · Poison · Shadow · Holy resistance | 10 / 15 / 20 / 30 / 40 % | — | 6 each |
| Flaming · Freezing · Holy (s) | W | brand: each basic hit adds a Fire · Cold · Holy hit worth a share of the weapon's Attack | 10 / 15 / 20 / 25 / 30 %, min 1 | Rare | 4 each |
| Vampiric (s) | W | each basic hit that lands heals a share of the weapon's Attack | 10 / 15 / 20 / 25 / 30 %, min 1 | Rare | 6 |

**Suffixes (17)**

| Suffix | On | Effect | T1 / T2 / T3 / T4 / T5 | Min | Weight |
|---|---|---|---|---|---|
| of the Bear | W A J | STR | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Fox | W A J | DEX | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Owl | W A J | INT | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of Faith | W A J | WIL | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Ox | A J | VIT | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of Vigor | W | + Max HP: a share of the Max HP unit | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| of Wisdom | A J | Max Mana | 2 / 4 / 6 / 9 / 12 | — | 10 |
| of Precision | W J | Crit Chance | 2 / 3 / 4 / 5 / 6 % | — | 10 |
| of Clarity | A J | Mana Regen per 10 turns | 0.5 / 1 / 1 / 1.5 / 2 | — | 10 |
| of Greed | J | Gold Find | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| of Protection | J | Armor | 1 / 1 / 2 / 2 / 3 | — | 4 |
| of Thorns | A | an adjacent attacker whose basic hit hurts you takes a share of the item's Max HP | 10 / 15 / 20 / 25 / 30 %, min 1 | — | 6 |
| of Resistance | J | every resistance (all 7) | 4 / 6 / 8 / 10 / 12 % | Rare | 6 |
| of Burning · of Frost · of Venom (s) | W | each basic hit adds Burn · Weakened · Poisoned stacks | 1 / 1 / 2 / 2 / 3 | Rare | 4 each |
| of Slaying | W J | all damage you deal (not DoT or reactions) | +5 / 10 / 15 / 20 / 25 % | Rare | 4 |

DD's "of Vigour" is spelled "of Vigor" (American English).

**Dropped (18):**
- **of the Cat:** stealth; Sneak Damage is gone.
- **Insulated, of Lightning Resistance, Shocking:** v1 content deals no Lightning damage.
- **Draining, Venomous:** element brands that overlap of Venom; two bosses resist Shadow.
- **Swift, Hale, Devout:** duplicate attribute prefixes; of the Fox, of the Ox and of Faith stay.
- **of Fire, of Cold, of Poison and of Shadow Resistance:** duplicate resistance suffixes. The prefixes stay, so each element has exactly one affix.
- **Sage, of the Magi, of the Tiger, of the Titan, Stalwart:** two-stat combos; Mighty and Keen remain.

### 9.7 Gear bases: 21 types

- One drawing per type [sheet]. The Ring's four gems are palette swaps of that one drawing. Rarity shows through the frame, the title color and the beam.
- **Favored types** are the types that fit a character's build. Trader slots 1-2 and the first item of a choose-1-of-3 reward come from them (§13). Random loot ignores them and picks types uniformly [DD].

| Character | Favored types |
|---|---|
| Warden | Sword, Axe, Mace, Spear, Round Shield, Scale Mail, Plate Armor |
| Ranger | Short Bow, Long Bow, Leather Armor, Cloak, Boots |
| Pyromancer | Magic Staff, Robe, Wizard Hat |

**Weapons** (Attack per §9.5)

| Type | Hands | Weight | Basic attack (DD id): base · crit · range | Scales | Type stats C / U / R / E |
|---|---|---|---|---|---|
| Sword | one | medium | Sword Strike (`skill.swordbasic`): 6 · 5 % · 1 | STR B | — |
| Axe | one | medium | Chop (`skill.axebasic`): 7 · 5 % · 1 | STR B | Crit Damage +0.10 / 0.15 / 0.20 / 0.25 |
| Mace | one | medium | Smash (`skill.macebasic`): 8 · 0 % · 1 | STR B | — |
| Dagger | one | light | Stab (`skill.daggerbasic`): 5 · 15 % · 1 | DEX A | Crit Chance +2 / 3 / 4 / 5 % |
| Spear | one | medium | Thrust (`skill.spearbasic`): 6 · 10 % · 1 | STR C · DEX C | — |
| Short Bow | two | medium | Shoot (`skill.shoot`): 5 · 5 % · 5, line of sight | DEX A | DEX +1 / 2 / 3 / 4 (+ STR 1 at Epic) |
| Long Bow | two | medium | Long Shot (`skill.shootlong`): 8 · 5 % · 6, line of sight | DEX A | DEX +1 / 2 / 3 / 4 (+ STR 1 at Epic); Evasion −3 % |
| Magic Staff | two | — | Fists (`skill.fists`): 3 · 0 % · 1 | — | Spell Power (§9.5); INT +1 / 2 / 3 / 4; Max Mana +2 / 3 / 5 / 6 |

- **Grades** add a share per point of the attribute to weapon strikes and shots: S 6 %, A 5 %, B 4 %, C 3 %, D 2 %, E 1 % (§7.3). Epic and Legendary weapons improve their main (first) grade by one letter.
- **Bows are ranged basic attacks** [sheet; §4, §7]. Clicking a visible hostile in range with line of sight shoots, and an adjacent one is shot point-blank. The shot adds the bow's Attack, and brands, Vampiric and condition brands trigger on it.
- **The Magic Staff is a stat stick.** Its bump is Fists; the Pyromancer's abilities do the damage (§5).

**Armor and jewelry** (Max HP per §9.5)

| Type | Slot | Max HP basis | Type stats C / U / R / E |
|---|---|---|---|
| Round Shield | left hand | 4 | Armor 1 / 1 / 1 / 2; Attack 0 / 1 / 1 / 2 |
| Buckler | left hand | 2 | Armor 1; Evasion +2 / 3 / 4 / 5 % |
| Robe | chest | 5 | INT +1 / 2 / 3 / 4; Max Mana +3 / 5 / 8 / 10; Spell Power 0 / 1 / 2 / 3; Mana Regen +0.5 / 1 / 1 / 1.5 |
| Leather Armor | chest | 8 | Armor 1 / 1 / 2 / 2; Evasion +2 / 3 / 4 / 5 % |
| Scale Mail (type Mail) | chest | 8 | Armor 2 / 2 / 3 / 3 |
| Plate Armor (type Plate) | chest | 8 | Armor 3 / 3 / 4 / 4; Evasion −3 % |
| Helmet | head | 4 | Armor 1 |
| Wizard Hat | head | — | INT +1 / 2 / 3 / 4; Max Mana +2 / 3 / 5 / 6; Spell Power 0 / 1 / 2 / 2 |
| Cloak | cape | 4 | Evasion +2 / 3 / 4 / 5 % |
| Gloves | gloves | 4 | DEX +1 / 1 / 2 / 2 |
| Boots | boots | 4 | Evasion +2 / 3 / 4 / 5 % |
| Ring: Ruby · Jade · Sapphire · Topaz (gem drawn 25 % each) | ring | — | STR · DEX · INT · VIT +1 / 2 / 3 / 4. At Rare / Epic also: Ruby and Jade Attack +1 / +2, Sapphire Max Mana +3 / +5, Topaz STR +1 / +2 |
| Amulet | necklace | 4 | every resistance +2 / 3 / 4 / 5 % |

**Kit items** (§5) are these types at Common, item level 1, with no affixes. Examples: Scale Mail has Max HP 8 and Armor 2; the Magic Staff has Spell Power 3, INT +1 and Max Mana +2. Together they reproduce the sheet's L1 HP (73 / 68 / 58) and give the Pyromancer 28 Mana at 3.25 per 10 turns (§5).

**BE items have no** sets, durability, identification, sockets, charges or skill grants [DD, USER]. Wands, curios, tomes, manuals, rods, throwing stacks and boxes are cut.

### 9.8 Legendaries

- Six fixed bases [DD uniques, no skills: USER]. Each is its type's Legendary row: base factor × 1.25, type stats at their Legendary values, main grade one letter better. Each adds its **own powers** and 3 rolled T5 affixes.
- **Unique per run.** A generated Legendary leaves the pool; with none left, a Legendary pick falls back to Epic (DD `RarityPick`).
- **Sources:** big chests, guarded shrines, mimics, champions, boss structures, quest Rare+ rolls and the Dragon's Hoard (§9.12). Never chests or traders.
- Scaling powers use the item's own Attack or Max HP. The last column shows them at item level 13.

| Legendary | Base · type stats | Own powers | At IL 13 |
|---|---|---|---|
| **Emberheart Staff** | Magic Staff · Spell Power round((2 + IL) × 1.25), INT +5, Max Mana +8 | **Fire resistance +30 %.** **Kindled:** each hit of your Fire abilities adds Burn ×1 (a BrandPassive with the ABILITY trigger, like Kindling; the two stack). **Ember Aura:** at the start of your turn, each Hostile or provoked creature within 1 cell gains Burn ×1 | Spell Power 19 |
| **Frostward Aegis** | Round Shield · Max HP basis 4, Armor 2, Attack +3 | **Cold resistance +40 %.** **Guard 2:** every hit you take is 2 lower (§7). **Rime:** an adjacent attacker whose basic hit hurts you takes 3 damage back and gains Chilled ×2 (Thorns family, like Ember Skin) | Max HP 15 |
| **Crown of Survival** | Helmet · Max HP basis 4, Armor 1 | **Survival** (DH Crown of Survival): a DeathWard with 1 charge. The first damage that would kill you leaves you at 1 HP ("SURVIVED"), and the rest of that round cannot take you lower. The Crown then sleeps until you drink from a fountain (§7, §13). **Health Regen +2** per 10 turns | Max HP 15 |
| **Sunpiercer** | Long Bow · Attack round((2 + IL) × 1.25), DEX +5, STR +2, Evasion −3 %, Long Shot 8 · range 6, DEX S | **Holy brand:** each basic hit adds a Holy hit worth 40 % of the bow's Attack. **+15 % damage** (factor 115). **Crit Chance +5 %** | Attack 19, Holy hit 8 |
| **Fang of the Wild** | Dagger · Attack round((2 + IL) × 0.8 × 1.25), Crit Chance +6 %, Stab, DEX S | **Vampiric:** each basic hit that lands heals 40 % of the dagger's Attack. **Venom:** each basic hit adds Poisoned ×2. **Crit Damage +0.50** | Attack 15, heals 6 |
| **Bloodlust Talisman** | Amulet · Max HP basis 4, every resistance +6 % | **Bloodlust** (DH Vampiric Ring): each creature you kill heals you 5 % of your Max HP. **Trophies** (DH Bloodlust Talisman): each kill also adds +1 Max HP, up to +30. The count lives on the Talisman, so it leaves and returns with it | Max HP 15 |

- **Kill credit:** a creature counts as killed by you when the killing damage is yours: a basic hit, an ability, your Burn or Poisoned ticks, a brand, Thorns or an aura. Summons and director spawns count.
- **Two wards:** a Warden wearing the Crown holds two DeathWards, the Crown's and Second Wind (§5). A lethal hit spends one, oldest first (§7.12). A fountain recharges both.
- **Code:** five of the six reuse families from §7.12. The exceptions:
  - Ember Aura needs an AuraPassive flag that skips unprovoked Passive, Timid and Skittish creatures.
  - Bloodlust and Trophies need one new `OnKillPassive`, fired from DD `DeathService.on_lethal` on the killer (§18).

### 9.9 Consumables (12)

- Every use costs 1 turn and spends one item from the exact stack used. A use that would be wasted is refused before any turn is spent [DD G4, G20, G25].
- No cooldowns. Item heals never scale with Willpower [DD; §6].
- A buff potion adds its stacks to the same buff already running, up to the condition's max (10) [DD].
- Hotbar binding and the starting layout are in §8.8.

| Consumable | Effect | Verb · refused when | Rarity | Stack | Value | Trader | Art · DD id |
|---|---|---|---|---|---|---|---|
| Health Potion | heals 30 % of Max HP now | Drink · full HP ("Already at full health.") | Common | 5 | 12 | 12 g (supply row, ×5) | Monster_17 · `item.healthpotion` |
| Greater Health Potion | heals 50 % of Max HP now | Drink · full HP | Rare | 5 | 35 | not stocked | recolor · `it.potion_of_greater_healing` |
| Mana Tonic / Energy Tonic | restores 30 % of the pool now; named after the character's resource | Drink · pool full | Common | 5 | 14 | 14 g (×3) | Monster_18 · `it.potion_of_mana` |
| Restoration Draught | heals 25 % of Max HP and restores 25 % of the pool | Drink · both full | Uncommon | 5 | 25 | not stocked | recolor · `it.potion_of_restoration` |
| Potion of Might | Might ×5: +1 Attack per stack, −1 stack a turn (+5 fading to +1 over 5 turns) | Drink · never | Uncommon | 5 | 20 | not stocked | recolor · `it.potion_of_might` |
| Potion of Agility | Agility ×5: +1 DEX per stack, fading the same way | Drink · never | Uncommon | 5 | 20 | not stocked | recolor · `it.potion_of_agility` |
| Potion of Curing | removes every harmful condition | Drink · nothing harmful ("Nothing to cure.") | Common | 5 | 16 | not stocked | recolor · `it.potion_of_curing` |
| Potion of Cold Resistance | Resist Cold ×8: +5 % Cold resistance per stack, −1 stack a turn (40 % fading to 5 % over 8 turns) | Drink · never | Common | 5 | 15 | not stocked | recolor · `it.potion_of_resist_cold` |
| Potion of Fire Resistance | Resist Fire ×8: the same, for Fire | Drink · never | Common | 5 | 15 | not stocked | recolor · `it.potion_of_resist_fire` |
| Respec Potion | refunds every allocated attribute point; with Auto-assign on they are re-spent by the focus (§6.8) | Drink · "Nothing to refund." or "Your points already follow your focus." | Uncommon | 5 | 60 | 60 g (×1); traders only | recolor · `item.respec` |
| Scroll of Recall | teleports you to the Hunter's Camp or to a discovered fountain that is not scorched, picked on the World Map (§14) | Read · a creature that is hunting you is in view ("You can't focus with enemies watching.") | Common | 5 | 18 | 18 g (×2) | NEW · a new teleport skill on DD's scroll pipeline |
| Scroll of Magic Mapping | maps every cell with dx² + dy² ≤ 400 (radius 20) and the static things in it (§14.7) | Read · "Everything nearby is already mapped." | Uncommon | 5 | 25 | not stocked | NEW · `it.scroll_of_magic_mapping` |

The Recall refusal is checked before the destination picker opens. "Supply row" means a trader's fixed-price row: its price is the item's value, with no markup or jitter (§13).

### 9.10 Food (6)

- **Eat** (1 turn) adds heal % × Max HP to your **Nourished** pool and sets it to 5 turns. Eating again adds the new heal to what remains and restarts the 5 turns [sheet].
- Each hero tick heals pool ÷ turns left, so the heal spreads evenly; overheal is lost (§7.11).
- Eating is refused at full HP ("Already at full health."). There is no hunger [USER].
- Nourished is beneficial: cleanses never remove it and damage does not interrupt it. Food heals never scale with Willpower.

| Food | Heal over 5 turns | Rarity | Stack | Value | Sells for | Sources (creature chances: §11) |
|---|---|---|---|---|---|---|
| Apple | 8 % | Common | 9 | 3 | 1 | chest supply rolls |
| Bread | 10 % | Common | 9 | 3 | 1 | traders (3 g, ×10); Coin Goblin (Bread or Cheese, 40 %); chest supply rolls; Warden kit ×2 |
| Cheese | 12 % | Common | 9 | 4 | 1 | Coin Goblin; chest supply rolls |
| Raw Meat | 15 % | Common | 9 | 4 | 1 | beasts (Wild Boar, Stag, Owlbear, Frost Owlbear) 90 %+; Ranger kit ×2; COLLECT quests |
| Honeycomb | 18 % | Uncommon | 9 | 6 | 2 | chest supply rolls |
| Meat Ration | 25 % | Uncommon | 9 | 8 | 3 | chest supply rolls; Ogre Brute and Miner Brute 25 % |

*Example.* A Ranger with 80 Max HP eats Raw Meat: the pool is 12, healed at 2.4 a turn for 5 turns. After two ticks (7.2 left) she eats Bread (8): the pool becomes 15.2 over 5 new turns, 3.04 a turn.

### 9.11 Other loot

| Item | Kind | Use | Stack | Value · sells for | Sources |
|---|---|---|---|---|---|
| Coin Sack | valuable | Open (1 turn): +25 gold, as found gold (§9.3) | 10 | 25 · 25 | Coin Goblin 100 %; COLLECT target, kept unopened (§13) |
| Radiant Shard | valuable | none | 99 | 30 · 30 | Illuminated creatures and Radiant Tendrils 50 % (§11, §12.10); COLLECT target |
| Quest items (Iron Ore, Grave Dust…) | quest | none; all copies vanish at turn-in | 10 | 0 · traders refuse them | extra DropTable entries while the quest is active (§13) |

Valuables sell for their full value. A Coin Sack is worth more opened when Gold Find or a run gold multiplier applies. Quest items can be dropped and picked up again (§13).

### 9.12 Loot sources

**Weight sets** (Common / Uncommon / Rare / Epic / Legendary). DD `RarityPick` makes one weighted pick; if the pool has no base of that rarity, it takes the nearest rarity below with one, else the nearest above.

| Set | C | U | R | E | L | Used by |
|---|---|---|---|---|---|---|
| CHEST [sheet] | 45 | 35 | 17 | 3 | 0 | chests, Standard and Strong creature drops, trader gear wares |
| BIG [sheet] | 45 | 35 | 17 | 3 | 1 | big chests |
| GUARDED | 0 | 35 | 48 | 15 | 2 | guarded-shrine chests, mimics |
| ELITE [sheet] | 0 | 0 | 70 | 25 | 5 | champions, boss structures, quest Rare+ rewards |
| HOARD | 0 | 0 | 60 | 30 | 10 | the Dragon's Hoard |
| CHOICE | 0 | 0 | 85 | 15 | 0 | quest choose-1-of-3 rewards |

**Sources**

| Source | Count Std / Exp | Gear | Weights | Also |
|---|---|---|---|---|
| Chest (Monster_19) | 24 / 40 × the boss chest multiplier (§10) | 1 | CHEST | 35 %: 1 supply roll; gold 1 × kill gold at its item level |
| Big chest (Monster_20) | 2 / 4 | 2 | BIG | 1 supply roll; gold 3 × |
| Guarded-shrine chest | 6 / 9 | 1 | GUARDED | 50 %: 1 supply roll; gold 2 × |
| Mimic (Monster_16) | 3 / 5 | 1 | GUARDED | gold 2 × (Strong), always. Opening one only springs it (§4) |
| Champion: a layer on a Standard or Strong kind (§9.13) | §10, §11 | 1 | ELITE | gold 60 %, × 3, replacing its kind's gold and gear |
| Standard / Strong creature | §11 | 8 % / 25 % | CHEST | gold 60 %, × 1 / × 2 |
| Minion | §11 | 0 % | — | gold 60 %, × 0.3 |
| Boss structure (§12.3) | 3 / 4 | 1 | ELITE | gold 2 × (Strong), always |
| Dragon's Hoard chest (Monster_20; §12) | 3, Pyraxis only | 2 | HOARD | 1 supply roll; gold 5 ×; rolled on `boss` |
| Quest reward (§13) | per quest | RARE_PLUS: 1 · CHOICE_OF_THREE: 3 shown, keep 1 | ELITE · CHOICE | CHOICE: three different slots, the first from the favored types |
| Trader gear wares (§13) | 6 per trader + 2 per stage | 1 per slot | CHEST | slots 1-2 from the favored types; no type twice per trader |
| The boss | — | none: its death ends the run | — | — |

"Kill gold" is `Levels.gold_for(level, rank)` (§9.13). Expert uses the same weights; its extra sources and higher levels make the difference.

A **supply roll** draws one entry from **`pool.supplies`** (weights sum to 100):

| Entry | Weight | Count | Entry | Weight | Count |
|---|---|---|---|---|---|
| Health Potion | 20 | 1 | Scroll of Recall | 6 | 1 |
| Mana/Energy Tonic | 12 | 1 | Scroll of Magic Mapping | 5 | 1 |
| Greater Health Potion | 5 | 1 | Apple | 8 | 1-2 |
| Restoration Draught | 5 | 1 | Bread | 7 | 1-2 |
| Potion of Might | 4 | 1 | Cheese | 5 | 1-2 |
| Potion of Agility | 4 | 1 | Honeycomb | 4 | 1 |
| Potion of Curing | 5 | 1 | Meat Ration | 2 | 1 |
| Potion of Cold Resistance | 4 (×3 on a Glacius hunt) | 1 | Potion of Fire Resistance | 4 (×3 on a Pyraxis hunt) | 1 |

Other pools: **`pool.potions`** (Pixie Flask): Health Potion 40, Mana/Energy Tonic 25, Greater Health Potion 10, Restoration Draught 10, Might 5, Agility 5, Curing 5. **`pool.rations`** (Coin Goblin): Bread 60, Cheese 40.

**Volume targets** for a Standard winning run (about turn 1,000; Expert about 1.7 ×). Check them with DD's sweep bot (`DD: tools/content/sweep_bot.gd`).

| Measure | Target |
|---|---|
| Gear found | 30-40 (Pyraxis 40-50) |
| Rare / Epic / Legendary found | 10-14 / 3-4 / 0-1 (≈ 0.5 expected); Pyraxis 13-17 / 4-5 / ≈ 1.0 expected, with the hoard |
| Potions and scrolls found (not bought) | 10-14 |
| Food found | 20-30, mostly Raw Meat |
| Gold income | 2,500-3,500, about half from sales |

The gear rows follow from §6.11's typical route (about 60 kills, about 12 chests, 3 structures, 4 quests) at this section's rates:
- CHEST and BIG weights, ≈ 21 items: 12 chests, about 7 creature drops (8 % Standard, 25 % Strong) and 1 big chest (2 rolls).
- GUARDED ≈ 4.5 (shrine chests, mimics). ELITE ≈ 7.5 (2-3 champions, 3 structures, 2 Rare+ quests). CHOICE 2 (keep 1 of 3, twice).
- Total ≈ 35 items: ≈ 12.7 Rare, ≈ 3.5 Epic, ≈ 0.5 Legendary.
- Pyraxis has no structures but about 6 more chests (× 1.5) and 3 hoard chests (6 HOARD rolls): ≈ 44 items, ≈ 15.2 Rare, ≈ 4.7 Epic, ≈ 0.94 Legendary.

### 9.13 DropTable format

Creatures drop through a new `DropTable` resource; DD has none, since its monsters drop gold only. Per-creature tables live in §11. Ranks supply the defaults.

```
DropTable (Resource)               data/drops/drops_<kind>.tres
  gold_chance : float = 0.60       one draw
  gold_kills  : float = 1.0        × Levels.gold_for(level, rank)
  gear_chance : float = -1.0       -1 = the rank default
  gear_set    : StringName = &""   a weight set of §9.12; "" = the rank default
  gear_rolls  : int = 1
  entries     : Array[DropEntry]

DropEntry (Resource)
  item   : ItemDef                 exactly one of item / pool
  pool   : LootPool                weighted list {item, weight, min, max}
  chance : float = 1.0
  min, max : int = 1               count, drawn uniformly
  group  : StringName = &""        within a group, only the first success drops
```

| Rank | Gold | Gear |
|---|---|---|
| Minion | 60 % × gold_for(L, 0.3) | 0 % |
| Standard | 60 % × gold_for(L, 1) | 8 %, CHEST |
| Strong | 60 % × gold_for(L, 2) | 25 %, CHEST |
| Boss | none: the hunt is won | none |

gold_for(L, r) = max(1, round(7.5 × 1.045^(L − 1) × r)) [DD `Levels.gold_for`]. A Standard kill is worth 8 gold at L1, 9 at L5, 11 at L9, 13 at L13 and 17 at L20.

**Roll order.** Drops roll on the `drops` stream, keyed by world seed + the victim's uid, so no death shifts another's loot.
1. Summons drop nothing [DD G28].
2. Gold: one draw; the amount is round(gold_for × gold_kills).
3. Gear: one draw. Each roll picks a rarity, then a type (and a gem for rings), then affixes on `props`. Item level = the victim's level.
4. Entries, in order: a chance draw, a count draw, a pool draw. §13 appends quest-item entries while their quests are active.
5. Everything lands as one pile on the victim's cell (§7.13, §9.14).

Special cases:
- **A champion is a layer on its kind's rank, not a rank** (§6.10, §11.8). It keeps its kind's rank (Standard or Strong) and entries; the layer replaces the rank's gold and gear with 60 % × gold_for(L, 3) and one ELITE roll (100 %).
- An Illuminated creature keeps its source kind's table and adds Radiant Shard 50 % (§11).
- Director spawns drop half gold (`gold_kills` 0.5), no gear and no entries (§12); Radiant Tendrils add Radiant Shard 50 %.

Illustration (the sheet's values; §11 holds the real tables):

| Kind | Gold | Gear | Entries |
|---|---|---|---|
| Wild Boar (Passive, Standard) | 60 % × 1 | 8 %, CHEST | Raw Meat 90 % ×1-2 |
| Coin Goblin (Timid, Minion) | none: the sack is its gold | 0 % | Coin Sack 100 %; `pool.rations` 40 % |
| Pixie Flask (Skittish, Minion) | none | 0 % | `pool.potions` 100 % |

### 9.14 Loot presentation

- **Piles** [DD G21, G22]
  - One pile per cell holds every stack there; new drops merge into it, and piles never block.
  - A drop never lands on a POI, chest or structure. DD `ItemPiles.landing_cell` moves it to the nearest free walkable cell.
  - Piles last the whole run, and only the hero picks them up.
- **Pile sprite** [DD `pile_texture`]: a single item kind shows that item's drawing. A mixed pile shows a loot sack. Gold alone shows a coin pile in 3 sizes (1-24, 25-99, 100+ gold).
- **Auto-pickup.** Stepping onto a pile takes everything that fits, as part of the step.
  - Setting "Auto-pickup: All / Skip Common gear / Off", default All (§15).
  - Gold, consumables, food, valuables and quest items are always taken unless the setting is Off.
  - G, or a click on your own cell, takes the rest (1 turn).
- **Feedback:** each stack flies to the Bag button (gold to the purse) with "+12 Gold" or the item's name in its rarity color. Log: "You pick up: Sharp Sword of the Bear, Gold ×12." Times and sizes: §16.
- **Loot beams** [DD MJ4]: a pile holding an Uncommon+ item shows a dithered light column in its best item's color, bigger each tier. Rare+ piles flare with motes and a chime the first time they are seen. A Legendary's beam is the tallest and plays its own sting. Beams draw only in view, at DD's sizes × 4 (§16).
- **Opening a chest** [DD UL1] takes a bump, E or a click (1 turn):
  - a distant click travels there and opens it on arrival, and Shift+click only travels (§4.5); E beside several interactables outlines them and asks for a direction (§4.4);
  - the chest despawns, its gold goes to the purse and its XP is granted (§6);
  - its items fall as a pile on its cell, sparkling in the best item's rarity color (gold if it held only gold);
  - log: "You open the chest: Long Bow, Bread ×2, Gold ×9. (+10 XP)" (an R1 chest on a Standard hunt: its 9 XP × the hunt XP rate 1.1 = 9.9, §6).
  - Contents stay hidden until then. The tooltip reads "Chest. Opening it takes 1 turn."; a disguised mimic reads the same (§11).
- **Pile tooltip** (a mockup screen, §15): each stack in its rarity color with its item level, then "Step on it to pick everything up."

### 9.15 Buying and selling

The trade panel, buyback and sale warnings are §13's. The values behind them:
- **Gear ware:** value × 125 % × jitter, rounded half up (DD `PriceBook.goods_price`). The jitter is a whole percent from 90 to 110, fixed per ware.
- **Supply row:** fixed price = the item's value.
- **Sale:** max(1, floor(value × 40 / 100)); valuables sell at full value (DD `PriceBook.sell_price`). Gold and quest items cannot be sold.

| Item | Value | Trader sells it for | Trader buys it for |
|---|---|---|---|
| Health Potion | 12 | 12 (supply row) | 4 |
| Bread | 3 | 3 (supply row) | 1 |
| Kit Sword (Common, IL 1) | 20 | — | 8 |
| Common Sword, IL 5, no affix | 24 | 27-33 | 9 |
| Uncommon Scale Mail, IL 5, Sturdy (T2) | 85 | 96-117 | 34 |
| Rare Sword, IL 9, two T3 affixes (§9.5) | 311 | 350-428 | 124 |
| Epic Long Bow, IL 13, three T4 affixes | 1,163 | 1,308-1,599 | 465 |
| Legendary, IL 13, three T5 affixes | 2,756 | never sold | 1,102 |
| Radiant Shard · Coin Sack | 30 · 25 | — | 30 · 25 |

### Built from

- **DD items:** `DD: scripts/core/items/` (`inventory.gd`, `equipment.gd`, `item_use.gd`, `item_mods.gd`, `item_forge.gd`, `item_quality.gd`, `gear_rules.gd`, `grades.gd`, `rarity_pick.gd`, `facets/`), `DD: data/items/gear_rules.tres`, `DD: tools/content/tables/{slots,items,properties,spells,conditions}.tsv`.
- **DD affixes:** `DD: scripts/core/smith/property_def.gd` and `smith_rules.gd` (they become an `AffixRules` resource without the smith), `DD: data/smith/props/*.tres`, `DD: scripts/core/combat/passives/` (brand, vampiric, thorns, resist, guard, damage_factor).
- **DD loot and trade:**
  - `DD: scripts/core/entity/item_piles.gd`, `DD: scripts/core/turns/actions/{move,pickup,drop,equip,unequip,use_item,interact}_action.gd`;
  - `DD: scripts/core/levels/levels.gd` (`gold_for`), `DD: scripts/core/run/run_session.gd` (`found_gold`);
  - `DD: scripts/core/market/price_book.gd` and `supply_def.gd`;
  - `DD: scripts/view/fx/loot_aura.gd`, `DD: scripts/view/entity_view.gd` (`pile_texture`), `DD: scripts/ui/windows/bag_tab.gd`, `DD: scripts/ui/tooltips/item_tooltips.gd`.
- **DH:** `DH: Assets/Scripts/Artifacts/ArtifactBehaviour/DeathProtectionArtifact.cs`, `KillHealArtifact.cs` and `KillsRaisesMaxHealthArtifact.cs` (Legendary powers).
- **New:** `DropTable`, `DropEntry`, `LootPool`, item level, Coin Sack, `OnKillPassive`.

### Decisions made here

1. The bag is drawn 6 × 5. The sort gains Food and Quest-item groups, and item level as a tie-break.
2. **The Magic Staff is two-handed** (DD: either hand). Two staves can't stack, and staff-or-shield is a real choice for the glass cannon. It gives Spell Power at every rarity (DD: Uncommon+) and never rolls strike affixes.
3. One display name per type, with no per-rarity base names. The Mail type is named "Scale Mail" and Plate "Plate Armor", matching the kits.
4. **Ring** = 4 gems on DD's ring rows (Ruby STR, Jade DEX, Sapphire INT, Topaz VIT). **Amulet** = Max HP basis 4 + every resistance 2/3/4/5 %.
5. The Long Bow carries Evasion −3 %, so the Short Bow is not strictly worse.
6. One base value per rarity for every type: 20 / 55 / 115 / 245 / 500 (DD band middles).
7. Item level comes from the source:
   - chests use §10's depth-biased cell level;
   - the Dragon's Hoard uses the boss region's band top;
   - requirement = max(1, IL − 2);
   - attribute grants gain + floor(IL / 20).
8. The 36 affixes and the 18 cuts of §9.6.
9. Favored-type lists (§9.7) serve only trader slots 1-2 and the first choose-1-of-3 item. Random loot stays uniform (DD).
10. New weight sets: GUARDED (shrines, mimics), HOARD and CHOICE (matching §13). ELITE also serves boss structures and quest Rare+ rewards.
11. Chests carry gold (1 / 3 / 2 / 5 × kill gold) and supply rolls (35 % / 100 % / 50 % / 100 %) from `pool.supplies`. The boss's counter-potion weighs ×3 on Glacius and Pyraxis hunts.
12. Minion gear chance is 0 %. Boss structures drop 2 × Strong gold and one ELITE roll. Director spawns drop half gold (`gold_kills` 0.5) and nothing else, except the Radiant Tendril's Radiant Shard 50 %. §12 adopted both (§12.3, §12.7, §12.10).
13. Legendaries:
    - unique per run, never in chests or trader stock, never renamed by affixes;
    - the six power sets are in §9.8;
    - Trophies' cap is +30, matching §5.8.
14. Coin Sack: a flat 25 gold, valuable (sells at full value), opening costs 1 turn.
15. The Scroll of Recall is refused while a creature that is hunting you is in view, and it never targets a scorched fountain (§13.7, §14.2).
16. Gold Find applies to found gold only. Pyraxis's ×1.25 applies to found gold, not quest gold; the Hunter's Gamble applies to both (§3, §13). The starting purse is 0.
17. Meat Ration value 8 (DD 6), above Honeycomb because it heals more. Every potion stacks to 5 (DD's port Health Potion and Respec stacked 3).
18. Auto-pickup setting All / Skip Common gear / Off, default All. Piles persist all run.
19. Loot volume targets (§9.12) are derived from §6.11's typical route at the sheet's drop rates: gear 30-40 (Pyraxis 40-50); Rare / Epic / Legendary 10-14 / 3-4 / ≈ 0.5 (Pyraxis 13-17 / 4-5 / ≈ 1.0). The sheet's 8 % Standard gear chance stays; the targets were lowered to match it, so the drop rates did not change.
20. **Champion drops are a layer, not a rank row** (§6.10): a champion keeps its kind's rank and entries, and the layer sets its gold (60 % × gold_for(L, 3)) and gear (one ELITE roll).

### Open questions

1. **Economy (§20 Q25).** At the sheet's 40 % sell rate, sales are about half of all gold: a Rare at IL 9 sells for 124 g, about 11 kills' gold. Keep it, or sell Common and Uncommon gear for less (for example 20 %) so gold comes from hunting?
2. **Boss-counter potions at traders (§20 Q26).** Fire Resistance (vs Pyraxis) and Cold Resistance (vs Glacius) come only from chest supply rolls today. Should the trader nearest the boss region stock one as a sixth supply row (§13 owns stock)?
3. **Magic Mapping and the lair (§20 Q15).** Per §14.7 a 25-gold scroll maps boss structures and the lair inside radius 20, which can skip Lair Intel. Keep it, or exclude the lair (and structures) so Intel stays the way to find it?
