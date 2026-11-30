# Research note: building blocks for traders, side quests, chests, fountains and food

Reader topic: what DailyDungeonGodot (DD) and DyingHero (DH) already have that Boss Extermination (BE) can use for
traders (store panel), NPC side quests (WoW-style, with progress and rewards), chests, fountains and food drops.
Paths are relative to each project's root (DD = `DailyDungeonGodot/`, DH = `DyingHero/`). Where DD docs and code
disagree, the code and data values below win (and the disagreement is flagged).

Sibling notes overlap on purpose and are not repeated here: `dd_items.md` (bag, piles, gold, consumables list, rarity,
quality, affixes), `dd_world_gen.md` (encounter placement inside floors, structures, biomes, spawn tables),
`dd_ui_tooltips.md` (tooltip framework).

**One-line verdict.** DD has no NPCs, no quests and no in-world shop panel. It does have (a) a fully built "interactable
prop with a story window and a one-turn act" system (the four *encounters*: wandering merchant, cursed fountain, blood
altar, prisoner) that is the right skeleton for BE's traders, fountains and quest givers; (b) a between-runs Market
whose pricing, stock-rolling and UI parts are reusable for a trader's store; (c) chests that BE can take almost as they
are; (d) 26 food items with an "Eat" heal; and (e) several progress/goal trackers (guild contracts, feats, the codex's
per-kind kill counts, the run tracker) whose hooks and vocabulary are the right base for a quest tracker. DH adds a tiny
goal tracker (progress/total + HUD list) and choose-1-of-3 chests, and nothing else on this topic.

---

## 1. How it works in play (player-facing rules)

### 1.1 Chests (DD)

- **Kinds of chest on a DD floor** (`scripts/core/dungeon/spawner.gd`, `scripts/core/dungeon/floor_builder.gd`):
  - **Loose chest** (`prop.chest`, "Chest"): `chests_per_floor` (1, the `SpawnTable` default) x the run config's
    `spawn_scale` (2 on the 40x40 daily floors, `data/config/dungeon_basicruins.tres`) per floor, on open cells that
    are neither corridor cells nor chokepoints; a chest never walls off a passage or seals another chest
    (`_drop_spoiled_cells`).
  - **Guarded Shrine** (`structure.shrine`, `data/dungeon/structure_shrine.tres`): a chest between two pillars with a
    guardian monster on the cell above it. Every non-entrance room has `structure_chance_per_room` 0.25 of one (all 26
    spawn tables). The guardian is an Ogre / troll / giant by floor band (`LevelRules.guardians`, `guardian_tops`
    11, 33), at the band's top level, rank STRONG.
  - **Hoard chest** (`prop.hoard`, "Hoard chest"): one on the last floor, in the goal room (the farthest room);
    rolls 2 items and gives 20 XP.
  - **Champion's / boss's hoard**: not a chest prop: a pre-rolled item (+ gold) dropped as a pile where the champion or
    boss dies (`scripts/core/champions/champions.gd` `on_slain`, `scripts/core/levels/bosses.gd` `on_slain`).
  - **Stash chest** (`prop.stash`): not loot; opens the shared stash (dropped feature, see 3.6 for its reusable UI).
- **Contents are rolled when the floor is built**, not when opened: `Spawner.spawn_on` rolls `loot_rolls` items on the
  floor's `loot:<f>` stream (a rarity by the weights, then an item of that rarity: `RarityPick`), then each gear item's
  affixes on `props:<f>` (`ItemForge.roll_stacks`) and its quality on `quality:<f>` (`Spawner.roll_quality`). The items
  live in `Entity.loot`.
- **Opening** (`scripts/core/turns/actions/interact_action.gd`): bump the chest, click it, or press `[e]` beside it
  (the HUD feature chip reads "Open the chest"). Costs **1 turn** (DECISIONS G20). Allowed from an adjacent cell (8-way)
  unless the diagonal squeezes between two wall corners. Refusals (no turn): "There is nothing here to use.", "The chest
  is out of reach.", "You can't squeeze between the walls.".
- **What happens** (DECISIONS UL1, the user's change of 2026-11-14): a bump animation; the chest's OPEN beat with
  sparkles in the **best item's rarity colour**; the log line "You open the chest: Long Sword. (+10 XP)" (or "...: it is
  empty."); gold in the loot (none in the shipped pools) goes straight to the purse (x Gold Find); the chest's XP is
  granted; the chest **despawns** and its items **fall as one pile on its cell**, glowing with the rarity loot aura
  (MJ4, `scripts/view/fx/loot_aura.gd`); the player steps on the pile (auto-pickup), presses G or clicks to take it.
  So opening a chest never fills the bag; the pickup counts the items as "found".
- **Tooltip** (`scripts/ui/tooltips/entity_tooltips.gd` l.475-476, 661-663): "Closed chest. Opening it takes 1 turn and
  grants 10 XP." / "Hoard chest: the final floor's treasure, two items. Opening it takes 1 turn." Contents are not
  shown before opening.
- **Map**: a chest is marked (`MM_CHEST` #FFE27A) **only while in view** (`scripts/ui/hud/map_painter.gd`
  `marker_color`); it is not remembered in the fog.
- **No locked chests, no trapped chests, no mimics** exist in DD. The proposal lists "a trapped chest" only as a later
  idea (`docs/proposals/encounters.md` §11). The ambush building block is `LurkerBehavior` (see 1.9).

### 1.2 The wandering merchant (DD's in-run trader, an *encounter*)

Source: `docs/proposals/encounters.md` §5.2, DECISIONS EN11, `scripts/core/encounters/encounters.gd`.

- Appears on 1 floor in 4, as one of 4 equally likely encounters (so on ~6.25 % of floors); a halfling on a blanket
  (`prop.merchant`, `assets/dcss/monster/halfling_new.png`), a NEUTRAL prop that blocks, never moves, cannot be hurt.
- First sight logs "A merchant has set out wares on a blanket." (once).
- Bump / click / `[e]` (chip "[e] Trade with the merchant") opens a **modal window** for free (no turn): title "A
  wandering merchant", the story ("A merchant has spread a blanket of wares between the stones. 'Coin first, friend.
  The way back up is long.'"), header "WARES · YOU CARRY 46 GOLD", **three ware rows** (icon, name in rarity colour,
  "WEAPONS · +1 STRENGTH" micro line, price in gold or in danger red when above the purse, key 1-3), buttons [Leave Esc]
  [Buy 1] [Buy 2] [Buy 3].
- **Buying** one ware costs **1 turn**: the price leaves the purse, the ware goes into the bag through the normal
  pickup path, the row turns SOLD (50 % alpha, "SOLD" badge), log "You buy: Long Sword (60 gold)." The window closes
  after each act; bump again for the next purchase.
- Refusals keep the window open, no turn: "Not enough gold: you need 12 more.", "Make room in your bag first.", "That
  ware is sold.", "Stand next to it first.". All three sold: "The merchant has nothing left to sell." (logged on bump).
- **Buy only.** Selling to the merchant was deferred ("Later").
- Wares: each drawn like a Market good (rarity by 45/35/17/3/0, an item of that rarity from the Market's goods pool, no
  duplicates), then affixes and quality rolled; priced at **125 % of the rolled item's value**.

### 1.3 The Market (DD's between-runs shop; dropped as a feature, mined for parts)

Source: `docs/proposals/market.md`, DECISIONS MK1-MK19 + UL4, UL7, UI_DESIGN §14, `scripts/core/market/**`,
`scripts/ui/market/**`.

- Main-menu screen (never in a run) with tabs **Buy · Sell · Smith**. Same stock for every player on a date (seeded by
  the daily date `market:<yyyymmdd>`).
- **Supplies** shelf: 5 fixed rows at fixed prices with a per-profile daily stock (one row only on Mon/Thu: "the
  alchemist"). Selecting a row shows a "‹ 2 ›" amount stepper and total.
- **Today's goods**: 8 tiles (4x2) drawn by rarity (45/35/17/3/0), no duplicates, each with a seeded price jitter
  90-110 %; a 9th "estate sale" slot (Rare or better) on some days.
- **Ten shelves a day, one per level band** of 10 levels (UL7): a hero sees its band's goods, never asking for a level
  above the band's top (their quality is capped at the band top's quality).
- **News**: 2 news items a day move the prices of categories (and what the Market pays), e.g. "Smiths' strike: weapons
  +20 %". Supplies and valuables ignore them.
- **Sell** tab: every stack of the bag and the stash, sorted by what the Market pays; **40 % of value** (with the news),
  valuables at **full value**; warnings, not refusals: "on Aria's hotbar · key 3", "your last healing item"; marking
  with Space, amounts with +/-, Enter sells, no confirmation; **Sold today** list = buyback at the price received (the
  undo).
- **Reserve** a good for a fee of 10 % (min 2): price locked 3 market days, 3 slots.
- **Details panel**: big icon, name, type line, "IF EQUIPPED" (as built: what the hero wears in that slot plus the
  item's own lines; the before/after numbers were deferred), PRICE ("Value 250 · caravan -20% · slot -4%"), YOUR GOLD
  (treasury, "80 short" / "left after buying"), the Buy button that says why it cannot act ("Need 80 more", "Sold
  out", "No room"); a wear note ("LV 20", "STR 27") when the hero cannot wear the good yet (buying is still allowed).
- Every command saves at once; refusals are toasts ("Not enough gold: you need 80 more.", "Make room in the bag or the
  stash first.", "Sold out today: back tomorrow.").

### 1.4 Fountains, altars and other healing (DD)

- **Cursed fountain** (encounter, EN12): "Dark red water bubbles in an old stone basin...". Window header "THE WATER ↔
  HP 21/34 · MP 14/20", lines "Restores your health and mana in full." (success) and "Then: Cursed, -2 Attack until the
  run ends. A cleanse lifts it." (warning), button [Drink Enter]. Drinking costs 1 turn, **once**, hero only:
  `hp.refill()`, `mana.refill()`, then 1 stack of `cond.cursed` (-2 Attack a stack, max 3 stacks, never decays,
  harmful so any cleanse lifts it, e.g. Potion of Curing). The prop switches to its dry sprite
  (`dungeon/dry_fountain.png`); bumping it again logs "The fountain is dry.".
- **Blood altar** (encounter, EN13): offers one Rare (85 %) or Epic (15 %) gear item, shown before the choice; price =
  30 % (Rare) or 50 % (Epic) of **max** HP, taken from **current** HP (not damage: no armour, cannot kill); refused
  "The altar would bleed you dry: you need more than 12 HP." Once; then "The altar has gone cold.".
- **Decorative fountains/altars** (`data/entities/deco_*fountain*.tres`, `deco_altar_*.tres`): pure scenery from the
  dressing step ("A stone fountain of clear water. It is only water."); block movement, give nothing.
- **Other ways to recover** (context for fountain design):
  - **Regeneration** (DECISIONS AT11): Mana Regen and Health Regen are amounts per 10 turns. The base hero has Mana
    Regen 1.25 + Willpower's share (2.5 / 10 turns at creation) and **Health Regen 0** (an orc gets 0.5); gear can add
    both. So in DD **HP does not come back on its own** for most heroes.
  - **Rest** (repeated Wait while HP/mana below max and regenerating, refused with a visible hostile; `RunQueries.
    rest_reason`). Costs turns, which BE's corruption timer makes expensive.
  - **Potions** (% of max) and **food** (flat), see 1.6.
  - Abyss landings refill HP/mana every 5th floor (dropped feature).

### 1.5 The prisoner (DD's only "NPC" with a name)

- A chained prisoner (`prop.prisoner`) with a rolled name/class/race (drawn from the guild's name tables,
  `data/guild/names_*.tres`, 8 names per race/sex). [Free Garrick] (1 turn, no price): the prop disappears, log "You
  break Garrick's chain. 'I will not forget this. Look for me at the Guild.'"; the reward arrives only at a saved leave
  (a guild applicant with a -25 % wage trait). Entirely guild-bound: dropped, but its **story / act / reward-later**
  shape is the closest thing in DD to a quest giver.

### 1.6 Food and healing consumables (DD)

- **26 foods** (Stale Bread + the 25 of the content update), category Supply, stacks of 9, use verb **Eat**: a flat
  heal of 3 to 15 HP (`HealEffect.amount`), **not scaled** by Willpower (an item use never scales,
  `HealEffect.scaled_amount`), refused at full HP ("Already at full health."), 1 turn like any item use (G20).
- **No hunger** mechanic exists (grep for hunger/starve finds only lore). Pets once "ate" one bread a payday (dropped).
- Food reaches the player only from **chests** (21 Common + 5 Uncommon foods sit in the chest pool: about 6.9 % of chest
  rolls are food; the hoard pool holds the 5 Uncommon ones), the Market's supply row (Stale Bread, 3 gold, 10 a day) and
  the Warrior's and Archer's starting kits (one Stale Bread each, `data/heroes/class_warrior.tres`,
  `class_archer.tres`). **Monsters drop only gold** (all 533 enemy templates, `drop_item = item.gold`).
- Potions heal a **share of Max Health** since LV29 (Healing 30 %, Heal Wounds 35 %, Greater Healing 50 %), mana potions
  a share of Max Mana (Mana 30 %, Magic 50 %, Restoration 25 % + 25 %). Food stayed flat, so it fades with level: an
  on-level reference hero has 81 HP at level 1, 150 at 10, 302 at 30 (`scripts/core/levels/reference_hero.gd`).

### 1.7 Objectives with progress and rewards (DD): none are NPC quests

| System | Player sees | When it is checked | Reward | Status in BE |
|---|---|---|---|---|
| **Guild contracts** (`scripts/core/party/contract_board.gd`) | 3 daily goals on the Guild screen ("Kill 15 or more enemies", 35 gold) | only at the run's end, on the RunResult | gold to the treasury | guild dropped; goal vocabulary reusable |
| **Feats** (`scripts/core/feats/run_feats.gd`) | "Feat earned: Dragonslayer. New title: the Dragonslayer." in the log the moment it happens | live hooks (hit, kill, find, floor left, depth) + run end | a title | dropped; the live-hook pattern is reusable |
| **Codex / bestiary** (`scripts/core/library/run_codex.gd`) | "New page: Goblin" at kill thresholds | live, per-kind kill counters and per-item find counters | Library pages, mastery bonus | dropped; per-kind counters reusable |
| **Run tracker** (`scripts/core/run/run_tracker.gd`) | the run summary (kills, items found, damage, rounds) | live totals | none | keep (end-of-game summary) |
| **Abyss bounty** (`scripts/core/abyss/abyss_rules.gd`) | "BOUNTY WAITS" | reaching a landing | 20 x floor gold | dropped |

### 1.8 DyingHero (what BE remakes)

- **No traders, NPCs, quests, fountains, food or shops** exist in DH (grep of `Assets/Scripts`, `Assets/Prefabs`:
  nothing). Gold exists only as a vestige: weak enemies carry 5 gold in a wallet (`Goblin_Enemy`, `Wolf_Enemy`,
  `Zombie_Enemy` prefab overrides of `MapElementWallet._gold`), transferred on kill, never spendable.
- **Map items** used by bumping them (`Assets/Scripts/Player/PlayerController.cs` `ResolveInteraction` -> every
  `MapAction` on the element): `HealthPotion_Item` (`HealMapAction`, heals 10), `ArmorUpgrade_Item`
  (`ArmorBonusAction`, +1 flat armour forever), `TreasureChest_Item` (`ChestOpenAction`: offers **3 random artifacts
  the hero does not own** from `TotalArtifactDatabase`, the player picks 1). The Classic generator scatters **30** of
  them (uniformly among the 3) on empty cells with |x| <= 7 and |y| <= 7 around the centre of a 21x21 map
  (`Assets/ScriptableObjects/MapGenerators/ClassicGenerator.asset`).
- **Goals** (`Assets/Scripts/Goals/`): a `Goal` component (required amount, description) registers a `GoalTracker`
  (progress, total, `OnProgressChange`, `OnComplete`) with `GameController.Goals`; `KillGoal` adds progress when its
  element dies; the HUD's `GoalListUI` prints "Goals:\n-Kill the Lich 0/1"; the game is won when every goal is complete
  (`GameController.HasCompletedAllGoals`). The three bosses carry `KillGoal`s ("Kill Armored Lizard", "Kill the
  Dragon", "Kill the Lich", amount 1). `InteractGoal.cs` is an empty stub.
- `MapElementDrops` (exp, gold, artifacts on death) exists on the base entity prefab (`_expDrop: 1`, `_goldDrop: 0`).

### 1.9 Ambushers (the mimic building block)

`scripts/core/ai/behaviors/lurker_behavior.gd` ("trapdoor spiders, mimics, eels"): the enemy spawns **lurking**
(invisible to the player's side, perceives nothing, waits); when a party member comes within `reveal_range` **2**
(Chebyshev, through walls) or hurts it, it reveals itself ("!" and a log line) and acts as a chaser that same turn.
Used by 8 kinds (Trapdoor Spider, Vine Stalker, Shadow Wraith, Shadow Demon, Unseen Horror, Lurking Horror, Electric
Eel, Swamp Worm). No mimic kind exists; BE's `Monster_16` (mimic chest) sprite fits this behaviour.

---

## 2. Data & numbers

### 2.1 Encounter rules (`data/encounters/encounters_rules.tres`, `scripts/core/encounters/encounter_rules.gd`)

| Field | Value | Meaning |
|---|---|---|
| `chance` | 0.25 | a floor rolls one encounter (never two) |
| `kinds` | prisoner, merchant, fountain, altar (weight 1.0 each) | draw order; a kind is skipped when its rules are missing (prisoner without guild, merchant without Market goods, altar without gear in the chest pool) |
| `merchant_wares` | 3 | wares set out (validator: 1-6) |
| `merchant_percent` | 125 | price in % of value |
| `altar_weights` | (0, 0, 17, 3, 0) | Rare 85 %, Epic 15 % |
| `altar_rare_percent` / `altar_epic_percent` | 30 / 50 | % of max HP |
| `curse` | `cond.cursed` | the fountain's price |
| `prisoner_trait` / `grateful_max` | `trait.grateful` / 3 | guild only |

Expected runs with at least one encounter = 1 − 0.75^floors (2 floors 44 %, 4 floors 68 %).

### 2.2 The four encounter kinds (`data/encounters/encounter_*.tres`, `data/entities/prop_*.tres`)

| Kind (enum) | Id / prop | Sprite → used sprite | Act label (chip) | Button | Discovery line | Used line |
|---|---|---|---|---|---|---|
| PRISONER (0) | `encounter.prisoner` / `prop.prisoner` | `monster/human_slave.png` → despawned | "Free the prisoner" | "Free Garrick" | "Chains rattle in the dark: someone is held prisoner here." | "The chains hang empty." |
| MERCHANT (1) | `encounter.merchant` / `prop.merchant` | `monster/halfling_new.png` (stays) | "Trade with the merchant" | "Buy" x3 (keys 1-3) | "A merchant has set out wares on a blanket." | "The merchant has nothing left to sell." |
| FOUNTAIN (2) | `encounter.fountain` / `prop.fountain` | `dungeon/blood_fountain.png` → `dungeon/dry_fountain.png` | "Drink from the fountain" | "Drink" | "A fountain of dark red water bubbles here." | "The fountain is dry." |
| ALTAR (3) | `encounter.altar` / `prop.altar` | `dungeon/altars/altar_makhleb_flame_1.png` → `altar_base.png` | "Kneel at the altar" | "Offer 12 HP" | "An altar burns with a cold flame." | "The altar has gone cold." |

Every prop template: `faction = NEUTRAL (2)`, `can_move = false`, `pushable = false`, `blocks_movement = true` (default),
no stat block, `interact = ENCOUNTER (5)`, `open_texture` = the used look. Window titles: "A prisoner in chains", "A
wandering merchant", "A cursed fountain", "A blood altar". Tooltip offer lines (`EntityTooltips.encounter_text`): "Free
them: they join your applicants.", "Wares: Long Sword, Ring Mail, Potion of Healing.", "Heals in full, then curses.",
"Offers Amulet of Vigour for 30 % of your health.", footer "[E] BESIDE IT OPENS THE WINDOW".

### 2.3 Encounter formulas (integers only)

| What | Formula (code) |
|---|---|
| Merchant price | `max(1, (max(0, value) * 125 + 50) / 100)` = round-half-up of value x 1.25 (`EncounterRoll.price_of`); `value` is the **rolled** item's (affixes +15 %/tier, quality factor), see 2.9 |
| Merchant price bands (base items) | Common 18-30, Uncommon 53-88, Rare 125-163, Epic 300-313 |
| Altar HP price | `max(1, (round(maxHP) * pct + 99) / 100)`, pct 30 or 50 (`Encounters.altar_price`); refused when `hp.current <= price` |
| Altar rarity | `RarityPick.pick(rng, altar_pool, (0,0,17,3,0))`; pool = gear (`SmithRules.is_gear`) of the floor's default biome chest pool |
| Fountain | `hp.refill()`, `mana.refill()`, `conditions.apply(cond.cursed, 1)` |
| `cond.cursed` (`data/conditions/cond_cursed.tres`) | `max_stacks` 3, `decay` NONE (0), `is_harmful` true (default), `StatModifier` Attack `value_per_stack` -2, colour (0.71, 0.45, 0.85) |
| Turn cost | opening the window 0; each act 1 (`EncounterAction`); stealth noise radius 3 (`StealthRules.noise_open`) |
| Draw order on `encounter:<f>` | chance → kind (`Weighted.pick_entry`) → room (`next_int`) → offer (merchant: 3 x [`RarityPick.pick` + `ItemForge` + quality]) |

### 2.4 Chest templates (`data/entities/prop_*.tres`, `scripts/core/defs/entity_template.gd`)

| Template | Sprite (closed → open) | `interact` | `loot_rolls` | `interact_xp` | `loot_weights` | Pool size |
|---|---|---|---|---|---|---|
| `prop.chest` "Chest" | `dungeon/chest_2_closed.png` → `chest_2_open.png` | CHEST (1) | 1 (default) | 10 | (run's) 45/35/17/3/0 | 621 |
| `prop.hoard` "Hoard chest" | `dungeon/chest.png` | CHEST (1) | 2 | 20 | 45/35/17/3/1 | 577 |
| `prop.stash` "Stash chest" | (stash) | STASH (2) | – | – | – | – |
| `prop.pile` "Item pile" | (by contents) | NONE | – | – | – | `blocks_movement = false` |

Pool composition (counted from the data):

| Pool | Common | Uncommon | Rare | Epic | Legendary | Weapons | Armour | Jewellery | Arcana | Supplies | Valuables |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `prop.chest` loot_pool | 157 | 205 | 173 | 86 | 0 | 221 | 146 | 72 | 87 | 66 | 29 |
| `prop.hoard` loot_pool | 0 | 205 | 173 | 86 | 113 | 224 | 152 | 74 | 74 | 30 | 23 |
| Market `goods_pool` | 115 | 166 | 159 | 86 | 0 | 221 | 146 | 72 | 87 | 0 | 0 |

(The status docs say 611 / 572 / 516: the data has grown since; numbers above are the current files.)

Effective rarity odds (one `pick_weighted` over all five weights, then MK16's fallback: nearest rarity below that has a
candidate, else nearest above):

| Roll | Common | Uncommon | Rare | Epic | Legendary |
|---|---|---|---|---|---|
| Loose / shrine chest (45/35/17/3/0) | 45 % | 35 % | 17 % | 3 % | 0 % |
| Hoard (45/35/17/3/1; no Commons → fall up) | 0 % | 79.2 % | 16.8 % | 3.0 % | 1.0 % |
| Altar (0/0/17/3/0) | – | – | 85 % | 15 % | – |
| Champion's hoard (`data/champions/champions_rules.tres`) | – | – | 70 % | 25 % | 5 % |

Food share of a loose-chest roll: 0.45 x 21/157 + 0.35 x 5/205 ≈ **6.9 %**. Shipped chest pools contain **no gold**.

Guarded Shrine (`data/dungeon/structure_shrine.tres`, `StructureDef.cells` = `StructureCell{offset, template}`):

| Offset | Template |
|---|---|
| (0, 0) | `prop.chest` |
| (-1, 0), (1, 0) | `prop.pillar` |
| (0, -1) | `enemy.ogre2` (replaced by the band's guardian: Ogre to band top 11, troll to 33, giant beyond) |

### 2.5 Rarity, value and price constants

| Constant | Value | Where |
|---|---|---|
| `GameRules.rarity_weights` (chest loot and Market goods) | 45, 35, 17, 3, 0 | `data/config/combat_rules.tres` |
| Value bands by rarity (base items) | Common 14-24, Uncommon 42-70, Rare 100-130, Epic 240-250, Legendary 480-520 | DECISIONS MK2, CU; `tools/content/tables/bands.tsv` |
| Rolled value | `round_half_up(base × (100 + 15 × tier_sum + 10 × plus) / 100 × qualityFactor)`, `qualityFactor = 1.045^(qualityLevel − 1)`, qualityLevel = 10 × q (Basic q=0 → 1.0) | `ItemForge.value_for`, `ItemQuality.value_factor`, `data/items/gear_rules.tres` (`value_growth` 0.045, `quality_step` 10) |
| Quality factors | Fine ×1.49, Superior ×2.31, Masterwork ×3.59, Exalted ×5.57, Mythic ×8.65 ... Divine ×50.3 | computed |
| Quality names | Basic, Fine, Superior, Masterwork, Exalted, Mythic, Ancient, Primal, Celestial, Divine | `ItemQuality.NAMES` |
| Drop quality | the band's lowest level's quality, then 1/6 a step down, 5 % a step up | `ItemQuality.roll` (`step_down_chance` 0.1667, `step_up_chance` 0.05) |
| Market quality weights (from the band cap down) | 30, 22, 16, 11, 8, 5, 3.5, 2, 1.5, 1 | `gear_rules.tres` `market_weights` |

### 2.6 Market numbers (`data/market/market_rules.tres`, `scripts/core/market/*.gd`)

| Field | Value |
|---|---|
| `step` | 2 (news + reservations on) |
| `goods_slots` | 8 (+1 estate slot, `estate_min_rarity` RARE) |
| `jitter_min` / `jitter_max` | 90 / 110 (whole %) |
| `news_per_day` | 2 (no repeats) |
| `sell_percent` | 40 |
| `fee_percent` / `fee_min` | 10 / 2 |
| `reserve_days` / `reserve_slots` | 3 / 3 |
| `level_bands` / `band_levels` | 10 / 10 (UL7: bands 1-10 ... 91+) |

PriceBook (`scripts/core/market/price_book.gd`, all integer):

| Price | Formula |
|---|---|
| Good | `max(1, (value × (100 + news) × jitter + 5000) / 10000)` |
| Sell (what the shop pays) | `max(1, value × 40 × max(0, 100 + news) / 10000)` (floor); **valuable = full value**; untraded (gold, no category, value 0) = 0 |
| Reservation fee | `max(2, (price × 10 + 99) / 100)` |
| No loop pays | shop pays at most 54 % of value (40 % on a +35 % day); a good costs at least 72 % (−20 % news × 0.90 jitter) |

Supplies (`SupplyDef{item, price, stock, weekdays, effect}`):

| Item | Price | Stock/day | Days | Effect text |
|---|---|---|---|---|
| `it.heal` Potion of Healing | 12 | 6 | every day | "Heals 15" (**stale text**: the skill heals 30 % of Max Health since LV29) |
| `it.bread` Stale Bread | 3 | 10 | every day | "Heals 5" |
| `it.scrollfire` Scroll of Fire | 18 | 3 | every day | "Casts Fireball" |
| `it.scrollfrost` Scroll of Frost | 18 | 3 | every day | "Casts Frost Bolt" |
| `it.respec2` Potion of Respec | 60 | 2 | Mon, Thu (1, 4) | "Refunds your points" |

News (`data/market/news/news_*.tres`, `MarketNewsDef{short_name, weight, percent, categories, extra_slot, effect}`):

| News | Weight | Effect |
|---|---|---|
| Quiet day | 30 | nothing |
| Smiths' strike | 10 | weapons +20 % |
| Caravan from the coast | 10 | jewellery −20 % |
| Armourers' fair | 10 | armour −15 % |
| The mage tower is buying | 10 | tomes, wands +25 % |
| War in the north | 10 | weapons, armour +15 % |
| Bandits on the road | 10 | all goods +10 % |
| A noble's estate sale | 10 | a 9th slot, Rare or better |

Item categories (`Enums.ItemCategory`): NONE 0, WEAPON 1, ARMOUR 2, JEWELLERY 3, ARCANA 4 ("Tomes and wands"), SUPPLY 5,
VALUABLE 6.

### 2.7 Food (`tools/content/tables/items.tsv` l.547-571, `spells.tsv` l.124-148, `data/items/it_bread.tres`)

All: category SUPPLY, `type_name` "Food", `max_stack` 9, use skill `skill.eat_*` (`HealEffect.amount`, self, range 0).

| Id | Name | Rarity | Value | Heal |
|---|---|---|---|---|
| `it.bread` | Stale Bread | Common | 3 | 5 (`skill.eat`) |
| `it.apple` | Apple | Common | 3 | 4 |
| `it.apricot` | Apricot | Common | 2 | 3 |
| `it.banana` | Banana | Common | 3 | 4 |
| `it.beef_jerky` | Beef Jerky | Common | 4 | 6 |
| `it.marrow_bone` | Marrow Bone | Common | 2 | 3 |
| `it.cheese` | Wedge of Cheese | Common | 4 | 6 |
| `it.choko` | Choko | Common | 3 | 4 |
| `it.raw_meat` | Raw Meat | Common | 4 | 8 |
| `it.rotten_meat` | Rotten Meat | Common | 2 | 3 |
| `it.mixed_fruit` | Mixed Fruit | Common | 3 | 5 |
| `it.grapes` | Grapes | Common | 2 | 3 |
| `it.lemon` | Lemon | Common | 2 | 3 |
| `it.lychee` | Lychee | Common | 3 | 4 |
| `it.orange` | Orange | Common | 3 | 4 |
| `it.pear` | Pear | Common | 3 | 4 |
| `it.rambutan` | Rambutan | Common | 3 | 4 |
| `it.sausage` | Sausage | Common | 5 | 8 |
| `it.snozzcumber` | Snozzcumber | Common | 4 | 6 |
| `it.strawberry` | Strawberry | Common | 2 | 3 |
| `it.sultanas` | Sultanas | Common | 2 | 3 |
| `it.honeycomb` | Honeycomb | Uncommon | 6 | 10 |
| `it.meat_ration` | Meat Ration | Uncommon | 6 | 12 |
| `it.pizza` | Slice of Pizza | Uncommon | 6 | 10 |
| `it.royal_jelly` | Royal Jelly | Uncommon | 8 | 15 |
| `it.ambrosia` | Piece of Ambrosia | Uncommon | 8 | 15 |

Sold to the Market a food fetches `max(1, floor(value × 0.4))` = 1-3 gold.

### 2.8 Healing and mana potions (`items.tsv`, `spells.tsv` l.105-123)

| Id | Rarity | Value | Effect |
|---|---|---|---|
| `it.heal` Potion of Healing / `item.healthpotion` Health Potion | Common | 12 | heal 30 % Max Health (`skill.potionheal`) |
| `it.potion_of_heal_wounds` | Uncommon | 20 | heal 35 % |
| `it.potion_of_greater_healing` | Rare | 35 | heal 50 % |
| `it.potion_of_mana` | Common | 14 | mana 30 % |
| `it.potion_of_magic` | Uncommon | 28 | mana 50 % |
| `it.potion_of_restoration` | Uncommon | 25 | heal 25 % + mana 25 % |
| `it.potion_of_regeneration` | Uncommon | 22 | `cond.regenerating` 6 stacks |
| `it.potion_of_curing` | Common | 16 | cleanse (lifts Cursed) |

(Full consumable list: `dd_items.md` §2.12.)

### 2.9 Gold and XP income (the economy a trader must fit) — `data/levels/levels_rules.tres`, `scripts/core/levels/levels.gd`

| Quantity | Formula / value |
|---|---|
| Gold per kill (`Levels.gold_for`) | `max(1, round(7.5 × 1.045^(L−1) × rankFactor))`: standard L1 8, L10 11, L20 17, L30 27 |
| Rank factors (`rank_reward`) | minion 0.3, standard 1, strong 2, elite 5, boss 20 |
| Found gold | × (1 + Gold Find), round half to even (`RunSession.found_gold`, AT13) |
| Kill XP (`Levels.kill_xp`) | `max(1, round(6 × 1.06^(L−1) × rankFactor))`, −20 % per level more than 5 below the hero, 0 from 10 below |
| Chest XP | flat 10 (hoard 20) × run multiplier × race bonus (`Experience.gain_for`) |
| Every enemy drops gold | 533/533 templates `drop_item = item.gold`; summons drop nothing (G28) |
| Item value growth | 4.5 %/quality level, same rate as gold per kill (so prices keep pace with income) |

Rule of thumb from the data: a Common ware (merchant 18-30) costs ~2-4 standard kills at level 1; a Rare (125-163) ~16-20.

### 2.10 Regeneration and HP reference

| Quantity | Value | Where |
|---|---|---|
| Player block Max Health / Max Mana | 30 / 10 (+ attributes) | `data/stats/statblock_player.tres` |
| Mana Regen | 1.25 base + Willpower share (2.5 per 10 turns at creation) | statblock, AT5/AT11 |
| Health Regen | 0 (orc race +0.5 per 10 turns) | `data/heroes/race_orc.tres` |
| Regen tick | each start-of-turn: store += stat/10, gain whole points | `scripts/core/turns/turn_system.gd` `_regenerate` |
| Reference hero HP | 81 (L1), 150 (L10), 302 (L30), 530 (L60) | `scripts/core/levels/reference_hero.gd` |

### 2.11 Guild contracts (`data/guild/contracts/*.tres`, `ContractDef{goal, amount, reward, needs_members}`)

`ContractDef.GOALS`: `kills`, `turns_under`, `damage_under`, `health_at_least`, `gold_at_least`, `items_at_least`,
`nobody_falls`, `member_kills`.

| Id | Goal | Amount | Reward |
|---|---|---|---|
| `contract.kills15` | kills | 15 | 35 |
| `contract.kills25` | kills | 25 | 50 |
| `contract.quick300` | turns_under | 300 | 25 |
| `contract.quick200` | turns_under | 200 | 40 |
| `contract.unhurt60` | damage_under | 60 | 30 |
| `contract.healthy50` | health_at_least (%) | 50 | 20 |
| `contract.gold60` | gold_at_least | 60 | 20 |
| `contract.items8` | items_at_least (gold excluded) | 8 | 20 |
| `contract.nofalls` | nobody_falls | – | 20 (needs members) |
| `contract.memberkills6` | member_kills | 6 | 25 (needs members) |

Board: `contracts_per_day` 3 with 3 different goals, Fisher-Yates shuffle on `contracts:<day seed>`; pay scaling
`reward_of = max(1, round(reward × band_factor))` (× weekend factor); `met()` evaluated on the final `RunResult`.

### 2.12 Feat kinds (`Enums.FeatKind`, 17, append-only)

Live (checked at the moment, `FeatDef.is_live()`): LEAVE_FLOOR_UNARMED, CLEAR_FLOOR_UNARMED, KILLS_IN_ROUND, **KILL**
(a specific `enemy: EntityTemplate`), ABYSS_DEPTH, **FIND_RARITY** (an item of rarity ≥ amount). End of run: ESCAPE,
ESCAPE_AT_HP, ESCAPE_UNHURT, ESCAPE_WITHIN, ESCAPE_WITH_PURSE, ESCAPE_WITH_PARTY, CLEAR_EVERY_FLOOR, BOUT_WON,
BOUTS_IN_A_DAY, LEVEL, DAILIES. Completion log line: `"Feat earned: %s. New title: %s."` (tone progress).

### 2.13 UI tokens and sizes worth keeping

| Item | Value | Where |
|---|---|---|
| Encounter window | `DialogPanel` 408 wide (376 at 800x450), story clipped to 3 lines when compact | `scripts/ui/windows/encounter_window.gd`, UI_DESIGN 25.2 |
| Map marks | chest `MM_CHEST` #FFE27A (in view only), encounter `MM_ENCOUNTER` #B693FF (once seen; used → `TEXT_DIM`), stash #66B3FF, item pile `MM_ITEM` #E9E5D9 | `ui/theme/ui_palette.gd`, `scripts/ui/hud/map_painter.gd` |
| Goods tile | 72x106, 40x40 well framed in rarity colour, SOLD at 45 % alpha + desaturated icon | `scripts/ui/market/goods_tile.gd` |
| Supply row | 36 px, 34x34 well | UI_DESIGN 14.4 |
| Encounter open sound | `&"encounter_chime"` | `scripts/ui/play/run_dialogs.gd` `open_encounter` |
| Window opening juice | staged opening `UiMotion.open_staged(... UiOpening.CAP_WINDOW ...)` | `encounter_window.gd` |

### 2.14 DyingHero numbers

| Item | Value | Where |
|---|---|---|
| HealthPotion_Item | `_healAmount: 10` | `Assets/Prefabs/Resources/Items/HealthPotion_Item.prefab` |
| ArmorUpgrade_Item | `_flatArmorBonus: 1` | `.../ArmorUpgrade_Item.prefab` |
| TreasureChest_Item | `_lootPool` = TotalArtifactDatabase, 3 choices, no repeats, excludes owned | `.../TreasureChest_Item.prefab`, `ChestOpenAction.cs` |
| Items per map | `_itemAmount: 30`, within |x|,|y| ≤ 7, map −10..10 | `ClassicGenerator.asset` |
| Boss goals | `_requiredAmount: 1`, "Kill Armored Lizard" / "Kill the Dragon" / "Kill the Lich" | `Assets/Prefabs/Resources/EnemyBoss/*.prefab` |

---

## 3. Code map

### 3.1 Encounters: the interactable-prop pattern (DD, module M35, ~43 KB of core code)

| File | Bytes | Role | Depends on |
|---|---|---|---|
| `scripts/core/encounters/encounter_def.gd` | 1 065 | `EncounterDef` (Definition): `kind`, `weight`, `template`, `title`, `story`, `discovery`, `act_label`, `used_line` | `EntityTemplate` |
| `scripts/core/encounters/encounter_rules.gd` | 2 108 | `EncounterRules`: chance, kinds, merchant/altar numbers, curse, prisoner trait; `kind_def`, `altar_percent` | `ConditionDef`, `TraitDef` (guild) |
| `scripts/core/encounters/encounter.gd` | 2 039 | `Encounter` (RefCounted, run state): def, floor, room, cell, prisoner draws, `wares: Array[ItemStack]`, `prices`, `sold`, `offer`, `hp_percent`, `used`, `discovered`; `is_used()`, `ware_count()` | guild defs (prisoner) |
| `scripts/core/encounters/encounter_roll.gd` | 10 106 | `EncounterRoll` (static): `roll`, `place` (spawns the prop via `run.factory`, sets `Entity.encounter`), `kinds_for`, `eligible_rooms`, `placement_cell` (Chebyshev rings from the room centre; free, not corridor/choke/reserved, no fixed prop among 8 neighbours), `price_of`, `altar_pool`, `_roll_wares`, `_roll_offer` | `RarityPick`, `ItemForge`, `Spawner` (`loot_weights`, `smith_rules`, `roll_quality`, `is_choke`, `is_reserved`), `MarketRules.goods_pool`, `GuildConfig` |
| `scripts/core/encounters/encounters.gd` | 12 736 | `Encounters` (static): `reason` (all refusals), `act`, `altar_price`, `near` ([e]), `view` (window/tooltip data dictionary), `note_seen` (discovery line), `result_lines`, `_free`, `_buy`, `_drink`, `_offer`, `_take` (→ `ItemPiles.take_into_bag`), `_fits` | `ItemPiles`, `VisualEvent`, `InteractAction.CORNER_REASON` |
| `scripts/core/encounters/encounter_records.gd` | 3 955 | prisoner → guild applicant save records | guild, save (drop) |
| `scripts/core/turns/actions/encounter_action.gd` | 1 458 | `EncounterAction(target_id, choice)`: hero only, bump event + `Encounters.act`, 1 turn | `Action` |
| `scripts/ui/windows/encounter_window.gd` | 10 749 | `EncounterWindow` (RefCounted over `Overlay.dialog(DialogSpec)`): `open(run, target_id, submit)`, `act(choice)` (inline refusal via `dialog.set_error`), ware rows, Buy buttons with keys 1-n, staged opening | `DialogSpec`, `GameDialog`, `Overlay`, `UiMotion`, `RunQueries.encounter_view` |
| `scripts/ui/play/run_dialogs.gd` `open_encounter` | (26 519 total) | opens the window (used prop → rejection line), plays `encounter_chime` | |
| `scripts/ui/tooltips/entity_tooltips.gd` `encounter_text` | (33 209 total) | one-line offer for tooltips | |
| `scripts/ui/hud/hud.gd` `feature_for` | (50 441 total) | the [e] chip text: stairs, exit, pile, chest, stash, then encounter `act_label`, then champion door | |
| `scripts/ui/hud/map_painter.gd` `marker_color` | 5 827 | map/minimap marks per `InteractKind` | `UiPalette` |
| `RunSession` (`scripts/core/run/run_session.gd`) | (94 554 total) | `freed`, `encounter_log`, `update_fov → Encounters.note_seen`, result lines | |
| `RunQueries` (`scripts/core/run/run_queries.gd`) | (50 277 total) | `encounter_at(cell)`, `encounter_view(id)`, `encounter_near()` | |
| Data | – | `data/encounters/*.tres` (5), `data/entities/prop_{prisoner,merchant,fountain,altar}.tres` + `kind_*.tres`, `data/conditions/cond_cursed.tres` | |
| Enums | – | `Enums.EncounterKind {PRISONER, MERCHANT, FOUNTAIN, ALTAR}`, `Enums.InteractKind {NONE, CHEST, STASH, STAIRS_DOWN, EXIT, ENCOUNTER, CHAMPION_DOOR...}` | |

### 3.2 Market (DD, module M21/M22)

| File | Bytes | Role | Reuse |
|---|---|---|---|
| `scripts/core/market/price_book.gd` | 2 022 | `goods_price`, `sell_price`, `fee`, `trades` (pure, integer) | **as-is** |
| `scripts/core/market/supply_def.gd` | 788 | `SupplyDef{item, price, stock, weekdays, effect}`, `open_on` | as-is (ignore weekdays) |
| `scripts/core/market/market_good.gd` | 820 | `MarketGood{slot, item, jitter, estate, news_percent, price, quality}` | as-is |
| `scripts/core/market/market_news_def.gd` | 1 123 | category price modifiers | adapt → trader/biome "specialty" modifiers |
| `scripts/core/market/market_stock.gd` | 9 080 | `roll(market, weights, day_seed, smith, band)`: news, 8 slots (`RarityPick` + jitter, no duplicates), estate slot, qualities capped by level band, supply rows by weekday | adapt (seed by trader, not date) |
| `scripts/core/market/market_rules.gd` | 3 620 | `MarketRules` (slots, pool, supplies, news, rates, bands: `band_of`, `band_top`) | adapt into a `TraderDef` |
| `scripts/core/market/market_ops.gd` | 18 936 | buy good / supply, sell (all-or-nothing lines), buyback, reserve/renew/cancel, `sellable` (hotbar and last-heal warnings), `is_healing`, `can_wear`; works on **save records** (profile bag + stash) | mine the rules; rewrite for the in-run `Inventory` |
| `scripts/core/market/market_state.gd` | 10 874 | the profile's saved market dictionary (date, bought, sold today, reservations) | drop |
| `scripts/core/market/market_calendar.gd` | 3 505 | yyyymmdd arithmetic | drop |
| `scripts/core/items/rarity_pick.gd` | 2 535 | `pick(rng, pool, weights, skip)`, `fallback`, `candidates` | **as-is** |
| `scripts/ui/market/market_screen.gd` | 88 624 | the whole Market `MenuScreen` (Buy/Sell/Smith tabs, keys, layout) | drop the class, copy layout ideas |
| `scripts/ui/market/goods_tile.gd` | 9 453 | goods tile + static `well(def, game, box, dim)` (rarity-framed icon) and `arrow` | adapt |
| `scripts/ui/market/market_text.gd` | 25 216 | toasts and lines ("Bought 2 Potions of Healing (-24).", sell notes, price line, wear note "LV 20") | adapt |
| `scripts/ui/market/market_dialogs.gd` | 5 333 | Reserve dialog | drop |
| `scripts/ui/market/smith_tab.gd` | 20 374 | smith (upgrade/salvage) | drop (smith dropped) |

### 3.3 Chests and loot (DD)

| File | Bytes | Role |
|---|---|---|
| `scripts/core/turns/actions/interact_action.gd` | 6 824 | `InteractAction`: chest/stash validate + `_open_chest` (OPEN colour, loot line, gold → purse, XP, despawn, pile), `open_color`, `_loot_text` |
| `scripts/core/dungeon/spawner.gd` | 28 569 | `roll_loot(template, rng, weights, extra_rolls)`, `spawn_on` (loot → affixes → quality → factory), `loot_weights`, `chest_weights`, `smith_rules`, chest placement loop, `is_choke`, `is_reserved` |
| `scripts/core/defs/entity_template.gd` | 5 498 | `loot_pool`, `loot_rolls`, `loot_weights`, `interact_xp`, `open_texture`, `interact`, `drop_item`, `drop_count` |
| `scripts/core/defs/spawn_table.gd` | – | `chest_template`, `chests_per_floor`, `structures`, `structure_chance_per_room` (per biome) |
| `scripts/core/defs/structure_def.gd`, `structure_cell.gd` | 318 + 474 | multi-cell set pieces (offset → template) |
| `scripts/core/entity/item_piles.gd` | 15 275 | `landing_cell`, `drop`, `pick_up`, `take_into_bag` (gold → purse, finds counted), `_count_found` (tracker, codex, feats hooks) |
| `scripts/core/items/item_forge.gd` | 26 839 | affixes and value of rolled items (`roll_stacks`, `value_for`, `with_quality`, `property_lines`) |
| `scripts/core/combat/death_service.gd` | 9 696 | `_drop_loot`: drops only `template.drop_item` × `MonsterLevels.gold_of`; then `Champions.on_slain`, `Bosses.on_slain` hoards |
| `scripts/view/fx/loot_aura.gd` (+ `.gdshader`) | – | the rarity glow, beam (Legendary), motes, flare on first sight |
| `scripts/core/ai/behaviors/lurker_behavior.gd` | 1 374 | the ambusher (mimic) behaviour |

### 3.4 Progress tracking (DD)

| File | Bytes | Role | Hook called from |
|---|---|---|---|
| `scripts/core/run/run_tracker.gd` | 6 125 | kills, rounds, `found_items` (def + count), damage, floors, XP, cause of death | `DeathService`, `ItemPiles`, `DamageService`, `Experience`, `TurnSystem` |
| `scripts/core/feats/run_feats.gd` | 10 773 | `note_hit`, `note_kill(run, victim, killer)` (→ log lines), `note_find(def)`, `note_floor_left`, `note_depth`, `finish(result)` | `DamageService._resolve`, `DeathService.on_lethal`, `ItemPiles._count_found`, `RunSession.descend` |
| `scripts/core/feats/feat_def.gd`, `feat_rules.gd`, `feats.gd` | 1 745 + 1 883 + 5 624 | feat content, chapters, profile titles | |
| `scripts/core/library/run_codex.gd` | 6 311 | per-kind kill counter `_kills[template_id]` with step thresholds and lines; `note_find(def, count)` per base item | `DeathService.on_lethal`, `ItemPiles._count_found` |
| `scripts/core/party/contract_def.gd`, `contract_board.gd` | 1 507 + 6 588 | goal + amount + reward; `roll`, `met`, `reward_of`, `payout`, `gold_of`, `items_found` | `RunSession.confirm_leave` |
| `scripts/core/items/inventory.gd` | 19 210 | `count_of(def)`, `remove_def(def, count)`, `room_for(def)`, `add`, `transfer` (deliveries, turn-ins) | |

### 3.5 Consumption (DD)

`scripts/core/skills/effects/heal_effect.gd` (8 100: `amount`, `percent`, refuses at full HP),
`scripts/core/skills/effects/restore_mana_effect.gd` (3 073: amount or percent), `scripts/core/items/item_use.gd`
(14 859: verbs "Eat"/"Drink"/"Throw", `use_skill_of`, `is_pure_self_heal`, `restores_health`),
`scripts/core/turns/actions/use_item_action.gd` (6 939, 1 turn), data `data/items/it_*.tres`,
`data/skills/skill_eat*.tres`, `skill_drink_*.tres`, generator rows `tools/content/tables/items.tsv` / `spells.tsv`.

### 3.6 In-run "session" UI next to a prop (DD stash: a trader-panel template)

`RunSession.open_stash / close_stash / stash_deposit / stash_withdraw / stash_move / stash_deposit_all` (free, no
turn, only while adjacent to the stash chest; `TurnSystem._close_stash_out_of_reach` ends the session when the hero
moves away) and `scripts/ui/windows/stash_tab.gd` (17 528: a 7-column grid beside the 5-column bag, pitch 38,
click/Shift-click/drag transfers, a refused transfer shakes the grid). This is the closest DD has to a two-pane "shop |
bag" panel with drag-to-sell.

### 3.7 DyingHero files

`Assets/Scripts/Goals/Goal.cs` (665), `GoalTracker.cs` (853), `KillGoal.cs` (421), `InteractGoal.cs` (299, empty),
`Assets/Scripts/UI/HUD/GoalListUI.cs` (836), `Assets/Scripts/GameController.cs` (`Goals`, `AddGoal`,
`HasCompletedAllGoals`), `Assets/Scripts/Map/Actions/{MapAction, ChestOpenAction, HealMapAction, GoldMapAction,
ArmorBonusAction}.cs` (each < 700), `Assets/Scripts/Map/MapElementDrops.cs` (999), `MapElementWallet.cs` (865),
`Assets/Scripts/Artifacts/ArtifactDatabase.cs` (`GetRandomArtifacts(amount, repeatable, exclude)`).

### 3.8 What a port copies, in order

1. `RarityPick`, `PriceBook`, `SupplyDef`, `MarketGood`, `Weighted`, `SeededRng` (already ported with the core).
2. `EntityTemplate` loot fields + `Spawner.roll_loot/spawn_on/chest_weights` + `InteractAction` + `ItemPiles` (chests
   work end to end).
3. The encounter skeleton generalised: `EncounterDef/Encounter/Encounters/EncounterAction/EncounterWindow` →
   BE `PoiDef/Poi/Pois/PoiAction/PoiWindow` (or keep the names) with kinds TRADER, FOUNTAIN, QUEST_GIVER (+ ALTAR,
   PRISONER if wanted).
4. Hooks for quests in `DeathService.on_lethal` and `ItemPiles._count_found` next to the tracker's.
5. UI: `DialogSpec`-based windows, `GoodsTile.well`, the stash two-grid layout, `MapPainter` marks, `Hud.feature_for`.

---

## 4. Coupling to dropped features (and how to cut it)

| Coupling | Where | Cut |
|---|---|---|
| Encounters are rolled **per floor, per room** on `encounter:<f>` after the stash chest (FloorBuilder step 8), placed in "eligible rooms" (not room 0, not the goal room) | `FloorBuilder.build`, `EncounterRoll.roll/eligible_rooms` | Replace room choice by BE's own POI placement (region/biome slots); keep `placement_cell`'s cell tests (free, not choke, no fixed prop among the 8 neighbours) |
| Merchant wares come from `run.game.market.goods_pool` (Market content); the merchant kind is skipped without a Market | `EncounterRoll.kinds_for`, `_roll_wares` | Give the trader its own `goods_pool` (or category filter over the chest pool) |
| Ware/offer quality from the **floor band** (`Spawner.roll_quality(run, dfloor, …)`, `quality:<f>`) | `encounter_roll.gd` | Use the hero's level (or the region's level band) → `ItemQuality.for_level` |
| Altar pool = gear of the floor's **default biome** chest pool (`dfloor.biomes[0].spawn_table.chest_template`) | `EncounterRoll.altar_pool` | Use the POI's biome chest template |
| Prisoner: guild archetypes, bodies' name tables, `CompanionKit`, `PlayerProfile.grateful`, save schema 7, `RosterOps.sign_grateful`, Applicants tab | `encounter_records.gd`, `RunSession._commit_grateful`, guild UI | Drop the kind, or rework as a rescue quest with an immediate reward |
| `EncounterAction` makes chest noise | `Stealth.note_action` (`noise_open` 3) | Remove (stealth dropped) |
| Finds from encounters/chests log **codex** and **feats** lines | `Encounters._take`, `InteractAction._open_chest`, `ItemPiles._count_found` | Delete those two branches; put the quest hook there instead |
| `RunResult.encounters` → run summary SAVED card lines | `RunSession._make_result`, `RunSummaryScreen.encounter_lines` | Keep as BE end-screen lines if wanted; drop "saved leave" wording |
| Market: daily date seed (`market:<yyyymmdd>`), `MarketCalendar`, per-profile `MarketState` save, reservations, news by day, ledger sales/purchases (`Ledger.append`), payroll quote (guild), shared stash as a sale source/destination, `MenuScreen` between runs, Smith tab, level band remembered in the save (`market.band`) | `scripts/core/market/*`, `scripts/ui/market/*`, `SaveService/SaveManager.market_*`, `Ledger` | Keep only PriceBook/SupplyDef/MarketGood/slot-rolling; seed per trader from the world seed; stock lives on the trader entity; no save beyond the run state |
| Contracts: guild phase gate, daily seed, weekend sizes, members' goals, treasury, run-end evaluation only | `contract_board.gd` | Keep the goal vocabulary and `met`/`reward_of` shape; evaluate live against a quest state instead of a `RunResult` |
| Feats: profile titles, Library Feats tab, bouts/Abyss/dailies kinds | `feats/*` | Keep `RunFeats`' hook points and "earned → log line" pattern only |
| Codex: Library books, schema, mastery bonus | `library/*` | Keep the per-kind counter idea only |
| Chests: `spawn_scale`, weekend extra chests and hoard rolls, hoard only on the **last floor**, stash chest on floor 0, the Library's items book built from the chest pools, golden pins on `loot:<f>` | `Spawner`, `FloorBuilder`, `LibraryRules.loot_sources`, tests | Chest counts become map-gen parameters per biome/boss; the hoard template can become a boss-reward or "big chest" template |
| Abyss landing rest/purse | `abyss/*` | Drop; fountains replace it |
| Stash session UI | `stash_tab.gd`, `RunSession.stash_*` | Shared stash dropped, but the adjacency session + two grids are the trader panel's template |

---

## 5. Recommendations for Boss Extermination

### 5.1 Traders (store panel)

- **Reuse the encounter skeleton, not the Market screen.** Model a trader as a NEUTRAL, blocking, immobile prop with
  `interact = ENCOUNTER` (or a new `TRADER` kind), its state on `Entity.encounter`-like field (wares, prices, sold,
  supply stock). Opening is free (bump / click / `[e]`, chip "Trade with ..."), exactly as EN7/EN21.
- **Stock**: N goods slots rolled like `MarketStock._roll_slot` (rarity by weights → item, no duplicates, jitter
  90-110) + fixed **supply rows** (`SupplyDef`: potions, food, scrolls) with limited stock. Quality from the hero's level
  capped like UL7 (`MarketStock.quality_cap`, `ItemQuality.for_level`), so a trader never sells gear the hero cannot
  wear. Seed from the world seed + trader index (deterministic per world, no dates).
- **Price**: `PriceBook.goods_price(value, specialty%, jitter)`; DD's in-run merchant used a flat 125 % of value (a
  premium over the Market's ~100 %), which suits a remote trader. Valuables (29 in the chest pool, values 18-120)
  and the 40 % sell rate (`PriceBook.sell_price`) give looting a gold sink/source if selling is enabled.
- **Selling** (recommended for BE): copy `MarketOps.sellable`'s warnings ("your last healing item", hotbar) and the
  buyback list (sold-this-visit at the price received) as the undo; refuse gold and untraded items
  (`PriceBook.trades`).
- **Panel**: a dungeon window built like `StashTab` (shop grid beside the bag, click = buy, drag a bag item onto the
  shop = sell) plus a details column copied from the Market (big rarity well, IF EQUIPPED, PRICE, YOUR GOLD, a Buy
  button that names why it cannot act: "Need 80 more", "No room", "Sold out"). Keep `GoodsTile.well` for icons, SOLD
  states, rarity colours and the gold coin (UL4). The 3-row `EncounterWindow` is too small for a store (its Buy keys
  stop at 9).
- **Turn cost**: decide (Q1). DD charges 1 turn per merchant purchase (a story act, EN11) and opens its window for free,
  while the stash charges only the bump that opens a session and makes every transfer free (G20, G24's amendment).
  With BE's corruption timer, the stash rule ("the opening bump costs 1 turn, transactions inside the panel are free,
  walking away closes it") reads best for a multi-item store.
- **Biome specialties**: `MarketNewsDef` (signed % per category, an extra Rare+ slot) is a ready-made data shape for
  "this trader sells weapons 20 % cheaper" or "the lizard's cold presence makes potions dearer".

### 5.2 NPC side quests (WoW-style)

DD has no quest system; build a small one from these parts:

- **Content**: `QuestDef` (Definition) = `ContractDef` widened: `goal` (`kill_kind`, `kill_family`, `kill_any`,
  `collect_item`, `deliver_item`, `use_poi` (fountains/chests/shrines), `destroy_structure`, `explore`), `target`
  (`EntityTemplate` / family `StringName` / `ItemDef`), `amount`, rewards (gold, XP, item rule), texts (offer story,
  progress line, completion line, `discovery` line), biome allowlist, min level. Mirror `EncounterDef`'s text fields.
- **State**: `Quest` (RefCounted) = `Encounter` + `GoalTracker` (DH): `progress`, `total`, `accepted`, `completed`,
  `turned_in`, the giver's entity id.
- **Hooks** (same places DD feeds feats/codex): `DeathService.on_lethal` → `quests.note_kill(victim, killer)` (filter
  summons like `RunTracker`, G28); `ItemPiles._count_found` → `quests.note_find(def, count)`; the POI acts →
  `quests.note_use(kind)`; deliveries check `Inventory.count_of(def)` and remove with `Inventory.remove_def` at
  turn-in. Return log lines like `RunFeats` ("Quest updated: Rats 3/8", "Quest complete: return to Hilde").
- **Giver window**: `EncounterWindow`'s DialogSpec layout: title + portrait well, story, "THE TASK" section with
  objectives and rewards, buttons [Leave Esc] [Accept Enter] / [Complete Enter]; refusals inline ("Bring 5 Raw Meat:
  you have 3."). Names: reuse the guild name tables (`data/guild/names_*.tres`, 8 per race/sex) for givers.
- **Tracking UI**: DH's `GoalListUI` idea ("desc p/t" list) as a compact HUD panel; the boss objective can be the first
  "quest" in the same list (DH's KillGoal on bosses; also "destroy the N required structures").
- **Rewards scaled by level**: gold = k × `Levels.gold_for(L, STANDARD)`, XP = k × `Levels.kill_xp(L, STANDARD, L)`
  (k ≈ number of kills the quest is worth); item rewards via `RarityPick` over the chest pool's gear with the altar's
  or champion's weights, or DH's **choose 1 of 3** (`ArtifactDatabase.GetRandomArtifacts` excluding owned).
- **Map**: givers marked once seen (like `MM_ENCOUNTER`), with an "available / in progress / ready" glyph; dim once
  done (`TEXT_DIM`, as a used encounter).

### 5.3 Chests

- **Reuse as-is**: `prop.chest`/`prop.hoard` templates, `Spawner.roll_loot/spawn_on` (rolled at generation), affixes
  and quality, `InteractAction._open_chest` with UL1 (loot falls as a glowing pile), `open_color`, the loot aura.
- **Adapt**: chest counts and pools per biome through `SpawnTable.chest_template` / `chests_per_floor` (already per
  biome in data; all 26 DD tables use `prop.chest`); bosses with "more chests" = a multiplier on that count; the Guarded
  Shrine `StructureDef` as a "guarded chest" set piece; the hoard template as a boss reward or rare "big chest".
- **Fix for BE's map**: mark chests on the world map once seen until opened (DD marks them only in view).
- **XP**: DD's flat 10 XP falls behind kill XP (6 × 1.06^(L−1)); scale chest XP by level band or by chest tier.
- **Mimic**: an enemy template with `LurkerBehavior` (`reveal_range` 2) and the `Monster_16` sprite; it is hidden from
  lists and marks while lurking for free. Decide what its tooltip shows before reveal (Q9).
- **Locked/trapped chests**: not in DD; traps (`scripts/core/traps/`: blade, net, dart, teleport, alarm) are a ready
  effect library if trapped chests are wanted (stealth-based spotting is dropped).

### 5.4 Fountains

- Port the FOUNTAIN act (`hp.refill()`, `mana.refill()`, used sprite via `open_texture`, discovery and used lines, map
  mark) as its own POI kind with data: `restore_hp_percent`, `restore_mana_percent` (100 = full), `uses` (1, n or
  infinite), `cooldown_turns`, optional `condition` (DD's curse, or a blessing), optional cleanse.
- Because base Health Regen is 0 and resting burns corruption-timer turns, fountains will be the main HP sustain
  besides potions; their count per biome is a key balance lever (Q5).
- Art needs two states per fountain (full / dry or cooling down) at 128x128.

### 5.5 Food and creature drops

- **Reuse** the 26 food items and Eat skills as they are (data-driven; values 2-8 gold, stacks of 9).
- **Rebalance**: flat 3-15 HP is ~4-18 % of HP at level 1 and ~1-5 % at level 30; switch to `HealEffect.percent`
  (already supported, LV29) or a small percent + flat, if food must matter at all levels (Q7).
- **Drop pools (new code, small)**: `Spawner.spawn_on` already rolls `Entity.loot` for **any** template with a
  `loot_pool`, but `DeathService._drop_loot` drops only `drop_item`. Either (a) also `ItemPiles.drop(run, victim.cell,
  victim.loot)` on death and give creatures `loot_pool`/`loot_rolls`/`loot_weights`, or better (b) a `DropTable`
  resource (entries `{item, chance, min, max}`, plus gold) rolled at death on a drops stream, so "almost always drops
  Raw Meat (90 %)" is one row. Suggested family → food: beasts/hounds → Raw Meat, Beef Jerky; vermin → Rotten Meat,
  Marrow Bone; hive/bees → Honeycomb, Royal Jelly; fungi/plants → fruit; humans/goblinoids → Bread, Cheese, Sausage,
  Meat Ration.

### 5.6 Drop

Market screen and its save/calendar/reservations/news-by-date/ledger/payroll; Smith tab; contracts' board and payout
at leave; feats' titles and Library; the prisoner's guild applicant path; stealth noise; Abyss landings and bounties.

---

## 6. Open design questions

1. **Trading and the corruption timer**: does buying/selling cost turns (DD merchant: 1 turn per purchase; DD stash:
   free), or only the bump that opens the panel?
2. **Can the player sell to traders?** At 40 % (DD Market) with full value for valuables? Is there a buyback undo?
3. **Trader stock**: how many goods slots and supply rows; does stock restock (every N turns, never) and is it level
   banded (UL7) or biome themed? Fixed trader locations or a wandering trader that moves between regions?
4. **Price level**: 125 % of value (DD's remote merchant) or ~100 % ± jitter (DD Market); biome or trader specialties
   (news-like category modifiers)?
5. **Fountains**: one use, n uses or cooldown; full or partial restore; any downside (DD's cursed fountain) or pure;
   how many per map and per biome; do they also cleanse conditions?
6. **HP regeneration**: keep DD's 0 base Health Regen (making fountains/food/potions the only sustain) or give every
   character a small regen? Is "Rest" allowed at all under the corruption timer?
7. **Food**: flat heal (DD, weak late) or % heal; does eating cost a turn (DD: yes); any hunger (DD: none)? Which
   creatures "almost always" drop food, and is food also sold by traders?
8. **Quest structure**: how many givers per map, quests per giver, simultaneous active quests; accept/turn-in or
   auto-complete; can quests fail (timer, giver killed by roaming monsters)? Are givers attackable or protected?
9. **Quest goals for v1**: kill N of a kind/family, collect N items (any or quest-only items that cannot be sold),
   deliver to another NPC, use N fountains/chests, destroy a structure, explore a region? Which ones help find the boss?
10. **Quest rewards**: gold, XP, an item (fixed, rolled by rarity weights, or choose 1 of 3 like DH chests), map
    reveal of the boss area? How are they scaled with level (multiples of kill XP/gold)?
11. **Chest XP**: keep DD's flat 10/20 or scale with level/chest tier? Chest tiers in BE (plain, guarded, big "hoard")?
12. **Mimics**: reveal distance (DD lurker 2), does the tooltip lie (shows "Chest") until revealed, what do they drop?
13. **Locked/trapped chests**: wanted in v1? Keys from quests? Trap effects from DD's trap library?
14. **Biome rules**: which POIs each biome forbids or favours (traders/NPCs barred from boss biomes), and boss-specific
    rules (e.g. Lich biome: fountains corrupted; lizard's cold presence: fountains frozen or slower)?
15. **World-map marks**: which POIs persist once seen (DD: encounters yes, chests no), colours/icons per POI kind,
    and how "important for the current boss" is highlighted?
16. **Prisoner / altar encounters**: keep as flavour POIs (rescue → immediate reward; altar HP → item) or drop?
