## §20 Scope, Milestones, Risks & Open Questions

v1 is one complete game: 4 bosses plus Random, 3 characters, Standard and Expert Hunts on a seeded open island, 20 creature kinds, 21 item types with 6 Legendaries, a 12-quest pool, and DD-grade UI with DH's springs. This section sets what v1 includes and excludes, the order of the next milestones (screen mockups, then a lean juicy prototype, then the rest of the v1 content), the main risks, the rulings that settled contradictions between sections, and every open question for your review in one numbered list, Q1-Q46 (Q1, XP pacing, is now decided; Q43 asks whether v1 itself should be leaner).

### 20.1 In scope for v1

| Area | v1 contents | Owner |
|---|---|---|
| Flow and screens | Boot, Main Menu, Boss Selection (4 bosses + Random, Expert toggle, seed field), Character Selection (difficulty, matchup chip, Auto-assign toggle), hunt start (build, Random card flip, intro zoom, opening banner), in-run screen, Pause, Settings, Help (KEYS, MOUSE, THE HUNT), Victory, Defeat by death and by corruption, Run Summary; 12 first-run tips | §2 |
| Modes and clock | Standard Hunt (1,200 turns in 6 stages, 96 × 96 island, cap 15, boss level 15, hunt XP rate ×1.1) and Expert Hunt (2,400 turns, 128 × 128 with ring R4, cap 20, boss level 20, hunt XP rate ×0.9625, one Expert rule per boss); stage effects, 75 % and 90 % warnings; Random boss with the Hunter's Gamble; seeds shown and shareable; four endings | §3 |
| Turns and controls | DD's synchronous round with replay, 1-command buffer and ×2.5 fast-forward; 8-way movement; FOV 6; click-to-travel with a travel flag; run, rest and wait; activity bubble 24; full keyboard and mouse parity | §4 |
| Characters and abilities | Warden, Ranger, Pyromancer; 18 abilities (12 active, 6 passive) learned at unlock levels 1-12; Mana or Energy; hotbar 9 + Wait; telegraphed monster skills | §5, §8 |
| Progression | DD's 5 attributes and stat sheet (Armor renamed); 2 points per level spent by focus (Auto-assign on by default) or by hand; Respec Potion; XP from kills, chests, quests, regions, clue sites and structures at the mode's hunt XP rate, so the hero meets the boss at L12-13 (Expert L19-20); ranks Minion to Boss, champions as a layer on the kind's rank | §6 |
| Combat | DD's damage pipeline: bow shots as ranged basic attacks, Guard, Armor, 7 resistances, a death-ward stage; new conditions Chilled, Nourished, Illuminated; new passive families (StatPassive, DeathWard, Aura, BossWard, OnKill, Phase) | §7 |
| Items | 30-slot bag, 10 equipment slots, 5 rarities, item level with level-only requirements, 21 types (84 bases), 36 affixes, 6 Legendaries, 12 consumables, 6 foods, Coin Sack, Radiant Shard, 5 quest items; creature DropTables; loot piles with beams | §9 |
| World | round island with rings R0-R3 (+ R4), 12 / 17 named regions, 3 shared + 4 boss-exclusive biomes, POIs by ring, the boss's corner (exclusive region, lair, structures, clue trail); a seeded WorldBuilder with a connectivity guarantee and validation | §10 |
| Creatures | 20 kinds (3 with new sprites), 4 dispositions, roaming, leash and evade, group alerts, roaming champions with 6 powers, 5 Illuminated art variants plus a tint fallback, the mimic | §11 |
| Bosses | Morvath, Glacius, Pyraxis, The Gleaming One: kits with two phases, 3 structure kinds plus Radiant Tendrils, 3 gates, Lair Intel 0-3, WorldDirector rules (Undead Rising, Hardened Scales, Greed raids and Scorch, Radiant Tendrils), Illuminated conversion, Expert rules | §12 |
| POIs and quests | Hunter's Camp, traders (6 wares, 5 supply rows, a rumor), fountains, clue sites, campfire; 12-quest pool (6 per Standard map, 9 Expert, 2 clue quests), 5 goal types; quest log and tracker | §13 |
| Map | exploration memory, the World Map (3 zoom steps, 6 legend categories, Hunt highlights, Recall mode), the 28 × 28 minimap, Scroll of Magic Mapping | §14 |
| Interface | DD's sidebar with the Hunt band, map-area HUD (objective tracker, boss bar, banners), Character window (Bag, Stats, Skills, Trade), Inspect, Quest Log, POI dialogs, every tooltip template, settings and accessibility | §15 |
| Feel | DH's hover springs S1-S15 at DH's exact curves; DD's combat feedback scaled to 128-px art; stage, boss and ending sequences; juice tiers 1 and 2 | §16 |
| Art and audio | the 30 existing sprites plus ≈ 143 generated drawings (+ 4 Expert clue sites), 29 derived variants and 58 hand-pixeled small images; the Kelp & Coral UI theme with its two fonts (§17.6) and DD's icons; about 48 new cue recipes; 31 music stems (biome beds, boss stage layers, battle stems); 6 new ambience loops; no logo until one is supplied (never a PixelLab asset) | §17 |
| Technology | Godot 4.7.2, GL Compatibility, DD's core/game/view/ui layering; WorldSession; named seed streams; unit, content, world-generation, golden-simulation and timing tests; the hunt-bot balance sweep; Windows x86_64 and ARM64 exports | §18 |

**Content volume and your brief.** The brief asks for the full scope of a first version, with the note "don't need many items and enemies for a first prototype". The set above is larger than a minimal one, but lighter than its numbers suggest: 17 of the 20 creature kinds reuse the existing `docs/sprites` art (only the Wild Boar, Stag and Giant Rat are new), and an item type is a data row plus one drawing. The first build is lean whatever you decide (M3a in 20.3: 11 creature kinds, 10 item types, 6 quests). If you want v1 itself smaller, 15 item types still fill every equipment slot for all 3 kits: Q43 offers that lean set.

### 20.2 Out of scope for v1

| Not in v1 | Why, and where it could return |
|---|---|
| Party members, companions, pets, taming | [USER] |
| Items that grant skills (tomes, manuals, wands, rods, spell-casting staves, launcher-granted shots) and activatable curios | [USER]; every power comes from a character's abilities |
| DH's artifacts | [USER]; their ideas live on as passives and Legendary powers (§5.8 keeps 18 ideas for future characters) |
| Mid-run save and resume | [USER]; the first post-v1 candidate (it needs RNG stream states, cooldown rounds, regeneration stores and AI memory serialized; DD never did it) |
| Meta-progression: unlocks, profiles, persistent currencies | everything is available from the first hunt; local records are an open question (Q4) |
| Multiplayer | single player only |
| DD features not kept | guilds, the market as a feature, Colosseum, Abyss, dailies, weekend events, library, codex and feats, shared stash, ironman, floors, stairs and exit doors, stealth (Sneak Damage, "of the Cat"), traps, DD's quality names |
| Lightning content | the stat and resistance stay; no v1 source or affix |
| Speed system | everyone acts once per round |
| Hunger, fatigue, durability, identification, item sets, sockets, charges, item footprints | the corruption timer is the only pressure; the bag is DD's slot bag |
| Corpse entities and corpse abilities | a remains decal only, fading after 20 turns or once 40 exist (§16.4) |
| Auto-explore and a player camera zoom | §4.12; a hold-to-peek zoom is an open question (Q12) |
| Terrain that changes (burning, breaking) | terrain is permanent in v1 (Q11) |
| Quest failure, abandon, timed quests, quest chains | |
| A tutorial level | tips, the THE HUNT help tab and the difficulty lines instead |
| A PixelLab-made logo | [USER]; the title is set as text until a logo is supplied |
| Juice tier 3 | a light pass (torchlight, corruption darkening the light), boss backdrops, biome weather particles, DH's sprite trailing, damage-sized numbers (§16.14) |
| 2-4-frame idle loops for the bosses | after the static art set is final (§17.8) |
| Linux, macOS, Web | an open question (Q40) |
| More characters, bosses and quests | the content budget rules (§8.10) and the artifact ideas (§5.8) are ready for them; a 16-quest pool is an open question (Q28) |

### 20.3 Milestones

The brief sets three milestones, each closed by your review: the GDD, the screen mockups, then a juicy prototype. The build is split in two, and each part ends with your review. M3a is the lean prototype the brief describes, one hunt with a small set of creatures and items, so the core loop can be reviewed before the rest is built on it. M3b then completes the v1 content.

| # | Milestone | Contents | Done when |
|---|---|---|---|
| M1 | Game Design Document | §1-§20, built on the decisions sheet and the research notes | you have reviewed it and answered the open questions marked "M2" (20.5) |
| M2 | Screen mockups | every screen and state in §15.9's checklist (27 screens, all required, none optional) on the 960 × 540 canvas at ×2, using scenarios A, B and C; art batch 1 | you have reviewed all 27 screens |
| M3a | Juicy prototype: lean core-loop slice | one complete Standard hunt, the Warden against Morvath, start to finish, on a three-biome island with 11 creature kinds, 10 item types and 6 quests, with juice tier 1 | the hunt is playable from Main Menu to Run Summary, the tests pass, the hunt bot's Warden-and-Morvath pacing is measured, and you have reviewed it |
| M3b | v1 content complete | everything else in 20.1 (or the lean set, if Q43 chooses it) | the content tests, the world-generation soak and the 1,200-hunt sweep pass (§19.11 bands; the sweep is advisory, Q41), and you have reviewed it |

#### M2: screen mockups

- **Screens** (§15.9: 27 screens, all required, none optional): 1 Main Menu; 2 Boss Selection; 3 Character Selection (the hard-matchup and Recommended chips, the Ranger's rows in unlock order); 4 hunt start (the Random flip; the arrival with §3's run-start log line); 5 the in-run HUD (idle with an Owlbear tooltip, at 800 × 450, aiming, a warded boss fight, low HP); 6 the Character window (Bag, Stats with Auto-assign on and off, Skills); 7 Inspect; 8 World Map (Island zoom at Intel 2, Local zoom, Recall mode with a scorched fountain dimmed); 9 Quest Log; 10 quest-giver dialog; 11 trader panel; 12 fountain dialog; 13 chest and pile tooltips; 14 level-up; 15 ability-unlock toast; 16 Pyraxis's raid and a boss entrance; 17 Pause; 18 Settings; 19 Victory; 20 Defeat (death, corruption); 21 Run Summary (a win, a corrupted loss); 22 clue-site dialog; 23 campfire dialog; 24 Help (KEYS, MOUSE, THE HUNT); 25 Boot; 26 Messages window; 27 banners and confirmations (a stage banner, the region-discovered banner, the Lair Intel toast, the quit dialog).
- **Scenarios** keep the numbers consistent: A, Standard vs Glacius at turn 412 with the Warden at level 7; B, Pyraxis's raid at turn 690 with the Ranger at level 10 (Disengage, learned at L3, in slot 2); C, Morvath at turn 1,090, past 90 %, with the Pyromancer at level 9. A and B sit on §6.11's pace at the hunt XP rate; C is deliberately far behind it (the over-rested hunt that ends CORRUPTED). The hotbars follow §8.8.
- **Art batch 1** (§17.5): the 3 characters, Elder Maren, the trader, the fountain (ready and cooling), the campfire, the camp tent and crates, the 18 ability symbols, the 9 kit gear drawings, Bread and Raw Meat, the 26 map icons, the 11 UI glyphs, the Random card back, and terrain for the biomes the mockups show (at least Heartland Meadow for the camp and Stonebarrow Highlands for scenario A). Other new art appears as labeled placeholders; existing sprites come from `docs/sprites`.
- **Answer first:** the questions marked "M2" in 20.5 change what these screens show (Q44, for example, decides whether the Skills tab shows ability ranks).

#### M3a: the lean prototype (Warden vs Morvath, Standard)

Morvath is the simplest boss (no gate, optional structures) and, with the Warden, the GDD's suggested first hunt (§1). The slice builds every system that hunt touches, but only the content one Morvath island needs. Biome spawn tables keep only the slice's kinds, and drop entries and supply rolls for items outside the slice are left out.

| Part | In M3a |
|---|---|
| Spine | the project of §18.2; DD core ports with their tests (util, stats, turns, combat, conditions, skills, AI, items, visual events); WorldSession; CorruptionClock; the activity bubble; the golden simulation and the timing tests |
| World | the Standard WorldBuilder (all steps and validation) with three biomes: Heartland Meadow, Whispering Woods and the Necropolis (every region draws from these; Stonebarrow Highlands arrives in M3b); every POI kind but mimics; world-generation property tests (50 seeds per run) |
| Hero | the Warden with all 5 abilities, auto-allocation and manual mode, the Respec Potion |
| Creatures | 11 kinds: Wild Boar, Stag, Coin Goblin, Giant Rat, Rat King, Owlbear, Ogre Brute, Living Armor, Shadow Wraith, Skeleton Spearman, Zombie. All four dispositions (Passive: Wild Boar, Owlbear, Living Armor; Timid: Coin Goblin; Skittish: Stag; the rest Hostile); roaming, leash and evade; champions; shrine guardians and big-chest guards |
| Boss | Morvath: kit and phases, Cursed Graveyards and their guardians, Undead Rising, Lair Intel from every source, the entrance, victory and the boss's death sequence |
| Items | 10 types: the 9 kit types (Sword, Round Shield, Scale Mail, Short Bow, Leather Armor, Cloak, Magic Staff, Robe, Wizard Hat) plus the Mace (a Helmet instead if Q43 picks the lean set); 12 affixes (Sharp, Mighty, Vampiric, Arcane, Sturdy, Guarding, Warded; of the Bear, of the Fox, of the Ox, of Vigor, of Thorns); 5 consumables (Health Potion, Energy Tonic, Potion of Curing, Scroll of Recall, Respec Potion); 3 foods (Bread, Cheese, Raw Meat); the Coin Sack and Grave Dust; DropTables, piles and auto-pickup. No Legendaries yet: Legendary picks fall back to Epic, as an exhausted pool does (§9.8). The rest arrives in M3b |
| POIs and quests | the Hunter's Camp, traders with rumors and restocks, fountains, clue sites; the 6 quests one map needs, each in a fixed slot: Meat for the Camp (camp), Goblin Purses and The Rat King's Court (R1), Thin the Owlbears and The Missing Scout (R2, clue), Proof of the Shadow (R3, clue). Their givers are Elder Maren, 3 Huntmasters and 2 Priestesses |
| Interface | every screen of a hunt: selection screens (other bosses and characters shown but not selectable), the sidebar, map-area HUD, World Map and minimap, every window, dialog and tooltip, Pause, Settings, Help, the endings, Run Summary |
| Feel and sound | juice tier 1 (§16.14); DD cues plus the new cues the slice triggers; biome ambience and music beds |
| Balance | the hunt bot plays Warden-and-Morvath hunts; pacing and the level by turn are compared with §19.11-19.12 (§3's targets at the hunt XP rate) |
| Art | batch 1, plus the Wild Boar, Stag and Giant Rat; the Huntmaster and the Priestess; chest-open frames, the loot sack and coin piles, the derived fixes (big-chest trim, Tonic hue); Tamsin's Camp (The Missing Scout's landmark); Morvath's 3 clue sites; the Cursed Graveyard and rubble; terrain for Whispering Woods and the Necropolis, the sea and the shore masks (Heartland Meadow comes with batch 1); the Mace; the Potion of Curing and Respec Potion recolors and the Scroll of Recall; Cheese, the Coin Sack and Grave Dust; the remains decals; the projectiles its creatures fire |

#### M3b: v1 content complete

Everything in 20.1 that M3a leaves out, or the lean set if Q43 chooses it.

| Part | Added in M3b |
|---|---|
| Characters | the Ranger and the Pyromancer, with their passives (Keen Eye, Fleet-footed, Kindling, Ember Skin) and new effects (Disengage's leap, Blink onto the aim, Flame Wall's burning ground) |
| Bosses | Glacius (Frozen Wastes, Frost Obelisks, the ward, Hardened Scales, Cold Presence, the Frost Owlbear); Pyraxis (Ember Peaks, the Fire Imp, the Dragon's Hoard, Greed raids, Scorch); The Gleaming One (the Gleaming Rift, Anchor Eyes, the manifestation, Radiant Tendrils, Illuminated conversion, Radiance) |
| Modes | Expert Hunt (ring R4, the 128 × 128 island, cap 20, the four Expert rules); Random with the card flip and the Hunter's Gamble |
| World and creatures | Stonebarrow Highlands; the other 7 kinds: Pixie Flask, Skull Spider, Troglodyte Miner, Miner Brute, Red Wizard, Porcelain Marionette and the Mimic (the Frost Owlbear and the Fire Imp come with their bosses) |
| Items | the other 11 types (Axe, Dagger, Spear, Long Bow, Buckler, Plate Armor, Helmet, Gloves, Boots, Ring, Amulet), the other 24 affixes, the other 7 consumables, Apple, Honeycomb and Meat Ration, Iron Ore, the other 3 boss relics and the Radiant Shard; the 6 Legendaries and their passives (OnKillPassive, the Ember Aura flag, the Crown's DeathWard) |
| Quests | the other 6 quests (The Elder's Fear, The Marked Beast, Bottled Mischief, Rats in the Deep, Ore for the Forge, The Brute of Stonebarrow), the Old Miner, and the weighted draw of §13.4 that replaces M3a's fixed slots |
| Feel and sound | juice tier 2: obstacle springs, the raid shadow and landing, conversion effects, music stage and fight layers, blood droplets and pools, rarity glints and loot motes, idle bob, undead rising, the sidebar jolt, remains fading |
| Balance and release | the full hunt-bot sweep (1,200 hunts), the world-generation soak (1,000 seeds per boss and mode), the budget checks of §18.8, Windows x86_64 and ARM64 exports |
| Art | the rest of §17.5: the Old Miner, the Old Watchstone and the mimic tell; the other 9 clue sites and the 4 Expert ones; the Frost Obelisk, Anchor Eye and Radiant Tendril; the scorched fountain; terrain for the Frozen Wastes, Ember Peaks and Gleaming Rift (Stonebarrow Highlands comes with batch 1); the other 11 gear drawings and the 6 Legendaries; the other 6 potion recolors and the Scroll of Magic Mapping; Apple, Honeycomb and Meat Ration; Iron Ore, the other 3 boss relics and the Radiant Shard; the burning-ground and frost-rimed effects |

### 20.4 Risks and mitigations

**Design and balance**

| Risk | Mitigation | See |
|---|---|---|
| **No mid-run save:** closing the game or a crash loses a 30-90-minute hunt | Standard hunts are sized at 30-45 minutes; closing the window asks to confirm; Alt-Tab loses nothing; the golden simulation and timing tests keep the core stable; save and resume is the first post-v1 candidate | §3, §18 |
| **Pacing against XP (resolved by R1):** the base XP formulas alone reached L15 by about turn 950, against §3's L12-13 at the boss | the hunt XP rate (×1.1 Standard, ×0.9625 Expert, in `Experience.grant`; R1's ×0.8 and ×0.7 were raised by the M3a balance pass, decision 10) and the kill XP factor ×1.3 put the hero at L12-13 at the boss (Expert L19-20) and leaves the Standard cap to thorough play (an Expert hero usually caps about turn 1,700, before the boss); the hunt bot reports the level by turn and at the boss and XP by source against §3's targets, and the rate is the first lever for level misses (Q1 is decided) | §3, §6, §19.12 |
| **The clock:** travel is about 45 % of a hunt's turns; over-exploring or over-resting ends in CORRUPTED | a full clear (≈ 1,500 turns) cannot fit by design; Recall scrolls, the travel flag and the clue trail cut walking; the acceptance check keeps CORRUPTED ≤ 25 % of losses; the turn-cost ghost and rest previews show the price first | §3, §4, §19.11 |
| **Escalation overload:** Morvath's hunting undead (about 7 every 40 turns in stage 5, at most 6 hunting at once), early Pyraxis raids or fast conversions can swamp a slow hunter | every escalation number is data (DirectorRule), and the M3a balance pass already shrank Morvath's (decision 10); raids before the final one are hero-scaled; the sweep measures CORRUPTED and death causes per boss; Q21-Q22 | §12 |
| **Matchup fairness under Random:** the Pyromancer against Pyraxis (Fire res 1), the Warden against Glacius (Armor 10 + Guard 3-8) | Kindling's 50 % cap and Pyraxis's Molten phase; hard-matchup flags on the selection screens; the fight-length matrix (§19.13) is checked by the sweep; Q6, Q24 | §5, §12 |
| **Difficulty order:** the Ranger deals about 40 % more damage per round than the Warden and wins every boss fastest, which can blur the death-rate order Warden < Ranger < Pyromancer | the sweep reports damage per round by character and death rates (§18.9); Aimed Shot keeps ×1.4 until Q46 is answered | §3, §5, §12.11 |
| **Expert depth:** every kit is complete at L12, so Expert levels 13-20 add only attributes, growth and loot | Expert's build depth (36-38 attribute points at the boss, item levels to 19, ≈ 1.7 × the gear); Q44 decides whether abilities gain ranks | §3, §8 |
| **Readability on an open map:** the field of view (13 cells) is taller than the 8.4-cell view at 1080p, and aggro (Chebyshev 7) outranges sight on diagonals | edge arrows and the In-view list cover off-screen threats; "!" only shows when the hero sees the creature; the danger map and threat lines; Q12, Q13 | §4 |
| **Exploits:** kiting past the leash, farming the Heartland, cheap Lair Intel, Magic Mapping skipping Intel, gold from selling everything | immune evading; XP falloff and a finite island; Q15, Q25, Q27 | §11, §13, §9 |
| **Uncatchable critters:** at equal speed, Timid and Skittish creatures escape a melee hero in open ground ("Bottled Mischief" for the Warden) | cornering terrain, Charge, ranged attacks; Q16 | §11, §13 |
| **Expert repetition:** Expert fills 9 of the 12 pool quests | Q28 | §13 |

**Content and art**

| Risk | Mitigation | See |
|---|---|---|
| **Art volume and consistency:** ≈ 143 generated drawings plus 29 derived and 58 hand-pixeled images, against the sheet's estimate of about 130, must match the 30 existing sprites | §17.1's spec is measured from the existing art; the art lint (`check_art.gd`) checks size, margins, colors, alpha and baseline; the four silhouette tests; batches follow the milestones, and the lean M3a needs only part of the list; mockups may use labeled placeholders; Q43 can shrink v1 | §17 |
| **Lookalikes:** the Tonic vs the Health Potion at 32 px; the big chest vs the chest; Pyraxis's orange near Legendary orange and the Pyromancer's fire palette (#FF801A); The Gleaming One's violet near Epic purple | derived fixes (cobalt Tonic, brass trim); reserved colors; icon shapes; Q34 | §17 |
| **Two texel densities:** the UI theme draws 2-px texels at 1080p while 128-px sprites and content icons draw 1-px texels | content art only at 128, 64 or 32 canvas px; content icons are baked from the 128-px art at 64 texels and drawn at 32 canvas px, pixel-exact at 1080p like the world sprites (R6, the answer to Q32) | §15, §17, §18 |
| **Chip music on an open world** may feel thin | PixelLab `create_music` as the fallback for biome beds; Q38 | §17 |

**Technology**

| Risk | Mitigation | See |
|---|---|---|
| WorldSession replaces DD's largest file (RunSession, 1,996 lines) | build it first under the golden simulation; port each module's tests before its code | §18.11 |
| O(map) loops hidden in ported code; the Expert island holds ≈ 260 creatures; the round budget is ≤ 8 ms at 40 active actors, and the bubble holds ≈ 50 at R3 density; the worst case, Morvath at stage 6 with 68 director undead and 40 roamers in the bubble, must stay ≤ 16 ms | box-local FOV, 8 × 8-cell bubble buckets, windowed A*, `AStarGrid2D` for travel, entity views only near the camera; at most 6 director hunters, and the far-mover step instead of A* beyond 7 cells; timing tests from the first playable, the worst case included; profile on Expert | §4.10, §12.7, §18.8 |
| World generation must reach **≥ 98 % first attempt, no re-seed over 1,000 seeds per boss and mode**, and build in ≤ 1.0 s (Expert ≤ 2.0 s) median | the local `is_choke` placement test; ordered streams; region-size floors in open cells; a failed check rebuilds from step 1 on suffixed streams (up to 5 attempts), then re-seeds with seed + 1 (the seed that builds becomes the run's seed); property tests (50 seeds per run, 1,000 per boss and mode in the soak) | §10.12, §18.9 |
| Determinism across the director, the bubble and roaming | named streams only; absolute-round director timers; the AI draws nothing; world-hash and golden tests | §18.3 |
| `AudioStreamSynchronized` volume control at runtime | fallback: DD's decks started on the same mix frame | §17.9 |
| The Armour → Armor rename across ids and data | once, in the TSV generator; `DB` rejects `armour` ids | §18.4 |
| The emulated x86_64 editor is slow for tests and exports (about 220 s per export) | `godot_locked.sh`, filtered test runs, ARM64 exports for playtests | §18.10 |
| The project sits in OneDrive | `.godot/` and `builds/` are git-ignored; pause sync during exports | §18.11 |
| Spring and shader cost: 128 live springs, the sharp-bilinear shader on every entity, obstacles drawn per cell | `MAX_LIVE` 128; obstacle springs in tier 2; the frame p99 ≤ 20 ms check | §16, §18.8 |

**Process**

| Risk | Mitigation | See |
|---|---|---|
| Sections of the draft contradicted each other in places (the level expected at the boss, the Ranger's unlock order, Pyraxis's Intel 2 circle, the starting hotbar slots, the Scroll of Recall's scorched fountains, the boss colors, among others) | the rulings R1-R18 ("Decisions made here" below) were applied: every owner section was aligned to them, then §0 and §19 re-mirrored the owners. New conflicts follow the GDD's ownership map: the owner wins and the mirrors follow | §0, §19, below |

### 20.5 Questions (consolidated; settled 2026-11-24)

**Settled on 2026-11-24:** you accepted every draft answer, so each "Draft" below is now the decision. Q41 had no draft; its answer is "advisory" (see its row). The chapters' "Open questions" lists keep their wording as the record of what was asked. Q47 was added after the mockup review (2026-11-24) and is open.

Every open question from §1-§19, deduplicated, plus Q43 from this section (filed under F) and Q44-Q46, raised while the rulings were applied (filed under A, D and B). Q1 is decided (ruling R1) and keeps its row, so every other number stays stable. "Draft" is what the GDD currently says; "Needed by" tells whether the answer changes the screen mockups (M2) or only the build (M3).

**A. The hunt, the clock and progression**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q1 | **XP pacing: decided (R1).** Every XP gain is multiplied by ×1.1 on Standard and ×0.9625 on Expert in `Experience.grant`, after the base formula and before the Hunter's Gamble (×1.10); rounding stays as §6 defines. R1 drafted ×0.8 and ×0.7; the M3a balance pass moved them, with the kill XP factor ×1.3 [USER, 2026-12-01 balance pass; decision 10]. Targets: L5 about turn 260, L9 about 560, L12-13 at the boss (about turn 850-950); Expert L19-20 at the boss, the cap about turn 1,700. Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss | decided: the hunt XP rate | — | §3, §6, §19.12 |
| Q2 | **Expert lair ring.** Put the boss's exclusive region and lair in the new outer ring R4, so the Expert hunt crosses every ring, or keep them in R3 and make R4 an optional high-level ring? | R4 | M3 | §3, §10, §12 |
| Q3 | **Hunt Again after Random.** Replay the revealed boss without the Gamble, or draw a new Random boss with the Gamble? | replay, no Gamble | M2 | §3 |
| Q4 | **Local records.** Keep a small per-device record on the Run Summary (best turns to spare per boss × character × mode)? It would be the first thing saved besides settings. | none | M2 | §3 |
| Q5 | **Custom seed field.** Ship it on Boss Selection (sharing, bug reports) or hide it behind a developer flag? | shipped, collapsed | M2 | §2, §3 |
| Q44 | **Expert ability depth.** Every kit is complete at L12, and an Expert hero meets the boss at L19-20. Should Expert add ability ranks after L12 (for example +20 % effect or −1 cooldown at L15 and L18), or are attributes and loot the only deeper build? | no ranks: Expert's deeper build is 36-38 attribute points at the boss, item levels to 19 and ≈ 1.7 × the gear | M2 (Skills tab) | §3, §5, §6, §8, §15 |

**B. Characters and combat**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q6 | **Pyromancer against Pyraxis.** Keep Kindling's 50 % Fire-resistance cap plus Pyraxis's Molten phase (Fire res 0 at ≤ 50 % HP), lower Pyraxis's base Fire resistance to 0.5 and drop the cap, or accept a long hard matchup (about 31 rounds)? | cap + Molten, flagged as a hard matchup | M2 (matchup chip) | §2, §5, §12 |
| Q7 | **Pyromancer starting Mana.** Keep 28 (the Common kit, equal to DD's Mage) or trim toward the sheet's ≈ 23 (for example, no Wizard Hat gives 25)? | 28 | M2 | §5 |
| Q8 | **Monster damage over time.** Scale monster Burn and Poison with the monster's level, or keep DD's flat 2 a stack (nearly harmless past L8)? | scaled | M3 | §7 |
| Q9 | **Boss telegraphs.** Boss area and cone skills wind up one turn by default (Frost Breath, Flame Breath, Cataclysm, Blinding Gaze), or resolve instantly as in DD? | one-turn windup | M3 | §8, §12 |
| Q46 | **Ranger damage parity.** At L13 the Ranger deals ≈ 70 a round against the Warden's ≈ 49 and the Pyromancer's ≈ 45, avoids ≈ 40 % of boss damage by range and wins every boss fastest with the fewest potions, which can blur the death-rate order Warden < Ranger < Pyromancer. Nerf Aimed Shot (for example ×1.2 with crit 20 %: ≈ 62 a round; but a factor below ×1.4 fails §8.10's budget test, while a smaller crit bonus or a longer cooldown passes it), or keep the numbers and tune with the hunt bot? | keep Aimed Shot ×1.4, crit 30 %; tune with the hunt bot | M3 | §3, §5, §8, §12.11 |
| Q47 | **Achievements and character unlocks [USER, M2 review]. OPEN.** Character Selection must hold any number of characters, some locked until an achievement unlocks them. Which achievements exist, which characters they unlock, and do they arrive in v1? They need a per-device save of earned achievements, the first save besides settings (Q4's records could share it) | build the roster and `CharacterDef.unlock` in M3a with v1's three characters unlocked; design achievements and their save when the first locked character is added | M3 | §1, §2 S4, §3, §18 |

**C. The world and exploration**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q10 | **Where boss structures stand.** Spread into the regions beside the exclusive one, each with a patch of the boss's biome (the hunt sweeps the outer ring), or all inside the exclusive region (about 80-120 turns shorter)? | spread | M3 | §10 |
| Q11 | **Fire and terrain.** Should fire abilities burn bushes and trees (the Pyromancer's fantasy), or does terrain stay permanent? | permanent | M3 | §10 |
| Q12 | **View size.** Add a hold-to-peek zoom-out (about 22 × 17 cells) in v1, or wait for playtests? | none | M3 | §4 |
| Q13 | **Aggro shape.** Keep aggro as a Chebyshev square (7), which notices the hero from about 9.9 cells on a diagonal while the hero sees about 5.7, or make it a disc (dx² + dy² ≤ 56)? | square | M3 | §4 |
| Q14 | **Boss last-seen marker.** Should the boss (and SLAY champions) leave a "last seen here, turn N" marker on the World Map? | none; the lair marker only | M2 | §14 |
| Q15 | **Magic Mapping and the lair.** A 25-gold scroll maps structures and the lair within radius 20, which can skip Lair Intel. Keep it, or exclude them? | mapped | M3 | §9, §14 |

**D. Creatures**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q16 | **Fleeing at equal speed.** Timid and Skittish creatures are caught only by cornering, shooting or Charge (the Warden can hardly finish "Bottled Mischief"). Keep it, or make them tire ("Winded" for 2 turns after 6 turns of fleeing)? | keep | M3 | §11, §13 |
| Q17 | **Evade immunity.** Evading creatures are immune while they walk home (WoW-style, stops leash kiting). Keep it, or let them be hit? | immune | M3 | §11 |
| Q18 | **Recovery.** Every calm creature heals 10 % a turn (punishes hit-and-run), or only evading ones, as the sheet literally says? | every calm creature | M3 | §11 |
| Q19 | **Converted critters.** May tendrils turn Stags, Pixie Flasks and Coin Goblins into Illuminated hunters, or should critters be exempt? | convertible | M3 | §11, §12 |
| Q20 | **Mimic tell.** Keep the lid twitch every 10 turns within 3 cells, or make mimics a pure surprise? | twitch | M3 | §11 |
| Q45 | **Herd alerts.** When one Passive creature is provoked, do its group-mates within 8 cells join in, or only the creature that was hit ("only fight back after being attacked", read literally)? This also decides whether a hit on one Frost Owlbear provokes its partner | they join in (the group alert, inside the bubble) | M3 | §11, §7, §8, §12 |

**E. Bosses**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q21 | **Raid strength.** Pyraxis's raids before the final one fight at hero level + 2 with ×0.6 damage. Hit at full strength instead? And should the final raid wait for stage 5? | scaled; waits | M3 | §12 |
| Q22 | **Undead pressure: answered by the M3a balance pass [USER, 2026-12-01].** From stage 4, about 9 undead converged every 30 turns in stage 5 with 3 graveyards standing. Keep it as the SWARM identity, or shrink the hunt cap (16 hunters at once), the 30-cell hunt radius or the level offset? | shrunk (decision 10): at most 6 hunters, offsets −1 / 0 / 0 / +1 / +1 / +2, waves every 60 / 50 / 45 / 45 / 40 / 40 turns of 2 / 3 / 3 / 3 / 4 / 5 (+1 per graveyard); the 30-cell radius stays | M3 | §12 |
| Q23 | **Morvath's Grave Step.** He blinks to the hero (a caster who claws). Should he blink away from melee instead (a kiting lich, about 6 rounds longer for the Warden)? | to the hero | M3 | §12 |
| Q24 | **Glacius's fight length.** At health ×0.5 its fight is 13-15 rounds for fire and archers (its long part is the 3 obelisks). Keep it, or raise the multiplier to 0.6? | ×0.5 | M3 | §12 |

**F. Economy, quests and POIs**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q25 | **Sell rate.** At 40 %, sales are about half of all gold (a Rare at item level 9 sells for 124 g, about 11 kills' gold). Keep it, or sell Common and Uncommon gear for less (for example 20 %)? | 40 % | M3 | §9, §13 |
| Q26 | **Boss-counter potions.** Should the trader nearest the boss region stock Fire Resistance (Pyraxis) or Cold Resistance (Glacius) as a sixth supply row? | chest supply rolls only, weighted ×3 on those hunts | M3 | §9, §13 |
| Q27 | **Price of Lair Intel.** A 40 g camp rumor plus The Elder's Fear can reach Intel 2 within about 100 turns. Keep it, or raise rumor prices with Intel (40 / 80 / 120 g)? | 40 g flat | M3 | §13 |
| Q28 | **Expert quest variety.** Grow the pool to about 16 quests, or accept 12 for v1? | 12 | M3 | §13 |
| Q29 | **Camp sanctuary.** Should hostiles be unable to enter the Hunter's Camp? | no rule (no Hostile spawns in R0, plus leashes) | M3 | §13 |
| Q43 | **Content volume.** Keep the full v1 set (21 types, 6 Legendaries, 36 affixes, 12 consumables, 6 foods, 20 kinds), or ship a lean set: 15 types (cut Axe, Mace, Dagger, Spear, Buckler, Plate Armor), 5 Legendaries (cut Fang of the Wild), about 20 affixes, 9 consumables (cut Restoration Draught, Potion of Might, Potion of Agility) and 3 foods (Bread, Cheese, Raw Meat)? The 20 kinds stay either way, and the first build (M3a) is lean either way. | the full set | M3 | §9, §11, §17 |

**G. Interface and feel**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q30 | **Quest tracker.** In the map area's top-left (WoW-style, 4 rows), or a collapsible sidebar block that shrinks the message log at 1080p? | map area | M2 | §13, §15 |
| Q31 | **Boss bar.** Show a boss HP bar at the top of the map area while the boss is engaged? Neither DD nor DH has one. | yes | M2 | §15 |
| Q32 | **Texel densities.** Keep 2-px skin texels next to 1-px sprite and icon texels, or redraw UI icons at 32 texels to match the skin (more art; the bake would become 4:1 and the icons would import without mipmaps)? | R6: content icons baked from the 128-px art at 64 texels (2:1) and drawn at 32 canvas px, pixel-exact at 1080p like the world sprites; §15, §17 and §18 all use it | M2 | §15, §17, §18 |
| Q33 | **Creature plates** (a ring under each creature: color = disposition, style = rank). Always on (with a setting On / Threats only / Off), or only on hover? | always on | M2 | §15, §17 |
| Q34 | **Tonic color.** Recolor Monster_18's rose Tonic to cobalt #3F6FE0 so it reads apart from the Health Potion, or keep the pink? | cobalt | M2 | §9, §17 |
| Q35 | **Hit squash.** DH narrows a sprite to 63 % of its width for 0.1 s on every hit. Keep it on detailed 128-px art, or halve the kick? | DH's value | M3 | §16 |
| Q36 | **Trees and rocks springing on hover** (needs per-cell drawing). In v1, or entities only? | in v1, tier 2 | M3 | §16, §18 |
| Q37 | **Blood.** Ship DD's droplets and pools (new 128-px decals) in tier 2, defaulting to Full or to Light? | tier 2 | M3 | §16 |

**H. Audio**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q38 | **Music source.** DD's chip synth for every stem (consistent, deterministic), or PixelLab `create_music` for the biome beds if chip music feels thin? | chip synth | M3 | §17 |
| Q39 | **Boss moods.** Morvath D Phrygian, Glacius D Lydian, Pyraxis D Phrygian dominant, The Gleaming One D whole-tone: the moods you want? | as listed | M3 | §17 |

**I. Platforms and process**

| # | Question | Draft | Needed by | See |
|---|---|---|---|---|
| Q40 | **Platforms.** Windows x86_64 and ARM64, as DD; any need for Linux, macOS or Web in v1? | Windows only | M3 | §18 |
| Q41 | **Balance gate.** Does a milestone ship only when the latest full (nightly, 1,200-hunt) sweep's rates sit inside §19's bands, or is the sweep advisory? The quick sweep never gates. | advisory: the full sweep reports against §19's bands at each milestone review, and your review decides | M3 | §18, §19 |
| Q42 | **Repository.** May the build milestone start a git repository in this folder, and should it get a remote? | advisory: the full sweep reports against §19's bands at each milestone review, and your review decides | M3 | §18 |

### Built from

- §1-§19 and their "Open questions"; the decisions sheet (`gdd_decisions.md`); the rulings R1-R18 (Decisions made here).
- `docs/research/00_synthesis.md` §4.10 (the first-playable cut, refined here into M3a and M3b); §18.11 (technical risks); §15.9 and §17.5 (the mockup checklist and art batch 1); §16.14 (juice tiers).

### Decisions made here

1. **The prototype ships in two builds, each closed by your review.** M3a is the lean prototype of the brief: one complete Standard hunt, the Warden against Morvath (no gate, optional structures), on a three-biome island with 11 creature kinds, 10 item types, 12 affixes, 5 consumables, 3 foods and 6 quests, with juice tier 1, so the core loop can be reviewed early. M3b, "v1 content complete", adds the other two characters and three bosses, Expert, Random, the rest of the content, the Legendaries and juice tier 2. In M3a, Legendary picks fall back to Epic, and drop entries and supply rolls for items outside the slice are left out.
2. **Art follows the milestones:** batch 1 (§17.5) for the mockups, the slice's art for M3a, the rest for M3b. Juice tier 3 is after v1.
3. **Open questions are numbered Q1-Q46** and tagged by the milestone that needs the answer. Q1 is decided by ruling R1 and keeps its number, so no other number moves. Q43 comes from this section (filed under F); Q44 (Expert ability depth, A), Q45 (herd alerts, D) and Q46 (Ranger damage parity, B) were raised while the rulings were applied.
4. **Rulings on contradictions between sections** (final; the GDD's ownership map decides, and the owner sections hold the authoritative values):
   - **R1. Hunt XP rate.** Every XP gain is multiplied by a per-mode rate in `Experience.grant`, after the base formula and before the Hunter's Gamble (×1.10); rounding stays as §6 defines. R1 set ×0.8 on Standard and ×0.7 on Expert; since the M3a balance pass the rates are ×1.1 and ×0.9625 [USER, 2026-12-01 balance pass; decision 10]. Targets: Standard L5 about turn 260, L9 about 560, L12-13 at the boss (about turn 850-950); Expert L19-20 at the boss (the cap about turn 1,700). Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss. This settles Q1 (§3, §6).
   - **R2. Ranger unlock order.** Disengage unlocks at L3 and Keen Eye at L7 (swapped from the sheet), so the Ranger can kite early (§5).
   - **R3. Pyraxis's Lair Intel 2.** Its "?" circle covers the Dragon's Hoard with radius 10 (center offset ≤ 6), so Intel 3 still matters (§12.4, §14.5).
   - **R4. Sight.** POIs never block sight, except landmarks flagged `blocks_sight` (§4.9; in v1 only the Old Watchstone, §13.4).
   - **R5. [E] with several adjacent POIs.** They are outlined and the game asks for a direction (§4.4 owns input).
   - **R6. Icons.** Content icons are baked from the 128-px art at 64 texels and drawn at 32 canvas px, pixel-exact at 1080p like the world sprites (§15.1, §17.1, §18). This is the answer to Q32.
   - **R7-R18 have been applied in the owner sections** (and §0 and §19 mirror them):
     - **R7.** A distant POI click travels there and performs the arrival act (a trader then opens for 1 turn); Shift+click travels only (§4.5).
     - **R8.** Reopening a trader's panel while still adjacent is free; Esc closes the window, not the trading session (§4.2).
     - **R9.** The quest tracker sits in the map area's top-left (§15.3), not in the sidebar, pending Q30.
     - **R10.** The Scroll of Recall never targets a scorched fountain (§9.9, §13.7, §14.2).
     - **R11.** Champions are a layer on the kind's rank (§6.10): no separate Champion rank row anywhere.
     - **R12.** Boss colors are §12.1's: Morvath #3BA7B5, Glacius #8FE6FF, Pyraxis #FF7A1F, The Gleaming One gold #F7D25C + violet #9A6BFF.
     - **R13.** Starting hotbars follow §8.8 (slot 8 = food, slot 7 = tonic).
     - **R14.** The Pyromancer's pool is 28 Mana at 3.25 per 10 turns (§5).
     - **R15.** Remains fade after 20 turns, or once 40 exist (§16.4).
     - **R16.** The run-start log line is §3's (the BossDef arrival line plus the turns left).
     - **R17.** The Owlbear is a Standard-rank Passive creature (§11).
     - **R18.** Boss card copy and matchups are §12's (no "Pyraxis is immune to fire").
5. **M3a's content choices.**
   - **The Shadow Wraith joins the slice** (11 kinds rather than about 10): Morvath's Undead Rising sends one Wraith in five from stage 3, and the Necropolis spawns them (§12).
   - **Quests take fixed slots in M3a.** With only 6 quests, §13.4's draw could leave the R3 slot without a candidate; the weighted draw arrives with the full pool in M3b.
   - **The 12 affixes** all roll on weapons or armor (the slice has no jewelry) and serve a melee hero. Arcane gives the Magic Staff a prefix; Warded (Shadow resistance) answers Morvath's Shadow damage.
   - **The tenth item type is the Mace.** If Q43 picks the lean set, which cuts the Mace, a Helmet takes its place.
   - **The foods are Bread, Cheese and Raw Meat,** the ones the decisions sheet's drop rules name (the Coin Goblin's Bread or Cheese, the beasts' Raw Meat). Q43's lean set keeps the same three.
6. **Content volume (Q43).** v1 keeps the sheet's full set until you answer. The lean alternative keeps every equipment slot fillable for all 3 kits (15 types) and all 20 creature kinds, 17 of which reuse existing art.
7. **The mockup milestone (M2) covers all 27 screens of §15.9's checklist**, none optional, matching §2's catalogue (every screen S1-S12 is mocked up).
8. **Mockup review (2026-11-24) [USER].** Five changes were recorded in the GDD, not in the mockups, which are not updated again (the GDD wins wherever they differ): (1) the sidebar's boss tracker shows only the boss's name and gate chip, and every count moves to its tooltip and the World Map's HUNT block (§15.2, §14.5); (2) button presses dip a firm ≈ 5 % with no loose rebound (§16.2 S9); (3) information panels never animate their scale (§16.12); (4) Settings and Help contents are static (§16.12); (5) Character Selection is a scrolling roster for any number of characters, some locked by achievements (§2 S4, Q47). The prototype (M3a) starts no earlier than Sunday 2026-11-29.
9. **UI theme (2026-11-28) [USER]: Kelp & Coral** replaces DD's Torchlit Stone skin and fonts (§17.6), chosen from 19 theme tests in `mockups/themes/`.
10. **M3a balance pass (2026-12-01) [USER].** Phase E1 measured the Warden against Morvath with the hunt bot over 50 Standard seeds and changed ten rules and numbers to bring the hunt toward §3's targets; the user approved carrying all ten into the GDD. §3's targets themselves do not change (L5 about turn 260, L9 about 560, L12-13 at the boss, a winning Standard hunt ending around turns 900-1,100 [USER]): the changes exist to meet them. The log, with each change's measured effect, is `docs/build/status/e1_balance.md` (sections 2 and 5).
    - **Ring leash** (§11.3). An engaged creature also evades when it stands in a ring inward of its home's ring (an R2 creature on an R1 cell, an R1 creature in R0); director hunters and the boss keep their own rules. Before, only the 14-cell leash ended a chase, and R2 Ogre Brutes and R1 packs chased an L1 hero to the camp; now a retreat toward the camp always sheds the outer rings' pursuers.
    - **Roam goals stay in the home's ring** (§11.3). Besides the roam radius and R0, a roam goal must lie in the creature's home ring: an R2 creature on R2's inner edge roamed up to 6 cells into R1.
    - **Kinds placed by depth level** (§10.10 step 2, §19.4). A kind is drawn only where its lowest level is not above the cell's depth level (step 3's level without the jitter), not merely where its range meets the ring band. L3 Rat Kings with their summons stood 8-12 cells from the camp and L6 Ogre Brutes and Shadow Wraiths on R2's inner edge, raised to their kind's floor.
    - **Summons share their summoner's home** (§11.3), not the cell where they appear. An R2 Rat King at the border raised rats on R1 cells whose R1 home the ring leash did not cover, and an L2 hero died to L8 rats at turn 98.
    - **Goblin Purses asks for 2 Coin Sacks, not 3** (§13.4; offer text "two of their sacks"). R0-R1 hold 2.1 Coin Goblins on average and 35 of 50 islands fewer than 3, so the quest was nearly impossible: 4 of 36 turned in, 16 of 39 after the change.
    - **Kill XP factor ×1.3 on creature kills** (§6.6, §6.10, §6.11, §19.13): a kill pays round(1.3 × 6 × 1.06^(L−1) × rank_reward), and a boss structure, a Strong kill, too. §6.11's per-kill averages (R1 5.9, R3 14.0) did not follow from §19.4's Minion-heavy spawn tables (4.5 and 10.8 measured); the factor restores §6.11's supply on kills alone. K stays the unit of chests, quests, regions and clue sites.
    - **Hunt XP rate ×0.8 → ×1.1 on Standard** (§3, §6.6, §19.12), and **Expert ×0.7 → ×0.9625**, the same 0.875 ratio, provisional until M3b's Expert sweep measures it. After the other changes the level curve still missed §3's L9 at turn 560 by 2 levels, and §3 names the rate as the first lever for level misses. Ruling R1 stands; only its values move.
    - **Undead Rising: at most 6 director undead hunt at once** (§12.7, was 16). At stage 4's first re-pick every director undead within 30 cells converged: 10 or more hunters on an L9-10 hero.
    - **Undead Rising level offsets** −1 / 0 / 0 / +1 / +1 / +2 by stage (§12.7, was −1 / 0 / +1 / +2 / +3 / +4). The seed cell, 14-30 cells from the hero, often lies a ring deeper, so an R2 hero met L13-14 hunters.
    - **Undead Rising waves** (§12.7): periods 60 / 50 / 45 / 45 / 40 / 40 turns (were 60 / 50 / 40 / 35 / 30 / 25) and sizes 2 / 3 / 3 / 3 / 4 / 5 (were 2 / 3 / 4 / 5 / 6 / 8), +1 per standing graveyard, live caps unchanged. With 3 graveyards standing a stage raises at most 15 · 24 · 27 · 27 · 35 · 40 undead (was 15 · 24 · 35 · 46 · 60 · 88): stage 4 raised up to 46, and an on-curve Warden spent 30-38 of every 50 turns fighting them.

    The last three answer Q22. Figures the GDD cannot recompute from its own formulas after these changes are marked "to re-measure (M3a balance pass)": the activity behind §6.11's route (the base XP a turn and the cross-check by activity), Morvath's undead share of a hunt's XP, and Expert's per-kill averages (the pass measured Standard only).

### Open questions

This section is the consolidated list (20.5).
