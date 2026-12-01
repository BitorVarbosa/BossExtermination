## §13 NPCs, Quests, Traders & Fountains

Every friendly thing on the island is a POI: a NEUTRAL prop that blocks its cell and opens a window when bumped. Quest givers hand out WoW-style quests (6 per Standard hunt, 2 of them clue quests that feed Lair Intel); traders run a two-grid store; fountains refill the hero on a 150-turn cooldown; clue sites point the way to the boss. All of it is built on DD's encounter skeleton (prop + window + one-turn act) and on parts of DD's Market.

### 13.1 POI interaction model

| POI | Bump / [E] / click | Window | Acts and turn cost | Refusals (no turn) |
|---|---|---|---|---|
| Trader | **opens the trade panel: 1 turn** (reopening while still adjacent is free: Esc closes the window, not the session) | trade panel (§13.6) | buy, sell, buy back, rumor: **free while the panel is open** | "Not enough gold: you need 3 more." · "Make room in your bag first." · "Sold out." · "Marta won't take that." |
| Quest giver | free | quest dialog (§13.3) | Accept: 1 turn · Complete: 1 turn | "Bring 5 Raw Meat: you have 3." (shown in place of Complete) |
| Fountain | free | fountain dialog (§13.7) | Drink: 1 turn | "You are already whole." · "The water is still: it flows again in 87 turns." · "Pyraxis boiled this spring dry." |
| Clue site | free | clue dialog (§13.8) | Inspect: 1 turn, once | after the inspection the window only shows its text |
| Campfire | free | camp summary (§13.9) | none (Rest is Shift+R, §4) | — |
| SCOUT landmark | refused, free (hover shows its tooltip) | — | completes a SCOUT quest by proximity (§13.3) | "The Old Watchstone stands silent." (§4.4) |

**Reach.**
- A POI is used from Chebyshev 1, never across a wall corner (DD `InteractAction`: "You can't squeeze between the walls."). The act itself refuses from farther away ("Stand next to it first."), so input never uses a POI at a distance: a click travels next to it first (next bullet).
- Clicking an adjacent POI is a bump. Clicking a POI out of reach, in the world or on the World Map, travels next to it and performs its arrival act (a trader's panel opens for 1 turn; dialogs open free); Shift+click travels only (§4.5).
- [E] uses the adjacent POI. With several POIs adjacent (two or more interactables in reach), [E] outlines them and asks for a direction (§4.4 owns input; DD). The HUD chip reads "[E] Trade with Marta", "[E] Talk to Huntmaster Kessa", "[E] Drink from Elmbrook Spring" or "[E] Inspect the Open Grave".

**What a POI is.**
- POIs are NEUTRAL and invulnerable. Monsters never target them, and no area effect hits them. They block movement but never sight (§4.9), except a landmark flagged `blocks_sight`, such as the Old Watchstone (§13.4).
- The first sight of a POI logs its discovery line, and the world map remembers it from then on (§14). Examples: "Marta the trader has set out her wares here." · "Huntmaster Kessa waits here, scanning the treeline." · "A spring bubbles among the stones: Elmbrook Spring." · "Something here bears Morvath's mark: an Open Grave."
- Windows use DD's staged opening and `encounter_chime`. Hover springs are in §16, layouts in §15.

### 13.2 Quest givers

| NPC | Look (new 128-px art, §17) | Names | Where | Quests in the pool |
|---|---|---|---|---|
| **Elder Maren** | old woman in a hunter's cloak, walking staff, lantern | fixed | the Hunter's Camp | Meat for the Camp · The Elder's Fear |
| **Huntmaster** | weathered hunter, longbow, pelts, tooth necklace | Ardo, Kessa, Torvin, Ylsa | R1 and out; prefers Meadow and Woods regions | Thin the Owlbears · The Rat King's Court · The Missing Scout · The Marked Beast |
| **Old Miner** | grizzled miner, lamp helmet, pick on the shoulder | Bram, Dagna, Hollis, Mott | R2 and out; prefers Highlands regions | Rats in the Deep · Ore for the Forge · The Brute of Stonebarrow |
| **Priestess** | white and gold robes, censer, sun pendant | Ilse, Orla, Seraphine, Wenna | R1 and out; any shared biome | Goblin Purses · Bottled Mischief · Proof of the Shadow |

- **Placement.**
  - Slots are the camp + R1 ×2 + R2 ×2 + R3 ×1 (Expert: + R3, + R4 ×2). Spacing follows §10.7, and givers never stand in an exclusive biome.
  - The selected quest decides the look. Where the slot's ring has regions of the giver's preferred biome, only cells in those regions are candidates.
  - Names are drawn per look without repeats, on `quests`.
- **One giver, one quest.** Givers cannot be hurt. Once a quest is turned in, the giver only says a closing line.

### 13.3 The quest system

#### QuestDef

| Field | Type | Meaning / example |
|---|---|---|
| `id`, `title` | StringName, String | `quest.thin_owlbears`, "Thin the Owlbears" |
| `giver` | NpcDef | look, name list, preferred biomes |
| `rings` | Vector2i | slot rings it may fill; 0 = the camp. Example: (1, 2) |
| `goal` | enum | KILL_KIND · KILL_FAMILY · COLLECT · SLAY_CHAMPION · SCOUT |
| `target` | Resource / StringName | an EntityTemplate (KILL_KIND), a family id (KILL_FAMILY), an ItemDef (COLLECT), a landmark template (SCOUT), a champion spec (SLAY_CHAMPION) |
| `amount` | int | N |
| `quest_drop` | {item, sources, chance, min_ring} | for quest-only COLLECT items |
| `site_rule` | {ring offset, bearing window, distance} | where the SCOUT landmark or SLAY site goes (§13.4) |
| `champion` | {kind pool, name, powers} | SLAY_CHAMPION only |
| `is_clue` | bool | +1 Lair Intel at turn-in |
| `reward_xp_kills`, `reward_gold_kills` | int | 6, 6 |
| `reward_item` | enum | RARE_PLUS or CHOICE_OF_THREE |
| `requires` | rules | the target must be able to spawn in ≥ 2 generated regions within `rings` or one ring beyond |
| `weight` | float | selection weight, 1.0 |
| texts | String | `offer`, `task` ("Owlbears slain {n}/{N}"), `hint`, `ready`, `turn_in`, `done`. Tokens: {giver}, {boss}, {exclusive}, {direction} (compass from the camp toward the boss bearing), {region}, {relic} |

The runtime `Quest` holds the def, giver id, slot ring, state, progress, site cell, champion id and the rolled rewards.

#### Goals and progress hooks

| Goal | Hook | Counts | READY when |
|---|---|---|---|
| KILL_KIND | `DeathService.on_lethal` → `Quests.note_kill(victim)` | kills of that kind credited to the hero | progress ≥ N |
| KILL_FAMILY | same hook | any kind of that family (§11) | progress ≥ N |
| COLLECT | any bag change (`ItemPiles._count_found`, use, drop, sale, turn-in) → `Quests.note_bag()` | `Inventory.count_of(item)`, live | count ≥ N. Eating or selling below N turns it back to ACTIVE |
| SLAY_CHAMPION | `on_lethal` of the quest's champion entity | 0/1 | the champion dies |
| SCOUT | end of round, after the FOV update → `Quests.note_position()` | — | the hero is within Chebyshev 2 of the landmark, with line of sight to it |

**Kill credit** works exactly like kill XP: the hero's hits, abilities, damage over time, Thorns and hazards all count.
- Summoned creatures never count (DD G28).
- Illuminated variants count as their source kind.
- Director spawns count.
- Kills worth 0 XP through the level falloff still count.

#### States and flow

`AVAILABLE` → Accept (1 turn) → `ACTIVE` ⇄ `READY` → Complete (1 turn) → `DONE`. No failure state, no abandon and no cap on active quests in v1.

1. **Offer view.** Portrait, offer story, THE TASK (the objective and where), REWARDS, with the XP as granted (Rewards, below): "46 XP · 48 gold · a Rare or better item", or "choose 1 of 3". A clue quest also shows "+1 Lair Intel" in the boss color. Buttons: [Leave Esc] [Accept Enter].
2. **Accept** (1 turn).
   - The state becomes ACTIVE; the log reads "Quest accepted: Thin the Owlbears."; the tracker gains a line.
   - A SCOUT or SLAY site gets a radius-3 circle on the world map and minimap, and a SLAY champion spawns at its site.
   - A COLLECT quest counts the bag at once, so it can be READY immediately.
3. **In-progress view.** Task, live progress and the hint ("Owlbears roam the woods south of the camp."). Button: [Leave Esc].
4. **READY.** A toast and chime: "Quest complete: return to Huntmaster Kessa." The giver's map glyph turns to "?".
5. **Ready view.** Turn-in story and rewards. CHOICE_OF_THREE shows three item wells with tooltips (Shift compares); a click picks one. [Complete Enter] stays disabled until a pick is made.
6. **Complete** (1 turn).
   - COLLECT items and quest items are removed (`Inventory.remove_def`).
   - XP, gold and the item are granted. The item goes into the bag; with the bag full it drops as a pile at the hero's feet (`ItemPiles.drop`).
   - A clue quest adds +1 Lair Intel and its banner (§12).
   - The log reads "Quest complete: Thin the Owlbears. +46 XP, +48 gold, Keen Short Bow." (Standard, no Gamble). The giver dims.
7. **Done view.** A closing line and [Leave Esc].

#### Rewards

| Giver's ring | Ring level (Std / Exp) | Base XP = 6 × K | XP granted (Std ×1.1 / Exp ×0.9625) | Gold = 6 × kill gold | Reward item level |
|---|---|---|---|---|---|
| Camp, R1 | 3 | 42 | 46 / 40 | 48 | min(5, hero level + 2) |
| R2 | 7 | 54 | 59 / 52 | 60 | min(9; Exp 10, hero level + 2) |
| R3 | 11 / 12 | 66 | 73 / 64 | 72 | min(13; Exp 15, hero level + 2) |
| R4 (Expert) | 17 | 90 | — / 87 | 90 | min(19, hero level + 2) |

- **Ring level** = the middle of the ring band, rounded down. K, the XP unit, is `round(6 × 1.06^(L−1))` (DD's Standard kill XP; a creature kill pays 1.3 × it since the M3a balance pass) and kill gold `round(7.5 × 1.045^(L−1))`; §6 owns both formulas.
- **Hunt XP rate.** Like every XP gain, quest XP is multiplied in `Experience.grant` by ×1.1 on Standard and ×0.9625 on Expert, after the base formula and before Hunter's Gamble, rounded as §6 defines (half to even). It does not touch gold. The offer and ready views, the Quest Log's reward line and the message log show the amounts granted, hunt rate and Gamble included.
- Hunter's Gamble (×1.1, §3) applies last, to quest XP and gold. Gold Find does not apply: quest gold is a payment, not a find.
- **RARE_PLUS**: one gear item rolled at 0/0/70/25/5, the champion weights (§9).
- **CHOICE_OF_THREE**: three gear items rolled at 0/0/85/15/0, for three different equipment slots. The first comes from the character's favored types (§5), so one choice always fits the build.
- Reward items are rolled at turn-in on the stream `quest:<quest id>` (deterministic per seed), at the item level in the table.

#### Quest items

| Item | Quest | Drops from (only while needed) | Chance |
|---|---|---|---|
| Iron Ore | Ore for the Forge | Troglodyte Miner · Miner Brute | 50 % · 100 % |
| Grave Dust (Morvath) · Rime Shard (Glacius) · Scorched Scale (Pyraxis) · Gleaming Mote (The Gleaming One) | Proof of the Shadow | any Hostile creature that is not a summon, killed in R2 or deeper | 35 % |

- Quest items have value 0. Traders refuse them, since DD's `PriceBook.trades` is false for them.
- They stack to 10 and can be dropped and picked up.
- They drop only while the quest is ACTIVE and the bag holds fewer than N. They roll on the `drops` stream as an extra entry of the creature's drop table (§9, §11).
- All copies vanish at turn-in.

#### Clue quests and Lair Intel

- Exactly 2 of the map's quests are clue quests (§13.4). Each adds +1 Lair Intel **at turn-in**, together with its other rewards. The giver's turn-in line names what the hero has learned.
- The offer view shows "+1 Lair Intel". Clue-quest givers join the Hunt legend category in the boss color once seen (§14).
- What each Intel level reveals, and the other Intel sources, are in §12.

### 13.4 The v1 quest pool and how a map picks its quests

| # | Title | Giver | Goal · target | Rings | Item | Clue | Offer (short) |
|---|---|---|---|---|---|---|---|
| 1 | Meat for the Camp | Elder | COLLECT · Raw Meat ×5 | camp | choice of 3 | — | "Hunters fight on full bellies. Five cuts of raw meat: boar, stag, owlbear, I'm not picky." |
| 2 | The Elder's Fear | Elder | SCOUT · the Old Watchstone (R1, bearing θ_b ± 30°, d 14-20) | camp | choice of 3 | **yes** | "Something stirs to the {direction}. Climb the old watchstone and tell me what you see." |
| 3 | Thin the Owlbears | Huntmaster | KILL_KIND · Owlbear ×3 | R1-R2 | Rare+ | — | "The owlbears took the berry slopes. They don't start fights, but they finish them." |
| 4 | The Rat King's Court | Huntmaster | KILL_KIND · Rat King ×2 | R1-R2 | Rare+ | — | "Every litter has a king, and every king breeds more. Bring down two crowns." |
| 5 | The Missing Scout | Huntmaster | SCOUT · Tamsin's Camp (one ring beyond the giver's, θ_b ± 45°, ≥ 15 from the giver) | R1-R2 | Rare+ | **yes** | "Tamsin went {direction} to see what's killing the game. She hasn't come back. Find her camp." |
| 6 | The Marked Beast | Huntmaster | SLAY_CHAMPION · "{Grishna, Vorl, Skarn or Hask} the Marked": a Hostile Strong kind from the site's table (an Ogre Brute in v1), 2 powers. Site: in a region beside the exclusive one, 4-12 cells from its border | R2+ | Rare+ | **yes** | "A beast wearing a dead hunter's map-case was seen near {exclusive}. Kill it, and bring me what it carries." |
| 7 | Goblin Purses | Priestess | COLLECT · Coin Sack ×2, unopened [USER, 2026-12-01 balance pass: R0-R1 hold 2.1 Coin Goblins on average, and 35 of 50 islands fewer than 3] | R1-R2 | choice of 3 | — | "The coin goblins emptied the shrine's offering box. Bring back two of their sacks, unopened." |
| 8 | Bottled Mischief | Priestess | KILL_KIND · Pixie Flask ×2 | R1-R2 | Rare+ | — | "The pixies bottled themselves in my remedies. Catch two. They blink, so be quick." |
| 9 | Proof of the Shadow | Priestess | COLLECT · {relic} ×3 (quest item) | R2+ | choice of 3 | **yes** | "The beasts out there carry {boss}'s taint. Bring me three {relic}s and I'll read where it comes from." |
| 10 | Rats in the Deep | Old Miner | KILL_FAMILY · vermin ×8 (Giant Rat, Rat King, Skull Spider) | R2+ | Rare+ | — | "Rats in the tunnels, spiders in the shafts. Kill eight of the crawling things and my lads go back to work." |
| 11 | Ore for the Forge | Old Miner | COLLECT · Iron Ore ×4 (quest item) | R2+ | choice of 3 | — | "The troglodytes stole our ore carts. Take it back; they won't hand it over kindly." |
| 12 | The Brute of Stonebarrow | Old Miner | SLAY_CHAMPION · "Gorrak the Unbroken": a Miner Brute champion, Hostile, 2 powers. Site: a Highlands region in the giver's ring or the next one out | R2+ | choice of 3 | — | "One of my old crew went into the deep seam and came out wrong. Big, angry, wearing the mine's luck. Put him down." |

**Quest sites** (θ_b is the boss bearing, §10.3).
- **SCOUT landmarks** are reserved in the `sites` step (§10.11) when their quest is selected. Before the quest is accepted they are plain props.
  - The Old Watchstone is a standing stone. Its landmark template is flagged `blocks_sight`, so it blocks sight like a ROCK; landmarks so flagged are the only POIs that block sight (§13.1, §4.9), and in v1 it is the only one. The hero still sees the stone itself, so the SCOUT check's line of sight holds.
  - Tamsin's Camp is a cold firepit with a bedroll and does not block sight.

  Arriving writes a story line, for example: "Tamsin's camp is cold. Her journal ends mid-word: '...the {exclusive} is closer than we th—'".
- **SLAY sites** are discs of radius 3.
  - The champion spawns on Accept at the site's center (or the nearest free cell).
  - It is at the ring band top, Hostile on sight, and leashed to 6 cells around its site.
  - It also drops its own champion loot (§11).
- No quest site ever lies in an exclusive biome.

**Picking the map's quests.** All draws are on `quests`, during the `sites` step:

1. **Slots.** Standard: [camp, R1, R1, R2, R2, R3]. Expert: [camp, R1, R1, R2, R2, R3, R3, R4, R4].
2. **Eligible quests** are the pool entries whose `requires` holds on this island.
3. **Clue quests.** Draw 2 eligible clue quests, weighted and without replacement. Put each in a random free slot of its rings; The Elder's Fear can only take the camp slot.
4. **Other slots.** Fill them from the outermost ring inward, each with a weighted draw (without replacement) among eligible non-clue quests that fit the ring. The camp slot only accepts Elder quests, so it gets Meat for the Camp unless The Elder's Fear was drawn.
5. **No candidate.** If a slot has none, repeat steps 3-4 with the next draws (up to 10 times). After that, the attempt fails (§10.12).

**Worked example** (Standard, Morvath, the §10.13 island):
- **Clue draws.** The Elder's Fear takes the camp slot; Proof of the Shadow takes R3 (Priestess Ilse, Harrowgate Heights).
- **Fill.** R2 gets Ore for the Forge (Old Miner Bram, Stonewatch Fells) and Rats in the Deep (Old Miner Hollis, Rookhill Highlands). R1 gets Thin the Owlbears (Huntmaster Kessa, Fernhollow Wood) and Goblin Purses (Priestess Orla, Elmbrook Meadow).
- **Rewards.** Kessa pays 46 XP (42 × 1.1 = 46.2), 48 gold and a Rare+ item of item level min(5, hero level + 2). Ilse pays 73 XP (66 × 1.1 = 72.6), 72 gold, a choice of 3 and +1 Lair Intel.
- **Totals.** All six quests are worth 329 XP (300 before the hunt XP rate) and 336 gold, before the Gamble.

### 13.5 Quest log and tracker (layout in §15)

**Quest Log** (L, free).
- Sections, top to bottom:
  - **THE HUNT**: the boss objective from §12, Lair Intel pips and the structures left;
  - **READY**, with a gold "?";
  - **ACTIVE**;
  - **DONE**, collapsed.
- Each entry shows the title, the giver and their region, the task line with progress, the hint and the reward line. Clue quests carry a "+1 Lair Intel" badge.
- [Show on map] centers the world map on the site, the giver (when READY) or the target's region.

**Tracker** (the objective tracker in the map area's top-left, §15.3, not in the sidebar; placement as settled by §20 Q30). The boss tracker stays in the sidebar (§15.2).
- The Hunt line always comes first. Up to 3 quest lines follow, so at most 4 rows: READY quests first ("? Return to Huntmaster Kessa"), then the most recently progressed.
- A progress tick hops the number (DD number hop) and flashes the line. READY adds the chime and toast.
- Click opens the log at that quest; right-click shows it on the world map.
- A DONE quest fades out of the tracker over 1 s.
- It hides while aiming, when the map area is too narrow, or by setting (§15.3).

**Map glyphs** (drawn by §14).
- "!" available (the giver has been seen) · "…" in progress · "?" ready to turn in · dim with no glyph when done.
- SCOUT and SLAY sites show a radius-3 circle while active.
- Clue-quest givers are drawn in the boss color under Hunt.

### 13.6 Traders

**Names.** Every trader has a name from a pool of 6, drawn without repeats per island (Expert uses all six): Marta, Bertil, Lisbet, Anselm, Hedda and Jory. The pool is `TraderDef.names` (§18.6); each name carries the possessive its lines use (Marta, Lisbet, Hedda: her; Bertil, Anselm, Jory: his). The name is the first draw on the trader's own `trade:<i>:0` stream, before any stock roll: trader i (site order; the camp's trader is 0) picks among the names that traders 0 to i − 1 have not taken. Lines and labels use the name: "[E] Trade with Marta", "Marta spreads out her wares.", "MARTA'S STALL" (§15).

**Panel rules.**
- **Opening** the panel is the trader's 1-turn act (bump, [E], a click while adjacent, or the arrival act of travel, §4.5): "Marta spreads out her wares." It starts a trade session.
- **Trading is free** while the panel is open: buy, sell, buy back, the rumor and bag moves. The world does not advance.
- **Turn actions** (equip, drink, eat) stay legal while the panel is open and resolve a round as usual. Equipped items must be unequipped (1 turn) before they can be sold.
- **Closing.** Esc closes the window, not the session: reopening while still adjacent is free (§4.2). The session ends when a round ends with the hero not adjacent ("walking away closes it", DD stash `TurnSystem._close_stash_out_of_reach`), and the panel closes with it.
- **Layout (§15).** The trader grid (6 wares, supply rows, rumor row) sits beside the 30-slot bag. A details column shows IF EQUIPPED, PRICE, YOUR GOLD and a Buy button that names its blocker ("Need 3 more", "No room", "Sold out"). A "Sold this visit" strip runs below.

**Stock.**

| Row | Stock | Price | Rule |
|---|---|---|---|
| Gear wares | 6 | value × 125 % × jitter | Rarity at the chest weights 45/35/17/3/0 (§9). Slots 1-2 come from the character's favored types, slots 3-6 from any of the 21 bases, with no base type twice per trader. Affixes per rarity (§9). Max item level drawn inside the trader's ring band (the camp trader uses R1's 1-5) |
| Health Potion | 5 | 12 g | fixed price |
| Mana / Energy Tonic | 3 | 14 g | named after the character's resource |
| Bread | 10 | 3 g | |
| Scroll of Recall | 2 | 18 g | |
| Respec Potion | 1 | 60 g | traders only (§9) |
| Rumor | 1 | 40 g | +1 Lair Intel |

- **Effective item level.** It is `min(max item level, hero level + 2)`, re-evaluated each time the panel opens; stats, value and price follow it. A bought item keeps the level it was bought at. So a trader never shows gear the hero cannot equip (§9), and a deep trader's stock grows with the hero.
- **Streams.** The name and then the initial stock roll on `trade:<i>:0` (i = the trader's index in site order), and restock k on `trade:<i>:<k>`, so stock never depends on what the player does.

**Prices, selling and buyback.**
- **Buying gear** costs `PriceBook.goods_price(value, 25, jitter)`: value × 125 % × jitter %, rounded half up. The jitter is a whole percent from 90 to 110, fixed per ware. Supplies and the rumor have the fixed prices above, with no markup and no jitter.
- **Selling** pays `max(1, floor(value × 40 %))` (DD `PriceBook.sell_price`). Valuables (Radiant Shard) sell at 100 %. Gold and quest items cannot be sold.
- Only bag items can be sold. DD's warnings appear, but they never refuse the sale: "Your last healing item." and "On your hotbar (key 9)." (the starting hotbar seeds the first healing potion on 9, §8.8).
- **Buyback.** Every sale enters "Sold this visit" (newest first, up to 10). Clicking an entry buys it back at the price received. The strip clears when the session ends.
- **Worked example** (values per §9). A Common Sword of value 24 at item level 5 with jitter 104 % costs 24 × 1.25 × 1.04 = 31.2 → 31 g. It sells back for floor(24 × 0.4) = 9 g.

**Restock**, at each stage change (stages 2-6):
- Every trader re-rolls 2 gear slots: sold slots first (lowest index), then the cheapest unsold ones. Favored slots stay favored.
- Supply rows refill to their listed stock. The rumor never restocks.
- One toast covers all traders: "The traders have restocked." It plays with the stage banner (§3).

**Rumors.**
- **Availability.** One rumor per trader: 4 per Standard map, 6 per Expert map. It is offered while Lair Intel is below 3. At 3 the row reads "Nothing you don't already know." and cannot be bought.
- **Buying** costs 40 g and adds +1 Lair Intel (§12). The trader speaks the rumor line for the new Intel level, and the world map pings what it revealed.
- **Lines** come from `BossDef.rumor_lines[3]` (§12). Morvath's examples:
  - Intel 1: "The dead walk out of the Necropolis, {direction} of here, past {region}."
  - Intel 2: "Hunters saw grave-mist rising in three places. I marked them on your map."
  - Intel 3: "His throne sits deep in the Necropolis, ringed in black stone. Don't go alone."

### 13.7 Fountains

- **The prop** is a stone basin that blocks movement but not sight.
- **Names.** A fountain is called "<region prefix> Spring"; a second one in the same region is "<prefix> Well"; the camp's is the "Hunter's Spring".
- **Recall.** The Scroll of Recall never targets a scorched fountain. Its destinations are the Hunter's Camp and every discovered fountain that is not scorched, cooling ones included (§9.9, §14.2).
- **Drink (1 turn).**
  - HP and the pool go to max.
  - Every harmful condition is removed (DD cleanse: `is_harmful`).
  - Spent DeathWard charges are restored (Second Wind, §5).
  - The fountain then cools for **150 turns** and is ready again on round r + 150.
  - The log reads "You drink from Elmbrook Spring: fully restored."
- **Refused** with no turn spent ("You are already whole.") when HP and the pool are full, no harmful condition is active and no DeathWard charge is spent.

| State | Look | Window | World map |
|---|---|---|---|
| Ready | clear, sparkling water | [Drink Enter] | blue drop |
| Cooling | still, dark water | "The water is still: it flows again in 87 turns." | gray drop; turns left in its tooltip |
| Scorched | cracked, charred basin | "Pyraxis boiled this spring dry." | charred drop |

**Boss interactions.**
- Exclusive biomes and their patches never hold fountains (§10.7).
- **Glacius.** Chilled is harmful, so a drink clears it; that matters near the Frost Obelisks.
- **Pyraxis.** From stage 5 (the first at the stage change, then every 60 turns; Expert 48, §12), the WorldDirector scorches one known, unscorched fountain.
  - **Target:** the one nearest the hero (Euclidean; ties go to the lowest id). The Hunter's Spring is scorched only when no other known fountain is left.
  - **Effect:** permanent. The log reads "Far away, Pyraxis scorches Elmbrook Spring." and the world map pings it; if the fountain is in view, a fire burst and a roar play.
  - A scorched fountain drops out of the Recall destinations at once, even one already discovered (§9.9, §14.2).

### 13.8 Clue sites

- **Placement.** 3 per Standard map and 4 per Expert map, as a breadcrumb trail toward the boss (§10.8). They are boss-themed NEUTRAL props.
- **Names.** Sites take their names in ring order, inner to outer.
- **Window** (free). It shows the site's description and [Inspect Enter].
- **Inspect** (1 turn, once).
  - It adds +1 Lair Intel (while below 3).
  - It grants XP worth K at the ring's low level, K(low) (§6.6's unit): R1 6 · R2 8 · R3 10 (Expert R3 10, R4 14). Like every gain it takes the hunt XP rate, so the hero receives R1 7 · R2 9 · R3 11 on Standard (×1.1) and R1 6 · R2 8 · R3 10 · R4 13 on Expert (×0.9625), before the Gamble.
  - It writes the site's story line plus "Lair Intel 2/3".
  - The prop then dims to its inspected look. At Intel 3 an inspection still pays the XP and shows the text.
- **Map.** Seen clue sites join the Hunt category in the boss color and dim once inspected (§14).

| Boss | R1 site | R2 site | R3 site | Expert 4th |
|---|---|---|---|---|
| Morvath | Desecrated Shrine | Open Grave | Bone Cairn | Shattered Phylactery |
| Glacius | Frozen Caravan | Shattered Ice Totem | Frost-bitten Corpse | Shed Rime Scale |
| Pyraxis | Scorched Wagon | Melted Coins | Burnt Watchtower | Charred Knight |
| The Gleaming One | Glowing Fissure | Fallen Star | Mind-touched Hermit | Gilded Idol |

Sample lines, one per boss:
- **Open Grave**: "The earth was opened from below. Bony tracks lead {direction}."
- **Frozen Caravan**: "A wagon frozen solid in high summer. Claw marks the size of shields."
- **Melted Coins**: "A puddle of gold, cooled into the shape of a talon."
- **Fallen Star**: "A crater of glass that still hums. The light inside it watches you."

### 13.9 The Hunter's Camp

The layout is in §10.9.

| Part | Rules |
|---|---|
| Campfire | A NEUTRAL prop that blocks movement but not sight, and gives light. Its window (free) is a camp summary: stage and turns left, Lair Intel, discovered fountains and their states. It is a Scroll of Recall destination. Resting (Shift+R, §4) within Chebyshev 2 of it also restores **2 % Max HP per round** |
| Camp trader | A standard trader (§13.6), selling at R1's band (1-5) |
| Hunter's Spring | A standard fountain; Pyraxis scorches it last |
| Elder Maren | Offers Meat for the Camp, or The Elder's Fear when it was drawn as a clue quest |
| Safety | R0 has no Hostile spawns (§10.10) and no director spawns (§12). Hostiles that chase the hero there are bound by their leash (§11). There is no special sanctuary rule |
| Run start | The hero appears on the free cell just south of the campfire (§3, §10.9), with the intro zoom (§4.11, §16). The log writes §3's run-start line, the BossDef arrival line plus the turns left: "{arrival line} {max} turns remain." ({max} = 1,200; Expert 2,400). The Elder's "!" is in view from turn 1 |

### Built from

- **DD, encounters.** `scripts/core/encounters/` (`encounter_def.gd` text fields, `encounters.gd` `reason`/`_buy`/`_drink`, `encounter_roll.gd` `placement_cell`/`price_of`); `scripts/core/turns/actions/encounter_action.gd` (the 1-turn act); `scripts/ui/windows/encounter_window.gd` (DialogSpec window, staged opening, inline refusals); `scripts/core/turns/actions/interact_action.gd` (reach and corner rule).
- **DD, Market and stash.** `scripts/core/market/price_book.gd` (`goods_price`, `sell_price`, `trades`); `supply_def.gd`, `market_stock.gd` (slot rolling, jitter 90-110); `market_ops.gd` (`sellable` warnings, buyback idea); `scripts/core/items/rarity_pick.gd`; `scripts/ui/windows/stash_tab.gd` plus `TurnSystem._close_stash_out_of_reach` (the two-grid panel that closes out of reach).
- **DD, quest building blocks.** `scripts/core/combat/death_service.gd` `on_lethal`, `scripts/core/entity/item_piles.gd` `_count_found` / `drop`, `scripts/core/items/inventory.gd` `count_of` / `remove_def` (hooks and turn-ins); `scripts/core/feats/run_feats.gd` and `scripts/core/library/run_codex.gd` (the live-hook pattern); `scripts/core/party/contract_def.gd` (goal vocabulary).
- **DH.** `Assets/Scripts/Goals/GoalTracker.cs`, `KillGoal.cs` and `Assets/Scripts/UI/HUD/GoalListUI.cs` (progress/total tracker; the boss as the first goal); `Assets/Scripts/Map/Actions/ChestOpenAction.cs` (choose 1 of 3).

### Decisions made here

- **Traders.**
  - Ware levels: a ware rolls a max item level in the ring band and shows at `min(max, hero level + 2)`, re-evaluated when the panel opens. A bought item keeps its level.
  - Stock: slots 1-2 use the character's favored types; no base type twice per trader.
  - Supplies and rumors have fixed prices.
  - Restock: supplies refill at every stage change; restock replaces sold slots first, then the cheapest ones; the rumor never restocks and is unavailable at Intel 3.
  - Opening the panel costs 1 turn. Esc closes the window, not the session, so reopening while still adjacent is free (§4.2). The session ends when a round ends non-adjacent, and turn actions stay legal while the panel is open.
  - Selling is from the bag only, with DD's warnings and a 10-entry buyback strip that clears when the session ends.
  - Trader names: a pool of 6 (Marta, Bertil, Lisbet, Anselm, Hedda, Jory), each with its possessive, drawn without repeats per island as the first draw of each trader's `trade:<i>:0` stream. `TraderDef` gains `names`: 6 entries, each a name and its possessive.
- **Quest rewards.**
  - Ring level = band middle, rounded down: 3/7/11 (Expert 3/7/12/17).
  - Rare+ rolls at 0/0/70/25/5. Choice of 3 rolls at 0/0/85/15/0, for three different slots, the first from the favored types.
  - Reward item level = min(band top, hero level + 2) at turn-in, rolled on `quest:<id>`.
  - Quest XP takes §6's hunt XP rate (×1.1; Expert ×0.9625) before the Gamble, like every gain. Views and log lines show the amounts granted: Kessa's 42 base XP reads 46 on Standard.
  - Gold Find does not apply; Hunter's Gamble does.
- **Quest rules.**
  - The 12-quest pool with 4 clue quests, the slot plan, the selection algorithm and the Elder's camp slot.
  - Clue Intel is granted at turn-in.
  - Kill credit follows kill XP. Summons never count; Illuminated variants count as their source kind; falloff kills count.
  - COLLECT is live and can drop back to ACTIVE.
  - Quest items: value 0, stack 10, droppable, drop only while needed, vanish at turn-in.
  - SLAY champions spawn on Accept at a reserved site: Hostile, leash 6, band top, 2 powers.
  - SCOUT completes within Chebyshev 2 with line of sight.
  - No abandon and no cap on active quests.
  - The quest tracker sits in the map area's top-left (§15.3), not in the sidebar, as settled by §20 Q30.
- **Content.** The NPC looks, names and biome preferences.
- **Fountains.**
  - "Whole" includes DeathWard charges.
  - Fountain names.
  - Pyraxis's scorch target is the known fountain nearest the hero, with the camp's last.
  - The Scroll of Recall never targets a scorched fountain (mirrors §9.9 and §14.2).
- **Clue sites.**
  - XP worth K (§6.6's unit) at the ring's low level, after the hunt XP rate, still paid at Intel 3.
  - Names in ring order.
  - The Expert 4th names.
- **Hunter's Camp.** The campfire is a Recall anchor with a camp summary, and resting within 2 cells heals 2 % Max HP per round. There is no sanctuary rule. The run-start log line is §3's (the BossDef arrival line plus the turns left).
- **Interaction.**
  - POIs block movement, never sight, except landmarks flagged `blocks_sight` (in v1, the Old Watchstone).
  - A distant POI click travels there and performs the arrival act (a trader then opens for 1 turn); Shift+click travels only.
  - With several POIs adjacent, [E] outlines them and asks for a direction. Clicks, travel and [E] follow §4.4-4.5.

### Open questions

1. **Expert quest variety (§20 Q28).** Expert fills 9 of the 12 pool quests, so repeat Expert hunts see nearly the same set. Grow the pool to about 16 for M2, or accept this for v1?
2. **Price of Lair Intel (§20 Q27).** Lair Intel comes cheaply. A 40 g rumor at the camp plus The Elder's Fear can reach Intel 2 within about 100 turns of a Standard hunt. Keep it, since it serves "The Hunt" pillar? Or should rumor prices climb with Intel (40 / 80 / 120 g)?
3. **Camp sanctuary (§20 Q29).** Should the Hunter's Camp be a sanctuary that hostiles cannot enter? v1 relies on R0 having no Hostile spawns and on leashes. A sanctuary needs an AI pathing rule and invites safe sniping from inside it.
4. **Quest tracker placement (§20 Q30).** The tracker sits in the map area's top-left (§15.3), because the sidebar cannot hold 4 rows without losing the message log at 1080p. Keep it there, or make it a collapsible sidebar block that shrinks the log?
