# Boss Extermination — GDD decisions sheet (binding for every drafter)

> **Archived input (2026-11-24).** This is the decisions sheet the spec files 00-20 were drafted from. The rulings R1-R18 and the alignment pass changed some of its values; where this sheet and the spec files differ, the spec files win (see "Decisions made here" in 20_scope.md).

This sheet is the single source of truth. Every number, name and rule here is decided; sections must use them verbatim. Where the sheet is silent, drafters decide in the spirit of the sheet, grounded in the research notes (docs/research/*.md), and list the decision in their section's "Decisions made here" box so reviewers can check it. Never contradict this sheet; if you think something here is wrong, keep it and add the concern to "Open questions".

Legend: **[USER]** = chosen by the user (never change). **[DD]** = ported from DailyDungeonGodot. **[DH]** = from DyingHero. **[NEW]** = new for Boss Extermination (BE).

---

## 0. Identity
- **Working title:** Boss Extermination. Codename of the source game: DyingHero (DH). Systems donor: DailyDungeonGodot (DD).
- **Genre:** turn-based, grid-based roguelike "boss hunt" on ONE open-world map. Single player, mouse + keyboard, PC (Windows).
- **Engine:** Godot 4.7 (Steam edition: `C:\Program Files (x86)\Steam\steamapps\common\Godot Engine`), GDScript, GL Compatibility renderer — same stack as DD.
- **Pitch:** "Choose a world-ending boss, choose a hero, and hunt it down across a living open world before its corruption swallows everything."
- **Pillars:** (1) **The Hunt** — one clear target, one ticking clock, every turn counts. (2) **A whole hero in 40 minutes** — levels, abilities, loot and builds inside one run; time-versus-power choices everywhere. (3) **A world that reacts** — every boss rewrites the map and escalates over time; creatures have temperaments. (4) **Readable, juicy tactics** — DD-grade clarity (tooltips, threat previews) with DH's springy feel.
- **Spelling:** American English. BE renames DD's stat "Armour" to **Armor** everywhere.
- **Grid art:** every grid occupant is a **128×128 pixel-art sprite [USER]**. PixelLab may generate any art except the logo [USER].

## 1. Run structure
- **Flow [USER]:** Main Menu → **Boss Selection** (4 bosses + **Random**; Expert Hunt toggle) → **Character Selection** (difficulty shown) → run starts at the **map centre** (Hunter's Camp) → Victory / Defeat sequence → **Run Summary** → Hunt Again (same boss and character) / New Hunt / Main Menu.
- **Random boss [NEW]:** drawn from the seeded `boss` stream; revealed by a card flip when the run starts (after character selection). Bonus "Hunter's Gamble": +10 % XP and gold for that run.
- **Win:** the boss dies → the run ends at once (the win is checked before anything else that round). **Loss:** hero death (DIED) or the corruption timer reaching its maximum at the end of a round (CORRUPTED). Also ABANDONED (Esc menu).
- **Corruption timer [DH concept on DD's clock]:** counts rounds (`round_index`): every accepted action = 1 turn; travel and rest burn one turn per step/round; free actions stay free (bag management, windows, map, attribute allocation, trading once a trader's panel is open).
  - **Standard Hunt: 1,200 turns in 6 stages of 200. Expert Hunt: 2,400 turns in 6 stages of 400.**
  - Each stage change: banner + toast + log line, world tint shifts 5 % toward the boss colour, a music layer is added, the boss director escalates, every trader restocks 2 ware slots.
  - Warnings at 75 % and 90 % of the timer (Standard: turns 900 and 1,080). Final 10 %: pulsing edge vignette.
  - Tuning target: a typical **winning Standard hunt ends around turn 900-1,100 and takes 30-45 minutes [USER]**; Expert 60-90 minutes [USER].
- **Expert Hunt [USER concept, NEW rules]:** a harder, longer version of any hunt, toggled on Boss Selection and **available from the start** (no profile save in v1).

| | Standard | Expert |
|---|---|---|
| Corruption timer | 1,200 (6 × 200) | 2,400 (6 × 400) |
| Map | 96 × 96 island (radius 46) | 128 × 128 island (radius 62), adds ring R4 |
| Hero level cap | 15 | 20 |
| Ring levels | R1 1-5 · R2 5-9 · R3 9-13 | R1 1-5 · R2 5-10 · R3 10-15 · R4 15-19 |
| Boss level | 15 | 20 |
| Boss structures | 3 | 4 |
| Roaming champions | R2 4 % · R3 8 % | R2 6 % · R3 10 % · R4 15 % |
| Director escalation | base | 25 % faster |
| Boss | base kit | + one Expert rule per boss (§5) |

- **No mid-run save [USER].** Each run is one sitting. Esc menu: Resume / Settings / Abandon Hunt / Quit to Menu.
- **Seeds:** every run has a seed (DD `SeedService` named streams); shown on the Run Summary.
- **No meta-progression in v1** (everything unlocked; no profile).

## 2. Turns, movement, vision [DD]
- One accepted player action resolves a whole round synchronously; everything visible is recorded as VisualEvents and replayed by the view (simulation never waits for animation). 1-command input buffer, ×2.5 fast-forward.
- **8-way movement**, 1 turn per step, Chebyshev ranges, no corner cutting, one free-cell rule. Bump: hostile/creature → basic attack; chest → open; POI → interact; else step.
- Turn costs as DD (G20): step, attack, cast, use item, equip/unequip, drop, pick up, open chest, POI act (buy is free once the trader panel is open — see §8), wait = 1 turn. Free: bag moves/sort, hotbar edits, attribute allocation, windows, look/inspect, map.
- **No speed system in v1** (everyone acts once per round). **The player is immune to stuns [DD]** (no lost player turns); slows are DEX debuffs.
- Click-to-travel (A* through explored cells; stops on new hostile in view, HP loss, any input). Rest (Shift+R, ≤ 100 rounds, refused with a hostile in view; shows how many corruption turns it will cost).
- **Vision:** FOV radius **6** (disc r(r+1)), symmetric LOS. Trees and rocks block sight; water and bushes do not. Explored cells remembered.
- **Monster perception:** hostiles notice the hero at **aggro range 7** with LOS, or **2** cells through obstacles (hearing), or when hurt; forget after 10 unseen turns; pursue up to 1.5 × aggro from the last known cell.
- **Activity bubble [NEW]:** creatures within Chebyshev **24** of the hero act each round; farther ones are frozen (director spawns and conversions still happen; off-screen events take zero replay time).
- **Camera / scale [USER: DD sidebar]:** DD's 960×540 logical canvas with integer scaling (prefer even factors) and DD's 240-px right sidebar; the world is drawn at **camera zoom 0.5 so 128-px art is pixel-exact at 1080p** (×2) and 4K (×4). About **11 × 8 cells** visible beside the sidebar at 1080p; bigger windows show more. Edge arrows for off-screen hostiles. DH's intro zoom spring at run start.

## 3. Characters [USER roster: Warden / Ranger / Pyromancer]
- One **CharacterDef** per character (replaces DD's race + class): attributes, stats, growth per level, resource name (Mana or Energy), starting kit, abilities with unlock levels, auto-allocation focus, difficulty (1-3 skulls + a "why it is hard" line).
- **Abilities [USER]:** 4-8 per character, each active or passive, each with an unlock level; v1 roster has 5 / 6 / 7. Learned automatically at the unlock level (toast + sparkle + log line "You learned Cleave!"), auto-placed on the hotbar. Locked abilities are visible ("Unlocks at level 9 — 2 levels to go").
- **Resource:** ONE pool (DD Max Mana / Mana Regen stats) shown as **Mana** (Pyromancer) or **Energy** (Warden, Ranger). Energy characters get **+3 Mana Regen** (per 10 turns) and low INT: a small, fast pool. Abilities cost the pool + a cooldown. Mana/Energy Tonic restores 30 % of the pool.

| | **Warden** ★ easy | **Ranger** ★★ medium | **Pyromancer** ★★★ hard |
|---|---|---|---|
| Fantasy | shield-bearing veteran who outlasts | hunter who never lets prey close | glass cannon who sets the world on fire |
| STR/DEX/INT/WIL/VIT | 7 / 5 / 5 / 5 / 8, Attack +4 | 5 / 8 / 5 / 5 / 7 | 5 / 5 / 8 / 6 / 6 |
| Growth per level | +2.5 HP, +0.5 pool | +1.5 HP, +0.5 pool | +0.5 HP, +1 pool |
| Resource | Energy | Energy | Mana |
| Auto focus | STR 2 : DEX 1 : VIT 2 | STR 1 : DEX 3 : VIT 1 | INT 3 : WIL 1 |
| Basic attack | sword (melee) | **bow (ranged basic attack)** | staff bump (Fists) — Throw Flame is the real attack |
| Kit | Sword, Round Shield, Scale Mail, 2 Health Potions, 2 Bread | Short Bow, Leather Armor, Cloak, 2 Health Potions, 2 Raw Meat | Magic Staff, Robe, Wizard Hat, 2 Mana Tonics, 1 Health Potion |
| L1 HP / pool (approx.) | 73 / 15 | 68 / 15 | 58 / 23 |
| Why hard | — | must keep distance; weak when cornered | lowest HP, mana-starved, must position for AoE |

Abilities (A = active, P = passive). DD skill ids are starting points; drafters verify them in docs/research/dd_skills.md and give each ability exact numbers (cost, cooldown, range, shape, damage/effect).

| Lvl | Warden (5) | Lvl | Ranger (6) | Lvl | Pyromancer (7) |
|---|---|---|---|---|---|
| 1 | **Shield Bash** (A) strike + Stunned 1 (`skill.shieldbash`) | 1 | **Aimed Shot** (A) heavy, high-crit shot (`skill.aimedshot`) | 1 | **Throw Flame** (A) cheap fire bolt, no cooldown (`skill.throw_flame`) |
| 3 | **Bloodthirst** (P) Vampiric: heal on basic hits | 3 | **Keen Eye** (P) Crit +5 %, Crit Damage +0.25 (StatPassive) | 2 | **Kindling** (P) your fire abilities apply Burn ×1 |
| 5 | **Charge** (A) dash ≤ 4 cells in a line to a hostile and strike | 5 | **Poison Arrow** (A) shot + Poisoned (`skill.poisonarrow`) | 4 | **Fireball** (A) radius-1 blast at range (`skill.fireball`) |
| 8 | **Second Wind** (P) the first lethal hit leaves you at 1 HP; **recharges when you drink from a fountain** (DH Crown of Survival) | 7 | **Disengage** (A) leap away from adjacent foes | 6 | **Blink** (A) teleport to a visible cell (`skill.controlled_blink`) |
| 11 | **Cleave** (A) strike every adjacent hostile (`skill.cleave`) | 9 | **Fleet-footed** (P) Evasion +8 % (StatPassive) | 8 | **Ember Skin** (P) melee attackers catch fire (Burn ×2) |
| | | 12 | **Volley** (A) arrow rain on a 3×3 area (`skill.volley`) | 10 | **Flame Wall** (A) 3×3 burning ground for 4 turns (Hazard) |
| | | | | 12 | **Fire Storm** (A) large fire area (`skill.fire_storm`) |

- New passive types needed: **StatPassive**, **DeathWardPassive** (Second Wind), **AuraPassive** (bosses/structures), plus generalising brands/on-hit to ability hits of an element (Kindling).

## 4. Stats, progression, combat [DD]
- **Attributes (5):** Strength, Dexterity, Intelligence, Willpower, Vitality (DD derivations: STR +1 Max HP and +4 % STR damage; DEX +1 % crit and +4 % DEX damage; INT +1 Max Mana and +5 % spell damage; WIL +0.25 Mana Regen and +5 % heals; VIT +3 Max HP). Hero base block: Max HP 30, Max Mana 10, Mana Regen 1.25 per 10 turns, **Health Regen 0**.
- **Stats:** Max Health, Max Mana (shown as Mana/Energy), Mana Regen, Health Regen, Attack, Spell Power, **Armor** (5 % of physical damage per point, cap 50 %), Evasion (cap 50 %), Crit Chance, Crit Damage (base ×2), Gold Find, 7 resistances (Slashing = physical, Fire, Cold, Lightning, Poison, Shadow, Holy). DD's Sneak Damage is dropped. Modifier model Flat → Percent Add → Percent Mult [DD].
- **Combat pipeline [DD]:** crit → attacker hooks → level gap (±10 %/level beyond 3, cap 40 %) → Guard (flat per hit) → Armor (physical) → resistance. No accuracy roll; Evasion dodges single-target hostile skills. Brands/Vampiric/Thorns trigger on basic hits — **including bow shots in BE**. DH's mutual bump trade is dropped (only Thorns retaliate).
- **Bows:** the bow shot **is the ranged basic attack** (clicking a visible hostile in range shoots; adjacent shots allowed). Staves are stat sticks (INT, Spell Power, Max Mana) with a Fists bump. No rods, wands, tomes or curios; **no item grants a skill [USER]**.
- **Conditions [DD]:** DD's 36 (stacks = intensity × duration). New: **Chilled** (max 5; −1/turn; per stack −1 DEX and −5 % Cold resistance), **Nourished** (food heal-over-time), **Illuminated** (conversion marker for kinds without art: +2 Attack, Holy res +0.5, gold tint).
- **Levelling:** `xp_for_next(L) = round_half_even(50 × 1.07^(L−1))` → 1,127 XP to reach L15 (Standard cap), 1,869 to L20 (Expert cap). Each level: **+2 attribute points**, the character's growth, heal only the max-HP increase [DD], new abilities at unlock levels.
- **XP sources [USER: kills, chests, quests]:** kill XP `round(6 × 1.06^(L−1) × rank_reward)` with DD falloff (−20 %/level beyond 5 below, 0 from 10 below); chest 1.5 × an on-level standard kill at the ring's low level (big chest ×3); quest 6 × kill XP at the quest's ring level; region discovery 1 × kill XP; boss structure = a Strong kill. Summons and director spawns: 50 % XP (Lich undead) or as stated per boss.
- **Auto-allocation [USER]:** ON by default; uses DD `PointAllocator` + the character's focus; level-up spends the 2 points at once with a log line "(Strength +1, Vitality +1)". Toggle in the Stats tab (and shown on Character Selection). Turning it off = DD's manual Stats tab (pending, Apply, Reset). Turning it back on catches up to the focus ratio. **Respec Potion** (traders, 60 g) refunds all points.
- **Item requirements:** level only — item level ≤ hero level + 2 (so auto-allocation never locks gear).
- **Ranks:** Minion (HP ×0.4, damage ×0.7, rewards ×0.3) · Standard (1/1/1) · Strong (2/1.2/2) · **Champion** (roaming elite: ×2 HP, ×1.25 damage, ×3 XP, 1-2 DD champion powers: Vampiric, Thorny, Mighty, Stoneskin, Venomous, Frenzied; guaranteed drop at rarity 0/0/70/25/5) · **Boss (BE solo rank): HP ×6, damage ×2.0, rewards ×20**, × per-boss health multiplier. Monster stats use DD's level budget formulas (MonsterLevels / ReferenceHero).
- **Sustain [DD]:** 0 base Health Regen; Health Potion 30 %, Greater 50 % of Max HP (instant); **food = heal over 5 turns [USER]**; fountains are the main refill; resting regenerates mana only (unless gear gives Health Regen) and burns corruption.

## 5. Bosses [USER concepts; NEW rules]
Shared: one **BossDef** per boss (id, name, sprite, colour, max turns/stages, exclusive biome, chest multiplier, structures + guardians, gate, lair, level, rank, health multiplier, kit, passives, behaviour, director rules, Expert rule, clue-site names). The boss is level 15 (Expert 20) and uses the BE Boss rank. Boss death: hit-stop finale, death cue, its summons crumble, the corruption tint washes away, fanfare banner "MORVATH FALLS", Run Summary.

**Gates:** `NONE` · `INVULNERABLE_UNTIL` (BossWardPassive cancels every hit with "WARDED" while structures stand; banner "Glacius is vulnerable!" when the last falls) · `ABSENT_UNTIL` (the boss manifests at its lair when the last structure falls, with DD's boss entrance).
**Structures (generic):** immobile, unpushable MONSTER-faction entities; Strong rank, 4 × standard HP, Armor 2; optional aura; 2 guardians each (provoked when the structure is hit); remembered on the world map once seen (pulsing boss colour); death → rubble, banner "Frost Obelisk shattered (2/3)", Strong-kill XP.

**Lair Intel [USER: hidden, with clues]:** the lair starts hidden. Intel level 0-3:
- Intel 1 — the boss's exclusive region is outlined and named on the world map.
- Intel 2 — the boss structures (and the Dragon's hoard) are marked with "?" circles (radius 4).
- Intel 3 — the lair is marked exactly.
- Sources (+1 each): **2 clue quests** per map, **rumors** (each trader sells one, 40 g), **3 clue sites** per map (boss-themed props; inspect = 1 turn, + small XP), destroying a boss structure (each), first entering the exclusive biome (sets Intel to at least 1). Seeing a structure or the lair always marks it.

| | **Morvath, the Lich King** (boss_3) | **Glacius, the Rimeback** (boss_2) | **Pyraxis, the Hoard Tyrant** (boss_1) [USER: Hoard Dragon] | **The Gleaming One** (boss_4) |
|---|---|---|---|---|
| Colour | necrotic teal-blue | frost cyan | ember orange | radiant gold-violet |
| Exclusive biome | Necropolis | Frozen Wastes | Ember Peaks | The Gleaming Rift |
| Map rule | 3 **Cursed Graveyards** (each standing graveyard adds +1 to every undead wave) | gate **INVULNERABLE_UNTIL 3 Frost Obelisks** fall (Chilled aura r2; 2 Frost Owlbear guards each) | **chests ×1.5 map-wide, gold ×1.25**, plus the **Dragon's Hoard** (3 hoard chests near the lair); **Greed** meter | gate **ABSENT_UNTIL 3 Anchor Eyes** fall; **Radiant Tendrils** spread conversion |
| Escalation (director) | **Undead Rising:** waves out of view (14-30 cells from the hero, never in R0), period by stage 60/50/40/35/30/25 turns, size 2/3/4/5/6/8 (+1 per graveyard), live cap 20 + 8 × stage; Skeleton : Zombie 2 : 1, +1 Wraith in 5 from stage 3; level = ring band + (stage − 2); from stage 4 they hunt the hero; 50 % XP | **Hardened Scales:** +1 Guard per stage (max +5) | **Greed:** +1 per chest opened, +3 per hoard chest. At Greed 8 / 16 / 24 Pyraxis **raids**: 5-turn warning (shadow, roar, shake), lands within 4 cells, fights 15 turns or until it loses 25 % Max HP, flies home (damage persists). The 3rd raid it stays: **Wrathful**, hunts to the death. From stage 5 it scorches one known fountain every 60 turns (dry for good) | **Tendrils:** 2 at stage 1, +2 per stage (cap 12), 10-30 cells from the hero; each converts the nearest convertible creature within r3 (r4 from stage 5) every 5 turns into its Illuminated variant. **Radiance:** when manifested it gains +4 % damage reduction per living tendril |
| Behaviour | dormant on its throne until seen; then hunts inside its region | dormant in its lair until seen or hit; aura always on | asleep until a raid, being hit, a hoard chest opened within 6 cells, or stage 5; then hunts (aggro 16) | manifests when the last Eye falls; hunts inside the Rift, blinks via tendrils |
| Body | health ×1.0; resists Poison 1, Shadow 1, Cold 0.5, Holy −0.5 | health ×0.5 (little life); **Armor 10** (cap 50 %), **Guard 3**, Thorny 2, Cold res 1, Fire −0.3; **Cold Presence** AuraPassive r3: Chilled ×1 per turn, 3 Cold damage per turn if adjacent | health ×1.33; Fire res 1, Cold −0.3; Frenzy at 50 % HP | health ×1.0; Holy res 1, Shadow 0.5 |
| Kit | Raise Skeletons (≤ 4), Necrotic Bolt, Dark Ascension, Blink | Frost Breath (cone, Chilled), Glacial Grip (ranged, Chilled ×3), Tail Sweep (r1, push), Glaciate (self Guard) | Flame Breath (cone 3, Burn), Cataclysm (r2), Hellfire Ground (3×3, 4 turns), Summon Imps (2 Fire Imps), Wing Buffet (push) | Annihilating Orb, Doom, Blinding Gaze (line), Sprout Tendril, Blink |
| Expert rule | **Undying:** the first death raises it at 50 % HP unless every graveyard was destroyed (4 graveyards) | **Rime Shell:** at 66 % and 33 % HP it is immune for 3 turns and summons 2 Frost Owlbears (4 obelisks) | 4 raids (Greed 8/16/24/32); hoard chests guarded by Fire Imps | tendrils convert at r4 from the start; cap 16; 4 Anchor Eyes |

Illuminated conversion [NEW]: despawn + spawn the variant on the same cell; keeps HP fraction; +1 level, ×1.3 HP, hostile on sight, Holy basic attack, XP ×1.5, Radiant Shard drop 50 %. Art exists for Rat King (7→22), Troglodyte Miner (8→23), Zombie (9→24), Red Wizard (11→25), Miner Brute (12→26); other kinds get the Illuminated condition + gold tint.

## 6. World [NEW on DD building blocks]
- **Standard map:** 96 × 96 round island (radius 46, ≈ 6,650 walkable cells), sea/cliff border. **Rings** by Euclidean distance from the centre (±3 noise): **R0 Heartland** d < 10 (Hunter's Camp; passive creatures only) · **R1** 10-22 · **R2** 22-34 · **R3** 34-46. Expert adds **R4** 46-62 on a 128 × 128 island.
- **Regions:** each ring is cut into sectors (R1 3, R2 4, R3 4; Expert R4 5) = 12 regions incl. R0 (Expert 17). Each region has a name and a biome; discovering it shows a banner and gives 1 kill of XP. **One R3 sector is the boss's exclusive biome** and contains the lair.
- **Terrain:** 1 id per cell — GROUND (biome variants), TREE (blocks move + sight), ROCK (blocks move + sight), BUSH (blocks move, not sight), WATER (blocks move, not sight), plus biome looks (grave rows, ice blocks, lava rock, crystals). Obstacles are terrain, placed only off chokepoints (DD `is_choke`) so every walkable cell stays reachable.
- **Biomes (v1: 3 shared + 4 exclusive):** Heartland Meadow (R0-R1) · Whispering Woods (R1-R3) · Stonebarrow Highlands (R2-R3) · exclusive: Necropolis, Frozen Wastes, Ember Peaks, The Gleaming Rift. A biome overrides spawn tables, POI rules (e.g. no traders or quest givers in exclusive biomes), tiles, decorations, ambience.
- **Creature density** per 100 walkable cells: R0 0.8 · R1 2.0 · R2 2.2 · R3 2.5 (Expert R4 2.7, all +15 %) → ≈ 110-120 creatures at start (Standard).
- **POIs per map (Standard / Expert):** Hunter's Camp 1/1 (trader, fountain, Elder quest giver, campfire) · Traders 4/6 · Quest givers 6/9 · Fountains 8/12 · Chests 24/40 (× boss chest multiplier) · Big chests 2/4 · Guarded shrines 6/9 (chest + rocks + Living Armor guardian) · Mimics 3/5 · Clue sites 3/4 · Boss structures 3/4 · Boss lair 1. No traders, quest givers or fountains in exclusive biomes.
- **Generation:** a `WorldBuilder` with one named seed stream per step (terrain, regions, sites, obstacles, structures, spawn, loot, boss), then a runtime **WorldDirector** for boss escalation.

## 7. Creatures [NEW dispositions on DD AI]
- **Dispositions [USER]:** **Hostile** (hunts the hero once it notices), **Passive** (roams; fights back only once provoked), **Timid** (roams; flees once provoked; bites when cornered), **Skittish** (flees whenever the hero comes within 4 cells; the Pixie Flask blinks away). All creatures are in the MONSTER faction; disposition lives in the AI (`provoked` flag + Passive/Timid/Skittish behaviours). Player AoE hits and provokes them. Monsters never fight each other. Bumping a non-hostile creature attacks it (tooltip states the disposition clearly).
- **Roaming:** home = spawn cell, roam radius 6, pauses 2-6 turns. **Leash:** hostiles chase up to 14 cells from home, then return home healing 10 %/turn ("evading").
- **Roster v1 (existing sprites):** Hostile — Skeleton Spearman (2), Ogre Brute (3, Strong), Fire Imp (6, teleporter), Rat King (7, summons Giant Rats), Zombie (9), Skull Spider (10, skirmisher), Red Wizard (11, ranged caster), Shadow Wraith (13, lurker), Porcelain Marionette (14, debuffer), Mimic (16, disguised as a chest, Strong). Passive — Owlbear (5), Troglodyte Miner (8), Miner Brute (12, Strong), Frost Owlbear (21, Strong; obelisk guard), Living Armor (4, shrine guardian; sentry). Timid — Coin Goblin (1). Skittish — Pixie Flask (15). Illuminated (22-26). **NEW art:** Wild Boar (Passive), Stag (Skittish), Giant Rat (Hostile minion).
- **Drops [USER: some almost always drop food]:** DropTable per creature: gold 60 % (DD gold formula), gear 8 % (Standard) / 25 % (Strong) / 100 % (Champion), food by family — beasts (Boar, Stag, Owlbears) Raw Meat 90 %+; Coin Goblin Coin Sack 100 % + Bread/Cheese 40 %; Pixie Flask a random potion 100 %; Illuminated Radiant Shard 50 %.

## 8. POIs, quests, traders, fountains [NEW on DD encounters/market]
- **Interaction model:** POIs are NEUTRAL props that block their cell. Bump or [E] opens their window for free; quest Accept/Complete, fountain drink and clue inspection cost 1 turn; **opening a trader costs 1 turn, then buying/selling is free while the panel is open**; walking away closes it.
- **Quests [USER: WoW-style]:** 6 per map from a pool of ~10 QuestDefs, each giver offers 1. Goals: KILL_KIND / KILL_FAMILY (kill N), COLLECT (bring N items back — e.g. Raw Meat ×5), SLAY_CHAMPION (a named champion spawns at a site), SCOUT (reach a site). **2 of the 6 are clue quests (+1 Lair Intel).** Rewards: 6 × kill XP + 6 × kill gold at the quest's ring level + an item (Rare+ roll, or choose 1 of 3 — DH's chest choice). No failure states in v1. Quest log (L), HUD tracker (boss objective first), map glyphs (! available, … in progress, ? ready to turn in).
- **Traders [USER: store panel to buy]:** two-grid store panel (stock beside the bag). 6 gear slots rolled at world generation (item level = ring band, capped at hero level + 2) + supply rows (Health Potion 12 g ×5, Mana/Energy Tonic 14 g ×3, Bread 3 g ×10, Scroll of Recall 18 g ×2, Respec Potion 60 g ×1) + **1 rumor (40 g, +1 Lair Intel)**. Buy = value × 125 % × seeded jitter 90-110 %; **sell at 40 % (valuables 100 %)** with buyback during the visit; 2 gear slots restock per corruption stage.
- **Fountains [USER: restore life and mana/energy]:** restore 100 % HP and pool, cleanse harmful conditions, recharge Second Wind; 1 turn; then **cooling for 150 turns** (map shows ready / cooling / scorched). Refused (no turn) when already whole.
- **Clue sites:** boss-themed props (e.g. Lich: Desecrated Shrine, Open Grave, Bone Cairn; Glacius: Frozen Caravan, Shattered Ice Totem, Frost-bitten Corpse; Pyraxis: Scorched Wagon, Melted Coins, Burnt Watchtower; Gleaming One: Glowing Fissure, Fallen Star, Mind-touched Hermit).

## 9. Items [DD; USER: DD slot bag]
- **Bag: 30 slots** (one item or stack per slot, DD rules; no item footprints). **10 equipment slots:** right hand, left hand, head, chest, cape, necklace, 2 rings, gloves, boots. **Hotbar 9 + Wait** (abilities and consumables). Gold lives in the purse.
- **Rarity:** Common / Uncommon / Rare / Epic / Legendary (grey / green / blue / purple / orange). Affix counts 0 (+25 % chance of 1) / 1 / 2 / 3 / 3, tiers T1-T5 [DD]. Chest rarity weights 45/35/17/3/0; big chest 2 rolls at 45/35/17/3/1; champion 0/0/70/25/5.
- **Item level** = the source's level (monster level; ring band for chests, traders, quests). DD's quality names are not shown — tooltips say "Item level 7".
- **v1 bases:** 21 types (Sword, Axe, Mace, Dagger, Spear, Short Bow, Long Bow, Magic Staff, Round Shield, Buckler, Robe, Leather Armor, Mail, Plate, Helmet, Wizard Hat, Cloak, Gloves, Boots, Ring, Amulet); one drawing per type, rarity shown by frame/beam. **6 Legendaries** with fixed powers, no skills (e.g. Emberheart Staff, Frostward Aegis, Crown of Survival, Sunpiercer, Fang of the Wild, Bloodlust Talisman). **Affixes:** about 36 of DD's 54 (drop stealth/"of the Cat" and anything skill-granting).
- **Consumables (v1):** Health Potion 30 % (Monster_17 art), Greater Health Potion 50 %, Mana/Energy Tonic 30 % of pool (Monster_18 art), Restoration Draught (25 % + 25 %), Potion of Might, Potion of Agility, Potion of Curing, Potion of Cold Resistance, Potion of Fire Resistance, Respec Potion (traders only), **Scroll of Recall** (teleport to the Hunter's Camp or a discovered fountain of your choice), **Scroll of Magic Mapping** (reveals radius 20 on the world map).
- **Food [USER: healing consumable]:** heals a % of Max HP over 5 turns via Nourished; eating costs 1 turn; eating again adds the new heal to what remains and restarts the 5 turns. Apple 8 %, Bread 10 %, Cheese 12 %, Raw Meat 15 %, Honeycomb 18 %, Meat Ration 25 %. No hunger.
- **Other loot:** Coin Sack (opens into gold), Radiant Shard (valuable), quest items (unsellable).

## 10. World map [NEW on DD memory]
- Modal **World Map** (M): explored terrain drawn as an image (1 px per cell), pan, 3 zoom steps, legend with filters, hover tooltips, click-to-travel, keys to jump between POIs. Sidebar minimap = local window (~28 × 28 cells).
- **Memory:** unexplored = hidden; explored terrain remembered; POIs remembered once seen (traders, quest givers with !/…/?, fountains with state, chests until opened, shrines, clue sites, structures, lair, Intel circles, region names). Hostiles show only while in view.
- **Boss highlights [USER]:** everything important for the current boss (Intel circles, structures, lair, hoard, clue sites, clue-quest givers, tendrils once seen) pulses in the boss colour under a "Hunt" legend category.

## 11. UI [USER: DD sidebar]
- DD's UI framework, Torchlit Stone skin and fonts (Pixeloid Sans, Silkscreen, Jersey 10), DD Overlay layers, docked windows, keyboard + mouse parity.
- **Sidebar (top → bottom):** corruption bar ("CORRUPTION 412/1200 · STAGE 3/6", 6 ticks, boss-colour fill) + **boss tracker** (portrait, Intel pips 0-3, structures n/3, gate state) → name, level, gold, turn → minimap → HP and Mana/Energy bars → XP bar → condition chips → hotbar (9 + Wait) → caption/cast panel → In-view list → message log → command buttons (Bag I, Stats C, Skills S, Quests L, Map M, Menu Esc).
- **Windows:** Character (Bag / Stats / Skills tabs), Inspect (V), World Map (M), Quest Log (L), Trader panel, POI dialogs (quest giver, fountain, clue site), Pause menu, Settings.
- **Tooltips [DD placement + DH pop]:** anchored presenter, 0.40 s delay (setting), Shift compares; item, enemy (adds a disposition line and, for bosses, gate/Intel lines), ability, condition, stat tooltips with live numbers.
- **Screens to mock up next milestone:** Main Menu, Boss Selection, Character Selection, in-run HUD, Character window (3 tabs), Inspect, World Map, Quest Log, Quest-giver dialog, Trader panel, Fountain dialog, Chest/loot pile tooltip, Level-up moment, Ability-unlock toast, Boss raid / boss entrance, Pause, Settings, Victory, Defeat (death / corruption), Run Summary.

## 12. Feel [DD + DH; USER: DH hover springs]
- **DH hover springs on everything:** world entities (sprite scale kick −3/s on k150/c10 + rotation kick ±120 °/s toward the cursor side; bosses ×1.5), slots (scale 1.2 on k300/c10 + tilt), cards and buttons (scale 1.2, press kick −10/s), tooltips (+3/s pop). Implemented by extending DD's `UiSpring` with unrounded scale/rotation channels; 0.15 s re-kick cooldown; obeys Interface Motion (Full / Calm / Off). Pixel-art AA shader for rotated/scaled sprites.
- **DD combat feedback** scaled ×4 in world space (×2 screen space; times unchanged): hit-stop, trauma shake, flashes, recoil, damage numbers, particles, loot beams, coin/XP flights, boss entrance. DH extras: hit squash, intro zoom spring, HUD slide-in.
- **Corruption feel:** stage banners, tint, music layers, vignette. Victory: the tint washes away.

## 13. Content and art budget
- EXISTS (30 sprites in docs/sprites): bosses 1-4, Monster_1-16, 21, illuminated 22-26, potions 17-18, chests 19-20.
- NEW via PixelLab (≈ 130): 3 characters, 3 creatures (Wild Boar, Stag, Giant Rat), 4 NPCs (Elder, Huntmaster, Old Miner, Priestess) + trader, POI props (fountain states, campfire, clue sites), boss structures (Cursed Graveyard, Frost Obelisk, Anchor Eye, Radiant Tendril, rubble), ≈ 35 terrain tiles + border, 21 gear drawings + 6 legendaries, ≈ 20 consumable/food/loot drawings, 18 ability icons, map icons, ground effects. **No logo.**

## 14. Tech direction
- New Godot project in BossExtermination/ that **ports DD's layering**: `scripts/core` (pure simulation), `scripts/game` (autoloads, flow), `scripts/view`, `scripts/ui`, `data/**/*.tres` content with string ids, `tests/`, `tools/`. Determinism with named SeededRng streams. Port DD modules with their tests; cut couplings to dropped features.
- New systems: WorldBuilder, WorldDirector, CharacterDef, BossDef, dispositions + roaming/leash, activity bubble, DropTable, structures + gates, conversion, POI kinds (trader, quest giver, fountain, clue site), quests, Lair Intel, world map, corruption timer, new passives (Stat, DeathWard, Aura), food heal-over-time.
- Performance: ≤ 8 ms per round with 40 active actors; box-local FOV, windowed A*, AStarGrid2D for travel, TileMapLayer terrain, shader fog, image-based world map.

---

## Style guide for the GDD
- Audience: the user's small game-dev team (they wrote DD and DH). Be concrete: rules, numbers, tables, examples. No marketing filler, no hedging.
- Each section: a 2-3 line summary, then rules and tables, then **"Built from"** (which DD/DH systems/files power it — short), then a **"Decisions made here"** box (choices you made that are not in this sheet) and **"Open questions"** (only real ones). Use `###`/`####` headings under the section's `##` heading.
- Use the glossary terms exactly: Hunt, Standard Hunt, Expert Hunt, corruption timer, stage, boss, lair, structure, gate, Lair Intel, clue site, rumor, ring, region, biome, disposition (Hostile / Passive / Timid / Skittish), provoked, aggro range, leash, activity bubble, rank (Minion / Standard / Strong / Champion / Boss), Illuminated, character, ability (active / passive), unlock level, focus, Mana / Energy, item level, rarity, affix, Legendary, POI, Hunter's Camp, trader, quest giver, fountain, chest, big chest, guarded shrine, mimic.
- Paths to DD/DH code: relative to that project's root, prefixed `DD:` or `DH:` (e.g. `DD: scripts/core/skills/cast_executor.gd`).
- Do not restate other sections in depth; link by name ("see §9 Items").
